<p align="center">
  <img src="docs/screenshots/app-icon.png" width="110" alt="MarginVoice App Icon" style="border-radius: 24px;" />
</p>

<h1 align="center">MarginVoice</h1>

<p align="center">
  <strong>Local-first macOS &amp; iOS companion for voice-guided thinking, worry management, and emotional discovery.</strong><br/>
  On-device transcription via <strong>WhisperKit</strong> · Local persistence via <strong>SQLite (GRDB)</strong> · Native <strong>SwiftUI + Swift Charts</strong>
</p>

---

## Screenshots

<table>
  <tr>
    <td align="center"><strong>1. Frameworks Gallery</strong></td>
    <td align="center"><strong>2. Step-by-Step Timeline</strong></td>
    <td align="center"><strong>3. Emotional Shift &amp; History</strong></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/screenshots/ios-frameworks.png" width="260" alt="Frameworks Gallery" /></td>
    <td align="center"><img src="docs/screenshots/ios-session.png" width="260" alt="Active Session Timeline" /></td>
    <td align="center"><img src="docs/screenshots/ios-timeline.png" width="260" alt="Longitudinal Timeline and Intensity Shift Chart" /></td>
  </tr>
</table>

---

## Why MarginVoice?

Typing out anxious spirals, murky feelings, or half-formed decisions often breaks your train of thought. **MarginVoice** lets you pick a structured cognitive framework and **talk through it step by step** along a visual timeline—answering focused exploration questions out loud while keeping every recording and transcript 100% private on-device.

## Built-In Frameworks (18 Evidence-Based Protocols)

| Category | Framework | Steps | Purpose |
| :--- | :--- | :--- | :--- |
| **Worry Management** | **CBT Thought Record** | `Context → Catch → Audit → Reframe → Action` | Interrupt catastrophic spirals by separating objective facts from automatic interpretations. |
| **Worry Management** | **Decatastrophizing & Control Audit** | `Expose → Calibrate → Resilience → Boundary → Close` | Shrink vague dread into a concrete survival plan and isolate what is within your control. |
| **Worry Management** | **Cognitive Defusion & Story Stripping** | `Vent → Separate → Defuse → Label → Step` | Dissolve sticky rumination, dread, or shame by separating bare facts from the mind's commentary. |
| **Stress Reset** | **Somatic Vocal Reset** | `Release → Soften → Tone → Ground` | Down-regulate acute fight-or-flight stress using breath, vocal toning, and physical orientation. |
| **Stress Reset** | **Midday Overwhelm Triage** | `Unload → Triage → Focus → Move` | Break acute daytime overload by dumping open loops, cutting non-essentials, and picking one move. |
| **Emotional Discovery** | **RAIN Emotional Check-In** | `Notice → Soften → Explore → Care` | Shift from reactivity to curiosity through mindful recognition, body awareness, and care. |
| **Emotional Discovery** | **Affect Labeling & Values** | `Name → Pinpoint → Uncover → Align → Commit` | Translate vague frustration into granular emotions, core needs, and values-aligned boundaries. |
| **Emotional Discovery** | **IFS Parts Unblending** | `Find → Unblend → Listen → Lead` | Dissolve inner conflict or self-criticism by separating from a reactive part and hearing what it protects. |
| **Emotional Discovery** | **NVC Friction & Self-Empathy** | `Discharge → Strip → Uncover → Ask` | Transform interpersonal anger or resentment into unmet needs and a doable boundary or request. |
| **Structured Thinking** | **Pre-Mortem & Second-Order** | `Define → Pre-Mortem → Forecast → De-Risk → Decide` | Stress-test decisions before committing by surfacing blind spots and downstream ripples. |
| **Structured Thinking** | **First Principles Decomposition** | `Problem → Question → Fundamentals → Synthesize` | Strip inherited assumptions down to bedrock truths and rebuild from scratch. |
| **Structured Thinking** | **10-10-10 Temporal Distancing** | `Frame → Zoom In → Zoom Mid → Zoom Out → Decide` | Break decision paralysis and short-term bias by zooming out across 10 minutes, months, and years. |
| **Structured Thinking** | **Inversion & Anti-Goal Audit** | `Anchor → Invert → Audit → Eliminate` | Unlock stuck goals or burnout patterns by naming how to guarantee failure and cutting those traps. |
| **Idea Exploration** | **Seed Unpacking** | `Capture → Friction → Scope → Signal` | Turn a half-formed hunch or passing observation into a concrete, articulated idea with clear edges. |
| **Idea Exploration** | **Lateral Collision** | `Baseline → Analogy → Flip → Edge → Synthesize` | Push past the obvious version of an idea using cross-domain analogies and radical constraints. |
| **Idea Exploration** | **Thesis & Steelman Critique** | `Thesis → Premise → Steelman → Refine → Evidence` | Stress-test a claim or bet by voicing its sharpest counter-case and naming a disproof signal. |
| **Idea Exploration** | **Minimum Viable Bet** | `Essence → Trim → Build → Commit` | Shrink a sprawling concept into the smallest time-boxed prototype or experiment you can ship. |
| **Daily Clarity** | **Evening Brain Dump & Review** | `Unload → Reflect → Contain → Close` | Empty open loops at the end of the day so your nervous system can switch off cleanly. |

