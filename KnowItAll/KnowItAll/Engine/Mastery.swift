import Foundation

/// KIA-022: objective-level retrieval and mastery.
/// Each skill (objectiveId) has its own stage and due day. Only a first, unassisted answer
/// to a due objective in a delayed review changes its stage. A miss never dims a completed lesson
/// permanently; it schedules a repair for tomorrow.
enum MasteryStage: Int, Codable, CaseIterable {
    case seen, recalled, steady, surveyed

    var name: String {
        switch self {
        case .seen: "Seen"
        case .recalled: "Recalled"
        case .steady: "Steady"
        case .surveyed: "Surveyed"
        }
    }

    var nextDueDays: Int {
        switch self {
        case .seen: 1
        case .recalled: 3
        case .steady: 7
        case .surveyed: 21
        }
    }

    var promoted: MasteryStage { MasteryStage(rawValue: min(rawValue + 1, MasteryStage.surveyed.rawValue)) ?? .surveyed }
}

struct ObjectiveRecord: Codable, Equatable {
    var stage: MasteryStage = .seen
    var dueDay: String
    var repair: Bool = false
    var lastEvidenceDay: String?
    var lastEvidenceQuestionId: String?

    func isDue(on today: String) -> Bool { dueDay <= today }
}

enum ReviewRole: String, Codable { case due, practice }

/// A question picked for an objective review, with whether it can move mastery.
struct ReviewSlot: Identifiable {
    let card: Card
    let role: ReviewRole
    var id: String { card.questionId ?? card.id }
}

enum MasteryConfig {
    static let repairDueDays = 1
    static let sessionQuestions = 3
}

extension DayKey {
    static func add(_ days: Int, to key: String) -> String {
        guard let d = date(key), let n = Calendar(identifier: .gregorian).date(byAdding: .day, value: days, to: d) else { return key }
        return Self.key(n)
    }
}

extension Lesson {
    /// Scored questions eligible for objective reviews: original review pool plus supplemental variants.
    var objectiveReviewPool: [Card] { (review ?? []) + (supplementalReview ?? []) }
    var objectiveIDs: Set<String> {
        Set((questionCards + objectiveReviewPool).compactMap(\.objectiveId))
    }
}

extension AppModel {
    // MARK: Seeding and migration

    /// First guided completion seeds Seen for each distinct objective, due the next learning day.
    func seedObjectives(for lesson: Lesson, today: String = DayKey.today) {
        for oid in lesson.objectiveIDs where state.objectives[oid] == nil {
            state.objectives[oid] = ObjectiveRecord(dueDay: DayKey.add(1, to: today))
        }
    }

    /// One-time, idempotent import of completed lessons into objective history.
    func migrateObjectivesIfNeeded() {
        guard state.objectiveMigrationVersion < 1 else { return }
        let today = DayKey.today
        for l in allLessons where state.lessons[l.id] != nil {
            seedObjectives(for: l, today: today)
        }
        state.objectiveMigrationVersion = 1
    }

    // MARK: Status

    func objectivesDue(in lesson: Lesson, today: String = DayKey.today) -> [String] {
        lesson.objectiveIDs.filter { state.objectives[$0]?.isDue(on: today) == true }.sorted()
    }

    var totalDueObjectives: Int {
        let today = DayKey.today
        return state.objectives.values.filter { $0.isDue(on: today) }.count
    }

    /// Readable tile detail, e.g. "grid.storage.duration: Steady. Review Friday."
    func objectiveStatus(_ oid: String) -> String? {
        guard let r = state.objectives[oid] else { return nil }
        let today = DayKey.today
        let when: String
        if r.isDue(on: today) {
            when = "Due now"
        } else if let d = DayKey.date(r.dueDay) {
            let f = DateFormatter(); f.dateFormat = DayKey.daysBetween(today, r.dueDay) < 7 ? "EEEE" : "MMM d"
            when = "Review \(f.string(from: d))"
        } else { when = "" }
        return "\(r.stage.name)\(r.repair ? ", needs another look" : ""). \(when)."
    }

    // MARK: Selection

