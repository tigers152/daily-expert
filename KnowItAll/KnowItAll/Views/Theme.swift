import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

// Design tokens for Know-It-All. KnowItAll/DESIGN.md is the source of truth:
// change a value there first, then here, and never hardcode a size, color,
// radius or spring in a view.

// MARK: - Color

/// Explorer palette: parchment and ink, gold for progress, teal for right, coral for wrong, sky for "elsewhere".
enum Theme {
    // Surfaces
    static let background = dynamic(light: 0xF6F1E6, dark: 0x10151E)
    static let surface = dynamic(light: 0xFFFDF8, dark: 0x1A2130)
    static let surfaceRaised = dynamic(light: 0xFFFFFF, dark: 0x232C3E)
    static let line = dynamic(light: 0xE4DCCB, dark: 0x2E3850)
    static let fog = dynamic(light: 0xD9D2C3, dark: 0x252D3D)
    static let locked = dynamic(light: 0xCFC7B6, dark: 0x343E55)

    // Ink
    static let ink = dynamic(light: 0x1E2A3B, dark: 0xEDE6D6)
    static let inkSoft = dynamic(light: 0x556072, dark: 0xA3AAB8)

    // Brand accents: fills, strokes and large graphics
    static let gold = dynamic(light: 0xD99A1E, dark: 0xF2B441)
    static let goldDeep = dynamic(light: 0xA8730C, dark: 0xC48A1F)
    static let teal = dynamic(light: 0x1F9E89, dark: 0x3CC7AE)
    static let tealDeep = dynamic(light: 0x157565, dark: 0x22927F)
    static let coral = dynamic(light: 0xE0594B, dark: 0xF07A6C)
    static let coralDeep = dynamic(light: 0xAE3E33, dark: 0xBF5549)
    static let sky = dynamic(light: 0x3A7BD5, dark: 0x6EA4F0)
    static let skyDeep = dynamic(light: 0x2A5DA8, dark: 0x4A82D0)

    // Accent text: 4.5:1 or better on background and surface in both modes
    static let goldText = dynamic(light: 0x8F620A, dark: 0xF2B441)
    static let tealText = dynamic(light: 0x157565, dark: 0x3CC7AE)
    static let coralText = dynamic(light: 0xAE3E33, dark: 0xF07A6C)
    static let skyText = dynamic(light: 0x2F6BC4, dark: 0x6EA4F0)

    // Content placed on an accent fill (text and symbols)
    static let onGold = dynamic(light: 0x3B2A06, dark: 0x2A1E05)
    static let onTeal = dynamic(light: 0xFFFFFF, dark: 0x0B1A17)
    static let onCoral = dynamic(light: 0xFFFFFF, dark: 0x1F0B08)
    static let onSky = dynamic(light: 0xFFFFFF, dark: 0x0B1424)

    // Atlas: the character keeps dark features on a gold body in both modes
    static let atlasInk = dynamic(light: 0x1E2A3B, dark: 0x1E2A3B)
    static let atlasEye = dynamic(light: 0xFFFFFF, dark: 0xFFFDF8)
    static let atlasBlush = coral.opacity(0.45)

    // Washes: tinted backgrounds for selected, correct and wrong states
    static let goldWash = gold.opacity(0.14)
    static let tealWash = teal.opacity(0.14)
    static let coralWash = coral.opacity(0.14)
    static let skyWash = sky.opacity(0.13)

    // Shadow, gloss and scrim
    static let shadow = Color.black.opacity(0.12)
    /// The highlight that makes nodes and badges look like enamel.
    static let gloss = Color.white.opacity(0.22)
    static let scrim = Color.black.opacity(0.35)

    static func dynamic(light: UInt32, dark: UInt32) -> Color {
        #if canImport(UIKit)
        return Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) })
        #else
        return Color(NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? NSColor(hex: dark) : NSColor(hex: light)
        })
        #endif
    }
}

