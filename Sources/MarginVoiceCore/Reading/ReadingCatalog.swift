import Foundation

public enum ReadingCatalog {
    public static let all: [ReadingPassage] = [
        passageSaccadesAndSubvocalization,
        passageSpacingAndTestingEffect,
        passageGoodhartsLaw,
        passageByzantineFaultTolerance,
        passageThermalMassAndPassiveCooling,
        passageSleepSpindlesAndConsolidation,
        passageEdgeComputingTradeoffs,
        passageBaseRatesAndCalibration
    ]

    public static func passage(id: String) -> ReadingPassage? {
        all.first { $0.id == id }
    }

    // MARK: - Difficulty 1

    private static let passageSaccadesAndSubvocalization: ReadingPassage = {
        let body = """
        ## Why Eyes Jump Instead of Glide

        Most readers assume their eyes sweep smoothly across a line of print like a scanner beam. High-speed eye tracking shows the opposite: reading happens in rapid jumps called saccades, separated by brief pauses called fixations that last roughly 200 to 250 milliseconds. During a saccade itself, visual input is almost completely suppressed, which means comprehension occurs strictly during those short fixations.

        Untrained readers spend extra time on two silent brakes. First, they fixate on nearly every single word, even predictable function words such as "the" or "of." Second, they make frequent backward jumps—regressions—whenever attention flickers. In dense prose, regressions alone can consume fifteen to twenty percent of total reading time without adding new understanding.

        A third habit, subvocalization, ties reading speed to the pace of spoken speech, typically around 150 to 250 words per minute. Trying to silence inner speech by force often backfires and harms recall. Instead, grouping two to four related words into a single fixation lets peripheral vision capture meaning in chunks, gently outpacing the voice loop while keeping ideas intact.
        """
        return ReadingPassage(
            id: "builtin-saccades-1",
            title: "Why Eyes Jump Instead of Glide",
            source: .builtIn,
            difficulty: 1,
            wordCount: ReadingChunker.countWords(body),
            bodyMarkdown: body,
            expectedConcepts: ["saccade", "fixation", "regression", "subvocalization", "chunk", "peripheral", "comprehension"],
            questions: [
                ComprehensionQuestion(
                    id: "q-sac-1",
                    prompt: "When does visual comprehension actually occur while reading?",
                    options: [
                        "Continuously as the eye glides smoothly across words",
                        "Strictly during brief pauses called fixations between jumps",
                        "Only during backward regressions over difficult lines",
                        "During the saccade motion itself"
                    ],
                    correctIndex: 1,
                    kind: .detail,
                    explanation: "Visual input is suppressed during saccades; comprehension takes place during the 200–250 ms fixations."
                ),
                ComprehensionQuestion(
                    id: "q-sac-2",
                    prompt: "Why does the passage advise against forcing inner speech to stop completely?",
                    options: [
                        "Because eye tracking stops working without inner speech",
                        "Because forcing silence often backfires and reduces recall",
                        "Because subvocalization doubles peripheral vision",
                        "Because function words cannot be seen silently"
                    ],
                    correctIndex: 1,
                    kind: .mainIdea,
                    explanation: "Forcing silence hurts recall; instead, phrase chunking gently outpaces the spoken loop."
                ),
                ComprehensionQuestion(
                    id: "q-sac-3",
                    prompt: "True, False, or Not Given: Regressions always improve comprehension enough to justify their time cost.",
                    options: ["True", "False", "Not Given"],
                    correctIndex: 1,
                    kind: .trueFalseNotGiven,
                    explanation: "The text notes regressions can consume 15–20% of reading time without adding new understanding."
                )
            ],
            category: "Reading Science"
        )
    }()

    // MARK: - Difficulty 2

