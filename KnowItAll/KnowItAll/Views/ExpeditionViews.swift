import SwiftUI

private func shortDate(_ key: String) -> String {
    DayKey.date(key)?.formatted(.dateTime.month(.abbreviated).day()) ?? key
}

/// The weekly expedition on the path: pick a target, then watch it fill. Hidden until seven active days.
struct ExpeditionCard: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        switch model.expeditionPhase {
        case .locked:
            EmptyView()
        case .chooseTarget:
            VStack(alignment: .leading, spacing: Space.m) {
                Text("Weekly expedition").eyebrow(Theme.tealText)
                Text("Pick your target for the next seven days").font(Typo.headline).foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text("How many sessions will you finish? A private goal. No leaderboard, and a quiet week costs nothing.")
                    .font(Typo.footnote).foregroundStyle(Theme.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
                AdaptiveStack(spacing: Space.s) {
                    ForEach(ExpeditionRules.targets, id: \.self) { n in
                        Button { model.startExpedition(target: n) } label: { Text("\(n)") }
                            .buttonStyle(ChunkyButtonStyle.teal)
                            .accessibilityLabel("\(n) sessions")
                            .accessibilityHint("Starts a seven day expedition with a target of \(n) sessions")
                    }
                }
            }
            .padding(Space.l)
            .frame(maxWidth: .infinity, alignment: .leading)
            .cardSurface(radius: Radius.panel, border: Theme.teal.opacity(0.5), lineWidth: Stroke.regular)
        case .running(let daysLeft):
            if let e = model.state.expedition {
                let shown = min(e.sessions, e.target)
                VStack(alignment: .leading, spacing: Space.s) {
                    Text("Weekly expedition").eyebrow(Theme.tealText)
                    Text(e.stampedOn == nil ? "\(shown) of \(e.target) sessions" : "Stamp earned")
                        .font(Typo.headline).foregroundStyle(Theme.ink)
                    HStack(spacing: Space.xs) {
                        ForEach(0..<e.target, id: \.self) { i in
                            Circle().fill(i < shown ? Theme.gold : Theme.line).frame(width: 12, height: 12)
                        }
                    }
                    .accessibilityHidden(true)
                    Text(e.stampedOn == nil
                         ? (daysLeft <= 1 ? "Last day of the window" : "\(daysLeft) days left")
                         : "Earned \(shortDate(e.stampedOn ?? "")). More sessions are a bonus, then pick the next target.")
                        .font(Typo.footnote).foregroundStyle(Theme.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(Space.l)
                .frame(maxWidth: .infinity, alignment: .leading)
                .cardSurface(radius: Radius.panel)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Weekly expedition, \(shown) of \(e.target) sessions, \(daysLeft) days left")
            }
        }
    }
}

/// Every stamp earned, newest first. Stamps are never removed.
struct ExpeditionStampRow: View {
    let stamp: ExpeditionStamp

    var body: some View {
        HStack(spacing: Space.m) {
            IconBadge(symbol: "seal.fill", fill: Theme.gold, foreground: Theme.onGold, size: 40)
            VStack(alignment: .leading, spacing: Space.xxs) {
                Text("\(shortDate(stamp.start)) to \(shortDate(stamp.earnedOn))").font(Typo.headline).foregroundStyle(Theme.ink)
                Text("\(stamp.target) sessions reached").font(Typo.footnote).foregroundStyle(Theme.inkSoft)
            }
            Spacer(minLength: 0)
        }
        .padding(Space.m)
        .cardSurface(radius: Radius.card)
        .accessibilityElement(children: .combine)
    }
}
