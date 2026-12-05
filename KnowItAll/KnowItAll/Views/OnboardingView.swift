import SwiftUI

/// First-run introduction: four short pages with Atlas, then straight into the first lesson.
///
/// Shown once, from PathView, when there's no progress yet. Swipe or tap Next to advance;
/// Skip closes it without starting a lesson. Under Reduce Motion pages crossfade.
struct OnboardingView: View {
    /// Called once. `true` means "start my first lesson now".
    var onFinish: (Bool) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var page = min(max(DebugLaunch.onboardingPage, 0), OnboardingPage.Kind.allCases.count - 1)
    @State private var forward = true

    private let pages = OnboardingPage.Kind.allCases
    private var isLast: Bool { page == pages.count - 1 }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                if page > 0 {
                    Button {
                        go(to: page - 1)
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(Typo.iconS)
                            .frame(width: Hit.min, height: Hit.min)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(Theme.inkSoft)
                    .accessibilityLabel("Back")
                }
                Spacer()
                if !isLast {
                    Button("Skip") { onFinish(false) }
                        .font(Typo.footnoteBold)
                        .foregroundStyle(Theme.inkSoft)
                        .frame(minWidth: Hit.min, minHeight: Hit.min)
                        .accessibilityHint("Closes the introduction")
                }
            }
            .frame(minHeight: Hit.min)

            ScrollView {
                ZStack {
                    OnboardingPage(kind: pages[page])
                        .id(page)
                        .transition(pageTransition)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, Space.l)
            }
            .scrollBounceBehavior(.basedOnSize)

            PageDots(count: pages.count, current: page)
                .padding(.bottom, Space.l)

            Button(isLast ? "Start my first lesson" : "Next") {
                if isLast { onFinish(true) } else { go(to: page + 1) }
            }
            .buttonStyle(isLast ? ChunkyButtonStyle.gold : ChunkyButtonStyle.teal)
            .keyboardShortcut(.defaultAction)
        }
        .padding(.horizontal, Space.xl)
        .padding(.bottom, Space.xl)
        .frame(maxWidth: Space.column)
        .frame(maxWidth: .infinity)
        .background(Theme.background.ignoresSafeArea())
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 30)
                .onEnded { value in
                    if value.translation.width < -60, !isLast { go(to: page + 1) }
                    if value.translation.width > 60, page > 0 { go(to: page - 1) }
                }
        )
        .sensoryFeedback(Haptic.select, trigger: page)
        .soundEffect(.select, trigger: page)
    }

    private var pageTransition: AnyTransition {
        .motion(.asymmetric(insertion: .move(edge: forward ? .trailing : .leading).combined(with: .opacity),
                            removal: .move(edge: forward ? .leading : .trailing).combined(with: .opacity)),
                reduce: reduceMotion)
    }

    private func go(to target: Int) {
        guard target != page, pages.indices.contains(target) else { return }
        forward = target > page
        withMotion(Motion.gentle, reduce: reduceMotion) { page = target }
    }
}

/// One onboarding page: an illustration that springs in, then the title and the copy.
struct OnboardingPage: View {
    enum Kind: CaseIterable {
        case hello, lessons, streak, map
    }

    let kind: Kind
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    var body: some View {
        VStack(spacing: Space.xl) {
            illustration
                .frame(height: 190)
                .scaleEffect(shown || reduceMotion ? 1 : 0.8)
                .opacity(shown ? 1 : 0)
                .animation(Motion.pick(Motion.celebrate, reduce: reduceMotion), value: shown)
                .accessibilityHidden(true)
            VStack(spacing: Space.m) {
                Text(title)
                    .font(Typo.title)
                    .foregroundStyle(Theme.ink)
                    .multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                Text(copy)
                    .font(Typo.storySmall)
                    .foregroundStyle(Theme.inkSoft)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : 10)
            .animation(Motion.pick(Motion.gentle.delay(0.15), reduce: reduceMotion), value: shown)
        }
        .padding(.horizontal, Space.s)
        .onAppear { shown = true }
    }

    private var title: String {
        switch kind {
        case .hello: "Hi, I'm Atlas"
        case .lessons: "A few minutes at a time"
        case .streak: "Keep the flame lit"
        case .map: "The fog is waiting"
        }
    }

    private var copy: String {
        switch kind {
        case .hello:
            "I chart everything worth knowing. Give me a few minutes a day and we'll fill in the map together, one region at a time."
        case .lessons:
            "Short cards, quick questions. Miss one and it comes back before the lesson ends, so you always finish getting it right."
        case .streak:
            "One lesson a day keeps your streak alive. Shields cover a day you miss. Do three in a day for a heavy day: a shield, a scouted region and an artifact fragment."
        case .map:
            "Every lesson you finish lights up a region on your map. Let's chart the first one."
        }
    }

    @ViewBuilder
    private var illustration: some View {
        switch kind {
        case .hello:
            ZStack {
                Sunburst(color: Theme.gold)
                    .frame(width: 260, height: 260)
                AtlasView(mood: .excited, size: 120, reaction: shown ? .cheer : nil)
            }
        case .lessons:
            MiniPath()
        case .streak:
            HStack(alignment: .top, spacing: Space.xl) {
                RewardIcon(symbol: "flame.fill", fill: Theme.coral, deep: Theme.coralDeep, ink: Theme.onCoral, label: "Streak", delay: 0.1)
                RewardIcon(symbol: "shield.lefthalf.filled", fill: Theme.sky, deep: Theme.skyDeep, ink: Theme.onSky, label: "Shield", delay: 0.25)
                RewardIcon(symbol: "puzzlepiece.fill", fill: Theme.gold, deep: Theme.goldDeep, ink: Theme.onGold, label: "Fragment", delay: 0.4)
            }
        case .map:
            HStack(alignment: .bottom, spacing: Space.l) {
                MiniMap()
                AtlasView(mood: .teasing, size: 72)
            }
        }
    }
}

