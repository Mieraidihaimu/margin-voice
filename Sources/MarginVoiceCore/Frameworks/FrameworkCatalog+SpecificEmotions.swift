extension FrameworkCatalog {
    public static let love = ThinkingFramework(
        id: "emotion-love",
        name: "Love",
        category: .specificEmotions,
        purpose: "Savor a moment of affection. Share it if you like.",
        estimatedMinutes: 4,
        iconName: "heart",
        triggerKeywords: [
            "affection", "tenderness", "fondness", "closeness", "connection", "gratitude",
            "I'm in love", "I feel love", "falling in love", "I miss them", "I care about them",
            "my heart feels full"
        ],
        steps: [
            FrameworkStepTemplate(
                id: "love-1",
                stepNumber: 1,
                title: "Pick a Moment",
                roleBadge: "Notice",
                explorationQuestions: [
                    "When did you feel love most clearly today or recently?",
                    "Who or what was that love for?"
                ],
                articulationCue: "Start with “I felt love when…” and describe one moment."
            ),
            FrameworkStepTemplate(
                id: "love-2",
                stepNumber: 2,
                title: "Stay with a Detail",
                roleBadge: "Savor",
                explorationQuestions: [
                    "What small detail would you like to stay with a little longer?",
                    "How does it feel to remember that detail now?"
                ],
                articulationCue: "Describe one detail you can still see, hear, or feel."
            ),
            FrameworkStepTemplate(
                id: "love-3",
                stepNumber: 3,
                title: "Name What You Cherish",
                roleBadge: "Appreciate",
                explorationQuestions: [
                    "What does this moment show you about what you cherish?",
                    "Is there another feeling alongside the affection?"
                ],
                articulationCue: "Try “What I cherish is…” and give any mixed feelings room."
            ),
            FrameworkStepTemplate(
                id: "love-4",
                stepNumber: 4,
                title: "Keep or Share",
                roleBadge: "Choose",
                explorationQuestions: [
                    "Would you rather keep the moment private, save it, or share an appreciation?",
                    "If you do want to share it, what would feel welcome?"
                ],
                articulationCue: "End with a line to keep, or name one welcome way to express the affection."
            )
        ]
    )

    public static let hate = ThinkingFramework(
        id: "emotion-hate",
        name: "Hate",
        category: .specificEmotions,
        purpose: "Name what fuels the feeling and choose a boundary that gives you room.",
        estimatedMinutes: 5,
        iconName: "flame",
        triggerKeywords: [
            "hatred", "loathing", "contempt", "disgust", "resentment", "rage",
            "I hate them", "I can't stand them", "I'm furious", "I feel bitter"
        ],
        steps: [
            FrameworkStepTemplate(
                id: "hate-1",
                stepNumber: 1,
                title: "Give It a Name",
                roleBadge: "Name",
                explorationQuestions: [
                    "Does this feel like hatred, rage, disgust, resentment, or a mix?",
                    "What brought the feeling up today?"
                ],
                articulationCue: "Try “I feel ___ when ___” using one detail about what happened."
            ),
            FrameworkStepTemplate(
                id: "hate-2",
                stepNumber: 2,
                title: "Recognize the Hurt",
                roleBadge: "Understand",
                explorationQuestions: [
                    "What felt harmful, unjust, or intolerable?",
                    "What matters to you that was hurt or crossed?"
                ],
                articulationCue: "Complete “What crossed a line for me was…”"
            ),
            FrameworkStepTemplate(
                id: "hate-3",
                stepNumber: 3,
                title: "Put Space Before Action",
                roleBadge: "Pause",
                explorationQuestions: [
                    "What could wait until you’ve had some distance?",
                    "Would stepping away, muting a thread, or speaking to someone you trust give you room?"
                ],
                articulationCue: "Choose a way to pause or step away without retaliating."
            ),
            FrameworkStepTemplate(
                id: "hate-4",
                stepNumber: 4,
                title: "Set Your Boundary",
                roleBadge: "Protect",
                explorationQuestions: [
                    "What contact, if any, feels safe and workable for you?",
                    "What boundary can you hold even if the other person never agrees?"
                ],
                articulationCue: "Name a boundary you can keep. Forgiveness can stay off the table."
            )
        ]
    )

    public static let jealousy = ThinkingFramework(
        id: "emotion-jealousy",
        name: "Jealousy",
        category: .specificEmotions,
        purpose: "Separate what you noticed from what you fear, then decide what you need.",
        estimatedMinutes: 5,
        iconName: "person.2",
        triggerKeywords: [
            "jealous", "envy", "envious", "comparison", "possessive", "insecure",
            "I feel left out", "I'm being replaced", "I wish I had what they have", "I'm comparing myself"
        ],
        steps: [
            FrameworkStepTemplate(
                id: "jealousy-1",
                stepNumber: 1,
                title: "Describe What You Noticed",
                roleBadge: "Observe",
                explorationQuestions: [
                    "What did you actually see or hear when jealousy showed up?",
                    "What would someone else have been able to observe?"
                ],
                articulationCue: "Begin with “What I saw or heard was…”"
            ),
            FrameworkStepTemplate(
                id: "jealousy-2",
                stepNumber: 2,
                title: "Separate the Story",
                roleBadge: "Distinguish",
                explorationQuestions: [
                    "What did you assume that moment meant?",
                    "What about the situation is still unknown?"
                ],
                articulationCue: "Try “The story I’m telling myself is… What I don’t know yet is…”"
            ),
            FrameworkStepTemplate(
                id: "jealousy-3",
                stepNumber: 3,
                title: "Hear the Need",
                roleBadge: "Identify",
                explorationQuestions: [
                    "Are you afraid of losing something, or longing for something someone else has?",
                    "What would help you feel more secure, included, or seen?"
                ],
                articulationCue: "Complete “Underneath the jealousy, I want or need…”"
            ),
            FrameworkStepTemplate(
                id: "jealousy-4",
                stepNumber: 4,
                title: "Choose a Respectful Response",
                roleBadge: "Choose",
                explorationQuestions: [
                    "Would a private reflection, a pause, or a direct request help?",
                    "If you make a request, how can you leave the other person free to say no?"
                ],
                articulationCue: "Name one thing you can do yourself, or draft a request that leaves room for their answer."
            )
        ]
    )

    public static let disappointment = ThinkingFramework(
        id: "emotion-disappointment",
        name: "Disappointment",
        category: .specificEmotions,
        purpose: "Name what you hoped for and give the loss time to register.",
        estimatedMinutes: 4,
        iconName: "cloud.drizzle",
        triggerKeywords: [
            "disappointments", "disappointed", "letdown", "setback", "deflated", "discouraged",
            "I feel let down", "it didn't work out", "I got my hopes up", "rejection"
        ],
        steps: [
            FrameworkStepTemplate(
                id: "disappointment-1",
                stepNumber: 1,
                title: "Name the Hope",
                roleBadge: "Hope",
                explorationQuestions: [
                    "What outcome were you hoping for?",
                    "What would that outcome have meant to you?"
                ],
                articulationCue: "Begin with “I was hoping for… because…”"
            ),
            FrameworkStepTemplate(
                id: "disappointment-2",
                stepNumber: 2,
                title: "Name What Happened",
                roleBadge: "Describe",
                explorationQuestions: [
                    "What happened instead?",
                    "What part of the difference is hardest to take in?"
                ],
                articulationCue: "Complete “What happened was… and the hardest part is…”"
            ),
            FrameworkStepTemplate(
                id: "disappointment-3",
                stepNumber: 3,
                title: "Make Space for the Loss",
                roleBadge: "Acknowledge",
                explorationQuestions: [
                    "What do you miss or wish you had been able to experience?",
                    "What would it sound like to acknowledge that loss kindly?"
                ],
                articulationCue: "Try “It makes sense this hurts. I lost…” Pause there if you need to."
            ),
            FrameworkStepTemplate(
                id: "disappointment-4",
                stepNumber: 4,
                title: "Decide What Can Wait",
                roleBadge: "Care",
                explorationQuestions: [
                    "Would rest, company, or a practical next step help today?",
                    "What decision can you leave until you’ve had more time?"
                ],
                articulationCue: "Name something that would support you now, or give yourself time to decide."
            )
        ]
    )

    public static let fear = ThinkingFramework(
        id: "emotion-fear",
        name: "Fear",
        category: .specificEmotions,
        purpose: "Check your safety first, then separate what’s happening from what you anticipate.",
        estimatedMinutes: 4,
        iconName: "shield",
        triggerKeywords: [
            "afraid", "scared", "frightened", "dread", "anxious", "panic", "alarm", "unsafe",
            "I'm scared", "I feel unsafe", "something bad will happen", "I'm afraid"
        ],
        steps: [
            FrameworkStepTemplate(
                id: "fear-1",
                stepNumber: 1,
                title: "Check Whether You’re Safe",
                roleBadge: "Safety",
                explorationQuestions: [
                    "Are you in immediate danger or unsure whether you’re safe?",
                    "If you need help or a safer place, what can you reach right now?"
                ],
                articulationCue: "If you may be in immediate danger, pause this guide and focus on getting to safety and reaching help."
            ),
            FrameworkStepTemplate(
                id: "fear-2",
                stepNumber: 2,
                title: "Notice the Present",
                roleBadge: "Orient",
                explorationQuestions: [
                    "If it feels safe to continue, what can you see or hear around you right now?",
                    "What is happening at this moment that you can verify?"
                ],
                articulationCue: "Name one thing you can sense and one thing you know right now."
            ),
            FrameworkStepTemplate(
                id: "fear-3",
                stepNumber: 3,
                title: "Name What You Anticipate",
                roleBadge: "Separate",
                explorationQuestions: [
                    "What are you afraid might happen?",
                    "What part is happening now, and what part is still uncertain?"
                ],
                articulationCue: "Try “What’s happening now is… What I’m worried might happen is…”"
            ),
            FrameworkStepTemplate(
                id: "fear-4",
                stepNumber: 4,
                title: "Choose Support",
                roleBadge: "Support",
                explorationQuestions: [
                    "What manageable step would give you more safety, support, or information?",
                    "Who could help you take it, if you want company?"
                ],
                articulationCue: "Name one small step, or name who you want to reach out to."
            )
        ]
    )

    public static let wonder = ThinkingFramework(
        id: "emotion-wonder",
        name: "Wonder",
        category: .specificEmotions,
        purpose: "Linger with something remarkable and make room for curiosity.",
        estimatedMinutes: 4,
        iconName: "sparkle.magnifyingglass",
        triggerKeywords: [
            "awe", "amazement", "marvel", "curiosity", "beauty", "fascinated", "speechless",
            "it took my breath away", "I feel wonder", "I feel awe", "I'm in awe", "I'm blown away",
            "I can't stop looking"
        ],
        steps: [
            FrameworkStepTemplate(
                id: "wonder-1",
                stepNumber: 1,
                title: "Return to the Scene",
                roleBadge: "Recall",
                explorationQuestions: [
                    "What stopped you in your tracks or drew you in?",
                    "Where were you, and what was the first thing you noticed?"
                ],
                articulationCue: "Describe the scene through one sound, shape, movement, or color."
            ),
            FrameworkStepTemplate(
                id: "wonder-2",
                stepNumber: 2,
                title: "Look a Little Longer",
                roleBadge: "Linger",
                explorationQuestions: [
                    "What detail becomes more interesting the longer you look at it?",
                    "What sensations or feelings are here as you linger?"
                ],
                articulationCue: "Stay with one detail for a few seconds and describe what catches your attention."
            ),
            FrameworkStepTemplate(
                id: "wonder-3",
                stepNumber: 3,
                title: "Follow a Question",
                roleBadge: "Explore",
                explorationQuestions: [
                    "What surprised you about the experience?",
                    "What question does it leave you curious about?"
                ],
                articulationCue: "Begin “I wonder…” and let the question stay open."
            ),
            FrameworkStepTemplate(
                id: "wonder-4",
                stepNumber: 4,
                title: "Keep a Trace",
                roleBadge: "Remember",
                explorationQuestions: [
                    "What image or phrase would bring the moment back?",
                    "Would you like to revisit it, share it, or enjoy it as it is?"
                ],
                articulationCue: "Keep a single image or phrase, or take a quiet moment with what you noticed."
            )
        ]
    )
}
