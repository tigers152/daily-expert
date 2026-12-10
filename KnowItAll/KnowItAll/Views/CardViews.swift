import SwiftUI

// MARK: - Concept

struct ConceptCardView: View {
    let card: Card
    @State private var showDeep = false
    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            if card.isFieldNote {
                Label("Field note · your world", systemImage: "shippingbox.fill")
                    .eyebrow(Theme.goldText)
            }
            Text(card.isFieldNote ? "Why this matters in procurement" : (card.title ?? ""))
                .font(Typo.title)
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)

            Text(card.body ?? "")
                .font(Typo.story)
                .lineSpacing(5)
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(card.isFieldNote ? Space.l : 0)
                .background {
                    if card.isFieldNote {
                        RoundedRectangle(cornerRadius: Radius.card, style: .continuous).fill(Theme.goldWash)
                    }
                }

            if let deep = card.deep {
                VStack(alignment: .leading, spacing: Space.m) {
                    Button {
                        withMotion(Motion.snappy, reduce: reduceMotion) { showDeep.toggle() }
                    } label: {
                        Label(showDeep ? "Less" : "Go deeper", systemImage: showDeep ? "chevron.up" : "arrow.down.right.circle.fill")
                            .font(Typo.subhead)
                            .foregroundStyle(Theme.skyText)
                            .frame(minHeight: Hit.min)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    if showDeep {
                        Text(deep)
                            .font(Typo.storySmall).lineSpacing(4)
                            .foregroundStyle(Theme.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                            .transition(.motion(.opacity.combined(with: .move(edge: .top)), reduce: reduceMotion))
                    }
                }
            }

            if let source = card.source, let url = URL(string: source.url) {
                Button { openURL(url) } label: {
                    Label(source.label, systemImage: "link")
                        .font(Typo.footnoteBold)
                        .foregroundStyle(Theme.inkSoft)
                        .padding(.horizontal, Space.m).padding(.vertical, Space.s)
                        .background(Capsule().strokeBorder(Theme.line, lineWidth: Stroke.hairline))
                        .frame(minHeight: Hit.min)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens the source in your browser")
            }
        }
    }
}

// MARK: - Keyboard

/// "1" to "9" for the first nine options, so Mac and iPad keyboard users can answer without the pointer.
func digitShortcut(_ index: Int) -> KeyboardShortcut? {
    guard (0..<9).contains(index), let digit = String(index + 1).first else { return nil }
    return KeyboardShortcut(KeyEquivalent(digit), modifiers: [])
}

// MARK: - Shared option tile

struct OptionTile: View {
    enum Look { case idle, selected, correct, wrong, dimmed }
    let text: String
    let look: Look
    var leading: String? = nil
    /// Bump to throw sparkles off the status icon.
    var cheer: Int = 0
    /// The number badge grows with the text so "1" never overflows at large sizes.
    @ScaledMetric(relativeTo: .footnote) private var badgeSize: CGFloat = 28

