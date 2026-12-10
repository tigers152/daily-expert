# Know-It-All design system

This is the source of truth for how Know-It-All looks, moves and feels. `KnowItAll/Views/Theme.swift` implements it. When a value changes, change it here first, then in Theme.swift, and never hardcode a size, color, radius, spring or haptic in a view.

The bar: Duolingo polish with Candy Crush pull. Every tap should feel physical, every right answer should feel earned, and every reward should land on its own beat. The app exists to replace a scroll, so it has to be more satisfying than one in under three minutes.

## Principles

1. **Physical.** Pressable things sit on a hard ledge and drop when pressed. Nothing important is flat.
2. **One beat at a time.** Rewards arrive in sequence, each with its own motion and haptic. Never dump five things at once.
3. **Atlas is the voice.** Feedback, encouragement and teasing come from Atlas in a speech bubble, not from system alerts.
4. **Color means something.** Gold is progress and reward. Teal is right and "go". Coral is wrong and streak heat. Sky is elsewhere: scouted, bridged, checkpoint. Don't use an accent for decoration only.
5. **Calm when asked.** Reduce Motion turns every movement into a crossfade and stops every loop. Nothing is lost, only the movement.

## Color

All colors are dynamic and resolve per appearance. Hex values are sRGB.

### Surfaces and ink

| Token | Light | Dark | Use |
|---|---|---|---|
| `background` | `#F6F1E6` | `#10151E` | Screen background (parchment / night chart) |
| `surface` | `#FFFDF8` | `#1A2130` | Cards, panels, option tiles |
| `surfaceRaised` | `#FFFFFF` | `#232C3E` | Speech bubbles, floating labels |
| `line` | `#E4DCCB` | `#2E3850` | Hairlines, idle borders, idle ledges |
| `fog` | `#D9D2C3` | `#252D3D` | Unexplored map tiles |
| `locked` | `#CFC7B6` | `#343E55` | Locked nodes, disabled buttons |
| `ink` | `#1E2A3B` | `#EDE6D6` | Primary text |
| `inkSoft` | `#556072` | `#A3AAB8` | Secondary text, idle icons |

`inkSoft` moved from `#5C6778` to `#556072` in light mode so it clears 4.5:1 on every light surface, including `locked`.

### Accents

| Token | Light | Dark | Deep (ledge) light / dark |
|---|---|---|---|
| `gold` | `#D99A1E` | `#F2B441` | `#A8730C` / `#C48A1F` |
| `teal` | `#1F9E89` | `#3CC7AE` | `#157565` / `#22927F` |
| `coral` | `#E0594B` | `#F07A6C` | `#AE3E33` / `#BF5549` |
| `sky` | `#3A7BD5` | `#6EA4F0` | `#2A5DA8` / `#4A82D0` |

Accent fills are for shapes. They are not safe for small text, so text has its own tokens.

### Accent text (4.5:1 or better on `background` and `surface`)

| Token | Light | Dark |
|---|---|---|
| `goldText` | `#8F620A` | `#F2B441` |
| `tealText` | `#157565` | `#3CC7AE` |
| `coralText` | `#AE3E33` | `#F07A6C` |
| `skyText` | `#2F6BC4` | `#6EA4F0` |

### Content on an accent fill

White on light gold is 2.4:1 and white on dark-mode teal is 2.1:1, both failures. So content on a fill uses:

| Token | Light | Dark | Contrast on its fill |
|---|---|---|---|
| `onGold` | `#3B2A06` | `#2A1E05` | 5.6:1 / 7.5:1 |
| `onTeal` | white | `#0B1A17` | 3.3:1 (large bold only) / 8.7:1 |
| `onCoral` | white | `#1F0B08` | 3.7:1 (large bold only) / 6.7:1 |
| `onSky` | white | `#0B1424` | 4.2:1 / 7.2:1 |

Light-mode white on teal and coral only passes as large text (17 pt heavy and up) or as a symbol. Keep text on those fills at `button` size or bigger.

### Washes

`gloss` is white at 22%, the enamel highlight on nodes and badges.

### Atlas

