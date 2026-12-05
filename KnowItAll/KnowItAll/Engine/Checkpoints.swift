import Foundation

/// KIA-023: optional unit checkpoints. Three scored decisions, cleared on two first-try successes
/// plus fixing every miss. Retries are free and alternate between the authored form and the review form.
struct CheckpointMeta: Codable, Identifiable, Hashable {
    let id: String
    let territory: String
    let afterUnit: String
    let requires: [String]
    let landmark: String
    let title: String
}

struct Checkpoint: Identifiable {
    let meta: CheckpointMeta
    let lesson: Lesson
    var id: String { meta.id }

    /// Form 0 is the authored play. Form 1 swaps each scored slot for its review counterpart.
    func cards(form: Int) -> [Card] {
        guard form % 2 == 1, let alt = lesson.review, !alt.isEmpty else { return lesson.cards }
        var altIter = alt.makeIterator()
        return lesson.cards.map { c in
            guard c.kind.isQuestion, let r = altIter.next() else { return c }
            return r
        }
    }
}

struct CheckpointRecord: Codable, Equatable {
    var attempts: Int = 0
    var firstClearedAt: Date?
    var bestFirstTry: Int = 0
}

struct CheckpointOutcome {
    let firstTry: Int
    let cleared: Bool
    let firstClear: Bool
    let lessonOutcome: LessonOutcome?
    var atlas: AtlasLine? = nil
}

enum CheckpointLibrary {
    static func load() -> [Checkpoint] {
        guard let url = Bundle.main.url(forResource: "checkpoints", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let metas = try? JSONDecoder().decode([CheckpointMeta].self, from: data),
              let lessons = try? JSONDecoder().decode([Lesson].self, from: data) else { return [] }
        return zip(metas, lessons).map { Checkpoint(meta: $0, lesson: $1) }
    }
}

extension AppModel {
    func checkpoint(after unit: Unit) -> Checkpoint? {
        checkpoints.first { $0.meta.afterUnit == unit.id }
    }

    func isUnlocked(_ cp: Checkpoint) -> Bool {
        cp.meta.requires.allSatisfy { state.lessons[$0] != nil }
    }

    func isCleared(_ cp: Checkpoint) -> Bool {
        state.checkpoints[cp.id]?.firstClearedAt != nil
    }

    /// Which form to play next: authored first, then alternate on each retry.
    func nextForm(_ cp: Checkpoint) -> Int { state.checkpoints[cp.id]?.attempts ?? 0 }

    /// Records the attempt. First clear also takes the ordinary daily-session credit once (0 checkpoint XP),
    /// so streak, daily goal and heavy-day logic run exactly as for a lesson. Mastery is untouched.
    func finishCheckpoint(_ cp: Checkpoint, firstTry: Int, receipt: String) -> CheckpointOutcome {
        var rec = state.checkpoints[cp.id] ?? CheckpointRecord()
        rec.attempts += 1
        rec.bestFirstTry = max(rec.bestFirstTry, firstTry)
        let cleared = firstTry >= 2
        let firstClear = cleared && rec.firstClearedAt == nil
        if firstClear { rec.firstClearedAt = .now }
        state.checkpoints[cp.id] = rec
        persist()
        var lessonOutcome: LessonOutcome?
        if firstClear {
            lessonOutcome = complete(lesson: cp.lesson, accuracy: Double(firstTry) / 3, xp: 0,
                                     bestCombo: 0, wasReview: false, receipt: receipt)
            // A shield or artifact line outranks the checkpoint line; otherwise Atlas marks the clear.
            if var o = lessonOutcome, o.shieldsUsed == 0, o.newArtifacts.isEmpty, let l = voice.line(.bossClear) {
                o.atlas = l
                lessonOutcome = o
            }
        }
        let line: AtlasLine? = firstClear ? nil : voice.line(cleared ? .bossClear : .checkpointRetry)
        return CheckpointOutcome(firstTry: firstTry, cleared: cleared, firstClear: firstClear, lessonOutcome: lessonOutcome, atlas: line)
    }
}
