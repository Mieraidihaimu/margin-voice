import Foundation

public enum WritingCatalog {
    public static let all: [WritingBite] = [
        blufPyramid,
        scqa,
        prep,
        whatSoWhatNowWhat,
        storySpine,
        showDontTell,
        contextTradeOffDecision,
        hookBridgeTakeaway,
        activeVoice,
        knownToNew,
        becauseButSo,
        claimEvidenceReasoning,
        argumentOutline,
        problemCauseSolution,
        pointByPointComparison,
        reverseOutline
    ]

    public static func bite(withId id: String) -> WritingBite? {
        all.first { $0.id == id }
    }

    public static func bites(in pillar: WritingPillar) -> [WritingBite] {
        all.filter { $0.pillar == pillar }
    }

    // MARK: - 1. BLUF / Pyramid Principle

    public static let blufPyramid = WritingBite(
        id: "bluf_pyramid",
        slug: "bluf-pyramid",
        title: "BLUF / Pyramid Principle",
        pillar: .clarityPersuasion,
        mentalModel: "State the recommendation in sentence one, then stack 2–3 supporting reasons underneath.",
        whenToUse: "Executive updates, scope changes, budget asks, or any message where busy readers skim the first line.",
        antiPattern: "Walking chronologically through every meeting and debugging step before finally revealing your ask at the end.",
        beforeExample: "So we ran the load test on Tuesday and noticed memory climbed after hour three, and then Maya checked the cache keys while we talked to infra, which means we probably aren't ready and might want to delay launch.",
        afterSegments: [
            WritingSegment(id: "bluf_seg_1", role: "Bottom Line", text: "Recommend delaying Friday's launch to Tuesday to fix a cache memory leak."),
            WritingSegment(id: "bluf_seg_2", role: "Reason 1", text: "Load testing shows memory climbs steadily after hour three and crashes workers."),
            WritingSegment(id: "bluf_seg_3", role: "Reason 2", text: "Fixing the eviction key takes one day, leaving Monday for a clean soak test."),
            WritingSegment(id: "bluf_seg_4", role: "Next Ask", text: "Confirm if Tuesday 10 AM works for the updated release window.")
        ],
        rubricCriteria: [
            RubricItem(id: "bluf_1", question: "Did the conclusion or recommendation land in the first sentence?"),
            RubricItem(id: "bluf_2", question: "Were supporting points grouped into 2–3 distinct reasons rather than a story?"),
            RubricItem(id: "bluf_3", question: "Did you omit chronological backstory that didn't serve the decision?"),
            RubricItem(id: "bluf_4", question: "Did you end with a clear decision or next step?")
        ],
        drills: [
            WritingDrill(
                id: "bluf_drill_1",
                biteId: "bluf_pyramid",
                title: "Delay Launch to VP",
                prompt: "Recommend delaying Friday's product launch by 4 days to your VP because onboarding latency spiked under load.",
                audience: "VP of Product",
                targetSeconds: 45,
                minSentences: 3,
                maxSentences: 4,
                starterCue: "My recommendation is to move Friday's launch to Tuesday because…"
            ),
            WritingDrill(
                id: "bluf_drill_2",
                biteId: "bluf_pyramid",
                title: "Vendor Switch Proposal",
                prompt: "Pitch switching your error-tracking vendor to your engineering lead to cut monthly spend by 40% without losing alerts.",
                audience: "Engineering Lead",
                targetSeconds: 60,
                minSentences: 3,
                maxSentences: 4,
                starterCue: "We should switch error tracking this quarter for three reasons…"
            ),
            WritingDrill(
                id: "bluf_drill_3",
                biteId: "bluf_pyramid",
                title: "Scope Cut Before Demo",
                prompt: "Tell your stakeholder that custom CSV export should wait until v1.1 so the core billing flow ships on time.",
                audience: "Design & PM Partner",
                targetSeconds: 45,
                minSentences: 3,
                maxSentences: 4,
                starterCue: "Let's defer custom CSV export to v1.1 so core billing ships Friday…"
            )
        ],
        iconName: "triangle"
    )

    // MARK: - 2. SCQA