| Token | Light | Dark | Use |
|---|---|---|---|
| `atlasInk` | `#1E2A3B` | `#1E2A3B` | Pupils, brows, mouth. Fixed: Atlas's face sits on gold in both modes, so it must not flip to light ink in dark mode |
| `atlasEye` | `#FFFFFF` | `#FFFDF8` | Eye whites, eye shine, the lower half of the compass needle |
| `atlasBlush` | `coral` at 45% | same | Cheeks on happy, proud, teasing and excited |

`atlasInk` on `gold` is 5.9:1 in light mode and 7.9:1 in dark mode. The face sits in the upper body, clear of the `goldDeep` end of the gradient.

`goldWash`, `tealWash`, `coralWash` at 14% and `skyWash` at 13% of the accent. Use them behind selected, correct and wrong states, and always pair them with a full-strength border so the state never depends on the tint alone.

## Type

All type is SF Rounded except stories, which use New York (system serif) for the "field journal" voice. On iOS each token rides a system text style, so it scales with Dynamic Type. macOS has no Dynamic Type and smaller text styles, so there each token is fixed at its iOS default size.

| Token | Text style | Size at default | Weight | Use |
|---|---|---|---|---|
| `hero` | largeTitle | 34 | heavy | Results headline |
| `title` | title | 28 | heavy | Screen titles, lesson hook title |
| `title2` | title2 | 22 | heavy | Question prompts, sheet titles |
| `title3` | title3 | 20 | bold | Territory names |
| `headline` | headline | 17 | heavy | Card titles, unit banners |
| `button` | headline | 17 | heavy, uppercase, +0.6 tracking | Chunky buttons |
| `option` | body | 17 | semibold | Answer options |
| `body` | body | 17 | medium | Feedback explanations |
| `callout` | callout | 16 | medium | Atlas speech |
| `subhead` | subheadline | 15 | semibold | Match tiles, chips, quiet buttons |
| `footnote` | footnote | 13 | medium | Subtitles, helper text |
| `footnoteBold` | footnote | 13 | bold | Node labels |
| `caption` | caption | 12 | semibold | Legends, small meta |
| `eyebrow` | caption | 12 | black, uppercase, +1.2 tracking | Section and card labels |
| `micro` | caption2 | 11 | heavy | Map region labels |
| `story` | title3 serif | 20 | regular | Concept card body |
| `storyLarge` | title2 serif | 22 | regular | True or false statement |
| `storySmall` | callout serif | 16 | regular | Lore, outro, go deeper |
| `stat` | title2 | 22 | heavy, tabular digits | Result tiles, stat cards |
| `statSmall` | headline | 16 | heavy, tabular digits | Header pills, combo |
| `statHero` | largeTitle | 44 | heavy, tabular digits | XP count-up |

Symbol sizes: `iconS` 15, `iconM` 20, `iconL` 26, `iconXL` 44, all bold and scaling with their text style.

Rules: write eyebrow strings in sentence case and let `.eyebrow()` uppercase them, so VoiceOver reads words, not letters. Numbers that change use `.contentTransition(.numericText())`.

## Spacing

4 point grid.

| Token | Points |
|---|---|
| `xxs` | 2 |
| `xs` | 4 |
| `s` | 8 |
| `m` | 12 |
| `l` | 16 |
| `xl` | 20 |
| `xxl` | 24 |
| `xxxl` | 32 |
| `huge` | 48 |

Page margin is `page` (16). Reading columns cap at `column` (560) for the path and lesson and `columnWide` (620) for the map and Field Book, centered on iPad and Mac. Card insets are `l` (16) for panels and `m` (12) for compact rows. Stacks of cards use `m` (12) between siblings and `xxl` (24) between sections.

## Corner radii

All rounded rectangles use the continuous (squircle) style.

| Token | Points | Use |
|---|---|---|
| `hair` | 4 | Activity grid cells |
| `chip` | 8 | Option number badges |
| `control` | 12 | Order chips, square icon badges |
| `card` | 16 | Buttons, option tiles, compact cards |
| `panel` | 20 | Panels, unit banners, bridge and checkpoint cards |
| `sheet` | 28 | Reward reveal cards |

## Strokes

`hairline` 1.5 for card borders, `regular` 2 for interactive borders (option tiles, selected states), `bold` 3 for the current node ring and emphasis.

## Depth and shadow

Know-It-All has two kinds of shadow, never mixed on one element.