    var body: some View {
        HStack(spacing: Space.m) {
            if let leading {
                Text(leading)
                    .font(Typo.footnoteBold)
                    .foregroundStyle(badgeInk)
                    .frame(width: badgeSize, height: badgeSize)
                    .background(RoundedRectangle(cornerRadius: Radius.chip, style: .continuous).strokeBorder(border, lineWidth: Stroke.regular))
                    .accessibilityHidden(true)
            }
            Text(text)
                .font(Typo.option)
                .foregroundStyle(look == .dimmed ? Theme.inkSoft : Theme.ink)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            if look == .correct || look == .wrong {
                Image(systemName: look == .correct ? "checkmark.circle.fill" : "xmark.circle.fill")
                    .font(Typo.iconM)
                    .foregroundStyle(look == .correct ? Theme.teal : Theme.coral)
                    .symbolEffect(.bounce, value: look)
                    .overlay { SparkleBurst(trigger: cheer, color: Theme.teal, radius: 26, count: 6) }
                    .transition(.scale.combined(with: .opacity))
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, Space.l)
        .padding(.vertical, Space.l)
        .frame(minHeight: Hit.min)
        .background(
            RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                .fill(fill)
                .overlay(RoundedRectangle(cornerRadius: Radius.card, style: .continuous).strokeBorder(border, lineWidth: Stroke.regular))
                .ledge(border, depth: look == .idle ? Depth.tile : Depth.tile - 1)
        )
        .contentShape(Rectangle())
        .motion(Motion.bouncy, value: look)
        .accessibilityValue(accessibilityState)
    }

    private var accessibilityState: String {
        switch look {
        case .selected: "Selected"
        case .correct: "Correct answer"
        case .wrong: "Your answer, wrong"
        default: ""
        }
    }

    private var fill: Color {
        switch look {
        case .selected: Theme.skyWash
        case .correct: Theme.tealWash
        case .wrong: Theme.coralWash
        default: Theme.surface
        }
    }

    private var border: Color {
        switch look {
        case .selected: Theme.sky
        case .correct: Theme.teal
        case .wrong: Theme.coral
        default: Theme.line
        }
    }

    private var badgeInk: Color {
        switch look {
        case .selected: Theme.skyText
        case .correct: Theme.tealText
        case .wrong: Theme.coralText
        default: Theme.inkSoft
        }
    }
}

struct PromptText: View {
    let text: String
    var body: some View {
        Text(text)
            .font(Typo.title2)
            .foregroundStyle(Theme.ink)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - Multiple choice

struct MCQView: View {
    let presented: PresentedCard
    let locked: Bool
    var onSubmit: (Bool) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selected: Int?
    @State private var checked = false
    @State private var shake: CGFloat = 0
    @State private var cheer = 0

    var body: some View {
        VStack(alignment: .leading, spacing: Space.m) {
            PromptText(text: presented.card.prompt ?? "")
                .padding(.bottom, Space.s)
            ForEach(Array(presented.options.enumerated()), id: \.offset) { i, option in
                Button {
                    guard !checked else { return }
                    withMotion(Motion.snappy, reduce: reduceMotion) { selected = i }
                } label: {
                    OptionTile(text: option, look: look(for: i), leading: "\(i + 1)",
                               cheer: i == presented.correctOption ? cheer : 0)
                }
                .buttonStyle(.plain)
                .keyboardShortcut(digitShortcut(i))
                .modifier(ShakeEffect(animatableData: i == selected ? shake : 0))
                .accessibilityAddTraits(selected == i ? .isSelected : [])
            }
            if !checked {
                Button("Check") {
                    guard let selected else { return }
                    let right = selected == presented.correctOption
                    withMotion(Motion.bouncy, reduce: reduceMotion) { checked = true }
                    onSubmit(right)
                    react(right)
                }
                .buttonStyle(ChunkyButtonStyle.teal)
                .keyboardShortcut(.defaultAction)
                .disabled(selected == nil)
                .padding(.top, Space.s)
            }
        }
        .sensoryFeedback(Haptic.select, trigger: selected)
        .soundEffect(.select, trigger: selected)
    }

    private func react(_ right: Bool) {
        if right {
            cheer += 1
        } else if !reduceMotion {
            withAnimation(.linear(duration: Motion.standard)) { shake += 1 }
        }
    }

    private func look(for i: Int) -> OptionTile.Look {
        if checked {
            if i == presented.correctOption { return .correct }
            if i == selected { return .wrong }
            return .dimmed
        }
        return i == selected ? .selected : .idle
    }
}

// MARK: - True or false

struct TrueFalseView: View {
    let card: Card
    let locked: Bool
    var onSubmit: (Bool) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var chosen: Bool?
    @State private var shake: CGFloat = 0
    @State private var cheer = 0

    var body: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            Text("True or false").eyebrow()
            Text(card.statement ?? "")
                .font(Typo.storyLarge)
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(Space.xl)
                .frame(maxWidth: .infinity, alignment: .leading)
                .cardSurface(radius: Radius.panel)
            HStack(spacing: Space.m) {
                choice(true)
                choice(false)
            }
        }
    }

