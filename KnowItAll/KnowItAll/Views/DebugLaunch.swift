import SwiftUI
#if os(macOS)
import AppKit
#endif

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

    /// With `-kiaScreen lesson`: answer the first question right or wrong, so CI can capture
    /// the feedback bar and Atlas's reaction. `-kiaAnswer right` or `-kiaAnswer wrong`.
    static var autoAnswer: Bool? {
        #if DEBUG
        switch value(after: "-kiaAnswer") {
        case "right": return true
        case "wrong": return false
        default: return nil
        }
        #else
        return nil
        #endif
    }

    #if DEBUG
    /// Skips concept cards, then answers the first question. Debug only.
    static func drive(_ session: LessonSession, correct: Bool) {
        var guardCount = 0
        while session.current?.card.kind == .concept, guardCount < 20 {
            session.advance()
            guardCount += 1
        }
        session.submit(correct: correct)
    }
    #endif

    /// macOS CI: `-kiaSnapshot /path/shot.png` writes the app's own window to a PNG after a
    /// few seconds. The runner's `screencapture` has no Screen Recording permission and only
    /// sees the desktop, but a window can always draw itself. Debug and macOS only.
    static func snapshotIfAsked() {
        #if DEBUG && os(macOS)
        guard let path = value(after: "-kiaSnapshot") else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) {
            guard let view = NSApp.windows.first(where: { $0.isVisible && $0.contentView != nil })?.contentView,
                  let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
            view.cacheDisplay(in: view.bounds, to: rep)
            if let png = rep.representation(using: .png, properties: [:]) {
                try? png.write(to: URL(fileURLWithPath: path))
            }
        }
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
