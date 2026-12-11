import XCTest
@testable import KnowItAllCore

/// KIA-005: after two or more days away, the next lesson opens with one easy question already answered right.
final class WarmUpTests: XCTestCase {
    private var cal: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c }
    private func day(_ d: Int, hour: Int = 12) -> Date {
        cal.date(from: DateComponents(year: 2026, month: 12, day: d, hour: hour))!
    }

    func testAwayMeansTwoOrMoreCalendarDays() {
        XCTAssertNil(WarmUp.daysAway(since: nil, now: day(10), calendar: cal))
        XCTAssertFalse(WarmUp.isAway(since: nil, now: day(10), calendar: cal))
        XCTAssertFalse(WarmUp.isAway(since: day(10, hour: 1), now: day(10, hour: 23), calendar: cal), "same day")
        XCTAssertFalse(WarmUp.isAway(since: day(9, hour: 23), now: day(10, hour: 1), calendar: cal), "yesterday")
        XCTAssertTrue(WarmUp.isAway(since: day(8, hour: 23), now: day(10, hour: 1), calendar: cal), "two calendar days")
        XCTAssertTrue(WarmUp.isAway(since: day(1), now: day(10), calendar: cal))
    }

    private func lessons() -> [Lesson] {
        [Fixture.lesson("a1", cards: [Fixture.concept("c"), Fixture.mcq("a1.q1"), Card(kind: .tf, statement: "T?", answer: .bool(true), explain: "x", objectiveId: "o", questionId: "a1.q2")]),
         Fixture.lesson("b1", cards: [Fixture.concept("c2"), Fixture.mcq("b1.q1")])]
    }

    func testPrefersAQuestionThatEarnedMasteryEvidence() {
        var s = ProgressState()
        var o = ObjectiveRecord(dueDay: "2026-12-20"); o.lastEvidenceQuestionId = "b1.q1"; s.objectives["x"] = o
        var g = SystemRandomNumberGenerator()
        for _ in 0..<20 {
            XCTAssertEqual(WarmUp.pick(state: s, lessons: lessons(), excluding: "a1", using: &g)?.questionId, "b1.q1")
        }
    }

    func testNeverPicksFromTheLessonAboutToStart() {
        var s = ProgressState()
        var o = ObjectiveRecord(dueDay: "2026-12-20"); o.lastEvidenceQuestionId = "b1.q1"; s.objectives["x"] = o
        var g = SystemRandomNumberGenerator()
        XCTAssertNil(WarmUp.pick(state: s, lessons: lessons(), excluding: "b1", using: &g), "only b1 has evidence, and b1 is the lesson")
    }

    func testFallsBackToAGuidedQuestionFromAHighAccuracyLesson() {
        var s = ProgressState()
        var r = LessonRecord(); r.completions = 1; r.bestAccuracy = 0.9; s.lessons["a1"] = r
        var g = SystemRandomNumberGenerator()
        let card = WarmUp.pick(state: s, lessons: lessons(), excluding: "b1", using: &g)
        XCTAssertTrue(["a1.q1", "a1.q2"].contains(card?.questionId ?? ""))
        // A lesson finished with low accuracy is not an easy win.
        r.bestAccuracy = 0.5; s.lessons["a1"] = r
        XCTAssertNil(WarmUp.pick(state: s, lessons: lessons(), excluding: "b1", using: &g))
    }

    func testNothingToPickForAFreshLearner() {
        var g = SystemRandomNumberGenerator()
        XCTAssertNil(WarmUp.pick(state: ProgressState(), lessons: lessons(), excluding: "a1", using: &g))
    }

    func testTheSessionOpensWithTheWarmUpAndCountsIt() {
        let lesson = lessons()[0]
        let plain = Fixture.session(lesson)
        let warm = LessonSession(lesson: lesson, review: false, startingCombo: 0, voice: AtlasVoice(), warmUp: Fixture.mcq("z9.q1")) { _, _ in }
        XCTAssertEqual(warm.current?.card.questionId, "z9.q1")
        XCTAssertEqual(warm.warmUpQuestionID, "z9.q1")
        XCTAssertNil(plain.warmUpQuestionID)
        XCTAssertEqual(warm.queue.filter { $0.card.kind.isQuestion }.count, plain.queue.filter { $0.card.kind.isQuestion }.count + 1)
        XCTAssertEqual(plain.current?.card.kind, .concept, "without a warm up the lesson still opens with its first card")
    }

    func testReviewsDoNotTakeAWarmUp() {
        let lesson = lessons()[0]
        let review = LessonSession(lesson: lesson, review: true, startingCombo: 0, voice: AtlasVoice(), warmUp: Fixture.mcq("z9.q1")) { _, _ in }
        XCTAssertFalse(review.queue.contains { $0.card.questionId == "z9.q1" })
        XCTAssertNil(review.warmUpQuestionID)
    }
}