    public static let scqa = WritingBite(
        id: "scqa",
        slug: "scqa",
        title: "SCQA",
        pillar: .clarityPersuasion,
        mentalModel: "Anchor on shared Situation, introduce Complication, pose the Question, deliver your Answer.",
        whenToUse: "Pitching a refactor, process change, or strategy shift to a skeptical audience that thinks things are fine.",
        antiPattern: "Jumping straight into your solution before the listener agrees there is an urgent problem.",
        beforeExample: "We need to rewrite our notification pipeline into an event queue right away because otherwise things are going to get really messy soon.",
        afterSegments: [
            WritingSegment(id: "scqa_seg_1", role: "Situation", text: "Our sync webhook handler currently delivers 10,000 notifications a day with zero ops overhead."),
            WritingSegment(id: "scqa_seg_2", role: "Complication", text: "Next month's enterprise tier adds 15x volume, which will exhaust worker threads and drop invoices."),
            WritingSegment(id: "scqa_seg_3", role: "Question", text: "How do we absorb 15x traffic without risking checkout timeouts?"),
            WritingSegment(id: "scqa_seg_4", role: "Answer", text: "Move webhook dispatch onto a lightweight background queue over the next two sprints.")
        ],
        rubricCriteria: [
            RubricItem(id: "scqa_1", question: "Did the Situation start with an uncontroversial fact the audience already agrees with?"),
            RubricItem(id: "scqa_2", question: "Did the Complication name a concrete tension or change making the status quo unsafe?"),
            RubricItem(id: "scqa_3", question: "Did the Answer directly resolve the central Question?")
        ],
        drills: [
            WritingDrill(
                id: "scqa_drill_1",
                biteId: "scqa",
                title: "Pitch a Test Suite Refactor",
                prompt: "Convince a skeptical team to spend 3 days stabilizing flaky UI tests before adding new features.",
                audience: "Product Squad",
                targetSeconds: 60,
                minSentences: 4,
                maxSentences: 5,
                starterCue: "Right now our feature velocity is strong, and the CI suite catches most regressions…"
            ),
            WritingDrill(
                id: "scqa_drill_2",
                biteId: "scqa",
                title: "Async Standup Shift",
                prompt: "Propose replacing daily 25-minute live standups with a 9:30 AM written check-in across two time zones.",
                audience: "Remote Team",
                targetSeconds: 45,
                minSentences: 3,
                maxSentences: 4,
                starterCue: "Our morning standup keeps everyone aligned on daily priorities…"
            ),
            WritingDrill(
                id: "scqa_drill_3",
                biteId: "scqa",
                title: "API Versioning Policy",
                prompt: "Introduce a 6-month deprecation window for legacy API endpoints to partners accustomed to indefinite support.",
                audience: "Platform Stakeholders",
                targetSeconds: 60,
                minSentences: 4,
                maxSentences: 5,
                starterCue: "Partners rely on our API stability across multi-year integrations…"
            )
        ],
        iconName: "arrow.triangle.branch"
    )

    // MARK: - 3. PREP