#if canImport(UIKit)
extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}
#else
extension NSColor {
    convenience init(hex: UInt32) {
        self.init(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}
#endif

// MARK: - Type

/// Type scale. On iOS every token rides a system text style, so it scales with Dynamic Type.
/// macOS has no Dynamic Type and smaller default text styles, so it gets the iOS default sizes as fixed points.
enum Typo {
    static let hero = rounded(.largeTitle, 34, .heavy)
    static let title = rounded(.title, 28, .heavy)
    static let title2 = rounded(.title2, 22, .heavy)
    static let title3 = rounded(.title3, 20, .bold)
    static let headline = rounded(.headline, 17, .heavy)
    static let button = rounded(.headline, 17, .heavy)
    static let option = rounded(.body, 17, .semibold)
    static let body = rounded(.body, 17, .medium)
    static let callout = rounded(.callout, 16, .medium)
    static let subhead = rounded(.subheadline, 15, .semibold)
    static let footnote = rounded(.footnote, 13, .medium)
    static let footnoteBold = rounded(.footnote, 13, .bold)
    static let caption = rounded(.caption, 12, .semibold)
    static let eyebrow = rounded(.caption, 12, .black)
    static let micro = rounded(.caption2, 11, .heavy)

    static let story = serif(.title3, 20)
    static let storyLarge = serif(.title2, 22)
    static let storySmall = serif(.callout, 16)

    static let stat = rounded(.title2, 22, .heavy).monospacedDigit()
    static let statSmall = rounded(.headline, 16, .heavy).monospacedDigit()
    static let statHero = rounded(.largeTitle, 44, .heavy).monospacedDigit()

    static let iconS = rounded(.subheadline, 15, .bold)
    static let iconM = rounded(.title3, 20, .bold)
    static let iconL = rounded(.title, 26, .bold)
    static let iconXL = rounded(.largeTitle, 44, .bold)

    private static func rounded(_ style: Font.TextStyle, _ size: CGFloat, _ weight: Font.Weight) -> Font {
        #if os(macOS)
        return .system(size: size, weight: weight, design: .rounded)
        #else
        return .system(style, design: .rounded, weight: weight)
        #endif
    }

    private static func serif(_ style: Font.TextStyle, _ size: CGFloat) -> Font {
        #if os(macOS)
        return .system(size: size, weight: .regular, design: .serif)
        #else
        return .system(style, design: .serif, weight: .regular)
        #endif
    }
}

extension Font {
    /// Kept for older call sites. New code uses `Typo`.
    static func display(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
    /// Kept for older call sites. New code uses `Typo.story`.
    static func story(_ size: CGFloat) -> Font {
        .system(size: size, weight: .regular, design: .serif)
    }
}

extension View {
    /// Small tracked capitals that label a section or card ("CHECKPOINT", "ACROSS THE MAP").
    /// Write the string in sentence case; VoiceOver reads it naturally and the style uppercases it.
    func eyebrow(_ color: Color = Theme.inkSoft) -> some View {
        self.font(Typo.eyebrow)
            .tracking(1.2)
            .textCase(.uppercase)
            .foregroundStyle(color)
    }
}

// MARK: - Spacing, radius, stroke, depth

/// 4 point grid.
enum Space {
    static let xxs: CGFloat = 2
    static let xs: CGFloat = 4
    static let s: CGFloat = 8
    static let m: CGFloat = 12
    static let l: CGFloat = 16
    static let xl: CGFloat = 20
    static let xxl: CGFloat = 24
    static let xxxl: CGFloat = 32
    static let huge: CGFloat = 48

    /// Horizontal page margin on every scrolling screen.
    static let page: CGFloat = 16
    /// Readable column widths.
    static let column: CGFloat = 560
    static let columnWide: CGFloat = 620
}

enum Radius {
    static let hair: CGFloat = 4
    static let chip: CGFloat = 8
    static let control: CGFloat = 12
    static let card: CGFloat = 16
    static let panel: CGFloat = 20
    static let sheet: CGFloat = 28
}

enum Stroke {
    static let hairline: CGFloat = 1.5
    static let regular: CGFloat = 2
    static let bold: CGFloat = 3
}

/// The hard "ledge" under pressable things. Pressed state drops the label by the same amount.
enum Depth {
    static let tile: CGFloat = 3
    static let button: CGFloat = 4
    static let node: CGFloat = 6
}

/// Minimum hit area for anything tappable.
enum Hit {
    static let min: CGFloat = 44
}

extension View {
    /// Flat offset shadow that makes a control look physical.
    func ledge(_ color: Color, depth: CGFloat = Depth.button) -> some View {
        shadow(color: color, radius: 0, x: 0, y: depth)
    }

    /// Soft lift for floating things: speech bubbles, toasts, reveal cards.
    func floatShadow() -> some View {
        shadow(color: Theme.shadow, radius: 12, x: 0, y: 6)
    }

    /// Standard card chrome: surface fill, hairline border.
    func cardSurface(radius: CGFloat = Radius.card, fill: Color = Theme.surface, border: Color = Theme.line,
                     lineWidth: CGFloat = Stroke.hairline) -> some View {
        background(
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(fill)
                .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(border, lineWidth: lineWidth))
        )
    }
}

// MARK: - Motion

enum Motion {
    // Durations, seconds
    static let instant: Double = 0.08
    static let quick: Double = 0.18
    static let standard: Double = 0.3
    static let slow: Double = 0.6
    static let reveal: Double = 0.9

    // Springs
    /// Press and release on buttons and nodes.
    static let press = Animation.spring(response: 0.2, dampingFraction: 0.6)
    /// Selection, toggles, small state changes.
    static let snappy = Animation.spring(response: 0.3, dampingFraction: 0.82)
    /// Things that should feel springy: badges, pops, Atlas reactions.
    static let bouncy = Animation.spring(response: 0.45, dampingFraction: 0.62)
    /// Screen and card changes.
    static let gentle = Animation.spring(response: 0.5, dampingFraction: 0.86)
    /// Reward reveals.
    static let celebrate = Animation.spring(response: 0.6, dampingFraction: 0.55)

    // Curves
    static let fade = Animation.easeInOut(duration: 0.2)
    static let scroll = Animation.easeInOut(duration: 0.5)
    static let relight = Animation.easeInOut(duration: 0.6)

    // Loops. Never start these when Reduce Motion is on.
    static let idleLoop = Animation.easeInOut(duration: 1.6).repeatForever(autoreverses: true)
    static let pulseLoop = Animation.easeInOut(duration: 0.9).repeatForever(autoreverses: true)
    /// Fog wisps drifting over unexplored map tiles.
    static let fogLoop = Animation.easeInOut(duration: 9).repeatForever(autoreverses: true)
    /// Light sweeping across owned artifacts on the shelf.
    static let sheenLoop = Animation.easeInOut(duration: 3.2).delay(1.4).repeatForever(autoreverses: false)
    static let travelLoop = Animation.easeInOut(duration: 1.4).repeatForever(autoreverses: false)
    static let spinLoop = Animation.linear(duration: 24).repeatForever(autoreverses: false)
    static let breatheLoop = Animation.easeInOut(duration: 2.2).repeatForever(autoreverses: true)
    /// Clock-driven periods (seconds) for Atlas parts that must keep moving across mood changes.
    static let needleWobblePeriod: Double = 2.6
    static let needleSeekPeriod: Double = 3
    static let zDriftPeriod: Double = 2.4

    /// The Reduce Motion substitute: movement becomes a short crossfade.
    static func pick(_ animation: Animation, reduce: Bool) -> Animation {
        reduce ? fade : animation
    }
}

/// `withAnimation` that swaps movement for a crossfade under Reduce Motion.
@discardableResult
func withMotion<Result>(_ animation: Animation, reduce: Bool, _ body: () throws -> Result) rethrows -> Result {
    try withAnimation(Motion.pick(animation, reduce: reduce), body)
}

private struct MotionAnimation<V: Equatable>: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduce
    let animation: Animation
    let value: V
    func body(content: Content) -> some View {
        content.animation(Motion.pick(animation, reduce: reduce), value: value)
    }
}

extension View {
    /// `.animation(_:value:)` that respects Reduce Motion.
    func motion<V: Equatable>(_ animation: Animation, value: V) -> some View {
        modifier(MotionAnimation(animation: animation, value: value))
    }
}

extension AnyTransition {
    /// Use the given transition, or a plain fade when Reduce Motion is on.
    static func motion(_ transition: AnyTransition, reduce: Bool) -> AnyTransition {
        reduce ? .opacity : transition
    }
}

// MARK: - Haptics

/// Every haptic in the app comes from this map. See DESIGN.md, Haptics.
enum Haptic {
    /// Tapping a path node, opening a card.
    static let tap = SensoryFeedback.impact(weight: .medium)
    /// Choosing an option, placing an order chip.
    static let select = SensoryFeedback.selection
    static let correct = SensoryFeedback.success
    static let wrong = SensoryFeedback.error
    /// Each reward row landing on the results screen.
    static let reveal = SensoryFeedback.impact(weight: .light)
    /// Combo multiplier steps up.
    static let milestone = SensoryFeedback.impact(weight: .heavy)
    /// Artifact found, landmark charted, heavy day.
    static let reward = SensoryFeedback.success
    /// XP count-up finishing.
    static let tick = SensoryFeedback.increase
    /// Something that needs attention: leaving a lesson, resetting.
    static let warning = SensoryFeedback.warning
}

// MARK: - Shared components

/// The chunky, pressable button that makes Duolingo feel physical.
struct ChunkyButtonStyle: ButtonStyle {
    var fill: Color
    var shadow: Color
    var textColor: Color
    @Environment(\.isEnabled) private var isEnabled

