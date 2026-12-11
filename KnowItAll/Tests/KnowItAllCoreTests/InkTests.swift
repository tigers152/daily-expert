import XCTest
@testable import KnowItAllCore

/// KIA-005 item 3: ink wallet and the daily quest.
final class InkTests: XCTestCase {
    func testInkPaysTwoOneOneThenNothing() {
        XCTAssertEqual((0..<5).map(InkRules.earnedForSession), [2, 1, 1, 0, 0])
    }

    func testTheWalletCapsAtTwentyAndDiscardsOverflow() {
        XCTAssertEqual(InkRules.add(2, to: 17), 19)
        XCTAssertEqual(InkRules.add(2, to: 19), 20)
        XCTAssertEqual(InkRules.add(1, to: 20), 20)
        XCTAssertEqual(InkRules.add(-5, to: 7), 7, "never spends by accident")
    }

    func testTheQuestUnlocksOnTheThirdActiveDay() {
        let two = ["2026-12-01": 12, "2026-12-02": 20]
        XCTAssertFalse(QuestPicker.isUnlocked(xpByDay: ["2026-12-01": 12], today: "2026-12-02"))
        XCTAssertFalse(QuestPicker.isUnlocked(xpByDay: two, today: "2026-12-02"), "today does not count toward unlocking itself")
        XCTAssertTrue(QuestPicker.isUnlocked(xpByDay: two, today: "2026-12-03"))
        XCTAssertFalse(QuestPicker.isUnlocked(xpByDay: ["2026-12-01": 0, "2026-12-02": 20], today: "2026-12-03"), "a day without XP is not active")
    }

    func testTheQuestPrefersAReviewThenANewLessonAndStaysPutAllDay() {
        let xp = ["2026-12-01": 12, "2026-12-02": 20]
        XCTAssertEqual(QuestPicker.offer(existing: nil, xpByDay: xp, today: "2026-12-03", hasDueReview: true, hasNewLesson: true)?.kind, .review)
        XCTAssertEqual(QuestPicker.offer(existing: nil, xpByDay: xp, today: "2026-12-03", hasDueReview: false, hasNewLesson: true)?.kind, .newLesson)
        XCTAssertNil(QuestPicker.offer(existing: nil, xpByDay: xp, today: "2026-12-03", hasDueReview: false, hasNewLesson: false))
        let today = DailyQuest(day: "2026-12-03", kind: .newLesson)
        XCTAssertEqual(QuestPicker.offer(existing: today, xpByDay: xp, today: "2026-12-03", hasDueReview: true, hasNewLesson: true), today,
                       "a quest picked this morning does not change when a review comes due")
        XCTAssertEqual(QuestPicker.offer(existing: today, xpByDay: xp, today: "2026-12-04", hasDueReview: true, hasNewLesson: true)?.kind, .review,
                       "yesterday's quest is replaced")
    }

    func testWhatCountsTowardTheQuest() {
        let review = DailyQuest(day: "d", kind: .review), lesson = DailyQuest(day: "d", kind: .newLesson)
        XCTAssertTrue(QuestPicker.matches(review, wasReview: true, firstCompletion: false))
        XCTAssertFalse(QuestPicker.matches(review, wasReview: false, firstCompletion: true))
        XCTAssertTrue(QuestPicker.matches(lesson, wasReview: false, firstCompletion: true))
        XCTAssertFalse(QuestPicker.matches(lesson, wasReview: false, firstCompletion: false), "replaying a lesson is not a new lesson")
    }

    func testInkAndQuestMergeWithoutLosingAnything() {
        var a = ProgressState(), b = ProgressState()
        a.ink = 5; b.ink = 9
        a.previewedLessons = ["g9"]; b.previewedLessons = ["e4"]
        a.quest = DailyQuest(day: "2026-12-03", kind: .review, done: false)
        b.quest = DailyQuest(day: "2026-12-03", kind: .review, done: true)
        a.inkDay = "2026-12-03"; a.inkSessionsToday = 1
        b.inkDay = "2026-12-03"; b.inkSessionsToday = 2
        let m = ProgressMerge.merge(a, b)
        XCTAssertEqual(m.ink, 9)
        XCTAssertEqual(m.previewedLessons, ["g9", "e4"])
        XCTAssertEqual(m.quest?.done, true, "a quest finished on either device stays finished")
        XCTAssertEqual(m.inkSessionsToday, 2, "the busier device wins so a third session cannot pay twice")
    }

    func testOlderSavesDecodeWithAnEmptyWallet() throws {
        let s = try JSONDecoder().decode(ProgressState.self, from: Data(#"{"xp": 10}"#.utf8))
        XCTAssertEqual(s.ink, 0)
        XCTAssertNil(s.quest)
        XCTAssertTrue(s.previewedLessons.isEmpty)
    }
}
