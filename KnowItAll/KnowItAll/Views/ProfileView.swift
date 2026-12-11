import SwiftUI

/// The Field Book: streak, stats, ranks, activity, Atlas's suggestions and the artifact shelf.
struct ProfileView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var openArtifact: Artifact?
    @State private var confirmReset = false
    @AppStorage(SoundPlayer.enabledKey) private var soundOn = true

    private var statColumns: [GridItem] {
        let count = typeSize.isAccessibilitySize ? 1 : 2
        return Array(repeating: GridItem(.flexible(), spacing: Space.m), count: count)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.l) {
                HStack(spacing: Space.l) {
                    AtlasView(mood: model.displayStreak > 0 ? .proud : .sleepy, size: 70)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: Space.xs) {
                        Text("Field Book").font(Typo.title).foregroundStyle(Theme.ink)
                            .accessibilityAddTraits(.isHeader)
                        Text("Everything you and Atlas have charted")
                            .font(Typo.footnote).foregroundStyle(Theme.inkSoft)
                    }
                }
                .padding(.top, Space.s)

                StreakCard()

                LazyVGrid(columns: statColumns, spacing: Space.m) {
                    StatCard(symbol: "star.fill", color: Theme.gold, ink: Theme.onGold, number: model.state.xp, label: "Total XP")
                    StatCard(symbol: "map.fill", color: Theme.teal, ink: Theme.onTeal, number: model.state.lessons.count, label: "Regions charted")
                    StatCard(symbol: "bolt.fill", color: Theme.coral, ink: Theme.onCoral, number: model.state.bestCombo, label: "Best combo")
                    StatCard(symbol: "scope", color: Theme.sky, ink: Theme.onSky, number: accuracy, suffix: "%", label: "Accuracy")
                }

                SectionTitle("Ranks")
                ForEach(model.territories) { t in
                    RankRow(territory: t)
                }

                if !model.state.expeditionStamps.isEmpty {
                    SectionTitle("Expedition stamps  \(model.state.expeditionStamps.count)")
                    ForEach(model.state.expeditionStamps.reversed(), id: \.start) { ExpeditionStampRow(stamp: $0) }
                }

                SectionTitle("Last 5 weeks")
                ActivityGrid()

                if !model.pendingTopics.isEmpty {
                    SectionTitle("Atlas suggests")
                    ForEach(model.pendingTopics.prefix(3)) { t in
                        DiscoveryCard(topic: t)
                    }
                }

                SectionTitle("Artifact shelf  \(model.state.artifacts.count)/\(Artifact.all.count)")
                ArtifactShelf(open: { openArtifact = $0 })

                SectionTitle("Settings")
                Toggle(isOn: $soundOn) {
                    Label("Sounds", systemImage: soundOn ? "speaker.wave.2.fill" : "speaker.slash.fill")
                        .font(Typo.headline)
                        .foregroundStyle(Theme.ink)
                }
                .tint(Theme.teal)
                .frame(minHeight: Hit.min)
                .padding(.horizontal, Space.l)
                .padding(.vertical, Space.xs)
                .cardSurface()
                .onChange(of: soundOn) { _, on in
                    if on { SoundPlayer.shared.play(.correct) }
                }
                .accessibilityHint("Plays sounds for answers and rewards. Follows the silent switch.")

                SyncSettingsView()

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
        .statusBarScrim()
        .sensoryFeedback(Haptic.tap, trigger: openArtifact?.id) { _, new in new != nil }
        .soundEffect(trigger: openArtifact?.id) { _, new in new != nil ? .tap : nil }
        .sheet(item: $openArtifact) { a in
            ArtifactSheet(artifact: a, earned: model.state.artifacts[a.id])
                .presentationDetents([.medium, .large])
                .typeCap()
        }
        .confirmationDialog("Reset everything?", isPresented: $confirmReset, titleVisibility: .visible) {
            Button("Reset", role: .destructive) { model.resetAll() }
        } message: {
            Text("XP, streaks, map and artifacts all go back to zero.")
        }
        .sensoryFeedback(Haptic.warning, trigger: confirmReset) { _, new in new }
        .typeCap()
    }

    private var accuracy: Int? {
        guard model.state.answered > 0 else { return nil }
        return Int((Double(model.state.answeredCorrect) / Double(model.state.answered) * 100).rounded())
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

/// A number that rolls up from zero the first time it appears, then rolls to each new value.
/// Under Reduce Motion it just shows the number.
struct CountUpText: View {
    let value: Int
    var suffix: String = ""
    var font: Font = Typo.stat
    var color: Color = Theme.ink
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown: Int = 0

    var body: some View {
        Text("\(shown)\(suffix)")
            .font(font)
            .foregroundStyle(color)
            .contentTransition(.numericText(value: Double(shown)))
            .onAppear { roll(to: value, delay: 0.15) }
            .onChange(of: value) { _, new in roll(to: new, delay: 0) }
            .accessibilityLabel("\(value)\(suffix)")
    }

    private func roll(to target: Int, delay: Double) {
        guard !reduceMotion else { shown = target; return }
        withAnimation(.easeOut(duration: 0.8).delay(delay)) { shown = target }
    }
}

/// The hero stat: current streak, longest streak and the shield rack.
struct StreakCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var flicker = false

    var body: some View {
        let streak = model.displayStreak
        let lit = streak > 0
        AdaptiveStack(spacing: Space.l) {
            Image(systemName: "flame.fill")
                .font(Typo.iconL)
                .foregroundStyle(lit ? Theme.onCoral : Theme.inkSoft)
                .scaleEffect(flicker ? 1.06 : 0.96, anchor: .bottom)
                .frame(width: 60, height: 60)
                .background(
                    Circle().fill(lit ? Theme.coral : Theme.locked)
                        .ledge(lit ? Theme.coralDeep : Theme.line, depth: Depth.tile)
                )
                .overlay(alignment: .top) {
                    Ellipse().fill(Theme.gloss).frame(width: 30, height: 9).offset(y: 7)
                }
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Space.xxs) {
                CountUpText(value: streak, font: Typo.statHero, color: lit ? Theme.coralText : Theme.ink)
                Text("day streak")
                    .font(Typo.footnoteBold).foregroundStyle(Theme.inkSoft)
                Text("Longest: \(model.state.longestStreak)")
                    .font(Typo.caption).foregroundStyle(Theme.inkSoft)
            }
            Spacer(minLength: Space.s)
            VStack(alignment: .leading, spacing: Space.xs) {
                HStack(spacing: Space.xs) {
                    ForEach(0..<ProgressState.maxShields, id: \.self) { i in
                        let has = i < model.state.shields
                        Image(systemName: has ? "shield.lefthalf.filled" : "shield")
                            .font(Typo.iconM)
                            .foregroundStyle(has ? Theme.skyText : Theme.inkSoft.opacity(0.5))
                    }
                }
                Text("Shields").font(Typo.caption).foregroundStyle(Theme.inkSoft)
            }
            .accessibilityHidden(true)
        }
        .padding(Space.l)
        .cardSurface(radius: Radius.panel, fill: lit ? Theme.coralWash.opacity(0.6) : Theme.surface,
                     border: lit ? Theme.coral.opacity(0.4) : Theme.line, lineWidth: Stroke.regular)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Day streak")
        .accessibilityValue("\(streak) days. Longest \(model.state.longestStreak). \(model.state.shields) of \(ProgressState.maxShields) shields banked.")
        .onAppear {
            guard lit, !reduceMotion else { return }
            withAnimation(Motion.idleLoop) { flicker = true }
        }
    }
}

