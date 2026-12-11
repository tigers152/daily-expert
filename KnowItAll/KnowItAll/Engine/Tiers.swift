import Foundation

/// Course badges per learning territory. Bronze, silver and gold are lesson milestones named like course
/// levels (101, 201, 301). Platinum is mastery: every lesson done, skills held, nothing fading.
/// Once awarded a badge is kept in `ProgressState.tierAwards`, so new lessons never take one away.
enum Tier: Int, CaseIterable, Comparable, Codable {
    case bronze, silver, gold, platinum

    static func < (a: Tier, b: Tier) -> Bool { a.rawValue < b.rawValue }

    var title: String {
        switch self {
        case .bronze: "Bronze"
        case .silver: "Silver"
        case .gold: "Gold"
        case .platinum: "Platinum"
        }
    }

    var course: String {
        switch self {
        case .bronze: "101"
        case .silver: "201"
        case .gold: "301"
        case .platinum: "Mastery"
        }
    }

    var key: String { title.lowercased() }

    /// Lessons completed in the territory. Platinum has no count: see `TierCalc.qualifies`.
    var lessonsRequired: Int? {
        switch self {
        case .bronze: 15
        case .silver: 35
        case .gold: 60
        case .platinum: nil
        }
    }

    /// The three learning territories. Field Book Discoveries are extras and carry no tiers.
    static func applies(to territoryID: String) -> Bool {
        ["grid", "energy", "history"].contains(territoryID)
    }

    static func awardKey(_ territoryID: String, _ tier: Tier) -> String { "\(territoryID).\(tier.key)" }
}

/// A tier earned by the lesson that just finished.
struct TierUp: Equatable {
    let territoryName: String
    let tier: Tier

    var title: String { "\(tier.title) \(tier.course)" }

    var detail: String {
        switch tier {
        case .platinum: "Every lesson done, the skills held and nothing fading. That is mastery of \(territoryName)."
        default: "You finished the \(tier.course) path in \(territoryName). The badge sits on your map."
        }
    }
}

struct TierStatus {
    let completed: Int
    let total: Int
    let earned: Set<Tier>
    /// Share of the territory's skills at Steady or better, 0 to 1.
    let skillShare: Double
    let fading: Int

    var highest: Tier? { earned.max() }
    var next: Tier? { Tier.allCases.first { !earned.contains($0) } }

    /// One short line for the badge strip.
    var caption: String {
        guard let next else { return "All four tiers earned" }
        if let need = next.lessonsRequired {
            return "\(next.title) \(next.course): \(min(completed, need)) of \(need) lessons"
        }
        let pct = Int((skillShare * 100).rounded())
        if completed < total {
            return "Platinum: \(completed) of \(total) lessons, then \(Int(TierCalc.skillGoal * 100))% of skills Steady"
        }
        if fading > 0 { return "Platinum: review \(fading) fading lesson\(fading == 1 ? "" : "s")" }
        return "Platinum: \(pct)% of skills Steady, need \(Int(TierCalc.skillGoal * 100))%"
    }
}

enum TierCalc {
    static let skillGoal = 0.8

    static func objectiveIDs(_ territory: Territory) -> Set<String> {
        var ids = Set<String>()
        for l in territory.allLessons {
            for c in l.cards + (l.review ?? []) + (l.supplementalReview ?? []) {
                if let o = c.objectiveId { ids.insert(o) }
            }
        }
        return ids
    }

    static func status(territory: Territory, state: ProgressState, now: Date = .now) -> TierStatus {
        let lessons = territory.allLessons
        let done = lessons.filter { (state.lessons[$0.id]?.completions ?? 0) > 0 }
        let fading = done.filter { state.lessons[$0.id].map { $0.retention(at: now) < 0.5 } ?? false }.count
        let objectives = objectiveIDs(territory)
        let steady = objectives.filter { (state.objectives[$0]?.stage.rawValue ?? -1) >= MasteryStage.steady.rawValue }.count
        let share = objectives.isEmpty ? 0 : Double(steady) / Double(objectives.count)
        var earned = Set<Tier>()
        for t in Tier.allCases where state.tierAwards[Tier.awardKey(territory.id, t)] != nil { earned.insert(t) }
        return TierStatus(completed: done.count, total: lessons.count, earned: earned, skillShare: share, fading: fading)
    }

    /// The highest tier the current progress qualifies for (nil below bronze, or outside the three territories).
    static func qualifying(territory: Territory, state: ProgressState, now: Date = .now) -> Tier? {
        guard Tier.applies(to: territory.id) else { return nil }
        let s = status(territory: territory, state: state, now: now)
        var best: Tier?
        for t in Tier.allCases {
            if let need = t.lessonsRequired {
                if s.completed >= need { best = t }
            } else if s.total >= (Tier.gold.lessonsRequired ?? 0), s.completed == s.total,
                      s.skillShare >= skillGoal, s.fading == 0 {
                best = t
            }
        }
        return best
    }

    /// Awards every tier now qualified for and returns the highest new one. Existing awards are never removed.
    static func award(territory: Territory, state: inout ProgressState, now: Date = .now) -> TierUp? {
        guard let q = qualifying(territory: territory, state: state, now: now) else { return nil }
        var newest: Tier?
        for t in Tier.allCases where t <= q {
            let k = Tier.awardKey(territory.id, t)
            if state.tierAwards[k] == nil { state.tierAwards[k] = now; newest = t }
        }
        return newest.map { TierUp(territoryName: territory.name, tier: $0) }
    }
}
