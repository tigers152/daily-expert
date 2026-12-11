import SwiftUI

/// One reward on the results screen. They land one at a time, in this order, so each one registers.
enum RewardBeat: Identifiable {
    case streak(Int)
    case shieldUsed(Int)
    case heavyDay
    case shield
    case shieldCapped
    case fragment(have: Int, chest: Bool)
    case heavyPreview(String)
    case scouted(String)
    case rankUp(Rank)
    case tierUp(TierUp)
    case ink(earned: Int, questDone: Bool)
    case stamp(ExpeditionStamp)
    case artifact(Artifact)

    var id: String {
        switch self {
        case .streak: "streak"
        case .shieldUsed: "shield-used"
        case .heavyDay: "heavy"
        case .shield: "shield"
        case .shieldCapped: "shield-capped"
        case .fragment: "fragment"
        case .heavyPreview: "heavy-preview"
        case .scouted: "scouted"
        case .rankUp: "rank"
        case .tierUp: "tier"
        case .ink: "ink"
        case .stamp: "stamp"
        case .artifact(let a): "artifact-" + a.id
        }
    }

    /// Big beats get a longer pause, confetti and the reward haptic instead of the reveal tap.
    var isBig: Bool {
        switch self {
        case .heavyDay, .artifact, .rankUp, .tierUp, .stamp: true
        default: false
        }
    }

    static func list(for o: LessonOutcome) -> [RewardBeat] {
        var beats: [RewardBeat] = []
        if o.streakIncreased { beats.append(.streak(o.streak)) }
        if o.shieldsUsed > 0 { beats.append(.shieldUsed(o.shieldsUsed)) }
        if o.isHeavyDay { beats.append(.heavyDay) }
        if o.shieldEarned {
            beats.append(.shield)
        } else if o.shieldsCapped {
            beats.append(.shieldCapped)
        }
        if o.fragmentEarned {
            let chest = o.newArtifacts.contains { if case .chest = $0.trigger { return true }; return false }
            beats.append(.fragment(have: chest ? ProgressState.fragmentsPerArtifact : o.fragments, chest: chest))
        }
        if let preview = o.heavyPreview { beats.append(.heavyPreview(preview)) }
        if let scouted = o.scoutedLesson { beats.append(.scouted(scouted.title)) }
        if let rank = o.rankUp { beats.append(.rankUp(rank)) }
        if let tier = o.tierUp { beats.append(.tierUp(tier)) }
        if o.inkEarned > 0 || o.questDone { beats.append(.ink(earned: o.inkEarned, questDone: o.questDone)) }
        if let stamp = o.expeditionStamp { beats.append(.stamp(stamp)) }
        for a in o.newArtifacts { beats.append(.artifact(a)) }
        return beats
    }
}

extension LessonOutcome {
    /// The third lesson of the day pays out a shield (or hits the cap) and a fragment.
    var isHeavyDay: Bool { shieldEarned || shieldsCapped || fragmentEarned }
}

/// The payoff screen. Hero and confetti, XP counts up, then each reward lands on its own beat,
/// then Atlas has the last word. Tap anywhere to skip to the end.
struct ResultsView: View {
    let lesson: Lesson
    let outcome: LessonOutcome
    /// Set on a checkpoint's first clear: the hero becomes the landmark.
    var landmark: String? = nil
    var onDone: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @State private var heroShown = false
    @State private var shownXP = 0
    @State private var stage = 0
    @State private var revealed = 0
    @State private var celebrate = 0
    @State private var xpDone = 0
    @State private var skipping = false

    private var beats: [RewardBeat] { RewardBeat.list(for: outcome) }
    private var finished: Bool { stage >= 3 }

    private var title: String {
        if landmark != nil { return "Landmark charted" }
        if outcome.isHeavyDay { return "Heavy day" }
        if outcome.accuracy >= 0.999 { return "Flawless" }
        return "Region charted"
    }

