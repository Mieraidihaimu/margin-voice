import MarginVoiceCore
import PDFKit
import SwiftUI

struct ReaderView: View {
    @ObservedObject var appState: AppState
    @State private var showPDFCanvas: Bool = false

    var body: some View {
        VStack(spacing: 0) {
            readerHeader
            Divider()

            if appState.currentDocument?.sourceKind == .pdf, showPDFCanvas, let pdfURL = appState.activePDFURL {
                HSplitView {
                    PDFKitCanvasView(url: pdfURL, activePage: appState.activeBlock?.pageNumber)
                        .frame(minWidth: 340)
                    blocksScrollView
                        .frame(minWidth: 320)
                }
            } else {
                blocksScrollView
            }
        }
        .background(Color(nsColor: .textBackgroundColor))
    }

    private var readerHeader: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(appState.currentDocument?.title ?? "No Document Open")
                    .font(.headline)
                    .lineLimit(1)

                HStack(spacing: 8) {
                    if let doc = appState.currentDocument {
                        Text(doc.sourceKind.rawValue.uppercased())
                            .font(.system(size: 10, weight: .semibold))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.secondary.opacity(0.14), in: Capsule())
                    }

                    if let active = appState.activeBlock {
                        Text("Active Anchor: #\(active.index + 1)" + (active.pageNumber.map { " (Page \($0))" } ?? ""))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Spacer()

            if appState.currentDocument?.sourceKind == .pdf {
                Toggle("PDF Preview", isOn: $showPDFCanvas)
                    .toggleStyle(.switch)
                    .controlSize(.small)
            }

            Toggle("Scroll-Focus Anchor", isOn: $appState.followScrollAnchor)
                .toggleStyle(.switch)
                .controlSize(.small)
                .help("Automatically sets the top visible paragraph as the active voice anchor while scrolling")
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
        .background(.bar)
    }

    private var blocksScrollView: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    ForEach(appState.blocks) { block in
                        ReaderBlockRow(
                            block: block,
                            isActive: appState.activeBlock?.stableKey == block.stableKey,
                            noteCount: appState.noteCountsByKey[block.stableKey] ?? 0,
                            onSelect: {
                                appState.selectBlock(block)
                            }
                        )
                        .id(block.stableKey)
                        .onAppear { appState.blockDidAppear(block) }
                        .onDisappear { appState.blockDidDisappear(block) }
                    }
                }
                .padding(.horizontal, 36)
                .padding(.vertical, 28)
                .frame(maxWidth: 780, alignment: .leading)
                .frame(maxWidth: .infinity)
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

private struct ReaderBlockRow: View {
    let block: ReaderBlock
    let isActive: Bool
    let noteCount: Int
    let onSelect: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 4) {
                Text("#\(block.index + 1)")
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundStyle(isActive ? Color.accentColor : Color.secondary.opacity(0.6))

                if noteCount > 0 {
                    Label("\(noteCount)", systemImage: "waveform")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(Color.accentColor)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(Color.accentColor.opacity(0.14), in: Capsule())
                }
            }
            .frame(width: 46, alignment: .trailing)
            .padding(.top, 4)

            blockContent
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(isActive ? Color.accentColor.opacity(0.08) : Color.clear)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(isActive ? Color.accentColor.opacity(0.45) : Color.clear, lineWidth: 1.2)
                )
        }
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
                .textSelection(.enabled)

        case .code:
            Text(block.text)
                .font(.system(size: 13, design: .monospaced))
                .foregroundStyle(.primary)
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.secondary.opacity(0.09), in: RoundedRectangle(cornerRadius: 6))
                .textSelection(.enabled)

        case .blockquote:
            HStack(alignment: .top, spacing: 10) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color.accentColor.opacity(0.6))
                    .frame(width: 3)
                Text(block.text)
                    .font(.system(size: 15, design: .serif))
                    .italic()
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }

        case .listItem, .paragraph, .pdfPage:
            VStack(alignment: .leading, spacing: 4) {
                if let page = block.pageNumber {
                    Text("Page \(page)")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
                Text(block.text)
                    .font(.system(size: 15.5, weight: .regular))
                    .lineSpacing(5)
                    .foregroundStyle(.primary)
                    .textSelection(.enabled)
            }
        }
    }

    private func headingFont(level: Int) -> Font {
        switch level {
        case 1: return .system(size: 26, weight: .bold)
        case 2: return .system(size: 21, weight: .semibold)
        case 3: return .system(size: 17.5, weight: .semibold)
        default: return .system(size: 15.5, weight: .semibold)
        }
    }
}

struct PDFKitCanvasView: NSViewRepresentable {
    let url: URL
    let activePage: Int?

    func makeNSView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.document = PDFDocument(url: url)
        return view
    }

    func updateNSView(_ nsView: PDFView, context: Context) {
        if nsView.document?.documentURL != url {
            nsView.document = PDFDocument(url: url)
        }
        if let activePage,
           let doc = nsView.document,
           activePage >= 1,
           activePage <= doc.pageCount,
           let page = doc.page(at: activePage - 1),
           nsView.currentPage != page {
            nsView.go(to: page)
        }
    }
}
