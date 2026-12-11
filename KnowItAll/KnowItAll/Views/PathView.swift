import SwiftUI

struct PathView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var activeLesson: ActiveLesson?
    @State private var greeting: AtlasLine?
    @State private var showFocus = false
    /// The path lesson that was just opened, so we can celebrate its node on the way back.
    @State private var lastOpenedID: String?
    @State private var celebrateID: String?
    /// Which way the current node is when it's off screen; nil when it's visible.
    @State private var jumpEdge: VerticalEdge?
    /// Where the current node sits in the viewport, so we don't scroll to something already in view.
    @State private var nodeFrame: CGRect?
    @State private var viewportHeight: CGFloat = 0
    /// First-run introduction. Stored per device; skipped for anyone who already has progress.
    @AppStorage("onboarding.done") private var onboardingDone = false
    @State private var showOnboarding = false
    @State private var startAfterOnboarding = false
    /// Debug screenshot launches only (see DebugLaunch).
    @State private var debugCover: DebugLaunch.Screen?
    @State private var debugHandled = false

    static let space = "pathViewport"

    var body: some View {
        ScrollViewReader { proxy in
            GeometryReader { viewport in
                ScrollView {
                    pathContent
                }
                #if os(iOS)
                .fullScreenCover(item: $debugCover) { debugView($0) }
                #else
                .sheet(item: $debugCover) { debugView($0).frame(minWidth: Space.column, minHeight: 720) }
                #endif
                .background(Theme.background.ignoresSafeArea())
                .statusBarScrim()
                .onPreferenceChange(CurrentNodeFrameKey.self) { frame in
                    nodeFrame = frame
                    viewportHeight = viewport.size.height
                    updateJump(frame, height: viewport.size.height)
                }
                .overlay(alignment: .bottomTrailing) {
                    if let edge = jumpEdge {
                        JumpToCurrentButton(edge: edge) { scrollToCurrent(proxy, delay: 0) }
                            .padding(Space.l)
                            .transition(.motion(.scale(scale: 0.6).combined(with: .opacity), reduce: reduceMotion))
                    }
                }
            }
            .coordinateSpace(.named(PathView.space))
            .onAppear {
                model.rollDayIfNeeded()
                greeting = model.greeting()
                scrollToCurrent(proxy)
                if DebugLaunch.skipOnboarding { onboardingDone = true }
                if !onboardingDone {
                    if model.state.lessons.isEmpty && model.state.xp == 0 {
                        showOnboarding = true
                    } else {
                        onboardingDone = true
                    }
                }
                handleDebugLaunch()
            }
            #if os(iOS)
            .fullScreenCover(item: $activeLesson, onDismiss: { returned(proxy) }) { active in
                LessonView(lesson: active.lesson, review: active.review, checkpoint: active.checkpoint, reviewScope: active.reviewScope)
                    .typeCap()
            }
            #else
            .sheet(item: $activeLesson, onDismiss: { returned(proxy) }) { active in
                LessonView(lesson: active.lesson, review: active.review, checkpoint: active.checkpoint, reviewScope: active.reviewScope)
                    .frame(minWidth: Space.column, minHeight: 720)
                    .typeCap()
            }
            #endif
        }
        .sheet(isPresented: $showFocus) { FocusSheet().typeCap() }
        #if os(iOS)
        .fullScreenCover(isPresented: $showOnboarding, onDismiss: afterOnboarding) { onboarding }
        #else
        .sheet(isPresented: $showOnboarding, onDismiss: afterOnboarding) {
            onboarding.frame(minWidth: Space.column, minHeight: 640)
        }
        #endif
        .typeCap()
    }

    private var pathContent: some View {
        VStack(spacing: Space.xxl) {
            StatsHeader()
            if let greeting { AtlasBubble(line: greeting) }
            DailyGoalCard(onStart: startNext)
            if let quick = model.quickPlay() {
                QuickPlayCard(quick: quick) {
                    activeLesson = ActiveLesson(lesson: quick.lesson, review: true, reviewScope: quick.scope)
                }
            }
            ExpeditionCard()
            if let quest = model.state.quest, quest.day == DayKey.today {
                QuestCard(quest: quest) {
                    if quest.kind == .review, let quick = model.quickPlay() {
                        activeLesson = ActiveLesson(lesson: quick.lesson, review: true, reviewScope: quick.scope)
                    } else {
                        startNext()
                    }
                }
            }
            if let active = model.activeBridge {
                let fromTerritory = model.lesson(id: active.bridge.from).flatMap { model.territory(for: $0) }
                BridgeCard(bridge: active.bridge, target: active.target,
                           fromTerritory: fromTerritory, toTerritory: model.territory(for: active.target)) {
                    model.closeBridge()
                    open(active.target)
                } onDismiss: {
                    withMotion(Motion.gentle, reduce: reduceMotion) { model.closeBridge() }
                }
                .transition(.motion(.move(edge: .top).combined(with: .opacity), reduce: reduceMotion))
            }

            ForEach(model.activeTerritories) { territory in
                TerritoryHeader(territory: territory, showFocus: $showFocus)
                if let due = model.dueReview(for: territory) {
                    DueSkillsCard(due: due) {
                        activeLesson = ActiveLesson(lesson: due.lesson, review: true, reviewScope: due.scope)
                    }
                }
                if let campaigns = territory.campaigns, !campaigns.isEmpty {
                    CampaignStrip(campaigns: campaigns) { open($0) }
                }
                ForEach(Array(territory.units.enumerated()), id: \.element.id) { index, unit in
                    UnitBanner(unit: unit, number: index + 1,
                               done: unit.lessons.filter { model.record($0) != nil }.count,
                               phase: phase(of: unit, in: territory))
                    WindingPath(unit: unit, territory: territory, celebrateID: celebrateID) { lesson in
                        open(lesson)
                    }
                    if let cp = model.checkpoint(after: unit) {
                        CheckpointNode(checkpoint: cp) {
                            activeLesson = ActiveLesson(lesson: cp.lesson, review: false, checkpoint: cp)
                        }
                        .id(cp.id)
                    }
                }
            }
            ComingSoonCard()
        }
        .padding(.horizontal, Space.page)
        .padding(.bottom, Space.huge)
        .frame(maxWidth: Space.column)
        .frame(maxWidth: .infinity)
    }

    private func phase(of unit: Unit, in territory: Territory) -> UnitBanner.Phase {
        if model.unitComplete(unit) { return .complete }
        let open = unit.lessons.contains { model.nodeState($0, in: territory) != .locked }
        return open ? .active : .upcoming
    }

    private var onboarding: some View {
        OnboardingView { start in
            startAfterOnboarding = start
            onboardingDone = true
            showOnboarding = false
        }
        .typeCap()
    }

    private func handleDebugLaunch() {
        guard !debugHandled, let screen = DebugLaunch.screen else { return }
        debugHandled = true
        switch screen {
        case .onboarding: showOnboarding = true
        case .lesson: DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { startNext() }
        case .checkpoint:
            // Same entry as tapping a checkpoint node, locked or not: the intro and its rules.
            if let cp = model.checkpoints.first {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                    activeLesson = ActiveLesson(lesson: cp.lesson, review: false, checkpoint: cp)
                }
            }
        case .results, .gallery: debugCover = screen
        case .path, .map, .fieldbook: break
        }
    }

    @ViewBuilder
    private func debugView(_ screen: DebugLaunch.Screen) -> some View {
        #if DEBUG
        switch screen {
        case .results:
            if let lesson = model.nextLesson ?? model.allLessons.first {
                // Same backdrop LessonView gives it in the real flow.
                ResultsView(lesson: lesson, outcome: DebugSamples.outcome(for: lesson)) { debugCover = nil }
                    .background(Theme.background.ignoresSafeArea())
                    .typeCap()
            }
        case .gallery:
            DesignGallery().typeCap()
        default:
            EmptyView()
        }
        #endif
    }

    private func afterOnboarding() {
        guard startAfterOnboarding else { return }
        startAfterOnboarding = false
        // Let the cover finish leaving before the lesson cover arrives.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { startNext() }
    }

    private func startNext() {
        guard let next = model.nextLesson else { return }
        open(next)
    }

    private func open(_ lesson: Lesson) {
        let review = model.record(lesson) != nil
        lastOpenedID = lesson.id
        activeLesson = ActiveLesson(lesson: lesson, review: review)
    }

    // MARK: Scrolling

    private func scrollToCurrent(_ proxy: ScrollViewProxy, delay: Double = 0.4) {
        guard let next = model.nextLesson else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            // Already comfortably in view (a new path, say): leave the top of the screen alone
            // rather than nudge the header half under the status bar.
            if let f = nodeFrame, viewportHeight > 0, f.minY >= 0, f.maxY <= viewportHeight * 0.8 { return }
            if reduceMotion {
                proxy.scrollTo(next.id, anchor: .center)
            } else {
                withAnimation(Motion.scroll) { proxy.scrollTo(next.id, anchor: .center) }
            }
        }
    }

    /// Back from a lesson: show the node that just changed, let it pop, then glide to what's next.
    private func returned(_ proxy: ScrollViewProxy) {
        guard let id = lastOpenedID else { scrollToCurrent(proxy, delay: 0.3); return }
        lastOpenedID = nil
        let finished = model.lesson(id: id).flatMap { model.record($0) } != nil
        guard finished, !reduceMotion else { scrollToCurrent(proxy, delay: 0.3); return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            withAnimation(Motion.scroll) { proxy.scrollTo(id, anchor: .center) }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.85) { celebrateID = id }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.9) {
            celebrateID = nil
            scrollToCurrent(proxy, delay: 0)
        }
    }

    private func updateJump(_ frame: CGRect?, height: CGFloat) {
        var edge: VerticalEdge?
        if let f = frame {
            if f.maxY < 0 { edge = .top } else if f.minY > height { edge = .bottom }
        }
        guard edge != jumpEdge else { return }
        withMotion(Motion.bouncy, reduce: reduceMotion) { jumpEdge = edge }
    }
}