    private static let passageSpacingAndTestingEffect: ReadingPassage = {
        let body = """
        ## Retrieval Beats Re-Reading

        When students prepare for an exam, re-reading highlighted notes feels productive because familiarity rises with each pass. That sense of fluency, however, is often an illusion of competence. Cognitive psychologists distinguish between storage strength—how well an idea is anchored in long-term memory—and retrieval strength, which measures how easily a cue brings that idea to mind right now.

        Re-reading boosts temporary retrieval strength while leaving storage strength largely unchanged. By contrast, active retrieval—closing the book and summarizing what you just read—forces the brain to reconstruct pathways under mild effort. Even a thirty-second oral summary immediately after finishing an article exposes missing links that passive review hides.

        Pairing retrieval with spacing multiplies the gain. Testing yourself once right after reading, again the next day, and once more a week later produces far stronger retention than three consecutive reviews in a single evening. Difficulty during recall is not a sign of failure; that desirable friction is the exact signal that strengthens future access.
        """
        return ReadingPassage(
            id: "builtin-retrieval-2",
            title: "Retrieval Beats Re-Reading",
            source: .builtIn,
            difficulty: 2,
            wordCount: ReadingChunker.countWords(body),
            bodyMarkdown: body,
            expectedConcepts: ["retrieval", "storage", "fluency", "illusion", "spacing", "summary", "retention"],
            questions: [
                ComprehensionQuestion(
                    id: "q-ret-1",
                    prompt: "What creates the 'illusion of competence' during re-reading?",
                    options: [
                        "Long-term storage strength grows too rapidly",
                        "Rising familiarity boosts temporary ease without durable storage",
                        "Highlighting eliminates all retrieval cues",
                        "Spacing reviews across three weeks"
                    ],
                    correctIndex: 1,
                    kind: .mainIdea,
                    explanation: "Familiarity increases retrieval strength temporarily while leaving long-term storage strength mostly unchanged."
                ),
                ComprehensionQuestion(
                    id: "q-ret-2",
                    prompt: "What immediate habit does the passage recommend right after finishing an article?",
                    options: [
                        "Re-reading the highlighted lines three times",
                        "Waiting a full month before testing",
                        "Closing the text and giving a brief oral summary",
                        "Copying every paragraph verbatim"
                    ],
                    correctIndex: 2,
                    kind: .detail,
                    explanation: "Even a 30-second oral summary immediately exposes missing links that passive review hides."
                ),
                ComprehensionQuestion(
                    id: "q-ret-3",
                    prompt: "What can be inferred about effortless recall compared to effortful recall?",
                    options: [
                        "Effortful recall provides stronger signals for long-term retention",
                        "Effortful recall indicates the material was poorly written",
                        "Effortless recall permanently locks in memory",
                        "Spacing eliminates all effort during testing"
                    ],
                    correctIndex: 0,
                    kind: .inference,
                    explanation: "The passage calls difficulty during recall 'desirable friction' that strengthens future access."
                )
            ],
            category: "Learning"
        )
    }()

    // MARK: - Difficulty 2

