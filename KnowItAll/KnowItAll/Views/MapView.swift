import SwiftUI

/// Fog-of-war hex map. Each lesson owns a cluster of tiles; units are color regions.
struct MapView: View {
    @Environment(AppModel.self) private var model
    @State private var selected: Lesson?
    @State private var activeLesson: ActiveLesson?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.l) {
                Text("Your Map").font(Typo.title).foregroundStyle(Theme.ink).padding(.top, Space.s)
                    .accessibilityAddTraits(.isHeader)
                AtlasBubble(line: AtlasLine(text: mapLine, mood: .thinking), size: 48)

                ForEach(model.territories) { territory in
                    TerritoryMap(territory: territory, selected: $selected)
                }

                Legend()
            }
            .padding(.horizontal, Space.page)
            .padding(.bottom, Space.huge)
            .frame(maxWidth: Space.columnWide)
            .frame(maxWidth: .infinity)
        }
        .background(Theme.background.ignoresSafeArea())
        .statusBarScrim()
        .sensoryFeedback(Haptic.tap, trigger: selected?.id) { _, new in new != nil }
        .soundEffect(trigger: selected?.id) { _, new in new != nil ? .tap : nil }
        .sheet(item: $selected) { lesson in
            RegionSheet(lesson: lesson) {
                selected = nil
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    activeLesson = ActiveLesson(lesson: lesson, review: model.record(lesson) != nil)
                }
            }
            .presentationDetents([.medium, .large])
            .typeCap()
        }
        #if os(iOS)
        .fullScreenCover(item: $activeLesson) { LessonView(lesson: $0.lesson, review: $0.review).typeCap() }
        #else
        .sheet(item: $activeLesson) { LessonView(lesson: $0.lesson, review: $0.review).frame(minWidth: Space.column, minHeight: 720).typeCap() }
        #endif
        .typeCap()
    }

    private var mapLine: String {
        let done = model.state.lessons.count
        let total = model.allLessons.count
        if done == 0 { return "All fog for now. Every lesson you finish, I draw in a region." }
        if !model.fadedLessons.isEmpty { return "The pale regions are fading. Tap one to relight it." }
        return "\(done) of \(total) regions charted. The edge of the fog is where it gets interesting."
    }
}

struct HexCell: Identifiable {
    let id: Int
    let col: Int
    let row: Int
    let lesson: Lesson?
    let unitIndex: Int
    /// Position of this tile within its lesson's cluster, for the 40 ms relight stagger.
    var order: Int = 0
}

