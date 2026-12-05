import SwiftUI

// MARK: - Concept

struct ConceptCardView: View {
    let card: Card
    @State private var showDeep = false
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if card.isFieldNote {
                Label("FIELD NOTE · YOUR WORLD", systemImage: "shippingbox.fill")
                    .font(.system(size: 12, weight: .black, design: .rounded)).tracking(1)
                    .foregroundStyle(Theme.goldDeep)
            }
            Text(card.isFieldNote ? "Why this matters in procurement" : (card.title ?? ""))
                .font(.display(26, weight: .heavy))
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)

            Text(card.body ?? "")
                .font(.story(19))
                .lineSpacing(5)
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(card.isFieldNote ? 16 : 0)
                .background {
                    if card.isFieldNote {
                        RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.gold.opacity(0.12))
                    }
                }

            if let deep = card.deep {
                VStack(alignment: .leading, spacing: 10) {
                    Button {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) { showDeep.toggle() }
                    } label: {
                        Label(showDeep ? "Less" : "Go deeper", systemImage: showDeep ? "chevron.up" : "arrow.down.right.circle.fill")
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                            .foregroundStyle(Theme.sky)
                    }
                    .buttonStyle(.plain)
                    if showDeep {
                        Text(deep)
                            .font(.story(17)).lineSpacing(4)
                            .foregroundStyle(Theme.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }
            }

            if let source = card.source, let url = URL(string: source.url) {
                Button { openURL(url) } label: {
                    Label(source.label, systemImage: "link")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(Theme.inkSoft)
                        .padding(.horizontal, 10).padding(.vertical, 6)
                        .background(Capsule().stroke(Theme.line, lineWidth: 1.5))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - Shared option tile

struct OptionTile: View {
    enum Look { case idle, selected, correct, wrong, dimmed }
    let text: String
    let look: Look
    var leading: String? = nil

    var body: some View {
        HStack(spacing: 12) {
            if let leading {
                Text(leading)
                    .font(.display(14, weight: .heavy))
                    .foregroundStyle(border)
                    .frame(width: 28, height: 28)
                    .background(RoundedRectangle(cornerRadius: 8).stroke(border, lineWidth: 2))
            }
            Text(text)
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .foregroundStyle(look == .dimmed ? Theme.inkSoft : Theme.ink)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 15)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(fill)
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(border, lineWidth: 2))
                .shadow(color: border, radius: 0, y: look == .idle ? 3 : 2)
        )
        .contentShape(Rectangle())
    }

    private var fill: Color {
        switch look {
        case .selected: Theme.sky.opacity(0.12)
        case .correct: Theme.teal.opacity(0.15)
        case .wrong: Theme.coral.opacity(0.15)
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
}

struct PromptText: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.display(23, weight: .heavy))
            .foregroundStyle(Theme.ink)
            .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - Multiple choice

struct MCQView: View {
    let presented: PresentedCard
    let locked: Bool
    var onSubmit: (Bool) -> Void
    @State private var selected: Int?
    @State private var checked = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            PromptText(text: presented.card.prompt ?? "")
                .padding(.bottom, 6)
            ForEach(Array(presented.options.enumerated()), id: \.offset) { i, option in
                Button {
                    guard !checked else { return }
                    withAnimation(.spring(response: 0.25)) { selected = i }
                } label: {
                    OptionTile(text: option, look: look(for: i), leading: "\(i + 1)")
                }
                .buttonStyle(.plain)
                .sensoryFeedback(.selection, trigger: selected)
            }
            if !checked {
                Button("Check") {
                    guard let selected else { return }
                    checked = true
                    onSubmit(selected == presented.correctOption)
                }
                .buttonStyle(ChunkyButtonStyle(fill: selected == nil ? Theme.locked : Theme.teal,
                                               shadow: selected == nil ? Theme.line : Theme.tealDeep))
                .disabled(selected == nil)
                .padding(.top, 10)
            }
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
    @State private var chosen: Bool?

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("TRUE OR FALSE")
                .font(.system(size: 12, weight: .black, design: .rounded)).tracking(1.2)
                .foregroundStyle(Theme.inkSoft)
            Text(card.statement ?? "")
                .font(.story(24))
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Theme.surface)
                    .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).stroke(Theme.line, lineWidth: 1.5)))
            HStack(spacing: 12) {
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
        return Button {
            guard chosen == nil else { return }
            chosen = value
            onSubmit(value == answer)
        } label: {
            HStack {
                Spacer()
                Image(systemName: value ? "checkmark" : "xmark").font(.system(size: 20, weight: .black))
                Text(value ? "True" : "False").font(.display(19, weight: .heavy))
                Spacer()
            }
            .foregroundStyle(Theme.ink)
            .padding(.vertical, 20)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(look == .correct ? Theme.teal.opacity(0.15) : look == .wrong ? Theme.coral.opacity(0.15) : Theme.surface)
                    .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(look == .correct ? Theme.teal : look == .wrong ? Theme.coral : Theme.line, lineWidth: 2))
                    .shadow(color: Theme.line, radius: 0, y: 3)
            )
            .opacity(look == .dimmed ? 0.5 : 1)
        }
        .buttonStyle(NodePressStyle())
    }
}

// MARK: - Match pairs