    public static let prep = WritingBite(
        id: "prep",
        slug: "prep",
        title: "PREP",
        pillar: .impromptuArgument,
        mentalModel: "Point → Reason → Example → restate Point to answer cleanly without trailing off.",
        whenToUse: "Unexpected Q&A questions, design critiques, interviews, or Slack replies where you need crisp conviction.",
        antiPattern: "Thinking out loud for 30 seconds, giving two disconnected anecdotes, and fading out with 'so yeah, that's my thought.'",
        beforeExample: "Well, I guess onboarding is kind of rough, like last week a user couldn't find the import button, and there's also the pricing page, so maybe we should rethink the checklist or something.",
        afterSegments: [
            WritingSegment(id: "prep_seg_1", role: "Point", text: "Cutting our onboarding checklist from six steps to two will lift day-one activation."),
            WritingSegment(id: "prep_seg_2", role: "Reason", text: "New users bail when we ask for team invites before they see any personal value."),
            WritingSegment(id: "prep_seg_3", role: "Example", text: "In Tuesday's usability sessions, 4 of 5 testers stalled on step three trying to pick workspace permissions."),
            WritingSegment(id: "prep_seg_4", role: "Point", text: "Trimming onboarding to import + first result removes that friction immediately.")
        ],
        rubricCriteria: [
            RubricItem(id: "prep_1", question: "Did you open with a clear, single-sentence Point?"),
            RubricItem(id: "prep_2", question: "Did you back it with one causal Reason and one concrete Example?"),
            RubricItem(id: "prep_3", question: "Did you close by restating the Point cleanly instead of trailing off?")
        ],
        drills: [
            WritingDrill(
                id: "prep_drill_1",
                biteId: "prep",
                title: "On-the-Spot AI Feature Question",
                prompt: "A director asks in a meeting: 'Why shouldn't we ship AI auto-replies in v1?' Give a crisp 45-second answer.",
                audience: "Product Director",
                targetSeconds: 45,
                minSentences: 3,
                maxSentences: 4,
                starterCue: "We should hold AI auto-replies until v2…"
            ),
            WritingDrill(
                id: "prep_drill_2",
                biteId: "prep",
                title: "Defend Local-First Architecture",
                prompt: "Answer why keeping user notes local-first on device beats cloud-first sync for early trust.",
                audience: "Technical Peer",
                targetSeconds: 45,
                minSentences: 3,
                maxSentences: 4,
                starterCue: "Local-first storage is our strongest differentiator right now…"
            ),
            WritingDrill(
                id: "prep_drill_3",
                biteId: "prep",
                title: "Why Smaller PRs Matter",
                prompt: "A teammate asks why you keep splitting features into 200-line pull requests instead of one big branch.",
                audience: "Teammate in Code Review",
                targetSeconds: 45,
                minSentences: 3,
                maxSentences: 4,
                starterCue: "Smaller pull requests actually get our features merged faster…"
            )
        ],
        iconName: "repeat.circle"
    )

    // MARK: - 4. What? So What? Now What?

    public static let whatSoWhatNowWhat = WritingBite(
        id: "what_so_what_now_what",
        slug: "what-so-what-now-what",
        title: "What? So What? Now What?",
        pillar: .impromptuArgument,
        mentalModel: "Separate the raw observation from its impact and the concrete next move.",
        whenToUse: "Incident updates, post-mortems, weekly status check-ins, or turning a messy observation into action.",
        antiPattern: "Dumping raw metrics or symptoms without explaining why they matter or who is doing what next.",
        beforeExample: "Latency on EU-West hit 900ms around noon and error rate bumped up a bit, we're looking at logs and checking the database pool.",
        afterSegments: [
            WritingSegment(id: "wsn_seg_1", role: "What", text: "EU-West checkout latency spiked from 120ms to 900ms for 18 minutes starting at 12:04 UTC."),
            WritingSegment(id: "wsn_seg_2", role: "So What", text: "Roughly 6% of EU carts timed out, though zero duplicate charges occurred."),
            WritingSegment(id: "wsn_seg_3", role: "Now What", text: "Traffic is already rerouted; I'm capping connection pool retries by 4 PM and sharing the post-mortem tomorrow.")
        ],
        rubricCriteria: [
            RubricItem(id: "wsn_1", question: "Was the 'What' purely factual without speculation or blame?"),
            RubricItem(id: "wsn_2", question: "Did 'So What' translate the observation into customer or team impact?"),
            RubricItem(id: "wsn_3", question: "Did 'Now What' name a specific owner, action, and timeframe?")
        ],
        drills: [
            WritingDrill(
                id: "wsn_drill_1",
                biteId: "what_so_what_now_what",
                title: "60-Second Incident Update",
                prompt: "Give a calm status update after a third-party search outage degraded your app's search bar for 20 minutes.",
                audience: "Support & Leadership Channel",
                targetSeconds: 60,
                minSentences: 3,
                maxSentences: 4,
                starterCue: "Between 2:10 and 2:30 PM, search queries returned stale results…"
            ),
            WritingDrill(
                id: "wsn_drill_2",
                biteId: "what_so_what_now_what",
                title: "User Interview Synthesis",
                prompt: "Share one surprising pattern from 5 user interviews where people ignored your main dashboard chart.",
                audience: "Product Team",
                targetSeconds: 45,
                minSentences: 3,
                maxSentences: 4,
                starterCue: "In five user sessions this week, nobody clicked our summary chart…"
            ),
            WritingDrill(
                id: "wsn_drill_3",
                biteId: "what_so_what_now_what",
                title: "Sprint Slippage Check-In",
                prompt: "Report mid-sprint that a payment SDK upgrade hit an undocumented iOS 17 signing snag.",
                audience: "Friday Demo / Standup",
                targetSeconds: 45,
                minSentences: 3,
                maxSentences: 4,
                starterCue: "The payment SDK upgrade hit a signing blocker on iOS 17 simulators…"
            )
        ],
        iconName: "list.number"
    )

