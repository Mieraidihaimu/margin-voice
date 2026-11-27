import AVFoundation
import Foundation
import MarginVoiceCore
import SwiftUI
import UIKit

@MainActor
final class IOSAppState: NSObject, ObservableObject, AVAudioPlayerDelegate {
    let databaseManager: DatabaseManager
    let store: MarginaliaStore
    private let anchorResolver = AnchorResolver()
    private let audioRecorder = AudioRecorder()
    private let transcriber = WhisperTranscriber()

    @Published var documents: [DocumentRecord] = []
    @Published var currentDocument: DocumentRecord?
    @Published var blocks: [ReaderBlock] = []
    @Published var selectedBlockKey: String?
    @Published var visibleBlockKeys: [String] = []
    @Published var followScrollAnchor: Bool = true
    @Published var scrollTargetBlockKey: String?

    @Published var anchoredNotes: [AnchoredNote] = []
    @Published var noteCountsByKey: [String: Int] = [:]
    @Published var filterNotesToActiveAnchor: Bool = false

    @Published var isRecording: Bool = false
    @Published var isTranscribing: Bool = false
    @Published var waveformLevels: [Float] = Array(repeating: 0.1, count: 20)
    @Published var recordingDuration: TimeInterval = 0
    @Published var whisperState: WhisperPipelineState = .idle
    @Published var selectedModelName: String = "openai_whisper-tiny.en"
    @Published var saveAudioClips: Bool = true

    @Published var isLibraryPresented: Bool = false
    @Published var isMarginaliaPresented: Bool = false
    @Published var isPasteSheetPresented: Bool = false
    @Published var isFileImporterPresented: Bool = false
    @Published var isSettingsPresented: Bool = false
    @Published var errorMessage: String?
    @Published var statusToast: String?
    @Published var playingNoteId: String?

    private var recordingTimer: Timer?
    private var recordingStartedAt: Date?
    private var activeRecordingBlock: ReaderBlock?
    private var audioPlayer: AVAudioPlayer?
    private var pdfSourceURL: URL?

    var activePDFURL: URL? { pdfSourceURL }

    var activeBlock: ReaderBlock? {
        anchorResolver.resolveActiveBlock(
            blocks: blocks,
            selectedBlockKey: selectedBlockKey,
            visibleBlockKeys: visibleBlockKeys
        )
    }

    var displayedNotes: [AnchoredNote] {
        guard filterNotesToActiveAnchor, let active = activeBlock else {
            return anchoredNotes
        }
        return anchoredNotes.filter { $0.anchor.stableKey == active.stableKey }
    }

    override init() {
        do {
            let dbURL = try DatabaseManager.defaultDatabaseURL()
            self.databaseManager = try DatabaseManager(path: dbURL.path)
        } catch {
            self.databaseManager = try! DatabaseManager(path: nil)
            self.errorMessage = "Using temporary in-memory database: \(error.localizedDescription)"
        }
        self.store = MarginaliaStore(databaseManager: databaseManager)
        super.init()

        setupTranscriberCallback()
        loadInitialDocuments()
    }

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

    func loadSampleArticle() {
        let sample = """
        # Reading & Thinking Out Loud on iOS

        Reading long technical essays or PDFs on an iPhone or iPad makes typing marginalia awkward. Holding a button to speak a quick thought keeps you in flow.

        ## Paragraph-Anchored Capture

        Tap any paragraph to lock your active anchor, or leave Follow Scroll enabled so the top visible block stays selected as you read.

        > Great reading tools stay invisible until the exact moment you have something to say.

        ## Private On-Device WhisperKit

        When you release the microphone button, WhisperKit transcribes your recording locally on-device and saves both the text and optional clip in SQLite.

        ## Markdown Export Anywhere

        Tap Marginalia and hit Share Markdown to export your notes grouped by section heading with blockquoted excerpts directly to Files, Obsidian, or AirDrop.
        """
        openParsedDocument(
            DocumentParser.parseText(
                sample,
                title: "Reading & Thinking Out Loud on iOS",
                sourceKind: .markdown
            )
        )
    }

    // MARK: - Document Opening & Importing

