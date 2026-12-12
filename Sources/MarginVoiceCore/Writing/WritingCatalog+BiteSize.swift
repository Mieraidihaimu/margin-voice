extension WritingCatalog {
    public static let activeVoice = WritingBite(
        id: "active_voice",
        slug: "active-voice",
        title: "Active Voice",
        pillar: .biteSizeWriting,
        mentalModel: "Name who does the work, give them a strong verb, then say what changes. Keep the whole action in one sentence.",
        whenToUse: "Handoffs, announcements and instructions where readers need to know who is responsible.",
        antiPattern: "Hiding the action in phrases like ‘a review will be conducted’ or guessing who did it.",
        beforeExample: "A review of the final proofs will be carried out by Jo before noon.",
        afterSegments: [
            WritingSegment(id: "active_actor", role: "Who", text: "Jo"),
            WritingSegment(id: "active_verb", role: "Action", text: "will review"),
            WritingSegment(id: "active_object", role: "What & when", text: "the final proofs before noon.")
        ],
        rubricCriteria: [
            RubricItem(id: "active_1", question: "Does the sentence start with the person or group doing the work?"),
            RubricItem(id: "active_2", question: "Does the main verb name the action directly?"),
            RubricItem(id: "active_3", question: "Did you preserve the original timing, details and level of certainty?")
        ],
        drills: [
            WritingDrill(
                id: "active_drill_1", biteId: "active_voice",
                title: "The Refund",
                prompt: "Rewrite this notice in one sentence. ‘A refund of £12 will be issued by the box office within five days.’",
                audience: "Ticket holder",
                targetSeconds: 45, minSentences: 1, maxSentences: 1,
                starterCue: "The box office will…"
            ),
            WritingDrill(
                id: "active_drill_2", biteId: "active_voice",
                title: "The Missing Keys",
                prompt: "Make the action clear without turning a possibility into a promise. ‘A spare key may be provided by the caretaker after six.’",
                audience: "New tenant",
                targetSeconds: 45, minSentences: 1, maxSentences: 1,
                starterCue: "The caretaker may…"
            ),
            WritingDrill(
                id: "active_drill_3", biteId: "active_voice",
                title: "Your Next Handoff",
                prompt: "Pick a task from your day that someone has agreed to do. Write a one-sentence handoff naming the person, the action and the deadline.",
                audience: "A teammate",
                targetSeconds: 45, minSentences: 1, maxSentences: 1,
                starterCue: "[Name] will…"
            )
        ],
        iconName: "person.fill"
    )

    public static let knownToNew = WritingBite(
        id: "known_to_new",
        slug: "known-to-new",
        title: "Known to New",
        pillar: .biteSizeWriting,
        mentalModel: "End one sentence with a new idea. Pick it up at the start of the next sentence, then add one more detail.",
        whenToUse: "Transitions between sentences in an explanation, a scene or a paragraph of background.",
        antiPattern: "Changing the subject twice and leaving readers to work out how the facts connect.",
        beforeExample: "The bakery has a small courtyard. We eat breakfast under a fig tree there.",
        afterSegments: [
            WritingSegment(id: "known_1", role: "Introduce", text: "Behind the bakery is a small courtyard."),
            WritingSegment(id: "known_2", role: "Pick up", text: "In that courtyard we eat breakfast under a fig tree.")
        ],
        rubricCriteria: [
            RubricItem(id: "known_1", question: "Does the first sentence end on the idea you want to develop?"),
            RubricItem(id: "known_2", question: "Can you underline a clear reference to that idea near the start of sentence two?"),
            RubricItem(id: "known_3", question: "Does the second sentence add a detail the reader just became ready for?")
        ],
        drills: [
            WritingDrill(
                id: "known_drill_1", biteId: "known_to_new",
                title: "A Map in the Attic",
                prompt: "Link two facts in two sentences. You found a folded map in the attic. A pencil line on the map stops at your house.",
                audience: "Short story reader",
                targetSeconds: 45, minSentences: 2, maxSentences: 2,
                starterCue: "In the attic I found…"
            ),
            WritingDrill(
                id: "known_drill_2", biteId: "known_to_new",
                title: "Where Files Go",
                prompt: "Explain that the app puts deleted photos in a recovery folder and empties that folder after 30 days. Use the folder to connect the sentences.",
                audience: "First-time user",
                targetSeconds: 45, minSentences: 2, maxSentences: 2,
                starterCue: "When you delete a photo, it goes into…"
            ),
            WritingDrill(
                id: "known_drill_3", biteId: "known_to_new",
                title: "A Familiar Place",
                prompt: "Introduce a place you know by ending a sentence on one object there. Begin the next sentence with that object and reveal why it matters.",
                audience: "A friend visiting for the first time",
                targetSeconds: 45, minSentences: 2, maxSentences: 2,
                starterCue: "Just inside the door you'll see…"
            )
        ],
        iconName: "link"
    )

    public static let becauseButSo = WritingBite(
        id: "because_but_so",
        slug: "because-but-so",
        title: "Because, But, So",
        pillar: .biteSizeWriting,
        mentalModel: "Finish the same sentence three ways. Use ‘because’ for a reason, ‘but’ for a complication and ‘so’ for a consequence.",
        whenToUse: "Exploring an idea before choosing which angle to develop in a paragraph.",
        antiPattern: "Changing the starting claim each time or giving the same reason in three different words.",
        beforeExample: "I write on the train. There are good and bad things about it.",
        afterSegments: [
            WritingSegment(id: "bbs_seg_1", role: "Reason", text: "I write on the train because nobody expects me to answer the door."),
            WritingSegment(id: "bbs_seg_2", role: "Tension", text: "I write on the train, but I rarely get a seat."),
            WritingSegment(id: "bbs_seg_3", role: "Result", text: "I write on the train, so I keep a pencil in my coat.")
        ],
        rubricCriteria: [
            RubricItem(id: "bbs_1", question: "Did you keep the same opening words in all three sentences?"),
            RubricItem(id: "bbs_2", question: "Does ‘because’ explain why the claim holds and ‘but’ introduce a real tension?"),
            RubricItem(id: "bbs_3", question: "Does ‘so’ show something that follows from the opening claim?")
        ],
        drills: [
            WritingDrill(
                id: "bbs_drill_1", biteId: "because_but_so",
                title: "A Quiet Sunday",
                prompt: "Finish ‘I keep Sundays free’ three ways using because, but and so. Draw on a real or imagined weekend.",
                audience: "Journal reader",
                targetSeconds: 45, minSentences: 3, maxSentences: 3,
                starterCue: "I keep Sundays free because…"
            ),
            WritingDrill(
                id: "bbs_drill_2", biteId: "because_but_so",
                title: "The Late Bus",
                prompt: "Start each sentence with ‘The last bus leaves at nine’. Give a reason, a complication for a passenger and a consequence.",
                audience: "Local reporter",
                targetSeconds: 45, minSentences: 3, maxSentences: 3,
                starterCue: "The last bus leaves at nine because…"
            ),
            WritingDrill(
                id: "bbs_drill_3", biteId: "because_but_so",
                title: "Find Your Angle",
                prompt: "Choose a change you want to make. Repeat your proposal three times, adding a reason, a drawback and an implication in turn.",
                audience: "Someone affected by the change",
                targetSeconds: 45, minSentences: 3, maxSentences: 3,
                starterCue: "We should … because…"
            )
        ],
        iconName: "arrow.triangle.branch"
    )

    public static let claimEvidenceReasoning = WritingBite(
        id: "claim_evidence_reasoning",
        slug: "claim-evidence-reasoning",
        title: "Claim, Evidence, Reasoning",
        pillar: .biteSizeWriting,
        mentalModel: "Build a paragraph around one claim. Give a specific observation, then explain how it supports the claim.",
        whenToUse: "An essay paragraph, a review or a short analysis where the reader might interpret the evidence differently.",
        antiPattern: "Dropping in a number or quotation and expecting it to make the argument on its own.",
        beforeExample: "The café needs a clearer menu. Six people asked about milk.",
        afterSegments: [
            WritingSegment(id: "cer_seg_1", role: "Claim", text: "The café should list the milk options on the menu."),
            WritingSegment(id: "cer_seg_2", role: "Evidence", text: "In ten minutes, six customers asked the cashier which milks were available."),
            WritingSegment(id: "cer_seg_3", role: "Reasoning", text: "A visible list would let people make that choice while they wait in line.")
        ],
        rubricCriteria: [
            RubricItem(id: "cer_1", question: "Could a reader disagree with your opening claim?"),
            RubricItem(id: "cer_2", question: "Did you give one concrete observation the reader can check?"),
            RubricItem(id: "cer_3", question: "Did you explain the link without claiming more than the evidence supports?")
        ],
        drills: [
            WritingDrill(
                id: "cer_drill_1", biteId: "claim_evidence_reasoning",
                title: "The Empty Sign-Up Sheet",
                prompt: "Nine of twelve volunteers asked where to sign up, even though a sheet sat behind the counter. Make a case for moving it.",
                audience: "Event coordinator",
                targetSeconds: 45, minSentences: 3, maxSentences: 3,
                starterCue: "The sign-up sheet belongs…"
            ),
            WritingDrill(
                id: "cer_drill_2", biteId: "claim_evidence_reasoning",
                title: "Read Between the Lines",
                prompt: "A character sets two places for dinner every night but always eats alone. Offer an interpretation, cite the detail and explain your reading.",
                audience: "Book club",
                targetSeconds: 45, minSentences: 3, maxSentences: 3,
                starterCue: "I think the character is…"
            ),
            WritingDrill(
                id: "cer_drill_3", biteId: "claim_evidence_reasoning",
                title: "A Small Review",
                prompt: "Recommend a tool you use for one specific task. Describe a moment when you used it and explain why that moment supports your verdict.",
                audience: "A friend choosing a tool",
                targetSeconds: 45, minSentences: 3, maxSentences: 3,
                starterCue: "For … I'd choose…"
            )
        ],
        iconName: "text.alignleft"
    )
}
