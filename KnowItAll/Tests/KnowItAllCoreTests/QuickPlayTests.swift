import XCTest
@testable import KnowItAllCore

final class QuickPlayTests: XCTestCase {
    private func territory(_ id: String, _ lessonIDs: [String]) -> Territory {
        Territory(id: id, name: id, icon: "bolt.fill",
                  units: [Unit(id: "u-\(id)", title: "U", blurb: "B", lessons: lessonIDs.map { Fixture.lesson($0, cards: [Fixture.concept("c"), Fixture.mcq("\($0).q1")]) })],
                  campaigns: nil)
    }

    func testScopeIsEveryCompletedLessonAcrossTerritories() {
        let ts = [territory("grid", ["g1", "g2"]), territory("energy", ["e1", "e2"])]
        var s = ProgressState()
        XCTAssertTrue(QuickPlay.scope(territories: ts, state: s).isEmpty, "nothing learned yet")
        s.lessons["g2"] = LessonRecord(); s.lessons["e1"] = LessonRecord()
        XCTAssertEqual(QuickPlay.scope(territories: ts, state: s).map(\.id), ["g2", "e1"])
    }

    func testCompletedLessonsOnlyAndNoDiscoveryExclusion() {
        let ts = [territory("grid", ["g1"]), territory("discovery", ["d1a"])]
        var s = ProgressState(); s.lessons["d1a"] = LessonRecord()
        XCTAssertEqual(QuickPlay.scope(territories: ts, state: s).map(\.id), ["d1a"], "a finished discovery lesson can be reviewed too")
    }
}
