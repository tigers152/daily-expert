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
        .sheet(item: $selected) { lesson in
            RegionSheet(lesson: lesson) {
                selected = nil
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    activeLesson = ActiveLesson(lesson: lesson, review: model.record(lesson) != nil)
                }
            }
            .presentationDetents([.medium])
        }
        #if os(iOS)
        .fullScreenCover(item: $activeLesson) { LessonView(lesson: $0.lesson, review: $0.review) }
        #else
        .sheet(item: $activeLesson) { LessonView(lesson: $0.lesson, review: $0.review).frame(minWidth: Space.column, minHeight: 720) }
        #endif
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
}

struct TerritoryMap: View {
    @Environment(AppModel.self) private var model
    let territory: Territory
    @Binding var selected: Lesson?
    let cols = 7
    let tilesPerLesson = 4

    private var cells: [HexCell] {
        var result: [HexCell] = []
        var lessonTiles: [(Lesson, Int)] = []
        for (u, unit) in territory.units.enumerated() {
            for lesson in unit.lessons {
                for _ in 0..<tilesPerLesson { lessonTiles.append((lesson, u)) }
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
                    result.append(HexCell(id: row * 100 + col, col: col, row: row, lesson: lessonTiles[i].0, unitIndex: lessonTiles[i].1))
                    i += 1
                } else {
                    result.append(HexCell(id: row * 100 + col, col: col, row: row, lesson: nil, unitIndex: -1))
                }
            }
        }
        return result
    }

    var body: some View {
        Panel(padding: Space.l) {
            VStack(alignment: .leading, spacing: Space.m) {
                HStack {
                    Image(systemName: territory.icon).foregroundStyle(Theme.tealText).accessibilityHidden(true)
                    Text(territory.name).font(Typo.headline).foregroundStyle(Theme.ink)
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    Text(model.rank(territory).title).eyebrow(Theme.tealText)
                }
                GeometryReader { geo in
                    let r = hexRadius(width: geo.size.width)
                    ZStack(alignment: .topLeading) {
                        ForEach(cells) { cell in
                            HexTile(cell: cell, radius: r, territory: territory) {
                                if let l = cell.lesson, model.nodeState(l, in: territory) != .locked { selected = l }
                            }
                            .position(center(cell, r: r))
                        }
                        ForEach(labelPositions(r: r), id: \.0.id) { lesson, point in
                            RegionLabel(lesson: lesson, territory: territory)
                                .position(point)
                                .allowsHitTesting(false)
                        }
                    }
                }
                .aspectRatio(mapAspect, contentMode: .fit)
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

    private func labelPositions(r: CGFloat) -> [(Lesson, CGPoint)] {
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
            let angle = Double.pi / 180 * (60 * Double(i) - 90)
            let pt = CGPoint(x: c.x + r * cos(angle), y: c.y + r * sin(angle))
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        return p
    }
}

struct HexTile: View {
    @Environment(AppModel.self) private var model
    let cell: HexCell
    let radius: CGFloat
    let territory: Territory
    var onTap: () -> Void

    private static let unitColors: [Color] = [Theme.teal, Theme.sky, Theme.gold, Theme.coral]

    var body: some View {
        let style = tileStyle
        Button(action: onTap) {
            HexShape()
                .fill(style.fill)
                .overlay(HexShape().stroke(style.stroke, lineWidth: style.lineWidth))
                .frame(width: sqrt(3.0) * radius - 2, height: 2 * radius - 2)
        }
        .buttonStyle(.plain)
        .disabled(cell.lesson == nil)
        .motion(Motion.relight, value: style.fillKey)
    }

    private var tileStyle: (fill: Color, stroke: Color, lineWidth: CGFloat, fillKey: String) {
        guard let lesson = cell.lesson else {
            let shade = Double((cell.col * 7 + cell.row * 13) % 5) * 0.06
            return (Theme.fog.opacity(0.55 + shade), Theme.background, 1, "fog")
        }
        let color = Self.unitColors[cell.unitIndex % Self.unitColors.count]
        switch model.nodeState(lesson, in: territory) {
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
            let shade = Double((cell.col * 7 + cell.row * 13) % 5) * 0.06
            return (Theme.fog.opacity(0.8 + shade * 0.5), Theme.background, 1, "locked")
        }
    }
}

struct RegionLabel: View {
    @Environment(AppModel.self) private var model
    let lesson: Lesson
    let territory: Territory

    var body: some View {
        let state = model.nodeState(lesson, in: territory)
        Group {
            switch state {
            case .locked:
                Image(systemName: "cloud.fog.fill").foregroundStyle(Theme.inkSoft.opacity(0.6))
            case .current:
                Label(lesson.title, systemImage: "flag.fill").foregroundStyle(Theme.tealText)
            case .scouted:
                Label(lesson.title, systemImage: "binoculars.fill").foregroundStyle(Theme.skyText)
            case .faded:
                Label(lesson.title, systemImage: "arrow.clockwise").foregroundStyle(Theme.ink.opacity(0.7))
            case .done:
                Text(lesson.title).foregroundStyle(.white)
            }
        }
        .font(Typo.micro)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .frame(maxWidth: 110)
        .shadow(color: state == .done ? .black.opacity(0.25) : .clear, radius: 1, y: 1)
    }
}

struct Legend: View {
    var body: some View {
        HStack(spacing: Space.l) {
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
                    ProgressView(value: rec.retention()).tint(rec.isFaded ? Theme.coral : Theme.teal)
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
                            HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                                Circle().fill(model.state.objectives[oid]?.isDue(on: DayKey.today) == true ? Theme.coral : Theme.teal)
                                    .frame(width: 8, height: 8)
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
            Spacer()
            Button(rec == nil ? "Explore" : "Review", action: onStart)
                .buttonStyle(ChunkyButtonStyle.teal)
        }
        .padding(Space.xxl)
        .background(Theme.background.ignoresSafeArea())
    }

    private func statusText(_ rec: LessonRecord?) -> String {
        guard let rec else { return "Uncharted" }
        let pct = Int((rec.retention() * 100).rounded())
        return "Charted \(rec.completions)x · \(pct)% remembered"
    }
}
