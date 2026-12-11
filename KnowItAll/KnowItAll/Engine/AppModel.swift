import Foundation
import Observation

enum NodeState: Equatable {
    case locked, scouted, current, done, faded
}

/// Result of finishing a lesson, used by the results screen.
struct LessonOutcome {
    var xpEarned: Int
    var accuracy: Double
    var bestCombo: Int
    var streak: Int
    var streakIncreased: Bool
    var shieldEarned: Bool
    var goalMetToday: Bool
    var nodesToday: Int
    var newArtifacts: [Artifact]
    var scoutedLesson: Lesson?
    var rankUp: Rank?
    var atlas: AtlasLine?
    var fragments: Int
    var fragmentEarned: Bool
    var shieldsCapped: Bool
    var shieldsUsed: Int
    /// After the second eligible session: what one more lesson earns today.
    var heavyPreview: String?
    /// A course tier (bronze, silver, gold or platinum) earned by this lesson.
    var tierUp: TierUp? = nil
    /// Ink this session paid (0 after the third session of the day) and whether it finished today's quest.
    var inkEarned: Int = 0
    var questDone: Bool = false
    /// A weekly expedition stamp earned by this session.
    var expeditionStamp: ExpeditionStamp? = nil
}

@Observable
final class AppModel {
    private(set) var territories: [Territory]
    let checkpoints: [Checkpoint] = CheckpointLibrary.load()
    let bridges: [Bridge] = BridgeLibrary.load()
    var state: ProgressState
    let voice = AtlasVoice()
    var focusTerritoryID: String?

    private var saveURL: URL { Self.saveURL }

