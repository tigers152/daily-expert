import Foundation

/// Everything the learner has earned. Saved locally as JSON; the Mac mini becomes source of truth in phase 2.
struct ProgressState: Codable {
    var xp: Int = 0
    var streak: Int = 0
    var longestStreak: Int = 0
    var lastGoalDay: String?
    var shields: Int = 0
    var todayKey: String = DayKey.today
    var nodesToday: Int = 0
    var bestCombo: Int = 0
    var lessons: [String: LessonRecord] = [:]
    var scouted: Set<String> = []
    var artifacts: [String: Date] = [:]
    var xpByDay: [String: Int] = [:]
    var answered: Int = 0
    var answeredCorrect: Int = 0
    var lastAnswerAt: Date?
    var carriedCombo: Int = 0
    var heavyDaysAwarded: Set<String> = []
    var fragments: Int = 0
    var scoutCredit: Bool = false
    var receipts: [String] = []
    var territoryLastPlayed: [String: Date] = [:]
    var lastGreetingDay: String?
    var acceptedTopics: [String] = []
    var dismissedTopics: [String] = []
    var objectives: [String: ObjectiveRecord] = [:]
    var questionLastShown: [String: Date] = [:]
    var objectiveMigrationVersion: Int = 0
    var checkpoints: [String: CheckpointRecord] = [:]
    var pendingBridge: String?
    var seenBridges: Set<String> = []
    /// KIA-005 item 3: ink balance, how many reward-bearing sessions paid ink today, today's quest, and previewed regions.
    var ink: Int = 0
    var inkDay: String?
    var inkSessionsToday: Int = 0
    var quest: DailyQuest?
    var previewedLessons: Set<String> = []
    /// Map palettes bought with ink (kept for good) and the one in use. Nil means the default colors.
    var unlockedPalettes: Set<String> = []
    var selectedPalette: String?
    /// KIA-005 item 6: the current weekly expedition and every stamp earned so far (stamps are never removed).
    var expedition: Expedition?
    var expeditionStamps: [ExpeditionStamp] = []
    /// Tier badges, keyed "grid.bronze". Kept once earned.
    var tierAwards: [String: Date] = [:]
    /// KIA-005: the story campaign featured on the path, the day it went up, and the ones already archived.
    var featuredCampaignID: String?
    var featuredCampaignSince: String?
    var archivedCampaigns: Set<String> = []

    /// KIA-005: two banked shields max. Users who already hold more keep them.
    static let maxShields = 2
    static let fragmentsPerArtifact = 3

    init() {}

