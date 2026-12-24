import XCTest
@testable import MarginVoiceCore

final class AudioRecorderTests: XCTestCase {
    func testMeterIsQuietForSilenceAndBackgroundNoise() {
        XCTAssertEqual(AudioRecorder.meterLevel(for: []), 0)
        XCTAssertEqual(AudioRecorder.meterLevel(for: [0, 0]), 0)
        XCTAssertEqual(AudioRecorder.meterLevel(for: [-0.0001, 0.0001]), 0)
    }

    func testQuietSpeechProducesDistinctVisibleLevels() {
        let soft = AudioRecorder.meterLevel(for: [-0.003, 0.003])
        let normal = AudioRecorder.meterLevel(for: [-0.02, 0.02])
        let loud = AudioRecorder.meterLevel(for: [-0.2, 0.2])

        XCTAssertGreaterThan(soft, 0.2)
        XCTAssertGreaterThan(normal, soft)
        XCTAssertGreaterThan(loud, normal)
        XCTAssertLessThan(loud, 1)
        XCTAssertEqual(AudioRecorder.meterLevel(for: [-1, 1]), 1)
    }

    func testMeterAveragesPowerAcrossTheBuffer() {
        let level = AudioRecorder.meterLevel(for: [0.02, 0, 0, 0])
        XCTAssertEqual(level, AudioRecorder.meterLevel(for: [0.01, -0.01]), accuracy: 0.001)
        XCTAssertEqual(AudioRecorder.meterLevel(for: [.nan]), 0)
    }
}
