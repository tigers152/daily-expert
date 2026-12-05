import SwiftUI

// Small reusable motion effects. Each one is a no-op or a fade under Reduce Motion;
// callers check `accessibilityReduceMotion` before triggering movement.

/// Horizontal shake. Animate `animatableData` from n to n + 1 to shake once.
struct ShakeEffect: GeometryEffect {
    var amount: CGFloat = 7
    var shakes: CGFloat = 3
    var animatableData: CGFloat

    func effectValue(size: CGSize) -> ProjectionTransform {
        let x = amount * sin(animatableData * .pi * shakes * 2)
        return ProjectionTransform(CGAffineTransform(translationX: x, y: 0))
    }
}

/// A ring of sparkles that flies outward and fades. Fires each time `trigger` changes.
struct SparkleBurst: View {
    var trigger: Int
    var color: Color = Theme.gold
    var radius: CGFloat = 34
    var count: Int = 8
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var progress: Double = 1

    var body: some View {
        ZStack {
            ForEach(0..<count, id: \.self) { i in
                let angle = Double(i) / Double(count) * 2 * Double.pi
                let reach = Double(radius) * (0.7 + progress * 0.9)
                Image(systemName: i % 2 == 0 ? "sparkle" : "circle.fill")
                    .font(i % 2 == 0 ? Typo.caption : Typo.micro)
                    .imageScale(i % 2 == 0 ? .medium : .small)
                    .foregroundStyle(color)
                    .scaleEffect(1 - progress * 0.5)
                    .offset(x: CGFloat(cos(angle) * reach), y: CGFloat(sin(angle) * reach))
                    .opacity(1 - progress)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: trigger) { _, _ in
            guard !reduceMotion else { return }
            progress = 0
            withAnimation(.easeOut(duration: Motion.slow)) { progress = 1 }
        }
    }
}

/// Soft expanding ring, used behind things that just changed state (a node relighting, a tile charting).
struct RingPulse: View {
    var trigger: Int
    var color: Color = Theme.gold
    var size: CGFloat = 80
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var progress: Double = 1

    var body: some View {
        Circle()
            .stroke(color, lineWidth: 4)
            .frame(width: size, height: size)
            .scaleEffect(1 + progress * 0.6)
            .opacity(1 - progress)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onChange(of: trigger) { _, _ in
                guard !reduceMotion else { return }
                progress = 0
                withAnimation(.easeOut(duration: Motion.slow)) { progress = 1 }
            }
    }
}

/// Slowly turning rays behind a hero or a reward. Still under Reduce Motion.
struct Sunburst: View {
    var color: Color = Theme.gold
    var rays: Int = 12
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var spin = false

    var body: some View {
        ZStack {
            ForEach(0..<rays, id: \.self) { i in
                RayShape()
                    .fill(color.opacity(0.16))
                    .rotationEffect(.degrees(Double(i) / Double(rays) * 360))
            }
        }
        .rotationEffect(.degrees(spin ? 360 : 0))
        .mask { RadialGradient(colors: [.black, .clear], center: .center, startRadius: 10, endRadius: 150) }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(Motion.spinLoop) { spin = true }
        }
    }
}

/// A thin wedge from the center to the top edge.
struct RayShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let length = min(rect.width, rect.height) / 2
        let half = Double.pi / 30
        p.move(to: c)
        p.addLine(to: CGPoint(x: c.x + length * CGFloat(sin(-half)), y: c.y - length * CGFloat(cos(-half))))
        p.addLine(to: CGPoint(x: c.x + length * CGFloat(sin(half)), y: c.y - length * CGFloat(cos(half))))
        p.closeSubpath()
        return p
    }
}
