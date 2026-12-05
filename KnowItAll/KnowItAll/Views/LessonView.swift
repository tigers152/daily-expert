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

    var body: some View {
        ZStack {
            Theme.background.ignoresSafeArea()
            if let cpOutcome, let checkpoint, !(cpOutcome.firstClear && outcome != nil) {
                CheckpointResultView(checkpoint: checkpoint, outcome: cpOutcome, onRetry: retryCheckpoint) { dismiss() }
                    .transition(.motion(.move(edge: .bottom).combined(with: .opacity), reduce: reduceMotion))
            } else if let outcome {
                ResultsView(lesson: lesson, outcome: outcome) { dismiss() }
                    .transition(.motion(.move(edge: .bottom).combined(with: .opacity), reduce: reduceMotion))
            } else if let session {
                if showHook {
                    HookView(lesson: lesson, review: review, checkpointTitle: checkpoint == nil ? nil : "Checkpoint") {
                        withMotion(Motion.gentle, reduce: reduceMotion) { showHook = false }
                    }
                    .transition(.opacity)
                } else {
                    player(session)
                }
            }
        }
        .onAppear {
            guard session == nil else { return }
            if let checkpoint { startCheckpoint(checkpoint); return }
            let slots = review ? model.reviewSlots(for: reviewScope ?? [lesson]) : []
            let s = LessonSession(lesson: lesson, review: review, startingCombo: model.carriedCombo,
                                  voice: model.voice, reviewSlots: slots) { correct, combo in
                model.logAnswer(correct: correct, combo: combo)
            }
            s.onFirstReviewAnswer = { card, correct, role in
                if role == .due { model.recordEvidence(card: card, correct: correct) }
            }
            for slot in slots { model.markShown(slot.card) }
            session = s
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
            TopBar(session: session) { confirmQuit = true }
                .padding(.horizontal, Space.page)
                .padding(.top, Space.m)

            if let current = session.current {
                ScrollView {
                    CardHost(presented: current, session: session)
                        .id(current.id)
                        .padding(.horizontal, Space.xl)
                        .padding(.top, Space.xl)
                        .padding(.bottom, Space.xxl)
                        .transition(.motion(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                                        removal: .move(edge: .leading).combined(with: .opacity)),
                                            reduce: reduceMotion))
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
    }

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

// MARK: - Checkpoint result

struct CheckpointResultView: View {
    let checkpoint: Checkpoint
    let outcome: CheckpointOutcome
    var onRetry: () -> Void
    var onDone: () -> Void

    var body: some View {
        VStack(spacing: Space.xxl) {
            Spacer()
            IconBadge(symbol: outcome.cleared ? "flag.checkered" : "arrow.triangle.2.circlepath",
                      fill: outcome.cleared ? Theme.gold : Theme.sky,
                      foreground: outcome.cleared ? Theme.onGold : Theme.onSky,
                      size: 104, font: Typo.iconXL)
            VStack(spacing: Space.s) {
                Text("\(outcome.firstTry) of 3 on the first try").eyebrow()
                Text(outcome.cleared ? checkpoint.meta.landmark : "Close. Try a fresh case")
                    .font(Typo.title).foregroundStyle(Theme.ink).multilineTextAlignment(.center)
            }
            .accessibilityElement(children: .combine)
            AtlasBubble(line: outcome.atlas ?? AtlasLine(text: outcome.cleared ? checkpoint.lesson.outro : "You fixed every miss. Two right on the first try clears it, and the next case uses different numbers.",
                                        mood: outcome.cleared ? .excited : .thinking), size: 60)
            Spacer()
            if !outcome.cleared {
                Button("Try a fresh case", action: onRetry).buttonStyle(ChunkyButtonStyle.sky)
            } else {
                Button("Practice a fresh case", action: onRetry).buttonStyle(ChunkyButtonStyle.quiet)
            }
            Button(outcome.cleared ? "Back to the map" : "Back to map", action: onDone)
                .buttonStyle(ChunkyButtonStyle.teal)
        }
        .padding(Space.xxl)
        .frame(maxWidth: Space.column)
    }
}

// MARK: - Hook

struct HookView: View {
    let lesson: Lesson
    let review: Bool
    var checkpointTitle: String? = nil
    var onGo: () -> Void

    var body: some View {
        VStack(spacing: Space.xxl) {
            Spacer()
            Image(systemName: lesson.icon)
                .font(Typo.iconXL)
                .foregroundStyle(review ? Theme.onGold : Theme.onTeal)
                .frame(width: 104, height: 104)
                .background(Circle().fill(review ? Theme.gold : Theme.teal).ledge(review ? Theme.goldDeep : Theme.tealDeep, depth: Depth.node))
                .accessibilityHidden(true)
            VStack(spacing: Space.s) {
                Text(checkpointTitle ?? (review ? "Review" : "New ground"))
                    .eyebrow(review ? Theme.goldText : Theme.tealText)
                Text(lesson.title).font(Typo.title).foregroundStyle(Theme.ink).multilineTextAlignment(.center)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            AtlasBubble(line: AtlasLine(text: review && !lesson.cards.isEmpty ? "This one's fading. Quick questions, fresh order. Let's relight it." : lesson.hook,
                                        mood: review ? .thinking : .excited), size: 60)
                .padding(.horizontal, Space.s)
            Spacer()
            Button(review ? "Relight it" : "Let's go", action: onGo)
                .buttonStyle(ChunkyButtonStyle.teal)
        }
        .padding(Space.xxl)
        .frame(maxWidth: Space.column)
    }
}

// MARK: - Top bar

struct TopBar: View {
    let session: LessonSession
    var onClose: () -> Void

    var body: some View {
        HStack(spacing: Space.m) {
            Button(action: onClose) {
                Image(systemName: "xmark").font(Typo.iconM).foregroundStyle(Theme.inkSoft)
                    .frame(width: Hit.min, height: Hit.min)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close lesson")

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Theme.line)
                    Capsule().fill(Theme.teal)
                        .frame(width: max(14, geo.size.width * session.progress))
                        .overlay(alignment: .top) {
                            Capsule().fill(.white.opacity(0.3)).frame(height: 4).padding(.horizontal, 6).padding(.top, 3)
                        }
                        .motion(Motion.snappy, value: session.progress)
                }
            }
            .frame(height: 16)
            .accessibilityElement()
            .accessibilityLabel("Lesson progress")
            .accessibilityValue("\(Int((session.progress * 100).rounded())) percent")

            ComboBadge(combo: session.combo, multiplier: session.multiplier)
        }
    }
}

struct ComboBadge: View {
    let combo: Int
    let multiplier: Double

    var body: some View {
        HStack(spacing: Space.xs) {
            Image(systemName: "flame.fill")
                .foregroundStyle(combo >= 3 ? Theme.coral : Theme.inkSoft)
                .symbolEffect(.bounce, value: combo)
            Text(combo >= 3 ? multiplierText : "\(combo)")
                .font(Typo.statSmall)
                .foregroundStyle(combo >= 3 ? Theme.coralText : Theme.inkSoft)
                .contentTransition(.numericText())
        }
        .frame(minWidth: 52, alignment: .trailing)
        .motion(Motion.bouncy, value: combo)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Combo \(combo)")
        .accessibilityValue(combo >= 3 ? "\(multiplierText) XP" : "")
    }

    private var multiplierText: String {
        multiplier == multiplier.rounded() ? "\(Int(multiplier))x" : String(format: "%.1fx", multiplier)
    }
}

// MARK: - Feedback bar

struct FeedbackBar: View {
    let session: LessonSession
    var onContinue: () -> Void

    var body: some View {
        let isConcept = session.current?.card.kind == .concept
        VStack(alignment: .leading, spacing: Space.m) {
            switch session.feedback {
            case .correct(let line):
                Label("Correct", systemImage: "checkmark.circle.fill")
                    .font(Typo.title3).foregroundStyle(Theme.tealText)
                if let line { AtlasBubble(line: line, size: 44) }
                Button("Continue", action: onContinue).buttonStyle(ChunkyButtonStyle.teal)
            case .wrong(let explain, let line):
                Label("Not quite", systemImage: "xmark.circle.fill")
                    .font(Typo.title3).foregroundStyle(Theme.coralText)
                if !explain.isEmpty {
                    Text(explain)
                        .font(Typo.body)
                        .foregroundStyle(Theme.ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let line { AtlasBubble(line: line, size: 40) }
                Text(session.isCheckpoint ? "Fix it now. It comes straight back." : "It comes back at the end of the lesson.")
                    .font(Typo.caption)
                    .foregroundStyle(Theme.inkSoft)
                Button("Got it", action: onContinue).buttonStyle(ChunkyButtonStyle.coral)
            case .none:
                if isConcept {
                    Button("Continue", action: onContinue).buttonStyle(ChunkyButtonStyle.teal)
                }
            }
        }
        .padding(.horizontal, Space.xl)
        .padding(.top, session.feedback == .none ? Space.s : Space.l)
        .padding(.bottom, Space.xl)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(background.ignoresSafeArea(edges: .bottom))
        .motion(Motion.snappy, value: session.feedback)
    }

    private var background: Color {
        switch session.feedback {
        case .correct: Theme.tealWash
        case .wrong: Theme.coralWash
        case .none: Color.clear
        }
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
                    .accessibilityLabel(role == .due ? "Due skill, this answer updates your mastery" : "Practice, this answer doesn't change your schedule")
            }
            if presented.isRetry {
                Label("Second chance", systemImage: "arrow.uturn.backward.circle.fill")
                    .font(Typo.footnoteBold)
                    .foregroundStyle(Theme.coralText)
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