    init(fill: Color = Theme.gold, shadow: Color = Theme.goldDeep, textColor: Color = Theme.onGold) {
        self.fill = fill
        self.shadow = shadow
        self.textColor = textColor
    }

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typo.button)
            .textCase(.uppercase)
            .tracking(0.6)
            .multilineTextAlignment(.center)
            .foregroundStyle(isEnabled ? textColor : Theme.inkSoft)
            .frame(maxWidth: .infinity, minHeight: Hit.min)
            .padding(.vertical, Space.m)
            .padding(.horizontal, Space.l)
            .background(
                RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                    .fill(isEnabled ? fill : Theme.locked)
                    .ledge(isEnabled ? shadow : Theme.line, depth: configuration.isPressed ? 0 : Depth.button)
            )
            .offset(y: configuration.isPressed ? Depth.button : 0)
            .contentShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
            .motion(Motion.press, value: configuration.isPressed)
    }
}

extension ChunkyButtonStyle {
    static let gold = ChunkyButtonStyle(fill: Theme.gold, shadow: Theme.goldDeep, textColor: Theme.onGold)
    static let teal = ChunkyButtonStyle(fill: Theme.teal, shadow: Theme.tealDeep, textColor: Theme.onTeal)
    static let coral = ChunkyButtonStyle(fill: Theme.coral, shadow: Theme.coralDeep, textColor: Theme.onCoral)
    static let sky = ChunkyButtonStyle(fill: Theme.sky, shadow: Theme.skyDeep, textColor: Theme.onSky)
    static let quiet = ChunkyButtonStyle(fill: Theme.surfaceRaised, shadow: Theme.line, textColor: Theme.ink)
}

