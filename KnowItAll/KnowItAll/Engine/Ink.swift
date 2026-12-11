import Foundation

/// KIA-005 item 3: a small ink wallet and one optional daily quest. Ink buys optional map choices only. It never
/// unlocks an instructional prerequisite, and XP, shields and fragments are untouched by it.
enum InkRules {
    static let cap = 20
    /// Ink for the first three reward-bearing sessions of a local day. Later sessions earn none.
    static let perSession = [2, 1, 1]
    static let questBonus = 1
    static let previewCost = 4

    static func earnedForSession(index: Int) -> Int {
        perSession.indices.contains(index) ? perSession[index] : 0
    }

    /// Overflow past the cap is discarded with no alert.
    static func add(_ amount: Int, to balance: Int) -> Int { min(cap, balance + max(0, amount)) }
}

enum QuestKind: String, Codable, Equatable {
    case review, newLesson

    var title: String {
        switch self {
        case .review: "Finish one review"
        case .newLesson: "Finish one new lesson"
        }
    }
}

/// Today's optional objective. Stored with its day, so reopening the app never changes it.
struct DailyQuest: Codable, Equatable {
    var day: String
    var kind: QuestKind
    var done: Bool = false
}

enum QuestPicker {
    /// Unlocks on the third active day: two earlier days with XP.
    static func isUnlocked(xpByDay: [String: Int], today: String) -> Bool {
        xpByDay.filter { $0.key < today && $0.value > 0 }.count >= 2
    }

    /// The quest for today. Keeps an existing one for the same day. Prefers a due review, else a new lesson, else none.
    static func offer(existing: DailyQuest?, xpByDay: [String: Int], today: String, hasDueReview: Bool, hasNewLesson: Bool) -> DailyQuest? {
        if let q = existing, q.day == today { return q }
        guard isUnlocked(xpByDay: xpByDay, today: today) else { return nil }
        if hasDueReview { return DailyQuest(day: today, kind: .review) }
        if hasNewLesson { return DailyQuest(day: today, kind: .newLesson) }
        return nil
    }

    static func matches(_ q: DailyQuest, wasReview: Bool, firstCompletion: Bool) -> Bool {
        switch q.kind {
        case .review: wasReview
        case .newLesson: !wasReview && firstCompletion
        }
    }
}