/// One territory's map.
///
/// The map remembers the state it last showed for each lesson (`shown`). When it comes on screen,
/// or the model changes while it's visible, regions whose state moved are relit one at a time:
/// tiles sweep from fog to color 40 ms apart, then a ring and a sparkle mark the region.
struct TerritoryMap: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let territory: Territory
    @Binding var selected: Lesson?
    let cols = 7
    let tilesPerLesson = 4

    @State private var shown: [String: NodeState] = [:]
    @State private var pulses: [String: Int] = [:]
    @State private var relights = 0
    @State private var visible = false

    private var actual: [String: NodeState] {
        var result: [String: NodeState] = [:]
        for lesson in territory.allLessons {
            result[lesson.id] = model.nodeState(lesson, in: territory)
        }
        return result
    }

    private func state(of lesson: Lesson) -> NodeState {
        shown[lesson.id] ?? model.nodeState(lesson, in: territory)
    }

    private var cells: [HexCell] {
        var result: [HexCell] = []
        var lessonTiles: [(Lesson, Int, Int)] = []
        for (u, unit) in territory.units.enumerated() {
            for lesson in unit.lessons {
                for k in 0..<tilesPerLesson { lessonTiles.append((lesson, u, k)) }
            }
        }
        // One fog row above, then the territory snaking row by row, then a fog row below.
        let bodyRows = Int((Double(lessonTiles.count) / Double(cols)).rounded(.up))
        let totalRows = bodyRows + 2
        var i = 0
        for row in 0..<totalRows {
            let inBody = row > 0 && row <= bodyRows
            let colOrder = Array(0..<cols)
            let ordered: [Int] = (row % 2 == 0) ? Array(colOrder.reversed()) : colOrder
            for col in ordered {
                if inBody && i < lessonTiles.count {
                    let tile = lessonTiles[i]
                    result.append(HexCell(id: row * 100 + col, col: col, row: row, lesson: tile.0, unitIndex: tile.1, order: tile.2))
                    i += 1
                } else {
                    result.append(HexCell(id: row * 100 + col, col: col, row: row, lesson: nil, unitIndex: -1))
                }
            }
        }
        return result
    }

    private var chartedCount: Int {
        territory.allLessons.filter { model.record($0) != nil }.count
    }

    var body: some View {
        let cells = self.cells
        Panel(padding: Space.l) {
            VStack(alignment: .leading, spacing: Space.m) {
                HStack(alignment: .firstTextBaseline) {
                    Image(systemName: territory.icon).foregroundStyle(Theme.tealText).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: Space.xxs) {
                        Text(territory.name).font(Typo.headline).foregroundStyle(Theme.ink)
                            .accessibilityAddTraits(.isHeader)
                        Text("\(chartedCount) of \(territory.allLessons.count) charted")
                            .font(Typo.caption).foregroundStyle(Theme.inkSoft)
                    }
                    Spacer()
                    Text(model.rank(territory).title).eyebrow(Theme.tealText)
                }
                TierStrip(territory: territory)
                GeometryReader { geo in
                    let r = hexRadius(width: geo.size.width)
                    ZStack(alignment: .topLeading) {
                        ForEach(cells) { cell in
                            HexTile(cell: cell, radius: r, state: cell.lesson.map { state(of: $0) }) {
                                if let l = cell.lesson, state(of: l) != .locked { selected = l }
                            }
                            .position(center(cell, r: r))
                        }
                        FogDrift(radius: r)
                            .frame(width: geo.size.width, height: geo.size.height)
                            .mask {
                                ZStack(alignment: .topLeading) {
                                    ForEach(cells.filter(isFog)) { cell in
                                        HexShape()
                                            .frame(width: sqrt(3.0) * r, height: 2 * r)
                                            .position(center(cell, r: r))
                                    }
                                }
                                .frame(width: geo.size.width, height: geo.size.height)
                            }
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                        ForEach(labelPositions(cells, r: r), id: \.0.id) { lesson, point in
                            ZStack {
                                RingPulse(trigger: pulses[lesson.id] ?? 0, color: Theme.gold, size: r * 3)
                                SparkleBurst(trigger: pulses[lesson.id] ?? 0, color: Theme.gold, radius: r * 1.6)
                            }
                            .position(point)
                            // The chip centers on its region but never runs past the map's edge.
                            ClampedPosition(point: point) {
                                RegionLabel(lesson: lesson, state: state(of: lesson)) {
                                    if state(of: lesson) != .locked { selected = lesson }
                                }
                            }
                        }
                    }
                }
                .aspectRatio(mapAspect, contentMode: .fit)
            }
        }
        .sensoryFeedback(Haptic.reveal, trigger: relights)
        .soundEffect(.reveal, trigger: relights)
        .onAppear {
            visible = true
            if shown.isEmpty {
                shown = actual
            } else {
                relight()
            }
        }
        .onDisappear { visible = false }
        .onChange(of: actual) { _, _ in
            if visible { relight() }
        }
    }

    private func isFog(_ cell: HexCell) -> Bool {
        guard let lesson = cell.lesson else { return true }
        return state(of: lesson) == .locked
    }

    /// Move each changed region from its old state to its new one, one region at a time.
    private func relight() {
        let target = actual
        let changed = territory.allLessons.filter { shown[$0.id] != target[$0.id] }
        guard !changed.isEmpty else { return }
        let start = reduceMotion ? 0 : 0.35
        let gap = reduceMotion ? 0 : 0.3
        for (k, lesson) in changed.enumerated() {
            let old = shown[lesson.id]
            let new = target[lesson.id]
            DispatchQueue.main.asyncAfter(deadline: .now() + start + Double(k) * gap) {
                shown[lesson.id] = new
                let brightened = (new == .done || new == .current || new == .scouted)
                    && (old == .locked || old == .faded || old == .scouted || old == .current)
                if brightened && !reduceMotion {
                    DispatchQueue.main.asyncAfter(deadline: .now() + Double(tilesPerLesson) * 0.04 + 0.2) {
                        pulses[lesson.id, default: 0] += 1
                        relights += 1
                    }
                }
            }
        }
    }

    private var totalRows: Int {
        let count = territory.allLessons.count * tilesPerLesson
        return Int((Double(count) / Double(cols)).rounded(.up)) + 2
    }

    private var mapAspect: CGFloat {
        // width = sqrt3 * r * (cols + 0.5); height = r * (1.5 * rows + 0.5)
        let w = sqrt(3.0) * (Double(cols) + 0.5)
        let h = 1.5 * Double(totalRows) + 0.5
        return CGFloat(w / h)
    }

    private func hexRadius(width: CGFloat) -> CGFloat {
        width / (sqrt(3.0) * (CGFloat(cols) + 0.5))
    }

    private func center(_ cell: HexCell, r: CGFloat) -> CGPoint {
        let w = sqrt(3.0) * r
        let x = w * (CGFloat(cell.col) + 0.5 + (cell.row % 2 == 1 ? 0.5 : 0))
        let y = r + CGFloat(cell.row) * r * 1.5
        return CGPoint(x: x, y: y)
    }

    private func labelPositions(_ cells: [HexCell], r: CGFloat) -> [(Lesson, CGPoint)] {
        var groups: [String: (Lesson, [CGPoint])] = [:]
        for c in cells {
            guard let l = c.lesson else { continue }
            groups[l.id, default: (l, [])].1.append(center(c, r: r))
        }
        return territory.allLessons.compactMap { l in
            guard let g = groups[l.id], !g.1.isEmpty else { return nil }
            let p = g.1.reduce(CGPoint.zero) { CGPoint(x: $0.x + $1.x, y: $0.y + $1.y) }
            return (l, CGPoint(x: p.x / CGFloat(g.1.count), y: p.y / CGFloat(g.1.count)))
        }
    }
}