    private var mood: AtlasMood {
        if landmark != nil || outcome.isHeavyDay || !outcome.newArtifacts.isEmpty { return .excited }
        if outcome.accuracy >= 0.999 || outcome.rankUp != nil || outcome.tierUp != nil { return .proud }
        return .happy
    }

    var body: some View {
        ScrollView {
            VStack(spacing: Space.xxl) {
                hero
                xpBlock
                    .opacity(stage >= 1 ? 1 : 0)
                    .offset(y: stage >= 1 || reduceMotion ? 0 : 20)

                if revealed > 0 {
                    VStack(spacing: Space.m) {
                        ForEach(Array(beats.prefix(revealed))) { beat in
                            beatView(beat)
                                .transition(.motion(.move(edge: .bottom).combined(with: .scale(scale: 0.9)).combined(with: .opacity), reduce: reduceMotion))
                        }
                    }
                }

                if finished {
                    AtlasBubble(line: outcome.atlas ?? AtlasLine(text: lesson.outro, mood: .proud))
                        .transition(.opacity)
                    if outcome.accuracy >= 0.8 {
                        Text(lesson.outro)
                            .font(Typo.storySmall).italic()
                            .foregroundStyle(Theme.inkSoft)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, Space.m)
                            .transition(.opacity)
                    }
                }

                Button("Continue", action: onDone)
                    .buttonStyle(ChunkyButtonStyle.gold)
                    .keyboardShortcut(.defaultAction)
                    .padding(.top, Space.s)
                    .opacity(finished ? 1 : 0)
                    .disabled(!finished)
                    .accessibilityHidden(!finished)

                if !finished && !voiceOver {
                    Text("Tap anywhere to skip")
                        .font(Typo.caption)
                        .foregroundStyle(Theme.inkSoft)
                        .accessibilityHidden(true)
                }
            }
            .padding(Space.xl)
            .frame(maxWidth: Space.column)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
            .onTapGesture {
                if !finished { skipping = true }
            }
        }
        .sensoryFeedback(Haptic.reward, trigger: celebrate)
        .sensoryFeedback(Haptic.tick, trigger: xpDone)
        .sensoryFeedback(trigger: revealed) { _, new in
            guard new > 0, new <= beats.count else { return nil }
            return beats[new - 1].isBig ? nil : Haptic.reveal
        }
        // Sound follows the beats, not the confetti, so it plays under Reduce Motion too.
        .soundEffect(trigger: heroShown) { _, shown in shown ? .reward : nil }
        .soundEffect(.coin, trigger: xpDone)
        .soundEffect(trigger: revealed) { _, new in
            guard new > 0, new <= beats.count else { return nil }
            return beats[new - 1].isBig ? .reward : .reveal
        }
        .task { await play() }
    }

    // MARK: Hero

    private var hero: some View {
        ZStack {
            Sunburst(color: landmark != nil || outcome.isHeavyDay ? Theme.gold : Theme.teal)
                .frame(width: 300, height: 300)
                .opacity(heroShown ? 1 : 0)
            ConfettiBurst(trigger: celebrate)
            VStack(spacing: Space.s) {
                Group {
                    if landmark != nil {
                        GateBadge(symbol: "flag.checkered", fill: Theme.gold, deep: Theme.goldDeep, ink: Theme.onGold, width: 92)
                    } else {
                        AtlasView(mood: mood, size: 92)
                            .accessibilityHidden(true)
                    }
                }
                .scaleEffect(heroShown || reduceMotion ? 1 : 0.3)
                .opacity(heroShown ? 1 : 0)
                .animation(Motion.pick(Motion.celebrate, reduce: reduceMotion), value: heroShown)

                Text(title)
                    .font(Typo.hero)
                    .foregroundStyle(Theme.goldText)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                Text(landmark ?? lesson.title)
                    .font(Typo.headline)
                    .foregroundStyle(Theme.inkSoft)
                    .multilineTextAlignment(.center)
            }
            .padding(.top, Space.xxl)
            .opacity(heroShown ? 1 : 0)
            .offset(y: heroShown || reduceMotion ? 0 : 16)
            .animation(Motion.pick(Motion.gentle, reduce: reduceMotion), value: heroShown)
        }
        .frame(minHeight: 240)
        .accessibilityElement(children: .combine)
    }

    private var xpBlock: some View {
        VStack(spacing: Space.l) {
            VStack(spacing: Space.xxs) {
                HStack(spacing: Space.s) {
                    Image(systemName: "star.fill")
                        .font(Typo.iconL)
                        .foregroundStyle(Theme.gold)
                        .symbolEffect(.bounce, value: xpDone)
                    Text("+\(shownXP)")
                        .font(Typo.statHero)
                        .foregroundStyle(Theme.ink)
                        .contentTransition(.numericText(value: Double(shownXP)))
                }
                Text("XP earned").eyebrow()
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("XP earned")
            .accessibilityValue("\(outcome.xpEarned)")

            AdaptiveStack(spacing: Space.m) {
                ResultTile(title: "Accuracy", value: "\(Int((outcome.accuracy * 100).rounded()))%", symbol: "scope", color: Theme.teal, ink: Theme.onTeal)
                ResultTile(title: "Best combo", value: "\(outcome.bestCombo)", symbol: "flame.fill", color: Theme.coral, ink: Theme.onCoral)
            }
        }
    }

    // MARK: Beats

    @ViewBuilder
    private func beatView(_ beat: RewardBeat) -> some View {
        switch beat {
        case .streak(let n):
            RewardRow(symbol: "flame.fill", color: Theme.coral, ink: Theme.onCoral,
                      title: "\(n)-day streak",
                      detail: n == 1 ? "Day one. Every map starts with one line." : "Goal hit. Streak extended.")
        case .shieldUsed(let n):
            RewardRow(symbol: "shield.slash", color: Theme.sky, ink: Theme.onSky,
                      title: "Shield used",
                      detail: "Your streak survived the missed day\(n == 1 ? "" : "s").")
        case .heavyDay:
            HeavyDayBanner()
        case .shield:
            ShieldReveal()
        case .shieldCapped:
            RewardRow(symbol: "shield.lefthalf.filled", color: Theme.locked, ink: Theme.inkSoft,
                      title: "Shield rack full",
                      detail: "You're holding the maximum, so no new shield today.")
        case .fragment(let have, let chest):
            FragmentReveal(have: have, chest: chest)
        case .heavyPreview(let text):
            HeavyPreviewRow(text: text)
        case .scouted(let title):
            RewardRow(symbol: "binoculars.fill", color: Theme.sky, ink: Theme.onSky,
                      title: "Atlas scouted ahead",
                      detail: "\(title) is now visible on your map and open early.")
        case .rankUp(let rank):
            RewardRow(symbol: rank.symbol, color: Theme.teal, ink: Theme.onTeal,
                      title: "Rank up: \(rank.title)",
                      detail: "Your standing in this territory just went up.",
                      sparkle: true)
        case .stamp(let stamp):
            RewardRow(symbol: "seal.fill", color: Theme.gold, ink: Theme.onGold,
                      title: "Expedition stamp",
                      detail: "You reached \(stamp.target) sessions this week. The stamp is in your Field Book.",
                      sparkle: true)
        case .ink(let earned, let questDone):
            RewardRow(symbol: "drop.fill", color: Theme.sky, ink: Theme.onSky,
                      title: earned > 0 ? "+\(earned) ink" : "Quest done",
                      detail: questDone ? "Today's quest is done. Spend ink on a peek at a locked region."
                                        : "Spend ink on a peek at a locked region. The wallet holds \(InkRules.cap).")
        case .tierUp(let up):
            RewardRow(symbol: up.tier.symbol, color: up.tier.color, ink: up.tier.ink,
                      title: "\(up.title) badge",
                      detail: up.detail,
                      sparkle: true)
        case .artifact(let a):
            ArtifactReveal(artifact: a)
        }
    }

    // MARK: Sequence

    private func play() async {
        if voiceOver {
            finish()
            return
        }
        if !reduceMotion { celebrate += 1 }
        heroShown = true
        await pause(350)
        withMotion(Motion.gentle, reduce: reduceMotion) { stage = 1 }

        if reduceMotion {
            shownXP = outcome.xpEarned
        } else {
            let steps = 24
            for i in 1...steps {
                await pause(33)
                if skipping { break }
                let t = Double(i) / Double(steps)
                let eased = 1 - pow(1 - t, 3)
                withAnimation(.linear(duration: 0.03)) {
                    shownXP = Int((Double(outcome.xpEarned) * eased).rounded())
                }
            }
        }
        shownXP = outcome.xpEarned
        xpDone += 1

        let list = beats
        for (i, beat) in list.enumerated() {
            await pause(beat.isBig ? 550 : 380)
            if skipping { break }
            withMotion(Motion.celebrate, reduce: reduceMotion) { revealed = i + 1 }
            if beat.isBig && !reduceMotion { celebrate += 1 }
        }
        if !skipping { await pause(400) }
        finish()
    }

    private func finish() {
        heroShown = true
        shownXP = outcome.xpEarned
        withMotion(Motion.gentle, reduce: reduceMotion) {
            stage = 3
            revealed = beats.count
        }
    }

    private func pause(_ ms: Int) async {
        try? await Task.sleep(for: .milliseconds(ms))
    }
}

