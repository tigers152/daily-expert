import Foundation

/// KIA-005 item 6: a weekly solo expedition. After seven active days the learner picks a personal target of three,
/// five or seven sessions for the next seven days. Reaching it earns a dated stamp, once. Another target next week
/// leaves earlier stamps intact. No leaderboard, no demotion and no opponent.
struct Expedition: Codable, Equatable {
    var start: String
    var target: Int
    var sessions: Int = 0
    var stampedOn: String?
}

struct ExpeditionStamp: Codable, Equatable, Hashable {
    var start: String
    var target: Int
    var earnedOn: String
}

enum ExpeditionRules {
    static let windowDays = 7
    static let targets = [3, 5, 7]
    static let unlockDays = 7

    enum Phase: Equatable {
        case locked
        /// Unlocked, with no window running: offer the next target.
        case chooseTarget
        /// A window is open. `daysLeft` includes today.
        case running(daysLeft: Int)
    }

    /// Seven earlier days with XP. Today does not count toward unlocking itself.
    static func isUnlocked(xpByDay: [String: Int], today: String) -> Bool {
        xpByDay.filter { $0.key < today && $0.value > 0 }.count >= unlockDays
    }

    static func phase(_ e: Expedition?, xpByDay: [String: Int], today: String) -> Phase {
        if let e {
            let elapsed = DayKey.daysBetween(e.start, today)
            if elapsed >= 0 && elapsed < windowDays { return .running(daysLeft: windowDays - elapsed) }
        }
        return isUnlocked(xpByDay: xpByDay, today: today) ? .chooseTarget : .locked
    }

    static func start(target: Int, today: String) -> Expedition? {
        targets.contains(target) ? Expedition(start: today, target: target) : nil
    }

    /// Counts one eligible session inside the window and returns the stamp if this one reached the target.
    static func record(_ e: Expedition, today: String) -> (Expedition, ExpeditionStamp?) {
        let elapsed = DayKey.daysBetween(e.start, today)
        guard elapsed >= 0, elapsed < windowDays else { return (e, nil) }
        var r = e
        r.sessions += 1
        if r.sessions >= r.target, r.stampedOn == nil {
            r.stampedOn = today
            return (r, ExpeditionStamp(start: r.start, target: r.target, earnedOn: today))
        }
        return (r, nil)
    }
}
