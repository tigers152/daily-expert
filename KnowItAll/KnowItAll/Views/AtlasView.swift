import SwiftUI

/// A one-off reaction Atlas plays on top of its mood.
enum AtlasReaction: Equatable {
    /// Right answer: hop, stretch, land with a squash, compass needle spins.
    case cheer
    /// Wrong answer: squash, quick head shake, squeezed eyes.
    case wince
}

/// Atlas: a gold hexagon cartographer with a compass-needle antenna, drawn entirely in SwiftUI shapes.
///
/// Every part is sized from `size` (the body width), so Atlas reads the same at 36 pt and 120 pt.
/// The frame is `size` wide and `1.3 × size` tall, so the needle and the ground shadow fit.
/// Idle: bob, breathe, needle wobble, blink. Thinking sweeps the needle round; sleepy droops it and drifts Zs.
/// The needle and the Zs run off a clock (TimelineView) so they keep going through mood changes and reactions.
/// Under Reduce Motion Atlas holds still and only the expression changes.
struct AtlasView: View {
    var mood: AtlasMood = .happy
    var size: CGFloat = 64
    var reaction: AtlasReaction? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // Idle
    @State private var bob = false
    @State private var breathe = false
    @State private var blink = false

    // Reaction
    @State private var reacting: AtlasReaction?
    @State private var lift: CGFloat = 0
    @State private var squash: CGFloat = 0
    @State private var spin: Double = 0
    @State private var shake: CGFloat = 0

    /// The expression on screen: a cheer borrows the excited face.
    private var face: AtlasMood { reacting == .cheer ? .excited : mood }
    private var wincing: Bool { reacting == .wince }

    var body: some View {
        ZStack {
            Ellipse()
                .fill(Theme.shadow)
                .frame(width: size * (bob ? 0.44 : 0.5), height: size * 0.07)
                .offset(y: y(0.56))
            // Idle and reaction motion live on separate modifiers so a reaction never cancels a loop.
            character
                .scaleEffect(x: 1, y: breathe ? 1.02 : 1, anchor: .bottom)
                .scaleEffect(x: 1 + squash, y: 1 - squash, anchor: .bottom)
                .offset(y: (bob ? -0.025 : 0.02) * size)
                .offset(y: lift * size)
                .modifier(ShakeEffect(amount: size * 0.06, shakes: 2, animatableData: shake))
        }
        .frame(width: size, height: size * 1.3)
        .motion(Motion.bouncy, value: mood)
        .motion(Motion.snappy, value: reacting)
        .onAppear {
            startIdle()
            if let reaction { react(reaction) }
        }
        .onChange(of: reaction) { _, new in
            if let new { react(new) }
        }
        .task(id: reduceMotion) { await blinkLoop() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Atlas")
    }

    // MARK: Layout helpers

    /// Vertical position, as a fraction of `size`, measured from the frame center.
    private func y(_ v: CGFloat) -> CGFloat { (v + 0.04) * size }
    private func x(_ v: CGFloat) -> CGFloat { v * size }

    // MARK: Parts

    private var character: some View {
        ZStack {
            arm(left: true)
            arm(left: false)
            foot(left: true)
            foot(left: false)
            antenna
            hexBody
            brow(left: true)
            brow(left: false)
            eye(left: true)
            eye(left: false)
            if hasBlush {
                cheek(left: true)
                cheek(left: false)
            }
            mouth
                .offset(y: y(0.17))
            if face == .sleepy && !wincing {
                sleepyZs
            }
        }
    }

    private var hexBody: some View {
        let w = size * 0.78
        let h = size * 0.86
        return HexShape()
            .fill(LinearGradient(colors: [Theme.gold, Theme.gold, Theme.goldDeep], startPoint: .top, endPoint: .bottom))
            .overlay {
                // Faint chart lines: Atlas is a cartographer.
                Path { p in
                    for f in [0.2, 0.8] as [CGFloat] {
                        p.move(to: CGPoint(x: 0, y: h * f))
                        p.addQuadCurve(to: CGPoint(x: w, y: h * f), control: CGPoint(x: w / 2, y: h * f + h * 0.07))
                    }
                }
                .stroke(Theme.goldDeep.opacity(0.22), lineWidth: size * 0.015)
                .clipShape(HexShape())
            }
            .overlay(HexShape().stroke(Theme.goldDeep, style: StrokeStyle(lineWidth: size * 0.05, lineJoin: .round)))
            .overlay {
                Ellipse()
                    .fill(Theme.gloss)
                    .frame(width: size * 0.26, height: size * 0.09)
                    .rotationEffect(.degrees(-24))
                    .offset(x: -size * 0.15, y: -size * 0.26)
            }
            .frame(width: w, height: h)
            .offset(y: y(0.06))
    }

    private var antenna: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { context in
            antennaParts(idle: reduceMotion ? 0 : idleNeedle(at: context.date))
        }
    }

