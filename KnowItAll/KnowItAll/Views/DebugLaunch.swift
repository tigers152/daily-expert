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
        case path, map, fieldbook, lesson, checkpoint, results, onboarding, gallery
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
    static func snapshotIfAsked(content: @escaping () -> AnyView) {
        #if DEBUG && os(macOS)
        guard let path = value(after: "-kiaSnapshot") else { return }
        snapshot(to: path, attempt: 1, content: content)
        #endif
    }

    #if DEBUG && os(macOS)
    /// Tries four times, three seconds apart, and leaves `<path>.log` saying what it saw.
    /// The CI runner opened no WindowGroup window at all, so with no window it first asks the
    /// real WindowGroup for one (File > New Window), and as a last resort hosts the root view
    /// in a window of its own.
    private static func snapshot(to path: String, attempt: Int, content: @escaping () -> AnyView) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            var log = "attempt \(attempt), active: \(NSApp.isActive), windows: \(NSApp.windows.count), screens: \(NSScreen.screens.map(\.frame))\n"
            for w in NSApp.windows {
                log += "window \(type(of: w)) visible: \(w.isVisible) frame: \(w.frame) content: \(w.contentView.map { "\(type(of: $0))" } ?? "nil")\n"
            }
            var window = NSApp.windows.first { $0.isVisible && $0.contentView != nil && $0.frame.width > 200 }
                ?? NSApp.windows.first { $0.contentView != nil && $0.frame.width > 200 }
            if window == nil && attempt == 1, let item = newWindowItem() {
                _ = NSApp.sendAction(item.action!, to: item.target, from: item)
                log += "no window: sent \(item.title)\n"
            } else if window == nil && attempt >= 3 {
                let hosted = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1000, height: 700),
                                      styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
                hosted.contentView = NSHostingView(rootView: content())
                hosted.center()
                hosted.makeKeyAndOrderFront(nil)
                hosted.isReleasedWhenClosed = false
                window = hosted
                log += "no window: hosted the root view\n"
            }
            if let window, !window.isVisible { window.makeKeyAndOrderFront(nil) }
            // A lesson opens as a sheet: picture the sheet, which is what's on screen.
            if let sheet = window?.attachedSheet ?? NSApp.windows.first(where: {
                $0.isVisible && $0.sheetParent != nil && $0.frame.width > 200
            }) {
                window = sheet
                log += "using the sheet\n"
            }
            var wrote = false
            if let view = window?.contentView, view.bounds.width > 0 {
                view.layoutSubtreeIfNeeded()
                if let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) {
                    view.cacheDisplay(in: view.bounds, to: rep)
                    if let png = rep.representation(using: .png, properties: [:]) {
                        wrote = (try? png.write(to: URL(fileURLWithPath: path))) != nil
                    }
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
            if !wrote && attempt < 5 { snapshot(to: path, attempt: attempt + 1, content: content) }
        }
    }

    /// The WindowGroup's own File > New Window item, found by its Command-N shortcut.
    private static func newWindowItem() -> NSMenuItem? {
        for top in NSApp.mainMenu?.items ?? [] {
            for item in top.submenu?.items ?? [] where item.keyEquivalent == "n"
                && item.keyEquivalentModifierMask == .command && item.action != nil {
                return item
            }
        }
        return nil
    }
    #endif

    /// `-kiaSeed N`: finish the first N lessons through the normal completion path, so CI can
    /// screenshot a returning player (lit map, done nodes, a real Field Book). Only seeds an
    /// empty save, so repeated launches don't stack. Debug only.
    static func seedIfAsked(_ model: AppModel) {
        #if DEBUG
        guard let raw = value(after: "-kiaSeed"), let n = Int(raw), n > 0, model.state.lessons.isEmpty else { return }
        var combo = 0
        for i in 0..<n {
            guard let lesson = model.nextLesson else { break }
            // A believable run of answers too, so combo and accuracy aren't blank.
            for q in 0..<5 {
                let correct = (i * 5 + q) % 7 != 6
                combo = correct ? combo + 1 : 0
                model.logAnswer(correct: correct, combo: combo)
            }
            _ = model.complete(lesson: lesson, accuracy: i % 3 == 2 ? 0.75 : 1, xp: 30 + 2 * i,
                               bestCombo: 4 + i, wasReview: false, receipt: "kia-seed-\(i)")
        }
        #endif
    }

    /// `-kiaPaletteDemo ember`: owns and selects that map palette and tops up ink. Debug only.
    static func paletteDemoIfAsked(_ model: AppModel) {
        #if DEBUG
        guard let raw = value(after: "-kiaPaletteDemo"), let id = MapPaletteID(rawValue: raw) else { return }
        model.state.ink = 12
        model.state.unlockedPalettes.insert(id.rawValue)
        model.state.selectedPalette = id.rawValue
        #endif
    }

    /// With `-kiaScreen onboarding`: `-kiaPage 2` opens on that page (0 based). Debug only.
    static var onboardingPage: Int {
        #if DEBUG
        return value(after: "-kiaPage").flatMap(Int.init) ?? 0
        #else
        return 0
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
            heavyPreview: nil, tierUp: TierUp(territoryName: "Grid and Utilities", tier: .silver))
    }
}
#endif