---

## Core Capabilities

- **Voice-First Step Articulation:**
  - **macOS:** Hold `Option–Space` (or `Control–Shift–Space`) globally or use the toolbar toggle to record via `AVAudioEngine` with a floating waveform HUD (`NSPanel`).
  - **iOS:** Use the thumb-zone **Hold-to-Speak** mic pill (or tap-to-toggle for hands-free speaking) with live audio-reactive timeline nodes and haptic feedback.
  - Record multiple takes per step, pin specific exploration questions, edit transcripts inline, and play back optional `.wav` clips.
- **Timeline Visualizations:**
  - **Intra-Session Spine:** Completed steps collapse into 2-line summaries, the active step pulses with your microphone's live RMS level, and upcoming steps show the remaining arc.
  - **Longitudinal Shift Chart:** Native `Swift Charts` visualization plotting **Pre → Post** emotional intensity (`1–10`) across sessions, filterable by category and high relief (`Δ ≥ 2`).
- **100% Local & Exportable:**
  - On-device **WhisperKit** transcription (`tiny.en`, `base.en`, `small.en`) and local **SQLite** (`GRDB`) storage.
  - Export any session to structured **Markdown** with YAML frontmatter, key takeaways, exploration prompts, and timestamped voice entries.

---

## Project Layout

```text
margin-voice/
├── Package.swift                        # Cross-platform SwiftPM package (macOS 14+ / iOS 17+)
├── MarginVoice.xcodeproj                # Xcode project for MarginVoiceiOS (iPhone & iPad)
├── Sources/
│   ├── MarginVoiceCore/
│   │   ├── Frameworks/                  # FrameworkCatalog (18 protocols) & models
│   │   ├── Storage/                     # SQLite migrations (DatabaseManager) & SessionStore
│   │   ├── Audio/                       # AVAudioEngine 16 kHz capture & macOS global hotkeys
│   │   ├── Transcription/               # On-device WhisperKit actor
│   │   └── Export/                      # SessionMarkdownExporter (YAML frontmatter + takeaway)
│   └── MarginVoice/                     # Native macOS app (AppKit HUD + SwiftUI split timeline)
├── iOS/MarginVoiceiOS/                  # Native iOS/iPadOS app + Assets.xcassets (AppIcon)
├── Tests/MarginVoiceCoreTests/          # XCTest suite
└── docs/screenshots/                    # App icon and simulator screenshots
```

---

## Build & Run

### macOS App & Tests
```bash
swift build
swift test
swift run MarginVoice
```

### iOS App (iPhone & iPad)
Open `MarginVoice.xcodeproj` in Xcode, select the **MarginVoiceiOS** scheme, choose an iOS Simulator or your device, and press Run (`Cmd+R`), or build via CLI:
```bash
xcodebuild -project MarginVoice.xcodeproj -scheme MarginVoiceiOS -destination 'generic/platform=iOS Simulator' build
```
