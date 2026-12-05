# Back at the Mac: handoff

What happened while nobody had a Mac, what's proven, and what still needs a real device.

## Merge order

#8, #9, #10 and #11 are merged. Still open:

| PR | What |
|---|---|
| #13 | Polish: icon dark and tinted variants, keyboard shortcuts, fixes from the first screenshot review, this file |
| #12 | Engine: content validator (other Claude; its own workflow, no overlap with #13) |

Either order works.

## Proven in the cloud (GitHub Actions, macOS 15, Xcode 16.4)

- The app **compiles for the iOS Simulator and for macOS** with zero errors and zero warnings.
- **Screenshots** of every main screen (light, dark, accessibility XXL text, iPad, Mac) are taken in a real simulator on every PR into `native-app`. They are embedded in the PR's build report comment and stored on the `ci-screenshots` branch under `pr-<number>/`.
- **Crash check:** every screenshot launch verifies the app is still running, and the comment lists any crash with the top of the crashing thread.

## Still needs a real device

Only these can't be checked in the cloud:

- [ ] **Sound.** Listen to all eight (Field Book > Settings > Sounds toggles them). If one grates, change the numbers in `design/make_sounds.py`, re-run it and rebuild.
- [ ] **Haptics.** Answer right, answer wrong, step up a combo (3 in a row), finish a lesson.
- [ ] **Feel of the motion.** Path return choreography, Atlas cheer and wince, results beats, map relight. Look for anything that feels slow or busy.
- [ ] **VoiceOver** on a real phone: answer a question and hear the result; swipe the map regions.
- [ ] **Silent switch** mutes sounds; music from another app keeps playing.
- [ ] **Signing.** Set the Development Team in Xcode (it's blank), then run on your phone.
- [ ] **Icon** on the home screen in light, dark and tinted modes.
- [ ] **Mac lesson sheet.** The CI snapshot of the lesson sheet draws its lower half blank (an offscreen-drawing limit, most likely). Open a lesson on the Mac and check the feedback bar shows.
- [ ] **Mac window opens.** On the CI runner the Mac app launched active but with no window (the debug snapshot works around it). Almost certainly the headless runner, but confirm a window appears when you run the Mac target, and after quitting with the window closed.

## Running the screenshot launches yourself

Debug builds accept launch arguments (Xcode: Product > Scheme > Edit Scheme > Run > Arguments):

| Argument | Opens |
|---|---|
| `-kiaSkipOnboarding` | Skips first-run onboarding |
| `-kiaScreen path` / `map` / `fieldbook` | That tab |
| `-kiaScreen lesson` | The next lesson |
| `-kiaScreen checkpoint` | The first checkpoint's intro |
| `-kiaScreen lesson -kiaAnswer right` (or `wrong`) | Answers the first question, to show the feedback bar |
| `-kiaScreen results` | Results with a sample heavy day (every reward) |
| `-kiaScreen onboarding` / `gallery` | Onboarding, or the design gallery |
| `-kiaScreen onboarding -kiaPage 2` | Onboarding on that page (0 based) |
| `-kiaSeed 6` | Finishes the first 6 lessons on an empty save (a returning player) |
| `-kiaSnapshot /path/shot.png` | macOS only: after 5 s, writes the app's own window to that PNG |

Release builds ignore all of them.

## Regenerating assets

- Icon (all sizes, plus dark and tinted): `python3 KnowItAll/design/make_icon.py` (needs Pillow)
- Sounds: `python3 KnowItAll/design/make_sounds.py` (needs numpy)

## Where things are

- `DESIGN.md`: the design system (tokens, motion, haptics, sound, keyboard, every screen's choreography).
- `KnowItAll/Views/DesignGallery.swift`: Xcode previews of Atlas, colors, type and buttons in light, dark and large text.
- `.github/workflows/build.yml`: the cloud build and screenshots.