struct ActiveLesson: Identifiable {
    let lesson: Lesson
    let review: Bool
    var checkpoint: Checkpoint? = nil
    var reviewScope: [Lesson]? = nil
    var id: String { lesson.id + (review ? "-r" : "") }
}

// MARK: - Geometry plumbing

/// Center of each node, so the trail can be drawn between them.
struct NodeCenterKey: PreferenceKey {
    static var defaultValue: [String: Anchor<CGPoint>] = [:]
    static func reduce(value: inout [String: Anchor<CGPoint>], nextValue: () -> [String: Anchor<CGPoint>]) {
        value.merge(nextValue()) { _, new in new }
    }
}

/// Frame of the current node in the path viewport, for the jump button.
struct CurrentNodeFrameKey: PreferenceKey {
    static var defaultValue: CGRect? = nil
    static func reduce(value: inout CGRect?, nextValue: () -> CGRect?) {
        if let next = nextValue() { value = next }
    }
}

struct JumpToCurrentButton: View {
    let edge: VerticalEdge
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: edge == .top ? "arrow.up" : "arrow.down")
                .font(Typo.iconM)
                .foregroundStyle(Theme.onTeal)
                .frame(width: 52, height: 52)
                .background(Circle().fill(Theme.teal).ledge(Theme.tealDeep))
        }
        .buttonStyle(NodePressStyle())
        .accessibilityLabel("Jump to your current lesson")
    }
}