struct StatCard: View {
    let symbol: String
    let color: Color
    var ink: Color = Theme.onTeal
    /// Nil shows a dash (no data yet).
    let number: Int?
    var suffix: String = ""
    let label: String

    var body: some View {
        HStack(spacing: Space.m) {
            IconBadge(symbol: symbol, fill: color, foreground: ink, size: 40, font: Typo.iconS)
            VStack(alignment: .leading, spacing: Space.xxs) {
                if let number {
                    CountUpText(value: number, suffix: suffix)
                } else {
                    Text("-").font(Typo.stat).foregroundStyle(Theme.inkSoft)
                }
                Text(label).font(Typo.caption).foregroundStyle(Theme.inkSoft)
            }
            Spacer(minLength: 0)
        }
        .padding(Space.l)
        .cardSurface()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(number.map { "\($0)\(suffix)" } ?? "None yet")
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
                TierStrip(territory: territory)
                if let next = rank.next {
                    Text("Next: \(next.title). Chart more regions and keep them from fading.")
                        .font(Typo.caption).foregroundStyle(Theme.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Five weeks of daily XP, GitHub style. One VoiceOver summary instead of 35 cells.
struct ActivityGrid: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let days: [Date] = (0..<35).reversed().compactMap { Calendar.current.date(byAdding: .day, value: -$0, to: .now) }
        let xps = days.map { model.state.xpByDay[DayKey.key($0)] ?? 0 }
        let maxXP = max(1, xps.max() ?? 1)
        // Days stop growing at phone size, so on iPad and Mac the grid stays a compact block
        // centered in the card instead of 35 big empty tiles.
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(maximum: 40), spacing: Space.s), count: 7), spacing: Space.s) {
            ForEach(Array(days.enumerated()), id: \.element) { i, d in
                let xp = xps[i]
                RoundedRectangle(cornerRadius: Radius.hair, style: .continuous)
                    .fill(xp == 0 ? Theme.line : Theme.gold.opacity(0.3 + 0.7 * Double(xp) / Double(maxXP)))
                    .aspectRatio(1, contentMode: .fit)
                    .overlay {
                        if Calendar.current.isDateInToday(d) {
                            RoundedRectangle(cornerRadius: Radius.hair, style: .continuous).strokeBorder(Theme.ink, lineWidth: Stroke.hairline)
                        }
                    }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(Space.l)
        .background(RoundedRectangle(cornerRadius: Radius.card, style: .continuous).fill(Theme.surface))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Last 5 weeks")
        .accessibilityValue("\(xps.filter { $0 > 0 }.count) active days, \(xps.reduce(0, +)) XP. Today \(xps.last ?? 0) XP.")
    }
}

/// Artifacts on wooden shelves, four to a shelf (two at accessibility text sizes),
/// with the fragment chest progress on top.
struct ArtifactShelf: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    var open: (Artifact) -> Void

