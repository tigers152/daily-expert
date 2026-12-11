import Foundation

/// KIA-005: after two or more days away, the next lesson opens with one easy question the learner already
/// got right, so the first thing back is a win. Pure functions, no state, easy to test.
enum WarmUp {
    static let awayDays = 2

    /// Whole calendar days between the last answer and now. Nil if the learner has never answered.
    static func daysAway(since last: Date?, now: Date = .now, calendar: Calendar = .current) -> Int? {
        guard let last else { return nil }
        return calendar.dateComponents([.day], from: calendar.startOfDay(for: last), to: calendar.startOfDay(for: now)).day
    }

    static func isAway(since last: Date?, now: Date = .now, calendar: Calendar = .current) -> Bool {
        (daysAway(since: last, now: now, calendar: calendar) ?? 0) >= awayDays
    }

    /// A multiple choice or true/false question from another lesson that the learner answered right before.
    /// First choice: a question that earned mastery evidence. Otherwise: a guided question from a lesson
    /// finished with high accuracy (the app does not record each question's result, only the lesson's best).
    static func pick<G: RandomNumberGenerator>(state: ProgressState, lessons: [Lesson], excluding lessonID: String,
                                               using g: inout G) -> Card? {
        func easy(_ c: Card) -> Bool { (c.kind == .mcq || c.kind == .tf) && c.questionId != nil }
        let others = lessons.filter { $0.id != lessonID }
        let evidence = Set(state.objectives.values.compactMap(\.lastEvidenceQuestionId))
        if !evidence.isEmpty {
            let pool = others.flatMap { $0.cards + ($0.review ?? []) + ($0.supplementalReview ?? []) }
                .filter { easy($0) && evidence.contains($0.questionId ?? "") }
            if let c = pool.randomElement(using: &g) { return c }
        }
        let solid = others.filter { (state.lessons[$0.id]?.completions ?? 0) > 0 && (state.lessons[$0.id]?.bestAccuracy ?? 0) >= 0.8 }
        let pool = solid.flatMap(\.cards).filter(easy)
        return pool.randomElement(using: &g)
    }
}