    /// Tolerant decoding so adding fields in later versions never wipes saved progress.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        xp = try c.decodeIfPresent(Int.self, forKey: .xp) ?? 0
        streak = try c.decodeIfPresent(Int.self, forKey: .streak) ?? 0
        longestStreak = try c.decodeIfPresent(Int.self, forKey: .longestStreak) ?? 0
        lastGoalDay = try c.decodeIfPresent(String.self, forKey: .lastGoalDay)
        shields = try c.decodeIfPresent(Int.self, forKey: .shields) ?? 0
        todayKey = try c.decodeIfPresent(String.self, forKey: .todayKey) ?? DayKey.today
        nodesToday = try c.decodeIfPresent(Int.self, forKey: .nodesToday) ?? 0
        bestCombo = try c.decodeIfPresent(Int.self, forKey: .bestCombo) ?? 0
        lessons = try c.decodeIfPresent([String: LessonRecord].self, forKey: .lessons) ?? [:]
        scouted = try c.decodeIfPresent(Set<String>.self, forKey: .scouted) ?? []
        artifacts = try c.decodeIfPresent([String: Date].self, forKey: .artifacts) ?? [:]
        xpByDay = try c.decodeIfPresent([String: Int].self, forKey: .xpByDay) ?? [:]
        answered = try c.decodeIfPresent(Int.self, forKey: .answered) ?? 0
        answeredCorrect = try c.decodeIfPresent(Int.self, forKey: .answeredCorrect) ?? 0
        lastAnswerAt = try c.decodeIfPresent(Date.self, forKey: .lastAnswerAt)
        carriedCombo = try c.decodeIfPresent(Int.self, forKey: .carriedCombo) ?? 0
        heavyDaysAwarded = try c.decodeIfPresent(Set<String>.self, forKey: .heavyDaysAwarded) ?? []
        fragments = try c.decodeIfPresent(Int.self, forKey: .fragments) ?? 0
        scoutCredit = try c.decodeIfPresent(Bool.self, forKey: .scoutCredit) ?? false
        receipts = try c.decodeIfPresent([String].self, forKey: .receipts) ?? []
        territoryLastPlayed = try c.decodeIfPresent([String: Date].self, forKey: .territoryLastPlayed) ?? [:]
        lastGreetingDay = try c.decodeIfPresent(String.self, forKey: .lastGreetingDay)
        acceptedTopics = try c.decodeIfPresent([String].self, forKey: .acceptedTopics) ?? []
        dismissedTopics = try c.decodeIfPresent([String].self, forKey: .dismissedTopics) ?? []
        objectives = try c.decodeIfPresent([String: ObjectiveRecord].self, forKey: .objectives) ?? [:]
        questionLastShown = try c.decodeIfPresent([String: Date].self, forKey: .questionLastShown) ?? [:]
        objectiveMigrationVersion = try c.decodeIfPresent(Int.self, forKey: .objectiveMigrationVersion) ?? 0
        checkpoints = try c.decodeIfPresent([String: CheckpointRecord].self, forKey: .checkpoints) ?? [:]
        pendingBridge = try c.decodeIfPresent(String.self, forKey: .pendingBridge)
        seenBridges = try c.decodeIfPresent(Set<String>.self, forKey: .seenBridges) ?? []
        ink = try c.decodeIfPresent(Int.self, forKey: .ink) ?? 0
        inkDay = try c.decodeIfPresent(String.self, forKey: .inkDay)
        inkSessionsToday = try c.decodeIfPresent(Int.self, forKey: .inkSessionsToday) ?? 0
        quest = try c.decodeIfPresent(DailyQuest.self, forKey: .quest)
        unlockedPalettes = try c.decodeIfPresent(Set<String>.self, forKey: .unlockedPalettes) ?? []
        selectedPalette = try c.decodeIfPresent(String.self, forKey: .selectedPalette)
        previewedLessons = try c.decodeIfPresent(Set<String>.self, forKey: .previewedLessons) ?? []
        expedition = try c.decodeIfPresent(Expedition.self, forKey: .expedition)
        expeditionStamps = try c.decodeIfPresent([ExpeditionStamp].self, forKey: .expeditionStamps) ?? []
        tierAwards = try c.decodeIfPresent([String: Date].self, forKey: .tierAwards) ?? [:]
        featuredCampaignID = try c.decodeIfPresent(String.self, forKey: .featuredCampaignID)
        featuredCampaignSince = try c.decodeIfPresent(String.self, forKey: .featuredCampaignSince)
        archivedCampaigns = try c.decodeIfPresent(Set<String>.self, forKey: .archivedCampaigns) ?? []
    }
}

struct LessonRecord: Codable {
    var completions: Int = 0
    var bestAccuracy: Double = 0
    var lastReviewed: Date = .now
    /// Days until recall drops to 50%. Grows with every solid review (spaced repetition).
    var halfLifeDays: Double = 2

    func retention(at date: Date = .now) -> Double {
        let days = max(0, date.timeIntervalSince(lastReviewed) / 86_400)
        return pow(2, -days / halfLifeDays)
    }

    var isFaded: Bool { retention() < 0.5 }
}

enum DayKey {
    static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static var today: String { formatter.string(from: .now) }

    static func key(_ date: Date) -> String { formatter.string(from: date) }

    static func date(_ key: String) -> Date? { formatter.date(from: key) }

    static func daysBetween(_ a: String, _ b: String) -> Int {
        guard let da = date(a), let db = date(b) else { return 0 }
        return Calendar.current.dateComponents([.day], from: da, to: db).day ?? 0
    }
}

enum Rank: Int, CaseIterable {
    case recruit, apprentice, journeyman, specialist, expert

    var title: String {
        switch self {
        case .recruit: "Recruit"
        case .apprentice: "Apprentice"
        case .journeyman: "Journeyman"
        case .specialist: "Specialist"
        case .expert: "Expert"
        }
    }

    var symbol: String {
        switch self {
        case .recruit: "figure.walk"
        case .apprentice: "binoculars.fill"
        case .journeyman: "map.fill"
        case .specialist: "scope"
        case .expert: "crown.fill"
        }
    }

    /// Score is completed share of the territory weighted by how well it's retained.
    static func from(score: Double) -> Rank {
        switch score {
        case ..<0.15: .recruit
        case ..<0.35: .apprentice
        case ..<0.6: .journeyman
        case ..<0.85: .specialist
        default: .expert
        }
    }

    var next: Rank? { Rank(rawValue: rawValue + 1) }

    var threshold: Double {
        switch self {
        case .recruit: 0
        case .apprentice: 0.15
        case .journeyman: 0.35
        case .specialist: 0.6
        case .expert: 0.85
        }
    }
}
