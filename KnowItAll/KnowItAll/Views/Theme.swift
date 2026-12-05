import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Explorer palette: parchment and ink, gold for progress, teal for right, coral for wrong.
enum Theme {
    static let background = dynamic(light: 0xF6F1E6, dark: 0x10151E)
    static let surface = dynamic(light: 0xFFFDF8, dark: 0x1A2130)
    static let surfaceRaised = dynamic(light: 0xFFFFFF, dark: 0x232C3E)
    static let ink = dynamic(light: 0x1E2A3B, dark: 0xEDE6D6)
    static let inkSoft = dynamic(light: 0x5C6778, dark: 0xA3AAB8)
    static let line = dynamic(light: 0xE4DCCB, dark: 0x2E3850)
    static let gold = dynamic(light: 0xD99A1E, dark: 0xF2B441)
    static let goldDeep = dynamic(light: 0xA8730C, dark: 0xC48A1F)
    static let teal = dynamic(light: 0x1F9E89, dark: 0x3CC7AE)
    static let tealDeep = dynamic(light: 0x157565, dark: 0x22927F)
    static let coral = dynamic(light: 0xE0594B, dark: 0xF07A6C)
    static let coralDeep = dynamic(light: 0xAE3E33, dark: 0xBF5549)
    static let sky = dynamic(light: 0x3A7BD5, dark: 0x6EA4F0)
    static let fog = dynamic(light: 0xD9D2C3, dark: 0x252D3D)
    static let locked = dynamic(light: 0xCFC7B6, dark: 0x343E55)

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

extension Font {
    static func display(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
    static func story(_ size: CGFloat) -> Font {
        .system(size: size, weight: .regular, design: .serif)
    }
}

/// The chunky, pressable button that makes Duolingo feel physical.
struct ChunkyButtonStyle: ButtonStyle {
    var fill: Color = Theme.gold
    var shadow: Color = Theme.goldDeep
    var textColor: Color = .white

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.display(17, weight: .heavy))
            .textCase(.uppercase)
            .tracking(0.6)
            .foregroundStyle(textColor)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(fill)
                    .shadow(color: shadow, radius: 0, x: 0, y: configuration.isPressed ? 0 : 4)
            )
            .offset(y: configuration.isPressed ? 4 : 0)
            .animation(.spring(response: 0.2, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

/// Card surface used across the app.
struct Panel<Content: View>: View {
    var padding: CGFloat = 18
    @ViewBuilder var content: Content
    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Theme.surface)
                    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Theme.line, lineWidth: 1.5))
            )
    }
}