    private func choice(_ value: Bool) -> some View {
        let answer = card.answer?.boolValue ?? true
        let look: OptionTile.Look = {
            guard let chosen else { return .idle }
            if value == answer { return .correct }
            if value == chosen { return .wrong }
            return .dimmed
        }()
        let border: Color = look == .correct ? Theme.teal : look == .wrong ? Theme.coral : Theme.line
        return Button {
            guard chosen == nil else { return }
            withMotion(Motion.bouncy, reduce: reduceMotion) { chosen = value }
            onSubmit(value == answer)
            if value == answer {
                cheer += 1
            } else if !reduceMotion {
                withAnimation(.linear(duration: Motion.standard)) { shake += 1 }
            }
        } label: {
            HStack(spacing: Space.s) {
                Spacer()
                Image(systemName: value ? "checkmark" : "xmark").font(Typo.iconM)
                Text(value ? "True" : "False").font(Typo.title3)
                Spacer()
            }
            .overlay(alignment: .trailing) {
                if look == .correct || look == .wrong {
                    Image(systemName: look == .correct ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .font(Typo.iconM)
                        .foregroundStyle(look == .correct ? Theme.teal : Theme.coral)
                        .overlay { SparkleBurst(trigger: look == .correct ? cheer : 0, color: Theme.teal, radius: 26, count: 6) }
                        .padding(.trailing, Space.m)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .foregroundStyle(Theme.ink)
            .padding(.vertical, Space.xl)
            .background(
                RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                    .fill(look == .correct ? Theme.tealWash : look == .wrong ? Theme.coralWash : Theme.surface)
                    .overlay(RoundedRectangle(cornerRadius: Radius.card, style: .continuous).strokeBorder(border, lineWidth: Stroke.regular))
                    .ledge(border, depth: Depth.tile)
            )
            .opacity(look == .dimmed ? 0.5 : 1)
        }
        .buttonStyle(NodePressStyle())
        .keyboardShortcut(KeyEquivalent(value ? "t" : "f"), modifiers: [])
        .modifier(ShakeEffect(animatableData: value == chosen ? shake : 0))
        .accessibilityLabel(value ? "True" : "False")
        .accessibilityValue(look == .correct ? "Correct answer" : (look == .wrong ? "Your answer, wrong" : ""))
    }
}

// MARK: - Match pairs

struct MatchView: View {
    let presented: PresentedCard
    let locked: Bool
    var onSubmit: (Bool) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var left: String?
    @State private var right: String?
    @State private var matched: Set<String> = []
    @State private var flashWrong: Set<String> = []
    @State private var mistakes = 0
    @State private var hits = 0
    @State private var shakes: [String: CGFloat] = [:]

    var body: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            PromptText(text: presented.card.prompt ?? "Match the pairs")
            HStack(alignment: .top, spacing: Space.m) {
                column(presented.leftItems, isLeft: true)
                column(presented.rightItems, isLeft: false)
            }
            if mistakes > 0 && matched.count < presented.leftItems.count * 2 {
                Text("\(mistakes) miss\(mistakes == 1 ? "" : "es")").font(Typo.footnoteBold).foregroundStyle(Theme.coralText)
            }
        }
        .sensoryFeedback(Haptic.correct, trigger: hits)
        .sensoryFeedback(Haptic.wrong, trigger: mistakes)
        .soundEffect(.reveal, trigger: hits)
        .soundEffect(.wrong, trigger: mistakes)
    }

    private func column(_ items: [String], isLeft: Bool) -> some View {
        VStack(spacing: Space.m) {
            ForEach(items, id: \.self) { item in
                let key = (isLeft ? "L:" : "R:") + item
                let isMatched = matched.contains(key)
                let isSelected = (isLeft ? left : right) == item
                let wrong = flashWrong.contains(key)
                Button {
                    tap(item, isLeft: isLeft)
                } label: {
                    Text(item)
                        .font(Typo.subhead)
                        .foregroundStyle(isMatched ? Theme.inkSoft : Theme.ink)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, minHeight: 58)
                        .padding(.horizontal, Space.s)
                        .background(
                            RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                                .fill(wrong ? Theme.coralWash : isMatched ? Theme.tealWash : isSelected ? Theme.skyWash : Theme.surface)
                                .overlay(RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                                    .strokeBorder(wrong ? Theme.coral : isMatched ? Theme.teal.opacity(0.5) : isSelected ? Theme.sky : Theme.line, lineWidth: Stroke.regular))
                        )
                        .opacity(isMatched ? 0.6 : 1)
                }
                .buttonStyle(.plain)
                .modifier(ShakeEffect(animatableData: shakes[key] ?? 0))
                .disabled(isMatched || locked)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
                .accessibilityValue(isMatched ? "Matched" : "")
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func tap(_ item: String, isLeft: Bool) {
        withMotion(Motion.snappy, reduce: reduceMotion) {
            if isLeft { left = item } else { right = item }
        }
        guard let l = left, let r = right else { return }
        if presented.matchIsCorrect(left: l, right: r) {
            withMotion(Motion.snappy, reduce: reduceMotion) {
                matched.insert("L:" + l); matched.insert("R:" + r)
            }
            hits += 1
            left = nil; right = nil
            if matched.count == presented.leftItems.count * 2 {
                onSubmit(mistakes == 0)
            }
        } else {
            mistakes += 1
            let keys: Set<String> = ["L:" + l, "R:" + r]
            withAnimation(Motion.fade) { flashWrong = keys }
            if !reduceMotion {
                withAnimation(.linear(duration: Motion.standard)) {
                    for k in keys { shakes[k, default: 0] += 1 }
                }
            }
            left = nil; right = nil
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                withAnimation(Motion.fade) { flashWrong = [] }
            }
        }
    }
}

// MARK: - Put in order

struct OrderView: View {
    let presented: PresentedCard
    let locked: Bool
    var onSubmit: (Bool) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var placed: [String] = []
    @State private var checked = false
    @State private var wasRight = false
    @State private var shake: CGFloat = 0

    private var correct: [String] { presented.card.items ?? [] }
    private var pool: [String] { presented.shuffledItems.filter { !placed.contains($0) } }

    var body: some View {
        VStack(alignment: .leading, spacing: Space.l) {
            PromptText(text: presented.card.prompt ?? "Put these in order")

            VStack(spacing: Space.s) {
                ForEach(0..<correct.count, id: \.self) { i in
                    HStack(spacing: Space.m) {
                        Text("\(i + 1)")
                            .font(Typo.footnoteBold)
                            .foregroundStyle(Theme.inkSoft)
                            .frame(width: 24)
                            .accessibilityHidden(true)
                        if i < placed.count {
                            Button {
                                guard !checked else { return }
                                withMotion(Motion.snappy, reduce: reduceMotion) { _ = placed.remove(at: i) }
                            } label: {
                                OptionTile(text: placed[i], look: slotLook(i))
                            }
                            .buttonStyle(.plain)
                            .transition(.motion(.scale(scale: 0.9).combined(with: .opacity), reduce: reduceMotion))
                            .accessibilityLabel("Position \(i + 1): \(placed[i])")
                            .accessibilityHint(checked ? "" : "Removes it from this position")
                        } else {
                            RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                                .strokeBorder(Theme.line, style: StrokeStyle(lineWidth: Stroke.regular, dash: [6, 5]))
                                .frame(height: 54)
                                .accessibilityElement()
                                .accessibilityLabel("Position \(i + 1), empty")
                        }
                    }
                }
            }
            .modifier(ShakeEffect(animatableData: shake))

            if !pool.isEmpty {
                Text("Tap to place").eyebrow()
                    .padding(.top, Space.xs)
                FlowLayout(spacing: Space.s) {
                    ForEach(pool, id: \.self) { item in
                        Button {
                            withMotion(Motion.snappy, reduce: reduceMotion) { placed.append(item) }
                        } label: {
                            Text(item)
                                .font(Typo.subhead)
                                .foregroundStyle(Theme.ink)
                                .padding(.horizontal, Space.l).padding(.vertical, Space.m)
                                .frame(minHeight: Hit.min)
                                .background(RoundedRectangle(cornerRadius: Radius.control, style: .continuous).fill(Theme.surface)
                                    .overlay(RoundedRectangle(cornerRadius: Radius.control, style: .continuous).strokeBorder(Theme.line, lineWidth: Stroke.regular))
                                    .ledge(Theme.line, depth: Depth.tile))
                        }
                        .buttonStyle(NodePressStyle())
                        .accessibilityHint("Places it in the next open position")
                    }
                }
            }

            if !checked && placed.count == correct.count {
                Button("Check") {
                    wasRight = placed == correct
                    withMotion(Motion.bouncy, reduce: reduceMotion) { checked = true }
                    onSubmit(wasRight)
                    if !wasRight && !reduceMotion {
                        withAnimation(.linear(duration: Motion.standard)) { shake += 1 }
                    }
                }
                .buttonStyle(ChunkyButtonStyle.teal)
                .keyboardShortcut(.defaultAction)
                .transition(.opacity)
            }

            if checked && !wasRight {
                VStack(alignment: .leading, spacing: Space.xs) {
                    Text("Right order").eyebrow(Theme.tealText)
                    ForEach(Array(correct.enumerated()), id: \.offset) { i, item in
                        Text("\(i + 1). \(item)").font(Typo.subhead).foregroundStyle(Theme.ink)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .sensoryFeedback(Haptic.select, trigger: placed.count)
        .soundEffect(.select, trigger: placed.count)
    }

    private func slotLook(_ i: Int) -> OptionTile.Look {
        guard checked else { return .idle }
        return placed[i] == correct[i] ? .correct : .wrong
    }
}

/// Wraps chips onto new lines.
struct FlowLayout: Layout {
    var spacing: CGFloat = Space.s

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 360
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0
        for s in subviews {
            let size = s.sizeThatFits(ProposedViewSize(width: width, height: nil))
            if x + size.width > width && x > 0 { x = 0; y += rowHeight + spacing; rowHeight = 0 }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: width, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for s in subviews {
            let size = s.sizeThatFits(ProposedViewSize(width: bounds.width, height: nil))
            if x + size.width > bounds.maxX && x > bounds.minX { x = bounds.minX; y += rowHeight + spacing; rowHeight = 0 }
            s.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