/// A text-only secondary action ("Not now"). Keeps a 44 point hit area.
struct QuietButtonStyle: ButtonStyle {
    var color: Color = Theme.inkSoft

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typo.subhead)
            .foregroundStyle(color)
            .padding(.horizontal, Space.m)
            .frame(minWidth: Hit.min, minHeight: Hit.min)
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

/// A whole card that presses like a button: border, ledge, drop on press.
struct PressableCardStyle: ButtonStyle {
    var fill: Color = Theme.surface
    var border: Color = Theme.line
    var ledge: Color = Theme.line
    var radius: CGFloat = Radius.panel

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(fill)
                    .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).strokeBorder(border, lineWidth: Stroke.regular))
                    .ledge(ledge, depth: configuration.isPressed ? 0 : Depth.button)
            )
            .offset(y: configuration.isPressed ? Depth.button : 0)
            .contentShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .motion(Motion.press, value: configuration.isPressed)
    }
}

// MARK: - Accessibility helpers

extension DynamicTypeSize {
    /// The largest text size the app lays out for. Everything up to it is supported and checked;
    /// larger settings render at this size so the path, map and lesson cards keep working.
    static let appMax: DynamicTypeSize = .accessibility2
    /// From here on, side-by-side layouts stack vertically.
    static let stackFrom: DynamicTypeSize = .accessibility1
}