    private static let passageBaseRatesAndCalibration: ReadingPassage = {
        let body = """
        ## Outside View Before Inside Story

        Imagine interviewing a sharp founder who presents a crisp roadmap and deep domain insight. Your gut intuition—the "inside view"—immediately estimates a seventy percent chance the project ships on time. Yet when you check historical records for similar software launches across the industry, eighty percent slip by at least a quarter.

        Daniel Kahneman and Amos Tversky showed that human forecasters routinely underweight base rates whenever vivid, concrete details are available. Our minds build a coherent narrative around the specific team in front of us and treat statistical context as dry background noise. Even seasoned engineers fall into this planning fallacy when estimating their own sprint schedules.

        Structured calibration reverses the order of judgment. Start with the "outside view": identify a reference class of comparable past cases and anchor your initial probability there. Only afterward should you adjust modestly for unique strengths or risks in the specific story. This two-step discipline preserves nuanced judgment while preventing compelling anecdotes from hijacking accuracy.
        """
        return ReadingPassage(
            id: "builtin-baserate-2",
            title: "Outside View Before Inside Story",
            source: .builtIn,
            difficulty: 2,
            wordCount: ReadingChunker.countWords(body),
            bodyMarkdown: body,
            expectedConcepts: ["base", "rate", "inside", "outside", "reference", "calibration", "planning", "fallacy"],
            questions: [
                ComprehensionQuestion(
                    id: "q-base-1",
                    prompt: "Why do forecasters commonly ignore historical base rates?",
                    options: [
                        "Historical records are always mathematically invalid",
                        "Vivid case-specific narratives overpower dry statistical context",
                        "The planning fallacy only affects non-technical managers",
                        "Reference classes cannot be formed for software"
                    ],
                    correctIndex: 1,
                    kind: .mainIdea,
                    explanation: "When concrete details are present, minds construct a compelling story and treat base rates as noise."
                ),
                ComprehensionQuestion(
                    id: "q-base-2",
                    prompt: "In the recommended two-step calibration, what comes first?",
                    options: [
                        "Interviewing the team for optimistic milestones",
                        "Anchoring on a reference class of comparable past cases",
                        "Discarding all case-specific risks",
                        "Setting a 70% default probability"
                    ],
                    correctIndex: 1,
                    kind: .detail,
                    explanation: "Start with the outside view (reference class base rate) before adjusting modestly for inside details."
                ),
                ComprehensionQuestion(
                    id: "q-base-3",
                    prompt: "True, False, or Not Given: The passage recommends ignoring unique team strengths completely.",
                    options: ["True", "False", "Not Given"],
                    correctIndex: 1,
                    kind: .trueFalseNotGiven,
                    explanation: "False—it recommends adjusting modestly for unique strengths or risks after anchoring on the outside view."
                )
            ],
            category: "Decision Making"
        )
    }()

    // MARK: - Difficulty 3

    private static let passageGoodhartsLaw: ReadingPassage = {
        let body = """
        ## When a Metric Stops Measuring Reality

        In 1975, British economist Charles Goodhart observed a recurring pattern in monetary policy: any statistical regularity tends to collapse once regulators rely on it for control. Marilyn Strathern later distilled the insight into a sharp maxim: "When a measure becomes a target, it ceases to be a good measure."

        The mechanism is straightforward. Before incentives attach to a metric, it correlates with an underlying goal—such as raw reading speed correlating with fluent comprehension, or lines of code correlating roughly with software progress. The moment individuals or systems are rewarded solely for pushing the proxy higher, optimization shifts toward gaming the proxy itself.

        In reading speed drills, chasing raw words per minute without an immediate comprehension check produces classic Goodhart distortion: eyes race across text while mental encoding drops toward zero. Conversely, pairing speed with a recall threshold creates a balanced composite signal—effective WPM—that cannot be gamed by skimming blindly.

        Durable measurement systems resist distortion in two ways. First, they track counter-metrics alongside primary targets so gains cannot hide side effects. Second, they rotate or vary the evaluation format so performers optimize the underlying capability rather than surface test patterns.
        """
        return ReadingPassage(
            id: "builtin-goodhart-3",
            title: "When a Metric Stops Measuring Reality",
            source: .builtIn,
            difficulty: 3,
            wordCount: ReadingChunker.countWords(body),
            bodyMarkdown: body,
            expectedConcepts: ["goodhart", "metric", "target", "proxy", "comprehension", "counter-metric", "effective"],
            questions: [
                ComprehensionQuestion(
                    id: "q-good-1",
                    prompt: "What core failure occurs when a proxy metric becomes the sole target?",
                    options: [
                        "Data collection hardware fails more frequently",
                        "Optimization shifts from the real goal to gaming the proxy",
                        "Statistical correlations become permanently stronger",
                        "Regulators abandon all quantitative indicators"
                    ],
                    correctIndex: 1,
                    kind: .mainIdea,
                    explanation: "Attaching rewards solely to a proxy pushes behavior toward gaming the metric rather than improving the goal."
                ),
                ComprehensionQuestion(
                    id: "q-good-2",
                    prompt: "How does the passage illustrate Goodhart distortion in reading speed training?",
                    options: [
                        "Counting pages instead of paragraphs",
                        "Chasing raw WPM without recall checks so eyes move without encoding",
                        "Using larger fonts during nighttime study",
                        "Testing only once per year"
                    ],
                    correctIndex: 1,
                    kind: .detail,
                    explanation: "Racing through text without comprehension checks pushes raw WPM up while encoding drops."
                ),
                ComprehensionQuestion(
                    id: "q-good-3",
                    prompt: "Which strategy helps measurement systems resist gaming?",
                    options: [
                        "Hide all metrics from every participant forever",
                        "Track counter-metrics and vary evaluation formats",
                        "Reward the single fastest performer regardless of accuracy",
                        "Replace all quantitative metrics with intuition"
                    ],
                    correctIndex: 1,
                    kind: .detail,
                    explanation: "Pairing primary metrics with counter-metrics and varying test formats protects the underlying capability."
                ),
                ComprehensionQuestion(
                    id: "q-good-4",
                    prompt: "True, False, or Not Given: Charles Goodhart originally studied software engineering productivity.",
                    options: ["True", "False", "Not Given"],
                    correctIndex: 1,
                    kind: .trueFalseNotGiven,
                    explanation: "False—he observed the pattern in monetary policy in 1975."
                )
            ],
            category: "Systems Thinking"
        )
    }()

