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
            VStack(spacing: 22) {
                ZStack {
                    ConfettiBurst(trigger: celebrate)
                    VStack(spacing: 10) {
                        Text(outcome.accuracy >= 0.999 ? "Flawless" : "Region charted")
                            .font(.display(32, weight: .heavy))
                            .foregroundStyle(Theme.gold)
                        Text(lesson.title)
                            .font(.display(18, weight: .semibold))
                            .foregroundStyle(Theme.inkSoft)
                    }
                    .padding(.top, 30)
                }

                HStack(spacing: 12) {
                    ResultTile(title: "XP", value: "\(shownXP)", symbol: "star.fill", color: Theme.gold)
                    ResultTile(title: "Accuracy", value: "\(Int((outcome.accuracy * 100).rounded()))%", symbol: "scope", color: Theme.teal)
                    ResultTile(title: "Best combo", value: "\(outcome.bestCombo)", symbol: "flame.fill", color: Theme.coral)
                }
                .opacity(stage >= 1 ? 1 : 0)
                .offset(y: stage >= 1 ? 0 : 20)

                if stage >= 2 {
                    VStack(spacing: 10) {
                        if outcome.streakIncreased {
                            RewardRow(symbol: "flame.fill", color: Theme.coral,
                                      title: "\(outcome.streak)-day streak",
                                      detail: outcome.streak == 1 ? "Day one. Every map starts with one line." : "Goal hit. Streak extended.")
                        }
                        if outcome.shieldsUsed > 0 {
                            RewardRow(symbol: "shield.slash", color: Theme.sky,
                                      title: "Shield used",
                                      detail: "Your streak survived the missed day\(outcome.shieldsUsed == 1 ? "" : "s").")
                        }
                        if outcome.shieldEarned {
                            RewardRow(symbol: "shield.lefthalf.filled", color: Theme.sky,
                                      title: "Streak shield earned",
                                      detail: "Heavy day bonus. It covers a day you miss.")
                        } else if outcome.shieldsCapped {
                            RewardRow(symbol: "shield.lefthalf.filled", color: Theme.inkSoft,
                                      title: "Shield rack full",
                                      detail: "You're holding the maximum, so no new shield today.")
                        }
                        if outcome.fragmentEarned && outcome.newArtifacts.allSatisfy({ if case .chest = $0.trigger { return false }; return true }) {
                            RewardRow(symbol: "puzzlepiece.fill", color: Theme.gold,
                                      title: "Artifact fragment",
                                      detail: "\(outcome.fragments) of \(ProgressState.fragmentsPerArtifact). The next one closer opens a chest.")
                        }
                        if let preview = outcome.heavyPreview {
                            RewardRow(symbol: "sparkles", color: Theme.gold,
                                      title: "One more for a heavy day",
                                      detail: preview)
                        }
                        if let scouted = outcome.scoutedLesson {
                            RewardRow(symbol: "binoculars.fill", color: Theme.sky,
                                      title: "Atlas scouted ahead",
                                      detail: "\(scouted.title) is now visible on your map and open early.")
                        }
                        if let rank = outcome.rankUp {
                            RewardRow(symbol: rank.symbol, color: Theme.teal,
                                      title: "Rank up: \(rank.title)",
                                      detail: "Your standing in this territory just went up.")
                        }
                        ForEach(outcome.newArtifacts) { a in
                            ArtifactReveal(artifact: a)
                        }
                    }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }

                if stage >= 3 {
                    AtlasBubble(line: outcome.atlas ?? AtlasLine(text: lesson.outro, mood: .proud))
                        .transition(.opacity)
                    if outcome.accuracy >= 0.8 {
                        Text(lesson.outro)
                            .font(.story(16)).italic()
                            .foregroundStyle(Theme.inkSoft)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 12)
                    }
                }

                Button("Continue", action: onDone)
                    .buttonStyle(ChunkyButtonStyle())
                    .padding(.top, 10)
                    .opacity(stage >= 3 ? 1 : 0)
            }
            .padding(20)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .sensoryFeedback(.success, trigger: celebrate)
        .sensoryFeedback(.impact(weight: .light), trigger: stage)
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
        withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) { stage = 1 }
        // Count the XP up
        let steps = 20
        for i in 1...steps {
            try? await Task.sleep(for: .milliseconds(30))
            withAnimation(.linear(duration: 0.03)) { shownXP = outcome.xpEarned * i / steps }
        }
        try? await Task.sleep(for: .milliseconds(250))
        withAnimation(.spring(response: 0.5, dampingFraction: 0.8)) { stage = 2 }
        if !outcome.newArtifacts.isEmpty { celebrate += 1 }
        try? await Task.sleep(for: .milliseconds(450))
        withAnimation(.easeOut) { stage = 3 }
    }
}

struct ResultTile: View {
    let title: String
    let value: String
    let symbol: String
    let color: Color

    var body: some View {
        VStack(spacing: 0) {
            Text(title.uppercased())
                .font(.system(size: 11, weight: .black, design: .rounded)).tracking(0.8)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
                .background(color)
            HStack(spacing: 5) {
                Image(systemName: symbol).foregroundStyle(color)
                Text(value).font(.display(22, weight: .heavy)).foregroundStyle(Theme.ink).contentTransition(.numericText())
            }
            .padding(.vertical, 14)
        }
        .background(Theme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(color, lineWidth: 2))
    }
}

struct RewardRow: View {
    let symbol: String
    let color: Color
    let title: String
    let detail: String

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(Circle().fill(color))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.display(16)).foregroundStyle(Theme.ink)
                Text(detail).font(.system(size: 13, weight: .medium, design: .rounded)).foregroundStyle(Theme.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.surface))
    }
}

struct ArtifactReveal: View {
    let artifact: Artifact
    @State private var flipped = false

    var body: some View {
        VStack(spacing: 10) {
            Text("ARTIFACT FOUND")
                .font(.system(size: 12, weight: .black, design: .rounded)).tracking(1.5)
                .foregroundStyle(Theme.goldDeep)
            Image(systemName: artifact.symbol)
                .font(.system(size: 34, weight: .bold))
                .foregroundStyle(Theme.gold)
                .frame(width: 76, height: 76)
                .background(Circle().fill(Theme.gold.opacity(0.15)).overlay(Circle().stroke(Theme.gold, lineWidth: 2)))
                .rotation3DEffect(.degrees(flipped ? 0 : 180), axis: (x: 0, y: 1, z: 0))
                .scaleEffect(flipped ? 1 : 0.6)
            Text(artifact.name).font(.display(18, weight: .heavy)).foregroundStyle(Theme.ink)
            Text(artifact.lore)
                .font(.story(15)).foregroundStyle(Theme.inkSoft)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .frame(maxWidth: .infinity)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Theme.surface)
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Theme.gold, lineWidth: 2)))
        .onAppear {
            withAnimation(.spring(response: 0.7, dampingFraction: 0.6).delay(0.15)) { flipped = true }
        }
    }
}

/// Lightweight confetti using Canvas and TimelineView.
struct ConfettiBurst: View {
    let trigger: Int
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
        .onChange(of: trigger) { _, _ in start = .now }
        .onAppear { if trigger > 0 { start = .now } }
    }
}
