import XCTest
@testable import KnowItAllCore

/// SYNC_SPEC.md test plan: the merge laws over randomized states, offline devices, replayed receipts,
/// and states decoded from older files.
final class ProgressMergeTests: XCTestCase {
    // Seeded so a failure is reproducible.
    struct RNG: RandomNumberGenerator {
        var s: UInt64
        mutating func next() -> UInt64 {
            s &+= 0x9E3779B97F4A7C15
            var z = s
            z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
            z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
            return z ^ (z >> 31)
        }
    }

    static let base = Date(timeIntervalSince1970: 1_790_000_000)

    func randomState(_ g: inout RNG) -> ProgressState {
        func date() -> Date { Self.base.addingTimeInterval(Double(Int.random(in: 0...400, using: &g)) * 3600) }
        func day() -> String { String(format: "2026-12-%02d", Int.random(in: 1...28, using: &g)) }
        func pick<T>(_ xs: [T]) -> T { xs[Int.random(in: 0..<xs.count, using: &g)] }
        var s = ProgressState()
        s.xp = Int.random(in: 0...900, using: &g)
        s.answered = Int.random(in: 0...300, using: &g)
        s.answeredCorrect = Int.random(in: 0...300, using: &g)
        s.fragments = Int.random(in: 0...5, using: &g)
        s.streak = Int.random(in: 0...20, using: &g)
        s.longestStreak = max(s.streak, Int.random(in: 0...30, using: &g))
        s.shields = Int.random(in: 0...2, using: &g)
        s.bestCombo = Int.random(in: 0...12, using: &g)
        s.nodesToday = Int.random(in: 0...4, using: &g)
        s.carriedCombo = Int.random(in: 0...5, using: &g)
        s.todayKey = day()
        s.lastGoalDay = Bool.random(using: &g) ? day() : nil
        s.lastGreetingDay = Bool.random(using: &g) ? day() : nil
        s.lastAnswerAt = Bool.random(using: &g) ? date() : nil
        s.scoutCredit = Bool.random(using: &g)
        s.pendingBridge = Bool.random(using: &g) ? pick(["b1", "b2", "b3"]) : nil
        s.objectiveMigrationVersion = Int.random(in: 0...1, using: &g)
        for id in ["g1", "g2", "e3", "h4", "e23"] where Bool.random(using: &g) {
            var l = LessonRecord()
            l.completions = Int.random(in: 1...5, using: &g)
            l.bestAccuracy = Double(Int.random(in: 0...10, using: &g)) / 10
            l.halfLifeDays = Double(Int.random(in: 2...30, using: &g))
            l.lastReviewed = date()
            s.lessons[id] = l
        }
        for id in ["grid.a", "grid.b", "energy.c"] where Bool.random(using: &g) {
            var o = ObjectiveRecord(dueDay: day())
            o.stage = pick(MasteryStage.allCases)
            o.repair = Bool.random(using: &g)
            o.lastEvidenceDay = Bool.random(using: &g) ? day() : nil
            o.lastEvidenceQuestionId = Bool.random(using: &g) ? pick(["g1.q1", "g1.q2", "e3.q1"]) : nil
            s.objectives[id] = o
        }
        for id in ["gc1", "ec1", "hc1"] where Bool.random(using: &g) {
            var c = CheckpointRecord()
            c.attempts = Int.random(in: 1...4, using: &g)
            c.bestFirstTry = Int.random(in: 0...3, using: &g)
            c.firstClearedAt = Bool.random(using: &g) ? date() : nil
            s.checkpoints[id] = c
        }
        for t in ["grid", "energy", "history"] where Bool.random(using: &g) { s.territoryLastPlayed[t] = date() }
        for q in ["g1.q1", "e3.q1", "h4.q2"] where Bool.random(using: &g) { s.questionLastShown[q] = date() }
        for d in 1...6 where Bool.random(using: &g) { s.xpByDay[String(format: "2026-12-%02d", d)] = Int.random(in: 1...120, using: &g) }
        for x in ["a", "b", "c"] where Bool.random(using: &g) { s.scouted.insert("grid-\(x)") }
        for x in ["2026-12-01", "2026-12-02"] where Bool.random(using: &g) { s.heavyDaysAwarded.insert(x) }
        for x in ["b1", "b2"] where Bool.random(using: &g) { s.seenBridges.insert(x) }
        for x in ["art1", "art2", "art3"] where Bool.random(using: &g) { s.artifacts[x] = date() }
        if Bool.random(using: &g) { s.featuredCampaignID = pick(["rulers", "cargo", "voice"]); s.featuredCampaignSince = day() }
        s.ink = Int.random(in: 0...20, using: &g)
        if Bool.random(using: &g) { s.inkDay = day(); s.inkSessionsToday = Int.random(in: 0...3, using: &g) }
        if Bool.random(using: &g) { s.quest = DailyQuest(day: day(), kind: pick([.review, .newLesson]), done: Bool.random(using: &g)) }
        for x in ["g9", "e4", "h7"] where Bool.random(using: &g) { s.previewedLessons.insert(x) }
        if Bool.random(using: &g) { s.expedition = Expedition(start: day(), target: pick([3, 5, 7]), sessions: Int.random(in: 0...7, using: &g), stampedOn: Bool.random(using: &g) ? day() : nil) }
        for i in 0..<Int.random(in: 0...3, using: &g) { s.expeditionStamps.append(ExpeditionStamp(start: String(format: "2026-11-%02d", i + 1), target: pick([3, 5, 7]), earnedOn: day())) }
        for x in ["rulers", "cargo", "calendar"] where Bool.random(using: &g) { s.archivedCampaigns.insert(x) }
        for x in ["grid.bronze", "grid.silver", "energy.bronze"] where Bool.random(using: &g) { s.tierAwards[x] = date() }
        for x in ["t1", "t2", "t3"] {
            if Bool.random(using: &g) { s.acceptedTopics.append(x) }
            if Int.random(in: 0...3, using: &g) == 0 { s.dismissedTopics.append(x) }
        }
        for i in 0..<Int.random(in: 0...6, using: &g) { s.receipts.append("dev\(Int.random(in: 1...3, using: &g)):s\(i)") }
        return s
    }