    // MARK: - Difficulty 3

    private static let passageThermalMassAndPassiveCooling: ReadingPassage = {
        let body = """
        ## Designing Buildings That Breathe With Night Air

        Long before mechanical air conditioning existed, desert builders kept interiors cool by pairing thick adobe walls with narrow shaded courtyards. The secret was not insulation alone, which merely slows heat transfer, but thermal mass—heavy materials like stone, concrete, and rammed earth that absorb large amounts of heat slowly.

        During scorching afternoons, high thermal mass soaks up incoming warmth without letting indoor air temperatures spike immediately. By late evening, however, that stored heat must be flushed out, or the building turns into a slow radiator overnight. Night-flush ventilation solves this by opening high and low vents after sunset, drawing cool outside air across the warm slabs to reset their thermal capacity before dawn.

        Modern low-energy offices combine phase-change panels with automated louver schedules to replicate this cycle cleanly. Yet thermal mass backfires in humid climates with warm nights: when outdoor temperatures never drop significantly after dark, stored daytime heat has nowhere to escape, making lightweight shaded structures far more comfortable.
        """
        return ReadingPassage(
            id: "builtin-thermal-3",
            title: "Designing Buildings That Breathe With Night Air",
            source: .builtIn,
            difficulty: 3,
            wordCount: ReadingChunker.countWords(body),
            bodyMarkdown: body,
            expectedConcepts: ["thermal", "mass", "insulation", "night", "ventilation", "heat", "climate", "humid"],
            questions: [
                ComprehensionQuestion(
                    id: "q-thm-1",
                    prompt: "How does thermal mass differ from insulation in the passage?",
                    options: [
                        "Thermal mass absorbs and stores heat slowly rather than merely slowing transfer",
                        "Thermal mass requires mechanical compressors",
                        "Insulation works only in desert climates",
                        "Thermal mass blocks all heat from entering stone"
                    ],
                    correctIndex: 0,
                    kind: .detail,
                    explanation: "Insulation slows heat transfer, whereas thermal mass absorbs large quantities of heat gradually."
                ),
                ComprehensionQuestion(
                    id: "q-thm-2",
                    prompt: "Why is night-flush ventilation essential for high-mass buildings?",
                    options: [
                        "To trap humidity inside the concrete slabs",
                        "To purge stored daytime heat before the next morning",
                        "To eliminate the need for any shading",
                        "To heat the interior during cold nights"
                    ],
                    correctIndex: 1,
                    kind: .mainIdea,
                    explanation: "Without night flushing, stored heat radiates indoors overnight instead of resetting for the next day."
                ),
                ComprehensionQuestion(
                    id: "q-thm-3",
                    prompt: "Where does heavy thermal mass perform poorly according to the final paragraph?",
                    options: [
                        "High-altitude arid plateaus",
                        "Humid regions where nighttime temperatures stay warm",
                        "Modern offices with automated louvers",
                        "Shaded courtyards with cool evenings"
                    ],
                    correctIndex: 1,
                    kind: .inference,
                    explanation: "In warm-night humid climates, stored daytime heat cannot escape after dark, favoring lightweight shaded designs."
                )
            ],
            category: "Architecture & Engineering"
        )
    }()

