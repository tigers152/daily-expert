import XCTest
@testable import KnowItAllCore

final class LessonSessionTests: XCTestCase {
    private func threeQuestionLesson() -> Lesson {
        Fixture.lesson(cards: [Fixture.concept("Intro"), Fixture.mcq("t1.q1"), Fixture.mcq("t1.q2"), Fixture.mcq("t1.q3")])
    }

    func testSessionStartsOnTheFirstCardWithNothingEarned() {
        let s = Fixture.session(threeQuestionLesson())
        XCTAssertEqual(s.queue.count, 4)
        XCTAssertEqual(s.current?.card.kind, .concept)
        XCTAssertEqual(s.xp, 0)
        XCTAssertEqual(s.progress, 0, accuracy: 1e-9)
        XCTAssertFalse(s.isFinished)
        XCTAssertFalse(s.isCheckpoint)
        XCTAssertEqual(s.feedback, .none)
    }

    func testPerfectLessonScoresXPComboAndCompletionBonus() {
        let s = Fixture.session(threeQuestionLesson())
        s.advance()                       // concept card: +2
        XCTAssertEqual(s.xp, 2)
        s.submit(correct: true); s.advance()   // combo 1: +10
        s.submit(correct: true); s.advance()   // combo 2: +10
        s.submit(correct: true)                // combo 3 pays 1.5x: +15
        XCTAssertEqual(s.xp, 37)
        s.advance()                       // finishing a guided lesson: +15
        XCTAssertTrue(s.isFinished)
        XCTAssertEqual(s.xp, 52)
        XCTAssertEqual(s.bestCombo, 3)
        XCTAssertEqual(s.accuracy, 1.0, accuracy: 1e-9)
        XCTAssertEqual(s.progress, 1.0, accuracy: 1e-9)
    }

    func testMultiplierTiers() {
        XCTAssertEqual(Fixture.session(threeQuestionLesson(), combo: 0).multiplier, 1.0, accuracy: 1e-9)
        XCTAssertEqual(Fixture.session(threeQuestionLesson(), combo: 2).multiplier, 1.0, accuracy: 1e-9)
        XCTAssertEqual(Fixture.session(threeQuestionLesson(), combo: 3).multiplier, 1.5, accuracy: 1e-9)
        XCTAssertEqual(Fixture.session(threeQuestionLesson(), combo: 6).multiplier, 2.0, accuracy: 1e-9)
        XCTAssertEqual(Fixture.session(threeQuestionLesson(), combo: 10).multiplier, 3.0, accuracy: 1e-9)
    }

    func testAnswerCallbackReportsCorrectnessAndCombo() {
        var seen: [(Bool, Int)] = []
        let s = Fixture.session(threeQuestionLesson(), onAnswer: { seen.append(($0, $1)) })
        s.advance()
        s.submit(correct: true); s.advance()
        s.submit(correct: false)
        XCTAssertEqual(seen.map(\.0), [true, false])
        XCTAssertEqual(seen.map(\.1), [1, 0])
    }

    func testMissResetsComboAndQueuesARetryAtTheEnd() {
        let s = Fixture.session(Fixture.lesson(cards: [Fixture.mcq("t1.q1"), Fixture.mcq("t1.q2")]), combo: 4)
        s.submit(correct: false)
        XCTAssertEqual(s.combo, 0)
        XCTAssertEqual(s.queue.count, 3)
        XCTAssertTrue(s.queue.last?.isRetry == true)
        XCTAssertEqual(s.queue.last?.card.questionId, "t1.q1")
        if case .wrong(let explain, _) = s.feedback {
            XCTAssertEqual(explain, "Because.")
        } else {
            XCTFail("expected wrong feedback, got \(s.feedback)")
        }
    }

    func testRetryPaysLessAndDoesNotCountAsFirstTry() {
        let s = Fixture.session(Fixture.lesson(cards: [Fixture.mcq("t1.q1"), Fixture.mcq("t1.q2")]))
        s.submit(correct: false); s.advance()
        s.submit(correct: true); s.advance()
        XCTAssertEqual(s.current?.isRetry, true)
        let before = s.xp
        s.submit(correct: true)
        XCTAssertEqual(s.xp - before, 5)
        s.advance()
        XCTAssertTrue(s.isFinished)
        XCTAssertEqual(s.accuracy, 0.5, accuracy: 1e-9)
    }

    func testProgressDoesNotJumpBackwardsWhenARetryIsQueued() {
        let s = Fixture.session(Fixture.lesson(cards: [Fixture.mcq("t1.q1"), Fixture.mcq("t1.q2")]))
        s.submit(correct: false); s.advance()
        let afterFirst = s.progress
        s.submit(correct: true); s.advance()
        XCTAssertGreaterThanOrEqual(s.progress, afterFirst)
        XCTAssertLessThanOrEqual(s.progress, 1.0)
    }