    // MARK: - 5. Story Spine

    public static let storySpine = WritingBite(
        id: "story_spine",
        slug: "story-spine",
        title: "Story Spine",
        pillar: .storytelling,
        mentalModel: "Chain tight cause-and-effect beats: Routine → Catalyst → Escalation → Turning Point.",
        whenToUse: "Behavioral stories, customer case studies, or explaining how a hard lesson changed how you work.",
        antiPattern: "Listing disconnected events with 'and then… and then…' without a clear turning point or behavioral shift.",
        beforeExample: "We used to deploy on Fridays and one time a migration broke production and everyone stayed late, so now we try to be more careful with migrations.",
        afterSegments: [
            WritingSegment(id: "spine_seg_1", role: "Routine", text: "Every Friday at 4 PM, I used to merge schema migrations straight into main."),
            WritingSegment(id: "spine_seg_2", role: "Catalyst", text: "Until one unindexed table lock froze checkout for forty minutes during peak traffic."),
            WritingSegment(id: "spine_seg_3", role: "Consequence", text: "Because of that, support was flooded and we spent Friday night rolling back under pressure."),
            WritingSegment(id: "spine_seg_4", role: "Resolution", text: "Ever since, every migration runs through a staging row-count check and ships Monday mornings.")
        ],
        rubricCriteria: [
            RubricItem(id: "spine_1", question: "Did you establish the 'Before / Every day' baseline in one brief line?"),
            RubricItem(id: "spine_2", question: "Did events link via cause-and-effect ('because of that') rather than 'and then'?"),
            RubricItem(id: "spine_3", question: "Did the ending reveal a concrete habit or principle that changed?")
        ],
        drills: [
            WritingDrill(
                id: "spine_drill_1",
                biteId: "story_spine",
                title: "A Failure That Changed Your Craft",
                prompt: "Tell a 60-second story about a past mistake or missed assumption that permanently changed how you work.",
                audience: "Hiring Manager or Peer",
                targetSeconds: 60,
                minSentences: 4,
                maxSentences: 5,
                starterCue: "For my first two years, I always assumed…"
            ),
            WritingDrill(
                id: "spine_drill_2",
                biteId: "story_spine",
                title: "Customer Friction to Insight",
                prompt: "Narrate how watching one frustrated user struggle with your product sparked a major simplification.",
                audience: "All-Hands Demo",
                targetSeconds: 60,
                minSentences: 4,
                maxSentences: 5,
                starterCue: "We thought our export menu was self-explanatory…"
            ),
            WritingDrill(
                id: "spine_drill_3",
                biteId: "story_spine",
                title: "Turning Around a Stalled Project",
                prompt: "Explain how a project that kept slipping scope finally shipped cleanly after one hard trade-off.",
                audience: "Team Retrospective",
                targetSeconds: 60,
                minSentences: 4,
                maxSentences: 5,
                starterCue: "For six weeks, our redesign kept absorbing new requests…"
            )
        ],
        iconName: "point.topleft.down.to.point.bottomright.curvepath"
    )

    // MARK: - 6. Show, Don't Tell