// MARK: - Bridge across territories

struct BridgeCard: View {
    let bridge: Bridge
    let target: Lesson
    var fromTerritory: Territory?
    var toTerritory: Territory?
    var onOpen: () -> Void
    var onDismiss: () -> Void
    @Environment(AppModel.self) private var model
    /// One Atlas opener, picked when the card first appears (KIA-053).
    @State private var opener: AtlasLine?

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            HStack {
                Text("Across the map").eyebrow(Theme.skyText)
                Spacer()
                BridgeRoute(fromIcon: fromTerritory?.icon ?? "mappin", toIcon: toTerritory?.icon ?? target.icon)
                    .frame(width: 150)
            }
            if let opener {
                Text(opener.text)
                    .font(Typo.footnote)
                    .foregroundStyle(Theme.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            AtlasBubble(line: AtlasLine(text: bridge.line, mood: .teasing), size: 44)
            AdaptiveStack(spacing: Space.s) {
                Button(action: onOpen) {
                    Label(toTerritory.map { "\($0.name): \(target.title)" } ?? target.title, systemImage: target.icon)
                        .lineLimit(2)
                }
                .buttonStyle(ChunkyButtonStyle.sky)
                .accessibilityHint("Opens a lesson in another territory")
                Button("Not now", action: onDismiss)
                    .buttonStyle(QuietButtonStyle())
            }
        }
        .padding(Space.l)
        .cardSurface(radius: Radius.panel, border: Theme.sky.opacity(0.5), lineWidth: Stroke.regular)
        .onAppear { if opener == nil { opener = model.voice.line(.bridgeOpen) } }
    }
}

/// Two territory badges with a dotted route and a traveler moving along it.
struct BridgeRoute: View {
    let fromIcon: String
    let toIcon: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var travel = false

    var body: some View {
        HStack(spacing: Space.xs) {
            IconBadge(symbol: fromIcon, fill: Theme.teal, foreground: Theme.onTeal, size: 32, font: Typo.iconS, shape: .rounded)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Path { p in
                        p.move(to: CGPoint(x: 0, y: geo.size.height / 2))
                        p.addLine(to: CGPoint(x: geo.size.width, y: geo.size.height / 2))
                    }
                    .stroke(Theme.sky.opacity(0.6), style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [0.5, 7]))
                    Circle().fill(Theme.sky)
                        .frame(width: 10, height: 10)
                        .offset(x: travel ? geo.size.width - 10 : 0)
                        .opacity(reduceMotion ? 0 : 1)
                }
            }
            .frame(height: 12)
            IconBadge(symbol: toIcon, fill: Theme.sky, foreground: Theme.onSky, size: 32, font: Typo.iconS, shape: .rounded)
        }
        .accessibilityHidden(true)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(Motion.travelLoop) { travel = true }
        }
    }
}

// MARK: - Quick play

/// One tap to a short mixed review. Always there once something has been learned, so a spare minute has a use.
struct QuickPlayCard: View {
    let quick: QuickPlay
    var onStart: () -> Void

