import SwiftUI

struct LessonView: View {
    let lesson: Lesson
    let review: Bool
    var checkpoint: Checkpoint? = nil
    var reviewScope: [Lesson]? = nil
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var session: LessonSession?
    @State private var outcome: LessonOutcome?
    @State private var showHook = true
    @State private var confirmQuit = false
    @State private var cpOutcome: CheckpointOutcome?
    /// First-try results of a checkpoint's scored decisions, in order.
    @State private var firstTryLog: [Bool] = []

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            if let cpOutcome, let checkpoint, !(cpOutcome.firstClear && outcome != nil) {
                CheckpointResultView(checkpoint: checkpoint, outcome: cpOutcome, log: firstTryLog, onRetry: retryCheckpoint) { dismiss() }
                    .transition(.motion(.move(edge: .bottom).combined(with: .opacity), reduce: reduceMotion))
            } else if let outcome {
                ResultsView(lesson: lesson, outcome: outcome,
                            landmark: cpOutcome?.firstClear == true ? checkpoint?.meta.landmark : nil) { dismiss() }
                    .transition(.motion(.move(edge: .bottom).combined(with: .opacity), reduce: reduceMotion))
            } else if let session {
                if showHook {
                    HookView(lesson: lesson, review: review, checkpointTitle: checkpoint == nil ? nil : "Checkpoint") {
                        withMotion(Motion.gentle, reduce: reduceMotion) { showHook = false }
                    }
                    .transition(.opacity)
                } else {
                    player(session)
                        .transition(.opacity)
                }
            }
        }
        .onAppear {
            guard session == nil else { return }
            if let checkpoint { startCheckpoint(checkpoint); return }
            let slots = review ? model.reviewSlots(for: reviewScope ?? [lesson]) : []
            let warmUp = review ? nil : model.warmUpCard(for: lesson)
            let s = LessonSession(lesson: lesson, review: review, startingCombo: model.carriedCombo,
                                  voice: model.voice, reviewSlots: slots, warmUp: warmUp) { correct, combo in
                model.logAnswer(correct: correct, combo: combo)
            }
            s.onFirstReviewAnswer = { card, correct, role in
                if role == .due { model.recordEvidence(card: card, correct: correct) }
            }
            for slot in slots { model.markShown(slot.card) }
            session = s
            #if DEBUG
            if let correct = DebugLaunch.autoAnswer {
                // Past the intro first: the answer happens in the player, which the hook covers.
                showHook = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { DebugLaunch.drive(s, correct: correct) }
            }
            #endif
        }
        .confirmationDialog("Leave this lesson?", isPresented: $confirmQuit, titleVisibility: .visible) {
            Button("Leave", role: .destructive) { dismiss() }
            Button("Keep going", role: .cancel) {}
        } message: {
            Text("Progress in this lesson won't be saved.")
        }
        .sensoryFeedback(Haptic.warning, trigger: confirmQuit) { _, new in new }
    }

    @ViewBuilder
    private func player(_ session: LessonSession) -> some View {
        VStack(spacing: 0) {
            TopBar(session: session, checkpointLog: checkpoint == nil ? nil : firstTryLog) { confirmQuit = true }
                .padding(.horizontal, Space.page)
                .padding(.top, Space.s)

            if let current = session.current {
                ScrollView {
                    VStack(alignment: .leading, spacing: Space.m) {
                        // KIA-005: the easy opener after a few days away gets a short label so it isn't a surprise.
                        if let wid = session.warmUpQuestionID, current.card.questionId == wid, !current.isRetry {
                            Label("Welcome back. A quick one you already know.", systemImage: "hand.wave.fill")
                                .font(Typo.footnoteBold)
                                .foregroundStyle(Theme.tealText)
                        }
                        CardHost(presented: current, session: session)
                    }
                        .id(current.id)
                        .padding(.horizontal, Space.xl)
                        .padding(.top, Space.xl)
                        .padding(.bottom, Space.xxl)
                        .transition(.motion(current.isRetry ? Self.retryTransition : Self.cardTransition, reduce: reduceMotion))
                }
                .scrollBounceBehavior(.basedOnSize)
                .frame(maxWidth: Space.columnWide)
                .frame(maxWidth: .infinity)

                FeedbackBar(session: session) { advance(session) }
            }
        }
        .sensoryFeedback(trigger: session.feedback) { _, new in
            switch new {
            case .correct: Haptic.correct
            case .wrong: Haptic.wrong
            case .none: nil
            }
        }
        .soundEffect(trigger: session.feedback) { _, new in
            switch new {
            case .correct: .correct
            case .wrong: .wrong
            case .none: nil
            }
        }
        .onChange(of: session.feedback) { _, new in
            guard checkpoint != nil, let current = session.current, !current.isRetry else { return }
            switch new {
            case .correct: firstTryLog.append(true)
            case .wrong: firstTryLog.append(false)
            case .none: break
            }
        }
    }

    /// New cards slide in from the trailing edge, a little small, and leave to the leading edge.
    static let cardTransition: AnyTransition = .asymmetric(
        insertion: .move(edge: .trailing).combined(with: .scale(scale: 0.96)).combined(with: .opacity),
        removal: .move(edge: .leading).combined(with: .opacity))

    /// Second chances rise from the bottom so they read as "coming back", not "next".
    static let retryTransition: AnyTransition = .asymmetric(
        insertion: .move(edge: .bottom).combined(with: .opacity),
        removal: .move(edge: .leading).combined(with: .opacity))

    private func advance(_ session: LessonSession) {
        withMotion(Motion.gentle, reduce: reduceMotion) {
            session.advance()
        }
        if session.isFinished, let checkpoint {
            let r = model.finishCheckpoint(checkpoint, firstTry: session.firstTryCorrect, receipt: session.receipt)
            withMotion(Motion.gentle, reduce: reduceMotion) {
                cpOutcome = r
                outcome = r.lessonOutcome
            }
            return
        }
        if session.isFinished {
            let result = model.complete(lesson: lesson, accuracy: session.accuracy, xp: session.xp,
                                        bestCombo: session.bestCombo, wasReview: review, receipt: session.receipt)
            withMotion(Motion.gentle, reduce: reduceMotion) { outcome = result }
        }
    }

    private func startCheckpoint(_ cp: Checkpoint) {
        firstTryLog = []
        session = LessonSession(lesson: cp.lesson, review: false, startingCombo: 0, voice: model.voice,
                                checkpointCards: cp.cards(form: model.nextForm(cp))) { correct, combo in
            model.logAnswer(correct: correct, combo: combo)
        }
    }

    private func retryCheckpoint() {
        guard let checkpoint else { return }
        withMotion(Motion.gentle, reduce: reduceMotion) {
            cpOutcome = nil
            outcome = nil
            showHook = false
            startCheckpoint(checkpoint)
        }
    }
}