    /// Order independent text form: sorted keys, and arrays of plain values sorted (Sets encode in any order).
    func canonical(_ s: ProgressState) throws -> String {
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .secondsSince1970
        let obj = try JSONSerialization.jsonObject(with: enc.encode(s))
        func norm(_ x: Any) -> Any {
            if let a = x as? [Any] {
                let n = a.map(norm)
                if n.allSatisfy({ $0 is String }) { return (n as! [String]).sorted() }
                return n
            }
            if let d = x as? [String: Any] { return d.mapValues(norm) }
            return x
        }
        let data = try JSONSerialization.data(withJSONObject: norm(obj), options: [.sortedKeys])
        return String(decoding: data, as: UTF8.self)
    }

    func testMergeIsCommutativeAssociativeAndIdempotent() throws {
        var g = RNG(s: 42)
        for i in 0..<300 {
            let a = randomState(&g), b = randomState(&g), c = randomState(&g)
            XCTAssertEqual(try canonical(ProgressMerge.merge(a, b)), try canonical(ProgressMerge.merge(b, a)), "commutative \(i)")
            XCTAssertEqual(try canonical(ProgressMerge.merge(ProgressMerge.merge(a, b), c)),
                           try canonical(ProgressMerge.merge(a, ProgressMerge.merge(b, c))), "associative \(i)")
            let m = ProgressMerge.merge(a, b)
            XCTAssertEqual(try canonical(ProgressMerge.merge(m, m)), try canonical(m), "idempotent \(i)")
            XCTAssertEqual(try canonical(ProgressMerge.merge(m, a)), try canonical(m), "absorbs its inputs \(i)")
        }
    }

