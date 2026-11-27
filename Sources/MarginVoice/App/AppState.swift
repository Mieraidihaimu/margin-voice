import AppKit
import AVFoundation
import Combine
import Foundation
import MarginVoiceCore
import UniformTypeIdentifiers

@MainActor
public final class AppState: NSObject, ObservableObject, AVAudioPlayerDelegate {
    // MARK: - Services
    public let databaseManager: DatabaseManager
    public let store: MarginaliaStore
    private let anchorResolver = AnchorResolver()
    private let audioRecorder = AudioRecorder()
    private let hotkeyMonitor = HotkeyMonitor()
    private let transcriber = WhisperTranscriber()
    private lazy var hudController = FloatingHUDController(appState: self)

    // MARK: - Published Document & Reader State
    @Published public var documents: [DocumentRecord] = []
    @Published public var currentDocument: DocumentRecord?
    @Published public var blocks: [ReaderBlock] = []
    @Published public var selectedBlockKey: String?
    @Published public var visibleBlockKeys: [String] = []
    @Published public var followScrollAnchor: Bool = true
    @Published public var scrollTargetBlockKey: String?

    // MARK: - Marginalia State
    @Published public var anchoredNotes: [AnchoredNote] = []
    @Published public var noteCountsByKey: [String: Int] = [:]
    @Published public var showSidebar: Bool = true
    @Published public var filterNotesToActiveAnchor: Bool = false

    // MARK: - Recording & WhisperKit State
    @Published public var isRecording: Bool = false
    @Published public var isTranscribing: Bool = false
    @Published public var waveformLevels: [Float] = Array(repeating: 0.08, count: 24)
    @Published public var recordingDuration: TimeInterval = 0
    @Published public var whisperState: WhisperPipelineState = .idle
    @Published public var selectedModelName: String = WhisperTranscriber.defaultModelName
    @Published public var saveAudioClips: Bool = true
    @Published public var registeredHotkeys: [HotkeyBinding] = []

    // MARK: - UI State
    @Published public var isPasteSheetPresented: Bool = false
    @Published public var statusBanner: String?
    @Published public var errorMessage: String?
    @Published public var playingNoteId: String?

    private var recordingTimer: Timer?
    private var recordingStartedAt: Date?
    private var activeRecordingBlock: ReaderBlock?
    private var audioPlayer: AVAudioPlayer?
    private var pdfSourceURL: URL?

    public var activePDFURL: URL? { pdfSourceURL }

    public var activeBlock: ReaderBlock? {
        anchorResolver.resolveActiveBlock(
            blocks: blocks,
            selectedBlockKey: selectedBlockKey,
            visibleBlockKeys: visibleBlockKeys
        )
    }

    public var displayedNotes: [AnchoredNote] {
        guard filterNotesToActiveAnchor, let active = activeBlock else {
            return anchoredNotes
        }
        return anchoredNotes.filter { $0.anchor.stableKey == active.stableKey }
    }

    public override init() {
        do {
            let dbURL = try DatabaseManager.defaultDatabaseURL()
            self.databaseManager = try DatabaseManager(path: dbURL.path)
        } catch {
            // Fallback to in-memory database if Application Support is unavailable.
            self.databaseManager = try! DatabaseManager(path: nil)
            self.errorMessage = "Using temporary in-memory database: \(error.localizedDescription)"
        }
        self.store = MarginaliaStore(databaseManager: databaseManager)
        super.init()

        setupTranscriberCallback()
        setupHotkeys()
        loadInitialDocuments()
    }

    // MARK: - Setup

    private func setupTranscriberCallback() {
        Task { [weak self] in
            guard let self else { return }
            await self.transcriber.setStateHandler { [weak self] state in
                Task { @MainActor [weak self] in
                    self?.whisperState = state
                }
            }
        }
    }

