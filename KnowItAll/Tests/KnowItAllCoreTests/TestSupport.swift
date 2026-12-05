import Foundation
@testable import KnowItAllCore

/// Shared builders and file access for the engine tests.
/// Nothing here touches AppModel, because AppModel saves to the real Application Support folder.
enum Fixture {
    /// KnowItAll/KnowItAll/Content, found relative to this file so tests do not depend on the bundle.
    static let contentDir: URL = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()   // KnowItAllCoreTests
        .deletingLastPathComponent()   // Tests
        .deletingLastPathComponent()   // package root (KnowItAll)
        .appendingPathComponent("KnowItAll/Content", isDirectory: true)

    static func data(_ name: String) throws -> Data {
        try Data(contentsOf: contentDir.appendingPathComponent("\(name).json"))
    }

    static func concept(_ title: String) -> Card {
        Card(kind: .concept, title: title, body: "Body text.")
    }

    /// Four options, correct answer at index 1.
    static func mcq(_ id: String, objective: String = "test.objective") -> Card {
        Card(kind: .mcq, prompt: "Question \(id)?", options: ["A", "B", "C", "D"], answer: .index(1),
             explain: "Because.", objectiveId: objective, questionId: id)
    }

    static func lesson(_ id: String = "t1", cards: [Card], review: [Card]? = nil) -> Lesson {
        Lesson(id: id, title: "Test lesson", icon: "bolt.fill", hook: "Hook.", outro: "Outro.",
               cards: cards, review: review, supplementalReview: nil)
    }

    static func session(_ lesson: Lesson, review: Bool = false, combo: Int = 0,
                        reviewSlots: [ReviewSlot] = [], checkpointCards: [Card]? = nil,
                        onAnswer: @escaping (Bool, Int) -> Void = { _, _ in }) -> LessonSession {
        LessonSession(lesson: lesson, review: review, startingCombo: combo, voice: AtlasVoice(),
                      reviewSlots: reviewSlots, checkpointCards: checkpointCards, onAnswer: onAnswer)
    }
}