**Ledge.** A hard, zero-blur shadow straight down in the element's deep color. It reads as a physical button. When pressed, the shadow goes to zero and the element drops by the same amount.

| Token | Points | Use |
|---|---|---|
| `Depth.tile` | 3 | Option tiles, order chips, true or false |
| `Depth.button` | 4 | Chunky buttons, unit banners |
| `Depth.node` | 6 | Path nodes, hook icon |

**Float.** `floatShadow()`: black at 12%, 12 blur, 6 down. Only for things that hover over content: Atlas speech bubbles on results, reward reveals, toasts.

## Motion

Durations in seconds and springs as `response / damping`.

| Token | Value | Use |
|---|---|---|
| `instant` | 0.08 | Blink, tick |
| `quick` | 0.18 | Color swaps, small fades |
| `standard` | 0.3 | Most state changes |
| `slow` | 0.6 | Map relight, fills |
| `reveal` | 0.9 | Reward card flip |
| `press` | spring 0.2 / 0.6 | Button and node press |
| `snappy` | spring 0.3 / 0.82 | Selection, toggles |
| `bouncy` | spring 0.45 / 0.62 | Badges, pops, Atlas reactions |
| `gentle` | spring 0.5 / 0.86 | Card and screen changes |
| `celebrate` | spring 0.6 / 0.55 | Reward reveals |
| `fade` | easeInOut 0.2 | The Reduce Motion substitute |
| `scroll` | easeInOut 0.5 | Programmatic scroll to the current node |
| `relight` | easeInOut 0.6 | Map tile color change |
| `spinLoop` | linear 24, repeating | Sunburst rays behind heroes and artifacts |
| `idleLoop` | easeInOut 1.6, autoreverse | Atlas bob |
| `breatheLoop` | easeInOut 2.2, autoreverse | Atlas breathing (2% vertical stretch) |
| `needleWobblePeriod` | 2.6 s, clock-driven | Compass needle sway, ±10 degrees (±7 at twice the speed when excited) |
| `needleSeekPeriod` | 3 s, clock-driven | Needle sweeps a full circle while Atlas is thinking |
| `zDriftPeriod` | 2.4 s, clock-driven | Sleepy Zs rise and fade, a third of a period apart |
| `pulseLoop` | easeInOut 0.9, autoreverse | Current node pulse |
| `travelLoop` | easeInOut 1.4, repeating | Traveler dot on the bridge route |
| `fogLoop` | easeInOut 9, autoreverse | Fog wisps drifting over unexplored map tiles |
| `sheenLoop` | easeInOut 3.2 after a 1.4 s pause, repeating | Light sweeping across owned artifacts on the shelf |

Choreography:

- **Path return:** after a lesson closes, the path scrolls to the node you just played (0.3 s), the node pops with `celebrate` plus a ring pulse and sparkle burst (0.85 s), then the path glides on to the new current node (1.9 s). Locked nodes shake once when tapped.
- **Lesson card change:** current card leaves to the leading edge, next enters from the trailing edge, `gentle`.
- **Answer feedback:** feedback bar rises from the bottom, `snappy`. Correct pops the checkmark with `bouncy`. Wrong shakes the chosen tile 3 times over 0.3 s.
- **Results:** see the Results section.
- **Map relight:** tiles fade from fog to color with `relight`, staggered 40 ms per tile within a region.

### Reduce Motion

When `accessibilityReduceMotion` is on:

- `withMotion`, `.motion(_:value:)` and `AnyTransition.motion` swap every movement for `fade`. Use them instead of the raw SwiftUI calls.
- Loops (`idleLoop`, `pulseLoop`, confetti, sparkle) never start.
- Count-ups jump to the final value. Reward rows still appear in order, as fades, so the sequence keeps its meaning.
- Shakes and bounces become a color change only.
- Programmatic scrolling jumps without animating.

## Haptics

iPhone only. macOS ignores these, which is fine. Every haptic comes from `Haptic` in Theme.swift.

| Event | Token | Feedback |
|---|---|---|
| Tap a path node, open a card, open a map region or an artifact | `tap` | impact, medium |
| Choose an option, place an order chip, select a match tile | `select` | selection |
| Correct answer, match pair found | `correct` | success |
| Wrong answer, match miss | `wrong` | error |
| Combo multiplier steps up (3, 6, 10) | `milestone` | impact, heavy |
| Each reward row lands, a map region relights | `reveal` | impact, light |
| XP count-up finishes | `tick` | increase |
| Artifact found, landmark charted, heavy day | `reward` | success |
| Leave-lesson and reset confirmations | `warning` | warning |

