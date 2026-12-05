import SwiftUI

/// Launch arguments CI uses to open a specific screen for screenshots.
///
/// Debug builds only: in release every value is the default, so none of this can be triggered
/// by a user. Example: `xcrun simctl launch booted <bundle> -kiaScreen map -kiaSkipOnboarding`.
enum DebugLaunch {
    enum Screen: String, Identifiable {
        case path, map, fieldbook, lesson, results, onboarding, gallery
        var id: String { rawValue }
    }

    /// The screen to open, or nil for a normal launch.
    static var screen: Screen? {
        #if DEBUG
        guard let raw = value(after: "-kiaScreen") else { return nil }
        return Screen(rawValue: raw)
        #else
        return nil
        #endif
    }

    /// Skips first-run onboarding so screenshots land on the real screens.
    static var skipOnboarding: Bool {
        #if DEBUG
        return ProcessInfo.processInfo.arguments.contains("-kiaSkipOnboarding")
        #else
        return false
        #endif
    }

    /// Tab for RootView to start on: 0 path, 1 map, 2 field book.
    static var initialTab: Int {
        switch screen {
        case .map: 1
        case .fieldbook: 2
        default: 0
        }
    }

    private static func value(after flag: String) -> String? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: flag), i + 1 < args.count else { return nil }
        return args[i + 1]
    }
}

#if DEBUG
/// A believable heavy-day result with every reward, so the results screen can be screenshotted
/// without playing a lesson. Debug only.
enum DebugSamples {
    static func outcome(for lesson: Lesson) -> LessonOutcome {
        LessonOutcome(
            xpEarned: 145, accuracy: 0.92, bestCombo: 8, streak: 12, streakIncreased: true,
            shieldEarned: true, goalMetToday: true, nodesToday: 3,
            newArtifacts: Array(Artifact.all.prefix(1)), scoutedLesson: nil, rankUp: nil,
            atlas: AtlasLine(text: "Three in one day. The map's going to need a bigger table.", mood: .proud),
            fragments: 2, fragmentEarned: true, shieldsCapped: false, shieldsUsed: 0,
            heavyPreview: nil)
    }
}
#endif