    private static let saveURL: URL = {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("KnowItAll", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("progress.json")
    }()

    init() {
        territories = ContentLibrary.loadTerritories()
        if let data = try? Data(contentsOf: Self.saveURL),
           let saved = try? JSONDecoder().decode(ProgressState.self, from: data) {
            state = saved
        } else {
            state = ProgressState()
        }
        migrateObjectivesIfNeeded()
        rollDayIfNeeded()
        save()
    }

    func persist() { save() }

    /// Sync only: where the Mac mini sync stands.
    var syncStatus: SyncStatus = .off

    /// Sync safety net: a copy of the progress file before a replacement that would lose data.
    func backupProgressFile() {
        let stamp = ISO8601DateFormatter().string(from: .now).replacingOccurrences(of: ":", with: "")
        let dest = saveURL.deletingLastPathComponent().appendingPathComponent("progress.backup-\(stamp).json")
        try? FileManager.default.copyItem(at: saveURL, to: dest)
    }

    // MARK: Persistence

    private func save() {
        do {
            let data = try JSONEncoder().encode(state)
            try data.write(to: saveURL, options: .atomic)
        } catch {
            print("Save failed: \(error)")
        }
    }

    func rollDayIfNeeded() {
        let today = DayKey.today
        if state.todayKey != today {
            state.todayKey = today
            state.nodesToday = 0
            save()
        }
        if state.inkDay != today { state.inkDay = today; state.inkSessionsToday = 0 }
        refreshQuest()
        advanceCampaignSpotlight()
    }

    /// KIA-005: features one campaign for 7 days, then archives it. Cheap and idempotent.
    func advanceCampaignSpotlight() {
        let before = CampaignSpotlight(featured: state.featuredCampaignID, since: state.featuredCampaignSince,
                                       archived: state.archivedCampaigns)
        let after = CampaignFeature.advance(before, campaigns: territories.flatMap { $0.campaigns ?? [] }, today: DayKey.today)
        guard after != before else { return }
        state.featuredCampaignID = after.featured
        state.featuredCampaignSince = after.since
        state.archivedCampaigns = after.archived
        save()
    }

    /// Offers today's quest once it is unlocked. Idempotent.
    func refreshQuest() {
        let today = DayKey.today
        let q = QuestPicker.offer(existing: state.quest, xpByDay: state.xpByDay, today: today,
                                  hasDueReview: totalDueObjectives > 0, hasNewLesson: nextLesson != nil)
        guard q != state.quest else { return }
        state.quest = q
        save()
    }

    var expeditionPhase: ExpeditionRules.Phase {
        ExpeditionRules.phase(state.expedition, xpByDay: state.xpByDay, today: DayKey.today)
    }

    /// Starts a seven day window with the learner's own target (3, 5 or 7 sessions).
    func startExpedition(target: Int) {
        guard expeditionPhase == .chooseTarget, let e = ExpeditionRules.start(target: target, today: DayKey.today) else { return }
        state.expedition = e
        save()
    }

    /// Spends ink to show a locked region's title on the path. It never opens the region.
    @discardableResult
    func previewRegion(_ lesson: Lesson) -> Bool {
        guard state.ink >= InkRules.previewCost, !state.previewedLessons.contains(lesson.id) else { return false }
        state.ink -= InkRules.previewCost
        state.previewedLessons.insert(lesson.id)
        save()
        return true
    }

    /// Spends ink on a permanent map palette and switches to it.
    @discardableResult
    func buyPalette(_ id: MapPaletteID) -> Bool {
        guard MapPaletteRules.canBuy(id, ink: state.ink, owned: state.unlockedPalettes) else { return false }
        state.ink -= MapPaletteRules.cost
        state.unlockedPalettes.insert(id.rawValue)
        state.selectedPalette = id.rawValue
        save()
        return true
    }

    /// Switches to an owned palette, or back to the default with nil. Free.
    func selectPalette(_ id: MapPaletteID?) {
        if let id, !state.unlockedPalettes.contains(id.rawValue) { return }
        state.selectedPalette = id?.rawValue
        save()
    }

    var activePalette: MapPaletteID? {
        MapPaletteRules.active(selected: state.selectedPalette, owned: state.unlockedPalettes)
    }

    var campaignSpotlight: CampaignSpotlight {
        CampaignSpotlight(featured: state.featuredCampaignID, since: state.featuredCampaignSince, archived: state.archivedCampaigns)
    }

    // MARK: Derived state

    var activeTerritories: [Territory] {
        guard let id = focusTerritoryID else { return territories }
        return territories.filter { $0.id == id }
    }

    var allLessons: [Lesson] { territories.flatMap(\.allLessons) }

    func record(_ lesson: Lesson) -> LessonRecord? { state.lessons[lesson.id] }

    func nodeState(_ lesson: Lesson, in territory: Territory) -> NodeState {
        if record(lesson) != nil { return objectivesDue(in: lesson).isEmpty ? .done : .faded }
        let lessons = territory.allLessons
        guard let idx = lessons.firstIndex(of: lesson) else { return .locked }
        let unlocked = idx == 0 || state.lessons[lessons[idx - 1].id] != nil
        if unlocked { return .current }
        return state.scouted.contains(lesson.id) ? .scouted : .locked
    }

    /// The next node Atlas points at. Blended path: new ground in the territory played least recently,
    /// then faded reviews.
    var nextLesson: Lesson? {
        let ordered = activeTerritories.sorted {
            (state.territoryLastPlayed[$0.id] ?? .distantPast) < (state.territoryLastPlayed[$1.id] ?? .distantPast)
        }
        for t in ordered {
            if let l = t.allLessons.first(where: { nodeState($0, in: t) == .current }) { return l }
        }
        return fadedLessons.first
    }

    var fadedLessons: [Lesson] {
        allLessons.filter { record($0)?.isFaded == true }
    }

    /// Streak as it stands right now, accounting for shields covering missed days.
    var displayStreak: Int {
        guard let last = state.lastGoalDay else { return 0 }
        let gap = DayKey.daysBetween(last, DayKey.today)
        if gap <= 1 { return state.streak }
        return (gap - 1) <= state.shields ? state.streak : 0
    }

    var goalMetToday: Bool { state.lastGoalDay == DayKey.today }

    func rankScore(_ territory: Territory) -> Double {
        let lessons = territory.allLessons
        guard !lessons.isEmpty else { return 0 }
        let total = lessons.reduce(0.0) { sum, l in
            guard let r = record(l) else { return sum }
            return sum + min(1, 0.4 + 0.6 * r.retention()) * max(0.5, r.bestAccuracy)
        }
        return total / Double(lessons.count)
    }

    func rank(_ territory: Territory) -> Rank { Rank.from(score: rankScore(territory)) }

    /// Tier badges for a territory, or nil for territories without tiers (Field Book Discoveries).
    func tierStatus(_ territory: Territory) -> TierStatus? {
        Tier.applies(to: territory.id) ? TierCalc.status(territory: territory, state: state) : nil
    }

    func territory(for lesson: Lesson) -> Territory? {
        territories.first { $0.allLessons.contains(lesson) }
    }

    func unitComplete(_ unit: Unit) -> Bool {
        unit.lessons.allSatisfy { record($0) != nil }
    }

    /// Combo carries across lessons if you keep going within 15 minutes.
    var carriedCombo: Int {
        guard let last = state.lastAnswerAt, Date.now.timeIntervalSince(last) < 15 * 60 else { return 0 }
        return state.carriedCombo
    }

    /// At most one greeting per learning day, per the voice bible. Returns nil after that.
    func greeting() -> AtlasLine? {
        let today = DayKey.today
        guard state.lastGreetingDay != today else { return nil }
        let cameBack = state.lastGoalDay.map { DayKey.daysBetween($0, today) > 1 } ?? false
        state.lastGreetingDay = today
        save()
        return voice.greeting(streak: displayStreak, faded: fadedLessons.count, cameBack: cameBack, usedShield: false)
    }

    // MARK: Campaigns

    func lesson(id: String) -> Lesson? { allLessons.first { $0.id == id } }

    /// The easy opener for a lesson started after two or more days away (KIA-005), or nil.
    func warmUpCard(for lesson: Lesson) -> Card? {
        guard WarmUp.isAway(since: state.lastAnswerAt) else { return nil }
        var g = SystemRandomNumberGenerator()
        return WarmUp.pick(state: state, lessons: allLessons, excluding: lesson.id, using: &g)
    }

    /// Next playable stop: the first installed lesson in the campaign not yet completed.
    func nextStop(_ c: Campaign) -> Lesson? {
        c.lessons.compactMap(lesson(id:)).first { record($0) == nil }
    }

    // MARK: Discovery topics

    var pendingTopics: [DiscoveryTopic] {
        voice.discoveryTopics.filter { !state.acceptedTopics.contains($0.id) && !state.dismissedTopics.contains($0.id) }
    }

    func accept(_ t: DiscoveryTopic) { state.acceptedTopics.append(t.id); save() }
    func dismiss(_ t: DiscoveryTopic) { state.dismissedTopics.append(t.id); save() }

    // MARK: Answer tracking

    func logAnswer(correct: Bool, combo: Int) {
        state.answered += 1
        if correct { state.answeredCorrect += 1 }
        state.lastAnswerAt = .now
        state.carriedCombo = combo
        state.bestCombo = max(state.bestCombo, combo)
    }

    // MARK: Lesson completion: the whole progression loop lives here

    @ObservationIgnored private var lastOutcome: (receipt: String, outcome: LessonOutcome)?

    func complete(lesson: Lesson, accuracy: Double, xp: Int, bestCombo: Int, wasReview: Bool, receipt: String) -> LessonOutcome {
        // Idempotent: a replayed completion callback shows the same breakdown and pays nothing twice.
        if let last = lastOutcome, last.receipt == receipt { return last.outcome }
        rollDayIfNeeded()
        let today = DayKey.today
        let terr = territory(for: lesson)
        let rankBefore = terr.map(rank)
        let wasFaded = record(lesson)?.isFaded ?? false
        let firstEver = state.lessons.isEmpty

        // Spaced repetition: strong reviews stretch the half-life, weak ones shrink it.
        // Checkpoints and territory-wide reviews aren't path lessons: they take daily credit
        // but never get a lesson record, so map counts and fading only see real lessons.
        if terr != nil {
            if state.lessons[lesson.id] == nil { seedObjectives(for: lesson, today: today) }
            var rec = state.lessons[lesson.id] ?? LessonRecord()
            if rec.completions > 0 {
                rec.halfLifeDays = accuracy >= 0.8 ? min(120, rec.halfLifeDays * 2.2) : max(1, rec.halfLifeDays * 0.7)
            } else {
                rec.halfLifeDays = accuracy >= 0.9 ? 3 : 2
            }
            rec.completions += 1
            rec.bestAccuracy = max(rec.bestAccuracy, accuracy)
            rec.lastReviewed = .now
            state.lessons[lesson.id] = rec
            state.scouted.remove(lesson.id)
            if rec.completions == 1 { queueBridge(after: lesson) }
        }

        if let t = terr { state.territoryLastPlayed[t.id] = .now }

        // XP and daily goal
        state.xp += xp
        state.xpByDay[today, default: 0] += xp
        state.nodesToday += 1

        var streakIncreased = false
        var shieldsUsed = 0
        if state.lastGoalDay != today {
            if let last = state.lastGoalDay {
                let missed = DayKey.daysBetween(last, today) - 1
                if missed <= 0 {
                    state.streak += 1
                } else if missed <= state.shields {
                    state.shields -= missed
                    shieldsUsed = missed
                    state.streak += 1
                } else {
                    state.streak = 1
                }
            } else {
                state.streak = 1
            }
            state.lastGoalDay = today
            state.longestStreak = max(state.longestStreak, state.streak)
            streakIncreased = true
        }

        // Heavy day (KIA-005 slice): the third eligible session pays a shield (up to the cap),
        // one artifact fragment and a scout. Once per day, never on the fourth.
        var shieldEarned = false
        var shieldsCapped = false
        var fragmentEarned = false
        var scoutedLesson: Lesson?
        var chestTerritory: String?
        if state.nodesToday == 3 && !state.heavyDaysAwarded.contains(today) {
            state.heavyDaysAwarded.insert(today)
            if state.shields < ProgressState.maxShields {
                state.shields += 1
                shieldEarned = true
            } else {
                shieldsCapped = true
            }
            state.fragments += 1
            fragmentEarned = true
            if state.fragments >= ProgressState.fragmentsPerArtifact {
                state.fragments -= ProgressState.fragmentsPerArtifact
                chestTerritory = terr?.id
            }
            let reachable = terr.flatMap { t in t.allLessons.first { nodeState($0, in: t) == .locked } }
                ?? territories.lazy.compactMap { t in t.allLessons.first { self.nodeState($0, in: t) == .locked } }.first
            if let s = reachable {
                state.scouted.insert(s.id)
                scoutedLesson = s
            } else {
                state.scoutCredit = true
            }
        }
        let heavyPreview: String? = state.nodesToday == 2 && !state.heavyDaysAwarded.contains(today)
            ? (state.shields < ProgressState.maxShields
               ? "One more lesson today earns a shield, an artifact fragment and a scouted region."
               : "One more lesson today earns an artifact fragment and a scouted region. Your shield rack is full.")
            : nil

        // Artifacts
        var unlocked: [Artifact] = []
        func grant(_ a: Artifact) {
            guard state.artifacts[a.id] == nil else { return }
            state.artifacts[a.id] = .now
            unlocked.append(a)
        }
        for a in Artifact.all {
            switch a.trigger {
            case .firstLesson: if firstEver { grant(a) }
            case .unitComplete(let uid):
                if let unit = territories.flatMap(\.units).first(where: { $0.id == uid }), unitComplete(unit) { grant(a) }
            case .chest: break
            case .combo(let n): if state.bestCombo >= n { grant(a) }
            case .perfectLesson: if accuracy >= 0.999 && !wasReview { grant(a) }
            case .streak(let n): if state.streak >= n { grant(a) }
            case .relight: if wasFaded { grant(a) }
            }
        }

        // Fragment chest: uniform draw among unowned chest artifacts, territory first.
        if fragmentEarned && state.fragments == 0 {
            let tid = chestTerritory ?? terr?.id ?? "grid"
            let unowned = Artifact.all.filter { if case .chest = $0.trigger { return state.artifacts[$0.id] == nil }; return false }
            let local = unowned.filter { $0.trigger == .chest(tid) }
            if let pick = (local.isEmpty ? unowned : local).randomElement() { grant(pick) }
        }

        let rankAfter = terr.map(rank)
        let rankUp: Rank? = {
            guard let b = rankBefore, let a = rankAfter, a.rawValue > b.rawValue else { return nil }
            return a
        }()

        // KIA-005 item 3: ink for the first three sessions of the day, plus the quest bonus.
        var inkEarned = InkRules.earnedForSession(index: state.inkSessionsToday)
        state.inkSessionsToday += 1
        var questDone = false
        if var q = state.quest, q.day == today, !q.done,
           QuestPicker.matches(q, wasReview: wasReview, firstCompletion: !wasReview && state.lessons[lesson.id]?.completions == 1) {
            q.done = true
            state.quest = q
            inkEarned += InkRules.questBonus
            questDone = true
        }
        // KIA-005 item 6: every reward-bearing session (the first three of a day) counts toward the weekly expedition.
        var expeditionStamp: ExpeditionStamp?
        if InkRules.earnedForSession(index: state.inkSessionsToday - 1) > 0, let e = state.expedition {
            let (updated, stamp) = ExpeditionRules.record(e, today: today)
            state.expedition = updated
            if let stamp { state.expeditionStamps.append(stamp); expeditionStamp = stamp }
        }
        let inkBefore = state.ink
        state.ink = InkRules.add(inkEarned, to: state.ink)
        inkEarned = state.ink - inkBefore

        var tierUp: TierUp?
        if let terr { tierUp = TierCalc.award(territory: terr, state: &state) }

        state.receipts.append(receipt)
        if state.receipts.count > 50 { state.receipts.removeFirst(state.receipts.count - 50) }
        save()  // persist before any animation
        syncSoon()

        let territoryFinished = terr.map { t in t.allLessons.allSatisfy { record($0) != nil } } ?? false
        let line = shieldsUsed > 0 ? voice.line(.shieldUsed)
            : voice.lessonComplete(artifact: !unlocked.isEmpty, rankUp: rankUp != nil, tierUp: tierUp != nil, relit: wasFaded,
                                   nodesToday: state.nodesToday, territoryFinished: territoryFinished)
        let outcome = LessonOutcome(
            xpEarned: xp, accuracy: accuracy, bestCombo: bestCombo, streak: state.streak,
            streakIncreased: streakIncreased, shieldEarned: shieldEarned, goalMetToday: true,
            nodesToday: state.nodesToday, newArtifacts: unlocked, scoutedLesson: scoutedLesson,
            rankUp: rankUp, atlas: line, fragments: state.fragments, fragmentEarned: fragmentEarned,
            shieldsCapped: shieldsCapped, shieldsUsed: shieldsUsed, heavyPreview: heavyPreview,
            tierUp: tierUp, inkEarned: inkEarned, questDone: questDone, expeditionStamp: expeditionStamp
        )
        lastOutcome = (receipt, outcome)
        return outcome
    }

    func resetAll() {
        state = ProgressState()
        save()
    }
}