    // MARK: - Difficulty 4

    private static let passageSleepSpindlesAndConsolidation: ReadingPassage = {
        let body = """
        ## The Nightly Relay Between Hippocampus and Cortex

        Memories formed during waking hours do not immediately settle into their permanent neural homes. Newly encoded experiences rely heavily on the hippocampus—a fast-learning, capacity-limited buffer in the medial temporal lobe—while durable knowledge resides across distributed networks in the neocortex.

        During deep non-REM sleep, the brain runs a tightly synchronized relay to transfer high-priority traces from temporary storage into cortical networks. Slow oscillations sweeping across the cortex act like a conductor's downbeat, grouping faster bursts of thalamic activity called sleep spindles, which in turn nest ultra-fast hippocampal sharp-wave ripples. When those three rhythms lock in phase, memories replay at compressed speeds, strengthening matching cortical synapses.

        Crucially, this triage is selective rather than indiscriminate. Emotional salience, unresolved goals, and explicit expectations of future testing tag specific traces for priority replay. Cutting the second half of a night short disproportionately erases REM sleep, whereas truncating early deep sleep blunts slow-wave consolidation—explaining why late-night cramming paired with short sleep undermines both speed and synthesis.
        """
        return ReadingPassage(
            id: "builtin-sleep-4",
            title: "The Nightly Relay Between Hippocampus and Cortex",
            source: .builtIn,
            difficulty: 4,
            wordCount: ReadingChunker.countWords(body),
            bodyMarkdown: body,
            expectedConcepts: ["hippocampus", "neocortex", "oscillation", "spindle", "ripple", "consolidation", "replay", "sleep"],
            questions: [
                ComprehensionQuestion(
                    id: "q-slp-1",
                    prompt: "What role does the hippocampus play relative to the neocortex?",
                    options: [
                        "It acts as a slow, unlimited permanent archive",
                        "It serves as a fast-learning, capacity-limited temporary buffer",
                        "It generates REM dreams exclusively",
                        "It suppresses thalamic sleep spindles"
                    ],
                    correctIndex: 1,
                    kind: .detail,
                    explanation: "The hippocampus is described as a fast-learning, capacity-limited buffer before cortical transfer."
                ),
                ComprehensionQuestion(
                    id: "q-slp-2",
                    prompt: "How do slow oscillations, sleep spindles, and sharp-wave ripples work together?",
                    options: [
                        "They fire randomly to erase waking noise",
                        "They lock in phase to replay memories and strengthen cortical synapses",
                        "They prevent hippocampal activity during deep sleep",
                        "They occur only during brief afternoon naps"
                    ],
                    correctIndex: 1,
                    kind: .mainIdea,
                    explanation: "Phase-locking across the three rhythms drives compressed memory replay and cortical strengthening."
                ),
                ComprehensionQuestion(
                    id: "q-slp-3",
                    prompt: "What determines which memories receive priority replay?",
                    options: [
                        "Only memories encoded before noon",
                        "Salience, unresolved goals, and expectations of future testing",
                        "Total word length of the study material",
                        "Random selection by the visual cortex"
                    ],
                    correctIndex: 1,
                    kind: .detail,
                    explanation: "Emotional salience, unresolved goals, and expected future testing tag traces for priority replay."
                ),
                ComprehensionQuestion(
                    id: "q-slp-4",
                    prompt: "True, False, or Not Given: Cutting the second half of sleep primarily reduces early slow-wave sleep.",
                    options: ["True", "False", "Not Given"],
                    correctIndex: 1,
                    kind: .trueFalseNotGiven,
                    explanation: "False—the text states cutting the second half disproportionately erases REM sleep."
                )
            ],
            category: "Neuroscience"
        )
    }()

