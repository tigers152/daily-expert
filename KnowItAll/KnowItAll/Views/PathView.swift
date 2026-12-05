import SwiftUI

struct PathView: View {
    @Environment(AppModel.self) private var model
    @State private var activeLesson: ActiveLesson?
    @State private var greeting: AtlasLine?
    @State private var showFocus = false

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 22) {
                    StatsHeader()
                    if let greeting { AtlasBubble(line: greeting) }
                    DailyGoalCard(onStart: startNext)
                    if let active = model.activeBridge {
                        BridgeCard(bridge: active.bridge, target: active.target, territoryName: model.territory(for: active.target)?.name ?? "") {
                            model.closeBridge()
                            open(active.target)
                        } onDismiss: {
                            withAnimation { model.closeBridge() }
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
                .padding(.horizontal, 16)
                .padding(.bottom, 40)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
            .background(Theme.background.ignoresSafeArea())
            .onAppear {
                model.rollDayIfNeeded()
                greeting = model.greeting()
                if let next = model.nextLesson {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                        withAnimation(.easeInOut) { proxy.scrollTo(next.id, anchor: .center) }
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
                .frame(minWidth: 560, minHeight: 720)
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
        VStack(alignment: .leading, spacing: 12) {
            Text("ACROSS THE MAP")
                .font(.system(size: 11, weight: .black, design: .rounded)).tracking(1.2)
                .foregroundStyle(Theme.sky)
            AtlasBubble(line: AtlasLine(text: bridge.line, mood: .teasing), size: 44)
            HStack(spacing: 10) {
                Button(action: onOpen) {
                    Label(territoryName.isEmpty ? target.title : "\(territoryName): \(target.title)", systemImage: target.icon)
                        .lineLimit(2)
                }
                .buttonStyle(ChunkyButtonStyle(fill: Theme.sky, shadow: Theme.tealDeep))
                .accessibilityHint("Opens a lesson in another territory")
                Button("Not now", action: onDismiss)
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.inkSoft)
                    .buttonStyle(.plain)
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 18).fill(Theme.surface))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Theme.sky.opacity(0.5), lineWidth: 2))
    }
}

// MARK: - Due skills (territory-wide review)

struct DueSkillsCard: View {
    let due: DueReview
    var onStart: () -> Void

    var body: some View {
        Button(action: onStart) {
            HStack(spacing: 12) {
                Image(systemName: "clock.badge.checkmark")
                    .font(.system(size: 20, weight: .bold)).foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Theme.gold))
                VStack(alignment: .leading, spacing: 2) {
                    Text(due.dueCount == 1 ? "1 skill due" : "\(due.dueCount) skills due")
                        .font(.display(16, weight: .heavy)).foregroundStyle(Theme.ink)
                    Text("Three quick questions, due skills first")
                        .font(.system(size: 13, weight: .medium, design: .rounded)).foregroundStyle(Theme.inkSoft)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.system(size: 14, weight: .bold)).foregroundStyle(Theme.inkSoft)
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 16).fill(Theme.surface))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Theme.gold.opacity(0.6), lineWidth: 2))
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
            HStack(spacing: 14) {
                Image(systemName: cleared ? "flag.checkered" : (unlocked ? checkpoint.lesson.icon : "lock.fill"))
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 54, height: 54)
                    .background(RoundedRectangle(cornerRadius: 14).fill(cleared ? Theme.gold : (unlocked ? Theme.sky : Theme.locked)))
                VStack(alignment: .leading, spacing: 3) {
                    Text(cleared ? checkpoint.meta.landmark.uppercased() : "CHECKPOINT")
                        .font(.system(size: 11, weight: .black, design: .rounded)).tracking(1.2)
                        .foregroundStyle(cleared ? Theme.goldDeep : Theme.sky)
                    Text(checkpoint.meta.title).font(.display(17, weight: .heavy)).foregroundStyle(Theme.ink)
                    Text(unlocked ? "Three decisions. Get two right on the first try. Fix any misses." : "Finish this unit to open it")
                        .font(.system(size: 13, weight: .medium, design: .rounded)).foregroundStyle(Theme.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 18).fill(Theme.surface))
            .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(cleared ? Theme.gold : Theme.line, style: StrokeStyle(lineWidth: 2, dash: unlocked ? [] : [6, 5])))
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
        HStack(spacing: 10) {
            StatPill(symbol: "flame.fill", value: "\(model.displayStreak)",
                     color: model.goalMetToday ? Theme.coral : Theme.inkSoft, label: "Day streak")
            StatPill(symbol: "shield.lefthalf.filled", value: "\(model.state.shields)",
                     color: Theme.sky, label: "Streak shields")
            StatPill(symbol: "star.fill", value: "\(model.state.xp)", color: Theme.gold, label: "Total XP")
            Spacer(minLength: 0)
            if let t = model.territories.first {
                let rank = model.rank(t)
                Image(systemName: rank.symbol)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Theme.teal)
                    .padding(9)
                    .background(Circle().fill(Theme.teal.opacity(0.15)))
                    .accessibilityLabel("Rank \(rank.title)")
            }
        }
        .padding(.top, 8)
    }
}

