import Foundation

/// Wire format for progress sync (SYNC_SPEC.md). `schema` only bumps on a breaking change.
struct SyncEnvelope: Codable {
    static let currentSchema = 1
    var schema: Int = SyncEnvelope.currentSchema
    var deviceId: String
    var learnerId: String = "default"
    var savedAt: Date
    var state: ProgressState
}

/// Pure merge of two progress states. Commutative, associative and idempotent, so the same code can run
/// on the Mac mini (through the kia-merge tool) and in the app. It never removes progress.
/// Counters (xp, answered, answeredCorrect, fragments) use max until the event log exists: two devices used
/// offline on the same day can under-count. That is the fallback the spec names.
enum ProgressMerge {
    static let receiptCap = 200

    static func merge(_ a: ProgressState, _ b: ProgressState) -> ProgressState {
        var r = ProgressState()
        // Counters and maxima
        r.xp = max(a.xp, b.xp)
        r.answered = max(a.answered, b.answered)
        r.answeredCorrect = max(a.answeredCorrect, b.answeredCorrect)
        r.fragments = max(a.fragments, b.fragments)
        r.longestStreak = max(a.longestStreak, b.longestStreak)
        r.bestCombo = max(a.bestCombo, b.bestCombo)
        r.objectiveMigrationVersion = max(a.objectiveMigrationVersion, b.objectiveMigrationVersion)
        r.xpByDay = a.xpByDay.merging(b.xpByDay) { max($0, $1) }

        // Lessons: every field only moves forward
        r.lessons = a.lessons.merging(b.lessons) { x, y in
            var m = x
            m.completions = max(x.completions, y.completions)
            m.bestAccuracy = max(x.bestAccuracy, y.bestAccuracy)
            m.halfLifeDays = max(x.halfLifeDays, y.halfLifeDays)
            m.lastReviewed = max(x.lastReviewed, y.lastReviewed)
            return m
        }

        // Sets and unions
        r.scouted = a.scouted.union(b.scouted)
        r.heavyDaysAwarded = a.heavyDaysAwarded.union(b.heavyDaysAwarded)
        r.seenBridges = a.seenBridges.union(b.seenBridges)
        r.previewedLessons = a.previewedLessons.union(b.previewedLessons)
        r.unlockedPalettes = a.unlockedPalettes.union(b.unlockedPalettes)
        // Both sides picked something: the larger name wins, so the choice is the same whichever way the merge runs.
        r.selectedPalette = [a.selectedPalette, b.selectedPalette].compactMap { $0 }.max()
        // Stamps: one per window, keeping the earliest date. Sorted so the order never depends on the merge order.
        var stamps: [String: ExpeditionStamp] = [:]
        for st in a.expeditionStamps + b.expeditionStamps {
            if let have = stamps[st.start] { if [st.earnedOn, String(st.target)].lexicographicallyPrecedes([have.earnedOn, String(have.target)]) { stamps[st.start] = st } }
            else { stamps[st.start] = st }
        }
        r.expeditionStamps = stamps.values.sorted { $0.start < $1.start }
        switch (a.expedition, b.expedition) {
        case let (p?, q?):
            if p.start != q.start { r.expedition = p.start > q.start ? p : q }
            else {
                var m = p
                m.sessions = max(p.sessions, q.sessions)
                m.target = max(p.target, q.target)
                m.stampedOn = [p.stampedOn, q.stampedOn].compactMap { $0 }.min()
                r.expedition = m
            }
        case let (p?, nil): r.expedition = p
        case let (nil, q?): r.expedition = q
        default: r.expedition = nil
        }
        // Ink is a balance, so a plain max is the safe choice: two devices can never invent ink, but ink spent on one
        // device can come back from the other. Rare with one learner, and documented.
        r.ink = max(a.ink, b.ink)
        let i = atLeast([a.inkDay ?? "", String(format: "%09d", a.inkSessionsToday)], [b.inkDay ?? "", String(format: "%09d", b.inkSessionsToday)]) ? a : b
        r.inkDay = i.inkDay
        r.inkSessionsToday = i.inkSessionsToday
        switch (a.quest, b.quest) {
        case let (p?, q?):
            r.quest = atLeast([p.day, p.done ? "1" : "0", p.kind.rawValue], [q.day, q.done ? "1" : "0", q.kind.rawValue]) ? p : q
        case let (p?, nil): r.quest = p
        case let (nil, q?): r.quest = q
        default: r.quest = nil
        }
        r.archivedCampaigns = a.archivedCampaigns.union(b.archivedCampaigns)
        r.artifacts = a.artifacts.merging(b.artifacts) { min($0, $1) }
        r.tierAwards = a.tierAwards.merging(b.tierAwards) { min($0, $1) }
        let dismissed = Set(a.dismissedTopics).union(b.dismissedTopics)
        r.dismissedTopics = dismissed.sorted()
        r.acceptedTopics = Set(a.acceptedTopics).union(b.acceptedTopics).subtracting(dismissed).sorted()
        // Receipts only dedupe, so a sorted set capped at the largest values is order independent.
        let receipts = Set(a.receipts).union(b.receipts).sorted()
        r.receipts = Array(receipts.suffix(receiptCap))

        // Latest per key
        r.territoryLastPlayed = a.territoryLastPlayed.merging(b.territoryLastPlayed) { max($0, $1) }
        r.questionLastShown = a.questionLastShown.merging(b.questionLastShown) { max($0, $1) }
        r.lastAnswerAt = latest(a.lastAnswerAt, b.lastAnswerAt)
        r.lastGoalDay = latest(a.lastGoalDay, b.lastGoalDay)
        r.lastGreetingDay = latest(a.lastGreetingDay, b.lastGreetingDay)

        // Mastery: higher stage wins, then the later evidence, then a fixed tiebreak so order never matters
        r.objectives = a.objectives.merging(b.objectives) { x, y in atLeast(key(x), key(y)) ? x : y }

        // Checkpoints
        r.checkpoints = a.checkpoints.merging(b.checkpoints) { x, y in
            var m = x
            m.attempts = max(x.attempts, y.attempts)
            m.bestFirstTry = max(x.bestFirstTry, y.bestFirstTry)
            switch (x.firstClearedAt, y.firstClearedAt) {
            case let (p?, q?): m.firstClearedAt = min(p, q)
            case let (p?, nil): m.firstClearedAt = p
            case let (nil, q?): m.firstClearedAt = q
            default: m.firstClearedAt = nil
            }
            return m
        }

        // Streak and shields follow whichever device reached the goal most recently. The spec's full
        // recompute from history needs the shield history, which is not stored yet.
        let s = atLeast(streakKey(a), streakKey(b)) ? a : b
        r.streak = s.streak
        r.shields = s.shields
        // The featured campaign comes from the device that put its campaign up most recently
        let f = atLeast([a.featuredCampaignSince ?? "", a.featuredCampaignID ?? ""], [b.featuredCampaignSince ?? "", b.featuredCampaignID ?? ""]) ? a : b
        r.featuredCampaignID = f.featuredCampaignID
        r.featuredCampaignSince = f.featuredCampaignSince
        // Per-day device fields come from the device whose day is later
        let d = atLeast(dayKey(a), dayKey(b)) ? a : b
        r.todayKey = d.todayKey
        r.nodesToday = d.nodesToday
        r.carriedCombo = d.carriedCombo
        r.scoutCredit = d.scoutCredit
        r.pendingBridge = d.pendingBridge
        return r
    }