    /// The live part of the needle angle: a wobble, or a full search sweep while thinking.
    private func idleNeedle(at date: Date) -> Double {
        let t = date.timeIntervalSinceReferenceDate
        if wincing { return 0 }
        switch face {
        case .thinking:
            return t.truncatingRemainder(dividingBy: Motion.needleSeekPeriod) / Motion.needleSeekPeriod * 360
        case .sleepy:
            return 0
        case .excited:
            return sin(t * 2 * .pi / (Motion.needleWobblePeriod / 2)) * 7
        default:
            return sin(t * 2 * .pi / Motion.needleWobblePeriod) * 10
        }
    }

    private func antennaParts(idle: Double) -> some View {
        ZStack {
            Capsule()
                .fill(Theme.goldDeep)
                .frame(width: size * 0.045, height: size * 0.15)
                .offset(y: y(-0.43))
            VStack(spacing: 0) {
                Triangle().fill(Theme.teal)
                    .frame(width: size * 0.11, height: size * 0.13)
                Triangle().fill(Theme.atlasEye)
                    .frame(width: size * 0.11, height: size * 0.13)
                    .rotationEffect(.degrees(180))
            }
            .overlay(Circle().fill(Theme.goldDeep).frame(width: size * 0.05, height: size * 0.05))
            .rotationEffect(.degrees(needlePose + spin + idle))
            .offset(y: y(-0.56))
        }
    }

    /// The resting needle angle for the expression. Animated by the mood spring.
    private var needlePose: Double {
        if wincing { return 28 }
        return face == .sleepy ? 40 : 0
    }

    private struct ArmPose {
        var left: Double
        var right: Double
        var drop: CGFloat
    }

    /// Left arm: positive angles raise it. Right arm: negative angles raise it.
    private var armPose: ArmPose {
        if wincing { return ArmPose(left: 20, right: -20, drop: 0.1) }
        switch face {
        case .happy: return ArmPose(left: -35, right: 35, drop: 0.14)
        case .proud: return ArmPose(left: -65, right: 65, drop: 0.2)
        case .thinking: return ArmPose(left: -35, right: -115, drop: 0.12)
        case .teasing: return ArmPose(left: -35, right: -60, drop: 0.12)
        case .excited: return ArmPose(left: 50, right: -50, drop: 0.02)
        case .sleepy: return ArmPose(left: -75, right: 75, drop: 0.22)
        }
    }

    private func arm(left: Bool) -> some View {
        let pose = armPose
        return Capsule()
            .fill(Theme.goldDeep)
            .frame(width: size * 0.26, height: size * 0.085)
            .rotationEffect(.degrees(left ? pose.left : pose.right), anchor: left ? .trailing : .leading)
            .offset(x: x(left ? -0.42 : 0.42), y: y(pose.drop))
    }

    private func foot(left: Bool) -> some View {
        Capsule()
            .fill(Theme.goldDeep)
            .frame(width: size * 0.16, height: size * 0.08)
            .offset(x: x(left ? -0.14 : 0.14), y: y(0.5))
    }

    // MARK: Face

    private var hasBlush: Bool {
        guard !wincing else { return false }
        switch face {
        case .happy, .proud, .excited, .teasing: return true
        default: return false
        }
    }

    private func cheek(left: Bool) -> some View {
        Ellipse()
            .fill(Theme.atlasBlush)
            .frame(width: size * 0.1, height: size * 0.06)
            .offset(x: x(left ? -0.26 : 0.26), y: y(0.1))
    }

    private func browAngle(_ left: Bool) -> Double {
        if wincing { return 22 }
        switch face {
        case .happy: return -8
        case .proud: return -12
        case .thinking: return left ? -18 : 6
        case .teasing: return left ? 12 : -16
        case .excited: return -10
        case .sleepy: return 10
        }
    }

    private func browLift(_ left: Bool) -> CGFloat {
        if wincing { return -0.02 }
        switch face {
        case .happy: return 0
        case .proud: return 0.02
        case .thinking: return left ? 0.045 : 0
        case .teasing: return left ? -0.01 : 0.035
        case .excited: return 0.05
        case .sleepy: return -0.02
        }
    }

    private func brow(left: Bool) -> some View {
        Capsule()
            .fill(Theme.atlasInk.opacity(0.85))
            .frame(width: size * 0.11, height: size * 0.03)
            .rotationEffect(.degrees(left ? browAngle(true) : -browAngle(false)))
            .offset(x: x(left ? -0.15 : 0.15), y: y(-0.17 - browLift(left)))
    }

