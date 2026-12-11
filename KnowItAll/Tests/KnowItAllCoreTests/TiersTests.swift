import XCTest
@testable import KnowItAllCore

/// Tier badges: lesson milestones (101, 201, 301), mastery for platinum, kept once earned.
final class TiersTests: XCTestCase {
    private func territory(_ id: String, lessons n: Int) -> Territory {
        let ls = (1...n).map { i in
            Fixture.lesson("\(id.prefix(1))\(i)", cards: [Fixture.concept("c\(i)"),
                                                          Fixture.mcq("\(id.prefix(1))\(i).q1", objective: "\(id).obj\(i % 5)")])
        }
        return Territory(id: id, name: id.capitalized, icon: "bolt.fill",
                         units: [Unit(id: "u", title: "U", blurb: "B", lessons: ls)], campaigns: nil)
    }

    private func finish(_ t: Territory, _ count: Int, into s: inout ProgressState, now: Date = .now) {
        for l in t.allLessons.prefix(count) {
            var r = LessonRecord(); r.completions = 1; r.lastReviewed = now; s.lessons[l.id] = r
        }
    }

    func testLessonMilestonesAreBronzeSilverGold() {
        let t = territory("grid", lessons: 70)
        var s = ProgressState()
        XCTAssertNil(TierCalc.qualifying(territory: t, state: s))
        for (n, expected) in [(14, nil), (15, Tier.bronze), (34, .bronze), (35, .silver), (59, .silver), (60, .gold)] as [(Int, Tier?)] {
            s = ProgressState(); finish(t, n, into: &s)
            XCTAssertEqual(TierCalc.qualifying(territory: t, state: s), expected, "\(n) lessons")
        }
    }

    func testPlatinumNeedsEveryLessonSkillsHeldAndNothingFading() {
        let t = territory("energy", lessons: 62)
        var s = ProgressState()
        finish(t, 62, into: &s)
        XCTAssertEqual(TierCalc.qualifying(territory: t, state: s), .gold, "all lessons but no skills yet")
        for o in TierCalc.objectiveIDs(t) { var r = ObjectiveRecord(dueDay: "2026-12-20"); r.stage = .steady; s.objectives[o] = r }
        XCTAssertEqual(TierCalc.qualifying(territory: t, state: s), .platinum)
        // One lesson left unfinished, or one fading, holds platinum back.
        var partial = s; partial.lessons.removeValue(forKey: "e1")
        XCTAssertEqual(TierCalc.qualifying(territory: t, state: partial), .gold)
        var fading = s; fading.lessons["e2"]!.lastReviewed = .now.addingTimeInterval(-90 * 86_400)
        XCTAssertEqual(TierCalc.qualifying(territory: t, state: fading), .gold)
    }

    func testPlatinumIsNotHandedOutInATinyTerritory() {
        let t = territory("history", lessons: 10)
        var s = ProgressState(); finish(t, 10, into: &s)
        for o in TierCalc.objectiveIDs(t) { var r = ObjectiveRecord(dueDay: "2026-12-20"); r.stage = .surveyed; s.objectives[o] = r }
        XCTAssertNil(TierCalc.qualifying(territory: t, state: s), "fewer lessons than gold needs")
    }

    func testAwardsAreGivenOnceAndKeptWhenContentGrows() {
        let small = territory("grid", lessons: 40)
        var s = ProgressState(); finish(small, 40, into: &s)
        let up = TierCalc.award(territory: small, state: &s)
        XCTAssertEqual(up?.tier, .silver)
        XCTAssertEqual(up?.title, "Silver 201")
        XCTAssertNotNil(s.tierAwards["grid.bronze"])
        XCTAssertNotNil(s.tierAwards["grid.silver"])
        XCTAssertNil(TierCalc.award(territory: small, state: &s), "nothing new the second time")
        // The territory grows. Progress share drops but the badges stay.
        let grown = territory("grid", lessons: 120)
        XCTAssertNil(TierCalc.award(territory: grown, state: &s))
        XCTAssertEqual(TierCalc.status(territory: grown, state: s).earned, [.bronze, .silver])
    }

    func testDiscoveriesCarryNoTiers() {
        let t = territory("discovery", lessons: 70)
        var s = ProgressState(); finish(t, 70, into: &s)
        XCTAssertNil(TierCalc.qualifying(territory: t, state: s))
        XCTAssertFalse(Tier.applies(to: "discovery"))
    }

    func testCaptionPointsAtTheNextTier() {
        let t = territory("grid", lessons: 70)
        var s = ProgressState(); finish(t, 22, into: &s)
        _ = TierCalc.award(territory: t, state: &s)
        XCTAssertEqual(TierCalc.status(territory: t, state: s).caption, "Silver 201: 22 of 35 lessons")
    }

    func testTierAwardsMergeKeepingTheEarliestDate() {
        var a = ProgressState(), b = ProgressState()
        let early = Date(timeIntervalSince1970: 1_000), late = Date(timeIntervalSince1970: 2_000)
        a.tierAwards["grid.bronze"] = late
        b.tierAwards["grid.bronze"] = early
        b.tierAwards["energy.bronze"] = late
        let m = ProgressMerge.merge(a, b)
        XCTAssertEqual(m.tierAwards["grid.bronze"], early)
        XCTAssertEqual(m.tierAwards["energy.bronze"], late)
    }

    func testRealContentHasEnoughLessonsForGold() throws {
        for name in ["grid", "energy", "history"] {
            let t = try JSONDecoder().decode(Territory.self, from: Fixture.data(name))
            XCTAssertGreaterThanOrEqual(t.allLessons.count, Tier.gold.lessonsRequired!, name)
            XCTAssertFalse(TierCalc.objectiveIDs(t).isEmpty, name)
        }
    }
}