struct StatPill: View {
    var symbol: String
    var value: String
    var color: Color
    var label: String

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: symbol).font(.system(size: 15, weight: .bold)).foregroundStyle(color)
            Text(value).font(.display(16, weight: .heavy)).foregroundStyle(Theme.ink)
                .contentTransition(.numericText())
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 7)
        .background(Capsule().fill(Theme.surface).overlay(Capsule().stroke(Theme.line, lineWidth: 1.5)))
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
            HStack(spacing: 16) {
                ZStack {
                    Circle().stroke(Theme.line, lineWidth: 7)
                    Circle()
                        .trim(from: 0, to: model.goalMetToday ? 1 : 0.02)
                        .stroke(Theme.gold, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Image(systemName: model.goalMetToday ? "checkmark" : "target")
                        .font(.system(size: 18, weight: .black))
                        .foregroundStyle(model.goalMetToday ? Theme.gold : Theme.inkSoft)
                }
                .frame(width: 54, height: 54)

                VStack(alignment: .leading, spacing: 3) {
                    Text(model.goalMetToday ? "Goal done. Keep exploring?" : "Today's goal: 1 lesson")
                        .font(.display(17)).foregroundStyle(Theme.ink)
                    Text(subtitle).font(.system(size: 13, weight: .medium, design: .rounded)).foregroundStyle(Theme.inkSoft)
                }
                Spacer(minLength: 0)
            }
            if model.nextLesson != nil {
                Button(model.goalMetToday ? "Keep going" : "Start", action: onStart)
                    .buttonStyle(ChunkyButtonStyle())
                    .padding(.top, 12)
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
        HStack(spacing: 12) {
            Image(systemName: territory.icon)
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 42, height: 42)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.teal))
            VStack(alignment: .leading, spacing: 4) {
                Text(territory.name).font(.display(20)).foregroundStyle(Theme.ink)
                HStack(spacing: 6) {
                    Text(rank.title).font(.system(size: 12, weight: .heavy, design: .rounded)).foregroundStyle(Theme.teal)
                    if let next = rank.next {
                        ProgressView(value: min(1, max(0, (score - rank.threshold) / (next.threshold - rank.threshold))))
                            .tint(Theme.teal)
                            .frame(width: 70)
                        Text(next.title).font(.system(size: 12, weight: .medium, design: .rounded)).foregroundStyle(Theme.inkSoft)
                    }
                }
            }
            Spacer()
            Button { showFocus = true } label: {
                Label(model.focusTerritoryID == nil ? "Focus" : "Focused", systemImage: "scope")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .padding(.horizontal, 10).padding(.vertical, 6)
                    .background(Capsule().fill(model.focusTerritoryID == nil ? Theme.surface : Theme.gold.opacity(0.2)))
                    .overlay(Capsule().stroke(Theme.line, lineWidth: 1.5))
            }
            .buttonStyle(.plain)
            .foregroundStyle(Theme.ink)
        }
        .padding(.top, 8)
    }
}

struct UnitBanner: View {
    var unit: Unit
    var complete: Bool

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text(unit.title).font(.display(18, weight: .heavy)).foregroundStyle(.white)
                Text(unit.blurb).font(.system(size: 13, weight: .medium, design: .rounded)).foregroundStyle(.white.opacity(0.85))
            }
            Spacer()
            Image(systemName: complete ? "checkmark.seal.fill" : "map")
                .font(.system(size: 22, weight: .bold)).foregroundStyle(.white.opacity(0.9))
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(complete ? Theme.gold : Theme.teal)
                .shadow(color: complete ? Theme.goldDeep : Theme.tealDeep, radius: 0, y: 4)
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
        VStack(spacing: 18) {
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
        .padding(.vertical, 10)
    }
}

