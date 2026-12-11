import SwiftUI

/// Ink balance pill. Tapping it opens the shop.
struct InkPill: View {
    @Environment(AppModel.self) private var model
    @State private var showShop = false

    var body: some View {
        Button { showShop = true } label: {
            StatPill(symbol: "drop.fill", value: "\(model.state.ink)", color: Theme.skyText, label: "Ink")
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Ink, \(model.state.ink) of \(InkRules.cap)")
        .accessibilityHint("Opens the ink shop")
        .sheet(isPresented: $showShop) { InkShopSheet() }
    }
}

/// Today's optional quest. The payout is shown before play, as the plan requires.
struct QuestCard: View {
    let quest: DailyQuest
    var onStart: () -> Void

    var body: some View {
        Button(action: onStart) {
            HStack(spacing: Space.m) {
                IconBadge(symbol: quest.done ? "checkmark" : "scroll.fill",
                          fill: quest.done ? Theme.teal : Theme.gold,
                          foreground: quest.done ? Theme.onTeal : Theme.onGold, size: 48)
                VStack(alignment: .leading, spacing: Space.xxs) {
                    Text("Today's quest").eyebrow(Theme.goldText)
                    Text(quest.kind.title).font(Typo.headline).foregroundStyle(Theme.ink)
                    Text(quest.done ? "Done. +\(InkRules.questBonus) ink earned" : "Optional. Pays +\(InkRules.questBonus) ink")
                        .font(Typo.footnote).foregroundStyle(Theme.inkSoft)
                }
                Spacer(minLength: 0)
                if !quest.done { Image(systemName: "chevron.right").font(Typo.iconS).foregroundStyle(Theme.goldText) }
            }
            .padding(Space.l)
        }
        .buttonStyle(PressableCardStyle(border: Theme.gold.opacity(0.6), ledge: Theme.goldDeep.opacity(0.4)))
        .disabled(quest.done)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Today's quest, \(quest.kind.title), \(quest.done ? "done" : "pays 1 ink")")
        .accessibilityAddTraits(.isButton)
    }
}

/// Spend ink on an optional peek. A preview shows a locked region's title. It never opens the region.
struct InkShopSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    private var candidates: [(territory: Territory, lesson: Lesson, number: Int)] {
        var out: [(Territory, Lesson, Int)] = []
        for t in model.territories where Tier.applies(to: t.id) || t.id == "discovery" {
            let lessons = t.allLessons
            for (i, l) in lessons.enumerated()
            where model.nodeState(l, in: t) == .locked && !model.state.previewedLessons.contains(l.id) {
                out.append((t, l, i + 1))
                break  // one peek per territory, the next locked region
            }
        }
        return out
    }

    var body: some View {
        ScrollView {
        VStack(alignment: .leading, spacing: Space.l) {
            HStack {
                Text("Ink shop").font(Typo.headline).foregroundStyle(Theme.ink)
                Spacer()
                Button("Done") { dismiss() }.buttonStyle(QuietButtonStyle())
            }
            Text("You have \(model.state.ink) ink. The wallet holds \(InkRules.cap). Ink pays for peeks only. It never opens a lesson early.")
                .font(Typo.footnote).foregroundStyle(Theme.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
            Text("Preview a locked region, \(InkRules.previewCost) ink").eyebrow()
            if candidates.isEmpty {
                Text("Nothing left to preview right now.").font(Typo.footnote).foregroundStyle(Theme.inkSoft)
            }
            ForEach(candidates, id: \.lesson.id) { c in
                Button {
                    model.previewRegion(c.lesson)
                } label: {
                    HStack {
                        Image(systemName: c.territory.icon).foregroundStyle(Theme.tealText)
                        Text("Region \(c.number) in \(c.territory.name)").font(Typo.body).foregroundStyle(Theme.ink)
                        Spacer()
                        Text("\(InkRules.previewCost) ink").font(Typo.footnoteBold).foregroundStyle(Theme.skyText)
                    }
                    .padding(Space.m)
                }
                .buttonStyle(PressableCardStyle(radius: Radius.card))
                .disabled(model.state.ink < InkRules.previewCost)
                .accessibilityHint("Shows this region's title on the path")
            }
            Text("Map palette, \(MapPaletteRules.cost) ink each, yours for good").eyebrow()
            Text("A palette only recolors the map. Switching between palettes you own is free.")
                .font(Typo.footnote).foregroundStyle(Theme.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
            paletteRow(nil)
            ForEach(MapPaletteID.allCases, id: \.self) { paletteRow($0) }
        }
        .padding(Space.page)
        }
        .presentationDetents([.medium, .large])
    }

    @ViewBuilder
    private func paletteRow(_ id: MapPaletteID?) -> some View {
        let owned = id.map { model.state.unlockedPalettes.contains($0.rawValue) } ?? true
        let selected = model.activePalette == id
        Button {
            if let id, !owned { model.buyPalette(id) } else { model.selectPalette(id) }
        } label: {
            HStack(spacing: Space.s) {
                HStack(spacing: 3) {
                    ForEach(Array(MapPaletteColors.unitColors(id).enumerated()), id: \.offset) { _, c in
                        Circle().fill(c).frame(width: 14, height: 14)
                    }
                }
                .accessibilityHidden(true)
                Text(id?.title ?? "Classic").font(Typo.body).foregroundStyle(Theme.ink)
                Spacer()
                if selected {
                    Label("In use", systemImage: "checkmark").font(Typo.footnoteBold).foregroundStyle(Theme.tealText)
                } else if owned {
                    Text("Use").font(Typo.footnoteBold).foregroundStyle(Theme.skyText)
                } else {
                    Text("\(MapPaletteRules.cost) ink").font(Typo.footnoteBold).foregroundStyle(Theme.skyText)
                }
            }
            .padding(Space.m)
        }
        .buttonStyle(PressableCardStyle(radius: Radius.card))
        .disabled(!owned && model.state.ink < MapPaletteRules.cost)
        .accessibilityLabel("\(id?.title ?? "Classic") map palette, \(selected ? "in use" : owned ? "owned" : "\(MapPaletteRules.cost) ink")")
    }
}
