import SwiftUI

/// The payoff screen. Rewards land one at a time so each one registers.
struct ResultsView: View {
    let lesson: Lesson
    let outcome: LessonOutcome
    var onDone: () -> Void

    @State private var shownXP = 0
    @State private var stage = 0
    @State private var celebrate = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView {
            VStack(spacing: Space.xxl) {
                ZStack {
                    ConfettiBurst(trigger: celebrate)
                    VStack(spacing: Space.s) {
                        Text(outcome.accuracy >= 0.999 ? "Flawless" : "Region charted")
                            .font(Typo.hero)
                            .foregroundStyle(Theme.goldText)
                            .accessibilityAddTraits(.isHeader)
                        Text(lesson.title)
                            .font(Typo.headline)
                            .foregroundStyle(Theme.inkSoft)
                    }
                    .padding(.top, Space.xxxl)
                }

                HStack(spacing: Space.m) {
                    ResultTile(title: "XP", value: "\(shownXP)", symbol: "star.fill", color: Theme.gold, ink: Theme.onGold)
                    ResultTile(title: "Accuracy", value: "\(Int((outcome.accuracy * 100).rounded()))%", symbol: "scope", color: Theme.teal, ink: Theme.onTeal)
                    ResultTile(title: "Best combo", value: "\(outcome.bestCombo)", symbol: "flame.fill", color: Theme.coral, ink: Theme.onCoral)
                }
                .opacity(stage >= 1 ? 1 : 0)
                .offset(y: stage >= 1 || reduceMotion ? 0 : 20)

                if stage >= 2 {
                    VStack(spacing: Space.m) {
                        if outcome.streakIncreased {
                            RewardRow(symbol: "flame.fill", color: Theme.coral, ink: Theme.onCoral,
                                      title: "\(outcome.streak)-day streak",
                                      detail: outcome.streak == 1 ? "Day one. Every map starts with one line." : "Goal hit. Streak extended.")
                        }
                        if outcome.shieldsUsed > 0 {
                            RewardRow(symbol: "shield.slash", color: Theme.sky, ink: Theme.onSky,
                                      title: "Shield used",
                                      detail: "Your streak survived the missed day\(outcome.shieldsUsed == 1 ? "" : "s").")
                        }
                        if outcome.shieldEarned {
                            RewardRow(symbol: "shield.lefthalf.filled", color: Theme.sky, ink: Theme.onSky,
                                      title: "Streak shield earned",
                                      detail: "Heavy day bonus. It covers a day you miss.")
                        } else if outcome.shieldsCapped {
                            RewardRow(symbol: "shield.lefthalf.filled", color: Theme.locked, ink: Theme.inkSoft,
                                      title: "Shield rack full",
                                      detail: "You're holding the maximum, so no new shield today.")
                        }
                        if outcome.fragmentEarned && outcome.newArtifacts.allSatisfy({ if case .chest = $0.trigger { return false }; return true }) {
                            RewardRow(symbol: "puzzlepiece.fill", color: Theme.gold, ink: Theme.onGold,
                                      title: "Artifact fragment",
                                      detail: "\(outcome.fragments) of \(ProgressState.fragmentsPerArtifact). The next one closer opens a chest.")
                        }
                        if let preview = outcome.heavyPreview {
                            RewardRow(symbol: "sparkles", color: Theme.gold, ink: Theme.onGold,
                                      title: "One more for a heavy day",
                                      detail: preview)
                        }
                        if let scouted = outcome.scoutedLesson {
                            RewardRow(symbol: "binoculars.fill", color: Theme.sky, ink: Theme.onSky,
                                      title: "Atlas scouted ahead",
                                      detail: "\(scouted.title) is now visible on your map and open early.")
                        }
                        if let rank = outcome.rankUp {
                            RewardRow(symbol: rank.symbol, color: Theme.teal, ink: Theme.onTeal,
                                      title: "Rank up: \(rank.title)",
                                      detail: "Your standing in this territory just went up.")
                        }
                        ForEach(outcome.newArtifacts) { a in
                            ArtifactReveal(artifact: a)
                        }
                    }
                    .transition(.motion(.move(edge: .bottom).combined(with: .opacity), reduce: reduceMotion))
                }

                if stage >= 3 {
                    AtlasBubble(line: outcome.atlas ?? AtlasLine(text: lesson.outro, mood: .proud))
                        .transition(.opacity)
                    if outcome.accuracy >= 0.8 {
                        Text(lesson.outro)
                            .font(Typo.storySmall).italic()
                            .foregroundStyle(Theme.inkSoft)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, Space.m)
                    }
                }

                Button("Continue", action: onDone)
                    .buttonStyle(ChunkyButtonStyle.gold)
                    .padding(.top, Space.s)
                    .opacity(stage >= 3 ? 1 : 0)
                    .disabled(stage < 3)
            }
            .padding(Space.xl)
            .frame(maxWidth: Space.column)
            .frame(maxWidth: .infinity)
        }
        .sensoryFeedback(Haptic.reward, trigger: celebrate)
        .sensoryFeedback(Haptic.reveal, trigger: stage)
        .task { await play() }
    }

    private func play() async {
        if reduceMotion {
            shownXP = outcome.xpEarned
            stage = 3
            return
        }
        celebrate += 1
        try? await Task.sleep(for: .milliseconds(350))
        withAnimation(Motion.gentle) { stage = 1 }
        // Count the XP up
        let steps = 20
        for i in 1...steps {
            try? await Task.sleep(for: .milliseconds(30))
            withAnimation(.linear(duration: 0.03)) { shownXP = outcome.xpEarned * i / steps }
        }
        try? await Task.sleep(for: .milliseconds(250))
        withAnimation(Motion.gentle) { stage = 2 }
        if !outcome.newArtifacts.isEmpty { celebrate += 1 }
        try? await Task.sleep(for: .milliseconds(450))
        withAnimation(.easeOut(duration: Motion.standard)) { stage = 3 }
    }
}