struct HexShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width / sqrt(3.0), rect.height / 2)
        for i in 0..<6 {
            let angle = CGFloat.pi / 180 * (60 * CGFloat(i) - 90)
            let pt = CGPoint(x: c.x + r * cos(angle), y: c.y + r * sin(angle))
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        return p
    }
}

/// Soft wisps drifting across the fog tiles. The map masks it to fog, so charted land stays crisp.
struct FogDrift: View {
    let radius: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drift = false

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            ZStack {
                ForEach(0..<4, id: \.self) { i in
                    Ellipse()
                        .fill(Theme.surfaceRaised.opacity(0.55))
                        .frame(width: w * 0.45, height: radius * 2.2)
                        .blur(radius: radius * 0.8)
                        .position(x: wispX(i, width: w), y: h * (0.12 + 0.26 * CGFloat(i)))
                }
            }
        }
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(Motion.fogLoop) { drift = true }
        }
    }

    /// Even wisps drift right while odd ones drift left, so the fog churns instead of sliding.
    private func wispX(_ i: Int, width: CGFloat) -> CGFloat {
        let even = i % 2 == 0
        let home: CGFloat = even ? 0.25 : 0.7
        let travel: CGFloat = even ? 0.12 : -0.12
        let side: CGFloat = drift ? 1 : -1
        return width * (home + side * travel)
    }
}

