import SwiftUI

struct ProfileView: View {
    @Environment(AppModel.self) private var model
    @State private var openArtifact: Artifact?
    @State private var confirmReset = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(spacing: 14) {
                    AtlasView(mood: .proud, size: 70)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Field Book").font(.display(28, weight: .heavy)).foregroundStyle(Theme.ink)
                        Text("Everything you and Atlas have charted")
                            .font(.system(size: 14, weight: .medium, design: .rounded)).foregroundStyle(Theme.inkSoft)
                    }
                }
                .padding(.top, 8)

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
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
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 10) {
                    ForEach(Artifact.all) { a in
                        let owned = model.state.artifacts[a.id] != nil
                        Button { openArtifact = a } label: {
                            VStack(spacing: 6) {
                                Image(systemName: owned ? a.symbol : "questionmark")
                                    .font(.system(size: 22, weight: .bold))
                                    .foregroundStyle(owned ? Theme.gold : Theme.inkSoft.opacity(0.6))
                                    .frame(width: 56, height: 56)
                                    .background(Circle().fill(owned ? Theme.gold.opacity(0.15) : Theme.fog.opacity(0.6)))
                                    .overlay(Circle().stroke(owned ? Theme.gold : Theme.line, lineWidth: 2))
                                Text(owned ? a.name : "???")
                                    .font(.system(size: 10, weight: .bold, design: .rounded))
                                    .foregroundStyle(owned ? Theme.ink : Theme.inkSoft)
                                    .lineLimit(2).multilineTextAlignment(.center)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }

                Button("Reset all progress", role: .destructive) { confirmReset = true }
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .padding(.top, 20)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 40)
            .frame(maxWidth: 620)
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
        Text(text.uppercased())
            .font(.system(size: 13, weight: .black, design: .rounded)).tracking(1.2)
            .foregroundStyle(Theme.inkSoft)
            .padding(.top, 8)
    }
}

struct StatCard: View {
    let symbol: String
    let color: Color
    let value: String
    let label: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol).font(.system(size: 20, weight: .bold)).foregroundStyle(color)
            VStack(alignment: .leading, spacing: 1) {
                Text(value).font(.display(20, weight: .heavy)).foregroundStyle(Theme.ink)
                Text(label).font(.system(size: 12, weight: .semibold, design: .rounded)).foregroundStyle(Theme.inkSoft)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.surface)
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Theme.line, lineWidth: 1.5)))
    }
}

struct RankRow: View {
    @Environment(AppModel.self) private var model
    let territory: Territory

    var body: some View {
        let rank = model.rank(territory)
        let score = model.rankScore(territory)
        Panel(padding: 14) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Image(systemName: rank.symbol).foregroundStyle(Theme.teal)
                    Text(territory.name).font(.display(16)).foregroundStyle(Theme.ink)
                    Spacer()
                    Text(rank.title).font(.display(15, weight: .heavy)).foregroundStyle(Theme.teal)
                }
                HStack(spacing: 4) {
                    ForEach(Rank.allCases, id: \.rawValue) { r in
                        Capsule()
                            .fill(score >= r.threshold && (r != .recruit || score > 0) ? Theme.teal : Theme.line)
                            .frame(height: 8)
                    }
                }
                if let next = rank.next {
                    Text("Next: \(next.title). Chart more regions and keep them from fading.")
                        .font(.system(size: 12, weight: .medium, design: .rounded)).foregroundStyle(Theme.inkSoft)
                }
            }
        }
    }
}

/// Five weeks of daily XP, GitHub style.
struct ActivityGrid: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let days: [Date] = (0..<35).reversed().compactMap { Calendar.current.date(byAdding: .day, value: -$0, to: .now) }
        let maxXP = max(1, days.map { model.state.xpByDay[DayKey.key($0)] ?? 0 }.max() ?? 1)
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 7), spacing: 6) {
            ForEach(days, id: \.self) { d in
                let xp = model.state.xpByDay[DayKey.key(d)] ?? 0
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(xp == 0 ? Theme.line : Theme.gold.opacity(0.3 + 0.7 * Double(xp) / Double(maxXP)))
                    .aspectRatio(1, contentMode: .fit)
                    .overlay {
                        if Calendar.current.isDateInToday(d) {
                            RoundedRectangle(cornerRadius: 5, style: .continuous).stroke(Theme.ink, lineWidth: 1.5)
                        }
                    }
                    .accessibilityLabel("\(DayKey.key(d)): \(xp) XP")
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.surface))
    }
}

struct ArtifactSheet: View {
    let artifact: Artifact
    let owned: Bool

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: owned ? artifact.symbol : "questionmark")
                .font(.system(size: 40, weight: .bold))
                .foregroundStyle(owned ? Theme.gold : Theme.inkSoft)
                .frame(width: 96, height: 96)
                .background(Circle().fill(owned ? Theme.gold.opacity(0.15) : Theme.fog))
            Text(owned ? artifact.name : "Undiscovered").font(.display(22, weight: .heavy)).foregroundStyle(Theme.ink)
            Text(artifact.howEarned.uppercased())
                .font(.system(size: 12, weight: .black, design: .rounded)).tracking(1).foregroundStyle(Theme.goldDeep)
            if owned {
                Text(artifact.lore).font(.story(17)).foregroundStyle(Theme.inkSoft).multilineTextAlignment(.center)
            }
            Spacer()
        }
        .padding(28)
        .frame(maxWidth: .infinity)
        .background(Theme.background.ignoresSafeArea())
    }
}

/// A topic Atlas thinks Buck would care about. Accepting queues it for lesson production.
struct DiscoveryCard: View {
    @Environment(AppModel.self) private var model
    let topic: DiscoveryTopic

    var body: some View {
        Panel(padding: 14) {
            VStack(alignment: .leading, spacing: 8) {
                Text(topic.interest.uppercased())
                    .font(.system(size: 11, weight: .black, design: .rounded)).tracking(1)
                    .foregroundStyle(Theme.goldDeep)
                Text(topic.title).font(.display(17)).foregroundStyle(Theme.ink)
                Text(topic.hook).font(.story(15)).foregroundStyle(Theme.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 10) {
                    Button("Add to my map") { withAnimation { model.accept(topic) } }
                        .buttonStyle(ChunkyButtonStyle(fill: Theme.teal, shadow: Theme.tealDeep))
                    Button("Not now") { withAnimation { model.dismiss(topic) } }
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.inkSoft)
                        .frame(maxWidth: 110)
                }
                .padding(.top, 4)
            }
        }
    }
}
