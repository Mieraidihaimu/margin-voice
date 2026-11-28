# MarginVoice

A local-first macOS & iOS voice companion for guided thinking, worry management, and emotional discovery—powered by on-device **WhisperKit** transcription and local **SQLite** (`GRDB`).

## Features

- **7 Evidence-Based Frameworks (`Frameworks/`):**
  - *Worry Management:* **CBT Thought Record**, **Decatastrophizing & Control Audit**
  - *Emotional Discovery:* **RAIN Emotional Check-In**, **Affect Labeling & Values**
  - *Structured Thinking:* **Pre-Mortem & Second-Order**, **First Principles Decomposition**
  - *Daily Clarity:* **Evening Brain Dump & Review**
- **Step-by-Step Voice Articulation (`Audio/`, `Transcription/`):**
  - **macOS:** Hold `Option–Space` (or `Control–Shift–Space`) globally or use the toolbar Push-to-Talk button with a floating waveform HUD (`NSPanel`).
  - **iOS:** Hold the thumb-zone **Mic Pill** (or tap-to-toggle for hands-free speaking) with live waveform bars and haptic feedback.
  - Append multiple voice takes per step, focus specific exploration questions, edit transcripts inline, and play back optional `.wav` clips.
- **Timeline Visualizations (`App/`, `iOS/`):**
  - **Intra-Session Timeline Spine:** Visualizes completed, active (audio-reactive), and upcoming framework steps.
  - **Longitudinal Timeline & Emotional Shift Chart:** Native `Swift Charts` visualization tracking `Pre → Post` emotional intensity shifts across sessions, filterable by category and relief delta.
- **Portable Markdown Export (`Export/`):** Exports sessions with YAML frontmatter, exploration prompts, and key takeaways to `.md` files.

## Build & Run

### macOS App & Tests
```bash
swift build
swift test
swift run MarginVoice
```

### iOS App (iPhone & iPad)
Open `MarginVoice.xcodeproj` in Xcode, select the **MarginVoiceiOS** scheme, choose an iOS Simulator or device, and press Run (`Cmd+R`), or build via CLI:
```bash
xcodebuild -project MarginVoice.xcodeproj -scheme MarginVoiceiOS -destination 'generic/platform=iOS Simulator' build
```
