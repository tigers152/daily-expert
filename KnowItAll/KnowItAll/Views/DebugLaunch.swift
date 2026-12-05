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
        snapshot(to: path, attempt: 1)
        #endif
    }

    #if DEBUG && os(macOS)
    /// Tries three times, three seconds apart, and leaves `<path>.log` saying what it saw,
    /// so CI can tell "no window" from "window drew blank".
    private static func snapshot(to path: String, attempt: Int) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            var log = "attempt \(attempt), active: \(NSApp.isActive), windows: \(NSApp.windows.count), screens: \(NSScreen.screens.map(\.frame))\n"
            for w in NSApp.windows {
                log += "window \(type(of: w)) visible: \(w.isVisible) onScreen: \(w.isOnActiveSpace) frame: \(w.frame) content: \(w.contentView.map { "\(type(of: $0))" } ?? "nil")\n"
            }
            let window = NSApp.windows.first { $0.isVisible && $0.contentView != nil }
                ?? NSApp.windows.first { $0.contentView != nil && $0.frame.width > 200 }
            if let window, !window.isVisible {
                window.makeKeyAndOrderFront(nil)
                log += "ordered a hidden window front\n"
            }
            var wrote = false
            if let view = window?.contentView, view.bounds.width > 0,
               let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) {
                view.cacheDisplay(in: view.bounds, to: rep)
                if let png = rep.representation(using: .png, properties: [:]) {
                    wrote = (try? png.write(to: URL(fileURLWithPath: path))) != nil
                }
            }
            log += "wrote: \(wrote)\n"
            if let data = log.data(using: .utf8) {
                let url = URL(fileURLWithPath: path + ".log")
                if let h = try? FileHandle(forWritingTo: url) {
                    h.seekToEndOfFile(); h.write(data); try? h.close()
                } else {
                    try? data.write(to: url)
                }
            }
            if !wrote && attempt < 4 { snapshot(to: path, attempt: attempt + 1) }
        }
    }
    #endif

    /// `-kiaSeed N`: finish the first N lessons through the normal completion path, so CI can
    /// screenshot a returning player (lit map, done nodes, a real Field Book). Only seeds an
    /// empty save, so repeated launches don't stack. Debug only.
    static func seedIfAsked(_ model: AppModel) {
        #if DEBUG
        guard let raw = value(after: "-kiaSeed"), let n = Int(raw), n > 0, model.state.lessons.isEmpty else { return }
        for i in 0..<n {
            guard let lesson = model.nextLesson else { break }
            _ = model.complete(lesson: lesson, accuracy: i % 3 == 2 ? 0.75 : 1, xp: 30 + 2 * i,
                               bestCombo: 4 + i, wasReview: false, receipt: "kia-seed-\(i)")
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