    // MARK: - Difficulty 4

    private static let passageEdgeComputingTradeoffs: ReadingPassage = {
        let body = """
        ## Local-First Inference vs. Cloud Scale

        Moving speech transcription and language analysis onto a user's laptop or phone changes the physics of software design. Sending audio to a remote data center buys access to massive parameter counts and elastic batching, yet introduces network round-trips, recurring API bills, and unavoidable privacy exposure whenever raw recordings leave the device.

        On-device models invert those constraints. Quantized neural networks running on unified memory and neural engines deliver sub-second responsiveness offline and guarantee that sensitive journals never cross a wire. The trade-off shifts from network latency to local thermal budgets, memory ceilings, and model footprint: a 70-megabyte tiny model loads instantly on mobile, whereas heavier models consume precious RAM and battery if left resident.

        Well-architected local-first apps reconcile this tension through tiered execution. Lightweight deterministic algorithms—such as lemmatization, phrase chunking, and local SQLite indexing—run synchronously in milliseconds, reserving quantized neural inference for bounded bursts like audio transcription. Users perceive immediate tactile feedback while retaining full sovereignty over their data.
        """
        return ReadingPassage(
            id: "builtin-edge-4",
            title: "Local-First Inference vs. Cloud Scale",
            source: .builtIn,
            difficulty: 4,
            wordCount: ReadingChunker.countWords(body),
            bodyMarkdown: body,
            expectedConcepts: ["local", "cloud", "quantized", "latency", "privacy", "memory", "deterministic", "inference"],
            questions: [
                ComprehensionQuestion(
                    id: "q-edg-1",
                    prompt: "Which constraints replace network latency when moving inference on-device?",
                    options: [
                        "Data center electricity tariffs and DNS propagation",
                        "Thermal budgets, memory ceilings, and model footprint",
                        "SQLite schema migrations",
                        "Fiber-optic bandwidth caps"
                    ],
                    correctIndex: 1,
                    kind: .detail,
                    explanation: "On-device execution trades network latency for local thermal limits, RAM ceilings, and model size."
                ),
                ComprehensionQuestion(
                    id: "q-edg-2",
                    prompt: "What does 'tiered execution' mean in the final paragraph?",
                    options: [
                        "Uploading audio to three separate cloud vendors",
                        "Using fast deterministic algorithms for instant UI and reserving neural models for bounded bursts",
                        "Running the largest neural network continuously in the background",
                        "Disabling offline support on mobile devices"
                    ],
                    correctIndex: 1,
                    kind: .mainIdea,
                    explanation: "Fast deterministic steps handle instant feedback while heavier quantized inference runs in bounded bursts."
                ),
                ComprehensionQuestion(
                    id: "q-edg-3",
                    prompt: "Which task is cited as an example of lightweight deterministic processing?",
                    options: [
                        "Elastic cloud batching",
                        "Lemmatization and SQLite indexing",
                        "Training massive parameter models",
                        "Video stream transcoding"
                    ],
                    correctIndex: 1,
                    kind: .detail,
                    explanation: "Lemmatization, phrase chunking, and SQLite indexing run synchronously in milliseconds."
                )
            ],
            category: "Software Architecture"
        )
    }()

    // MARK: - Difficulty 5

