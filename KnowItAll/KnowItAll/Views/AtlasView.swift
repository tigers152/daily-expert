import SwiftUI

/// Atlas, concept B: a gold hexagon cartographer with a compass-needle antenna.
/// Built from shapes so every mood animates natively.
struct AtlasView: View {
    var mood: AtlasMood = .happy
    var size: CGFloat = 64
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var blink = false
    @State private var bob = false

    var body: some View {
        ZStack {
            // Arms
            Capsule().fill(Theme.goldDeep)
                .frame(width: size * 0.26, height: size * 0.08)
                .rotationEffect(.degrees(mood == .excited ? -45 : 30))
                .offset(x: -size * 0.4, y: mood == .excited ? -size * 0.04 : size * 0.04)
            Capsule().fill(Theme.goldDeep)
                .frame(width: size * 0.26, height: size * 0.08)
                .rotationEffect(.degrees(mood == .excited ? 45 : -30))
                .offset(x: size * 0.4, y: mood == .excited ? -size * 0.04 : size * 0.12)

            // Compass-needle antenna
            Triangle()
                .fill(Theme.teal)
                .frame(width: size * 0.16, height: size * 0.16)
                .rotationEffect(.degrees(mood == .thinking ? 12 : 0))
                .offset(y: -size * 0.47)

            // Hexagon body
            HexShape()
                .fill(Theme.gold)
                .overlay(HexShape().stroke(Theme.goldDeep, style: StrokeStyle(lineWidth: size * 0.06, lineJoin: .round)))
                .frame(width: size * 0.78, height: size * 0.9)
                .offset(y: size * 0.03)

            // Eyes
            HStack(spacing: size * 0.08) {
                eye
                eye
            }
            .offset(y: -size * 0.04)

            // Mouth
            mouth
                .offset(y: size * 0.17)

            // Cheeks when proud or excited
            if mood == .proud || mood == .excited {
                HStack(spacing: size * 0.4) {
                    Circle().fill(Theme.coral.opacity(0.5)).frame(width: size * 0.09, height: size * 0.09)
                    Circle().fill(Theme.coral.opacity(0.5)).frame(width: size * 0.09, height: size * 0.09)
                }
                .offset(y: size * 0.1)
            }
        }
        .frame(width: size, height: size * 1.05)
        .offset(y: bob ? -size * 0.03 : size * 0.03)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(Motion.idleLoop) { bob = true }
            scheduleBlink()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Atlas")
    }

    @ViewBuilder private var eye: some View {
        switch mood {
        case .sleepy:
            Capsule().fill(Theme.ink).frame(width: size * 0.12, height: size * 0.03)
        case .teasing:
            Capsule().fill(Theme.ink).frame(width: size * 0.12, height: blink ? size * 0.02 : size * 0.06)
        default:
            ZStack {
                Ellipse().fill(Color.white).frame(width: size * 0.2, height: blink ? size * 0.02 : size * 0.23)
                if !blink {
                    Circle().fill(Theme.ink).frame(width: size * 0.1, height: size * 0.1)
                        .offset(x: mood == .thinking ? size * 0.03 : size * 0.01, y: mood == .thinking ? -size * 0.04 : size * 0.02)
                    Circle().fill(Color.white).frame(width: size * 0.03, height: size * 0.03)
                        .offset(x: size * 0.03, y: -size * 0.005)
                }
            }
        }
    }

    @ViewBuilder private var mouth: some View {
        switch mood {
        case .excited, .proud:
            HalfCircle().fill(Theme.ink).frame(width: size * 0.2, height: size * 0.1)
        case .thinking:
            Capsule().fill(Theme.ink).frame(width: size * 0.12, height: size * 0.035).rotationEffect(.degrees(-8))
        case .teasing:
            SmileArc().stroke(Theme.ink, style: StrokeStyle(lineWidth: size * 0.035, lineCap: .round))
                .frame(width: size * 0.18, height: size * 0.07).rotationEffect(.degrees(-10))
        default:
            SmileArc().stroke(Theme.ink, style: StrokeStyle(lineWidth: size * 0.035, lineCap: .round))
                .frame(width: size * 0.2, height: size * 0.08)
        }
    }

    private func scheduleBlink() {
        DispatchQueue.main.asyncAfter(deadline: .now() + Double.random(in: 2.5...5)) {
            withAnimation(.easeInOut(duration: Motion.instant)) { blink = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
                withAnimation(.easeInOut(duration: Motion.instant)) { blink = false }
                scheduleBlink()
            }
        }
    }
}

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

/// Atlas plus a speech bubble. Used on the path, in lessons and on results.
struct AtlasBubble: View {
    var line: AtlasLine
    var size: CGFloat = 56
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(alignment: .bottom, spacing: Space.s) {
            AtlasView(mood: line.mood, size: size)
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