/// Three nodes on a dotted trail: done, current (pulsing), locked.
private struct MiniPath: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulse = false

    var body: some View {
        ZStack {
            Path { p in
                p.move(to: CGPoint(x: 60, y: 160))
                p.addCurve(to: CGPoint(x: 200, y: 30), control1: CGPoint(x: 180, y: 160), control2: CGPoint(x: 80, y: 30))
            }
            .stroke(Theme.line, style: StrokeStyle(lineWidth: 6, lineCap: .round, dash: [2, 12]))
            .frame(width: 260, height: 190)
            node(symbol: "checkmark", fill: Theme.gold, deep: Theme.goldDeep, ink: Theme.onGold)
                .offset(x: -70, y: 65)
            ZStack {
                Circle()
                    .stroke(Theme.teal, lineWidth: Stroke.bold)
                    .frame(width: 84, height: 84)
                    .scaleEffect(pulse ? 1.15 : 1)
                    .opacity(pulse ? 0 : 0.8)
                node(symbol: "star.fill", fill: Theme.teal, deep: Theme.tealDeep, ink: Theme.onTeal)
            }
            .offset(x: 0, y: 0)
            node(symbol: "lock.fill", fill: Theme.locked, deep: Theme.line, ink: Theme.inkSoft)
                .offset(x: 70, y: -65)
        }
        .frame(width: 260, height: 190)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(Motion.pulseLoop) { pulse = true }
        }
    }

    private func node(symbol: String, fill: Color, deep: Color, ink: Color) -> some View {
        Image(systemName: symbol)
            .font(Typo.iconM)
            .foregroundStyle(ink)
            .frame(width: 64, height: 64)
            .background(Circle().fill(fill).ledge(deep, depth: Depth.button))
            .overlay(alignment: .top) {
                Ellipse().fill(Theme.gloss).frame(width: 30, height: 9).offset(y: 6)
            }
    }
}

/// A chunky reward badge with a label that drops in after `delay`.
private struct RewardIcon: View {
    let symbol: String
    let fill: Color
    let deep: Color
    let ink: Color
    let label: String
    var delay: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var landed = false

    var body: some View {
        VStack(spacing: Space.s) {
            Image(systemName: symbol)
                .font(Typo.iconL)
                .foregroundStyle(ink)
                .frame(width: 72, height: 72)
                .background(Circle().fill(fill).ledge(deep, depth: Depth.button))
                .overlay(alignment: .top) {
                    Ellipse().fill(Theme.gloss).frame(width: 34, height: 10).offset(y: 7)
                }
                .offset(y: landed || reduceMotion ? 0 : -24)
                .opacity(landed ? 1 : 0)
            Text(label)
                .font(Typo.caption)
                .foregroundStyle(Theme.inkSoft)
        }
        .onAppear {
            withAnimation(Motion.pick(Motion.bouncy.delay(delay), reduce: reduceMotion)) { landed = true }
        }
    }
}

/// A tiny hex cluster where one region relights from fog to teal, on a loop.
private struct MiniMap: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var lit = false

    private let cells: [(CGFloat, CGFloat, Bool)] = [
        // x, y, part of the region that lights up
        (0, 0, true), (1, 0, true), (0.5, 0.75, true), (1.5, 0.75, false),
        (-0.5, 0.75, false), (0, 1.5, false), (1, 1.5, true), (2, 0, false),
    ]

    var body: some View {
        let r: CGFloat = 26
        let w = sqrt(3.0) * r
        ZStack(alignment: .topLeading) {
            ForEach(cells.indices, id: \.self) { i in
                let cell = cells[i]
                HexShape()
                    .fill(cell.2 && (lit || reduceMotion) ? Theme.teal : Theme.fog)
                    .overlay(HexShape().stroke(Theme.background, lineWidth: 2))
                    .frame(width: w - 2, height: 2 * r - 2)
                    .position(x: w * (cell.0 + 1), y: r * (cell.1 * 2 + 1))
                    .animation(Motion.pick(Motion.relight.delay(Double(i) * 0.04), reduce: reduceMotion), value: lit)
            }
        }
        .frame(width: w * 3.6, height: r * 4.2)
        .task {
            guard !reduceMotion else { return }
            // Fog, relight, hold, fade back: so the idea reads even if you arrive late.
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(0.6))
                lit = true
                try? await Task.sleep(for: .seconds(2.4))
                lit = false
            }
        }
    }
}

/// Page indicator: the current page is a wide gold capsule.
struct PageDots: View {
    let count: Int
    let current: Int

    var body: some View {
        HStack(spacing: Space.s) {
            ForEach(0..<count, id: \.self) { i in
                Capsule()
                    .fill(i == current ? Theme.gold : Theme.line)
                    .frame(width: i == current ? 24 : 8, height: 8)
            }
        }
        .motion(Motion.snappy, value: current)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Page \(current + 1) of \(count)")
    }
}
