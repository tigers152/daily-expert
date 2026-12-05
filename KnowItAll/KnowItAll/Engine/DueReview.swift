import Foundation

/// Territory-wide review entry: three questions drawn from every due skill in a territory,
/// so the learner doesn't have to hunt for faded tiles one by one.
struct DueReview {
    let territory: Territory
    let lesson: Lesson
    let scope: [Lesson]
    let dueCount: Int
}

extension AppModel {
    func dueReview(for t: Territory, today: String = DayKey.today) -> DueReview? {
        let scope = t.allLessons.filter { state.lessons[$0.id] != nil }
        let due = Set(scope.flatMap { objectivesDue(in: $0, today: today) })
        guard !due.isEmpty else { return nil }
        let lesson = Lesson(id: "due-\(t.id)", title: "\(t.name) due skills", icon: "clock.badge.checkmark",
                            hook: "A few skills are due. Three quick questions, due ones first.",
                            outro: "Those skills are back on schedule.",
                            cards: [], review: nil, supplementalReview: nil)
        return DueReview(territory: t, lesson: lesson, scope: scope, dueCount: due.count)
    }
}
