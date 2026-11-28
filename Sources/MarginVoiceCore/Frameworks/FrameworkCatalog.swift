import Foundation

public enum FrameworkCatalog {
    public static func framework(withId id: String) -> ThinkingFramework? {
        all.first { $0.id == id }
    }

    public static func frameworks(in category: FrameworkCategory) -> [ThinkingFramework] {
        all.filter { $0.category == category }
    }

    public static let all: [ThinkingFramework] = [
        cbtThoughtRecord,
        decatastrophizingAudit,
        rainEmotionalCheckIn,
        affectLabelingValues,
        preMortemSecondOrder,
        firstPrinciples,
        eveningBrainDump
    ]

    // MARK: - 1. CBT Thought Record
    public static let cbtThoughtRecord = ThinkingFramework(
        id: "cbt-thought-record",
        name: "CBT Thought Record",
        category: .worryManagement,
        purpose: "Interrupt catastrophic spirals by separating objective facts from automatic interpretations.",
        estimatedMinutes: 6,
        iconName: "scalemass",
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
}