struct NodeButton: View {
    var lesson: Lesson
    var state: NodeState
    var isNext: Bool
    var action: () -> Void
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
        case .scouted: Theme.sky.opacity(0.6)
        case .locked: Theme.line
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
        VStack(spacing: 6) {
            if isNext {
                Text(state == .faded ? "REVIEW" : "START")
                    .font(.system(size: 12, weight: .black, design: .rounded))
                    .foregroundStyle(Theme.teal)
                    .padding(.horizontal, 10).padding(.vertical, 5)
                    .background(Capsule().fill(Theme.surfaceRaised).overlay(Capsule().stroke(Theme.line, lineWidth: 1.5)))
                    .offset(y: pulse ? -3 : 3)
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
                        .shadow(color: shadow, radius: 0, y: 6)
                    Image(systemName: symbol)
                        .font(.system(size: 26, weight: .bold))
                        .foregroundStyle(state == .locked ? Theme.inkSoft : .white)
                }
            }
            .buttonStyle(NodePressStyle())
            .sensoryFeedback(.impact(weight: .medium), trigger: tapCount)
            Text(state == .locked ? "???" : lesson.title)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundStyle(state == .locked ? Theme.inkSoft : Theme.ink)
        }
        .onAppear {
            guard isNext else { return }
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) { pulse = true }
        }
        .accessibilityLabel(state == .locked ? "Locked lesson" : lesson.title)
    }
}

struct NodePressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .offset(y: configuration.isPressed ? 5 : 0)
            .animation(.spring(response: 0.18, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

struct ComingSoonCard: View {
    var body: some View {
        Panel {
            HStack(spacing: 14) {
                Image(systemName: "cloud.fog.fill").font(.system(size: 26)).foregroundStyle(Theme.inkSoft)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Beyond the fog").font(.display(16)).foregroundStyle(Theme.ink)
                    Text("Atlas and ChatGPT are charting more every week: 145 lessons are mapped across all three territories.")
                        .font(.system(size: 13, weight: .medium, design: .rounded)).foregroundStyle(Theme.inkSoft)
                }
            }
        }
    }
}

struct FocusSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            AtlasBubble(line: AtlasLine(text: "Lock onto one territory and I'll keep every lesson there until you say stop.", mood: .thinking))
            ForEach(model.territories) { t in
                Button {
                    model.focusTerritoryID = (model.focusTerritoryID == t.id) ? nil : t.id
                    dismiss()
                } label: {
                    HStack {
                        Image(systemName: t.icon)
                        Text(t.name).font(.display(17))
                        Spacer()
                        if model.focusTerritoryID == t.id { Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.teal) }
                    }
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 14).fill(Theme.surface))
                }
                .buttonStyle(.plain)
                .foregroundStyle(Theme.ink)
            }
            Button("Blended path") { model.focusTerritoryID = nil; dismiss() }
                .buttonStyle(ChunkyButtonStyle(fill: Theme.teal, shadow: Theme.tealDeep))
            Spacer()
        }
        .padding(20)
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
        VStack(alignment: .leading, spacing: 8) {
            Text("STORY CAMPAIGNS")
                .font(.system(size: 12, weight: .black, design: .rounded)).tracking(1.2)
                .foregroundStyle(Theme.inkSoft)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 10) {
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
            VStack(alignment: .leading, spacing: 8) {
                Text(campaign.title)
                    .font(.display(15, weight: .heavy))
                    .foregroundStyle(Theme.ink)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 4) {
                    ForEach(campaign.lessons, id: \.self) { id in
                        let lesson = model.lesson(id: id)
                        Circle()
                            .fill(lesson.flatMap(model.record) != nil ? Theme.gold : lesson == nil ? Theme.fog : Theme.line)
                            .overlay(Circle().stroke(lesson == nil ? Theme.line : .clear, style: StrokeStyle(lineWidth: 1, dash: [2, 2])))
                            .frame(width: 10, height: 10)
                    }
                }
                Text(next.map { "Next: \($0.title)" } ?? (done == installed.count && installed.count < campaign.lessons.count ? "More stops coming soon" : "Complete"))
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(Theme.inkSoft)
                    .lineLimit(2)
            }
            .padding(14)
            .frame(width: 210, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.surface)
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Theme.line, lineWidth: 1.5)))
        }
        .buttonStyle(.plain)
        .disabled(next == nil)
    }
}