    private func eye(left: Bool) -> some View {
        eyeShape(left: left)
            .offset(x: x(left ? -0.15 : 0.15), y: y(-0.01))
    }

    private var stroke: StrokeStyle {
        StrokeStyle(lineWidth: size * 0.04, lineCap: .round, lineJoin: .round)
    }

    @ViewBuilder
    private func eyeShape(left: Bool) -> some View {
        if wincing {
            Chevron(pointsRight: left)
                .stroke(Theme.atlasInk, style: stroke)
                .frame(width: size * 0.1, height: size * 0.11)
        } else {
            switch face {
            case .proud:
                EyeArc().stroke(Theme.atlasInk, style: stroke)
                    .frame(width: size * 0.14, height: size * 0.07)
            case .sleepy:
                EyeArc().stroke(Theme.atlasInk, style: stroke)
                    .frame(width: size * 0.13, height: size * 0.05)
                    .rotationEffect(.degrees(180))
            case .teasing where !left:
                EyeArc().stroke(Theme.atlasInk, style: stroke)
                    .frame(width: size * 0.14, height: size * 0.07)
            default:
                openEye(big: face == .excited)
            }
        }
    }

    private var pupilOffset: CGSize {
        switch face {
        case .thinking: CGSize(width: size * 0.03, height: -size * 0.045)
        case .teasing: CGSize(width: size * 0.025, height: size * 0.01)
        default: CGSize(width: 0, height: size * 0.015)
        }
    }

    private func openEye(big: Bool) -> some View {
        let w = size * (big ? 0.21 : 0.18)
        let h = size * (big ? 0.25 : 0.22)
        let look = pupilOffset
        return ZStack {
            Ellipse().fill(Theme.atlasEye)
            Circle().fill(Theme.atlasInk)
                .frame(width: w * (big ? 0.62 : 0.55), height: w * (big ? 0.62 : 0.55))
                .offset(look)
            Circle().fill(Theme.atlasEye)
                .frame(width: w * 0.22, height: w * 0.22)
                .offset(x: look.width + w * 0.12, y: look.height - h * 0.12)
            if big {
                Circle().fill(Theme.atlasEye)
                    .frame(width: w * 0.1, height: w * 0.1)
                    .offset(x: look.width - w * 0.1, y: look.height + h * 0.1)
            }
        }
        .frame(width: w, height: h)
        .scaleEffect(x: 1, y: blink ? 0.08 : 1)
    }