struct HexTile: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(AppModel.self) private var model
    let cell: HexCell
    let radius: CGFloat
    /// The state the map is showing for this tile's lesson. Nil for open fog.
    let state: NodeState?
    var onTap: () -> Void

    @State private var pulse = false

    private var unitColors: [Color] { MapPaletteColors.unitColors(model.activePalette) }

    var body: some View {
        let style = tileStyle
        Button(action: onTap) {
            HexShape()
                .fill(style.fill)
                .overlay(HexShape().stroke(style.stroke, lineWidth: style.lineWidth))
                .overlay {
                    if state == .current {
                        HexShape()
                            .stroke(Theme.teal, lineWidth: Stroke.bold)
                            .opacity(pulse ? 0.25 : 1)
                    }
                }
                .frame(width: sqrt(3.0) * radius - 2, height: 2 * radius - 2)
                .scaleEffect(style.fillKey == "fog" || style.fillKey == "locked" ? 0.96 : 1)
        }
        .buttonStyle(.plain)
        .disabled(cell.lesson == nil)
        // Tiles are drawn for sighted users; VoiceOver uses one element per region (RegionLabel).
        .accessibilityHidden(true)
        .animation(reduceMotion ? Motion.fade : Motion.relight.delay(Double(cell.order) * 0.04), value: style.fillKey)
        .onAppear { startPulse() }
        .onChange(of: state) { _, _ in startPulse() }
    }

    private func startPulse() {
        guard state == .current, !pulse, !reduceMotion else { return }
        withAnimation(Motion.pulseLoop) { pulse = true }
    }

    private var tileStyle: (fill: Color, stroke: Color, lineWidth: CGFloat, fillKey: String) {
        let shade = Double((cell.col * 7 + cell.row * 13) % 5) * 0.06
        guard let lesson = cell.lesson, let state else {
            return (Theme.fog.opacity(0.55 + shade), Theme.background, 1, "fog")
        }
        let colors = unitColors
        let color = colors[cell.unitIndex % colors.count]
        switch state {
        case .done:
            let retention = model.record(lesson)?.retention() ?? 1
            return (color.opacity(0.55 + 0.45 * retention), Theme.background, Stroke.hairline, "done\(Int(retention * 10))")
        case .faded:
            return (color.opacity(0.28), color.opacity(0.6), Stroke.hairline, "faded")
        case .current:
            return (Theme.surfaceRaised, Theme.teal, Stroke.bold, "current")
        case .scouted:
            return (Theme.skyWash, Theme.sky, Stroke.regular, "scouted")
        case .locked:
            return (Theme.fog.opacity(0.8 + shade * 0.5), Theme.background, 1, "locked")
        }
    }
}

/// The name chip over a region. Chips sit on `surfaceRaised` so text never depends on the tile color.
/// For VoiceOver this is the region: one element with its state and an action to open it.
/// Places one view centered on `point`, sliding it sideways just enough to stay inside the
/// container (minus `inset`). For labels near the map's edge.
struct ClampedPosition: Layout {
    var point: CGPoint
    var inset: CGFloat = Space.xs

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        proposal.replacingUnspecifiedDimensions()
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            let minX = bounds.minX + inset + size.width / 2
            let maxX = bounds.maxX - inset - size.width / 2
            let x = minX <= maxX ? min(max(bounds.minX + point.x, minX), maxX) : bounds.midX
            view.place(at: CGPoint(x: x, y: bounds.minY + point.y), anchor: .center, proposal: .unspecified)
        }
    }
}

struct RegionLabel: View {
    let lesson: Lesson
    let state: NodeState
    var onOpen: () -> Void

    var body: some View {
        Group {
            switch state {
            case .locked:
                Image(systemName: "cloud.fog.fill")
                    .font(Typo.caption)
                    .foregroundStyle(Theme.inkSoft.opacity(0.7))
            case .current:
                chip("flag.fill", Theme.tealText, Theme.teal)
            case .scouted:
                chip("binoculars.fill", Theme.skyText, Theme.sky)
            case .faded:
                chip("arrow.clockwise", Theme.coralText, Theme.coral.opacity(0.6))
            case .done:
                chip("checkmark", Theme.tealText, Theme.line)
            }
        }
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(state == .locked ? "Fogged region" : lesson.title)
        .accessibilityValue(stateText)
        .accessibilityAddTraits(state == .locked ? [] : .isButton)
        .accessibilityAction { if state != .locked { onOpen() } }
    }

    private func chip(_ symbol: String, _ iconColor: Color, _ border: Color) -> some View {
        HStack(spacing: Space.xxs) {
            Image(systemName: symbol).foregroundStyle(iconColor)
            Text(lesson.title).foregroundStyle(Theme.ink)
        }
        .font(Typo.micro)
        .multilineTextAlignment(.center)
        // Long lesson titles wrap to two lines instead of ending in an ellipsis on a small phone.
        .lineLimit(2)
        .minimumScaleFactor(0.85)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, Space.s)
        .padding(.vertical, Space.xxs)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Theme.surfaceRaised.opacity(0.94))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(border, lineWidth: 1))
        )
        .frame(maxWidth: 140)
        .floatShadow()
    }

    private var stateText: String {
        switch state {
        case .locked: "Finish earlier lessons to chart it"
        case .current: "Up next"
        case .scouted: "Scouted, ready to explore"
        case .faded: "Fading, review to relight it"
        case .done: "Charted"
        }
    }
}

