import Foundation

/// KIA-005 item 3: a permanent cosmetic map palette bought with ink. It recolours map tiles only. It never opens a
/// lesson, and XP, shields and fragments are untouched. Once bought it is owned for good and can be switched freely.
enum MapPaletteID: String, CaseIterable, Codable {
    case dusk, meadow, ember

    var title: String {
        switch self {
        case .dusk: "Dusk"
        case .meadow: "Meadow"
        case .ember: "Ember"
        }
    }
}

enum MapPaletteRules {
    static let cost = 8

    static func canBuy(_ id: MapPaletteID, ink: Int, owned: Set<String>) -> Bool {
        ink >= cost && !owned.contains(id.rawValue)
    }

    /// The palette to draw with: the selection if it is a known palette that is owned, else the default (nil).
    static func active(selected: String?, owned: Set<String>) -> MapPaletteID? {
        guard let s = selected, owned.contains(s) else { return nil }
        return MapPaletteID(rawValue: s)
    }
}