    func testRetriesAreBoundedSoTheLessonCanFinish() {
        let s = Fixture.session(Fixture.lesson(cards: [Fixture.mcq("t1.q1")]))
        var guardCount = 0
        while !s.isFinished && guardCount < 30 {
            s.submit(correct: false)
            s.advance()
            guardCount += 1
        }
        XCTAssertTrue(s.isFinished, "a learner who misses everything must still reach the end")
    }

    func testCheckpointRetriesTheSameDecisionImmediately() {
        let cards = [Fixture.mcq("c.q1"), Fixture.mcq("c.q2"), Fixture.mcq("c.q3")]
        let s = Fixture.session(Fixture.lesson("c", cards: cards), checkpointCards: cards)
        XCTAssertTrue(s.isCheckpoint)
        s.submit(correct: false)
        XCTAssertEqual(s.queue.count, 4)
        XCTAssertTrue(s.queue[1].isRetry)
        XCTAssertEqual(s.queue[1].card.questionId, "c.q1")
    }

    func testObjectiveReviewTagsRolesAndReportsOnlyTheFirstAnswer() {
        let due = Fixture.mcq("t1.r1", objective: "a.due")
        let practice = Fixture.mcq("t1.r2", objective: "a.practice")
        let slots = [ReviewSlot(card: due, role: .due), ReviewSlot(card: practice, role: .practice)]
        var reports: [(String?, Bool, ReviewRole)] = []
        let lesson = Fixture.lesson(cards: [Fixture.concept("Warm up")], review: [due, practice])
        let s = Fixture.session(lesson, review: true, reviewSlots: slots)
        s.onFirstReviewAnswer = { card, correct, role in reports.append((card.questionId, correct, role)) }

        XCTAssertTrue(s.isReview)
        XCTAssertEqual(s.queue.count, 3, "warm-up concept plus the two slots")
        XCTAssertEqual(s.role(of: due), .due)
        XCTAssertEqual(s.role(of: practice), .practice)

        s.advance()                              // warm-up
        s.submit(correct: false); s.advance()    // first answer to the due slot
        s.submit(correct: true); s.advance()     // practice slot
        XCTAssertEqual(s.current?.isRetry, true) // retry of the due slot
        s.submit(correct: true)                  // must not report a second time

        XCTAssertEqual(reports.count, 2)
        XCTAssertEqual(reports.first?.0, "t1.r1")
        XCTAssertEqual(reports.first?.1, false)
        XCTAssertEqual(reports.first?.2, .due)
        XCTAssertEqual(s.dueAnswered, 1)
    }

    func testCompletionBonusIsSmallerForReviews() {
        let q = Fixture.mcq("t1.r1")
        let slot = ReviewSlot(card: q, role: .due)
        let s = Fixture.session(Fixture.lesson(cards: [], review: [q]), review: true, reviewSlots: [slot])
        s.submit(correct: true)
        let before = s.xp
        s.advance()
        XCTAssertEqual(s.xp - before, 10)
    }

    func testEachSessionHasItsOwnReceipt() {
        let a = Fixture.session(threeQuestionLesson())
        let b = Fixture.session(threeQuestionLesson())
        XCTAssertNotEqual(a.receipt, b.receipt)
    }

    func testPresentedMultipleChoiceKeepsTheCorrectAnswerAfterShuffling() {
        for _ in 0..<50 {
            let p = PresentedCard(card: Fixture.mcq("t1.q1"))
            XCTAssertEqual(Set(p.options), ["A", "B", "C", "D"])
            XCTAssertEqual(p.options[p.correctOption], "B")
        }
    }

    func testPresentedOrderNeverStartsInTheAnswerOrder() {
        let items = ["one", "two", "three"]
        let card = Card(kind: .order, prompt: "Order these.", explain: "Because.", objectiveId: "a.b", questionId: "t1.q1")
        var c = card
        c.items = items
        for _ in 0..<50 {
            let p = PresentedCard(card: c)
            XCTAssertEqual(Set(p.shuffledItems), Set(items))
            XCTAssertNotEqual(p.shuffledItems, items)
        }
    }

    func testPresentedMatchChecksPairs() {
        var c = Card(kind: .match, prompt: "Match.", explain: "Because.", objectiveId: "a.b", questionId: "t1.q1")
        c.pairs = [["gen", "makes power"], ["line", "carries power"], ["feeder", "serves a street"]]
        let p = PresentedCard(card: c)
        XCTAssertTrue(p.matchIsCorrect(left: "line", right: "carries power"))
        XCTAssertFalse(p.matchIsCorrect(left: "line", right: "makes power"))
        XCTAssertEqual(Set(p.leftItems), ["gen", "line", "feeder"])
    }
}