    func testMergeNeverDropsProgress() throws {
        var g = RNG(s: 7)
        for i in 0..<200 {
            let a = randomState(&g), b = randomState(&g)
            let m = ProgressMerge.merge(a, b)
            for s in [a, b] {
                XCTAssertGreaterThanOrEqual(m.xp, s.xp, "xp \(i)")
                XCTAssertGreaterThanOrEqual(m.longestStreak, s.longestStreak)
                XCTAssertTrue(Set(s.lessons.keys).isSubset(of: Set(m.lessons.keys)), "lessons \(i)")
                XCTAssertTrue(Set(s.objectives.keys).isSubset(of: Set(m.objectives.keys)))
                XCTAssertTrue(Set(s.checkpoints.keys).isSubset(of: Set(m.checkpoints.keys)))
                XCTAssertTrue(s.scouted.isSubset(of: m.scouted))
                XCTAssertTrue(s.seenBridges.isSubset(of: m.seenBridges))
                XCTAssertTrue(Set(s.artifacts.keys).isSubset(of: Set(m.artifacts.keys)))
                for (id, l) in s.lessons { XCTAssertGreaterThanOrEqual(m.lessons[id]!.completions, l.completions) }
                for (id, o) in s.objectives { XCTAssertGreaterThanOrEqual(m.objectives[id]!.stage.rawValue, o.stage.rawValue) }
            }
        }
    }

    func testTwoDevicesOfflineDifferentLessonsBothAppear() {
        var phone = ProgressState(), laptop = ProgressState()
        phone.lessons["e23"] = LessonRecord(); phone.lessons["e23"]!.completions = 1; phone.xp = 30
        phone.xpByDay["2026-12-10"] = 30
        laptop.lessons["g39"] = LessonRecord(); laptop.lessons["g39"]!.completions = 1; laptop.xp = 25
        laptop.xpByDay["2026-12-11"] = 25
        let m = ProgressMerge.merge(phone, laptop)
        XCTAssertEqual(Set(m.lessons.keys), ["e23", "g39"])
        XCTAssertEqual(m.xpByDay["2026-12-10"], 30)
        XCTAssertEqual(m.xpByDay["2026-12-11"], 25)
        // Known limit until the event log exists: totals use max, so xp is 30 and not 55.
        XCTAssertEqual(m.xp, 30)
    }

    func testReplayingAReceiptChangesNothing() throws {
        var g = RNG(s: 99)
        var a = randomState(&g)
        a.receipts = ["phone:abc"]
        var b = randomState(&g)
        b.receipts = ["phone:abc", "mac:def"]
        let once = ProgressMerge.merge(a, b)
        let twice = ProgressMerge.merge(once, b)
        XCTAssertEqual(try canonical(once), try canonical(twice))
        XCTAssertEqual(once.receipts.filter { $0 == "phone:abc" }.count, 1)
    }

    func testAnOlderFileMergesWithoutLoss() throws {
        // A save from before objectives, checkpoints and bridges existed.
        let old = #"{"xp": 120, "streak": 3, "lessons": {"g1": {"completions": 2, "bestAccuracy": 0.8, "halfLifeDays": 6, "lastReviewed": 790000000}}}"#
        let older = try JSONDecoder().decode(ProgressState.self, from: Data(old.utf8))
        var newer = ProgressState()
        newer.xp = 90
        newer.objectives["grid.a"] = ObjectiveRecord(dueDay: "2026-12-12")
        let m = ProgressMerge.merge(older, newer)
        XCTAssertEqual(m.xp, 120)
        XCTAssertEqual(m.lessons["g1"]?.completions, 2)
        XCTAssertNotNil(m.objectives["grid.a"])
    }

    func testEnvelopeRoundTripAndServerFirstContact() throws {
        var s = ProgressState(); s.xp = 10
        let env = SyncEnvelope(deviceId: "phone", savedAt: Self.base, state: s)
        let enc = JSONEncoder(); enc.dateEncodingStrategy = .iso8601
        let dec = JSONDecoder(); dec.dateDecodingStrategy = .iso8601
        let back = try dec.decode(SyncEnvelope.self, from: enc.encode(env))
        XCTAssertEqual(back.schema, SyncEnvelope.currentSchema)
        XCTAssertEqual(back.state.xp, 10)
        let merged = ProgressMerge.merge(server: nil, device: back, now: Self.base)
        XCTAssertEqual(merged.state.xp, 10)
    }

    func testBackupIsNeededOnlyWhenTheReplacementLosesData() {
        var local = ProgressState(); local.xp = 100; local.lessons["g1"] = LessonRecord()
        let remote = ProgressState()
        XCTAssertTrue(ProgressMerge.needsBackup(replacing: local, with: remote))
        XCTAssertFalse(ProgressMerge.needsBackup(replacing: remote, with: local))
    }
}
