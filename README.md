# MarginVoice

A local-first macOS app for hands-free, paragraph-anchored voice marginalia while reading technical articles, Markdown, or PDFs.

## Features (v1)

- **Distraction-Free Reader (`Reader/`):** Opens local Markdown, plain-text, PDF, or pasted articles. Breaks documents into deterministically anchored blocks with click selection and optional scroll-focus tracking (plus optional PDF preview split view via PDFKit).
- **Global Push-to-Talk & Floating HUD (`Audio/`):** Hold `Option–Space` (or `Control–Shift–Space`) globally via Carbon hotkeys, or use the toolbar/menu toggle, to capture 16 kHz mono audio via `AVAudioEngine` with a floating waveform pill (`NSPanel`).
- **On-Device Transcription (`Transcription/`):** Transcribes recorded audio locally via `WhisperKit` (no cloud APIs) and pins the note to the active paragraph or PDF page/block.
- **Local SQLite Persistence (`Storage/`):** Stores `documents`, `anchors`, and `notes` in SQLite via `GRDB.swift`.
- **Collapsible Inspector & Export (`Export/`, `App/`):** View, jump-to-anchor, edit, play back optional `.wav` clips, delete notes, and export structured `*-notes.md` summaries grouped by section with blockquoted source excerpts.

## Project Layout

```
margin-voice/
├── Package.swift
├── Sources/
│   ├── MarginVoiceCore/
│   │   ├── Models/Models.swift
│   │   ├── Storage/
│   │   │   ├── DatabaseManager.swift
│   │   │   └── MarginaliaStore.swift
│   │   ├── Reader/
│   │   │   ├── DocumentParser.swift
│   │   │   └── AnchorResolver.swift
│   │   ├── Audio/
│   │   │   ├── AudioRecorder.swift
│   │   │   └── HotkeyMonitor.swift
│   │   ├── Transcription/
│   │   │   └── WhisperTranscriber.swift
│   │   └── Export/
│   │       └── MarkdownExporter.swift
│   └── MarginVoice/
│       └── App/
│           ├── MarginVoiceApp.swift
│           ├── AppState.swift
│           ├── ReaderView.swift
│           ├── FloatingWaveformHUD.swift
│           ├── MarginaliaSidebarView.swift
│           └── PasteArticleSheet.swift
└── Tests/
    └── MarginVoiceCoreTests/
```

## Build & Run

### macOS App
```bash
swift build
swift test
swift run MarginVoice
```

### iOS App (iPhone & iPad)
Open `MarginVoice.xcodeproj` in Xcode, select the **MarginVoiceiOS** scheme, choose an iOS Simulator or your iPhone/iPad, and press Run (`Cmd+R`). Or build from the terminal:
```bash
xcodebuild -project MarginVoice.xcodeproj -scheme MarginVoiceiOS -destination 'generic/platform=iOS Simulator' build
```
