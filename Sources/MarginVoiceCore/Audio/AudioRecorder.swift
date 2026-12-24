import AVFoundation
import Foundation

public struct RecordedAudio: Sendable {
    public let samples: [Float]
    public let durationSeconds: Double
    public let audioFileURL: URL?

    public init(samples: [Float], durationSeconds: Double, audioFileURL: URL?) {
        self.samples = samples
        self.durationSeconds = durationSeconds
        self.audioFileURL = audioFileURL
    }
}

public enum AudioRecorderError: Error, LocalizedError {
    case permissionDenied
    case invalidInputFormat
    case converterUnavailable
    case alreadyRecording
    case notRecording

    public var errorDescription: String? {
        switch self {
        case .permissionDenied:
            return "Microphone permission was denied. Enable Microphone access for MarginVoice in System Settings > Privacy & Security."
        case .invalidInputFormat:
            return "Could not determine a valid microphone input format."
        case .converterUnavailable:
            return "Could not initialize 16 kHz mono audio converter."
        case .alreadyRecording:
            return "Audio recording is already in progress."
        case .notRecording:
            return "Audio recording is not currently active."
        }
    }
}

public final class AudioRecorder: @unchecked Sendable {
    private let engine = AVAudioEngine()
    private let lock = NSLock()
    private var samples: [Float] = []
    private var startTime: Date?
    private var isRecordingFlag = false
    private var levelHandler: (@Sendable (Float) -> Void)?

    public static let targetSampleRate: Double = 16_000

    public init() {}

    public var isRecording: Bool {
        lock.withLock { isRecordingFlag }
    }

