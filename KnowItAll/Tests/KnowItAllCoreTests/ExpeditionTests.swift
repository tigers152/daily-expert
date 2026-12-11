import XCTest
@testable import KnowItAllCore

/// KIA-005 item 6: the weekly solo expedition.
final class ExpeditionTests: XCTestCase {
    private func d(_ day: Int) -> String { String(format: "2026-12-%02d", day) }
    private func activeDays(_ n: Int, before today: Int) -> [String: Int] {
        Dictionary(uniqueKeysWithValues: (1...n).map { (d(today - $0), 10) })
    }

    func testItUnlocksAfterSevenEarlierActiveDays() {
        XCTAssertEqual(ExpeditionRules.phase(nil, xpByDay: activeDays(6, before: 20), today: d(20)), .locked)
        XCTAssertEqual(ExpeditionRules.phase(nil, xpByDay: activeDays(7, before: 20), today: d(20)), .chooseTarget)
        var xp = activeDays(6, before: 20); xp[d(20)] = 50
        XCTAssertEqual(ExpeditionRules.phase(nil, xpByDay: xp, today: d(20)), .locked, "today does not unlock it")
    }

    func testOnlyThreeFiveOrSevenAreValidTargets() {
        XCTAssertNotNil(ExpeditionRules.start(target: 3, today: d(1)))
        XCTAssertNotNil(ExpeditionRules.start(target: 5, today: d(1)))
        XCTAssertNotNil(ExpeditionRules.start(target: 7, today: d(1)))
        XCTAssertNil(ExpeditionRules.start(target: 4, today: d(1)))
    }

    func testTheWindowRunsSevenDaysThenOffersTheNextTarget() {
        let e = ExpeditionRules.start(target: 3, today: d(10))!
        let xp = activeDays(7, before: 10)
        XCTAssertEqual(ExpeditionRules.phase(e, xpByDay: xp, today: d(10)), .running(daysLeft: 7))
        XCTAssertEqual(ExpeditionRules.phase(e, xpByDay: xp, today: d(16)), .running(daysLeft: 1))
        XCTAssertEqual(ExpeditionRules.phase(e, xpByDay: xp, today: d(17)), .chooseTarget, "window over, next target offered, no penalty")
    }

    func testTheStampIsEarnedOnceOnTheSessionThatReachesTheTarget() {
        var e = ExpeditionRules.start(target: 3, today: d(10))!
        var stamps: [ExpeditionStamp] = []
        for day in [10, 10, 11, 12, 13] {
            let (u, s) = ExpeditionRules.record(e, today: d(day))
            e = u
            if let s { stamps.append(s) }
        }
        XCTAssertEqual(stamps, [ExpeditionStamp(start: d(10), target: 3, earnedOn: d(11))], "third session is the stamp, later ones add none")
        XCTAssertEqual(e.sessions, 5)
        XCTAssertEqual(e.stampedOn, d(11))
    }

    func testSessionsOutsideTheWindowDoNotCount() {
        let e = ExpeditionRules.start(target: 3, today: d(10))!
        XCTAssertEqual(ExpeditionRules.record(e, today: d(17)).0.sessions, 0)
        XCTAssertEqual(ExpeditionRules.record(e, today: d(9)).0.sessions, 0)
    }

    func testStampsSurviveASyncAndNextWeeksChoice() {
        var a = ProgressState(), b = ProgressState()
        a.expeditionStamps = [ExpeditionStamp(start: d(3), target: 5, earnedOn: d(8))]
        b.expeditionStamps = [ExpeditionStamp(start: d(3), target: 5, earnedOn: d(7)), ExpeditionStamp(start: d(10), target: 3, earnedOn: d(12))]
        a.expedition = Expedition(start: d(10), target: 3, sessions: 1)
        b.expedition = Expedition(start: d(10), target: 3, sessions: 3, stampedOn: d(12))
        let m = ProgressMerge.merge(a, b)
        XCTAssertEqual(m.expeditionStamps.map(\.start), [d(3), d(10)])
        XCTAssertEqual(m.expeditionStamps.first?.earnedOn, d(7), "earliest date kept")
        XCTAssertEqual(m.expedition?.sessions, 3)
        XCTAssertEqual(m.expedition?.stampedOn, d(12))
        // A newer window on either device replaces an older one without touching the stamps.
        b.expedition = Expedition(start: d(17), target: 7)
        XCTAssertEqual(ProgressMerge.merge(a, b).expedition?.start, d(17))
        XCTAssertEqual(ProgressMerge.merge(a, b).expeditionStamps.count, 2)
    }
}