// MARK: - Tiles and rows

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
    var sparkle: Bool = false
    @State private var landed = 0

    var body: some View {
        HStack(spacing: Space.l) {
            IconBadge(symbol: symbol, fill: color, foreground: ink)
                .symbolEffect(.bounce, value: landed)
                .overlay { if sparkle { SparkleBurst(trigger: landed, color: color, radius: 32) } }
            VStack(alignment: .leading, spacing: Space.xxs) {
                Text(title).font(Typo.headline).foregroundStyle(Theme.ink)
                Text(detail).font(Typo.footnote).foregroundStyle(Theme.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(Space.m)
        .cardSurface(radius: Radius.card)
        .onAppear { landed += 1 }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Heavy day

/// The third-lesson payout. Three flames light one after another on a gold card.
struct HeavyDayBanner: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var lit = 0

    var body: some View {
        VStack(spacing: Space.s) {
            Text("Heavy day").eyebrow(Theme.onGold)
            HStack(spacing: Space.l) {
                ForEach(0..<3, id: \.self) { i in
                    Image(systemName: "flame.fill")
                        .font(Typo.iconL)
                        .foregroundStyle(Theme.onGold.opacity(i < lit ? 1 : 0.25))
                        .scaleEffect(i < lit || reduceMotion ? 1 : 0.7)
                        .symbolEffect(.bounce, value: i < lit)
                }
            }
            Text("Three lessons today. Atlas is paying out.")
                .font(Typo.headline)
                .foregroundStyle(Theme.onGold)
                .multilineTextAlignment(.center)
        }
        .padding(Space.xl)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: Radius.sheet, style: .continuous)
                .fill(LinearGradient(colors: [Theme.gold, Theme.goldDeep], startPoint: .top, endPoint: .bottom))
                .ledge(Theme.goldDeep)
        )
        .onAppear {
            if reduceMotion { lit = 3; return }
            for i in 1...3 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.18 * Double(i)) {
                    withAnimation(Motion.bouncy) { lit = i }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Heavy day. Three lessons today. Atlas is paying out.")
    }
}

/// After two lessons: two flames lit, the third waiting.
struct HeavyPreviewRow: View {
    let text: String

    var body: some View {
        HStack(spacing: Space.l) {
            HStack(spacing: Space.xxs) {
                ForEach(0..<3, id: \.self) { i in
                    Image(systemName: i < 2 ? "flame.fill" : "flame")
                        .font(Typo.iconS)
                        .foregroundStyle(i < 2 ? Theme.gold : Theme.inkSoft)
                }
            }
            .frame(minWidth: 44)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Space.xxs) {
                Text("One more for a heavy day").font(Typo.headline).foregroundStyle(Theme.ink)
                Text(text).font(Typo.footnote).foregroundStyle(Theme.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(Space.m)
        .cardSurface(radius: Radius.card, border: Theme.gold.opacity(0.6), lineWidth: Stroke.regular)
        .accessibilityElement(children: .combine)
    }
}

/// The shield rack, with the new shield dropping into its slot.
struct ShieldReveal: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var landed = false

    var body: some View {
        let count = model.state.shields
        let capacity = ProgressState.maxShields
        HStack(spacing: Space.l) {
            HStack(spacing: Space.xs) {
                ForEach(0..<capacity, id: \.self) { i in
                    let isNew = i == count - 1
                    Image(systemName: i < count ? "shield.lefthalf.filled" : "shield")
                        .font(Typo.iconL)
                        .foregroundStyle(i < count ? Theme.sky : Theme.line)
                        .offset(y: isNew && !landed && !reduceMotion ? -36 : 0)
                        .opacity(isNew && !landed ? 0 : 1)
                        .symbolEffect(.bounce, value: landed && isNew)
                }
            }
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Space.xxs) {
                Text("Streak shield earned").font(Typo.headline).foregroundStyle(Theme.ink)
                Text("Heavy day bonus. It covers a day you miss. \(count) of \(capacity) banked.")
                    .font(Typo.footnote).foregroundStyle(Theme.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(Space.m)
        .cardSurface(radius: Radius.card, border: Theme.sky.opacity(0.6), lineWidth: Stroke.regular)
        .onAppear {
            withMotion(Motion.bouncy.delay(0.15), reduce: reduceMotion) { landed = true }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Fragment slots filling toward a chest. When the third lands, the chest opens.
struct FragmentReveal: View {
    let have: Int
    let chest: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var landed = false

    var body: some View {
        let slots = ProgressState.fragmentsPerArtifact
        HStack(spacing: Space.l) {
            HStack(spacing: Space.xs) {
                ForEach(0..<slots, id: \.self) { i in
                    let isNew = i == have - 1
                    Image(systemName: "puzzlepiece.fill")
                        .font(Typo.iconM)
                        .foregroundStyle(i < have ? Theme.gold : Theme.line)
                        .rotationEffect(.degrees(isNew && !landed && !reduceMotion ? -90 : 0))
                        .scaleEffect(isNew && !landed && !reduceMotion ? 1.8 : 1)
                        .opacity(isNew && !landed ? 0 : 1)
                }
            }
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Space.xxs) {
                Text(chest ? "Chest opened" : "Artifact fragment").font(Typo.headline).foregroundStyle(Theme.ink)
                Text(chest ? "Three fragments make an artifact. Here it comes."
                           : "\(have) of \(slots). Collect \(slots) to open a chest.")
                    .font(Typo.footnote).foregroundStyle(Theme.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(Space.m)
        .cardSurface(radius: Radius.card, border: Theme.gold.opacity(0.6), lineWidth: Stroke.regular)
        .onAppear {
            withMotion(Motion.celebrate.delay(0.15), reduce: reduceMotion) { landed = true }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Artifact

/// The big one: rays spin up behind it, the medallion flips in, then the name and lore.
struct ArtifactReveal: View {
    let artifact: Artifact
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var flipped = false
    @State private var burst = 0

    var body: some View {
        VStack(spacing: Space.m) {
            Text("Artifact found").eyebrow(Theme.goldText)
            ZStack {
                Sunburst(color: Theme.gold)
                    .frame(width: 180, height: 180)
                    .opacity(flipped ? 1 : 0)
                Image(systemName: artifact.symbol)
                    .font(Typo.iconXL)
                    .foregroundStyle(Theme.onGold)
                    .frame(width: 92, height: 92)
                    .background(
                        Circle().fill(Theme.gold)
                            .overlay(Circle().strokeBorder(Theme.goldDeep, lineWidth: Stroke.bold))
                            .ledge(Theme.goldDeep, depth: Depth.button)
                    )
                    .overlay(alignment: .top) {
                        Ellipse().fill(Theme.gloss).frame(width: 46, height: 14).offset(y: 10)
                    }
                    .rotation3DEffect(.degrees(flipped || reduceMotion ? 0 : 180), axis: (x: 0, y: 1, z: 0))
                    .scaleEffect(flipped || reduceMotion ? 1 : 0.5)
                SparkleBurst(trigger: burst, color: Theme.gold, radius: 64, count: 10)
            }
            .frame(height: 140)
            .accessibilityHidden(true)
            Text(artifact.name).font(Typo.title2).foregroundStyle(Theme.ink)
                .multilineTextAlignment(.center)
            Text(artifact.lore)
                .font(Typo.storySmall).foregroundStyle(Theme.inkSoft)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Space.xl)
        .frame(maxWidth: .infinity)
        .cardSurface(radius: Radius.sheet, border: Theme.gold, lineWidth: Stroke.regular)
        .floatShadow()
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Artifact found: \(artifact.name). \(artifact.lore)")
        .onAppear {
            guard !reduceMotion else { flipped = true; return }
            withAnimation(.spring(response: Motion.reveal, dampingFraction: 0.62).delay(0.1)) { flipped = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) { burst += 1 }
        }
    }
}

// MARK: - Confetti

/// Lightweight confetti using Canvas and TimelineView. Never runs under Reduce Motion.
struct ConfettiBurst: View {
    let trigger: Int
    var height: CGFloat = 260
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start: Date?

    private struct Piece {
        let angle: Double, speed: Double, spin: Double, color: Int, size: Double
    }

    private static let pieces: [Piece] = (0..<80).map { _ in
        Piece(angle: .random(in: -Double.pi...0), speed: .random(in: 200...460),
              spin: .random(in: -8...8), color: .random(in: 0..<4), size: .random(in: 6...11))
    }

    var body: some View {
        TimelineView(.animation(paused: start == nil)) { context in
            Canvas { ctx, size in
                guard let start else { return }
                let t = context.date.timeIntervalSince(start)
                guard t < 2.4 else { return }
                let colors: [Color] = [Theme.gold, Theme.teal, Theme.coral, Theme.sky]
                let origin = CGPoint(x: size.width / 2, y: size.height * 0.45)
                for p in Self.pieces {
                    let x = origin.x + CGFloat(cos(p.angle) * p.speed * t)
                    let y = origin.y + CGFloat(sin(p.angle) * p.speed * t + 460 * t * t)
                    var piece = ctx
                    piece.opacity = max(0, 1 - t / 2.4)
                    piece.translateBy(x: x, y: y)
                    piece.rotate(by: .radians(p.spin * t))
                    piece.fill(Path(CGRect(x: -p.size / 2, y: -p.size / 4, width: p.size, height: p.size / 2)),
                               with: .color(colors[p.color]))
                }
            }
        }
        .frame(height: height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: trigger) { _, _ in if !reduceMotion { start = .now } }
        .onAppear { if trigger > 0 && !reduceMotion { start = .now } }
        // Stop the clock once the burst has fallen, so an idle results screen draws nothing.
        .task(id: start) {
            guard let burst = start else { return }
            try? await Task.sleep(for: .seconds(2.5))
            if start == burst { start = nil }
        }
    }
}