Never fire two haptics within 100 ms of each other. A reward row and an artifact reveal on the same beat use `reward` only.

## Components

| Component | Where | Notes |
|---|---|---|
| `ChunkyButtonStyle` | Primary actions | Presets `.gold`, `.teal`, `.coral`, `.sky`, `.quiet`. Uppercase `button` type, 44 pt minimum height, `Depth.button` ledge, disabled state uses `locked` fill |
| `QuietButtonStyle` | Secondary text actions ("Not now") | `subhead`, `inkSoft`, 44 pt hit area |
| `Panel` | Generic card | `surface`, `hairline` border, `panel` radius, `l` padding |
| `cardSurface()` | Any custom card | Same chrome with overridable radius, fill and border |
| `IconBadge` | Symbol on a colored disc or square | Hidden from VoiceOver; label the row instead |
| `PressableCardStyle` | A whole card that is one button (due skills, campaigns) | Regular border, `Depth.button` ledge, drops on press |
| `ShakeEffect` | Wrong answer, locked node | Animate `animatableData` by 1 for one shake |
| `SparkleBurst`, `RingPulse` | Node charted, rewards | Fire on a trigger counter; no-ops under Reduce Motion |
| `AtlasBubble` | Atlas plus speech | `callout` text on `surfaceRaised` |
| `.eyebrow()` | Section labels | `eyebrow` type in `inkSoft` or an accent text token |
| `.statusBarScrim()` | Every top-level scrolling tab (Path, Map, Field Book) | Page color behind the status bar fading out over `Space.m`, so scrolled cards never sit half-legible under the clock. iOS only |
| `AdaptiveStack` | Rows that should stack at large text | Horizontal until `stackFrom`, then a leading-aligned column that fills the width |

## Accessibility

- Minimum hit area 44 by 44 points (`Hit.min`) for everything tappable, including quiet buttons and icon-only buttons.
- Every control has a VoiceOver label in plain words. Icon-only buttons get an explicit label. Decorative symbols are hidden.
- Composite rows (reward rows, stat pills, nodes) combine into one element with a label, a value and, if tappable, a hint.
- **Dynamic Type.** Every screen and sheet lays out through `.accessibility2` and is capped there with `.typeCap()` (`DynamicTypeSize.appMax`), so the path, the hex map and the card layouts stay usable. That is well past the XXL requirement. All text uses `Typo`, which is built on text styles. Fixed sizes that hold text (option number badges, the feedback badge, campaign cards) use `@ScaledMetric`.
- **Stacking.** From `.accessibility1` (`DynamicTypeSize.stackFrom`), side-by-side layouts become vertical with `AdaptiveStack`. That covers the territory header, bridge card buttons, discovery buttons, result tiles, streak card and chest progress. The path's stat pills use `ViewThatFits`: one row, then pills over the rank, then fully stacked. The map legend wraps with `FlowLayout`, the Field Book stats drop to one column and the artifact shelf to two per plank.
- **Announcements.** When feedback appears, VoiceOver focus stays on the answer, so `Announce.say` speaks the result: the headline, any XP, and Atlas's line, or "Not quite", the explanation, and Atlas's line.
- **Composite regions.** Map tiles are hidden from VoiceOver. Each region is one element with a state value and an open action. The activity grid is one summary.
- **Reduce Motion audit.** Every `withAnimation`, `.animation`, loop and `TimelineView` in Views/ is either routed through `withMotion`, `.motion` or `Motion.pick`, or guarded by `accessibilityReduceMotion`.
- State never depends on color alone. Correct and wrong carry an icon and a word; map states carry a symbol.

## Copy

- No em dashes or en dashes anywhere a user can read, including accessibility labels. Use a period, a comma or a colon.
- Direct, warm, slightly teasing. Atlas talks like a friend who has been there, not like a brochure.
- Buttons are verbs: Start, Check, Continue, Relight it.
- Sentence case everywhere; uppercase only through `.eyebrow()` and the button style.

## Path

The path is the home screen, so it has to feel alive without being busy.

