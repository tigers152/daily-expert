import XCTest
@testable import KnowItAllCore

/// Decodes the real bundled JSON the same way the app does, so a content edit that the Swift
/// models cannot read fails here instead of silently dropping a territory at launch.
final class ContentTests: XCTestCase {
    private func territory(_ name: String) throws -> Territory {
        try JSONDecoder().decode(Territory.self, from: Fixture.data(name))
    }

    func testAllTerritoriesDecode() throws {
        for name in ["grid", "energy", "history", "discovery"] {
            let t = try territory(name)
            XCTAssertEqual(t.id, name)
            XCTAssertFalse(t.units.isEmpty, name)
            XCTAssertFalse(t.allLessons.isEmpty, name)
        }
    }

    func testLessonIDsAreUniqueAcrossTerritories() throws {
        let ids = try ["grid", "energy", "history", "discovery"].flatMap { try territory($0).allLessons.map(\.id) }
        XCTAssertEqual(ids.count, Set(ids).count)
    }

    func testQuestionIDsAreUniqueWithinEachLesson() throws {
        for name in ["grid", "energy", "history", "discovery"] {
            for l in try territory(name).allLessons {
                let ids = (l.cards + (l.review ?? []) + (l.supplementalReview ?? [])).compactMap(\.questionId)
                XCTAssertEqual(ids.count, Set(ids).count, "\(l.id) repeats a questionId")
            }
        }
    }

    func testEveryQuestionHasWhatTheEngineNeeds() throws {
        for name in ["grid", "energy", "history", "discovery"] {
            for l in try territory(name).allLessons {
                for c in l.cards + (l.review ?? []) + (l.supplementalReview ?? []) where c.kind.isQuestion {
                    XCTAssertNotNil(c.questionId, "\(l.id) question without questionId")
                    XCTAssertNotNil(c.objectiveId, "\(l.id) question without objectiveId")
                    XCTAssertFalse((c.explain ?? "").isEmpty, "\(l.id) question without explain")
                    switch c.kind {
                    case .mcq:
                        let n = c.options?.count ?? 0
                        let a = c.answer?.intValue
                        XCTAssertTrue(a != nil && a! >= 0 && a! < n, "\(l.id) \(c.questionId ?? "") answer out of range")
                    case .tf:
                        XCTAssertNotNil(c.answer?.boolValue, "\(l.id) tf without a boolean answer")
                    case .match:
                        XCTAssertGreaterThanOrEqual(c.pairs?.count ?? 0, 2)
                    case .order:
                        XCTAssertGreaterThanOrEqual(c.items?.count ?? 0, 3)
                    case .concept:
                        break
                    }
                }
            }
        }
    }

    func testHistoryCampaignsDecode() throws {
        let h = try territory("history")
        XCTAssertFalse((h.campaigns ?? []).isEmpty)
        for c in h.campaigns ?? [] { XCTAssertFalse(c.lessons.isEmpty, c.id) }
    }

    func testCheckpointsDecodeAndReferenceRealContent() throws {
        let data = try Fixture.data("checkpoints")
        let metas = try JSONDecoder().decode([CheckpointMeta].self, from: data)
        let lessons = try JSONDecoder().decode([Lesson].self, from: data)
        XCTAssertEqual(metas.count, lessons.count)
        XCTAssertFalse(metas.isEmpty)

        var lessonIDs = Set<String>()
        var unitsByTerritory: [String: Set<String>] = [:]
        for name in ["grid", "energy", "history", "discovery"] {
            let t = try territory(name)
            lessonIDs.formUnion(t.allLessons.map(\.id))
            unitsByTerritory[name] = Set(t.units.map(\.id))
        }
        for m in metas {
            XCTAssertTrue(unitsByTerritory[m.territory]?.contains(m.afterUnit) == true, "\(m.id) afterUnit")
            for r in m.requires { XCTAssertTrue(lessonIDs.contains(r), "\(m.id) requires unknown \(r)") }
        }
    }

    func testCheckpointFormsKeepTheSameShape() throws {
        let data = try Fixture.data("checkpoints")
        let metas = try JSONDecoder().decode([CheckpointMeta].self, from: data)
        let lessons = try JSONDecoder().decode([Lesson].self, from: data)
        for (m, l) in zip(metas, lessons) {
            let cp = Checkpoint(meta: m, lesson: l)
            for form in 0...3 {
                let cards = cp.cards(form: form)
                XCTAssertEqual(cards.count, l.cards.count, "\(m.id) form \(form)")
                XCTAssertEqual(cards.filter { $0.kind.isQuestion }.count, l.cards.filter { $0.kind.isQuestion }.count)
            }
        }
    }

    func testCheckpointRetryFormSwapsQuestionsForTheirReviewCounterparts() {
        let q1 = Fixture.mcq("c.q1"), q2 = Fixture.mcq("c.q2")
        let r1 = Fixture.mcq("c.r1"), r2 = Fixture.mcq("c.r2")
        let lesson = Fixture.lesson("c", cards: [Fixture.concept("Intro"), q1, q2], review: [r1, r2])
        let meta = CheckpointMeta(id: "c", territory: "grid", afterUnit: "u", requires: [], landmark: "L", title: "T")
        let cp = Checkpoint(meta: meta, lesson: lesson)
        XCTAssertEqual(cp.cards(form: 0).compactMap(\.questionId), ["c.q1", "c.q2"])
        XCTAssertEqual(cp.cards(form: 1).compactMap(\.questionId), ["c.r1", "c.r2"])
        XCTAssertEqual(cp.cards(form: 2).compactMap(\.questionId), ["c.q1", "c.q2"])
        XCTAssertEqual(cp.cards(form: 1).first?.kind, .concept, "concept cards stay in place")
    }

    func testBridgesDecodeAndPointAtRealLessons() throws {
        let bridges = try JSONDecoder().decode([Bridge].self, from: Fixture.data("bridges"))
        XCTAssertFalse(bridges.isEmpty)
        var lessonIDs = Set<String>()
        for name in ["grid", "energy", "history", "discovery"] { lessonIDs.formUnion(try territory(name).allLessons.map(\.id)) }
        for b in bridges {
            XCTAssertTrue(lessonIDs.contains(b.from), b.id)
            XCTAssertTrue(lessonIDs.contains(b.to), b.id)
            XCTAssertEqual(b.id, "\(b.from)>\(b.to)")
        }
    }

    func testAnswerValueDecodesBoolsAndIndexes() throws {
        XCTAssertEqual(try JSONDecoder().decode(AnswerValue.self, from: Data("true".utf8)).boolValue, true)
        XCTAssertEqual(try JSONDecoder().decode(AnswerValue.self, from: Data("false".utf8)).boolValue, false)
        XCTAssertEqual(try JSONDecoder().decode(AnswerValue.self, from: Data("2".utf8)).intValue, 2)
    }

    func testArtifactShelfHasUniqueIDsAndLore() {
        let ids = Artifact.all.map(\.id)
        XCTAssertEqual(ids.count, Set(ids).count)
        XCTAssertFalse(ids.isEmpty)
        for a in Artifact.all {
            XCTAssertFalse(a.name.isEmpty, a.id)
            XCTAssertFalse(a.lore.isEmpty, a.id)
            XCTAssertFalse(a.howEarned.isEmpty, a.id)
        }
    }
}
