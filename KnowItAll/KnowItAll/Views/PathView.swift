import SwiftUI

struct PathView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var activeLesson: ActiveLesson?
    @State private var greeting: AtlasLine?
    @State private var showFocus = false

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: Space.xxl) {
                    StatsHeader()
                    if let greeting { AtlasBubble(line: greeting) }
                    DailyGoalCard(onStart: startNext)
                    if let active = model.activeBridge {
                        BridgeCard(bridge: active.bridge, target: active.target, territoryName: model.territory(for: active.target)?.name ?? "") {
                            model.closeBridge()
                            open(active.target)
                        } onDismiss: {
                            withMotion(Motion.snappy, reduce: reduceMotion) { model.closeBridge() }
                        }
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
                        ForEach(territory.units) { unit in
                            UnitBanner(unit: unit, complete: model.unitComplete(unit))
                            WindingPath(unit: unit, territory: territory) { lesson in
                                open(lesson)
                            }
                            if let cp = model.checkpoint(after: unit) {
                                CheckpointNode(checkpoint: cp) {
                                    activeLesson = ActiveLesson(lesson: cp.lesson, review: false, checkpoint: cp)
                                }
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
            .background(Theme.background.ignoresSafeArea())
            .onAppear {
                model.rollDayIfNeeded()
                greeting = model.greeting()
                if let next = model.nextLesson {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                        if reduceMotion {
                            proxy.scrollTo(next.id, anchor: .center)
                        } else {
                            withAnimation(Motion.scroll) { proxy.scrollTo(next.id, anchor: .center) }
                        }
                    }
                }
            }
        }
        .sheet(isPresented: $showFocus) { FocusSheet() }
        #if os(iOS)
        .fullScreenCover(item: $activeLesson) { active in
            LessonView(lesson: active.lesson, review: active.review, checkpoint: active.checkpoint, reviewScope: active.reviewScope)
        }
        #else
        .sheet(item: $activeLesson) { active in
            LessonView(lesson: active.lesson, review: active.review, checkpoint: active.checkpoint, reviewScope: active.reviewScope)
                .frame(minWidth: Space.column, minHeight: 720)
        }
        #endif
    }

    private func startNext() {
        guard let next = model.nextLesson else { return }
        open(next)
    }

    private func open(_ lesson: Lesson) {
        let review = model.record(lesson) != nil
        activeLesson = ActiveLesson(lesson: lesson, review: review)
    }
}

struct ActiveLesson: Identifiable {
    let lesson: Lesson
    let review: Bool
    var checkpoint: Checkpoint? = nil
    var reviewScope: [Lesson]? = nil
    var id: String { lesson.id + (review ? "-r" : "") }
}

// MARK: - Bridge across territories

struct BridgeCard: View {
    let bridge: Bridge
    let target: Lesson
    let territoryName: String
    var onOpen: () -> Void
    var onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            Text("Across the map").eyebrow(Theme.skyText)
            AtlasBubble(line: AtlasLine(text: bridge.line, mood: .teasing), size: 44)
            HStack(spacing: Space.s) {
                Button(action: onOpen) {
                    Label(territoryName.isEmpty ? target.title : "\(territoryName): \(target.title)", systemImage: target.icon)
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
    }
}

// MARK: - Due skills (territory-wide review)

struct DueSkillsCard: View {
    let due: DueReview
    var onStart: () -> Void

