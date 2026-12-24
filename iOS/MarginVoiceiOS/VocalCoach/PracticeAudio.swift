import AVFoundation

struct PracticeAudio: Sendable {
    let samples: [Float]
    let sampleRate: Double

    var duration: Double { Double(samples.count) / sampleRate }

    static func decodeWAV(_ data: Data) throws -> Self {
        let url = URL.temporaryDirectory.appending(path: UUID().uuidString).appendingPathExtension("wav")
        defer { try? FileManager.default.removeItem(at: url) }
        try data.write(to: url)
        let file = try AVAudioFile(forReading: url)
        guard file.length > 0, file.length <= Int64(UInt32.max),
              file.processingFormat.channelCount == 1,
              let buffer = AVAudioPCMBuffer(
                  pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)
              ) else { throw CocoaError(.fileReadCorruptFile) }
        try file.read(into: buffer)
        guard let channel = buffer.floatChannelData?[0], buffer.frameLength > 0 else {
            throw CocoaError(.fileReadCorruptFile)
        }
        let samples = Array(UnsafeBufferPointer(start: channel, count: Int(buffer.frameLength)))
        return Self(samples: samples, sampleRate: buffer.format.sampleRate)
    }

    func clip(_ seconds: Range<Double>, limit: Double = 3) -> PracticeAudio? {
        guard sampleRate.isFinite, sampleRate > 0 else { return nil }
        guard seconds.lowerBound >= 0, seconds.upperBound.isFinite,
              seconds.lowerBound < duration, seconds.upperBound <= duration + 0.1,
              (0.07...limit).contains(seconds.upperBound - seconds.lowerBound) else { return nil }
        let start = Int(seconds.lowerBound * sampleRate)
        let stop = min(samples.count, Int(ceil(seconds.upperBound * sampleRate)))
        let clip = samples[start..<stop]
        guard clip.contains(where: { abs($0) >= 0.005 }) else { return nil }
        return PracticeAudio(samples: Array(clip), sampleRate: sampleRate)
    }

    func converted(to format: AVAudioFormat) -> AVAudioPCMBuffer? {
        guard !samples.isEmpty, sampleRate.isFinite, sampleRate > 0,
              let inputFormat = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1),
              let input = AVAudioPCMBuffer(pcmFormat: inputFormat, frameCapacity: UInt32(samples.count)),
              let channel = input.floatChannelData?[0] else { return nil }
        input.frameLength = input.frameCapacity
        samples.withUnsafeBufferPointer { channel.update(from: $0.baseAddress!, count: $0.count) }
        guard inputFormat != format else { return input }
        guard let converter = AVAudioConverter(from: inputFormat, to: format),
              let output = AVAudioPCMBuffer(
                  pcmFormat: format,
                  frameCapacity: UInt32(ceil(Double(samples.count) * format.sampleRate / sampleRate)) + 512
              ) else { return nil }

        var suppliedInput = false
        let result = converter.convert(to: output, error: nil) { _, status in
            if suppliedInput {
                status.pointee = .endOfStream
                return nil
            }
            suppliedInput = true
            status.pointee = .haveData
            return input
        }
        return result == .error ? nil : output
    }

    var wav: Data {
        let frequency = UInt32(sampleRate.rounded())
        let size = UInt32(samples.count * 2)
        var data = Data(capacity: 44 + Int(size))
        data.append(contentsOf: "RIFF".utf8)
        data.appendLE(size + 36)
        data.append(contentsOf: "WAVEfmt ".utf8)
        data.appendLE(UInt32(16))
        data.appendLE(UInt16(1))
        data.appendLE(UInt16(1))
        data.appendLE(frequency)
        data.appendLE(frequency * 2)
        data.appendLE(UInt16(2))
        data.appendLE(UInt16(16))
        data.append(contentsOf: "data".utf8)
        data.appendLE(size)
        for sample in samples {
            data.appendLE(Int16((min(1, max(-1, sample)) * 32767).rounded()))
        }
        return data
    }
}

private extension Data {
    mutating func appendLE<T: FixedWidthInteger>(_ value: T) {
        var value = value.littleEndian
        Swift.withUnsafeBytes(of: &value) { append(contentsOf: $0) }
    }
}