    private func setupHotkeys() {
        hotkeyMonitor.onPress = { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.beginPushToTalk()
            }
        }
        hotkeyMonitor.onRelease = { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.endPushToTalk()
            }
        }
        registeredHotkeys = hotkeyMonitor.start()
    }

    private func loadInitialDocuments() {
        do {
            documents = try store.fetchDocuments()
            if let latest = documents.first {
                try loadExistingDocument(latest)
            } else {
                loadSampleArticle()
            }
        } catch {
            errorMessage = "Failed to load saved documents: \(error.localizedDescription)"
            loadSampleArticle()
        }
    }

    public func loadSampleArticle() {
        let sample = """
        # Designing Local-First Voice Marginalia

        Reading dense technical papers, RFCs, and source-code walkthroughs often triggers sharp questions or connections that evaporate the moment you switch windows to type a note.

        ## Why Paragraph-Level Anchoring Matters

        When notes are stored only at the document level, returning weeks later forces you to re-read whole pages just to reconstruct what sentence prompted your thought. Anchoring each spoken reaction directly to a deterministic paragraph ID keeps the source excerpt and your commentary inseparable.

        ## Zero-Friction Capture Loop

        Hold `Option–Space` (or `Control–Shift–Space`) while keeping your eyes on the text. Release to run on-device WhisperKit transcription and pin the note to the active paragraph.

        > Great reading tools disappear until the exact moment you have something to say.

        ## Exporting Portable Markdown

        Because everything lives locally in SQLite, exporting a `*-notes.md` summary compiles your notes grouped by section heading with blockquoted source excerpts—ready for Obsidian, Logseq, or git.
        """
        openParsedDocument(
            DocumentParser.parseText(
                sample,
                title: "Designing Local-First Voice Marginalia",
                sourceKind: .markdown
            )
        )
    }

    // MARK: - Document Loading

    public func openFilePanel() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        var types: [UTType] = [.plainText, .pdf]
        if let mdType = UTType(filenameExtension: "md") {
            types.append(mdType)
        }
        panel.allowedContentTypes = types

        if panel.runModal() == .OK, let url = panel.url {
            openFile(at: url)
        }
    }

    public func openFile(at url: URL) {
        do {
            let parsed = try DocumentParser.parseFile(at: url)
            pdfSourceURL = parsed.sourceKind == .pdf ? url : nil
            openParsedDocument(parsed)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func openPastedArticle(title: String, content: String) {
        pdfSourceURL = nil
        let parsed = DocumentParser.parseText(
            content,
            title: title.isEmpty ? nil : title,
            sourceKind: .pasted
        )
        openParsedDocument(parsed)
    }

    public func selectDocument(_ document: DocumentRecord) {
        do {
            try loadExistingDocument(document)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func loadExistingDocument(_ document: DocumentRecord) throws {
        if let path = document.filePath, FileManager.default.fileExists(atPath: path) {
            let url = URL(fileURLWithPath: path)
            let parsed = try DocumentParser.parseFile(at: url)
            pdfSourceURL = parsed.sourceKind == .pdf ? url : nil
            openParsedDocument(parsed)
            return
        }

        if let raw = document.rawContent {
            pdfSourceURL = nil
            let parsed = DocumentParser.parseText(
                raw,
                title: document.title,
                sourceKind: document.sourceKind,
                filePath: document.filePath
            )
            currentDocument = document
            blocks = parsed.blocks
            selectedBlockKey = blocks.first(where: { $0.kind != .heading })?.stableKey ?? blocks.first?.stableKey
            visibleBlockKeys = selectedBlockKey.map { [$0] } ?? []
            try refreshNotes()
        } else {
            errorMessage = "Source file is missing at \(document.filePath ?? "unknown path")."
        }
    }

    private func openParsedDocument(_ parsed: ParsedDocument) {
        do {
            let record = try store.upsertDocument(from: parsed)
            currentDocument = record
            blocks = parsed.blocks
            selectedBlockKey = blocks.first(where: { $0.kind != .heading })?.stableKey ?? blocks.first?.stableKey
            visibleBlockKeys = selectedBlockKey.map { [$0] } ?? []
            documents = try store.fetchDocuments()
            try refreshNotes()
            statusBanner = "Opened \"\(record.title)\" (\(blocks.count) anchorable blocks)"
        } catch {
            errorMessage = "Could not open document: \(error.localizedDescription)"
        }
    }

    // MARK: - Block Selection & Scroll Focus

    public func selectBlock(_ block: ReaderBlock) {
        selectedBlockKey = block.stableKey
    }

    public func jumpToAnchor(_ anchor: AnchorRecord) {
        if let matched = anchorResolver.matchAnchorToBlock(anchor: anchor, in: blocks) {
            selectedBlockKey = matched.stableKey
            scrollTargetBlockKey = matched.stableKey
        }
    }

    public func blockDidAppear(_ block: ReaderBlock) {
        if !visibleBlockKeys.contains(block.stableKey) {
            visibleBlockKeys.append(block.stableKey)
        }
        if followScrollAnchor {
            updateScrollFocusedAnchor()
        }
    }

    public func blockDidDisappear(_ block: ReaderBlock) {
        visibleBlockKeys.removeAll { $0 == block.stableKey }
        if followScrollAnchor {
            updateScrollFocusedAnchor()
        }
    }

    private func updateScrollFocusedAnchor() {
        let visibleSet = Set(visibleBlockKeys)
        if let topVisible = blocks.first(where: { visibleSet.contains($0.stableKey) && $0.kind != .heading })
            ?? blocks.first(where: { visibleSet.contains($0.stableKey) }) {
            selectedBlockKey = topVisible.stableKey
        }
    }

    // MARK: - Push-to-Talk & Transcription

    public func toggleRecording() {
        if isRecording {
            endPushToTalk()
        } else {
            beginPushToTalk()
        }
    }

    public func beginPushToTalk() {
        guard !isRecording, !isTranscribing else { return }
        guard currentDocument != nil else {
            errorMessage = "Open or paste a document before recording marginalia."
            return
        }
        guard let targetBlock = activeBlock else {
            errorMessage = "No active paragraph available to anchor this note."
            return
        }

        Task { [weak self] in
            guard let self else { return }
            let granted = await AudioRecorder.requestMicrophonePermission()
            guard granted else {
                self.errorMessage = AudioRecorderError.permissionDenied.localizedDescription
                return
            }

            do {
                self.activeRecordingBlock = targetBlock
                self.waveformLevels = Array(repeating: 0.08, count: 24)
                self.recordingDuration = 0
                self.recordingStartedAt = Date()

                try self.audioRecorder.startRecording { [weak self] level in
                    Task { @MainActor [weak self] in
                        guard let self, self.isRecording else { return }
                        var updated = self.waveformLevels
                        if !updated.isEmpty {
                            updated.removeFirst()
                        }
                        updated.append(max(0.08, min(1.0, level)))
                        self.waveformLevels = updated
                    }
                }

                self.isRecording = true
                self.hudController.show()

                self.recordingTimer?.invalidate()
                self.recordingTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
                    Task { @MainActor [weak self] in
                        guard let self, let start = self.recordingStartedAt, self.isRecording else { return }
                        self.recordingDuration = Date().timeIntervalSince(start)
                    }
                }
            } catch {
                self.activeRecordingBlock = nil
                self.isRecording = false
                self.errorMessage = "Failed to start recording: \(error.localizedDescription)"
            }
        }
    }

    public func endPushToTalk() {
        guard isRecording else { return }
        recordingTimer?.invalidate()
        recordingTimer = nil
        isRecording = false

        let targetBlock = activeRecordingBlock ?? activeBlock
        activeRecordingBlock = nil

        do {
            let recorded = try audioRecorder.stopRecording(saveClip: saveAudioClips)
            guard let doc = currentDocument, let block = targetBlock else {
                hudController.hide()
                return
            }

            isTranscribing = true
            let modelName = selectedModelName

            Task {
                do {
                    let result = try await transcriber.transcribe(
                        samples: recorded.samples,
                        modelName: modelName
                    )
                    _ = try store.createNote(
                        documentId: doc.id,
                        block: block,
                        transcript: result.text,
                        audioPath: recorded.audioFileURL?.path,
                        durationSeconds: recorded.durationSeconds,
                        whisperModel: result.model
                    )
                    try refreshNotes()
                    selectedBlockKey = block.stableKey
                    statusBanner = "Saved note on block #\(block.index + 1)"
                } catch {
                    errorMessage = error.localizedDescription
                }
                isTranscribing = false
                hudController.hide()
            }
        } catch {
            isTranscribing = false
            hudController.hide()
            errorMessage = "Failed to finish recording: \(error.localizedDescription)"
        }
    }

    public func preloadWhisperModel() {
        let model = selectedModelName
        Task {
            do {
                try await transcriber.prepareModel(modelName: model)
                statusBanner = "WhisperKit model \(model) ready on-device."
            } catch {
                errorMessage = "Model load failed: \(error.localizedDescription)"
            }
        }
    }

    // MARK: - Notes Management

    public func updateNote(_ note: NoteRecord, transcript: String) {
        do {
            _ = try store.updateNoteTranscript(noteId: note.id, transcript: transcript)
            try refreshNotes()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    public func deleteNote(_ note: NoteRecord) {
        do {
            if playingNoteId == note.id {
                stopPlayback()
            }
            if let path = note.audioPath {
                try? FileManager.default.removeItem(atPath: path)
            }
            try store.deleteNote(noteId: note.id)
            try refreshNotes()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func refreshNotes() throws {
        guard let doc = currentDocument else {
            anchoredNotes = []
            noteCountsByKey = [:]
            return
        }
        anchoredNotes = try store.fetchAnchoredNotes(documentId: doc.id)
        noteCountsByKey = try store.noteCountsByAnchorKey(documentId: doc.id)
    }

    // MARK: - Audio Clip Playback

    public func togglePlayback(for note: NoteRecord) {
        if playingNoteId == note.id {
            stopPlayback()
            return
        }
        guard let path = note.audioPath, FileManager.default.fileExists(atPath: path) else {
            errorMessage = "Audio clip is no longer available on disk."
            return
        }
        do {
            stopPlayback()
            let player = try AVAudioPlayer(contentsOf: URL(fileURLWithPath: path))
            player.delegate = self
            player.play()
            audioPlayer = player
            playingNoteId = note.id
        } catch {
            errorMessage = "Unable to play audio clip: \(error.localizedDescription)"
        }
    }

    public func stopPlayback() {
        audioPlayer?.stop()
        audioPlayer = nil
        playingNoteId = nil
    }

    nonisolated public func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor [weak self] in
            self?.playingNoteId = nil
            self?.audioPlayer = nil
        }
    }

    // MARK: - Markdown Export

    public func exportMarkdownPanel() {
        guard let doc = currentDocument else { return }

        let panel = NSSavePanel()
        panel.canCreateDirectories = true
        panel.nameFieldStringValue = MarkdownExporter.suggestedFilename(for: doc)
        if let mdType = UTType(filenameExtension: "md") {
            panel.allowedContentTypes = [mdType, .plainText]
        } else {
            panel.allowedContentTypes = [.plainText]
        }

        if panel.runModal() == .OK, let url = panel.url {
            let markdown = MarkdownExporter.export(document: doc, anchoredNotes: anchoredNotes)
            do {
                try markdown.write(to: url, atomically: true, encoding: .utf8)
                statusBanner = "Exported marginalia to \(url.lastPathComponent)"
            } catch {
                errorMessage = "Export failed: \(error.localizedDescription)"
            }
        }
    }
}
