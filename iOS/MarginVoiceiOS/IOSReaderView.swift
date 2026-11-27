import MarginVoiceCore
import PDFKit
import SwiftUI

struct IOSReaderView: View {
    @ObservedObject var appState: IOSAppState
    @State private var showPDFPreview = false

    var body: some View {
        VStack(spacing: 0) {
            readerSubheader
            Divider()

            if appState.currentDocument?.sourceKind == .pdf, showPDFPreview, let pdfURL = appState.activePDFURL {
                IOSPDFKitView(url: pdfURL, activePage: appState.activeBlock?.pageNumber)
            } else {
                blocksScrollView
            }
        }
    }

    private var readerSubheader: some View {
        HStack(spacing: 10) {
            if let active = appState.activeBlock {
                Label(
                    "Anchor #\(active.index + 1)" + (active.pageNumber.map { " · p.\($0)" } ?? ""),
                    systemImage: "pin.fill"
                )
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
            }

            Spacer()

            if appState.currentDocument?.sourceKind == .pdf {
                Button(showPDFPreview ? "Text Blocks" : "PDF View") {
                    showPDFPreview.toggle()
                }
                .font(.caption.weight(.semibold))
                .buttonStyle(.bordered)
                .controlSize(.mini)
            }

            Toggle("Follow Scroll", isOn: $appState.followScrollAnchor)
                .toggleStyle(.button)
                .controlSize(.mini)
                .font(.caption.weight(.medium))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(.bar)
    }

    private var blocksScrollView: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    ForEach(appState.blocks) { block in
                        IOSReaderBlockRow(
                            block: block,
                            isActive: appState.activeBlock?.stableKey == block.stableKey,
                            noteCount: appState.noteCountsByKey[block.stableKey] ?? 0,
                            onSelect: { appState.selectBlock(block) }
                        )
                        .id(block.stableKey)
                        .onAppear { appState.blockDidAppear(block) }
                        .onDisappear { appState.blockDidDisappear(block) }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 130) // Reserve space for floating bottom voice pill
            }
            .onChange(of: appState.scrollTargetBlockKey) { _, target in
                guard let target else { return }
                withAnimation(.easeInOut(duration: 0.25)) {
                    proxy.scrollTo(target, anchor: .center)
                }
                appState.scrollTargetBlockKey = nil
            }
        }
    }
}

private struct IOSReaderBlockRow: View {
    let block: ReaderBlock
    let isActive: Bool
    let noteCount: Int
    let onSelect: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text("#\(block.index + 1)")
                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                    .foregroundStyle(isActive ? Color.accentColor : Color.secondary.opacity(0.65))

                if let page = block.pageNumber {
                    Text("Page \(page)")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(.secondary)
                }

                Spacer()

                if noteCount > 0 {
                    Label("\(noteCount)", systemImage: "waveform")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(Color.accentColor)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Color.accentColor.opacity(0.14), in: Capsule())
                }
            }

            blockContent
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(isActive ? Color.accentColor.opacity(0.09) : Color.clear)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(isActive ? Color.accentColor.opacity(0.5) : Color.clear, lineWidth: 1.25)
        )
        .contentShape(Rectangle())
        .onTapGesture(perform: onSelect)
    }

    @ViewBuilder
    private var blockContent: some View {
        switch block.kind {
        case .heading:
            Text(block.text)
                .font(headingFont(level: block.headingLevel ?? 2))
                .foregroundStyle(.primary)

        case .code:
            ScrollView(.horizontal, showsIndicators: false) {
                Text(block.text)
                    .font(.system(size: 13, design: .monospaced))
                    .padding(10)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.secondary.opacity(0.1), in: RoundedRectangle(cornerRadius: 8))

        case .blockquote:
            HStack(alignment: .top, spacing: 10) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color.accentColor.opacity(0.65))
                    .frame(width: 3)
                Text(block.text)
                    .font(.system(size: 16, design: .serif))
                    .italic()
                    .foregroundStyle(.secondary)
            }

        case .listItem, .paragraph, .pdfPage:
            Text(block.text)
                .font(.system(size: 16.5))
                .lineSpacing(5)
                .foregroundStyle(.primary)
        }
    }

    private func headingFont(level: Int) -> Font {
        switch level {
        case 1: return .title.bold()
        case 2: return .title2.weight(.semibold)
        case 3: return .title3.weight(.semibold)
        default: return .headline
        }
    }
}

struct IOSPDFKitView: UIViewRepresentable {
    let url: URL
    let activePage: Int?

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.document = PDFDocument(url: url)
        return view
    }

    func updateUIView(_ uiView: PDFView, context: Context) {
        if uiView.document?.documentURL != url {
            uiView.document = PDFDocument(url: url)
        }
        if let activePage,
           let doc = uiView.document,
           activePage >= 1,
           activePage <= doc.pageCount,
           let page = doc.page(at: activePage - 1),
           uiView.currentPage != page {
            uiView.go(to: page)
        }
    }
}