    private static let passageByzantineFaultTolerance: ReadingPassage = {
        let body = """
        ## Reaching Agreement When Nodes Lie

        In distributed systems, tolerating nodes that simply crash is far easier than surviving nodes that behave arbitrarily—sending conflicting votes to different peers or stalling selectively. Leslie Lamport, Robert Shostak, and Marshall Pease formalized this adversarial setting as the Byzantine Generals Problem: loyal commanders must agree on a unified plan despite traitors among them transmitting forged messages.

        Their foundational theorem established a strict threshold under asynchronous or unauthenticated conditions: to tolerate f Byzantine faults, a network requires at least 3f + 1 total participants. With only three nodes and one traitor, two honest nodes cannot distinguish whether the silent or contradictory third peer is malicious or whether the other honest peer is the liar. Adding a fourth node breaks the symmetry by ensuring any quorum of 2f + 1 nodes overlaps with another quorum in at least one honest participant.

        Practical protocols like PBFT and Tendermint pair this quorum intersection property with cryptographic signatures and view-change timers. While voting rounds add communication overhead quadratic in validator count—limiting committee sizes compared to crash-fault protocols like Raft—they provide deterministic finality: once a block commits with two-thirds quorum certificates, no honest fork can ever overwrite it.
        """
        return ReadingPassage(
            id: "builtin-bft-5",
            title: "Reaching Agreement When Nodes Lie",
            source: .builtIn,
            difficulty: 5,
            wordCount: ReadingChunker.countWords(body),
            bodyMarkdown: body,
            expectedConcepts: ["byzantine", "quorum", "fault", "honest", "finality", "protocol", "fork", "consensus"],
            questions: [
                ComprehensionQuestion(
                    id: "q-bft-1",
                    prompt: "Why do three nodes fail to tolerate a single Byzantine traitor?",
                    options: [
                        "Three nodes cannot run cryptographic hashes",
                        "The two honest nodes cannot tell which peer is lying when messages conflict",
                        "Network packets always drop in odd-sized clusters",
                        "Crash-fault tolerance requires 5 nodes"
                    ],
                    correctIndex: 1,
                    kind: .detail,
                    explanation: "With 3 nodes and 1 traitor, symmetry prevents honest peers from identifying who sent conflicting votes."
                ),
                ComprehensionQuestion(
                    id: "q-bft-2",
                    prompt: "Why must a quorum contain 2f + 1 nodes out of 3f + 1?",
                    options: [
                        "To guarantee any two quorums overlap in at least one honest node",
                        "To eliminate view-change timers completely",
                        "To reduce communication overhead below linear cost",
                        "To allow forks to overwrite committed blocks"
                    ],
                    correctIndex: 0,
                    kind: .inference,
                    explanation: "Two quorums of 2f+1 in a set of 3f+1 overlap by at least f+1 nodes, ensuring at least one honest node in common."
                ),
                ComprehensionQuestion(
                    id: "q-bft-3",
                    prompt: "What primary trade-off do BFT protocols accept relative to Raft?",
                    options: [
                        "They sacrifice deterministic finality for faster speed",
                        "Higher quadratic message overhead in exchange for deterministic finality despite malicious nodes",
                        "Inability to use digital signatures",
                        "Zero tolerance for node crashes"
                    ],
                    correctIndex: 1,
                    kind: .mainIdea,
                    explanation: "BFT protocols incur quadratic voting overhead (limiting committee size) to achieve deterministic finality under malicious faults."
                ),
                ComprehensionQuestion(
                    id: "q-bft-4",
                    prompt: "True, False, or Not Given: Once a block commits in PBFT with two-thirds quorum certificates, an honest fork can still reverse it later.",
                    options: ["True", "False", "Not Given"],
                    correctIndex: 1,
                    kind: .trueFalseNotGiven,
                    explanation: "False—deterministic finality ensures no honest fork can overwrite a committed block."
                )
            ],
            category: "Distributed Systems"
        )
    }()
}