    @ViewBuilder
    private var mouth: some View {
        if wincing {
            RoundedRectangle(cornerRadius: size * 0.025, style: .continuous)
                .fill(Theme.atlasEye)
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.025, style: .continuous)
                        .stroke(Theme.atlasInk, lineWidth: size * 0.03)
                )
                .overlay(Rectangle().fill(Theme.atlasInk).frame(height: size * 0.015))
                .frame(width: size * 0.2, height: size * 0.07)
        } else {
            switch face {
            case .happy:
                SmileArc().stroke(Theme.atlasInk, style: stroke)
                    .frame(width: size * 0.2, height: size * 0.08)
            case .proud:
                SmileArc().stroke(Theme.atlasInk, style: stroke)
                    .frame(width: size * 0.26, height: size * 0.1)
            case .thinking:
                Capsule().fill(Theme.atlasInk)
                    .frame(width: size * 0.1, height: size * 0.035)
                    .rotationEffect(.degrees(-10))
                    .offset(x: size * 0.05)
            case .teasing:
                Smirk().stroke(Theme.atlasInk, style: stroke)
                    .frame(width: size * 0.2, height: size * 0.08)
            case .excited:
                HalfCircle().fill(Theme.atlasInk)
                    .overlay(alignment: .bottom) {
                        Ellipse().fill(Theme.coral)
                            .frame(width: size * 0.11, height: size * 0.06)
                            .offset(y: -size * 0.005)
                    }
                    .clipShape(HalfCircle())
                    .frame(width: size * 0.24, height: size * 0.12)
            case .sleepy:
                Ellipse().stroke(Theme.atlasInk, lineWidth: size * 0.03)
                    .frame(width: size * 0.06, height: size * 0.07)
            }
        }
    }

    private var sleepyZs: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            ZStack {
                ForEach(0..<3, id: \.self) { i in
                    // Each Z rises and fades on its own phase, a third of a period apart.
                    let phase = reduceMotion ? 0.3 : zPhase(t, index: i)
                    Text("z")
                        .font(.system(size: size * (0.12 + CGFloat(i) * 0.04), weight: .heavy, design: .rounded))
                        .foregroundStyle(Theme.skyText)
                        .offset(x: x(0.36 + CGFloat(i) * 0.08),
                                y: y(-0.42 - CGFloat(i) * 0.12) - CGFloat(phase) * size * 0.12)
                        .opacity(reduceMotion ? 0.8 : 0.9 * (1 - phase))
                }
            }
        }
    }

    private func zPhase(_ t: Double, index: Int) -> Double {
        let period = Motion.zDriftPeriod
        let shifted = t + Double(index) * period / 3
        return shifted.truncatingRemainder(dividingBy: period) / period
    }

    // MARK: Motion

    private func startIdle() {
        guard !reduceMotion else { return }
        withAnimation(Motion.idleLoop) { bob = true }
        withAnimation(Motion.breatheLoop) { breathe = true }
    }

    private func blinkLoop() async {
        guard !reduceMotion else { return }
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(Double.random(in: 2.5...5)))
            if Task.isCancelled { return }
            withAnimation(.easeInOut(duration: Motion.instant)) { blink = true }
            try? await Task.sleep(for: .milliseconds(140))
            withAnimation(.easeInOut(duration: Motion.instant)) { blink = false }
        }
    }

    private func react(_ r: AtlasReaction) {
        guard !reduceMotion else {
            withAnimation(Motion.fade) { reacting = r }
            after(0.9) { withAnimation(Motion.fade) { reacting = nil } }
            return
        }
        reacting = r
        switch r {
        case .cheer:
            withAnimation(.easeOut(duration: 0.16)) { lift = -0.16; squash = -0.06 }
            withAnimation(.easeInOut(duration: 0.5)) { spin += 360 }
            after(0.16) { withAnimation(.easeIn(duration: 0.14)) { lift = 0; squash = 0 } }
            after(0.30) { withAnimation(.spring(response: 0.18, dampingFraction: 0.5)) { squash = 0.08 } }
            after(0.42) { withAnimation(Motion.bouncy) { squash = 0 } }
        case .wince:
            withAnimation(Motion.snappy) { squash = 0.07 }
            withAnimation(.linear(duration: 0.4)) { shake += 1 }
            after(0.4) { withAnimation(Motion.bouncy) { squash = 0 } }
        }
        after(0.9) { withAnimation(Motion.gentle) { reacting = nil } }
    }

    private func after(_ seconds: Double, _ work: @escaping () -> Void) {
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
    }
}

// MARK: - Shapes

struct Triangle: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.midX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        p.closeSubpath()
        return p
    }
}

struct SmileArc: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY), control: CGPoint(x: r.midX, y: r.maxY * 1.6))
        return p
    }
}

/// A closed, happy eye: an arch.
struct EyeArc: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.maxY))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.maxY), control: CGPoint(x: r.midX, y: r.minY - r.height * 0.6))
        return p
    }
}

/// A lopsided grin, low on the left and up on the right.
struct Smirk: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY + r.height * 0.45))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY), control: CGPoint(x: r.minX + r.width * 0.6, y: r.maxY * 1.2))
        return p
    }
}

/// Squeezed eye: ">" on the left, "<" on the right.
struct Chevron: Shape {
    var pointsRight: Bool

    func path(in r: CGRect) -> Path {
        var p = Path()
        if pointsRight {
            p.move(to: CGPoint(x: r.minX, y: r.minY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.midY))
            p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        } else {
            p.move(to: CGPoint(x: r.maxX, y: r.minY))
            p.addLine(to: CGPoint(x: r.minX, y: r.midY))
            p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        }
        return p
    }
}

struct HalfCircle: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        p.addArc(center: CGPoint(x: r.midX, y: r.minY), radius: r.width / 2,
                 startAngle: .degrees(0), endAngle: .degrees(180), clockwise: false)
        p.closeSubpath()
        return p
    }
}

// MARK: - Speech bubble

/// Atlas plus a speech bubble. Used on the path, in lessons and on results.
struct AtlasBubble: View {
    var line: AtlasLine
    var size: CGFloat = 56
    var reaction: AtlasReaction? = nil
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(alignment: .bottom, spacing: Space.s) {
            AtlasView(mood: line.mood, size: size, reaction: reaction)
                .accessibilityHidden(true)
            Text(line.text)
                .font(Typo.callout)
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, Space.l)
                .padding(.vertical, Space.m)
                .cardSurface(radius: Radius.card, fill: Theme.surfaceRaised)
                .id(line.text)
                .transition(.motion(.scale(scale: 0.9, anchor: .bottomLeading).combined(with: .opacity), reduce: reduceMotion))
            Spacer(minLength: 0)
        }
        .motion(Motion.bouncy, value: line.text)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Atlas says: \(line.text)")
    }
}
