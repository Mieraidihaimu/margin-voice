import SwiftUI

/// Displays a rolling history of microphone levels, newest on the right.
public struct RecordingWaveform: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let levels: [Float]

    public init(levels: [Float]) {
        self.levels = levels
    }

    public var body: some View {
        GeometryReader { geometry in
            let slot = geometry.size.width / CGFloat(max(1, levels.count))
            let height = geometry.size.height
            let baseline = min(3, height)
            HStack(spacing: 0) {
                ForEach(levels.indices, id: \.self) { index in
                    let level = levels[index]
                    Capsule()
                        .frame(width: min(8, slot * 0.55),
                               height: baseline + (height - baseline) * CGFloat(level))
                        .frame(width: slot, height: height)
                        .animation(reduceMotion ? nil : .easeOut(duration: 0.08), value: level)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Microphone input level")
        .accessibilityValue(Double(levels.last ?? 0).formatted(.percent.precision(.fractionLength(0))))
    }
}
