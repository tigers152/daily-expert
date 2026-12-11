import SwiftUI

/// Tile colors for each palette. Four per palette, one per unit in a territory, like the default set.
enum MapPaletteColors {
    static func unitColors(_ id: MapPaletteID?) -> [Color] {
        switch id {
        case nil: [Theme.teal, Theme.sky, Theme.gold, Theme.coral]
        case .dusk?: [Theme.dynamic(light: 0x6C5CE7, dark: 0x9A8CFF), Theme.dynamic(light: 0x2D8CBF, dark: 0x62B7E6), Theme.dynamic(light: 0xC2569B, dark: 0xE57FBF), Theme.dynamic(light: 0x7A8AA6, dark: 0xA9B7D0)]
        case .meadow?: [Theme.dynamic(light: 0x3E8E41, dark: 0x6CC070), Theme.dynamic(light: 0x8DAA2B, dark: 0xB7D357), Theme.dynamic(light: 0x1F8F7A, dark: 0x45C2A8), Theme.dynamic(light: 0xB5832A, dark: 0xE0AE55)]
        case .ember?: [Theme.dynamic(light: 0xD1492E, dark: 0xF2705A), Theme.dynamic(light: 0xD98A1F, dark: 0xF5B04A), Theme.dynamic(light: 0xA83A5C, dark: 0xD66485), Theme.dynamic(light: 0x8A5A44, dark: 0xBC8A70)]
        }
    }
}