    /// Merge a device envelope into the mini's copy (nil on first contact).
    static func merge(server: SyncEnvelope?, device: SyncEnvelope, now: Date = .now) -> SyncEnvelope {
        let base = server?.state ?? ProgressState()
        return SyncEnvelope(deviceId: "mini", learnerId: device.learnerId, savedAt: now, state: merge(base, device.state))
    }

    /// True when replacing `local` with `remote` would lose data, so a backup copy is needed first.
    static func needsBackup(replacing local: ProgressState, with remote: ProgressState) -> Bool {
        remote.xp < local.xp && remote.lessons.count < local.lessons.count
    }

    // MARK: Ordering helpers

    private static func atLeast(_ x: [String], _ y: [String]) -> Bool { !x.lexicographicallyPrecedes(y) }

    private static func latest<T: Comparable>(_ x: T?, _ y: T?) -> T? {
        switch (x, y) {
        case let (p?, q?): return max(p, q)
        case let (p?, nil): return p
        case let (nil, q?): return q
        default: return nil
        }
    }

    private static func key(_ o: ObjectiveRecord) -> [String] {
        [String(o.stage.rawValue), o.lastEvidenceDay ?? "", o.dueDay, o.repair ? "1" : "0", o.lastEvidenceQuestionId ?? ""]
    }

    private static func streakKey(_ s: ProgressState) -> [String] {
        [s.lastGoalDay ?? "", String(format: "%09d", s.streak), String(format: "%09d", s.shields)]
    }

    private static func dayKey(_ s: ProgressState) -> [String] {
        [s.todayKey, String(format: "%09d", s.nodesToday), String(format: "%09d", s.carriedCombo),
         s.scoutCredit ? "1" : "0", s.pendingBridge ?? ""]
    }
}