struct MatchView: View {
    let presented: PresentedCard
    let locked: Bool
    var onSubmit: (Bool) -> Void
    @State private var left: String?
    @State private var right: String?
    @State private var matched: Set<String> = []
    @State private var flashWrong: Set<String> = []
    @State private var mistakes = 0
    @State private var hits = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            PromptText(text: presented.card.prompt ?? "Match the pairs")
            HStack(alignment: .top, spacing: 12) {
                column(presented.leftItems, isLeft: true)
                column(presented.rightItems, isLeft: false)
            }
            if mistakes > 0 && matched.count < presented.leftItems.count * 2 {
                Text("\(mistakes) miss\(mistakes == 1 ? "" : "es")").font(.system(size: 13, weight: .bold, design: .rounded)).foregroundStyle(Theme.coral)
            }
        }
        .sensoryFeedback(.success, trigger: hits)
        .sensoryFeedback(.error, trigger: mistakes)
    }

    private func column(_ items: [String], isLeft: Bool) -> some View {
        VStack(spacing: 10) {
            ForEach(items, id: \.self) { item in
                let key = (isLeft ? "L:" : "R:") + item
                let isMatched = matched.contains(key)
                let isSelected = (isLeft ? left : right) == item
                Button {
                    tap(item, isLeft: isLeft)
                } label: {
                    Text(item)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(isMatched ? Theme.inkSoft : Theme.ink)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, minHeight: 58)
                        .padding(.horizontal, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(flashWrong.contains(key) ? Theme.coral.opacity(0.18) : isMatched ? Theme.teal.opacity(0.12) : isSelected ? Theme.sky.opacity(0.14) : Theme.surface)
                                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(flashWrong.contains(key) ? Theme.coral : isMatched ? Theme.teal.opacity(0.5) : isSelected ? Theme.sky : Theme.line, lineWidth: 2))
                        )
                        .opacity(isMatched ? 0.6 : 1)
                }
                .buttonStyle(.plain)
                .disabled(isMatched || locked)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func tap(_ item: String, isLeft: Bool) {
        withAnimation(.spring(response: 0.25)) {
            if isLeft { left = item } else { right = item }
        }
        guard let l = left, let r = right else { return }
        if presented.matchIsCorrect(left: l, right: r) {
            withAnimation(.spring(response: 0.3)) {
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
            withAnimation { flashWrong = keys }
            left = nil; right = nil
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                withAnimation { flashWrong = [] }
            }
        }
    }
}

// MARK: - Put in order

struct OrderView: View {
    let presented: PresentedCard
    let locked: Bool
    var onSubmit: (Bool) -> Void
    @State private var placed: [String] = []
    @State private var checked = false
    @State private var wasRight = false

    private var correct: [String] { presented.card.items ?? [] }
    private var pool: [String] { presented.shuffledItems.filter { !placed.contains($0) } }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            PromptText(text: presented.card.prompt ?? "Put these in order")

            VStack(spacing: 8) {
                ForEach(0..<correct.count, id: \.self) { i in
                    HStack(spacing: 10) {
                        Text("\(i + 1)")
                            .font(.display(14, weight: .heavy))
                            .foregroundStyle(Theme.inkSoft)
                            .frame(width: 24)
                        if i < placed.count {
                            Button {
                                guard !checked else { return }
                                withAnimation(.spring(response: 0.3)) { _ = placed.remove(at: i) }
                            } label: {
                                OptionTile(text: placed[i], look: slotLook(i))
                            }
                            .buttonStyle(.plain)
                            .transition(.scale(scale: 0.9).combined(with: .opacity))
                        } else {
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .strokeBorder(Theme.line, style: StrokeStyle(lineWidth: 2, dash: [6, 5]))
                                .frame(height: 54)
                        }
                    }
                }
            }

            if !pool.isEmpty {
                Text("Tap to place").font(.system(size: 12, weight: .black, design: .rounded)).tracking(1).foregroundStyle(Theme.inkSoft)
                    .padding(.top, 4)
                FlowLayout(spacing: 8) {
                    ForEach(pool, id: \.self) { item in
                        Button {
                            withAnimation(.spring(response: 0.3)) { placed.append(item) }
                        } label: {
                            Text(item)
                                .font(.system(size: 15, weight: .semibold, design: .rounded))
                                .foregroundStyle(Theme.ink)
                                .padding(.horizontal, 14).padding(.vertical, 11)
                                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Theme.surface)
                                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Theme.line, lineWidth: 2))
                                    .shadow(color: Theme.line, radius: 0, y: 3))
                        }
                        .buttonStyle(NodePressStyle())
                        .sensoryFeedback(.selection, trigger: placed.count)
                    }
                }
            }

            if !checked && placed.count == correct.count {
                Button("Check") {
                    checked = true
                    wasRight = placed == correct
                    onSubmit(wasRight)
                }
                .buttonStyle(ChunkyButtonStyle(fill: Theme.teal, shadow: Theme.tealDeep))
                .transition(.opacity)
            }

            if checked && !wasRight {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Right order").font(.system(size: 12, weight: .black, design: .rounded)).tracking(1).foregroundStyle(Theme.tealDeep)
                    ForEach(Array(correct.enumerated()), id: \.offset) { i, item in
                        Text("\(i + 1). \(item)").font(.system(size: 15, weight: .medium, design: .rounded)).foregroundStyle(Theme.ink)
                    }
                }
            }
        }
    }

    private func slotLook(_ i: Int) -> OptionTile.Look {
        guard checked else { return .idle }
        return placed[i] == correct[i] ? .correct : .wrong
    }
}

/// Wraps chips onto new lines.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 360
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0
        for s in subviews {
            let size = s.sizeThatFits(.unspecified)
            if x + size.width > width && x > 0 { x = 0; y += rowHeight + spacing; rowHeight = 0 }
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return CGSize(width: width, height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, rowHeight: CGFloat = 0
        for s in subviews {
            let size = s.sizeThatFits(.unspecified)
            if x + size.width > bounds.maxX && x > bounds.minX { x = bounds.minX; y += rowHeight + spacing; rowHeight = 0 }
            s.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
    }
}