extension View {
    /// Caps Dynamic Type at `DynamicTypeSize.appMax`. Apply on each screen and each sheet's root.
    func typeCap() -> some View {
        dynamicTypeSize(...DynamicTypeSize.appMax)
    }
}

/// An HStack that becomes a leading-aligned VStack at accessibility text sizes.
struct AdaptiveStack<Content: View>: View {
    var spacing: CGFloat = Space.m
    var alignment: VerticalAlignment = .center
    @ViewBuilder var content: () -> Content
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let stacked = typeSize >= DynamicTypeSize.stackFrom
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: spacing))
            : AnyLayout(HStackLayout(alignment: alignment, spacing: spacing))
        // Stacked, a row's Spacer no longer pushes it wide, so fill the width ourselves:
        // otherwise a card hugs its tallest child and sits half-width.
        layout { content() }
            .frame(maxWidth: stacked ? .infinity : nil, alignment: .leading)
    }
}

extension View {
    /// A strip of the page color behind the status bar that fades out just below it, so
    /// scrolled cards never sit half-legible under the clock. iOS only; macOS has no status bar.
    func statusBarScrim() -> some View {
        #if os(iOS)
        overlay(alignment: .top) {
            VStack(spacing: 0) {
                // Order matters: the color ignores the safe area inside a zero-height frame, so
                // it grows up behind the status bar while taking no room in the stack.
                Theme.background
                    .ignoresSafeArea(edges: .top)
                    .frame(height: 0)
                LinearGradient(colors: [Theme.background, Theme.background.opacity(0)],
                               startPoint: .top, endPoint: .bottom)
                    .frame(height: Space.m)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        #else
        self
        #endif
    }
}

/// Spoken feedback for VoiceOver users when something changes without focus moving.
enum Announce {
    static func say(_ text: String) {
        guard !text.isEmpty else { return }
        AccessibilityNotification.Announcement(text).post()
    }
}

/// Card surface used across the app.
struct Panel<Content: View>: View {
    var padding: CGFloat = Space.l
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardSurface(radius: Radius.panel)
    }
}

/// Badge holding an SF Symbol on an accent fill: reward rows, card icons, headers.
struct IconBadge: View {
    enum BadgeShape { case circle, rounded }

    let symbol: String
    var fill: Color = Theme.teal
    var foreground: Color = Theme.onTeal
    var size: CGFloat = 44
    var font: Font = Typo.iconM
    var shape: BadgeShape = .circle

    var body: some View {
        Image(systemName: symbol)
            .font(font)
            .foregroundStyle(foreground)
            .frame(width: size, height: size)
            .background {
                if shape == .circle {
                    Circle().fill(fill)
                } else {
                    RoundedRectangle(cornerRadius: Radius.control, style: .continuous).fill(fill)
                }
            }
            .accessibilityHidden(true)
    }
}
