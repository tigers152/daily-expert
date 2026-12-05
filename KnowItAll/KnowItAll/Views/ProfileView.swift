import SwiftUI

struct ProfileView: View {
    @Environment(AppModel.self) private var model
    @State private var openArtifact: Artifact?
    @State private var confirmReset = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.l) {
                HStack(spacing: Space.l) {
                    AtlasView(mood: .proud, size: 70)
                    VStack(alignment: .leading, spacing: Space.xs) {
                        Text("Field Book").font(Typo.title).foregroundStyle(Theme.ink)
                            .accessibilityAddTraits(.isHeader)
                        Text("Everything you and Atlas have charted")
                            .font(Typo.footnote).foregroundStyle(Theme.inkSoft)
                    }
                }
                .padding(.top, Space.s)

                LazyVGrid(columns: [GridItem(.flexible(), spacing: Space.m), GridItem(.flexible(), spacing: Space.m)], spacing: Space.m) {
                    StatCard(symbol: "flame.fill", color: Theme.coral, value: "\(model.displayStreak)", label: "Day streak")
                    StatCard(symbol: "trophy.fill", color: Theme.gold, value: "\(model.state.longestStreak)", label: "Longest streak")
                    StatCard(symbol: "star.fill", color: Theme.gold, value: "\(model.state.xp)", label: "Total XP")
                    StatCard(symbol: "bolt.fill", color: Theme.coral, value: "\(model.state.bestCombo)", label: "Best combo")
                    StatCard(symbol: "scope", color: Theme.teal, value: accuracyText, label: "Accuracy")
                    StatCard(symbol: "shield.lefthalf.filled", color: Theme.sky, value: "\(model.state.shields)/\(ProgressState.maxShields)", label: "Shields banked")
                }

                SectionTitle("Ranks")
                ForEach(model.territories) { t in
                    RankRow(territory: t)
                }

                SectionTitle("Last 5 weeks")
                ActivityGrid()

                if !model.pendingTopics.isEmpty {
                    SectionTitle("Atlas suggests")
                    ForEach(model.pendingTopics.prefix(3)) { t in
                        DiscoveryCard(topic: t)
                    }
                }

                SectionTitle("Artifacts  \(model.state.artifacts.count)/\(Artifact.all.count)")
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Space.m), count: 4), spacing: Space.m) {
                    ForEach(Artifact.all) { a in
                        let owned = model.state.artifacts[a.id] != nil
                        Button { openArtifact = a } label: {
                            VStack(spacing: Space.s) {
                                Image(systemName: owned ? a.symbol : "questionmark")
                                    .font(Typo.iconM)
                                    .foregroundStyle(owned ? Theme.gold : Theme.inkSoft.opacity(0.6))
                                    .frame(width: 56, height: 56)
                                    .background(Circle().fill(owned ? Theme.goldWash : Theme.fog.opacity(0.6)))
                                    .overlay(Circle().strokeBorder(owned ? Theme.gold : Theme.line, lineWidth: Stroke.regular))
                                Text(owned ? a.name : "???")
                                    .font(Typo.micro)
                                    .foregroundStyle(owned ? Theme.ink : Theme.inkSoft)
                                    .lineLimit(2).multilineTextAlignment(.center)
                            }
                        }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(owned ? a.name : "Undiscovered artifact")
                        .accessibilityHint(owned ? "Shows its story" : a.howEarned)
                    }
                }

                Button("Reset all progress", role: .destructive) { confirmReset = true }
                    .font(Typo.footnoteBold)
                    .frame(minHeight: Hit.min)
                    .padding(.top, Space.xl)
            }
            .padding(.horizontal, Space.page)
            .padding(.bottom, Space.huge)
            .frame(maxWidth: Space.columnWide)
            .frame(maxWidth: .infinity)
        }
        .background(Theme.background.ignoresSafeArea())
        .sheet(item: $openArtifact) { a in
            ArtifactSheet(artifact: a, owned: model.state.artifacts[a.id] != nil)
                .presentationDetents([.medium])
        }
        .confirmationDialog("Reset everything?", isPresented: $confirmReset, titleVisibility: .visible) {
            Button("Reset", role: .destructive) { model.resetAll() }
        } message: {
            Text("XP, streaks, map and artifacts all go back to zero.")
        }
        .sensoryFeedback(Haptic.warning, trigger: confirmReset) { _, new in new }
    }

    private var accuracyText: String {
        guard model.state.answered > 0 else { return "-" }
        return "\(Int((Double(model.state.answeredCorrect) / Double(model.state.answered) * 100).rounded()))%"
    }
}

struct SectionTitle: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text)
            .eyebrow()
            .padding(.top, Space.s)
            .accessibilityAddTraits(.isHeader)
    }
}

struct StatCard: View {
    let symbol: String
    let color: Color
    let value: String
    let label: String

