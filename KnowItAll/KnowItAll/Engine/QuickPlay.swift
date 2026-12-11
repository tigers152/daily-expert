import Foundation

/// One tap review across every territory: three questions, due skills first, with practice questions filling in when
/// nothing is due. About a minute. There is no countdown: timers on questions are outside the solo design (KIA-005),
/// so "a minute" is the size of the round, not a clock.
struct QuickPlay {
    let lesson: Lesson
    let scope: [Lesson]
    let dueCount: Int

    /// Every lesson the learner has completed, in any territory.
    static func scope(territories: [Territory], state: ProgressState) -> [Lesson] {
        territories.flatMap(\.allLessons).filter { state.lessons[$0.id] != nil }
    }
}

extension AppModel {
    /// Nil until the learner has finished a lesson, since there is nothing to review before that.
    func quickPlay(today: String = DayKey.today) -> QuickPlay? {
        let scope = QuickPlay.scope(territories: territories, state: state)
        guard !scope.isEmpty else { return nil }
        let due = Set(scope.flatMap { objectivesDue(in: $0, today: today) })
        let lesson = Lesson(id: "quick-play", title: "Quick play", icon: "bolt.fill",
                            hook: due.isEmpty ? "Nothing is due. A quick round keeps your skills warm."
                                              : "A quick round, about a minute. Due skills come first.",
                            outro: "Done. That round keeps your skills warm.",
                            cards: [], review: nil, supplementalReview: nil)
        return QuickPlay(lesson: lesson, scope: scope, dueCount: due.count)
    }
}