| Node state | Fill / ledge | Symbol | Extra |
|---|---|---|---|
| Locked | `locked` / `line` | lock, `inkSoft` | Label reads "???". Tap shakes it |
| Current | `teal` / `tealDeep` | lesson icon, `onTeal` | Pulsing ring, bobbing Start tag, Atlas perched beside it |
| Done | `gold` / `goldDeep` | checkmark, `onGold` | Star badge when the best run was flawless |
| Faded | `gold` 45% | arrow.clockwise, `onGold` | Gold ring around it shows how much is still remembered |
| Scouted | `sky` / `skyDeep` | lesson icon, `onSky` | Dashed sky ring |

- Nodes sit on a trail: solid gold into every charted node, dotted `line` beyond.
- Unit banners carry the unit number, a progress ring and three phases: upcoming (quiet), active (teal), complete (gold).
- Checkpoints are hexagonal gates, echoing Atlas. Open gates breathe with a sky glow; cleared gates turn gold and show their landmark.
- When the current node scrolls off screen, a round teal jump button appears bottom right and points toward it.

## Atlas

Atlas is drawn entirely in SwiftUI shapes in AtlasView.swift: no images, no assets. Every part is a fraction of `size` (the body width), so the character reads the same at 34 pt in the feedback bar and 92 pt on results. The frame is `size` wide and `1.3 × size` tall to fit the needle and the ground shadow.

**Anatomy, back to front:** arms (goldDeep capsules, behind the body), feet, antenna stalk and compass needle (teal north half, white south half, goldDeep pivot), the hex body (gold to goldDeep gradient, two faint chart lines, a 5% goldDeep outline, a gloss highlight), brows, eyes, cheeks, mouth. A ground shadow stays put while Atlas bobs above it.

| Mood | Eyes | Brows | Mouth | Arms | Needle |
|---|---|---|---|---|---|
| happy | Open, pupils low | Soft | Smile | Down and out | Sways |
| proud | Closed arcs (^ ^) | Raised | Wide smile | Low on the hips | Sways |
| thinking | Open, looking up and right | One raised | Small, off to one side | Right hand to chin | Sweeps a full circle |
| teasing | Right eye winks | Crooked | Smirk | Right hand half raised | Sways |
| excited | Big, extra shine | High | Open, coral tongue | Both up | Fast sway |
| sleepy | Drooping lids | Low | Small "o" | Hanging | Droops 40 degrees, Zs drift |

**Idle.** Bob (`idleLoop`), breathe (`breatheLoop`), needle sway, and a blink every 2.5 to 5 s at random, so a row of Atlases never blinks in sync. Mood changes animate with `bouncy`.

**Reactions** (`AtlasReaction`, passed as `reaction:` and played on appear or on change):

- **Cheer** (right answer): Atlas hops 16% of its size with a slight stretch (0.16 s), the needle spins a full turn (0.5 s), it lands with a springy squash at 0.3 s and settles with `bouncy`. It borrows the excited face for 0.9 s.
- **Wince** (wrong answer): a 7% squash with `snappy`, two quick head shakes over 0.4 s, squeezed > < eyes, gritted teeth, and the needle knocked 28 degrees. Then back to its mood after 0.9 s.

The feedback bar plays the reaction on Atlas's speech bubble, or on a small 34 pt Atlas beside the headline when there's no line.

**Why the needle and Zs run off a clock.** A repeating SwiftUI animation stops the moment anything else animates the same value. The needle's angle changes with every mood and every cheer, so its sway and sweep come from a `TimelineView` instead, and the reaction offsets and squash sit on their own modifiers so they never cancel the bob or the breathing.

**Reduce Motion.** No bob, breathing, sway, blink, hop or shake. The needle rests at its pose, the Zs sit still, and a reaction only crossfades the expression.

## Lesson