    var body: some View {
        Button(action: onStart) {
            HStack(spacing: Space.m) {
                IconBadge(symbol: "clock.badge.checkmark", fill: Theme.gold, foreground: Theme.onGold)
                VStack(alignment: .leading, spacing: Space.xxs) {
                    Text(due.dueCount == 1 ? "1 skill due" : "\(due.dueCount) skills due")
                        .font(Typo.headline).foregroundStyle(Theme.ink)
                    Text("Three quick questions, due skills first")
                        .font(Typo.footnote).foregroundStyle(Theme.inkSoft)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(Typo.iconS).foregroundStyle(Theme.inkSoft)
                    .accessibilityHidden(true)
            }
            .padding(Space.m)
            .cardSurface(radius: Radius.card, border: Theme.gold.opacity(0.6), lineWidth: Stroke.regular)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(due.territory.name), \(due.dueCount) skills due")
        .accessibilityHint("Starts a three question review")
    }
}

// MARK: - Checkpoint node (KIA-023)

struct CheckpointNode: View {
    let checkpoint: Checkpoint
    var onOpen: () -> Void
    @Environment(AppModel.self) private var model

    var body: some View {
        let unlocked = model.isUnlocked(checkpoint)
        let cleared = model.isCleared(checkpoint)
        Button(action: onOpen) {
            HStack(spacing: Space.l) {
                IconBadge(symbol: cleared ? "flag.checkered" : (unlocked ? checkpoint.lesson.icon : "lock.fill"),
                          fill: cleared ? Theme.gold : (unlocked ? Theme.sky : Theme.locked),
                          foreground: cleared ? Theme.onGold : (unlocked ? Theme.onSky : Theme.inkSoft),
                          size: 54, font: Typo.iconL, shape: .rounded)
                VStack(alignment: .leading, spacing: Space.xs) {
                    Text(cleared ? checkpoint.meta.landmark : "Checkpoint")
                        .eyebrow(cleared ? Theme.goldText : Theme.skyText)
                    Text(checkpoint.meta.title).font(Typo.headline).foregroundStyle(Theme.ink)
                    Text(unlocked ? "Three decisions. Get two right on the first try. Fix any misses." : "Finish this unit to open it")
                        .font(Typo.footnote).foregroundStyle(Theme.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(Space.l)
            .background(RoundedRectangle(cornerRadius: Radius.panel, style: .continuous).fill(Theme.surface))
            .overlay(RoundedRectangle(cornerRadius: Radius.panel, style: .continuous)
                .strokeBorder(cleared ? Theme.gold : Theme.line, style: StrokeStyle(lineWidth: Stroke.regular, dash: unlocked ? [] : [6, 5])))
        }
        .buttonStyle(.plain)
        .disabled(!unlocked)
        .opacity(unlocked ? 1 : 0.7)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Checkpoint, \(checkpoint.meta.title)")
        .accessibilityValue(cleared ? "Cleared, \(checkpoint.meta.landmark) charted" : (unlocked ? "Open" : "Locked until the unit is done"))
        .accessibilityHint(unlocked ? "Three decisions. Two right on the first try clears it" : "")
    }
}

// MARK: - Header

struct StatsHeader: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(spacing: Space.s) {
            StatPill(symbol: "flame.fill", value: "\(model.displayStreak)",
                     color: model.goalMetToday ? Theme.coral : Theme.inkSoft, label: "Day streak")
            StatPill(symbol: "shield.lefthalf.filled", value: "\(model.state.shields)",
                     color: Theme.sky, label: "Streak shields")
            StatPill(symbol: "star.fill", value: "\(model.state.xp)", color: Theme.gold, label: "Total XP")
            Spacer(minLength: 0)
            if let t = model.territories.first {
                let rank = model.rank(t)
                Image(systemName: rank.symbol)
                    .font(Typo.iconS)
                    .foregroundStyle(Theme.tealText)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(Theme.tealWash))
                    .accessibilityLabel("Rank \(rank.title)")
            }
        }
        .padding(.top, Space.s)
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
            Text(value).font(Typo.statSmall).foregroundStyle(Theme.ink)
                .contentTransition(.numericText())
        }
        .padding(.horizontal, Space.m)
        .padding(.vertical, Space.s)
        .background(Capsule().fill(Theme.surface).overlay(Capsule().strokeBorder(Theme.line, lineWidth: Stroke.hairline)))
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
                    Image(systemName: model.goalMetToday ? "checkmark" : "target")
                        .font(Typo.iconM)
                        .foregroundStyle(model.goalMetToday ? Theme.gold : Theme.inkSoft)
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
        HStack(spacing: Space.m) {
            IconBadge(symbol: territory.icon, fill: Theme.teal, foreground: Theme.onTeal, size: 42, shape: .rounded)
            VStack(alignment: .leading, spacing: Space.xs) {
                Text(territory.name).font(Typo.title3).foregroundStyle(Theme.ink)
                HStack(spacing: Space.s) {
                    Text(rank.title).font(Typo.caption).foregroundStyle(Theme.tealText)
                    if let next = rank.next {
                        ProgressView(value: min(1, max(0, (score - rank.threshold) / (next.threshold - rank.threshold))))
                            .tint(Theme.teal)
                            .frame(width: 70)
                            .accessibilityHidden(true)
                        Text(next.title).font(Typo.caption).foregroundStyle(Theme.inkSoft)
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

struct UnitBanner: View {
    var unit: Unit
    var complete: Bool

    var body: some View {
        let fg = complete ? Theme.onGold : Theme.onTeal
        HStack {
            VStack(alignment: .leading, spacing: Space.xs) {
                Text(unit.title).font(Typo.headline).foregroundStyle(fg)
                Text(unit.blurb).font(Typo.footnote).foregroundStyle(fg.opacity(0.85))
            }
            Spacer()
            Image(systemName: complete ? "checkmark.seal.fill" : "map")
                .font(Typo.iconL).foregroundStyle(fg.opacity(0.9))
                .accessibilityHidden(true)
        }
        .padding(Space.l)
        .background(
            RoundedRectangle(cornerRadius: Radius.panel, style: .continuous)
                .fill(complete ? Theme.gold : Theme.teal)
                .ledge(complete ? Theme.goldDeep : Theme.tealDeep)
        )
    }
}

/// Duolingo-style snake of nodes.
struct WindingPath: View {
    @Environment(AppModel.self) private var model
    var unit: Unit
    var territory: Territory
    var onTap: (Lesson) -> Void

    var body: some View {
        VStack(spacing: Space.l) {
            ForEach(Array(unit.lessons.enumerated()), id: \.element.id) { i, lesson in
                let state = model.nodeState(lesson, in: territory)
                let isNext = model.nextLesson == lesson
                NodeButton(lesson: lesson, state: state, isNext: isNext) {
                    if state != .locked { onTap(lesson) }
                }
                .offset(x: sin(Double(i) * 1.15) * 70)
                .id(lesson.id)
            }
        }
        .padding(.vertical, Space.s)
    }
}

struct NodeButton: View {
    var lesson: Lesson
    var state: NodeState
    var isNext: Bool
    var action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulse = false
    @State private var tapCount = 0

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

    var body: some View {
        VStack(spacing: Space.s) {
            if isNext {
                Text(state == .faded ? "Review" : "Start")
                    .eyebrow(Theme.tealText)
                    .padding(.horizontal, Space.m).padding(.vertical, Space.xs)
                    .background(Capsule().fill(Theme.surfaceRaised).overlay(Capsule().strokeBorder(Theme.line, lineWidth: Stroke.hairline)))
                    .offset(y: pulse ? -3 : 3)
                    .accessibilityHidden(true)
            }
            Button {
                tapCount += 1
                action()
            } label: {
                ZStack {
                    if isNext {
                        Circle().stroke(Theme.teal.opacity(0.35), lineWidth: 6)
                            .frame(width: 92, height: 92)
                            .scaleEffect(pulse ? 1.06 : 0.96)
                    }
                    Circle()
                        .fill(fill)
                        .frame(width: 72, height: 72)
                        .ledge(shadow, depth: Depth.node)
                    Image(systemName: symbol)
                        .font(Typo.iconL)
                        .foregroundStyle(foreground)
                }
            }
            .buttonStyle(NodePressStyle())
            .sensoryFeedback(Haptic.tap, trigger: tapCount)
            Text(state == .locked ? "???" : lesson.title)
                .font(Typo.footnoteBold)
                .foregroundStyle(state == .locked ? Theme.inkSoft : Theme.ink)
        }
        .onAppear {
            guard isNext, !reduceMotion else { return }
            withAnimation(Motion.pulseLoop) { pulse = true }
        }
        .accessibilityLabel(state == .locked ? "Locked lesson" : lesson.title)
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

    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            Text("Story campaigns").eyebrow()
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Space.m) {
                    ForEach(campaigns) { c in
                        CampaignCard(campaign: c, onOpen: onOpen)
                    }
                }
            }
        }
    }
}

struct CampaignCard: View {
    @Environment(AppModel.self) private var model
    let campaign: Campaign
    var onOpen: (Lesson) -> Void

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
            .frame(width: 210, alignment: .leading)
            .cardSurface()
        }
        .buttonStyle(.plain)
        .disabled(next == nil)
        .accessibilityElement(children: .combine)
        .accessibilityValue("\(done) of \(campaign.lessons.count) stops done")
    }
}