    var body: some View {
        HStack(spacing: Space.m) {
            Image(systemName: symbol).font(Typo.iconM).foregroundStyle(color)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Space.xxs) {
                Text(value).font(Typo.stat).foregroundStyle(Theme.ink)
                Text(label).font(Typo.caption).foregroundStyle(Theme.inkSoft)
            }
            Spacer(minLength: 0)
        }
        .padding(Space.l)
        .cardSurface()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(value)
    }
}

struct RankRow: View {
    @Environment(AppModel.self) private var model
    let territory: Territory

    var body: some View {
        let rank = model.rank(territory)
        let score = model.rankScore(territory)
        Panel(padding: Space.l) {
            VStack(alignment: .leading, spacing: Space.m) {
                HStack {
                    Image(systemName: rank.symbol).foregroundStyle(Theme.tealText).accessibilityHidden(true)
                    Text(territory.name).font(Typo.headline).foregroundStyle(Theme.ink)
                    Spacer()
                    Text(rank.title).font(Typo.headline).foregroundStyle(Theme.tealText)
                }
                HStack(spacing: Space.xs) {
                    ForEach(Rank.allCases, id: \.rawValue) { r in
                        Capsule()
                            .fill(score >= r.threshold && (r != .recruit || score > 0) ? Theme.teal : Theme.line)
                            .frame(height: 8)
                    }
                }
                .accessibilityHidden(true)
                if let next = rank.next {
                    Text("Next: \(next.title). Chart more regions and keep them from fading.")
                        .font(Typo.caption).foregroundStyle(Theme.inkSoft)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Five weeks of daily XP, GitHub style.
struct ActivityGrid: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let days: [Date] = (0..<35).reversed().compactMap { Calendar.current.date(byAdding: .day, value: -$0, to: .now) }
        let maxXP = max(1, days.map { model.state.xpByDay[DayKey.key($0)] ?? 0 }.max() ?? 1)
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Space.s), count: 7), spacing: Space.s) {
            ForEach(days, id: \.self) { d in
                let xp = model.state.xpByDay[DayKey.key(d)] ?? 0
                RoundedRectangle(cornerRadius: Radius.hair, style: .continuous)
                    .fill(xp == 0 ? Theme.line : Theme.gold.opacity(0.3 + 0.7 * Double(xp) / Double(maxXP)))
                    .aspectRatio(1, contentMode: .fit)
                    .overlay {
                        if Calendar.current.isDateInToday(d) {
                            RoundedRectangle(cornerRadius: Radius.hair, style: .continuous).strokeBorder(Theme.ink, lineWidth: Stroke.hairline)
                        }
                    }
                    .accessibilityLabel("\(d.formatted(date: .abbreviated, time: .omitted)): \(xp) XP")
            }
        }
        .padding(Space.l)
        .background(RoundedRectangle(cornerRadius: Radius.card, style: .continuous).fill(Theme.surface))
    }
}

struct ArtifactSheet: View {
    let artifact: Artifact
    let owned: Bool

    var body: some View {
        VStack(spacing: Space.l) {
            Image(systemName: owned ? artifact.symbol : "questionmark")
                .font(Typo.iconXL)
                .foregroundStyle(owned ? Theme.gold : Theme.inkSoft)
                .frame(width: 96, height: 96)
                .background(Circle().fill(owned ? Theme.goldWash : Theme.fog))
                .accessibilityHidden(true)
            Text(owned ? artifact.name : "Undiscovered").font(Typo.title2).foregroundStyle(Theme.ink)
            Text(artifact.howEarned).eyebrow(Theme.goldText)
            if owned {
                Text(artifact.lore).font(Typo.story).foregroundStyle(Theme.inkSoft).multilineTextAlignment(.center)
            }
            Spacer()
        }
        .padding(Space.xxl)
        .frame(maxWidth: .infinity)
        .background(Theme.background.ignoresSafeArea())
    }
}

/// A topic Atlas thinks Buck would care about. Accepting queues it for lesson production.
struct DiscoveryCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let topic: DiscoveryTopic

    var body: some View {
        Panel(padding: Space.l) {
            VStack(alignment: .leading, spacing: Space.s) {
                Text(topic.interest).eyebrow(Theme.goldText)
                Text(topic.title).font(Typo.headline).foregroundStyle(Theme.ink)
                Text(topic.hook).font(Typo.storySmall).foregroundStyle(Theme.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: Space.m) {
                    Button("Add to my map") { withMotion(Motion.snappy, reduce: reduceMotion) { model.accept(topic) } }
                        .buttonStyle(ChunkyButtonStyle.teal)
                    Button("Not now") { withMotion(Motion.snappy, reduce: reduceMotion) { model.dismiss(topic) } }
                        .buttonStyle(QuietButtonStyle())
                }
                .padding(.top, Space.xs)
            }
        }
    }
}