    public static let showDontTell = WritingBite(
        id: "show_dont_tell",
        slug: "show-dont-tell",
        title: "Show, Don't Tell",
        pillar: .storytelling,
        mentalModel: "Replace fuzzy adjectives ('fast', 'frustrating', 'great') with one observable scene or metric.",
        whenToUse: "Product copy, peer feedback, design reviews, and anywhere vague praise or complaints fail to persuade.",
        antiPattern: "Stacking empty intensifiers like 'super intuitive', 'really slow', or 'very collaborative' without proof.",
        beforeExample: "The new voice capture workflow is super fast and really intuitive, and users found the old one super frustrating.",
        afterSegments: [
            WritingSegment(id: "sdt_seg_1", role: "Concrete Scene", text: "Before, capturing a passing thought took four clicks and waiting three seconds for a modal."),
            WritingSegment(id: "sdt_seg_2", role: "Observable Proof", text: "Now a single Option–Space press opens the mic in under 100ms and drops the transcript straight onto the active step."),
            WritingSegment(id: "sdt_seg_3", role: "Human Reaction", text: "In testing, users stayed mid-sentence without glancing away from their notes.")
        ],
        rubricCriteria: [
            RubricItem(id: "sdt_1", question: "Did you strip out abstract adjectives like 'great', 'terrible', or 'intuitive'?"),
            RubricItem(id: "sdt_2", question: "Did you include at least one specific number, action, or sensory detail?"),
            RubricItem(id: "sdt_3", question: "Could a camera or stopwatch verify the scene you described?")
        ],
        drills: [
            WritingDrill(
                id: "sdt_drill_1",
                biteId: "show_dont_tell",
                title: "Specific Peer Praise",
                prompt: "Rewrite 'Alex is a super helpful and proactive teammate' into a 45-second specific shout-out.",
                audience: "Team Shout-out / Review",
                targetSeconds: 45,
                minSentences: 3,
                maxSentences: 4,
                starterCue: "On Wednesday when the build broke an hour before demo, Alex…"
            ),
            WritingDrill(
                id: "sdt_drill_2",
                biteId: "show_dont_tell",
                title: "Make Performance Real",
                prompt: "Describe why your app feels 'blazing fast' without using the words fast, quick, smooth, or snappy.",
                audience: "Release Notes Reader",
                targetSeconds: 45,
                minSentences: 3,
                maxSentences: 4,
                starterCue: "Press record, speak two sentences, and by the time your thumb lifts…"
            ),
            WritingDrill(
                id: "sdt_drill_3",
                biteId: "show_dont_tell",
                title: "Bug Impact Without Hyperbole",
                prompt: "Explain why a form-reset bug is 'awful UX' by walking through what a real user actually experiences.",
                audience: "Bug Triage Meeting",
                targetSeconds: 45,
                minSentences: 3,
                maxSentences: 4,
                starterCue: "A user spends four minutes filling out tax details, hits one invalid ZIP code, and…"
            )
        ],
        iconName: "eye"
    )

    // MARK: - 7. Context -> Trade-off -> Decision

    public static let contextTradeOffDecision = WritingBite(
        id: "context_tradeoff_decision",
        slug: "context-tradeoff-decision",
        title: "Context → Trade-off → Decision",
        pillar: .technicalCrisp,
        mentalModel: "Frame the constraint, steelman the rejected option honestly, then commit to the choice.",
        whenToUse: "Architecture Decision Records (ADRs), design docs, roadmap trade-offs, and technical proposals.",
        antiPattern: "Presenting your favorite option as having zero downsides while strawmanning the alternative.",
        beforeExample: "We're going to use SQLite instead of a cloud backend because cloud backends are overkill and SQLite is obviously better for our app.",
        afterSegments: [
            WritingSegment(id: "ctd_seg_1", role: "Context", text: "Users speak sensitive reflections into MarginVoice and expect zero latency offline."),
            WritingSegment(id: "ctd_seg_2", role: "Trade-off", text: "Cloud sync would give instant multi-device history, while local SQLite requires manual export—but avoids server trust and auth complexity."),
            WritingSegment(id: "ctd_seg_3", role: "Decision", text: "We're standardizing on local SQLite with GRDB for v1 and revisiting optional iCloud sync after core retention is proven.")
        ],
        rubricCriteria: [
            RubricItem(id: "ctd_1", question: "Did you name the primary constraint shaping the decision?"),
            RubricItem(id: "ctd_2", question: "Did you acknowledge a real strength of the rejected option and a real cost of your choice?"),
            RubricItem(id: "ctd_3", question: "Did you finish with a clear, time-bounded commitment or revisit trigger?")
        ],
        drills: [
            WritingDrill(
                id: "ctd_drill_1",
                biteId: "context_tradeoff_decision",
                title: "Build vs. Buy Summary",
                prompt: "Summarize why your team chose an off-the-shelf transcription library over building a custom wrapper.",
                audience: "Architecture Review",
                targetSeconds: 60,
                minSentences: 3,
                maxSentences: 4,
                starterCue: "Given our two-person team and Q2 launch deadline…"
            ),
            WritingDrill(
                id: "ctd_drill_2",
                biteId: "context_tradeoff_decision",
                title: "Voice-First vs. Rich Text Editor",
                prompt: "Explain why v1 optimizes for 60-second voice drills with simple text fallback rather than a full rich-text editor.",
                audience: "Design Doc Readers",
                targetSeconds: 60,
                minSentences: 3,
                maxSentences: 4,
                starterCue: "Our goal is daily 2-minute practice completion, not long-form drafting…"
            ),
            WritingDrill(
                id: "ctd_drill_3",
                biteId: "context_tradeoff_decision",
                title: "Monolith vs. Microservice Split",
                prompt: "Argue for keeping background transcription jobs inside the core service for the next 6 months.",
                audience: "Platform Engineering",
                targetSeconds: 60,
                minSentences: 3,
                maxSentences: 4,
                starterCue: "Right now our peak volume is 200 jobs an hour with a team of four…"
            )
        ],
        iconName: "scale.3d"
    )

