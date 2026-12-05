import Combine
import Foundation

public enum ReadingPacerMath {
    public static let minWPM: Int = 140
    public static let maxWPM: Int = 850

    public static func clampedWPM(_ wpm: Int) -> Int {
        min(maxWPM, max(minWPM, wpm))
    }

    public static func chunkDuration(
        for chunk: TextChunk,
        targetWPM: Int,
        punctuationPausesEnabled: Bool = true
    ) -> TimeInterval {
        let wpm = Double(clampedWPM(targetWPM))
        let words = Double(max(1, chunk.wordCount))
        let multiplier = punctuationPausesEnabled ? max(0.5, chunk.pauseMultiplier) : 1.0
        return (60.0 / wpm) * words * multiplier
    }

    public static func rewindOneSentenceIndex(from currentIndex: Int, in chunks: [TextChunk]) -> Int {
        guard !chunks.isEmpty else { return 0 }
        let safeIndex = min(max(0, currentIndex), chunks.count - 1)
        let currentSentence = chunks[safeIndex].sentenceIndex
        let targetSentence = max(0, currentSentence - 1)
        if let firstOfTarget = chunks.firstIndex(where: { $0.sentenceIndex == targetSentence }) {
            return firstOfTarget
        }
        return 0
    }

    public static func computeRawWPM(wordCount: Int, activeReadingSeconds: TimeInterval) -> Double {
        guard wordCount > 0, activeReadingSeconds > 0.25 else { return 0 }
        let raw = (Double(wordCount) / activeReadingSeconds) * 60.0
        return min(1500.0, max(1.0, raw))
    }
}

public protocol ReadingClockProtocol: Sendable {
    var now: Duration { get }
}

public struct SystemReadingClock: ReadingClockProtocol {
    private let start = ContinuousClock.now
    public init() {}
    public var now: Duration {
        ContinuousClock.now - start
    }
}

public struct ReadingElapsedTracker {
    private var accumulated: Duration = .zero
    private var runningSince: Duration?

    public init() {}

    public mutating func start(at instant: Duration) {
        guard runningSince == nil else { return }
        runningSince = instant
    }

    public mutating func pause(at instant: Duration) {
        guard let started = runningSince else { return }
        if instant > started {
            accumulated += (instant - started)
        }
        runningSince = nil
    }

    public mutating func resume(at instant: Duration) {
        start(at: instant)
    }

    public mutating func reset() {
        accumulated = .zero
        runningSince = nil
    }

    public func activeSeconds(at instant: Duration) -> TimeInterval {
        var total = accumulated
        if let started = runningSince, instant > started {
            total += (instant - started)
        }
        let components = total.components
        return Double(components.seconds) + (Double(components.attoseconds) / 1e18)
    }
}

@MainActor
public final class ReadingPacerEngine: ObservableObject {
    @Published public private(set) var chunks: [TextChunk] = []
    @Published public private(set) var currentChunkIndex: Int = 0
    @Published public private(set) var isRunning: Bool = false
    @Published public private(set) var isPaused: Bool = false
    @Published public private(set) var isFinished: Bool = false
    @Published public var targetWPM: Int = 280
    @Published public var punctuationPausesEnabled: Bool = true

    public private(set) var mode: ReadingMode = .guidedPacer
    public private(set) var totalPassageWords: Int = 0

    private var clock: any ReadingClockProtocol
    private var elapsedTracker = ReadingElapsedTracker()
    private var pacingTask: Task<Void, Never>?
    private var onComplete: (() -> Void)?

    public init(clock: any ReadingClockProtocol = SystemReadingClock()) {
        self.clock = clock
    }

    deinit {
        pacingTask?.cancel()
    }

    public var currentChunk: TextChunk? {
        guard chunks.indices.contains(currentChunkIndex) else { return nil }
        return chunks[currentChunkIndex]
    }

    public var progressFraction: Double {
        guard !chunks.isEmpty else { return 0 }
        if isFinished { return 1.0 }
        return Double(currentChunkIndex + 1) / Double(chunks.count)
    }

