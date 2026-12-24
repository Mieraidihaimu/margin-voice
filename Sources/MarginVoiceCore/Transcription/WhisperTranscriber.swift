import Foundation
import WhisperKit

public enum WhisperPipelineState: Equatable, Sendable {
    case idle
    case loadingModel(String)
    case ready(String)
    case transcribing
    case failed(String)

    public var statusText: String {
        switch self {
        case .idle:
            return "WhisperKit idle (loads on first note)"
        case .loadingModel(let model):
            return "Loading \(model)..."
        case .ready(let model):
            return "Ready (\(model))"
        case .transcribing:
            return "Transcribing..."
        case .failed(let message):
            return "Error: \(message)"
        }
    }
}

public enum WhisperTranscriberError: Error, LocalizedError {
    case emptyAudio
    case emptyTranscript

    public var errorDescription: String? {
        switch self {
        case .emptyAudio:
            return "Recorded audio was too short to transcribe."
        case .emptyTranscript:
            return "No speech was detected in the recording."
        }
    }
}

public protocol VoiceTranscribing: Sendable {
    func transcribe(samples: [Float], modelName: String) async throws -> (text: String, model: String)
}

public actor WhisperTranscriber: VoiceTranscribing {
    public static let defaultModelName = "openai_whisper-base.en"

    private var whisperKit: WhisperKit?
    private var loadedModelName: String?
    private var stateHandler: (@Sendable (WhisperPipelineState) -> Void)?

    public init() {}

    public func setStateHandler(_ handler: (@Sendable (WhisperPipelineState) -> Void)?) {
        self.stateHandler = handler
    }

    public func prepareModel(modelName: String = defaultModelName) async throws {
        if whisperKit != nil, loadedModelName == modelName {
            stateHandler?(.ready(modelName))
            return
        }

        stateHandler?(.loadingModel(modelName))
        do {
            let config = WhisperKitConfig(
                model: modelName,
                verbose: false,
                logLevel: .error,
                prewarm: true,
                load: true,
                download: true
            )
            let instance = try await WhisperKit(config)
            self.whisperKit = instance
            self.loadedModelName = modelName
            stateHandler?(.ready(modelName))
        } catch {
            stateHandler?(.failed(error.localizedDescription))
            throw error
        }
    }

    public func transcribe(
        samples: [Float],
        modelName: String = defaultModelName
    ) async throws -> (text: String, model: String) {
        // Require at least ~0.2s of audio at 16 kHz.
        guard samples.count >= 3_200 else {
            throw WhisperTranscriberError.emptyAudio
        }

        try await prepareModel(modelName: modelName)
        guard let whisperKit else {
            throw WhisperTranscriberError.emptyTranscript
        }

        let activeModel = loadedModelName ?? modelName
        stateHandler?(.transcribing)

        do {
            let options = DecodingOptions(
                verbose: false,
                task: .transcribe,
                language: "en",
                skipSpecialTokens: true,
                withoutTimestamps: true
            )
            let results = try await whisperKit.transcribe(
                audioArray: samples,
                decodeOptions: options
            )
            let transcript = results
                .map(\.text)
                .joined(separator: " ")
                .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)

            stateHandler?(.ready(activeModel))

            guard !transcript.isEmpty else {
                throw WhisperTranscriberError.emptyTranscript
            }
            return (transcript, activeModel)
        } catch {
            stateHandler?(.ready(activeModel))
            throw error
        }
    }
}
