import Foundation
import MarginVoiceCore
import ModelServingClient
import SwiftUI

@MainActor
final class IOSVoiceModels: ObservableObject, VoiceTranscribing {
    static let transcriptionModelID = LocalModel.transcription.rawValue

    @Published private var statuses: [LocalModel: ModelStatus]
    @Published private var downloadErrors: [LocalModel: String] = [:]
    @Published private var downloads: [LocalModel: Task<Void, Never>] = [:]
    @Published private var cancelInference: (@Sendable () -> Void)?
    @Published private(set) var speechDownloadProgress: ModelServingClient.SpeechInstallProgress?

    private var speechDownloadID: UUID?

    private let client: ModelServingClient

    init(client: ModelServingClient = ModelServingClient()) {
        self.client = client
        statuses = [.transcription: client.status(.transcription), .speech: client.status(.speech)]
    }

    var isDownloading: Bool { isDownloading(.transcription) }
    var hasTranscriptionModel: Bool { status(.transcription) == .ready }
    var hasSpeechModel: Bool { status(.speech) == .ready }
    var canStartRecording: Bool { hasTranscriptionModel && !isDownloading && !isServing }
    var canSynthesize: Bool { hasSpeechModel && !isDownloading(.speech) && !isServing }
    private var isServing: Bool { cancelInference != nil }

    func status(_ model: LocalModel) -> ModelStatus { statuses[model] ?? client.status(model) }
    func isDownloading(_ model: LocalModel) -> Bool { downloads[model] != nil }
    func downloadError(_ model: LocalModel) -> String? { downloadErrors[model] }
    func canDownload(_ model: LocalModel) -> Bool { !isDownloading(model) && !isServing }

    func downloadTranscriptionModel() {
        download(.transcription)
    }

    func download(_ model: LocalModel) {
        guard canDownload(model) else { return }
        downloadErrors[model] = nil
        let downloadID = UUID()
        if model == .speech {
            speechDownloadID = downloadID
            speechDownloadProgress = nil
        }
        downloads[model] = Task { [weak self, client] in
            do {
                if model == .speech {
                    try await client.prepareSpeech { [weak self] progress in
                        Task { @MainActor [weak self] in
                            guard let self, self.speechDownloadID == downloadID,
                                  progress.completedBytes >= (self.speechDownloadProgress?.completedBytes ?? 0) else { return }
                            self.speechDownloadProgress = progress
                        }
                    }
                } else {
                    try await client.prepare(model)
                }
            } catch {
                if !Task.isCancelled {
                    self?.downloadErrors[model] = error.localizedDescription
                }
            }
            if model == .speech {
                self?.speechDownloadID = nil
                self?.speechDownloadProgress = nil
            }
            self?.statuses[model] = client.status(model)
            self?.downloads[model] = nil
        }
    }

    func transcribe(samples: [Float], modelName _: String) async throws -> (text: String, model: String) {
        guard samples.count >= 3_200 else { throw WhisperTranscriberError.emptyAudio }
        let rawText = try await infer(.transcription) { client in
            try await client.transcribe(Self.recordingWAV(samples), language: "en")
        }
        let text = rawText.replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw WhisperTranscriberError.emptyTranscript }
        return (text, Self.transcriptionModelID)
    }

    func transcribeDetailed(samples: [Float]) async throws -> ModelServingClient.DetailedTranscription {
        guard samples.count >= 3_200 else { throw WhisperTranscriberError.emptyAudio }
        return try await infer(.transcription) { client in
            try await client.transcribeDetailed(Self.recordingWAV(samples), language: "en")
        }
    }

    func synthesizeDetailed(_ text: String, voice: String) async throws -> ModelServingClient.DetailedSpeech {
        try await infer(.speech) { client in
            try await client.speechDetailed(text, voice: voice)
        }
    }

    private func infer<Result: Sendable>(
        _ model: LocalModel,
        operation: @escaping @Sendable (ModelServingClient) async throws -> Result
    ) async throws -> Result {
        try Task.checkCancellation()
        guard status(model) == .ready else {
            throw model == .speech ? VoiceModelError.speechRequired : VoiceModelError.transcriptionRequired
        }
        guard !isServing, !isDownloading(model) else { throw VoiceModelError.busy }

        let task = Task { [client] in try await operation(client) }
        cancelInference = { task.cancel() }
        defer { cancelInference = nil }

        do {
            let result = try await withTaskCancellationHandler {
                try await task.value
            } onCancel: {
                task.cancel()
            }
            try Task.checkCancellation()
            guard !task.isCancelled else { throw CancellationError() }
            return result
        } catch {
            if task.isCancelled || Task.isCancelled { throw CancellationError() }
            offerRepair(for: model, after: error)
            throw error
        }
    }

    private func offerRepair(for model: LocalModel, after error: Error) {
        guard let error = error as? ModelServingClient.ServerError, error.status == 503 else { return }
        let currentStatus = client.status(model)
        if case .unavailable = currentStatus {
            statuses[model] = currentStatus
        } else {
            statuses[model] = .needsDownload
            downloadErrors[model] = error.localizedDescription
        }
    }

    func suspend() async {
        for download in downloads.values { download.cancel() }
        cancelInference?()
        await unload()
    }

    func pauseSpeech() {
        cancelInference?()
        ModelServingClient.suspendSpeechAndDrain()
    }

    func resumeSpeech() {
        ModelServingClient.resumeSpeech()
    }

    func unload() async {
        await client.unload()
    }

    @concurrent
    private static func recordingWAV(_ samples: [Float]) async throws -> Data {
        try Task.checkCancellation()
        let file = URL.temporaryDirectory.appending(path: UUID().uuidString).appendingPathExtension("wav")
        defer { try? FileManager.default.removeItem(at: file) }
        try AudioRecorder.writeWAV(samples: samples, sampleRate: AudioRecorder.targetSampleRate, to: file)
        return try Data(contentsOf: file)
    }

    private enum VoiceModelError: LocalizedError {
        case transcriptionRequired
        case speechRequired
        case busy

        var errorDescription: String? {
            switch self {
            case .transcriptionRequired: "Download Whisper Base to enable voice transcription."
            case .speechRequired: "Download Kokoro to hear Emma read your prompt."
            case .busy: "Wait for the current voice operation to finish."
            }
        }
    }
}

struct IOSVoiceModelSetup: View {
    @ObservedObject var voiceModels: IOSVoiceModels
    var model: LocalModel = .transcription

    private var modelName: String { model == .speech ? "Kokoro" : "Whisper Base" }
    private var downloadSize: String {
        model == .speech ? ByteCountFormatter.string(fromByteCount: ModelServingClient.speechDownloadSize, countStyle: .file) : "149 MB"
    }

    var body: some View {
        if voiceModels.isDownloading(model) {
            if model == .speech, let progress = voiceModels.speechDownloadProgress, progress.totalBytes > 0 {
                ProgressView("Downloading and verifying Kokoro…",
                             value: Double(progress.completedBytes), total: Double(progress.totalBytes))
            } else {
                ProgressView("Downloading and verifying \(modelName)…")
            }
        } else {
            switch voiceModels.status(model) {
            case .ready:
                EmptyView()
            case .needsDownload:
                Button("Download \(modelName) (about \(downloadSize))", systemImage: "arrow.down.circle") {
                    voiceModels.download(model)
                }
                .disabled(!voiceModels.canDownload(model))
            case .unavailable(let reason):
                Text(reason)
                    .foregroundStyle(.secondary)
            }
            if let error = voiceModels.downloadError(model) {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
