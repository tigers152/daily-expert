import XCTest
@testable import KnowItAllCore

final class ProgressTests: XCTestCase {
    func testEmptyJSONDecodesToDefaults() throws {
        let s = try JSONDecoder().decode(ProgressState.self, from: Data("{}".utf8))
        XCTAssertEqual(s.xp, 0)
        XCTAssertEqual(s.shields, 0)
        XCTAssertTrue(s.lessons.isEmpty)
        XCTAssertTrue(s.objectives.isEmpty)
        XCTAssertEqual(s.objectiveMigrationVersion, 0)
    }

    /// Old saves must keep loading after fields are added, and unknown fields must not break decoding.
    func testPartialAndFutureSavesStillDecode() throws {
        let json = #"{"xp": 40, "streak": 3, "someFieldFromTheFuture": [1, 2, 3]}"#
        let s = try JSONDecoder().decode(ProgressState.self, from: Data(json.utf8))
        XCTAssertEqual(s.xp, 40)
        XCTAssertEqual(s.streak, 3)
        XCTAssertTrue(s.checkpoints.isEmpty)
    }

    func testRoundTripKeepsProgress() throws {
        var s = ProgressState()
        s.xp = 120
        s.shields = 1
        s.objectives["grid.storage.duration"] = ObjectiveRecord(stage: .steady, dueDay: "2026-12-12", repair: true,
                                                                lastEvidenceDay: "2026-12-05", lastEvidenceQuestionId: "g9.q2")
        s.lessons["g1"] = LessonRecord(completions: 2, bestAccuracy: 0.9)
        s.artifacts["dynamo"] = Date(timeIntervalSince1970: 1_800_000_000)
        s.seenBridges = ["h12>e3"]
        let data = try JSONEncoder().encode(s)
        let back = try JSONDecoder().decode(ProgressState.self, from: data)
        XCTAssertEqual(back.xp, 120)
        XCTAssertEqual(back.shields, 1)
        XCTAssertEqual(back.objectives, s.objectives)
        XCTAssertEqual(back.lessons["g1"]?.completions, 2)
        XCTAssertEqual(back.artifacts["dynamo"], Date(timeIntervalSince1970: 1_800_000_000))
        XCTAssertEqual(back.seenBridges, ["h12>e3"])
    }

    func testProgressConstants() {
        XCTAssertEqual(ProgressState.maxShields, 2)
        XCTAssertEqual(ProgressState.fragmentsPerArtifact, 3)
    }

    func testRetentionHalvesEveryHalfLife() {
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        let r = LessonRecord(completions: 1, bestAccuracy: 1, lastReviewed: start, halfLifeDays: 2)
        XCTAssertEqual(r.retention(at: start), 1.0, accuracy: 1e-9)
        XCTAssertEqual(r.retention(at: start.addingTimeInterval(2 * 86_400)), 0.5, accuracy: 1e-9)
        XCTAssertEqual(r.retention(at: start.addingTimeInterval(4 * 86_400)), 0.25, accuracy: 1e-9)
    }

    func testRetentionNeverExceedsOneForFutureReviewDates() {
        let r = LessonRecord(lastReviewed: Date().addingTimeInterval(86_400))
        XCTAssertEqual(r.retention(), 1.0, accuracy: 1e-9)
    }

    func testFadedLessonsAreTheOnesBelowHalfRetention() {
        let fresh = LessonRecord(lastReviewed: Date(), halfLifeDays: 2)
        let old = LessonRecord(lastReviewed: Date().addingTimeInterval(-10 * 86_400), halfLifeDays: 2)
        XCTAssertFalse(fresh.isFaded)
        XCTAssertTrue(old.isFaded)
    }

    func testRankBoundaries() {
        XCTAssertEqual(Rank.from(score: 0), .recruit)
        XCTAssertEqual(Rank.from(score: 0.149), .recruit)
        XCTAssertEqual(Rank.from(score: 0.15), .apprentice)
        XCTAssertEqual(Rank.from(score: 0.35), .journeyman)
        XCTAssertEqual(Rank.from(score: 0.6), .specialist)
        XCTAssertEqual(Rank.from(score: 0.85), .expert)
        XCTAssertEqual(Rank.from(score: 1), .expert)
    }

    func testRankThresholdsMatchTheirOwnRank() {
        for r in Rank.allCases { XCTAssertEqual(Rank.from(score: r.threshold), r) }
        let t = Rank.allCases.map(\.threshold)
        XCTAssertEqual(t, t.sorted())
    }

    func testRankLadder() {
        XCTAssertEqual(Rank.recruit.next, .apprentice)
        XCTAssertNil(Rank.expert.next)
        XCTAssertEqual(Rank.allCases.map(\.title), ["Recruit", "Apprentice", "Journeyman", "Specialist", "Expert"])
    }
}