    var body: some View {
        Button(action: onStart) {
            HStack(spacing: Space.m) {
                IconBadge(symbol: "bolt.fill", fill: Theme.sky, foreground: Theme.onSky, size: 48)
                VStack(alignment: .leading, spacing: Space.xxs) {
                    Text("Quick play").eyebrow(Theme.skyText)
                    Text(quick.dueCount == 0 ? "A minute to keep skills warm" : "\(quick.dueCount) due, a minute")
                        .font(Typo.headline).foregroundStyle(Theme.ink)
                    Text("Three questions from across the map")
                        .font(Typo.footnote).foregroundStyle(Theme.inkSoft)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(Typo.iconS).foregroundStyle(Theme.skyText)
            }
            .padding(Space.l)
        }
        .buttonStyle(PressableCardStyle(border: Theme.sky.opacity(0.6), ledge: Theme.skyDeep.opacity(0.5)))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(quick.dueCount == 0 ? "Quick play, a minute to keep skills warm" : "Quick play, \(quick.dueCount) skills due")
        .accessibilityHint("Starts a three question review across every territory")
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Due skills (territory-wide review)

struct DueSkillsCard: View {
    let due: DueReview
    var onStart: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: onStart) {
            HStack(spacing: Space.m) {
                IconBadge(symbol: "clock.badge.checkmark", fill: Theme.gold, foreground: Theme.onGold, size: 48)
                    .symbolEffect(.pulse, options: .repeating, isActive: !reduceMotion)
                    .overlay(alignment: .topTrailing) {
                        Text("\(due.dueCount)")
                            .font(Typo.micro)
                            .foregroundStyle(Theme.onCoral)
                            .padding(.horizontal, Space.xs + 2)
                            .frame(minWidth: 22, minHeight: 22)
                            .background(Capsule().fill(Theme.coral).overlay(Capsule().strokeBorder(Theme.surface, lineWidth: 2)))
                            .offset(x: 6, y: -6)
                    }
                VStack(alignment: .leading, spacing: Space.xxs) {
                    Text("Fading skills").eyebrow(Theme.goldText)
                    Text(due.dueCount == 1 ? "1 skill due" : "\(due.dueCount) skills due")
                        .font(Typo.headline).foregroundStyle(Theme.ink)
                    Text("Three quick questions, due skills first")
                        .font(Typo.footnote).foregroundStyle(Theme.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(Typo.iconS).foregroundStyle(Theme.goldText)
            }
            .padding(Space.l)
        }
        .buttonStyle(PressableCardStyle(border: Theme.gold.opacity(0.7), ledge: Theme.goldDeep.opacity(0.5)))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(due.territory.name), \(due.dueCount == 1 ? "1 skill" : "\(due.dueCount) skills") due")
        .accessibilityHint("Starts a three question review")
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Checkpoint node (KIA-023)

/// A hexagonal gate at the end of a unit. Locked, open (glowing) or cleared (gold, with its landmark).
struct CheckpointNode: View {
    let checkpoint: Checkpoint
    var onOpen: () -> Void
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var glow = false

    var body: some View {
        let unlocked = model.isUnlocked(checkpoint)
        let cleared = model.isCleared(checkpoint)
        let fill: Color = cleared ? Theme.gold : (unlocked ? Theme.sky : Theme.locked)
        let deep: Color = cleared ? Theme.goldDeep : (unlocked ? Theme.skyDeep : Theme.line)
        let ink: Color = cleared ? Theme.onGold : (unlocked ? Theme.onSky : Theme.inkSoft)
        Button(action: onOpen) {
            VStack(spacing: Space.s) {
                ZStack {
                    if unlocked && !cleared {
                        HexShape().stroke(Theme.sky.opacity(0.35), lineWidth: 7)
                            .frame(width: 112, height: 126)
                            .scaleEffect(glow ? 1.07 : 0.97)
                            .opacity(glow ? 0.4 : 1)
                    }
                    HexShape().fill(fill)
                        .frame(width: 92, height: 104)
                        .ledge(deep, depth: Depth.node)
                    if !unlocked {
                        HexShape().stroke(Theme.inkSoft.opacity(0.5), style: StrokeStyle(lineWidth: 2, dash: [6, 5]))
                            .frame(width: 84, height: 96)
                    }
                    Ellipse().fill(unlocked ? Theme.gloss : Color.clear)
                        .frame(width: 48, height: 16)
                        .offset(y: -30)
                    Image(systemName: cleared ? "flag.checkered" : (unlocked ? checkpoint.lesson.icon : "lock.fill"))
                        .font(Typo.iconL)
                        .foregroundStyle(ink)
                }
                .frame(width: 120, height: 132)

                Text(cleared ? checkpoint.meta.landmark : "Checkpoint")
                    .eyebrow(cleared ? Theme.goldText : (unlocked ? Theme.skyText : Theme.inkSoft))
                Text(checkpoint.meta.title)
                    .font(Typo.headline).foregroundStyle(Theme.ink)
                    .multilineTextAlignment(.center)
                Text(unlocked ? (cleared ? "Cleared. Practice a fresh case any time." : "Three decisions. Get two right on the first try. Fix any misses.")
                              : "Finish this unit to open it")
                    .font(Typo.footnote).foregroundStyle(Theme.inkSoft)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 300)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, Space.s)
        }
        .buttonStyle(NodePressStyle())
        .disabled(!unlocked)
        .opacity(unlocked ? 1 : 0.75)
        .onAppear {
            guard unlocked, !cleared, !reduceMotion else { return }
            withAnimation(Motion.idleLoop) { glow = true }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Checkpoint, \(checkpoint.meta.title)")
        .accessibilityValue(cleared ? "Cleared, \(checkpoint.meta.landmark) charted" : (unlocked ? "Open" : "Locked until the unit is done"))
        .accessibilityHint(unlocked ? "Three decisions. Two right on the first try clears it" : "")
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Header

struct StatsHeader: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        // One row when it fits; at large text sizes the pills wrap instead of truncating.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Space.s) {
                pills
                Spacer(minLength: 0)
                rankBadge
            }
            VStack(alignment: .leading, spacing: Space.s) {
                HStack(spacing: Space.s) {
                    pills
                }
                rankBadge
            }
            VStack(alignment: .leading, spacing: Space.s) {
                pills
                rankBadge
            }
        }
        .padding(.top, Space.s)
    }

    @ViewBuilder
    private var pills: some View {
        StatPill(symbol: "flame.fill", value: "\(model.displayStreak)",
                 color: model.goalMetToday ? Theme.coral : Theme.inkSoft, label: "Day streak")
        StatPill(symbol: "shield.lefthalf.filled", value: "\(model.state.shields)",
                 color: Theme.sky, label: "Streak shields")
        StatPill(symbol: "star.fill", value: "\(model.state.xp)", color: Theme.gold, label: "Total XP")
        InkPill()
    }

    @ViewBuilder
    private var rankBadge: some View {
        if let t = model.territories.first {
            let rank = model.rank(t)
            Image(systemName: rank.symbol)
                .font(Typo.iconS)
                .foregroundStyle(Theme.tealText)
                .frame(width: 36, height: 36)
                .background(Circle().fill(Theme.tealWash))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Rank: \(rank.title)")
        }
    }
}

struct StatPill: View {
    var symbol: String
    var value: String
    var color: Color
    var label: String

    var body: some View {
        HStack(spacing: Space.xs) {
            Image(systemName: symbol).font(Typo.iconS).foregroundStyle(color)
                .symbolEffect(.bounce, value: value)
            Text(value).font(Typo.statSmall).foregroundStyle(Theme.ink)
                .contentTransition(.numericText())
        }
        .padding(.horizontal, Space.m)
        .padding(.vertical, Space.s)
        .background(Capsule().fill(Theme.surface).overlay(Capsule().strokeBorder(Theme.line, lineWidth: Stroke.hairline)))
        .motion(Motion.snappy, value: value)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(label) \(value)")
    }
}

// MARK: - Daily goal

struct DailyGoalCard: View {
    @Environment(AppModel.self) private var model
    var onStart: () -> Void

    var body: some View {
        Panel {
            HStack(spacing: Space.l) {
                ZStack {
                    Circle().stroke(Theme.line, lineWidth: 7)
                    Circle()
                        .trim(from: 0, to: model.goalMetToday ? 1 : 0.02)
                        .stroke(Theme.gold, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .motion(Motion.gentle, value: model.goalMetToday)
                    Image(systemName: model.goalMetToday ? "checkmark" : "target")
                        .font(Typo.iconM)
                        .foregroundStyle(model.goalMetToday ? Theme.gold : Theme.inkSoft)
                        .contentTransition(.symbolEffect(.replace))
                }
                .frame(width: 54, height: 54)
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: Space.xs) {
                    Text(model.goalMetToday ? "Goal done. Keep exploring?" : "Today's goal: 1 lesson")
                        .font(Typo.headline).foregroundStyle(Theme.ink)
                    Text(subtitle).font(Typo.footnote).foregroundStyle(Theme.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            if model.nextLesson != nil {
                Button(model.goalMetToday ? "Keep going" : "Start", action: onStart)
                    .buttonStyle(ChunkyButtonStyle.gold)
                    .padding(.top, Space.m)
            }
        }
    }

    private var subtitle: String {
        let n = model.state.todayKey == DayKey.today ? model.state.nodesToday : 0
        switch n {
        case 0: return "About 3 minutes. Streak's on the line."
        case 1, 2: return "\(n) done today. Hit 3 for a heavy-day bonus: shield, scouting, artifact."
        default: return "\(n) done today. Heavy day. Atlas is impressed."
        }
    }
}

// MARK: - Territory and units

struct TerritoryHeader: View {
    @Environment(AppModel.self) private var model
    var territory: Territory
    @Binding var showFocus: Bool

    var body: some View {
        let rank = model.rank(territory)
        let score = model.rankScore(territory)
        AdaptiveStack(spacing: Space.m) {
            IconBadge(symbol: territory.icon, fill: Theme.teal, foreground: Theme.onTeal, size: 42, shape: .rounded)
            VStack(alignment: .leading, spacing: Space.xs) {
                Text(territory.name).font(Typo.title3).foregroundStyle(Theme.ink)
                    .accessibilityAddTraits(.isHeader)
                HStack(spacing: Space.s) {
                    Text(rank.title).font(Typo.caption).foregroundStyle(Theme.tealText)
                        .lineLimit(1).fixedSize()
                    if let next = rank.next {
                        // The bar gives way before a rank name ever wraps mid-word.
                        ProgressView(value: min(1, max(0, (score - rank.threshold) / (next.threshold - rank.threshold))))
                            .tint(Theme.teal)
                            .frame(minWidth: 28, maxWidth: 70)
                            .accessibilityHidden(true)
                        Text(next.title).font(Typo.caption).foregroundStyle(Theme.inkSoft)
                            .lineLimit(1).fixedSize()
                    }
                }
            }
            Spacer()
            Button { showFocus = true } label: {
                Label(model.focusTerritoryID == nil ? "Focus" : "Focused", systemImage: "scope")
                    .font(Typo.footnoteBold)
                    .padding(.horizontal, Space.m).padding(.vertical, Space.s)
                    .background(Capsule().fill(model.focusTerritoryID == nil ? Theme.surface : Theme.goldWash))
                    .overlay(Capsule().strokeBorder(Theme.line, lineWidth: Stroke.hairline))
                    .frame(minHeight: Hit.min)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(Theme.ink)
        }
        .padding(.top, Space.s)
    }
}

/// Unit header on the path: number, title, blurb and a progress ring. Gold when complete,
/// teal while it's the open unit, quiet when it's still ahead in the fog.
struct UnitBanner: View {
    enum Phase { case upcoming, active, complete }

    var unit: Unit
    var number: Int
    var done: Int
    var phase: Phase

    private var fill: Color {
        switch phase {
        case .complete: Theme.gold
        case .active: Theme.teal
        case .upcoming: Theme.locked
        }
    }

    private var deep: Color {
        switch phase {
        case .complete: Theme.goldDeep
        case .active: Theme.tealDeep
        case .upcoming: Theme.line
        }
    }

    private var ink: Color {
        switch phase {
        case .complete: Theme.onGold
        case .active: Theme.onTeal
        case .upcoming: Theme.inkSoft
        }
    }

    private var symbol: String {
        switch phase {
        case .complete: "checkmark.seal.fill"
        case .active: "map.fill"
        case .upcoming: "lock.fill"
        }
    }

    var body: some View {
        let total = max(1, unit.lessons.count)
        let progress = Double(done) / Double(total)
        HStack(spacing: Space.m) {
            VStack(alignment: .leading, spacing: Space.xs) {
                Text("Unit \(number)").eyebrow(ink.opacity(0.8))
                Text(unit.title).font(Typo.headline).foregroundStyle(ink)
                Text(unit.blurb).font(Typo.footnote).foregroundStyle(ink.opacity(0.85))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: Space.s)
            ZStack {
                Circle().stroke(ink.opacity(0.2), lineWidth: 5)
                Circle().trim(from: 0, to: CGFloat(progress))
                    .stroke(ink, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .motion(Motion.gentle, value: progress)
                Image(systemName: symbol).font(Typo.iconS).foregroundStyle(ink)
            }
            .frame(width: 48, height: 48)
        }
        .padding(Space.l)
        .background(
            RoundedRectangle(cornerRadius: Radius.panel, style: .continuous)
                .fill(fill)
                .ledge(deep)
        )
        .padding(.top, Space.s)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Unit \(number), \(unit.title)")
        .accessibilityValue(phase == .complete ? "Complete" : "\(done) of \(unit.lessons.count) lessons done")
        .accessibilityAddTraits(.isHeader)
    }
}

/// Duolingo-style snake of nodes joined by a trail. The trail is solid gold up to the furthest
/// charted node and dotted beyond it.
struct WindingPath: View {
    @Environment(AppModel.self) private var model
    var unit: Unit
    var territory: Territory
    var celebrateID: String? = nil
    var onTap: (Lesson) -> Void

    static let amplitude: Double = 70

    /// Horizontal shift of node `i` from the center line.
    static func shift(_ i: Int) -> CGFloat { CGFloat(sin(Double(i) * 1.15) * amplitude) }

    var body: some View {
        let next = model.nextLesson
        VStack(spacing: Space.xxxl) {
            ForEach(Array(unit.lessons.enumerated()), id: \.element.id) { i, lesson in
                let state = model.nodeState(lesson, in: territory)
                let record = model.record(lesson)
                let x = Self.shift(i)
                NodeButton(lesson: lesson, state: state, isNext: next == lesson,
                           flawless: (record?.bestAccuracy ?? 0) >= 0.999,
                           retention: record?.retention() ?? 1,
                           celebrate: celebrateID == lesson.id,
                           atlasSide: x > 0 ? .leading : .trailing) {
                    onTap(lesson)
                }
                .padding(.leading, max(0, x * 2))
                .padding(.trailing, max(0, -x * 2))
                .frame(maxWidth: .infinity)
                .id(lesson.id)
            }
        }
        .padding(.vertical, Space.xl)
        .backgroundPreferenceValue(NodeCenterKey.self) { anchors in
            GeometryReader { proxy in
                ForEach(0..<max(0, unit.lessons.count - 1), id: \.self) { i in
                    if let a = anchors[unit.lessons[i].id], let b = anchors[unit.lessons[i + 1].id] {
                        let reached = model.record(unit.lessons[i + 1]) != nil
                        TrailSegment(from: proxy[a], to: proxy[b])
                            .stroke(reached ? Theme.gold.opacity(0.55) : Theme.line,
                                    style: StrokeStyle(lineWidth: reached ? 10 : 8, lineCap: .round, dash: reached ? [] : [0.5, 16]))
                    }
                }
            }
            .accessibilityHidden(true)
        }
    }
}

/// An S-curve from one node center to the next.
struct TrailSegment: Shape {
    var from: CGPoint
    var to: CGPoint

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let midY = (from.y + to.y) / 2
        p.move(to: from)
        p.addCurve(to: to, control1: CGPoint(x: from.x, y: midY), control2: CGPoint(x: to.x, y: midY))
        return p
    }
}

struct NodeButton: View {
    @Environment(AppModel.self) private var model
    var lesson: Lesson
    var state: NodeState
    var isNext: Bool
    var flawless: Bool = false
    var retention: Double = 1
    var celebrate: Bool = false
    var atlasSide: HorizontalEdge = .trailing
    var action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulse = false
    @State private var tapCount = 0
    @State private var lockedTaps = 0
    @State private var shake: CGFloat = 0
    @State private var pop = false
    @State private var burst = 0

    static let size: CGFloat = 72
    static let frame: CGFloat = 96

    private var fill: Color {
        switch state {
        case .done: Theme.gold
        case .current: Theme.teal
        case .faded: Theme.gold.opacity(0.45)
        case .scouted: Theme.sky
        case .locked: Theme.locked
        }
    }

    private var shadow: Color {
        switch state {
        case .done: Theme.goldDeep
        case .current: Theme.tealDeep
        case .faded: Theme.goldDeep.opacity(0.5)
        case .scouted: Theme.skyDeep
        case .locked: Theme.line
        }
    }

    private var foreground: Color {
        switch state {
        case .done, .faded: Theme.onGold
        case .current: Theme.onTeal
        case .scouted: Theme.onSky
        case .locked: Theme.inkSoft
        }
    }

    private var symbol: String {
        switch state {
        case .locked: "lock.fill"
        case .faded: "arrow.clockwise"
        case .done: "checkmark"
        default: lesson.icon
        }
    }

    private var stateDescription: String {
        switch state {
        case .done: flawless ? "Charted, flawless" : "Charted"
        case .faded: "Fading, \(Int((retention * 100).rounded())) percent remembered"
        case .current: "Up next"
        case .scouted: "Scouted, open early"
        case .locked: "Finish the lessons before it to open"
        }
    }

    private var hint: String {
        switch state {
        case .locked: ""
        case .done: "Replays it as a review"
        case .faded: "Starts a quick review to relight it"
        default: "Starts the lesson"
        }
    }

    var body: some View {
        VStack(spacing: Space.s) {
            Button(action: tapped) {
                medallion
            }
            .buttonStyle(NodePressStyle())
            .anchorPreference(key: NodeCenterKey.self, value: .center) { [lesson.id: $0] }
            .modifier(ShakeEffect(animatableData: shake))
            .background {
                if isNext {
                    GeometryReader { g in
                        Color.clear.preference(key: CurrentNodeFrameKey.self, value: g.frame(in: .named(PathView.space)))
                    }
                }
            }
            .overlay(alignment: .top) {
                if isNext { startTag.offset(y: -26) }
            }
            .overlay {
                if isNext {
                    AtlasView(mood: state == .faded ? .thinking : .excited, size: 46)
                        .offset(x: atlasSide == .leading ? -100 : 100, y: 8)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .accessibilityLabel(state == .locked ? "Locked lesson" : lesson.title)
            .accessibilityValue(stateDescription)
            .accessibilityHint(hint)

            Text(state == .locked && !model.state.previewedLessons.contains(lesson.id) ? "???" : lesson.title)
                .font(Typo.footnoteBold)
                .foregroundStyle(state == .locked ? Theme.inkSoft : Theme.ink)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .padding(.horizontal, Space.s)
                .padding(.vertical, Space.xxs)
                .background(RoundedRectangle(cornerRadius: Radius.chip, style: .continuous).fill(Theme.background.opacity(0.92)))
                .frame(maxWidth: 170)
                .accessibilityHidden(true)
        }
        .sensoryFeedback(Haptic.tap, trigger: tapCount)
        .soundEffect(.tap, trigger: tapCount)
        .sensoryFeedback(Haptic.select, trigger: lockedTaps)
        .soundEffect(.select, trigger: lockedTaps)
        .sensoryFeedback(Haptic.reveal, trigger: burst)
        .soundEffect(.reveal, trigger: burst)
        .onAppear { startPulse() }
        .onChange(of: isNext) { _, _ in startPulse() }
        .onChange(of: celebrate) { _, on in
            if on { celebrateNow() }
        }
    }

    private var medallion: some View {
        ZStack {
            if isNext {
                Circle().stroke(Theme.teal.opacity(0.3), lineWidth: 7)
                    .frame(width: 92, height: 92)
                    .scaleEffect(pulse ? 1.08 : 0.97)
                    .opacity(pulse ? 0.5 : 1)
            }
            if state == .faded {
                Circle().stroke(Theme.line, lineWidth: 5)
                    .frame(width: 88, height: 88)
                Circle().trim(from: 0, to: CGFloat(max(0.05, retention)))
                    .stroke(Theme.gold, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .frame(width: 88, height: 88)
            }
            if state == .scouted {
                Circle().strokeBorder(Theme.sky, style: StrokeStyle(lineWidth: 3, dash: [5, 6]))
                    .frame(width: 90, height: 90)
            }
            Circle().fill(fill)
                .frame(width: Self.size, height: Self.size)
                .ledge(shadow, depth: Depth.node)
            Ellipse().fill(state == .locked ? Color.clear : Theme.gloss)
                .frame(width: Self.size * 0.55, height: Self.size * 0.2)
                .offset(y: -Self.size * 0.26)
            Image(systemName: symbol)
                .font(Typo.iconL)
                .foregroundStyle(foreground)
                .contentTransition(.symbolEffect(.replace))
            RingPulse(trigger: burst, color: Theme.gold, size: Self.size)
            SparkleBurst(trigger: burst, color: Theme.gold, radius: 46)
        }
        .frame(width: Self.frame, height: Self.frame)
        .overlay(alignment: .topTrailing) {
            if flawless && state == .done {
                Image(systemName: "star.fill")
                    .font(Typo.micro)
                    .foregroundStyle(Theme.onGold)
                    .frame(width: 24, height: 24)
                    .background(Circle().fill(Theme.gold).overlay(Circle().strokeBorder(Theme.surface, lineWidth: 2)))
                    .offset(x: -6, y: 6)
            }
        }
        .scaleEffect(pop ? 1.15 : 1)
    }

    private var startTag: some View {
        Text(state == .faded ? "Relight" : "Start")
            .eyebrow(Theme.tealText)
            .lineLimit(1)
            .fixedSize()
            .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            .padding(.horizontal, Space.m)
            .padding(.vertical, Space.xs + 2)
            .background(
                Capsule().fill(Theme.surfaceRaised)
                    .overlay(Capsule().strokeBorder(Theme.teal.opacity(0.5), lineWidth: Stroke.regular))
            )
            .overlay(alignment: .bottom) {
                Triangle().fill(Theme.surfaceRaised)
                    .frame(width: 12, height: 7)
                    .rotationEffect(.degrees(180))
                    .offset(y: 6)
            }
            .offset(y: pulse ? -4 : 0)
            .accessibilityHidden(true)
    }

    private func tapped() {
        if state == .locked {
            lockedTaps += 1
            guard !reduceMotion else { return }
            withAnimation(.linear(duration: Motion.standard)) { shake += 1 }
            return
        }
        tapCount += 1
        action()
    }

    private func startPulse() {
        guard isNext, !reduceMotion else { pulse = false; return }
        pulse = false
        withAnimation(Motion.pulseLoop) { pulse = true }
    }

    private func celebrateNow() {
        burst += 1
        guard !reduceMotion else { return }
        withAnimation(Motion.celebrate) { pop = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            withAnimation(Motion.gentle) { pop = false }
        }
    }
}

struct NodePressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .offset(y: configuration.isPressed ? Depth.node - 1 : 0)
            .motion(Motion.press, value: configuration.isPressed)
    }
}

struct ComingSoonCard: View {
    var body: some View {
        Panel {
            HStack(spacing: Space.l) {
                Image(systemName: "cloud.fog.fill").font(Typo.iconL).foregroundStyle(Theme.inkSoft)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: Space.xs) {
                    Text("Beyond the fog").font(Typo.headline).foregroundStyle(Theme.ink)
                    Text("Atlas and ChatGPT are charting more every week: 145 lessons are mapped across all three territories.")
                        .font(Typo.footnote).foregroundStyle(Theme.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

struct FocusSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            AtlasBubble(line: AtlasLine(text: "Lock onto one territory and I'll keep every lesson there until you say stop.", mood: .thinking))
            ForEach(model.territories) { t in
                Button {
                    model.focusTerritoryID = (model.focusTerritoryID == t.id) ? nil : t.id
                    dismiss()
                } label: {
                    HStack {
                        Image(systemName: t.icon).accessibilityHidden(true)
                        Text(t.name).font(Typo.headline)
                        Spacer()
                        if model.focusTerritoryID == t.id {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.teal)
                                .accessibilityHidden(true)
                        }
                    }
                    .padding(Space.l)
                    .frame(minHeight: Hit.min)
                    .background(RoundedRectangle(cornerRadius: Radius.card, style: .continuous).fill(Theme.surface))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(Theme.ink)
                .accessibilityAddTraits(model.focusTerritoryID == t.id ? .isSelected : [])
            }
            Button("Blended path") { model.focusTerritoryID = nil; dismiss() }
                .buttonStyle(ChunkyButtonStyle.teal)
            Spacer()
        }
        .padding(Space.xl)
        .background(Theme.background.ignoresSafeArea())
        .presentationDetents([.medium])
    }
}

// MARK: - Story campaigns

/// Optional routes through canonical lessons. Credit is shared with the main path.
struct CampaignStrip: View {
    @Environment(AppModel.self) private var model
    let campaigns: [Campaign]
    var onOpen: (Lesson) -> Void
    @State private var showArchive = false

    /// KIA-005: one campaign is featured for 7 days, then archived. Archived ones stay playable here.
    var body: some View {
        let spot = model.campaignSpotlight
        let featured = campaigns.first { $0.id == spot.featured }
        let archived = campaigns.filter { spot.archived.contains($0.id) }
        if featured != nil || !archived.isEmpty {
            VStack(alignment: .leading, spacing: Space.s) {
                if let featured {
                    Text("Story of the week").eyebrow()
                    CampaignCard(campaign: featured, onOpen: onOpen)
                        .padding(.bottom, Depth.button)
                    if let left = spot.daysLeft(today: DayKey.today) {
                        Text(left <= 1 ? "Last day, then it moves to the archive" : "\(left) days left, then it moves to the archive")
                            .font(Typo.caption)
                            .foregroundStyle(Theme.inkSoft)
                    }
                }
                if !archived.isEmpty {
                    DisclosureGroup(isExpanded: $showArchive) {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: Space.m) {
                                ForEach(archived) { c in CampaignCard(campaign: c, onOpen: onOpen) }
                            }
                            .padding(.vertical, Space.s)
                            .padding(.bottom, Depth.button)
                        }
                    } label: {
                        Text("Campaign archive (\(archived.count))")
                            .font(Typo.footnoteBold)
                            .foregroundStyle(Theme.inkSoft)
                    }
                    .tint(Theme.inkSoft)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct CampaignCard: View {
    @Environment(AppModel.self) private var model
    let campaign: Campaign
    var onOpen: (Lesson) -> Void
    /// Cards widen with the text size (capped) so titles wrap instead of truncating.
    @ScaledMetric(relativeTo: .headline) private var cardWidth: CGFloat = 210

    var body: some View {
        let installed = campaign.lessons.compactMap(model.lesson(id:))
        let done = installed.filter { model.record($0) != nil }.count
        let next = model.nextStop(campaign)
        Button {
            if let next { onOpen(next) }
        } label: {
            VStack(alignment: .leading, spacing: Space.s) {
                Text(campaign.title)
                    .font(Typo.headline)
                    .foregroundStyle(Theme.ink)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: Space.xs) {
                    ForEach(campaign.lessons, id: \.self) { id in
                        let lesson = model.lesson(id: id)
                        Circle()
                            .fill(lesson.flatMap(model.record) != nil ? Theme.gold : lesson == nil ? Theme.fog : Theme.line)
                            .overlay(Circle().stroke(lesson == nil ? Theme.line : .clear, style: StrokeStyle(lineWidth: 1, dash: [2, 2])))
                            .frame(width: 10, height: 10)
                    }
                }
                .accessibilityHidden(true)
                Text(next.map { "Next: \($0.title)" } ?? (done == installed.count && installed.count < campaign.lessons.count ? "More stops coming soon" : "Complete"))
                    .font(Typo.caption)
                    .foregroundStyle(Theme.inkSoft)
                    .lineLimit(2)
            }
            .padding(Space.l)
            .frame(width: min(cardWidth, 320), alignment: .leading)
        }
        .buttonStyle(PressableCardStyle(radius: Radius.card))
        .disabled(next == nil)
        .accessibilityElement(children: .combine)
        .accessibilityValue("\(done) of \(campaign.lessons.count) stops done")
    }
}