    public var activeReadingSeconds: TimeInterval {
        elapsedTracker.activeSeconds(at: clock.now)
    }

    public var currentRawWPM: Double {
        ReadingPacerMath.computeRawWPM(
            wordCount: totalPassageWords,
            activeReadingSeconds: activeReadingSeconds
        )
    }

    public func configure(
        chunks: [TextChunk],
        totalWords: Int,
        mode: ReadingMode,
        targetWPM: Int,
        punctuationPausesEnabled: Bool = true,
        onComplete: (() -> Void)? = nil
    ) {
        stop()
        self.chunks = chunks
        self.totalPassageWords = max(1, totalWords)
        self.mode = mode
        self.targetWPM = ReadingPacerMath.clampedWPM(targetWPM)
        self.punctuationPausesEnabled = punctuationPausesEnabled
        self.currentChunkIndex = 0
        self.isRunning = false
        self.isPaused = false
        self.isFinished = false
        self.elapsedTracker.reset()
        self.onComplete = onComplete
    }

    public func start() {
        guard !chunks.isEmpty else { return }
        pacingTask?.cancel()
        isFinished = false
        isPaused = false
        isRunning = true
        elapsedTracker.start(at: clock.now)

        if mode == .baselineFreeRead {
            return
        }
        launchLoop()
    }

    public func togglePause() {
        guard isRunning, !isFinished else { return }
        if isPaused {
            isPaused = false
            elapsedTracker.resume(at: clock.now)
            if mode != .baselineFreeRead {
                launchLoop()
            }
        } else {
            isPaused = true
            elapsedTracker.pause(at: clock.now)
            pacingTask?.cancel()
            pacingTask = nil
        }
    }

    public func pause() {
        guard isRunning, !isPaused, !isFinished else { return }
        togglePause()
    }

    public func resume() {
        guard isRunning, isPaused, !isFinished else { return }
        togglePause()
    }

    public func adjustWPM(by delta: Int) {
        targetWPM = ReadingPacerMath.clampedWPM(targetWPM + delta)
    }

    public func rewindOneSentence() {
        guard !chunks.isEmpty else { return }
        let targetIndex = ReadingPacerMath.rewindOneSentenceIndex(from: currentChunkIndex, in: chunks)
        currentChunkIndex = targetIndex
        if isRunning && !isPaused && mode != .baselineFreeRead {
            pacingTask?.cancel()
            launchLoop()
        }
    }

    public func finishEarly() {
        pacingTask?.cancel()
        pacingTask = nil
        elapsedTracker.pause(at: clock.now)
        isRunning = false
        isPaused = false
        isFinished = true
        onComplete?()
    }

    public func stop() {
        pacingTask?.cancel()
        pacingTask = nil
        elapsedTracker.pause(at: clock.now)
        isRunning = false
        isPaused = false
    }

    private func launchLoop() {
        pacingTask?.cancel()
        pacingTask = Task { @MainActor [weak self] in
            guard let self else { return }
            let continuousClock = ContinuousClock()
            while !Task.isCancelled && self.isRunning && !self.isPaused {
                guard self.chunks.indices.contains(self.currentChunkIndex) else {
                    self.finishFromLoop()
                    return
                }
                let chunk = self.chunks[self.currentChunkIndex]
                let seconds = ReadingPacerMath.chunkDuration(
                    for: chunk,
                    targetWPM: self.targetWPM,
                    punctuationPausesEnabled: self.punctuationPausesEnabled
                )
                let duration = Duration.nanoseconds(Int64((seconds * 1_000_000_000).rounded()))
                do {
                    try await continuousClock.sleep(for: duration)
                } catch {
                    return
                }
                guard !Task.isCancelled, self.isRunning, !self.isPaused else { return }
                if self.currentChunkIndex + 1 < self.chunks.count {
                    self.currentChunkIndex += 1
                } else {
                    self.finishFromLoop()
                    return
                }
            }
        }
    }

    private func finishFromLoop() {
        pacingTask = nil
        elapsedTracker.pause(at: clock.now)
        isRunning = false
        isPaused = false
        isFinished = true
        onComplete?()
    }
}