    func importFile(from securityScopedURL: URL) {
        let accessed = securityScopedURL.startAccessingSecurityScopedResource()
        defer {
            if accessed {
                securityScopedURL.stopAccessingSecurityScopedResource()
            }
        }

        do {
            let localCopyURL = try copyIntoImportedDocs(securityScopedURL)
            let parsed = try DocumentParser.parseFile(at: localCopyURL)
            pdfSourceURL = parsed.sourceKind == .pdf ? localCopyURL : nil
            openParsedDocument(parsed)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func openPastedArticle(title: String, content: String) {
        pdfSourceURL = nil
        let parsed = DocumentParser.parseText(
            content,
            title: title.isEmpty ? nil : title,
            sourceKind: .pasted
        )
        openParsedDocument(parsed)
    }

    func selectDocument(_ document: DocumentRecord) {
        do {
            try loadExistingDocument(document)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func deleteDocument(_ document: DocumentRecord) {
        do {
            try store.deleteDocument(documentId: document.id)
            documents = try store.fetchDocuments()
            if currentDocument?.id == document.id {
                if let next = documents.first {
                    try loadExistingDocument(next)
                } else {
                    loadSampleArticle()
                }
            }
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
            errorMessage = "Source file is missing."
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
        } catch {
            errorMessage = "Could not open document: \(error.localizedDescription)"
        }
    }

    private func copyIntoImportedDocs(_ sourceURL: URL) throws -> URL {
        let appSupport = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let docsDir = appSupport
            .appendingPathComponent("MarginVoice", isDirectory: true)
            .appendingPathComponent("ImportedDocs", isDirectory: true)
        try FileManager.default.createDirectory(at: docsDir, withIntermediateDirectories: true)

        let destination = docsDir.appendingPathComponent(sourceURL.lastPathComponent)
        if FileManager.default.fileExists(atPath: destination.path) {
            try FileManager.default.removeItem(at: destination)
        }
        try FileManager.default.copyItem(at: sourceURL, to: destination)
        return destination
    }

    // MARK: - Anchor Selection

    func selectBlock(_ block: ReaderBlock) {
        selectedBlockKey = block.stableKey
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    func jumpToAnchor(_ anchor: AnchorRecord) {
        if let matched = anchorResolver.matchAnchorToBlock(anchor: anchor, in: blocks) {
            selectedBlockKey = matched.stableKey
            scrollTargetBlockKey = matched.stableKey
            isMarginaliaPresented = false
        }
    }

    func blockDidAppear(_ block: ReaderBlock) {
        if !visibleBlockKeys.contains(block.stableKey) {
            visibleBlockKeys.append(block.stableKey)
        }
        if followScrollAnchor {
            updateScrollFocusedAnchor()
        }
    }

    func blockDidDisappear(_ block: ReaderBlock) {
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

    // MARK: - Voice Capture & WhisperKit

    func toggleRecording() {
        if isRecording {
            endPushToTalk()
        } else {
            beginPushToTalk()
        }
    }

    func beginPushToTalk() {
        guard !isRecording, !isTranscribing else { return }
        guard currentDocument != nil else {
            errorMessage = "Open or paste an article before recording a note."
            return
        }
        guard let targetBlock = activeBlock else {
            errorMessage = "Select a paragraph to anchor this voice note."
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
                self.waveformLevels = Array(repeating: 0.1, count: 20)
                self.recordingDuration = 0
                self.recordingStartedAt = Date()

                try self.audioRecorder.startRecording { [weak self] level in
                    Task { @MainActor [weak self] in
                        guard let self, self.isRecording else { return }
                        var updated = self.waveformLevels
                        if !updated.isEmpty {
                            updated.removeFirst()
                        }
                        updated.append(max(0.1, min(1.0, level)))
                        self.waveformLevels = updated
                    }
                }

                self.isRecording = true
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()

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

    func endPushToTalk() {
        guard isRecording else { return }
        recordingTimer?.invalidate()
        recordingTimer = nil
        isRecording = false
        UIImpactFeedbackGenerator(style: .light).impactOccurred()

        let targetBlock = activeRecordingBlock ?? activeBlock
        activeRecordingBlock = nil

        do {
            let recorded = try audioRecorder.stopRecording(saveClip: saveAudioClips)
            guard let doc = currentDocument, let block = targetBlock else { return }

            isTranscribing = true
            let modelName = selectedModelName

            Task { [weak self] in
                guard let self else { return }
                do {
                    let result = try await self.transcriber.transcribe(
                        samples: recorded.samples,
                        modelName: modelName
                    )
                    _ = try self.store.createNote(
                        documentId: doc.id,
                        block: block,
                        transcript: result.text,
                        audioPath: recorded.audioFileURL?.path,
                        durationSeconds: recorded.durationSeconds,
                        whisperModel: result.model
                    )
                    try self.refreshNotes()
                    self.selectedBlockKey = block.stableKey
                    self.showToast("Saved note on #\(block.index + 1)")
                } catch {
                    self.errorMessage = error.localizedDescription
                }
                self.isTranscribing = false
            }
        } catch {
            isTranscribing = false
            errorMessage = "Failed to finish recording: \(error.localizedDescription)"
        }
    }

    func preloadWhisperModel() {
        let model = selectedModelName
        Task { [weak self] in
            guard let self else { return }
            do {
                try await self.transcriber.prepareModel(modelName: model)
                self.showToast("WhisperKit ready (\(model))")
            } catch {
                self.errorMessage = "Model load failed: \(error.localizedDescription)"
            }
        }
    }

    // MARK: - Notes & Playback

    func updateNote(_ note: NoteRecord, transcript: String) {
        do {
            _ = try store.updateNoteTranscript(noteId: note.id, transcript: transcript)
            try refreshNotes()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func deleteNote(_ note: NoteRecord) {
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

    func togglePlayback(for note: NoteRecord) {
        if playingNoteId == note.id {
            stopPlayback()
            return
        }
        guard let path = note.audioPath, FileManager.default.fileExists(atPath: path) else {
            errorMessage = "Audio clip is unavailable."
            return
        }
        do {
            stopPlayback()
            try AudioRecorder.configureAudioSessionForPlayback()
            let player = try AVAudioPlayer(contentsOf: URL(fileURLWithPath: path))
            player.delegate = self
            player.play()
            audioPlayer = player
            playingNoteId = note.id
        } catch {
            errorMessage = "Unable to play audio clip: \(error.localizedDescription)"
        }
    }

    func stopPlayback() {
        audioPlayer?.stop()
        audioPlayer = nil
        playingNoteId = nil
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor [weak self] in
            self?.playingNoteId = nil
            self?.audioPlayer = nil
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

    // MARK: - Export

    func exportMarkdownFileURL() -> URL? {
        guard let doc = currentDocument else { return nil }
        let markdown = MarkdownExporter.export(document: doc, anchoredNotes: anchoredNotes)
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(MarkdownExporter.suggestedFilename(for: doc))
        try? markdown.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    private func showToast(_ message: String) {
        statusToast = message
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(2.5))
            if self?.statusToast == message {
                self?.statusToast = nil
            }
        }
    }
}