    private var perShelf: Int { typeSize.isAccessibilitySize ? 2 : 4 }

    private var shelves: [[Artifact]] {
        stride(from: 0, to: Artifact.all.count, by: perShelf).map {
            Array(Artifact.all[$0..<min($0 + perShelf, Artifact.all.count)])
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            ChestProgress(fragments: model.state.fragments)
            ForEach(Array(shelves.enumerated()), id: \.offset) { s, shelf in
                VStack(spacing: 0) {
                    HStack(alignment: .bottom, spacing: Space.s) {
                        ForEach(Array(shelf.enumerated()), id: \.element.id) { i, a in
                            ArtifactSlot(artifact: a, earned: model.state.artifacts[a.id], sheenDelay: Double(s * perShelf + i) * 0.22) {
                                open(a)
                            }
                            .frame(maxWidth: .infinity)
                        }
                        ForEach(0..<(perShelf - shelf.count), id: \.self) { _ in
                            Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
                        }
                    }
                    .padding(.horizontal, Space.s)
                    Plank()
                }
            }
        }
        .padding(Space.l)
        .cardSurface(radius: Radius.panel)
    }
}

/// The shelf board under each row of artifacts.
private struct Plank: View {
    var body: some View {
        RoundedRectangle(cornerRadius: Radius.hair, style: .continuous)
            .fill(LinearGradient(colors: [Theme.gold.opacity(0.55), Theme.goldDeep.opacity(0.7)], startPoint: .top, endPoint: .bottom))
            .frame(height: 10)
            .ledge(Theme.goldDeep.opacity(0.5), depth: Depth.tile)
            .padding(.top, Space.xs)
            .padding(.bottom, Space.xs)
            .accessibilityHidden(true)
    }
}

/// Fragments toward the next chest: three puzzle slots.
struct ChestProgress: View {
    let fragments: Int

    var body: some View {
        AdaptiveStack(spacing: Space.m) {
            Image(systemName: "shippingbox.fill")
                .font(Typo.iconM)
                .foregroundStyle(Theme.goldText)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Space.xxs) {
                Text("Next chest").font(Typo.footnoteBold).foregroundStyle(Theme.ink)
                Text("Heavy days earn fragments. Three open a chest.")
                    .font(Typo.caption).foregroundStyle(Theme.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: Space.s)
            HStack(spacing: Space.xs) {
                ForEach(0..<ProgressState.fragmentsPerArtifact, id: \.self) { i in
                    let has = i < fragments
                    Image(systemName: has ? "puzzlepiece.fill" : "puzzlepiece")
                        .font(Typo.iconS)
                        .foregroundStyle(has ? Theme.goldText : Theme.inkSoft.opacity(0.5))
                }
            }
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityValue("\(fragments) of \(ProgressState.fragmentsPerArtifact) fragments")
    }
}

/// One artifact on the shelf. Owned: a gold medallion with a light sweeping across it now and then.
/// Not yet found: a fogged, dashed outline with a question mark.
struct ArtifactSlot: View {
    let artifact: Artifact
    let earned: Date?
    var sheenDelay: Double = 0
    var action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sweep = false

    private var owned: Bool { earned != nil }