struct Legend: View {
    var body: some View {
        FlowLayout(spacing: Space.l) {
            item(Theme.teal, "Charted")
            item(Theme.teal.opacity(0.3), "Fading")
            item(Theme.sky.opacity(0.4), "Scouted")
            item(Theme.fog, "Fog")
        }
        .font(Typo.caption)
        .foregroundStyle(Theme.inkSoft)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Legend: charted, fading, scouted, fog")
    }

    private func item(_ c: Color, _ t: String) -> some View {
        HStack(spacing: Space.xs) {
            HexShape().fill(c).frame(width: 14, height: 16)
            Text(t)
        }
    }
}

struct RegionSheet: View {
    @Environment(AppModel.self) private var model
    let lesson: Lesson
    var onStart: () -> Void

    var body: some View {
        let rec = model.record(lesson)
        ScrollView {
            VStack(alignment: .leading, spacing: Space.l) {
                HStack(spacing: Space.m) {
                    IconBadge(symbol: lesson.icon, fill: Theme.teal, foreground: Theme.onTeal, size: 48)
                    VStack(alignment: .leading, spacing: Space.xxs) {
                        Text(lesson.title).font(Typo.title2).foregroundStyle(Theme.ink)
                            .accessibilityAddTraits(.isHeader)
                        Text(statusText(rec)).font(Typo.footnote).foregroundStyle(Theme.inkSoft)
                    }
                }
                if let rec {
                    VStack(alignment: .leading, spacing: Space.s) {
                        Text("Lesson memory").eyebrow()
                        MemoryBar(value: rec.retention(), fading: rec.isFaded)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel("Lesson memory")
                            .accessibilityValue("\(Int((rec.retention() * 100).rounded())) percent")
                        Text("Next fade in about \(Int(rec.halfLifeDays.rounded())) day\(rec.halfLifeDays < 1.5 ? "" : "s") after each review. Strong reviews stretch it.")
                            .font(Typo.caption).foregroundStyle(Theme.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                if rec != nil, !lesson.objectiveIDs.isEmpty {
                    VStack(alignment: .leading, spacing: Space.s) {
                        Text("Skills").eyebrow()
                        ForEach(lesson.objectiveIDs.sorted(), id: \.self) { oid in
                            if let status = model.objectiveStatus(oid) {
                                let due = model.state.objectives[oid]?.isDue(on: DayKey.today) == true
                                HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                                    Image(systemName: due ? "clock.fill" : "checkmark.circle.fill")
                                        .font(Typo.caption)
                                        .foregroundStyle(due ? Theme.coralText : Theme.tealText)
                                        .accessibilityHidden(true)
                                    Text(ObjectiveName.display(oid)).font(Typo.footnoteBold).foregroundStyle(Theme.ink)
                                    Spacer(minLength: Space.xs)
                                    Text(status).font(Typo.caption).foregroundStyle(Theme.inkSoft)
                                        .multilineTextAlignment(.trailing)
                                }
                                .accessibilityElement(children: .combine)
                            }
                        }
                    }
                }
                AtlasBubble(line: AtlasLine(text: lesson.hook, mood: .happy), size: 44)
                Button(rec == nil ? "Explore" : "Review", action: onStart)
                    .buttonStyle(ChunkyButtonStyle.teal)
                    .padding(.top, Space.s)
            }
            .padding(Space.xxl)
        }
        .background(Theme.background.ignoresSafeArea())
    }

    private func statusText(_ rec: LessonRecord?) -> String {
        guard let rec else { return "Uncharted" }
        let pct = Int((rec.retention() * 100).rounded())
        return "Charted \(rec.completions)x · \(pct)% remembered"
    }
}

/// Chunky memory meter: teal while healthy, coral once the lesson is fading. Fills on appear.
struct MemoryBar: View {
    let value: Double
    let fading: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown: Double = 0

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.line)
                Capsule()
                    .fill(fading ? Theme.coral : Theme.teal)
                    .frame(width: max(12, geo.size.width * CGFloat(min(max(shown, 0), 1))))
                    .overlay(alignment: .top) {
                        Capsule().fill(Theme.gloss).frame(height: 3).padding(.horizontal, Space.xs).padding(.top, 2)
                    }
            }
        }
        .frame(height: 12)
        .onAppear {
            guard !reduceMotion else { shown = value; return }
            withAnimation(.easeOut(duration: Motion.slow).delay(0.15)) { shown = value }
        }
    }
}
