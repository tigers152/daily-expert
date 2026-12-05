import XCTest
@testable import KnowItAllCore

final class MasteryTests: XCTestCase {
    func testStagesPromoteInOrderAndCapAtSurveyed() {
        XCTAssertEqual(MasteryStage.seen.promoted, .recalled)
        XCTAssertEqual(MasteryStage.recalled.promoted, .steady)
        XCTAssertEqual(MasteryStage.steady.promoted, .surveyed)
        XCTAssertEqual(MasteryStage.surveyed.promoted, .surveyed)
    }

    func testReviewIntervalsGrow() {
        let days = MasteryStage.allCases.map(\.nextDueDays)
        XCTAssertEqual(days, [1, 3, 7, 21])
        XCTAssertEqual(days, days.sorted())
    }

    func testStageNamesAreReadable() {
        XCTAssertEqual(MasteryStage.allCases.map(\.name), ["Seen", "Recalled", "Steady", "Surveyed"])
    }

    func testObjectiveIsDueOnAndAfterItsDueDay() {
        let r = ObjectiveRecord(dueDay: "2026-12-05")
        XCTAssertFalse(r.isDue(on: "2026-12-04"))
        XCTAssertTrue(r.isDue(on: "2026-12-05"))
        XCTAssertTrue(r.isDue(on: "2026-12-20"))
    }

    func testNewObjectiveRecordDefaults() {
        let r = ObjectiveRecord(dueDay: "2026-12-05")
        XCTAssertEqual(r.stage, .seen)
        XCTAssertFalse(r.repair)
        XCTAssertNil(r.lastEvidenceDay)
    }

    func testDayKeyAddCrossesMonthYearAndLeapDay() {
        XCTAssertEqual(DayKey.add(1, to: "2026-12-31"), "2027-01-01")
        XCTAssertEqual(DayKey.add(7, to: "2026-02-25"), "2026-03-04")
        XCTAssertEqual(DayKey.add(1, to: "2028-02-28"), "2028-02-29")
        XCTAssertEqual(DayKey.add(21, to: "2026-12-05"), "2026-12-26")
    }

    func testDayKeyAddKeepsABadKeyUnchanged() {
        XCTAssertEqual(DayKey.add(3, to: "not-a-date"), "not-a-date")
    }

    func testDayKeyDaysBetween() {
        XCTAssertEqual(DayKey.daysBetween("2026-12-01", "2026-12-05"), 4)
        XCTAssertEqual(DayKey.daysBetween("2026-12-05", "2026-12-05"), 0)
        XCTAssertEqual(DayKey.daysBetween("2026-12-05", "2026-12-01"), -4)
    }

    func testObjectiveNameDisplay() {
        XCTAssertEqual(ObjectiveName.display("grid.storage.duration"), "Storage duration")
        XCTAssertEqual(ObjectiveName.display("history.uruk.accounts"), "Uruk accounts")
    }

    func testLessonObjectiveIDsCoverQuestionsAndReviewPool() {
        let l = Lesson(id: "t1", title: "T", icon: "bolt", hook: "h", outro: "o",
                       cards: [Fixture.concept("c"), Fixture.mcq("t1.q1", objective: "a.one")],
                       review: [Fixture.mcq("t1.r1", objective: "a.two")],
                       supplementalReview: [Fixture.mcq("t1.s1", objective: "a.three")])
        XCTAssertEqual(l.objectiveIDs, ["a.one", "a.two", "a.three"])
        XCTAssertEqual(l.objectiveReviewPool.count, 2)
        XCTAssertEqual(l.reviewPool.count, 2)
    }
}