    // MARK: - 8. Hook -> Bridge -> Takeaway

    public static let hookBridgeTakeaway = WritingBite(
        id: "hook_bridge_takeaway",
        slug: "hook-bridge-takeaway",
        title: "Hook → Bridge → Takeaway",
        pillar: .technicalCrisp,
        mentalModel: "Earn attention in line one, connect to the listener's world, and land one memorable point.",
        whenToUse: "Slack announcements, lightning talks, newsletter intros, or opening a high-stakes presentation.",
        antiPattern: "Starting with 'Hi everyone, today I want to talk a little bit about…' and burying the punchline.",
        beforeExample: "Hey team, I wanted to share a quick update about our weekly release notes and why I think we should probably change how we write them going forward.",
        afterSegments: [
            WritingSegment(id: "hbt_seg_1", role: "Hook", text: "Last month, 78% of our release announcement clicks came from the first 12 words."),
            WritingSegment(id: "hbt_seg_2", role: "Bridge", text: "When we open Slack updates with ticket numbers, teammates mute the channel before reaching the feature."),
            WritingSegment(id: "hbt_seg_3", role: "Takeaway", text: "Lead every changelog with the user outcome first, and link ticket IDs at the bottom.")
        ],
        rubricCriteria: [
            RubricItem(id: "hbt_1", question: "Did the first sentence create curiosity, contrast, or a crisp stat without throat-clearing?"),
            RubricItem(id: "hbt_2", question: "Did the Bridge connect that hook directly to the audience's daily work?"),
            RubricItem(id: "hbt_3", question: "Is the final Takeaway short enough to repeat verbatim?")
        ],
        drills: [
            WritingDrill(
                id: "hbt_drill_1",
                biteId: "hook_bridge_takeaway",
                title: "Slack Team Announcement",
                prompt: "Announce a new 'No-Meeting Wednesday Morning' experiment in #engineering so people actually read and adopt it.",
                audience: "#engineering Slack Channel",
                targetSeconds: 45,
                minSentences: 3,
                maxSentences: 4,
                starterCue: "Our average engineer currently gets only 45 uninterrupted minutes before lunch…"
            ),
            WritingDrill(
                id: "hbt_drill_2",
                biteId: "hook_bridge_takeaway",
                title: "Lightning Talk Opener",
                prompt: "Open a 3-minute lightning talk on why spoken practice beats passive reading for learning communication frameworks.",
                audience: "Friday Lightning Talks",
                targetSeconds: 45,
                minSentences: 3,
                maxSentences: 4,
                starterCue: "You can highlight a book ten times and still freeze when a VP asks 'So what?'"
            ),
            WritingDrill(
                id: "hbt_drill_3",
                biteId: "hook_bridge_takeaway",
                title: "Customer Changelog Intro",
                prompt: "Write a 3-sentence release note introducing offline voice drills for commuters.",
                audience: "App Users",
                targetSeconds: 45,
                minSentences: 3,
                maxSentences: 4,
                starterCue: "Subway tunnels shouldn't interrupt your best ideas."
            )
        ],
        iconName: "megaphone"
    )
}