// MARK: - Gate badge

/// The hexagonal checkpoint gate, shared by the hook and the checkpoint result.
struct GateBadge: View {
    var symbol: String
    var fill: Color = Theme.sky
    var deep: Color = Theme.skyDeep
    var ink: Color = Theme.onSky
    var width: CGFloat = 96

    var body: some View {
        ZStack {
            HexShape().fill(fill)
                .ledge(deep, depth: Depth.node)
            Ellipse().fill(Theme.gloss)
                .frame(width: width * 0.5, height: width * 0.16)
                .offset(y: -width * 0.34)
            Image(systemName: symbol)
                .font(Typo.iconXL)
                .foregroundStyle(ink)
        }
        .frame(width: width, height: width * 1.13)
        .accessibilityHidden(true)
    }
}

// MARK: - Checkpoint result

struct CheckpointResultView: View {
    let checkpoint: Checkpoint
    let outcome: CheckpointOutcome
    var log: [Bool] = []
    var onRetry: () -> Void
    var onDone: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false

    var body: some View {
        VStack(spacing: Space.xxl) {
            Spacer()
            GateBadge(symbol: outcome.cleared ? "flag.checkered" : "arrow.triangle.2.circlepath",
                      fill: outcome.cleared ? Theme.gold : Theme.sky,
                      deep: outcome.cleared ? Theme.goldDeep : Theme.skyDeep,
                      ink: outcome.cleared ? Theme.onGold : Theme.onSky,
                      width: 104)
                .scaleEffect(shown ? 1 : 0.5)
                .opacity(shown ? 1 : 0)
                .animation(Motion.pick(Motion.celebrate, reduce: reduceMotion), value: shown)

            VStack(spacing: Space.s) {
                CheckpointPips(log: log, large: true)
                Text("\(outcome.firstTry) of 3 on the first try").eyebrow()
                Text(outcome.cleared ? checkpoint.meta.landmark : "Close. Try a fresh case")
                    .font(Typo.title).foregroundStyle(Theme.ink).multilineTextAlignment(.center)
                    .accessibilityAddTraits(.isHeader)
                if !outcome.cleared {
                    Text("Two right on the first try clears it. The next case uses different numbers.")
                        .font(Typo.footnote).foregroundStyle(Theme.inkSoft)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : 12)
            .animation(Motion.pick(Motion.gentle.delay(0.15), reduce: reduceMotion), value: shown)

            AtlasBubble(line: outcome.atlas ?? AtlasLine(text: outcome.cleared ? checkpoint.lesson.outro : "You fixed every miss. Two right on the first try clears it, and the next case uses different numbers.",
                                        mood: outcome.cleared ? .excited : .thinking), size: 60)
                .opacity(shown ? 1 : 0)
                .animation(Motion.pick(Motion.gentle.delay(0.35), reduce: reduceMotion), value: shown)
            Spacer()
            VStack(spacing: Space.m) {
                if !outcome.cleared {
                    Button("Try a fresh case", action: onRetry).buttonStyle(ChunkyButtonStyle.sky)
                } else {
                    Button("Practice a fresh case", action: onRetry).buttonStyle(ChunkyButtonStyle.quiet)
                }
                Button(outcome.cleared ? "Back to the map" : "Back to map", action: onDone)
                    .buttonStyle(ChunkyButtonStyle.teal)
            }
        }
        .padding(Space.xxl)
        .frame(maxWidth: Space.column)
        .onAppear { shown = true }
    }
}

/// Three pips for a checkpoint's scored decisions: right, missed or still to come.
struct CheckpointPips: View {
    let log: [Bool]
    var large = false