    public static func requestMicrophonePermission() async -> Bool {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized:
            return true
        case .notDetermined:
            return await AVCaptureDevice.requestAccess(for: .audio)
        case .denied, .restricted:
            return false
        @unknown default:
            return false
        }
    }

    public func startRecording(onLevelUpdate: (@Sendable (Float) -> Void)? = nil) throws {
        lock.lock()
        if isRecordingFlag {
            lock.unlock()
            throw AudioRecorderError.alreadyRecording
        }
        samples.removeAll(keepingCapacity: true)
        startTime = Date()
        isRecordingFlag = true
        levelHandler = onLevelUpdate
        lock.unlock()

        do {
            try configureAudioSessionForRecording()
        } catch {
            resetState()
            throw error
        }

        let inputNode = engine.inputNode
        let inputFormat = inputNode.outputFormat(forBus: 0)
        guard inputFormat.sampleRate > 0, inputFormat.channelCount > 0 else {
            resetState()
            throw AudioRecorderError.invalidInputFormat
        }

        guard let targetFormat = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: Self.targetSampleRate,
            channels: 1,
            interleaved: false
        ) else {
            resetState()
            throw AudioRecorderError.converterUnavailable
        }

        guard let converter = AVAudioConverter(from: inputFormat, to: targetFormat) else {
            resetState()
            throw AudioRecorderError.converterUnavailable
        }

        inputNode.removeTap(onBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: inputFormat) { [weak self] buffer, _ in
            guard let self else { return }
            self.processBuffer(buffer, converter: converter, targetFormat: targetFormat)
        }

        do {
            engine.prepare()
            try engine.start()
        } catch {
            inputNode.removeTap(onBus: 0)
            resetState()
            throw error
        }
    }

    public func stopRecording(saveClip: Bool, clipsDirectory: URL? = nil) throws -> RecordedAudio {
        lock.lock()
        guard isRecordingFlag else {
            lock.unlock()
            throw AudioRecorderError.notRecording
        }
        isRecordingFlag = false
        let recordedSamples = samples
        let startedAt = startTime
        samples.removeAll(keepingCapacity: false)
        startTime = nil
        levelHandler = nil
        lock.unlock()

        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        engine.reset()

        let sampleDuration = Double(recordedSamples.count) / Self.targetSampleRate
        let wallDuration = startedAt.map { Date().timeIntervalSince($0) } ?? sampleDuration
        let duration = max(sampleDuration, wallDuration > 0 ? sampleDuration : 0)

        var savedURL: URL?
        if saveClip, !recordedSamples.isEmpty {
            let directory = try clipsDirectory ?? DatabaseManager.audioClipsDirectoryURL()
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let filename = "clip-\(UUID().uuidString).wav"
            let url = directory.appendingPathComponent(filename)
            try Self.writeWAV(samples: recordedSamples, sampleRate: Self.targetSampleRate, to: url)
            savedURL = url
        }

        return RecordedAudio(
            samples: recordedSamples,
            durationSeconds: duration,
            audioFileURL: savedURL
        )
    }

    private func resetState() {
        lock.withLock {
            isRecordingFlag = false
            samples.removeAll(keepingCapacity: false)
            startTime = nil
            levelHandler = nil
        }
    }

    private func processBuffer(
        _ buffer: AVAudioPCMBuffer,
        converter: AVAudioConverter,
        targetFormat: AVAudioFormat
    ) {
        let ratio = targetFormat.sampleRate / buffer.format.sampleRate
        let outputFrameCapacity = AVAudioFrameCount(max(1, ceil(Double(buffer.frameLength) * ratio) + 16))
        guard let convertedBuffer = AVAudioPCMBuffer(
            pcmFormat: targetFormat,
            frameCapacity: outputFrameCapacity
        ) else { return }

        var error: NSError?
        var inputConsumed = false
        converter.convert(to: convertedBuffer, error: &error) { _, outStatus in
            if inputConsumed {
                outStatus.pointee = .noDataNow
                return nil
            }
            inputConsumed = true
            outStatus.pointee = .haveData
            return buffer
        }

        guard error == nil,
              convertedBuffer.frameLength > 0,
              let channelData = convertedBuffer.floatChannelData?[0] else {
            return
        }

        let count = Int(convertedBuffer.frameLength)
        let chunk = Array(UnsafeBufferPointer(start: channelData, count: count))

        var handler: (@Sendable (Float) -> Void)?
        lock.lock()
        if isRecordingFlag {
            samples.append(contentsOf: chunk)
            handler = levelHandler
        }
        lock.unlock()

        handler?(Self.meterLevel(for: chunk))
    }

    static func meterLevel(for samples: [Float]) -> Float {
        guard !samples.isEmpty else { return 0 }
        var sumSquares: Float = 0
        for sample in samples {
            sumSquares += sample * sample
        }
        guard sumSquares.isFinite, sumSquares > 0 else { return 0 }

        // Map -65...-5 dBFS to the display range so quiet speech still moves the bars.
        let decibels = 10 * log10(sumSquares / Float(samples.count))
        return min(1, max(0, (decibels + 65) / 60))
    }

    private func resetStateIfNeeded() {
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        engine.reset()
    }

    private func configureAudioSessionForRecording() throws {
        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(
            .playAndRecord,
            mode: .measurement,
            options: [.defaultToSpeaker, .allowBluetooth]
        )
        try session.setActive(true)
        #endif
    }

    public static func configureAudioSessionForPlayback() throws {
        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.playback, mode: .default)
        try session.setActive(true)
        #endif
    }

    public static func writeWAV(samples: [Float], sampleRate: Double, to url: URL) throws {
        guard let format = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: sampleRate,
            channels: 1,
            interleaved: false
        ),
        let buffer = AVAudioPCMBuffer(
            pcmFormat: format,
            frameCapacity: AVAudioFrameCount(samples.count)
        ) else {
            throw AudioRecorderError.converterUnavailable
        }

        buffer.frameLength = AVAudioFrameCount(samples.count)
        if let channel = buffer.floatChannelData?[0] {
            samples.withUnsafeBufferPointer { ptr in
                if let base = ptr.baseAddress {
                    channel.update(from: base, count: samples.count)
                }
            }
        }

        let file = try AVAudioFile(
            forWriting: url,
            settings: format.settings,
            commonFormat: .pcmFormatFloat32,
            interleaved: false
        )
        try file.write(from: buffer)
    }
}