    var body: some View {
        Button(action: action) {
            VStack(spacing: Space.xs) {
                medallion
                Text(owned ? artifact.name : "???")
                    .font(Typo.micro)
                    .foregroundStyle(owned ? Theme.ink : Theme.inkSoft)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(minWidth: Hit.min, minHeight: Hit.min)
            .contentShape(Rectangle())
        }
        .buttonStyle(ShelfPressStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(owned ? artifact.name : "Undiscovered artifact")
        .accessibilityHint(owned ? "Shows its story" : artifact.howEarned)
        .accessibilityAddTraits(.isButton)
        .onAppear {
            guard owned, !reduceMotion else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + sheenDelay) {
                withAnimation(Motion.sheenLoop) { sweep = true }
            }
        }
    }

    @ViewBuilder
    private var medallion: some View {
        if owned {
            Image(systemName: artifact.symbol)
                .font(Typo.iconM)
                .foregroundStyle(Theme.onGold)
                .frame(width: 56, height: 56)
                .background(
                    Circle().fill(Theme.gold)
                        .overlay(Circle().strokeBorder(Theme.goldDeep, lineWidth: Stroke.regular))
                        .ledge(Theme.goldDeep, depth: Depth.tile)
                )
                .overlay {
                    // The sheen: a soft diagonal band crossing the face, clipped to the coin.
                    ZStack {
                        LinearGradient(colors: [.clear, Theme.gloss, Color.white.opacity(0.45), Theme.gloss, .clear],
                                       startPoint: .leading, endPoint: .trailing)
                            .frame(width: 24, height: 80)
                            .rotationEffect(.degrees(20))
                            .offset(x: sweep ? 52 : -52)
                    }
                    .frame(width: 56, height: 56)
                    .clipShape(Circle())
                    .allowsHitTesting(false)
                }
                .overlay(alignment: .top) {
                    Ellipse().fill(Theme.gloss).frame(width: 28, height: 8).offset(y: 6)
                }
        } else {
            Image(systemName: "questionmark")
                .font(Typo.iconS)
                .foregroundStyle(Theme.inkSoft.opacity(0.7))
                .frame(width: 56, height: 56)
                .background(Circle().fill(Theme.fog.opacity(0.6)))
                .overlay(Circle().strokeBorder(Theme.line, style: StrokeStyle(lineWidth: Stroke.regular, dash: [4, 4])))
        }
    }
}

/// Artifacts dip slightly when pressed, like lifting them off the shelf.
private struct ShelfPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .motion(Motion.press, value: configuration.isPressed)
    }
}

struct ArtifactSheet: View {
    let artifact: Artifact
    let earned: Date?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var landed = false

    private var owned: Bool { earned != nil }

    var body: some View {
        ScrollView {
            VStack(spacing: Space.l) {
                ZStack {
                    if owned {
                        Sunburst(color: Theme.gold)
                            .frame(width: 200, height: 200)
                    }
                    Image(systemName: owned ? artifact.symbol : "questionmark")
                        .font(Typo.iconXL)
                        .foregroundStyle(owned ? Theme.onGold : Theme.inkSoft)
                        .frame(width: 96, height: 96)
                        .background(
                            Circle().fill(owned ? Theme.gold : Theme.fog)
                                .overlay(Circle().strokeBorder(owned ? Theme.goldDeep : Theme.line, lineWidth: Stroke.bold))
                                .ledge(owned ? Theme.goldDeep : Theme.line, depth: Depth.button)
                        )
                        .overlay(alignment: .top) {
                            if owned { Ellipse().fill(Theme.gloss).frame(width: 48, height: 14).offset(y: 10) }
                        }
                        .scaleEffect(landed || reduceMotion ? 1 : 0.7)
                }
                .frame(height: 150)
                .accessibilityHidden(true)
                Text(owned ? artifact.name : "Undiscovered").font(Typo.title2).foregroundStyle(Theme.ink)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                Text(artifact.howEarned).eyebrow(Theme.goldText)
                    .multilineTextAlignment(.center)
                if let earned {
                    Text("Found \(earned.formatted(date: .abbreviated, time: .omitted))")
                        .font(Typo.caption).foregroundStyle(Theme.inkSoft)
                    Text(artifact.lore).font(Typo.story).foregroundStyle(Theme.inkSoft)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(Space.xxl)
            .frame(maxWidth: .infinity)
        }
        .background(Theme.background.ignoresSafeArea())
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(Motion.celebrate.delay(0.1)) { landed = true }
        }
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
                AdaptiveStack(spacing: Space.m) {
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