    /// Three questions: due objectives first (oldest due, repair first, then oldest evidence, then id),
    /// one slot each, then practice fill from the same scope. Unseen variants first, least recently shown after.
    func reviewSlots(for lessons: [Lesson], today: String = DayKey.today) -> [ReviewSlot] {
        let completed = lessons.filter { state.lessons[$0.id] != nil }
        var byObjective: [String: [Card]] = [:]
        for l in completed {
            for c in l.objectiveReviewPool {
                guard let oid = c.objectiveId else { continue }
                byObjective[oid, default: []].append(c)
            }
        }
        func shown(_ c: Card) -> Date { state.questionLastShown[c.questionId ?? c.id] ?? .distantPast }
        func pick(_ cards: [Card], repair: Bool) -> Card? {
            cards.sorted { a, b in
                if repair {
                    let sa = (a.kind == .mcq || a.kind == .tf) ? 0 : 1
                    let sb = (b.kind == .mcq || b.kind == .tf) ? 0 : 1
                    if sa != sb { return sa < sb }
                }
                let ta = shown(a), tb = shown(b)
                if ta != tb { return ta < tb }
                return (a.questionId ?? "") < (b.questionId ?? "")
            }.first
        }

        let due = byObjective.keys.compactMap { oid -> (String, ObjectiveRecord)? in
            guard let r = state.objectives[oid], r.isDue(on: today) else { return nil }
            return (oid, r)
        }.sorted { a, b in
            if a.1.dueDay != b.1.dueDay { return a.1.dueDay < b.1.dueDay }
            if a.1.repair != b.1.repair { return a.1.repair }
            if (a.1.lastEvidenceDay ?? "") != (b.1.lastEvidenceDay ?? "") { return (a.1.lastEvidenceDay ?? "") < (b.1.lastEvidenceDay ?? "") }
            return a.0 < b.0
        }

        var slots: [ReviewSlot] = []
        var used = Set<String>()
        for (oid, rec) in due where slots.count < MasteryConfig.sessionQuestions {
            if let c = pick(byObjective[oid] ?? [], repair: rec.repair) {
                slots.append(ReviewSlot(card: c, role: .due))
                used.insert(c.questionId ?? c.id)
            }
        }
        // Practice fill: other skills first, then other variants.
        let dueIDs = Set(due.map(\.0))
        let all = byObjective.flatMap { $0.value }.filter { !used.contains($0.questionId ?? $0.id) }
        let otherSkills = all.filter { !dueIDs.contains($0.objectiveId ?? "") }.sorted { shown($0) < shown($1) }
        let sameSkills = all.filter { dueIDs.contains($0.objectiveId ?? "") }.sorted { shown($0) < shown($1) }
        for c in otherSkills + sameSkills where slots.count < MasteryConfig.sessionQuestions {
            guard !used.contains(c.questionId ?? c.id) else { continue }
            slots.append(ReviewSlot(card: c, role: .practice))
            used.insert(c.questionId ?? c.id)
        }
        return slots
    }

    func markShown(_ card: Card) {
        state.questionLastShown[card.questionId ?? card.id] = .now
    }

    // MARK: Evidence

    /// Call on the first answer to a due slot. Returns true if mastery changed.
    @discardableResult
    func recordEvidence(card: Card, correct: Bool, today: String = DayKey.today) -> Bool {
        guard let oid = card.objectiveId, var r = state.objectives[oid], r.isDue(on: today) else { return false }
        if let last = r.lastEvidenceDay, today <= last { return false }
        if correct {
            r.stage = r.stage.promoted
            r.repair = false
            r.dueDay = DayKey.add(r.stage.nextDueDays, to: today)
        } else {
            r.repair = true
            r.dueDay = DayKey.add(MasteryConfig.repairDueDays, to: today)
        }
        r.lastEvidenceDay = today
        r.lastEvidenceQuestionId = card.questionId
        state.objectives[oid] = r
        persist()
        return true
    }
}

/// Turns "grid.storage.duration" into "Storage duration" for tile details.
enum ObjectiveName {
    static func display(_ oid: String) -> String {
        let parts = oid.split(separator: ".").dropFirst()
        let words = parts.joined(separator: " ")
        return words.prefix(1).uppercased() + words.dropFirst()
    }
}
