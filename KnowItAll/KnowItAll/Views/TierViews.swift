import SwiftUI

extension Theme {
    static let bronze = dynamic(light: 0xB06A2C, dark: 0xD08A4A)
    static let silver = dynamic(light: 0x8E99A8, dark: 0xC3CBD6)
    static let platinum = dynamic(light: 0x4FA3B5, dark: 0x9ADBE8)
    /// Dark ink for icons on the metal colors.
    static let onMetal = dynamic(light: 0x1E2A3B, dark: 0x14100A)
}

extension Tier {
    var color: Color {
        switch self {
        case .bronze: Theme.bronze
        case .silver: Theme.silver
        case .gold: Theme.gold
        case .platinum: Theme.platinum
        }
    }

    var ink: Color { self == .bronze ? Color.white : Theme.onMetal }

    var symbol: String {
        switch self {
        case .platinum: "diamond.fill"
        default: "medal.fill"
        }
    }
}

/// One badge. Earned badges are the metal color, locked ones are a quiet outline.
struct TierMedal: View {
    let tier: Tier
    let earned: Bool
    var size: CGFloat = 34

    var body: some View {
        ZStack {
            Circle().fill(earned ? tier.color : Theme.line.opacity(0.55))
            if earned && tier == .platinum {
                Circle().strokeBorder(Color.white.opacity(0.7), lineWidth: 2).padding(3)
            }
            Image(systemName: earned ? tier.symbol : "lock.fill")
                .font(.system(size: size * 0.44, weight: .bold))
                .foregroundStyle(earned ? tier.ink : Theme.inkSoft.opacity(0.75))
        }
        .frame(width: size, height: size)
        .shadow(color: earned ? tier.color.opacity(0.35) : .clear, radius: 4, y: 2)
        .accessibilityHidden(true)
    }
}

/// The four badges for a territory with a one line caption. Hidden for territories without tiers.
struct TierStrip: View {
    @Environment(AppModel.self) private var model
    let territory: Territory

    var body: some View {
        if let status = model.tierStatus(territory) {
            HStack(spacing: Space.s) {
                ForEach(Tier.allCases, id: \.rawValue) { t in
                    TierMedal(tier: t, earned: status.earned.contains(t))
                }
                Text(status.caption)
                    .font(Typo.caption)
                    .foregroundStyle(Theme.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, Space.xs)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityText(status))
        }
    }

    private func accessibilityText(_ s: TierStatus) -> String {
        let earned = Tier.allCases.filter { s.earned.contains($0) }.map { "\($0.title) \($0.course)" }
        let have = earned.isEmpty ? "No tier badges yet" : "Earned: " + earned.joined(separator: ", ")
        return "\(territory.name) tiers. \(have). \(s.caption)"
    }
}
