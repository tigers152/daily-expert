import Foundation

/// Atlas's voice, driven by the KIA-006 voice bible (Content/atlas_voice.json).
/// Rules: one utterance per interaction, misses outrank everything, generic praise is rare,
/// no line repeats within the last 30 shown, silence beats a line that doesn't fit.
enum AtlasMood: String {
    case happy, proud, thinking, teasing, excited, sleepy
}

struct AtlasLine: Equatable {
    var text: String
    var mood: AtlasMood
}

struct DiscoveryTopic: Codable, Identifiable, Hashable {
    let id: String
    let title: String
    let interest: String
    let hook: String
}

private struct VoiceLine: Codable { let id: String; let text: String }
private struct VoiceSituation: Codable { let trigger: String; let lines: [VoiceLine] }
private struct VoiceBank: Codable {
    let situations: [String: VoiceSituation]
    let discoveryTopics: [DiscoveryTopic]
}

enum Situation: String {
    case correctIdentify = "correct_identify", correctEvidence = "correct_evidence"
    case correctQuantity = "correct_quantity", correctRelation = "correct_relation"
    case comboThree = "combo_three", comboFive = "combo_five", comboEight = "combo_eight"
    case missClose = "miss_close", missUnits = "miss_units", missSequence = "miss_sequence"
    case missScope = "miss_scope", missAgain = "miss_again", repaired
    case comeback, shieldUsed = "shield_used", dailyGoal = "daily_goal"
    case heavyPreview = "heavy_preview", heavyEarned = "heavy_earned", rankUp = "rank_up", tierUp = "tier_up"
    case artifactFound = "artifact_found", morning, midday, evening
    case regionRelit = "region_relit", bossArrival = "boss_arrival", bossClear = "boss_clear"
    case contentEnd = "content_end", checkpointRetry = "checkpoint_retry"
    case bridgeOpen = "bridge_open", dueReviewStart = "due_review_start"

    var mood: AtlasMood {
        switch self {
        case .comboThree, .comboFive, .comboEight, .heavyEarned: .excited
        case .rankUp, .tierUp, .artifactFound, .bossClear, .regionRelit, .dailyGoal: .proud
        case .missClose, .missUnits, .missSequence, .missAgain, .bossArrival, .checkpointRetry: .thinking
        case .missScope, .bridgeOpen: .teasing
        case .evening: .sleepy
        default: .happy
        }
    }
}

final class AtlasVoice {
    private let bank: VoiceBank?
    let discoveryTopics: [DiscoveryTopic]
    private var recent: [String]
    private var cardsSinceGenericPraise = 99
    private static let recentKey = "atlas.recentLineIDs"

    init() {
        if let url = Bundle.main.url(forResource: "atlas_voice", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let decoded = try? JSONDecoder().decode(VoiceBank.self, from: data) {
            bank = decoded
            discoveryTopics = decoded.discoveryTopics
        } else {
            bank = nil
            discoveryTopics = []
        }
        recent = UserDefaults.standard.stringArray(forKey: Self.recentKey) ?? []
    }

    /// Picks an unused line for the situation. Returns nil (silence) if nothing fresh is left.
    func line(_ s: Situation) -> AtlasLine? {
        guard let lines = bank?.situations[s.rawValue]?.lines, !lines.isEmpty else { return nil }
        guard let pick = lines.filter({ !recent.contains($0.id) }).randomElement() else { return nil }
        recent.append(pick.id)
        if recent.count > 30 { recent.removeFirst(recent.count - 30) }
        UserDefaults.standard.set(recent, forKey: Self.recentKey)
        return AtlasLine(text: pick.text, mood: s.mood)
    }

    // MARK: In-lesson events

    /// Combo milestones fire at exactly 3, 5 and 8. Otherwise generic praise is rare (30%, with a two-card cooldown).
    func correct(card: Card, firstTryChain: Int, wasRetry: Bool) -> AtlasLine? {
        defer { cardsSinceGenericPraise += 1 }
        if wasRetry { return line(.repaired) }
        switch firstTryChain {
        case 3: return line(.comboThree)
        case 5: return line(.comboFive)
        case 8: return line(.comboEight)
        default: break
        }
        guard cardsSinceGenericPraise >= 2, Double.random(in: 0..<1) < 0.3 else { return nil }
        cardsSinceGenericPraise = 0
        return line(correctSituation(for: card))
    }

    func wrong(card: Card, secondMiss: Bool) -> AtlasLine? {
        line(secondMiss ? .missAgain : missSituation(for: card))
    }

    private func correctSituation(for card: Card) -> Situation {
        switch card.kind {
        case .match, .order: return .correctRelation
        case .tf: return .correctEvidence
        default: return card.looksNumeric ? .correctQuantity : .correctIdentify
        }
    }

    private func missSituation(for card: Card) -> Situation {
        switch card.kind {
        case .order: return .missSequence
        case .tf: return .missScope
        default: return card.looksNumeric ? .missUnits : .missClose
        }
    }

    // MARK: Path and results

    func greeting(streak: Int, faded: Int, cameBack: Bool, usedShield: Bool,
                  hour: Int = Calendar.current.component(.hour, from: .now)) -> AtlasLine? {
        if usedShield, let l = line(.shieldUsed) { return l }
        if cameBack, let l = line(.comeback) { return l }
        switch hour {
        case 5..<12: return line(.morning)
        case 12..<18: return line(.midday)
        default: return line(.evening)
        }
    }

    /// One line for the results screen, highest priority first.
    func lessonComplete(artifact: Bool, rankUp: Bool, tierUp: Bool = false, relit: Bool, nodesToday: Int, territoryFinished: Bool) -> AtlasLine? {
        if tierUp, let l = line(.tierUp) { return l }
        if rankUp, let l = line(.rankUp) { return l }
        if artifact, let l = line(.artifactFound) { return l }
        if relit, let l = line(.regionRelit) { return l }
        if nodesToday == 3, let l = line(.heavyEarned) { return l }
        if nodesToday == 2, let l = line(.heavyPreview) { return l }
        if territoryFinished, let l = line(.contentEnd) { return l }
        if nodesToday == 1 { return line(.dailyGoal) }
        return nil
    }
}

extension Card {
    /// Heuristic for unit and calculation questions: digits or unit words in the prompt or options.
    var looksNumeric: Bool {
        let text = ([prompt, statement].compactMap { $0 } + (options ?? [])).joined(separator: " ")
        if text.range(of: #"\d"#, options: .regularExpression) != nil { return true }
        let units = ["MW", "MWh", "kW", "Hz", "per day", "percent", "barrels", "gallons"]
        return units.contains { text.contains($0) }
    }
}
