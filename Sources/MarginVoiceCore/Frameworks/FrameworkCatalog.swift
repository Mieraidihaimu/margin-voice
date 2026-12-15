import Foundation

public enum FrameworkCatalog {
    public static func framework(withId id: String) -> ThinkingFramework? {
        all.first { $0.id == id }
    }

    public static func frameworks(in category: FrameworkCategory) -> [ThinkingFramework] {
        all.filter { $0.category == category }
    }

    public static func filtered(
        filter: FrameworkPickerFilter = .all,
        query: String = "",
        pinnedIds: [String] = [],
        usageStats: [String: FrameworkUsageStats] = [:]
    ) -> [ThinkingFramework] {
        let base: [ThinkingFramework]
        switch filter {
        case .all:
            base = all
        case .pinned:
            let pinnedSet = Set(pinnedIds)
            let byId = Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) })
            let ordered = pinnedIds.compactMap { byId[$0] }
            let remaining = all.filter { pinnedSet.contains($0.id) && !ordered.contains($0) }
            base = ordered + remaining
        case .recent:
            base = all
                .filter { usageStats[$0.id]?.lastUsedAt != nil }
                .sorted {
                    (usageStats[$0.id]?.lastUsedAt ?? .distantPast) > (usageStats[$1.id]?.lastUsedAt ?? .distantPast)
                }
        case .quick:
            base = all.filter { $0.estimatedMinutes <= 5 }
        case .category(let category):
            base = frameworks(in: category)
        }

        let terms = searchTerms(query)
        guard !terms.isEmpty else { return base }
        var results = base.filter { matches($0, terms: terms) }
        if filter == .all,
           let exactMatch = results.firstIndex(where: { searchTerms($0.name) == terms }) {
            let framework = results.remove(at: exactMatch)
            results.insert(framework, at: 0)
        }
        return results
    }

    public static func count(
        for filter: FrameworkPickerFilter,
        pinnedIds: [String],
        usageStats: [String: FrameworkUsageStats]
    ) -> Int {
        filtered(filter: filter, query: "", pinnedIds: pinnedIds, usageStats: usageStats).count
    }

    public static func matches(_ framework: ThinkingFramework, query: String) -> Bool {
        matches(framework, terms: searchTerms(query))
    }

    private static func searchTerms(_ query: String) -> [String] {
        normalizedSearchText(query)
            .split(whereSeparator: { $0.isWhitespace })
            .map { $0.trimmingCharacters(in: .punctuationCharacters) }
            .filter { !$0.isEmpty }
    }

    private static func normalizedSearchText(_ text: String) -> String {
        text.lowercased().replacingOccurrences(of: "’", with: "'")
    }

    private static func matches(_ framework: ThinkingFramework, terms: [String]) -> Bool {
        let searchableText = normalizedSearchText(([
            framework.name,
            framework.purpose,
            framework.category.displayName
        ] + framework.triggerKeywords
          + framework.steps.flatMap { [$0.roleBadge, $0.title] })
            .joined(separator: " "))

        return terms.allSatisfy { searchableText.contains($0) }
    }

    public static let all: [ThinkingFramework] = [
        cbtThoughtRecord,
        decatastrophizingAudit,
        cognitiveDefusion,
        somaticVocalReset,
        middayOverwhelmTriage,
        rainEmotionalCheckIn,
        affectLabelingValues,
        ifsPartsUnblending,
        nvcFrictionSelfEmpathy,
        preMortemSecondOrder,
        firstPrinciples,
        temporalDistancing101010,
        inversionAntiGoalAudit,
        seedUnpacking,
        lateralCollision,
        thesisSteelmanCritique,
        minimumViableBet,
        eveningBrainDump,
        love,
        hate,
        jealousy,
        disappointment,
        fear,
        wonder
    ]

    // MARK: - 1. CBT Thought Record
    public static let cbtThoughtRecord = ThinkingFramework(
        id: "cbt-thought-record",
        name: "CBT Thought Record",
        category: .worryManagement,
        purpose: "Interrupt catastrophic spirals by separating objective facts from automatic interpretations.",
        estimatedMinutes: 6,
        iconName: "scalemass",
        triggerKeywords: ["spiral", "anxious", "catastrophize", "overthinking", "what if", "worry", "automatic thought", "panic"],
        steps: [
            FrameworkStepTemplate(
                id: "cbt-1",
                stepNumber: 1,
                title: "The Trigger",
                roleBadge: "Context",
                explorationQuestions: [
                    "What specific event, message, or thought kicked this off?",
                    "Who was involved, and what was happening right before?"
                ],
                articulationCue: "Just describe the raw facts of what happened, like a camera saw it."
            ),
            FrameworkStepTemplate(
                id: "cbt-2",
                stepNumber: 2,
                title: "Automatic Thought",
                roleBadge: "Catch",
                explorationQuestions: [
                    "What is the loudest story or prediction running in your head right now?",
                    "If this worry were a news headline, what would it say?"
                ],
                articulationCue: "Say the unfiltered thought out loud—even if it sounds irrational."
            ),
            FrameworkStepTemplate(
                id: "cbt-3",
                stepNumber: 3,
                title: "Evidence Check",
                roleBadge: "Audit",
                explorationQuestions: [
                    "What hard facts actually support this thought?",
                    "What facts or past experiences contradict it?"
                ],
                articulationCue: "Play defense attorney against the worry for 30 seconds."
            ),
            FrameworkStepTemplate(
                id: "cbt-4",
                stepNumber: 4,
                title: "Balanced View",
                roleBadge: "Reframe",
                explorationQuestions: [
                    "If a close friend told you this exact story, what grounded perspective would you offer them?",
                    "What is a more realistic middle ground?"
                ],
                articulationCue: "Try phrasing a steadier, more accurate version of the situation."
            ),
            FrameworkStepTemplate(
                id: "cbt-5",
                stepNumber: 5,
                title: "Grounded Next Step",
                roleBadge: "Action",
                explorationQuestions: [
                    "What is one small, concrete thing you can do in the next hour?",
                    "Or what part can you consciously choose to put down right now?"
                ],
                articulationCue: "Name your next move, or state what you are letting go of."
            )
        ]
    )

    // MARK: - 2. Decatastrophizing & Control Audit
    public static let decatastrophizingAudit = ThinkingFramework(
        id: "decatastrophizing-control-audit",
        name: "Decatastrophizing & Control Audit",
        category: .worryManagement,
        purpose: "Shrink vague dread into a concrete survival plan and isolate what is actually within your control.",
        estimatedMinutes: 6,
        iconName: "scope",
        triggerKeywords: ["worst case", "dread", "control", "helpless", "fear", "disaster", "uncertain", "doom"],
        steps: [
            FrameworkStepTemplate(
                id: "decat-1",
                stepNumber: 1,
                title: "Name the Worst Case",
                roleBadge: "Expose",
                explorationQuestions: [
                    "What is the absolute worst-case scenario you are quietly dreading?",
                    "What makes that outcome feel so threatening?"
                ],
                articulationCue: "Drag the monster into the light—say the worst case out loud."
            ),
            FrameworkStepTemplate(
                id: "decat-2",
                stepNumber: 2,
                title: "Probability & Reality",
                roleBadge: "Calibrate",
                explorationQuestions: [
                    "Realistically, what are the odds of that exact worst case happening?",
                    "What is the most likely outcome instead?"
                ],
                articulationCue: "Estimate the real odds, then describe the boring, likely version."
            ),
            FrameworkStepTemplate(
                id: "decat-3",
                stepNumber: 3,
                title: "Coping & Survival Plan",
                roleBadge: "Resilience",
                explorationQuestions: [
                    "Even if the worst case did happen, how would you handle the first 48 hours?",
                    "Who or what resources would help you recover?"
                ],
                articulationCue: "Walk through how you'd actually survive and adapt if it occurred."
            ),
            FrameworkStepTemplate(
                id: "decat-4",
                stepNumber: 4,
                title: "Circle of Control",
                roleBadge: "Boundary",
                explorationQuestions: [
                    "Which pieces of this situation are 100% outside your control right now?",
                    "Which 1–2 levers are directly in your hands?"
                ],
                articulationCue: "Separate what you can steer from what you have to accept."
            ),
            FrameworkStepTemplate(
                id: "decat-5",
                stepNumber: 5,
                title: "Containment",
                roleBadge: "Close",
                explorationQuestions: [
                    "When is the next scheduled time you actually need to think about this?",
                    "Can you park it until then?"
                ],
                articulationCue: "Set a time to revisit this, then consciously close the mental tab."
            )
        ]
    )

    // MARK: - 3. RAIN Emotional Check-In
    public static let rainEmotionalCheckIn = ThinkingFramework(
        id: "rain-emotional-check-in",
        name: "RAIN Emotional Check-In",
        category: .emotionalDiscovery,
        purpose: "Move through difficult or murky emotions using mindfulness—shifting from reactivity to curiosity.",
        estimatedMinutes: 5,
        iconName: "cloud.rain",
        triggerKeywords: ["murky", "sad", "heavy", "emotion", "mindfulness", "self compassion", "triggered", "feelings"],
        steps: [
            FrameworkStepTemplate(
                id: "rain-1",
                stepNumber: 1,
                title: "Recognize",
                roleBadge: "Notice",
                explorationQuestions: [
                    "What emotion, mood, or mental weather is most present right now?",
                    "If you had to give it a single word, what is it?"
                ],
                articulationCue: "Pause, take one breath, and name what is here right now."
            ),
            FrameworkStepTemplate(
                id: "rain-2",
                stepNumber: 2,
                title: "Allow",
                roleBadge: "Soften",
                explorationQuestions: [
                    "Can you let this feeling sit here for two minutes without fixing, judging, or arguing with it?",
                    "Where do you notice yourself resisting it?"
                ],
                articulationCue: "Acknowledge that it's okay for this feeling to exist right now."
            ),
            FrameworkStepTemplate(
                id: "rain-3",
                stepNumber: 3,
                title: "Investigate",
                roleBadge: "Explore",
                explorationQuestions: [
                    "Where do you feel this physically in your body (chest, jaw, stomach)?",
                    "What unmet need or unspoken fear is underneath it?"
                ],
                articulationCue: "Scan your body and speak what this feeling is trying to protect."
            ),
            FrameworkStepTemplate(
                id: "rain-4",
                stepNumber: 4,
                title: "Nurture",
                roleBadge: "Care",
                explorationQuestions: [
                    "What does the stressed or hurting part of you need to hear right now?",
                    "What is one kind, low-effort thing you can do for yourself next?"
                ],
                articulationCue: "Offer yourself one grounded sentence of reassurance or care."
            )
        ]
    )

    // MARK: - 4. Affect Labeling & Values Alignment
    public static let affectLabelingValues = ThinkingFramework(
        id: "affect-labeling-values",
        name: "Affect Labeling & Values",
        category: .emotionalDiscovery,
        purpose: "Translate vague frustration or overwhelm into granular emotions, core needs, and values-aligned boundaries.",
        estimatedMinutes: 6,
        iconName: "heart.circle",
        triggerKeywords: ["frustrated", "resentment", "needs", "values", "boundary", "irritated", "uneasy", "mood"],
        steps: [
            FrameworkStepTemplate(
                id: "alv-1",
                stepNumber: 1,
                title: "Granular Labeling",
                roleBadge: "Name",
                explorationQuestions: [
                    "Beyond 'stressed' or 'annoyed', what are 2–3 exact emotions underneath (e.g., resentful, exposed, drained, unheard)?",
                    "Which word makes something inside you say 'yes, that's it'?"
                ],
                articulationCue: "Get specific—put precise words on the feeling."
            ),
            FrameworkStepTemplate(
                id: "alv-2",
                stepNumber: 2,
                title: "Locate the Friction",
                roleBadge: "Pinpoint",
                explorationQuestions: [
                    "What specific boundary, expectation, or value feels crossed or neglected right now?",
                    "What part of the situation feels most unfair or draining?"
                ],
                articulationCue: "Describe the exact point where reality rubbed against your expectations."
            ),
            FrameworkStepTemplate(
                id: "alv-3",
                stepNumber: 3,
                title: "Core Need",
                roleBadge: "Uncover",
                explorationQuestions: [
                    "What are you actually needing more of right now—clarity, autonomy, rest, recognition, or connection?",
                    "What would relieve 30% of the pressure?"
                ],
                articulationCue: "Finish the sentence: 'What I really need right now is...'"
            ),
            FrameworkStepTemplate(
                id: "alv-4",
                stepNumber: 4,
                title: "Values Check",
                roleBadge: "Align",
                explorationQuestions: [
                    "How would the version of you that you respect handle this?",
                    "What value (honesty, calm, courage, steadiness) matters most here?"
                ],
                articulationCue: "Anchor yourself in how you want to show up."
            ),
            FrameworkStepTemplate(
                id: "alv-5",
                stepNumber: 5,
                title: "Clean Boundary / Move",
                roleBadge: "Commit",
                explorationQuestions: [
                    "What is one honest conversation, boundary, or micro-adjustment that honors that need?",
                    "When will you take that step?"
                ],
                articulationCue: "State the cleanest, simplest next step."
            )
        ]
    )

    // MARK: - 5. Pre-Mortem & Second-Order Thinking
    public static let preMortemSecondOrder = ThinkingFramework(
        id: "pre-mortem-second-order",
        name: "Pre-Mortem & Second-Order",
        category: .structuredThinking,
        purpose: "Stress-test an important decision before committing by surfacing blind spots and downstream ripple effects.",
        estimatedMinutes: 7,
        iconName: "arrow.triangle.branch",
        triggerKeywords: ["decision", "risk", "blind spot", "launch", "regret", "consequences", "plan", "bet"],
        steps: [
            FrameworkStepTemplate(
                id: "pm-1",
                stepNumber: 1,
                title: "Frame the Decision",
                roleBadge: "Define",
                explorationQuestions: [
                    "What exact choice are you making, and what does success look like in 6 months?",
                    "Why does this decision matter now?"
                ],
                articulationCue: "State the decision in one clear sentence."
            ),
            FrameworkStepTemplate(
                id: "pm-2",
                stepNumber: 2,
                title: "Fast-Forward Failure",
                roleBadge: "Pre-Mortem",
                explorationQuestions: [
                    "Imagine it is 6 months from now and this decision failed badly—what went wrong?",
                    "What early warning signs did you ignore?"
                ],
                articulationCue: "Assume it failed—tell the story of why it broke."
            ),
            FrameworkStepTemplate(
                id: "pm-3",
                stepNumber: 3,
                title: "Second-Order Ripples",
                roleBadge: "Forecast",
                explorationQuestions: [
                    "If you say yes to this, what happens after the initial result?",
                    "What does it cost in time, energy, or opportunity 3–12 months out?"
                ],
                articulationCue: "Ask 'and then what?' twice about this choice."
            ),
            FrameworkStepTemplate(
                id: "pm-4",
                stepNumber: 4,
                title: "Mitigation & Reversibility",
                roleBadge: "De-Risk",
                explorationQuestions: [
                    "Is this a one-way door or a two-way door?",
                    "What small guardrail or cheap experiment could cut the downside in half?"
                ],
                articulationCue: "Design one simple safeguard before you commit."
            ),
            FrameworkStepTemplate(
                id: "pm-5",
                stepNumber: 5,
                title: "The Call",
                roleBadge: "Decide",
                explorationQuestions: [
                    "Given the risks and ripples, what is your verdict—proceed, adjust, delay, or kill it?",
                    "What is the immediate first action?"
                ],
                articulationCue: "Make your call out loud and name the first step."
            )
        ]
    )

    // MARK: - 6. First Principles Decomposition
    public static let firstPrinciples = ThinkingFramework(
        id: "first-principles",
        name: "First Principles Decomposition",
        category: .structuredThinking,
        purpose: "Break through mental paralysis or inherited assumptions by stripping a complex problem down to bedrock truths.",
        estimatedMinutes: 6,
        iconName: "cube.transparent",
        triggerKeywords: ["stuck", "paralysis", "assumptions", "complex", "problem", "rethink", "blank slate", "basics"],
        steps: [
            FrameworkStepTemplate(
                id: "fp-1",
                stepNumber: 1,
                title: "State the Tangle",
                roleBadge: "Problem",
                explorationQuestions: [
                    "What problem are you stuck on, and why does it currently feel messy or constrained?",
                    "What outcome are you actually trying to achieve?"
                ],
                articulationCue: "Dump the problem as it currently feels—don't polish it."
            ),
            FrameworkStepTemplate(
                id: "fp-2",
                stepNumber: 2,
                title: "Strip Assumptions",
                roleBadge: "Question",
                explorationQuestions: [
                    "What 'rules', constraints, or 'this is how it's done' beliefs are you treating as fixed?",
                    "Which of those constraints are actually optional or self-imposed?"
                ],
                articulationCue: "List the invisible rules you've been obeying without questioning."
            ),
            FrameworkStepTemplate(
                id: "fp-3",
                stepNumber: 3,
                title: "Bedrock Truths",
                roleBadge: "Fundamentals",
                explorationQuestions: [
                    "If you strip away convention, what are the 2–3 undeniable facts or hard constraints that remain?",
                    "What resources do you already have on hand?"
                ],
                articulationCue: "State only what you know for certain to be true."
            ),
            FrameworkStepTemplate(
                id: "fp-4",
                stepNumber: 4,
                title: "Rebuild from Zero",
                roleBadge: "Synthesize",
                explorationQuestions: [
                    "Starting strictly from those truths, what is the simplest, most direct solution you could build today?",
                    "What can you test in the next 24 hours?"
                ],
                articulationCue: "Design the cleanest path from scratch."
            )
        ]
    )

    // MARK: - 7. Evening Brain Dump & After-Action Review
    public static let eveningBrainDump = ThinkingFramework(
        id: "evening-brain-dump",
        name: "Evening Brain Dump & Review",
        category: .dailyClarity,
        purpose: "Close open mental loops at the end of the day so your nervous system can switch off cleanly.",
        estimatedMinutes: 4,
        iconName: "moon.stars",
        triggerKeywords: ["night", "sleep", "unwind", "open loops", "brain dump", "bedtime", "racing mind", "end of day"],
        steps: [
            FrameworkStepTemplate(
                id: "ebd-1",
                stepNumber: 1,
                title: "Open-Loop Sweep",
                roleBadge: "Unload",
                explorationQuestions: [
                    "What unfinished tasks, nagging worries, or random thoughts are still bouncing around your head?",
                    "What feels incomplete from today?"
                ],
                articulationCue: "Empty your working memory—rapid-fire everything still open."
            ),
            FrameworkStepTemplate(
                id: "ebd-2",
                stepNumber: 2,
                title: "Wins & Friction",
                roleBadge: "Reflect",
                explorationQuestions: [
                    "What went well today (even small things)?",
                    "Where did you lose energy or hit avoidable friction?"
                ],
                articulationCue: "Name one thing that worked and one thing that dragged."
            ),
            FrameworkStepTemplate(
                id: "ebd-3",
                stepNumber: 3,
                title: "Park for Tomorrow",
                roleBadge: "Contain",
                explorationQuestions: [
                    "Which open loops actually belong to tomorrow?",
                    "Which ones can be dropped or delegated entirely?"
                ],
                articulationCue: "Assign the important ones to tomorrow so you don't carry them tonight."
            ),
            FrameworkStepTemplate(
                id: "ebd-4",
                stepNumber: 4,
                title: "One Intention",
                roleBadge: "Close",
                explorationQuestions: [
                    "What is the single most important thing to protect tomorrow morning?",
                    "How do you want to spend the rest of tonight?"
                ],
                articulationCue: "Set one clear anchor for tomorrow, then sign off."
            )
        ]
    )

    // MARK: - 8. Cognitive Defusion & Story Stripping (ACT)
    public static let cognitiveDefusion = ThinkingFramework(
        id: "cognitive-defusion",
        name: "Cognitive Defusion & Story Stripping",
        category: .worryManagement,
        purpose: "Dissolve sticky rumination, dread, or shame by separating bare facts from the mind's commentary.",
        estimatedMinutes: 5,
        iconName: "quote.bubble",
        triggerKeywords: ["rumination", "shame", "looping", "spinning", "self talk", "story", "sticky thought", "guilt"],
        steps: [
            FrameworkStepTemplate(
                id: "cd-1",
                stepNumber: 1,
                title: "Raw Broadcast",
                roleBadge: "Vent",
                explorationQuestions: [
                    "What is the exact sentence looping in your head right now?",
                    "If this feeling had a blunt headline, what would it say?"
                ],
                articulationCue: "Say the sticky thought or fear out loud exactly as your mind is broadcasting it—no editing."
            ),
            FrameworkStepTemplate(
                id: "cd-2",
                stepNumber: 2,
                title: "Fact vs. Story",
                roleBadge: "Separate",
                explorationQuestions: [
                    "What are the bare, undeniable facts a video camera would have recorded?",
                    "Where does the observable fact end and your mind's story begin?"
                ],
                articulationCue: "State only the camera facts first, then name the story layered on top."
            ),
            FrameworkStepTemplate(
                id: "cd-3",
                stepNumber: 3,
                title: "Add the Frame",
                roleBadge: "Defuse",
                explorationQuestions: [
                    "How does that sentence sound when you start with 'I'm noticing I'm having the thought that...'?",
                    "What shifts when you hear it as passing language rather than an order or truth?"
                ],
                articulationCue: "Repeat the sticky thought slowly out loud wrapped in: 'I'm noticing I'm having the thought that...'"
            ),
            FrameworkStepTemplate(
                id: "cd-4",
                stepNumber: 4,
                title: "Name the Radio",
                roleBadge: "Label",
                explorationQuestions: [
                    "If this mental loop were a familiar radio station (like 'The Failure Radio'), what would you name it?",
                    "What is your mind trying to protect you from by playing it right now?"
                ],
                articulationCue: "Give the loop a short nickname and thank your mind for trying to warn you."
            ),
            FrameworkStepTemplate(
                id: "cd-5",
                stepNumber: 5,
                title: "Carry & Move",
                roleBadge: "Step",
                explorationQuestions: [
                    "What matters more to you right now than winning an argument with this thought?",
                    "What is one small, useful physical step you can take even if the background noise stays on?"
                ],
                articulationCue: "Name your next concrete move while letting the thought sit in the passenger seat."
            )
        ]
    )

    // MARK: - 9. Somatic Vocal Reset
    public static let somaticVocalReset = ThinkingFramework(
        id: "somatic-vocal-reset",
        name: "Somatic Vocal Reset",
        category: .stressReset,
        purpose: "Down-regulate acute fight-or-flight stress and complete the physical stress cycle using breath, voice, and orientation.",
        estimatedMinutes: 4,
        iconName: "wind",
        triggerKeywords: ["panic", "tight chest", "racing heart", "fight or flight", "calm down", "breath", "body", "acute stress"],
        steps: [
            FrameworkStepTemplate(
                id: "svr-1",
                stepNumber: 1,
                title: "Vocal Discharge",
                roleBadge: "Release",
                explorationQuestions: [
                    "What just triggered this surge of tension, adrenaline, or frustration?",
                    "Where is the activation sitting sharpest in your body right now?"
                ],
                articulationCue: "Take two quick inhales through your nose and let out a long, audible sigh twice—then name what spiked your system."
            ),
            FrameworkStepTemplate(
                id: "svr-2",
                stepNumber: 2,
                title: "Drop the Armor",
                roleBadge: "Soften",
                explorationQuestions: [
                    "Which muscles (jaw, shoulders, stomach, hands) are bracing that don't need to be tight right now?",
                    "What changes as you lengthen your exhale and slow your speech?"
                ],
                articulationCue: "Unclench your jaw, drop your shoulders, and speak at half your normal speed as you scan your body."
            ),
            FrameworkStepTemplate(
                id: "svr-3",
                stepNumber: 3,
                title: "Hum & Vibrate",
                roleBadge: "Tone",
                explorationQuestions: [
                    "How did the tension in your chest or throat respond to 10 seconds of steady humming?",
                    "Does your mind feel even 10% quieter or steadier afterward?"
                ],
                articulationCue: "Hum a low, steady note on a slow exhale for 10 seconds—then describe out loud what shifted."
            ),
            FrameworkStepTemplate(
                id: "svr-4",
                stepNumber: 4,
                title: "Orient to Now",
                roleBadge: "Ground",
                explorationQuestions: [
                    "What are three neutral objects you can see right where you are?",
                    "What is the calmest pace you can move at for the next 15 minutes?"
                ],
                articulationCue: "Look around the room, name three neutral objects out loud, and state your pace for the next 15 minutes."
            )
        ]
    )

    // MARK: - 10. Midday Overwhelm Triage
    public static let middayOverwhelmTriage = ThinkingFramework(
        id: "midday-overwhelm-triage",
        name: "Midday Overwhelm Triage",
        category: .stressReset,
        purpose: "Break acute daytime overload by rapidly dumping open loops, cutting non-essentials, and locking onto one move.",
        estimatedMinutes: 4,
        iconName: "checklist",
        triggerKeywords: ["overwhelmed", "too much", "scattered", "urgent", "focus", "busy", "afternoon", "priority"],
        steps: [
            FrameworkStepTemplate(
                id: "mot-1",
                stepNumber: 1,
                title: "Rapid Dump",
                roleBadge: "Unload",
                explorationQuestions: [
                    "What tasks, messages, or deadlines are crowding your working memory right now?",
                    "What feels urgent mostly because it's noisy?"
                ],
                articulationCue: "Rapid-fire everything competing for your attention right now without sorting or judging."
            ),
            FrameworkStepTemplate(
                id: "mot-2",
                stepNumber: 2,
                title: "Ruthless Cut",
                roleBadge: "Triage",
                explorationQuestions: [
                    "Which items can cleanly move to tomorrow or later this week without real fallout?",
                    "What can you delegate, say no to, or drop entirely today?"
                ],
                articulationCue: "Call out what you are explicitly deferring or cutting from today's plate."
            ),
            FrameworkStepTemplate(
                id: "mot-3",
                stepNumber: 3,
                title: "True Bottleneck",
                roleBadge: "Focus",
                explorationQuestions: [
                    "Of what remains, which single item is creating the most drag or unlocking the rest?",
                    "If you only finish one thing before dinner, which one makes today a win?"
                ],
                articulationCue: "Pick the single bottleneck that matters most right now."
            ),
            FrameworkStepTemplate(
                id: "mot-4",
                stepNumber: 4,
                title: "Next 15 Minutes",
                roleBadge: "Move",
                explorationQuestions: [
                    "What is the smallest concrete physical action to start that one item?",
                    "Can you give yourself permission to ignore everything else for the next 15 minutes?"
                ],
                articulationCue: "State your next 15-minute action out loud and close the rest out."
            )
        ]
    )

    // MARK: - 11. IFS Parts Unblending
    public static let ifsPartsUnblending = ThinkingFramework(
        id: "ifs-parts-unblending",
        name: "IFS Parts Unblending",
        category: .emotionalDiscovery,
        purpose: "Dissolve inner conflict, self-criticism, or procrastination by separating from a reactive part and hearing what it protects.",
        estimatedMinutes: 6,
        iconName: "person.2",
        triggerKeywords: ["inner critic", "procrastination", "conflict", "torn", "self sabotage", "perfectionism", "part of me"],
        steps: [
            FrameworkStepTemplate(
                id: "ifs-1",
                stepNumber: 1,
                title: "Spot the Part",
                roleBadge: "Find",
                explorationQuestions: [
                    "If this reactive feeling or inner voice were a character (like The Critic, The Worrier, or The Avoider), what would you call it?",
                    "Where do you sense its presence in or around your body?"
                ],
                articulationCue: "Describe what's activated as 'a part of me' rather than 'I'—give that part a name."
            ),
            FrameworkStepTemplate(
                id: "ifs-2",
                stepNumber: 2,
                title: "Step Back",
                roleBadge: "Unblend",
                explorationQuestions: [
                    "Imagine that part sitting in a chair across from you—how do you feel toward it right now?",
                    "If you feel annoyed or impatient at it, can you ask that frustrated part to step back for a minute?"
                ],
                articulationCue: "Put a little space between you and the part, speaking from curiosity rather than fighting it."
            ),
            FrameworkStepTemplate(
                id: "ifs-3",
                stepNumber: 3,
                title: "Hear Its Job",
                roleBadge: "Listen",
                explorationQuestions: [
                    "What is this part afraid would happen if it stopped pushing, worrying, or avoiding?",
                    "What is it working so hard to protect you from?"
                ],
                articulationCue: "Speak directly to the part, ask what it's protecting you from, and voice whatever answer comes up."
            ),
            FrameworkStepTemplate(
                id: "ifs-4",
                stepNumber: 4,
                title: "Acknowledge & Lead",
                roleBadge: "Lead",
                explorationQuestions: [
                    "What does this part need to hear from your grounded adult self so it can soften a little?",
                    "What is one calm choice you can make from that steadier place?"
                ],
                articulationCue: "Thank the part out loud for trying to keep you safe, then state how you'll handle things from here."
            )
        ]
    )

    // MARK: - 12. NVC Friction & Self-Empathy
    public static let nvcFrictionSelfEmpathy = ThinkingFramework(
        id: "nvc-friction-self-empathy",
        name: "NVC Friction & Self-Empathy",
        category: .emotionalDiscovery,
        purpose: "Transform interpersonal anger, hurt, or resentment into clear unmet needs and a doable boundary or spoken request.",
        estimatedMinutes: 5,
        iconName: "bubble.left.and.bubble.right",
        triggerKeywords: ["anger", "argument", "hurt", "resentful", "boundary", "conversation", "conflict", "unmet need"],
        steps: [
            FrameworkStepTemplate(
                id: "nvc-1",
                stepNumber: 1,
                title: "Unfiltered Vent",
                roleBadge: "Discharge",
                explorationQuestions: [
                    "What did they do or say that set you off?",
                    "What is the harsh, unfiltered judgment running in your head about them?"
                ],
                articulationCue: "Let the raw interpersonal frustration out for 45 seconds without trying to sound polite or fair."
            ),
            FrameworkStepTemplate(
                id: "nvc-2",
                stepNumber: 2,
                title: "Pure Observation",
                roleBadge: "Strip",
                explorationQuestions: [
                    "What were the exact words spoken or actions taken, stripped of labels like 'selfish' or 'careless'?",
                    "What would a neutral transcript or recording show?"
                ],
                articulationCue: "Re-state what happened using only neutral facts—zero mind-reading or character judgments."
            ),
            FrameworkStepTemplate(
                id: "nvc-3",
                stepNumber: 3,
                title: "Core Feeling & Need",
                roleBadge: "Uncover",
                explorationQuestions: [
                    "Beneath the anger, are you feeling hurt, drained, anxious, or unappreciated?",
                    "What universal need—like respect, clarity, predictability, or support—went unmet?"
                ],
                articulationCue: "Finish this sentence out loud: 'I feel [emotion] because I need [universal need].'"
            ),
            FrameworkStepTemplate(
                id: "nvc-4",
                stepNumber: 4,
                title: "Clean Request",
                roleBadge: "Ask",
                explorationQuestions: [
                    "What specific, doable action from them—or boundary from you—would help meet that need?",
                    "How can you phrase it out loud as a clear, calm request rather than a demand?"
                ],
                articulationCue: "Rehearse saying the concrete request or boundary out loud in a steady tone."
            )
        ]
    )

    // MARK: - 13. 10-10-10 Temporal Distancing
    public static let temporalDistancing101010 = ThinkingFramework(
        id: "temporal-distancing-10-10-10",
        name: "10-10-10 Temporal Distancing",
        category: .structuredThinking,
        purpose: "Break decision paralysis and short-term emotional bias by zooming out across three time horizons.",
        estimatedMinutes: 5,
        iconName: "clock.badge.checkmark",
        triggerKeywords: ["indecisive", "choice", "short term", "regret", "perspective", "10 minutes", "years", "bias"],
        steps: [
            FrameworkStepTemplate(
                id: "td-1",
                stepNumber: 1,
                title: "Name the Fork",
                roleBadge: "Frame",
                explorationQuestions: [
                    "What exact choice are you circling around, and what are the main two options?",
                    "What makes this fork feel heavy or urgent right now?"
                ],
                articulationCue: "State the decision in one sentence and name Option A versus Option B."
            ),
            FrameworkStepTemplate(
                id: "td-2",
                stepNumber: 2,
                title: "10 Minutes Out",
                roleBadge: "Zoom In",
                explorationQuestions: [
                    "How will you feel 10 minutes after choosing Option A versus Option B?",
                    "Which option gives short-term comfort, and which triggers immediate awkwardness or effort?"
                ],
                articulationCue: "Describe the immediate 10-minute emotional reaction to each choice."
            ),
            FrameworkStepTemplate(
                id: "td-3",
                stepNumber: 3,
                title: "10 Months Out",
                roleBadge: "Zoom Mid",
                explorationQuestions: [
                    "Fast-forward 10 months—what are the compounding consequences of each option?",
                    "Will today's short-term discomfort even register 10 months from now?"
                ],
                articulationCue: "Talk through how each path looks 10 months down the road."
            ),
            FrameworkStepTemplate(
                id: "td-4",
                stepNumber: 4,
                title: "10 Years Out",
                roleBadge: "Zoom Out",
                explorationQuestions: [
                    "Looking back from 10 years in the future, which choice aligns with the person you respect?",
                    "Does this decision carry real long-term weight, or is it easily reversible?"
                ],
                articulationCue: "Speak from 10 years out—tell your current self what actually matters here."
            ),
            FrameworkStepTemplate(
                id: "td-5",
                stepNumber: 5,
                title: "Lock the Call",
                roleBadge: "Decide",
                explorationQuestions: [
                    "Across all three horizons, which option is the clearest call?",
                    "What is the single smallest action you can take today to commit?"
                ],
                articulationCue: "State your decision out loud and name the immediate first step."
            )
        ]
    )

    // MARK: - 14. Inversion & Anti-Goal Audit
    public static let inversionAntiGoalAudit = ThinkingFramework(
        id: "inversion-anti-goal-audit",
        name: "Inversion & Anti-Goal Audit",
        category: .structuredThinking,
        purpose: "Unlock stuck goals, habits, or direction by naming how to guarantee failure or burnout—then eliminating those traps.",
        estimatedMinutes: 5,
        iconName: "arrow.uturn.backward.circle",
        triggerKeywords: ["burnout", "failure", "habits", "stuck", "avoid", "anti-goal", "trap", "sabotage"],
        steps: [
            FrameworkStepTemplate(
                id: "ia-1",
                stepNumber: 1,
                title: "Target & Stuck Point",
                roleBadge: "Anchor",
                explorationQuestions: [
                    "What goal, habit, or area of your life feels stalled or frustrating right now?",
                    "What does doing well here actually require over the next 90 days?"
                ],
                articulationCue: "State the area you want to improve and where you keep getting bogged down."
            ),
            FrameworkStepTemplate(
                id: "ia-2",
                stepNumber: 2,
                title: "Guarantee Failure",
                roleBadge: "Invert",
                explorationQuestions: [
                    "If you deliberately wanted to guarantee burnout, failure, or regret in 90 days, what would you do every day?",
                    "Which environments, commitments, or mental habits reliably wreck your momentum?"
                ],
                articulationCue: "Flip the problem upside down—list every surefire way to ruin this."
            ),
            FrameworkStepTemplate(
                id: "ia-3",
                stepNumber: 3,
                title: "Spot Active Traps",
                roleBadge: "Audit",
                explorationQuestions: [
                    "Which of those failure-guaranteeing behaviors are quietly happening in your week right now?",
                    "What anti-goal are you accidentally optimizing for?"
                ],
                articulationCue: "Call out honestly which traps from your inversion list are already active."
            ),
            FrameworkStepTemplate(
                id: "ia-4",
                stepNumber: 4,
                title: "Remove One Trap",
                roleBadge: "Eliminate",
                explorationQuestions: [
                    "What is the single highest-leverage subtraction or guardrail you can put in place today?",
                    "How will you protect against that trap before adding anything new?"
                ],
                articulationCue: "Name the one failure mode you are cutting off today—subtract before you add."
            )
        ]
    )

    // MARK: - 15. Seed Unpacking
    public static let seedUnpacking = ThinkingFramework(
        id: "seed-unpacking",
        name: "Seed Unpacking",
        category: .ideaExploration,
        purpose: "Turn a half-formed hunch or passing observation into a concrete, articulated idea with clear edges.",
        estimatedMinutes: 6,
        iconName: "lightbulb",
        triggerKeywords: ["hunch", "spark", "new idea", "draft", "note", "observation", "brainstorm", "concept"],
        steps: [
            FrameworkStepTemplate(
                id: "su-1",
                stepNumber: 1,
                title: "The Raw Spark",
                roleBadge: "Capture",
                explorationQuestions: [
                    "What exact moment, frustration, or observation triggered this idea?",
                    "If you had to explain the hunch to a friend in two rough sentences, what is it?"
                ],
                articulationCue: "Speak messily without editing—capture the raw intuition before trying to sound smart."
            ),
            FrameworkStepTemplate(
                id: "su-2",
                stepNumber: 2,
                title: "The Hidden Tension",
                roleBadge: "Friction",
                explorationQuestions: [
                    "What is broken, tedious, or unnecessarily complicated in how this works today?",
                    "Why does this bother you specifically—what personal standard or taste is it violating?"
                ],
                articulationCue: "Name the friction with one concrete example rather than abstract complaints."
            ),
            FrameworkStepTemplate(
                id: "su-3",
                stepNumber: 3,
                title: "Shape & Boundaries",
                roleBadge: "Scope",
                explorationQuestions: [
                    "What form does this naturally want to take—a tool, essay, workflow, or experiment?",
                    "What is this idea explicitly NOT trying to be?"
                ],
                articulationCue: "Draw a hard fence in one crisp sentence aloud: \"It is X, not Y.\""
            ),
            FrameworkStepTemplate(
                id: "su-4",
                stepNumber: 4,
                title: "The Pull Test",
                roleBadge: "Signal",
                explorationQuestions: [
                    "If this already existed tomorrow, how would it tangibly change your week?",
                    "What single unanswered question makes you want to keep poking at it?"
                ],
                articulationCue: "Close by naming the one thread worth pulling next—or admit aloud if the spark already faded."
            )
        ]
    )

    // MARK: - 16. Lateral Collision
    public static let lateralCollision = ThinkingFramework(
        id: "lateral-collision",
        name: "Lateral Collision",
        category: .ideaExploration,
        purpose: "Push past the first obvious version of an idea using cross-domain analogies, radical constraints, and opinionated edges.",
        estimatedMinutes: 10,
        iconName: "shuffle",
        triggerKeywords: ["creative", "analogy", "reframe", "unstick", "obvious", "constraint", "brainstorm", "novel"],
        steps: [
            FrameworkStepTemplate(
                id: "lc-1",
                stepNumber: 1,
                title: "The Default Version",
                roleBadge: "Baseline",
                explorationQuestions: [
                    "What is the most predictable version of this idea that anyone would pitch first?",
                    "What unspoken convention or habit is baked right into that default?"
                ],
                articulationCue: "State the cliché version plainly so you have something concrete to push away from."
            ),
            FrameworkStepTemplate(
                id: "lc-2",
                stepNumber: 2,
                title: "Cross-Domain Borrowing",
                roleBadge: "Analogy",
                explorationQuestions: [
                    "How does an unrelated field—like architecture, cooking, aviation, or music—solve an analogous problem?",
                    "What single mechanic from that world would feel surprising if transplanted here?"
                ],
                articulationCue: "Riff aloud through two or three unrelated domains until one analogy sparks real curiosity."
            ),
            FrameworkStepTemplate(
                id: "lc-3",
                stepNumber: 3,
                title: "The Extreme Constraint",
                roleBadge: "Flip",
                explorationQuestions: [
                    "What would this become if you had to cut its size, time, or interface by 90%?",
                    "What happens if you invert one sacred assumption—offline-only, voice-only, single-player, or zero-config?"
                ],
                articulationCue: "Commit to one tight constraint and describe how the idea mutates to survive inside it."
            ),
            FrameworkStepTemplate(
                id: "lc-4",
                stepNumber: 4,
                title: "The Uncomfortable Variant",
                roleBadge: "Edge",
                explorationQuestions: [
                    "What version of this idea feels slightly too weird, narrow, or opinionated to pitch casually?",
                    "Who is the exact kind of person who would love that opinionated version obsessively?"
                ],
                articulationCue: "Say the polarizing version out loud without hedging or softening it for a broad audience."
            ),
            FrameworkStepTemplate(
                id: "lc-5",
                stepNumber: 5,
                title: "The Recombination",
                roleBadge: "Synthesize",
                explorationQuestions: [
                    "Which unexpected piece from the last three steps actually made the core idea sharper?",
                    "How does your upgraded concept sound now compared to the default in Step 1?"
                ],
                articulationCue: "Deliver a clean 30-second pitch of the mutated idea as if introducing it fresh."
            )
        ]
    )

    // MARK: - 17. Thesis & Steelman Critique
    public static let thesisSteelmanCritique = ThinkingFramework(
        id: "thesis-steelman-critique",
        name: "Thesis & Steelman Critique",
        category: .ideaExploration,
        purpose: "Stress-test an argument or product bet by articulating its boldest claim and voicing the sharpest possible counter-case.",
        estimatedMinutes: 10,
        iconName: "text.magnifyingglass",
        triggerKeywords: ["thesis", "argument", "debate", "counter", "critique", "conviction", "strategy", "claim"],
        steps: [
            FrameworkStepTemplate(
                id: "tsc-1",
                stepNumber: 1,
                title: "The Sharp Claim",
                roleBadge: "Thesis",
                explorationQuestions: [
                    "What is the single non-obvious claim or bet at the heart of this idea?",
                    "What would a smart, reasonable person currently believe that contradicts it?"
                ],
                articulationCue: "State your thesis as a falsifiable claim—drop hedges like \"might\" or \"could possibly.\""
            ),
            FrameworkStepTemplate(
                id: "tsc-2",
                stepNumber: 2,
                title: "Load-Bearing Premise",
                roleBadge: "Premise",
                explorationQuestions: [
                    "What single thing MUST be true for this entire idea to matter?",
                    "Are you assuming that from direct experience, or because you want it to be true?"
                ],
                articulationCue: "Isolate the one premise that, if disproven, causes the rest of the idea to collapse."
            ),
            FrameworkStepTemplate(
                id: "tsc-3",
                stepNumber: 3,
                title: "The Smartest Skeptic",
                roleBadge: "Steelman",
                explorationQuestions: [
                    "If the sharpest critic you respect dismantled this fairly, what would their strongest point be?",
                    "Which blind spot have you been glossing over because you like the concept?"
                ],
                articulationCue: "Switch personas—speak as the skeptic for 60 seconds without rushing to defend yourself."
            ),
            FrameworkStepTemplate(
                id: "tsc-4",
                stepNumber: 4,
                title: "Revision & Defense",
                roleBadge: "Refine",
                explorationQuestions: [
                    "Which part of the skeptic's critique is genuinely right and forces you to narrow or reshape the idea?",
                    "What part of your original thesis stands even stronger after taking that hit?"
                ],
                articulationCue: "Concede aloud what the skeptic won, then restate the surviving core with tighter precision."
            ),
            FrameworkStepTemplate(
                id: "tsc-5",
                stepNumber: 5,
                title: "The Disproof Signal",
                roleBadge: "Evidence",
                explorationQuestions: [
                    "What concrete observation would convince you to drop this idea entirely?",
                    "What is the fastest way to collide with reality on your load-bearing premise?"
                ],
                articulationCue: "Name one observable test—not a gut feeling—that separates a real insight from wishful thinking."
            )
        ]
    )

    // MARK: - 18. Minimum Viable Bet
    public static let minimumViableBet = ThinkingFramework(
        id: "minimum-viable-bet",
        name: "Minimum Viable Bet",
        category: .ideaExploration,
        purpose: "Shrink a sprawling concept into the smallest tangible prototype, draft, or experiment you can ship and learn from quickly.",
        estimatedMinutes: 8,
        iconName: "hammer",
        triggerKeywords: ["prototype", "ship", "experiment", "mvp", "scope", "overbuilding", "launch", "test"],
        steps: [
            FrameworkStepTemplate(
                id: "mvb-1",
                stepNumber: 1,
                title: "The Core Moment",
                roleBadge: "Essence",
                explorationQuestions: [
                    "Strip away every nice-to-have—what is the single interaction, paragraph, or moment where the value clicks?",
                    "If only that one piece worked and everything else was manual or ugly, would it still prove the point?"
                ],
                articulationCue: "Describe that single core moment in present tense, like narrating a 15-second demo."
            ),
            FrameworkStepTemplate(
                id: "mvb-2",
                stepNumber: 2,
                title: "Ruthless Scope Cut",
                roleBadge: "Trim",
                explorationQuestions: [
                    "What tempting polish, settings, or edge cases are you pretending you need in version one?",
                    "What actually breaks if you defer all of them until after your first real test?"
                ],
                articulationCue: "Name at least three things aloud that you are explicitly refusing to build in this pass."
            ),
            FrameworkStepTemplate(
                id: "mvb-3",
                stepNumber: 3,
                title: "The Time-Boxed Artifact",
                roleBadge: "Build",
                explorationQuestions: [
                    "What concrete artifact—a rough prototype, outline, script, or mock—can you finish in one focused block?",
                    "What does \"done enough to learn from\" look like for this artifact?"
                ],
                articulationCue: "State the exact deliverable and a hard time box, such as two hours or one evening."
            ),
            FrameworkStepTemplate(
                id: "mvb-4",
                stepNumber: 4,
                title: "First Concrete Move",
                roleBadge: "Commit",
                explorationQuestions: [
                    "What is the literal 10-minute starting action that breaks inertia?",
                    "When will you start it, and what form of productive procrastination might pull you off track?"
                ],
                articulationCue: "End with a crisp commitment: the exact first physical step and when it happens."
            )
        ]
    )
}
