import SwiftUI

struct MobilePrompt: View {
    let prompt: PracticeSentence
    let reference: VoiceContour.Traces
    let take: VoiceContour.Traces
    let focusWords: Set<Int>
    let selection: Int?
    let canSelect: Bool
    let referenceColor: Color
    let takeColor: Color
    let onWord: (Int) -> Void

    var body: some View {
        PromptLines {
            ForEach(prompt.words.indices, id: \.self) { index in
                let token = token(at: index)
                let focused = focusWords.contains(index)
                let selected = selection == index
                Group {
                    if canSelect {
                        Button { onWord(index) } label: { word(token.text, at: index) }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(selected ? .isSelected : [])
                            .accessibilityHint(focused ? "Practice tip available" : "Review this word")
                    } else {
                        word(token.text, at: index)
                    }
                }
                .layoutValue(key: PromptLines.Gap.self, value: token.gap)
            }
        }
        .accessibilityElement(children: canSelect ? .contain : .ignore)
        .accessibilityLabel(canSelect ? "Practice prompt" : prompt.text)
    }

    private func word(_ text: String, at index: Int) -> some View {
        Text(verbatim: text)
            .font(.system(.largeTitle, design: .serif).weight(.medium))
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, reference.isEmpty && take.isEmpty ? 0 : 24)
            .padding(.bottom, 5)
            .overlay(alignment: .top) {
                if !reference.isEmpty || !take.isEmpty {
                    Canvas { context, size in
                        PitchTrace.draw(reference[index], in: context, size: size, color: referenceColor, width: 2)
                        PitchTrace.draw(take[index], in: context, size: size, color: takeColor, width: 1.2)
                    }
                    .frame(height: 22)
                    .accessibilityHidden(true)
                }
            }
            .overlay(alignment: .bottom) {
                Capsule()
                    .fill(focusWords.contains(index) ? Color.orange : selection == index ? Color.accentColor : .clear)
                    .frame(height: 3)
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
    }

    private func token(at index: Int) -> (text: String, gap: PromptLines.Spacing) {
        let text = prompt.text
        let words = prompt.words
        let word = words[index]
        let previousEnd = index == 0 ? text.startIndex : words[index - 1].range.upperBound
        let before = text[previousEnd..<word.range.lowerBound]
        let separator = before.firstIndex(where: \.isWhitespace)
        let prefix = index == 0 ? before : separator.map { before[$0...] } ?? ""
        let last = index == words.count - 1
        let nextStart = last ? text.endIndex : words[index + 1].range.lowerBound
        let after = text[word.range.upperBound..<nextStart]
        let end = last ? text.endIndex : after.firstIndex(where: \.isWhitespace) ?? nextStart
        let gap: PromptLines.Spacing = before.contains(where: \.isNewline) ? .newLine : (separator == nil ? .joined : .word)
        let leading = String(prefix.drop(while: \.isWhitespace))
        let label = String(text[word.range.lowerBound..<end])
        return (leading + label, gap)
    }
}

enum PitchTrace {
    static func draw(_ points: [ContourPoint]?, in context: GraphicsContext,
                     size: CGSize, color: Color, width: CGFloat) {
        guard let points else { return }
        var previous: CGPoint?
        for point in points {
            guard let pitch = point.semitones else { previous = nil; continue }
            let y = size.height / 2 - (size.height - 4) * CGFloat(min(9, max(-9, pitch))) / 18
            let next = CGPoint(x: size.width * point.position, y: y)
            let thickness = width * CGFloat(0.6 + point.emphasis)
            if let previous {
                var line = Path()
                line.move(to: previous)
                line.addLine(to: next)
                context.stroke(line, with: .color(color), style: StrokeStyle(lineWidth: thickness, lineCap: .round))
            } else {
                let dot = CGRect(x: next.x - thickness / 2, y: next.y - thickness / 2,
                                 width: thickness, height: thickness)
                context.fill(Path(ellipseIn: dot), with: .color(color))
            }
            previous = next
        }
    }
}

private struct PromptLines: Layout {
    enum Spacing { case joined, word, newLine }

    struct Gap: LayoutValueKey {
        static let defaultValue = Spacing.word
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        let positions = arrange(subviews, width: width)
        return CGSize(width: width.isFinite ? width : positions.map(\.maxX).max() ?? 0,
                      height: positions.map(\.maxY).max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (subview, rect) in zip(subviews, arrange(subviews, width: bounds.width)) {
            subview.place(at: CGPoint(x: bounds.minX + rect.minX, y: bounds.minY + rect.minY),
                          anchor: .topLeading, proposal: ProposedViewSize(rect.size))
        }
    }

    private func arrange(_ subviews: Subviews, width: CGFloat) -> [CGRect] {
        var x: CGFloat = 0
        var y: CGFloat = 0
        var lineHeight: CGFloat = 0
        return subviews.map { subview in
            let ideal = subview.sizeThatFits(.unspecified)
            let size = ideal.width <= width ? ideal : subview.sizeThatFits(.init(width: width, height: nil))
            let gap = subview[Gap.self]
            let spacing: CGFloat = x > 0 && gap == .word ? 8 : 0
            if x > 0, gap == .newLine || x + spacing + size.width > width {
                x = 0
                y += lineHeight + 8
                lineHeight = 0
            } else {
                x += spacing
            }
            let rect = CGRect(x: x, y: y, width: min(size.width, width), height: size.height)
            x = rect.maxX
            lineHeight = max(lineHeight, size.height)
            return rect
        }
    }
}