    var body: some View {
        HStack(spacing: large ? Space.s : Space.xs) {
            ForEach(0..<3, id: \.self) { i in
                pip(i < log.count ? log[i] : nil)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Checkpoint, first try")
        .accessibilityValue("\(log.filter { $0 }.count) right out of \(log.count). Two clears it.")
    }

    private func pip(_ result: Bool?) -> some View {
        let symbol: String
        let color: Color
        switch result {
        case .some(true):
            symbol = "checkmark.circle.fill"
            color = Theme.teal
        case .some(false):
            symbol = "xmark.circle.fill"
            color = Theme.coral
        case .none:
            symbol = "circle.dashed"
            color = Theme.inkSoft
        }
        return Image(systemName: symbol)
            .font(large ? Typo.iconL : Typo.iconM)
            .foregroundStyle(color)
            .contentTransition(.symbolEffect(.replace))
    }
}

// MARK: - Hook

struct HookView: View {
    let lesson: Lesson
    let review: Bool
    var checkpointTitle: String? = nil
    var onGo: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(AppModel.self) private var model
    @State private var shown = false
    /// The Atlas line that opens a review session (KIA-053). Picked once, with a fixed fallback.
    @State private var reviewLine: AtlasLine?

    private var isCheckpoint: Bool { checkpointTitle != nil }

    var body: some View {
        VStack(spacing: Space.l) {
            // Centered when it fits; scrolls at large text sizes so the button never gets pushed off.
            GeometryReader { geo in
                ScrollView {
                    intro
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: geo.size.height)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
            Button(isCheckpoint ? "Open the case" : (review ? "Relight it" : "Let's go"), action: onGo)
                .buttonStyle(isCheckpoint ? ChunkyButtonStyle.sky : ChunkyButtonStyle.teal)
                .keyboardShortcut(.defaultAction)
        }
        .padding(.horizontal, Space.xxl)
        .padding(.bottom, Space.xxl)
        .frame(maxWidth: Space.column)
        .onAppear {
            shown = true
            if review, !isCheckpoint, reviewLine == nil { reviewLine = model.voice.line(.dueReviewStart) }
        }
    }

    private var intro: some View {
        VStack(spacing: Space.xxl) {
            Spacer(minLength: 0)
            Group {
                if isCheckpoint {
                    GateBadge(symbol: lesson.icon)
                } else {
                    Image(systemName: lesson.icon)
                        .font(Typo.iconXL)
                        .foregroundStyle(review ? Theme.onGold : Theme.onTeal)
                        .frame(width: 104, height: 104)
                        .background(Circle().fill(review ? Theme.gold : Theme.teal).ledge(review ? Theme.goldDeep : Theme.tealDeep, depth: Depth.node))
                        .overlay(alignment: .top) {
                            Ellipse().fill(Theme.gloss).frame(width: 56, height: 18).offset(y: 12)
                        }
                        .accessibilityHidden(true)
                }
            }
            .scaleEffect(shown ? 1 : 0.4)
            .opacity(shown ? 1 : 0)
            .animation(Motion.pick(Motion.celebrate, reduce: reduceMotion), value: shown)

            VStack(spacing: Space.s) {
                Text(checkpointTitle ?? (review ? "Review" : "New ground"))
                    .eyebrow(isCheckpoint ? Theme.skyText : (review ? Theme.goldText : Theme.tealText))
                Text(lesson.title).font(Typo.title).foregroundStyle(Theme.ink).multilineTextAlignment(.center)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            .opacity(shown ? 1 : 0)
            .offset(y: shown || reduceMotion ? 0 : 14)
            .animation(Motion.pick(Motion.gentle.delay(0.12), reduce: reduceMotion), value: shown)

            if isCheckpoint {
                VStack(alignment: .leading, spacing: Space.s) {
                    rule("list.number", "Three decisions from one real case")
                    rule("checkmark.circle", "Get two right on the first try to clear it")
                    rule("arrow.uturn.backward", "A miss comes straight back until you fix it")
                }
                .padding(Space.l)
                .frame(maxWidth: .infinity, alignment: .leading)
                .cardSurface(fill: Theme.skyWash, border: Theme.sky.opacity(0.4))
                .opacity(shown ? 1 : 0)
                .animation(Motion.pick(Motion.gentle.delay(0.22), reduce: reduceMotion), value: shown)
            }

            AtlasBubble(line: AtlasLine(text: review && !lesson.cards.isEmpty ? (reviewLine?.text ?? "This one's fading. Quick questions, fresh order. Let's relight it.") : lesson.hook,
                                        mood: isCheckpoint ? .thinking : (review ? .thinking : .excited)), size: 60)
                .padding(.horizontal, Space.s)
                .opacity(shown ? 1 : 0)
                .animation(Motion.pick(Motion.gentle.delay(0.32), reduce: reduceMotion), value: shown)
            Spacer(minLength: 0)
        }
        .padding(.vertical, Space.xxl)
    }

    private func rule(_ symbol: String, _ text: String) -> some View {
        Label {
            Text(text).font(Typo.footnoteBold).foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: symbol).foregroundStyle(Theme.skyText)
        }
    }
}

// MARK: - Top bar

struct TopBar: View {
    let session: LessonSession
    /// Non-nil in a checkpoint: shows first-try pips in place of the combo.
    var checkpointLog: [Bool]? = nil
    var onClose: () -> Void

    var body: some View {
        let onFire = session.combo >= 3 && checkpointLog == nil
        HStack(spacing: Space.m) {
            Button(action: onClose) {
                Image(systemName: "xmark").font(Typo.iconM).foregroundStyle(Theme.inkSoft)
                    .frame(width: Hit.min, height: Hit.min)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.cancelAction)
            .accessibilityLabel("Close lesson")

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.line)
                    Capsule().fill(onFire ? Theme.gold : Theme.teal)
                        .frame(width: max(16, geo.size.width * session.progress))
                        .overlay(alignment: .top) {
                            Capsule().fill(Theme.gloss).frame(height: 4).padding(.horizontal, 6).padding(.top, 3)
                        }
                }
                .motion(Motion.snappy, value: session.progress)
                .motion(Motion.gentle, value: onFire)
            }
            .frame(height: 16)
            .accessibilityElement()
            .accessibilityLabel("Lesson progress")
            .accessibilityValue("\(Int((session.progress * 100).rounded())) percent")

            if let log = checkpointLog {
                CheckpointPips(log: log)
            } else {
                ComboBadge(combo: session.combo, multiplier: session.multiplier)
            }
        }
    }
}

/// Flame, count and multiplier. Heats from grey to gold (1.5x) to coral (2x, 3x) and pops when the multiplier steps up.
struct ComboBadge: View {
    let combo: Int
    let multiplier: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var milestone = 0
    @State private var pop = false
    @State private var toast = false