struct ResultTile: View {
    let title: String
    let value: String
    let symbol: String
    let color: Color
    var ink: Color = Theme.onTeal

    var body: some View {
        VStack(spacing: 0) {
            Text(title)
                .eyebrow(ink)
                .frame(maxWidth: .infinity)
                .padding(.vertical, Space.s)
                .background(color)
            HStack(spacing: Space.xs) {
                Image(systemName: symbol).foregroundStyle(color)
                Text(value).font(Typo.stat).foregroundStyle(Theme.ink).contentTransition(.numericText())
            }
            .padding(.vertical, Space.l)
        }
        .background(Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Radius.card, style: .continuous).strokeBorder(color, lineWidth: Stroke.regular))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(value)
    }
}

struct RewardRow: View {
    let symbol: String
    let color: Color
    var ink: Color = Theme.onTeal
    let title: String
    let detail: String

    var body: some View {
        HStack(spacing: Space.l) {
            IconBadge(symbol: symbol, fill: color, foreground: ink)
            VStack(alignment: .leading, spacing: Space.xxs) {
                Text(title).font(Typo.headline).foregroundStyle(Theme.ink)
                Text(detail).font(Typo.footnote).foregroundStyle(Theme.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(Space.m)
        .background(RoundedRectangle(cornerRadius: Radius.card, style: .continuous).fill(Theme.surface))
        .accessibilityElement(children: .combine)
    }
}

struct ArtifactReveal: View {
    let artifact: Artifact
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var flipped = false

    var body: some View {
        VStack(spacing: Space.m) {
            Text("Artifact found").eyebrow(Theme.goldText)
            Image(systemName: artifact.symbol)
                .font(Typo.iconL)
                .foregroundStyle(Theme.gold)
                .frame(width: 76, height: 76)
                .background(Circle().fill(Theme.goldWash).overlay(Circle().strokeBorder(Theme.gold, lineWidth: Stroke.regular)))
                .rotation3DEffect(.degrees(flipped || reduceMotion ? 0 : 180), axis: (x: 0, y: 1, z: 0))
                .scaleEffect(flipped || reduceMotion ? 1 : 0.6)
                .accessibilityHidden(true)
            Text(artifact.name).font(Typo.headline).foregroundStyle(Theme.ink)
            Text(artifact.lore)
                .font(Typo.storySmall).foregroundStyle(Theme.inkSoft)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Space.xl)
        .frame(maxWidth: .infinity)
        .cardSurface(radius: Radius.panel, border: Theme.gold, lineWidth: Stroke.regular)
        .accessibilityElement(children: .combine)
        .onAppear {
            guard !reduceMotion else { flipped = true; return }
            withAnimation(Motion.celebrate.delay(0.15)) { flipped = true }
        }
    }
}

/// Lightweight confetti using Canvas and TimelineView. Never runs under Reduce Motion.
struct ConfettiBurst: View {
    let trigger: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start: Date?

    private struct Piece {
        let angle: Double, speed: Double, spin: Double, color: Int, size: Double
    }

    private static let pieces: [Piece] = (0..<70).map { _ in
        Piece(angle: .random(in: -Double.pi...0), speed: .random(in: 180...420),
              spin: .random(in: -8...8), color: .random(in: 0..<4), size: .random(in: 6...11))
    }

    var body: some View {
        TimelineView(.animation(paused: start == nil)) { context in
            Canvas { ctx, size in
                guard let start else { return }
                let t = context.date.timeIntervalSince(start)
                guard t < 2.2 else { return }
                let colors: [Color] = [Theme.gold, Theme.teal, Theme.coral, Theme.sky]
                let origin = CGPoint(x: size.width / 2, y: size.height * 0.55)
                for p in Self.pieces {
                    let x = origin.x + cos(p.angle) * p.speed * t
                    let y = origin.y + sin(p.angle) * p.speed * t + 420 * t * t
                    var piece = ctx
                    piece.opacity = max(0, 1 - t / 2.2)
                    piece.translateBy(x: x, y: y)
                    piece.rotate(by: .radians(p.spin * t))
                    piece.fill(Path(CGRect(x: -p.size / 2, y: -p.size / 4, width: p.size, height: p.size / 2)),
                               with: .color(colors[p.color]))
                }
            }
        }
        .frame(height: 160)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: trigger) { _, _ in if !reduceMotion { start = .now } }
        .onAppear { if trigger > 0 && !reduceMotion { start = .now } }
    }
}
