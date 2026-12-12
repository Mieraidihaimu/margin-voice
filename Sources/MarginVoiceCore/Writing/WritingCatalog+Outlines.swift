extension WritingCatalog {
    public static let argumentOutline = WritingBite(
        id: "argument_outline",
        slug: "argument-outline",
        title: "Argument Outline",
        pillar: .outlinesAndStructure,
        mentalModel: "Plan an essay in five sentences. State a thesis, give two reasons, raise the strongest objection and answer it.",
        whenToUse: "Planning an opinion piece, a persuasive essay or a proposal for a divided audience.",
        antiPattern: "Listing topics as headings without deciding what each section will argue.",
        beforeExample: "Write about school gardens, vegetables, science lessons and the problem of watering over summer.",
        afterSegments: [
            WritingSegment(id: "argument_seg_1", role: "Thesis", text: "Every primary school should grow a small vegetable garden."),
            WritingSegment(id: "argument_seg_2", role: "Reason 1", text: "Measuring the same plants each week gives pupils a way to test predictions about growth."),
            WritingSegment(id: "argument_seg_3", role: "Reason 2", text: "A shared harvest gives children a reason to taste unfamiliar vegetables."),
            WritingSegment(id: "argument_seg_4", role: "Objection", text: "Teachers cannot spend their summer holidays watering a school garden."),
            WritingSegment(id: "argument_seg_5", role: "Reply", text: "Schools can grow quick crops like radishes and harvest them before term ends.")
        ],
        rubricCriteria: [
            RubricItem(id: "argument_1", question: "Does the thesis take a position a reader could challenge?"),
            RubricItem(id: "argument_2", question: "Could each reason become a separate section with its own evidence?"),
            RubricItem(id: "argument_3", question: "Would a thoughtful critic recognize the objection as their own?"),
            RubricItem(id: "argument_4", question: "Does the reply address that objection or narrow the thesis to account for it?")
        ],
        drills: [
            WritingDrill(
                id: "argument_drill_1", biteId: "argument_outline",
                title: "A Car-Free Street",
                prompt: "Outline an editorial on closing the high street to cars on Saturdays. Give two reasons for your position, then raise and answer a shopkeeper's objection.",
                audience: "Local newspaper readers",
                targetSeconds: 60, minSentences: 5, maxSentences: 5,
                starterCue: "On Saturdays, the high street should…"
            ),
            WritingDrill(
                id: "argument_drill_2", biteId: "argument_outline",
                title: "Books We Abandon",
                prompt: "Plan an essay on whether a book club should welcome members who quit halfway through the book. Write a thesis, two distinct reasons, a counterargument and a reply.",
                audience: "Book club members",
                targetSeconds: 60, minSentences: 5, maxSentences: 5,
                starterCue: "Readers who stopped halfway should…"
            ),
            WritingDrill(
                id: "argument_drill_3", biteId: "argument_outline",
                title: "A View You Hold",
                prompt: "Choose a belief a friend disputes. Outline a short essay in five topic sentences, giving two reasons and saving the last two sentences for your friend's best objection and your reply.",
                audience: "A skeptical friend",
                targetSeconds: 60, minSentences: 5, maxSentences: 5,
                starterCue: "I think we should…"
            )
        ],
        iconName: "list.number"
    )

    public static let problemCauseSolution = WritingBite(
        id: "problem_cause_solution",
        slug: "problem-cause-solution",
        title: "Problem, Cause, Solution",
        pillar: .outlinesAndStructure,
        mentalModel: "Give each section of a proposal one job. Show the problem, explain its cause, propose a fix and say how to test it.",
        whenToUse: "Organizing a briefing, a grant proposal or a report that asks someone to act.",
        antiPattern: "Starting with a favorite solution and treating the cause as obvious.",
        beforeExample: "We should print bigger signs for the repair café. People turn up too late and get upset.",
        afterSegments: [
            WritingSegment(id: "pcs_seg_1", role: "Problem", text: "Last Saturday the repair café turned away eight people in its final hour."),
            WritingSegment(id: "pcs_seg_2", role: "Cause", text: "Our poster lists the closing time but leaves out the earlier deadline for accepting repairs."),
            WritingSegment(id: "pcs_seg_3", role: "Solution", text: "Put the repair deadline next to the opening time on every poster."),
            WritingSegment(id: "pcs_seg_4", role: "Test", text: "Over the next four Saturdays, count how many people arrive after the deadline.")
        ],
        rubricCriteria: [
            RubricItem(id: "pcs_1", question: "Does the opening show who is affected and what goes wrong?"),
            RubricItem(id: "pcs_2", question: "Did you identify a plausible cause and flag any uncertainty?"),
            RubricItem(id: "pcs_3", question: "Does the proposed change act directly on that cause?"),
            RubricItem(id: "pcs_4", question: "Would the final check tell you whether the original problem improved?")
        ],
        drills: [
            WritingDrill(
                id: "pcs_drill_1", biteId: "problem_cause_solution",
                title: "Missed Rehearsals",
                prompt: "Five singers went to the old hall after a venue change appeared only in a group chat. Outline a proposal for the choir. Give one sentence each to the problem, likely cause, fix and test.",
                audience: "Choir committee",
                targetSeconds: 60, minSentences: 4, maxSentences: 4,
                starterCue: "At our last rehearsal, five singers…"
            ),
            WritingDrill(
                id: "pcs_drill_2", biteId: "problem_cause_solution",
                title: "A Queue at the Door",
                prompt: "The museum queue spills outside on wet days. Visitors stop in the doorway to fold umbrellas. Outline a report on the bottleneck, its likely cause, a low-cost change and how to measure its effect.",
                audience: "Museum director",
                targetSeconds: 60, minSentences: 4, maxSentences: 4,
                starterCue: "When it rains, visitors…"
            ),
            WritingDrill(
                id: "pcs_drill_3", biteId: "problem_cause_solution",
                title: "A Recurring Frustration",
                prompt: "Pick a recurring problem in your week. Outline a one-page proposal with a sentence for the symptom, a possible explanation, a change you can make and a check for next week.",
                audience: "Your future self",
                targetSeconds: 60, minSentences: 4, maxSentences: 4,
                starterCue: "This week I lost time when…"
            )
        ],
        iconName: "wrench.and.screwdriver"
    )

    public static let pointByPointComparison = WritingBite(
        id: "point_by_point_comparison",
        slug: "point-by-point-comparison",
        title: "Point-by-Point Comparison",
        pillar: .outlinesAndStructure,
        mentalModel: "Frame the choice. Compare both options on one criterion per section. Close by explaining which criterion matters most.",
        whenToUse: "Outlining a comparative essay, a buying guide or a decision memo for readers weighing two options.",
        antiPattern: "Describing one option in full, then judging the other by a different set of criteria.",
        beforeExample: "The hall is cheap and has a stage. The library is near the station and has room for everyone. Where should we hold the reading?",
        afterSegments: [
            WritingSegment(id: "compare_seg_1", role: "Choice", text: "Our evening reading needs a venue that visiting poets can reach by train."),
            WritingSegment(id: "compare_seg_2", role: "Cost", text: "The hall costs £60 to hire and the library costs £90."),
            WritingSegment(id: "compare_seg_3", role: "Access", text: "The hall is a half-hour walk from the station while the library is across the road."),
            WritingSegment(id: "compare_seg_4", role: "Verdict", text: "The library is worth the extra £30 because poets can stay for questions and still catch the last train.")
        ],
        rubricCriteria: [
            RubricItem(id: "compare_1", question: "Does the opening establish whose choice this is and what they need?"),
            RubricItem(id: "compare_2", question: "Does each middle section compare both options on the same criterion?"),
            RubricItem(id: "compare_3", question: "Does the verdict explain why one criterion carries more weight for this reader?")
        ],
        drills: [
            WritingDrill(
                id: "compare_drill_1", biteId: "point_by_point_comparison",
                title: "The Morning Commute",
                prompt: "Outline a guide for a commuter who starts at eight. The bus takes 40 minutes and costs £2. The train takes 20 minutes and costs £6. Give time and cost their own sections, then recommend a route.",
                audience: "New colleague",
                targetSeconds: 60, minSentences: 4, maxSentences: 4,
                starterCue: "To get to work by eight, you can…"
            ),
            WritingDrill(
                id: "compare_drill_2", biteId: "point_by_point_comparison",
                title: "Two Endings",
                prompt: "Outline a review of two endings to a mystery. The book names the thief but leaves the motive open. The film reveals the motive but hides the thief. Compare identity and motive in separate sections, then judge which ending works better.",
                audience: "Film club",
                targetSeconds: 60, minSentences: 4, maxSentences: 4,
                starterCue: "For a reader who enjoys solving puzzles…"
            ),
            WritingDrill(
                id: "compare_drill_3", biteId: "point_by_point_comparison",
                title: "A Choice You Face",
                prompt: "Pick two real options and outline a decision memo. Frame the choice, compare both options on two criteria in separate sentences and explain which priority decides it.",
                audience: "Someone sharing the decision",
                targetSeconds: 60, minSentences: 4, maxSentences: 4,
                starterCue: "We're choosing between…"
            )
        ],
        iconName: "rectangle.split.2x1"
    )

    public static let reverseOutline = WritingBite(
        id: "reverse_outline",
        slug: "reverse-outline",
        title: "Reverse Outline",
        pillar: .outlinesAndStructure,
        mentalModel: "Summarize what each paragraph does in a draft. Look for a gap, repeat or jump, then describe one edit to fix it.",
        whenToUse: "Revising an existing article, essay or report when the sections feel out of order.",
        antiPattern: "Polishing individual sentences before checking what each paragraph contributes to the piece.",
        beforeExample: "¶1 We should extend library hours.\n¶2 The library shuts at five, just as the evening students arrive.\n¶3 We need a later closing time.",
        afterSegments: [
            WritingSegment(id: "reverse_seg_1", role: "¶1", text: "The opening proposes longer hours."),
            WritingSegment(id: "reverse_seg_2", role: "¶2", text: "The second paragraph explains who misses out under the current timetable."),
            WritingSegment(id: "reverse_seg_3", role: "¶3", text: "The closing repeats the proposal without adding a plan."),
            WritingSegment(id: "reverse_seg_4", role: "Edit", text: "Replace the last paragraph with a trial schedule so readers can picture the change.")
        ],
        rubricCriteria: [
            RubricItem(id: "reverse_1", question: "Did you map each paragraph in its current order?"),
            RubricItem(id: "reverse_2", question: "Does each summary name the paragraph's job, such as giving evidence or introducing a question?"),
            RubricItem(id: "reverse_3", question: "Did you identify a specific gap, repetition or jump?"),
            RubricItem(id: "reverse_4", question: "Does the final edit say what to change and how it helps the reader?")
        ],
        drills: [
            WritingDrill(
                id: "reverse_drill_1", biteId: "reverse_outline",
                title: "A Jumbled Guide",
                prompt: "Map each paragraph's job in order, then suggest one move to help a beginner.\n¶1 Drain the pasta.\n¶2 Boil the pasta until tender.\n¶3 Toss it with the sauce.",
                audience: "Cookbook editor",
                targetSeconds: 60, minSentences: 4, maxSentences: 4,
                starterCue: "The opening describes…"
            ),
            WritingDrill(
                id: "reverse_drill_2", biteId: "reverse_outline",
                title: "The Missing Link",
                prompt: "Summarize what each paragraph does, then name one edit that would strengthen this appeal.\n¶1 Our orchard needs more volunteers.\n¶2 The orchard opened in 1982.\n¶3 Sign up for a Saturday shift.",
                audience: "Newsletter editor",
                targetSeconds: 60, minSentences: 4, maxSentences: 4,
                starterCue: "The first paragraph names…"
            ),
            WritingDrill(
                id: "reverse_drill_3", biteId: "reverse_outline",
                title: "Revisit Your Draft",
                prompt: "Take three consecutive paragraphs from something you've written. Describe each paragraph's job in one sentence, then propose a cut, addition or move to improve the flow.",
                audience: "Yourself as editor",
                targetSeconds: 60, minSentences: 4, maxSentences: 4,
                starterCue: "My first paragraph sets up…"
            )
        ],
        iconName: "arrow.up.arrow.down"
    )
}
