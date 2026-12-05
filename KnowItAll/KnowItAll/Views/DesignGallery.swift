#if DEBUG
import SwiftUI

/// Debug-only living style guide. Open the previews at the bottom of this file in Xcode's canvas
/// to check Atlas, colors, type and controls without playing through a lesson.
/// Not compiled into release builds.
struct DesignGallery: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Space.xxl) {
                Text("Design gallery").font(Typo.title).foregroundStyle(Theme.ink)
                section("Atlas moods") { AtlasMoodGrid() }
                section("Atlas reactions") { AtlasReactionTester() }
                section("Accents") { ColorSwatches() }
                section("Type") { TypeScale() }
                section("Buttons") { ButtonSamples() }
                section("Speech bubble") {
                    AtlasBubble(line: AtlasLine(text: "The fog is thinner than it looks. Want to see what's under it?", mood: .teasing), size: 48)
                }
            }
            .padding(Space.page)
        }
        .background(Theme.background.ignoresSafeArea())
    }

    private func section<Content: View>(_ title: String, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: Space.m) {
            Text(title).eyebrow()
            content()
        }
    }
}

/// All six moods at path size and hero size.
struct AtlasMoodGrid: View {
    private let moods: [AtlasMood] = [.happy, .proud, .thinking, .teasing, .excited, .sleepy]

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: Space.m), count: 3), spacing: Space.l) {
            ForEach(moods, id: \.self) { mood in
                VStack(spacing: Space.xs) {
                    AtlasView(mood: mood, size: 64)
                    Text(String(describing: mood)).font(Typo.caption).foregroundStyle(Theme.inkSoft)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, Space.s)
                .cardSurface()
            }
        }
    }
}

/// Tap to replay a cheer or a wince. Recreating the view (new id) plays the reaction on appear.
struct AtlasReactionTester: View {
    @State private var reaction: AtlasReaction?
    @State private var take = 0

    var body: some View {
        HStack(spacing: Space.l) {
            AtlasView(mood: .happy, size: 92, reaction: reaction)
                .id(take)
                .frame(width: 110)
            VStack(spacing: Space.m) {
                Button("Cheer") { play(.cheer) }
                    .buttonStyle(ChunkyButtonStyle.teal)
                Button("Wince") { play(.wince) }
                    .buttonStyle(ChunkyButtonStyle.coral)
            }
        }
    }

    private func play(_ r: AtlasReaction) {
        reaction = r
        take += 1
    }
}

struct ColorSwatches: View {
    private let rows: [(String, Color, Color, Color)] = [
        ("gold", Theme.gold, Theme.goldDeep, Theme.onGold),
        ("teal", Theme.teal, Theme.tealDeep, Theme.onTeal),
        ("coral", Theme.coral, Theme.coralDeep, Theme.onCoral),
        ("sky", Theme.sky, Theme.skyDeep, Theme.onSky),
    ]

    var body: some View {
        VStack(spacing: Space.s) {
            ForEach(rows, id: \.0) { row in
                let (name, fill, deep, ink) = row
                HStack(spacing: Space.m) {
                    Text("Aa")
                        .font(Typo.button)
                        .foregroundStyle(ink)
                        .frame(width: 64, height: 44)
                        .background(RoundedRectangle(cornerRadius: Radius.control, style: .continuous).fill(fill).ledge(deep))
                    RoundedRectangle(cornerRadius: Radius.chip, style: .continuous).fill(deep).frame(width: 28, height: 28)
                    Text(name).font(Typo.subhead).foregroundStyle(Theme.ink)
                    Spacer()
                }
            }
            HStack(spacing: Space.s) {
                ForEach([Theme.background, Theme.surface, Theme.surfaceRaised, Theme.line, Theme.fog, Theme.locked], id: \.self) { c in
                    RoundedRectangle(cornerRadius: Radius.chip, style: .continuous)
                        .fill(c)
                        .overlay(RoundedRectangle(cornerRadius: Radius.chip, style: .continuous).strokeBorder(Theme.line, lineWidth: 1))
                        .frame(height: 32)
                }
            }
        }
    }
}

struct TypeScale: View {
    var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            Text("Hero 1,240").font(Typo.hero)
            Text("Title").font(Typo.title)
            Text("Title 2").font(Typo.title2)
            Text("Headline").font(Typo.headline)
            Text("Body. Atlas talks like a friend who has been there.").font(Typo.body)
            Text("Story. In 1882 the lights came on at Pearl Street.").font(Typo.story)
            Text("Footnote").font(Typo.footnote)
            Text("Eyebrow").eyebrow()
            Text("+15 XP").font(Typo.statSmall)
        }
        .foregroundStyle(Theme.ink)
    }
}

struct ButtonSamples: View {
    var body: some View {
        VStack(spacing: Space.m) {
            Button("Start") {}.buttonStyle(ChunkyButtonStyle.gold)
            Button("Continue") {}.buttonStyle(ChunkyButtonStyle.teal)
            Button("Got it") {}.buttonStyle(ChunkyButtonStyle.coral)
            Button("Try a fresh case") {}.buttonStyle(ChunkyButtonStyle.sky)
            Button("Practice") {}.buttonStyle(ChunkyButtonStyle.quiet)
            Button("Disabled") {}.buttonStyle(ChunkyButtonStyle.teal).disabled(true)
            Button("Not now") {}.buttonStyle(QuietButtonStyle())
        }
    }
}

#Preview("Gallery, light") {
    DesignGallery()
}

#Preview("Gallery, dark") {
    DesignGallery()
        .preferredColorScheme(.dark)
}

#Preview("Atlas moods, dark") {
    AtlasMoodGrid()
        .padding()
        .background(Theme.background)
        .preferredColorScheme(.dark)
}

#Preview("Gallery, accessibility2 text") {
    DesignGallery()
        .dynamicTypeSize(.accessibility2)
}

#Preview("Onboarding") {
    OnboardingView { _ in }
}

#Preview("Onboarding, dark") {
    OnboardingView { _ in }
        .preferredColorScheme(.dark)
}
#endif