- **Hook.** The icon drops in with `celebrate`, the title rises 0.12 s later, Atlas speaks at 0.32 s. Checkpoints use the hexagonal gate in sky and list the three rules before "Open the case".
- **Cards.** New cards slide in from the trailing edge at 96% scale. Second chances rise from the bottom under a coral "Second chance" banner ("Fix it" in a checkpoint), so they read as coming back rather than next.
- **Answering.** The chosen tile springs into its state. Right answers get a teal check icon with a small sparkle burst; wrong answers shake the chosen tile and show a coral x. The correct option is always marked with an icon, never color alone.
- **Feedback bar.** Rises from the bottom over a 2 pt accent rule. Correct: teal check badge, a headline that heats with the combo (Correct, Nice streak, On fire, Unstoppable; Fixed it on a second chance) and a gold "+N XP" chip. Wrong: coral x badge, the explanation, Atlas, and where the question comes back.
- **Combo.** The flame heats from `inkSoft` to gold at 3 (1.5x) to coral at 6 (2x) and pulses at 10 (3x). When the multiplier steps up, the badge pops, a "1.5x XP" note floats under it, and `Haptic.milestone` fires 0.25 s after the correct-answer haptic. The progress bar turns gold while a combo is running.
- **Checkpoint.** The combo badge is replaced by three first-try pips (check, x, dashed circle). The checkpoint result shows the gate, the pips and either the landmark or "Close. Try a fresh case".

## Results

The dopamine screen. Every reward gets its own beat, its own motion and its own haptic.

1. **0 s, hero.** Sunburst rays fade in, confetti fires (`Haptic.reward`), Atlas (or the gold gate on a landmark clear) springs in with `celebrate`. Headline in `hero` type, `goldText`: "Landmark charted", "Heavy day", "Flawless" or "Region charted", in that priority.
2. **0.35 s, XP.** `statHero` number counts up over 0.8 s on an ease-out cubic, then the star bounces and `Haptic.tick` fires. Accuracy and best combo tiles sit under it.
3. **Beats, 0.38 s apart (0.55 s for big ones).** Streak, shield used, heavy day, shield, fragment, heavy-day preview, scouted, rank up, artifacts. Each rises in with `celebrate` and `Haptic.reveal`. Big beats (heavy day, rank up, artifact) fire confetti and `Haptic.reward` instead.
4. **Atlas** has the last word, then the Continue button appears.

| Beat | Treatment |
|---|---|
| Heavy day | Gold gradient card, three flames light 0.18 s apart |
| Shield | The shield rack; the new shield drops into its slot |
| Fragment | Three puzzle slots; the new piece spins and lands. On the third, "Chest opened" leads into the artifact |
| Heavy-day preview | Two lit flames and one outline, gold border |
| Rank up | Teal badge with a sparkle burst |
| Artifact | Spinning sunburst, gold medallion flips in over `reveal`, sparkle burst, then name and lore |

Tap anywhere to skip to the end. With VoiceOver on, the screen starts finished. With Reduce Motion on, the beats still arrive in order, as fades, with no confetti, rays, flips or count-up.

## Map

- **Tiles.** Each lesson owns four hex tiles in its unit's color. Charted tiles get brighter the more you remember (55% to 100% opacity by retention). Fading tiles are pale with a colored outline. The current region has a pulsing teal outline (`pulseLoop`). Scouted regions are a sky wash. Fog is `fog` with a little per-tile shade so it doesn't look flat, inset 4% so the charted land reads as raised.
- **Fog.** Soft wisps drift across the fog (`fogLoop`), masked to fog tiles only, so charted land stays crisp.
- **Relight.** The map remembers what it last showed. When you come back to it, or the model changes while it's on screen, each changed region relights in turn, 0.3 s apart after a 0.35 s pause. Inside a region the four tiles sweep to their new color 40 ms apart with `relight`. A region that brightened (fog to charted, faded to charted, up next) then gets a gold ring pulse, a sparkle burst and `Haptic.reveal`.
- **Labels.** Region names sit on a `surfaceRaised` chip with an `ink` title and a state icon (flag, binoculars, refresh, check), so text never depends on the tile color underneath. That replaced white text on light tiles, which failed contrast.
- **VoiceOver.** Tiles are hidden. Each region is one element: its name (or "Fogged region"), its state as the value, and an action that opens it.
- **Region sheet.** Opens at medium and can grow to large. It has a chunky memory bar that fills on appear (teal, or coral when fading) and the skills with a due-or-healthy icon, not just a colored dot.

## Field Book