    private var heat: Color {
        switch combo {
        case 6...: Theme.coral
        case 3...: Theme.gold
        default: Theme.inkSoft
        }
    }

    var body: some View {
        HStack(spacing: Space.xs) {
            Image(systemName: "flame.fill")
                .font(Typo.iconM)
                .foregroundStyle(heat)
                .symbolEffect(.bounce, value: combo)
                .symbolEffect(.pulse, options: .repeating, isActive: combo >= 10 && !reduceMotion)
            Text("\(combo)")
                .font(Typo.statSmall)
                .foregroundStyle(combo >= 3 ? Theme.ink : Theme.inkSoft)
                .contentTransition(.numericText())
            if combo >= 3 {
                Text(multiplierText)
                    .font(Typo.micro)
                    .foregroundStyle(combo >= 6 ? Theme.onCoral : Theme.onGold)
                    .padding(.horizontal, Space.s - 2)
                    .padding(.vertical, Space.xxs)
                    .background(Capsule().fill(heat))
                    .contentTransition(.numericText())
                    .transition(.motion(.scale(scale: 0.4).combined(with: .opacity), reduce: reduceMotion))
            }
        }
        .scaleEffect(pop ? 1.25 : 1)
        .overlay(alignment: .bottom) {
            if toast {
                Text("\(multiplierText) XP")
                    .font(Typo.micro)
                    .foregroundStyle(combo >= 6 ? Theme.coralText : Theme.goldText)
                    .fixedSize()
                    .offset(y: 20)
                    .transition(.motion(.move(edge: .top).combined(with: .opacity), reduce: reduceMotion))
                    .accessibilityHidden(true)
            }
        }
        .frame(minWidth: 56, alignment: .trailing)
        .motion(Motion.bouncy, value: combo)
        .sensoryFeedback(Haptic.milestone, trigger: milestone)
        .soundEffect(.combo, trigger: milestone)
        .onChange(of: multiplier) { old, new in
            guard new > old else { return }
            // Let the correct-answer haptic land first.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { milestone += 1 }
            withMotion(Motion.bouncy, reduce: reduceMotion) {
                toast = true
                if !reduceMotion { pop = true }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                withMotion(Motion.gentle, reduce: reduceMotion) { pop = false }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) {
                withMotion(Motion.gentle, reduce: reduceMotion) { toast = false }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Combo \(combo)")
        .accessibilityValue(combo >= 3 ? "\(multiplierText) XP" : "")
    }

    private var multiplierText: String {
        multiplier == multiplier.rounded() ? "\(Int(multiplier))x" : String(format: "%.1fx", multiplier)
    }
}

// MARK: - Feedback bar

/// Rises from the bottom after every answer. Correct: teal, a headline that heats with the combo,
/// and the XP just earned. Wrong: coral, the explanation and where the question comes back.
struct FeedbackBar: View {
    let session: LessonSession
    var onContinue: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var baseXP = 0
    @ScaledMetric(relativeTo: .title3) private var badgeSize: CGFloat = 40

    var body: some View {
        let isConcept = session.current?.card.kind == .concept
        VStack(spacing: 0) {
            switch session.feedback {
            case .correct(let line):
                panel(correct: true, explain: nil, line: line)
            case .wrong(let explain, let line):
                panel(correct: false, explain: explain, line: line)
            case .none:
                if isConcept {
                    Button("Continue", action: onContinue)
                        .buttonStyle(ChunkyButtonStyle.teal)
                        .keyboardShortcut(.defaultAction)
                        .padding(.horizontal, Space.xl)
                        .padding(.top, Space.s)
                        .padding(.bottom, Space.xl)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .motion(Motion.snappy, value: session.feedback)
        .onAppear { baseXP = session.xp }
        .onChange(of: session.feedback) { _, new in
            switch new {
            case .none:
                baseXP = session.xp
            case .correct(let line):
                // VoiceOver focus stays on the answer, so speak the result.
                Announce.say([correctHeadline, gained > 0 ? "plus \(gained) XP" : nil, line?.text]
                    .compactMap { $0 }.joined(separator: ". "))
            case .wrong(let explain, let line):
                Announce.say(["Not quite", explain, line?.text].compactMap { $0 }.joined(separator: ". "))
            }
        }
    }

    private var gained: Int { max(0, session.xp - baseXP) }

    private var correctHeadline: String {
        if session.current?.isRetry == true { return "Fixed it" }
        switch session.combo {
        case 10...: return "Unstoppable"
        case 6...: return "On fire"
        case 3...: return "Nice streak"
        default: return "Correct"
        }
    }

    @ViewBuilder
    private func panel(correct: Bool, explain: String?, line: AtlasLine?) -> some View {
        let accent = correct ? Theme.teal : Theme.coral
        VStack(alignment: .leading, spacing: Space.m) {
            HStack(spacing: Space.m) {
                Image(systemName: correct ? "checkmark" : "xmark")
                    .font(Typo.iconM)
                    .foregroundStyle(correct ? Theme.onTeal : Theme.onCoral)
                    .frame(width: badgeSize, height: badgeSize)
                    .background(Circle().fill(accent))
                    .symbolEffect(.bounce, value: session.feedback)
                    .accessibilityHidden(true)
                Text(correct ? correctHeadline : "Not quite")
                    .font(Typo.title3)
                    .foregroundStyle(correct ? Theme.tealText : Theme.coralText)
                Spacer(minLength: 0)
                if correct && gained > 0 {
                    Text("+\(gained) XP")
                        .font(Typo.statSmall)
                        .foregroundStyle(Theme.onGold)
                        .padding(.horizontal, Space.s)
                        .padding(.vertical, Space.xs)
                        .background(Capsule().fill(Theme.gold))
                        .transition(.motion(.scale(scale: 0.5).combined(with: .opacity), reduce: reduceMotion))
                }
                if line == nil {
                    // No line to say: Atlas still reacts, small, beside the headline.
                    AtlasView(mood: correct ? .excited : .thinking, size: 34, reaction: correct ? .cheer : .wince)
                        .accessibilityHidden(true)
                }
            }
            if let explain, !explain.isEmpty {
                Text(explain)
                    .font(Typo.body)
                    .foregroundStyle(Theme.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let line {
                AtlasBubble(line: line, size: 44, reaction: correct ? .cheer : .wince)
            }
            if !correct {
                Label(session.isCheckpoint ? "Fix it now. It comes straight back." : "It comes back at the end of the lesson.",
                      systemImage: "arrow.uturn.backward")
                    .font(Typo.caption)
                    .foregroundStyle(Theme.inkSoft)
            }
            Button(correct ? "Continue" : "Got it", action: onContinue)
                .buttonStyle(correct ? ChunkyButtonStyle.teal : ChunkyButtonStyle.coral)
                .keyboardShortcut(.defaultAction)
        }
        .padding(.horizontal, Space.xl)
        .padding(.top, Space.l)
        .padding(.bottom, Space.xl)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            (correct ? Theme.tealWash : Theme.coralWash)
                .background(Theme.background)
                .overlay(alignment: .top) { Rectangle().fill(accent.opacity(0.5)).frame(height: 2) }
                .ignoresSafeArea(edges: .bottom)
        )
        .transition(.motion(.move(edge: .bottom).combined(with: .opacity), reduce: reduceMotion))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(correct ? correctHeadline : "Not quite")
    }
}

// MARK: - Card host

struct CardHost: View {
    let presented: PresentedCard
    let session: LessonSession

    private var locked: Bool { session.feedback != .none }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            if session.isReview, let role = session.role(of: presented.card), !presented.isRetry {
                Label(role == .due ? "Due skill" : "Practice", systemImage: role == .due ? "clock.badge.checkmark" : "figure.run")
                    .font(Typo.caption)
                    .foregroundStyle(role == .due ? Theme.tealText : Theme.inkSoft)
                    .padding(.horizontal, Space.s)
                    .padding(.vertical, Space.xs)
                    .background(Capsule().fill(role == .due ? Theme.tealWash : Theme.line.opacity(0.5)))
                    .accessibilityLabel(role == .due ? "Due skill, this answer updates your mastery" : "Practice, this answer doesn't change your schedule")
            }
            if presented.isRetry {
                RetryBanner(checkpoint: session.isCheckpoint, trigger: presented.id)
            }
            switch presented.card.kind {
            case .concept:
                ConceptCardView(card: presented.card)
            case .mcq:
                MCQView(presented: presented, locked: locked) { session.submit(correct: $0) }
            case .tf:
                TrueFalseView(card: presented.card, locked: locked) { session.submit(correct: $0) }
            case .match:
                MatchView(presented: presented, locked: locked) { session.submit(correct: $0) }
            case .order:
                OrderView(presented: presented, locked: locked) { session.submit(correct: $0) }
            }
        }
    }
}

/// Marks a question that came back after a miss.
struct RetryBanner: View {
    var checkpoint: Bool
    var trigger: UUID

    var body: some View {
        HStack(spacing: Space.m) {
            Image(systemName: "arrow.uturn.backward.circle.fill")
                .font(Typo.iconL)
                .foregroundStyle(Theme.coral)
                .symbolEffect(.bounce, value: trigger)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Space.xxs) {
                Text(checkpoint ? "Fix it" : "Second chance")
                    .font(Typo.headline)
                    .foregroundStyle(Theme.coralText)
                Text(checkpoint ? "Same decision. Get it right to move on." : "You missed this one earlier. Land it now.")
                    .font(Typo.footnote)
                    .foregroundStyle(Theme.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(Space.m)
        .background(RoundedRectangle(cornerRadius: Radius.card, style: .continuous).fill(Theme.coralWash))
        .accessibilityElement(children: .combine)
    }
}