- **Streak card.** The hero stat: a coral flame badge that flickers gently (`idleLoop`), the streak in `statHero` rolling up from zero, your longest streak, and the shield rack. Grey and still at zero.
- **Stats.** Total XP, regions charted, best combo and accuracy. Each number rolls up with a numeric content transition the first time it appears. Two columns, or one at accessibility text sizes.
- **Artifact shelf.** Four artifacts to a gold-wood plank (two at accessibility sizes), with fragment progress toward the next chest on top. Owned artifacts are gold medallions with a ledge; a band of light sweeps across each one every few seconds, staggered along the shelf. Undiscovered ones are fogged circles with a dashed outline and a question mark. Each tells you how it's earned.
- **Artifact sheet.** The medallion lands with `celebrate` over slowly turning rays, then the name, how it's earned, the date it was found, and its lore.
- **Activity grid.** One VoiceOver summary (active days, total XP, today) instead of 35 separate cells.
- **Reduce Motion.** No fog drift, ring pulses, sparkles, flicker, sheen or roll-up. Regions still change color, as a crossfade.

## Onboarding

Shown once, from the Path, the first time the app opens with no progress (`@AppStorage("onboarding.done")`). Anyone who already has XP or a charted lesson skips it automatically.

| Page | Illustration | Copy |
|---|---|---|
| Hello | Atlas (120 pt) cheers over turning rays | "Hi, I'm Atlas" |
| Lessons | Three nodes on a dotted trail: done, current (pulsing), locked | "A few minutes at a time" |
| Streak | Flame, shield and fragment badges drop in 0.15 s apart | "Keep the flame lit" |
| Map | A hex cluster relights tile by tile, Atlas teasing beside it | "The fog is waiting" |

Swipe or tap Next. Pages slide in the direction you're going, with a gold capsule page indicator and `Haptic.select` on each page. Skip closes it. The last button, "Start my first lesson", closes it and opens the first lesson 0.35 s later. Under Reduce Motion, pages crossfade and the illustrations hold still.

## App icon

Atlas's face (excited eyes, open smile, blush, compass needle) over a soft gold glow on the night chart. It's drawn by `KnowItAll/design/make_icon.py` from AtlasView's proportions, so the icon and the in-app character match. Re-run the script after any change to Atlas's look. macOS sizes sit on a rounded plate with margin and shadow.

## Sound

Eight short, original UI sounds, synthesized by `KnowItAll/design/make_sounds.py` (no samples, no licenses). They're stored as WAVs in `KnowItAll/Sounds`. Every sound pairs with a haptic and plays from the same trigger, through `.soundEffect(_:trigger:)` next to `.sensoryFeedback`.

| Sound | Plays on | Character |
|---|---|---|
| `tap` | Open a node, region or artifact | Soft pop, 90 ms |
| `select` | Choose an option, place a chip, locked node, onboarding page | Tiny tick, the quietest sound |
| `correct` | Right answer | C6 then G6, a bright rising fifth |
| `wrong` | Wrong answer, match miss | A3 falling to F3, low and soft-edged. "Not quite", never a buzzer |
| `combo` | Multiplier steps up | G major arpeggio, 55 ms apart |
| `reveal` | Reward row, region relight, node pop, match pair | High pluck with a glint |
| `coin` | XP count-up lands | Two-note coin, B5 then E6 |
| `reward` | Results hero, artifact, heavy day, rank up | C major arpeggio into a held chord with a pentatonic shimmer |

Rules:

- **Silent switch.** The audio session is `.ambient` with mix-with-others: the silent switch mutes the sounds, and the user's music keeps playing.
- **Levels.** Peaks are -5 to -13 dBFS before the per-sound mix volume, so the big sounds (reward, correct) sit above the small ones (select, tap).
- **No clicks.** Every note has a soft attack and its own fade-out.
- **Reduce Motion doesn't silence sound.** Sound follows the beats, not the confetti.
- **Toggle.** Sounds are on by default. Field Book > Settings > Sounds (`@AppStorage("sound.enabled")`), and turning it on plays a chime.

## Keyboard

On a Mac, or an iPad with a keyboard, the whole lesson works without the pointer:

| Key | Does |
|---|---|
| 1 to 9 | Pick that option (multiple choice) |
| T / F | True or False |
| Return | Check, Continue, Got it, Next (onboarding), Continue (results) |
| Escape | Close the lesson (asks first) |

Only one Return button is ever on screen: Check disappears once you've answered, and the feedback bar's Continue takes over.
