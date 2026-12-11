# Mac mini build history, local 0.17 to 0.32

Copied unchanged from ~/Developer/KnowItAll-local-0.32/BUILD_NOTES.md when the mini switched to a clone of native-app. The running log is BUILD_NOTES.md. Everything below is the old text.

---

# Know-It-All build notes

## Dec 5, 2026: build 0.17 compiled on the Mac mini (Command Line Tools, no Xcode)

Source: Know-It-All_0.17.zip from Buck, unzipped here unchanged except for the two fixes below. The original zip is at ~/Developer/Know-It-All_0.17.zip.

### Result
- `./build-cli.sh` builds `build-cli/KnowItAll.app` (macOS 14+, arm64) with 0 errors and 0 warnings in about 10 seconds
- Launched once on the mini. Path, Map and Field Book all render. Grid and Utilities, Energy Markets and History all load from the bundled JSON. No crash, no app errors in the system log
- The app is signed ad hoc (`codesign -s -`), not with a team. It runs on this Mac only. Nothing in the project's signing settings was touched
- No lessons were started, so Buck's progress is still empty

### How to rebuild
`bash ~/Developer/KnowItAll/build-cli.sh`, then open `build-cli/KnowItAll.app`. Compiler output goes to `build-cli.log`.

The script compiles every .swift file under KnowItAll/ with swiftc (Swift 5 mode, `-parse-as-library`, target arm64-apple-macos14.0). It copies Content/*.json flat into Contents/Resources, builds AppIcon.icns from the mac_* PNGs with iconutil, writes Info.plist (com.buckbaker.knowitall, version 0.17 build 17) and signs ad hoc. The asset catalog isn't compiled because Command Line Tools have no actool. The only things in it are AppIcon, which the .icns covers, and AccentColor, which the code doesn't reference since it tints with Theme.teal.

### Toolchain issue (not a code bug)
This Mac's Command Line Tools ship two module maps that both define `SwiftBridging` (`usr/include/swift/module.modulemap` and `bridging.modulemap`). Every SwiftUI import then fails with "redefinition of module 'SwiftBridging'" and a misleading "SDK is not supported by the compiler" cascade (90 errors). `build-cli.sh` hides the duplicate for its own compile only, through a `-vfsoverlay` in `.build-cache/`. Jarvis's build uses the same fix. The Command Line Tools themselves were not edited. Xcode builds should not need this.

### Code changes (2 files, both compile fixes, behavior unchanged)

1. **Engine/LessonSession.swift, `init`**: error `variable 'self._queue' used before being initialized`. LessonSession is `@Observable`. The initializer wrote `roles` and `isCheckpoint` (tracked properties) before `queue` was set, which Swift 6.0.3 rejects. Fix: collect them in locals (`localRoles`, `checkpoint`) and assign both right after `self.queue`.
2. **Views/MapView.swift, `HexShape.path(in:)`**: error `ambiguous use of 'cos'`. `angle` was Double while `r` is CGFloat, so `cos`/`sin` matched both the CGFloat and Double overloads. Fix: compute `angle` as CGFloat. Same math.

Exact diffs:

```diff
--- KnowItAll/Engine/LessonSession.swift	2026-12-04 20:11:49.000000000 -0600
+++ KnowItAll/Engine/LessonSession.swift	2026-12-05 04:10:46.139901702 -0600
@@ -85,14 +85,18 @@
         self.onAnswer = onAnswer
         self.combo = startingCombo
         var cards: [Card]
+        // Build fix (CLT Swift 6.0.3): an @Observable class can't touch tracked properties before every
+        // stored property is set, so roles and the checkpoint flag are collected locally and assigned last.
+        var localRoles: [String: ReviewRole] = [:]
+        var checkpoint = false
         if let cp = checkpointCards {
             // KIA-023 checkpoint: authored order, three scored decisions, fix-until-correct.
             cards = cp
-            isCheckpoint = true
+            checkpoint = true
         } else if review && !reviewSlots.isEmpty {
             // KIA-022 objective review: three slots, due skills first. One key concept as a warm-up.
             cards = reviewSlots.map(\.card)
-            for s in reviewSlots { roles[s.id] = s.role }
+            for s in reviewSlots { localRoles[s.id] = s.role }
             if let concept = lesson.cards.filter({ $0.kind == .concept && !$0.isFieldNote }).randomElement() {
                 cards.insert(concept, at: 0)
             }
@@ -106,6 +110,8 @@
         }
         self.totalQuestions = cards.filter { $0.kind.isQuestion }.count
         self.queue = cards.map { PresentedCard(card: $0) }
+        self.roles = localRoles
+        self.isCheckpoint = checkpoint
     }
 
     var current: PresentedCard? { index < queue.count ? queue[index] : nil }
--- KnowItAll/Views/MapView.swift	2026-12-04 19:08:28.000000000 -0600
+++ KnowItAll/Views/MapView.swift	2026-12-05 04:10:46.571901727 -0600
@@ -167,7 +167,8 @@
         let c = CGPoint(x: rect.midX, y: rect.midY)
         let r = min(rect.width / sqrt(3.0), rect.height / 2)
         for i in 0..<6 {
-            let angle = Double.pi / 180 * (60 * Double(i) - 90)
+            // Build fix: CGFloat angle so cos/sin resolve to one overload (Double was ambiguous with CGFloat r)
+            let angle = CGFloat.pi / 180 * (60 * CGFloat(i) - 90)
             let pt = CGPoint(x: c.x + r * cos(angle), y: c.y + r * sin(angle))
             if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
         }
```

### Not done yet
- `xcodebuild` and the Personal Team signing: Xcode isn't installed. The App Store download is waiting on Buck's Apple ID confirmation (the sheet is open on the mini). Once Xcode is in, build KnowItAll.xcodeproj for "My Mac", set Team to Buck Baker (Personal Team), and compare with this CLI build
- The iPhone build and install need Xcode plus the phone plugged into the mini
- Files added by this session: build-cli.sh, build-cli.log, build-cli/, .build-cache/, BUILD_NOTES.md

## Dec 5, 2026: remote build runner (approved by Buck)
- LaunchAgent `local.buck.claude-runner` (~/Library/LaunchAgents) watches ~/Developer/.claude-runner
- Write the commands into `task.sh` there, then create a file named `request`. The agent deletes `request`, runs task.sh and writes output to `task.log`, ending with `exit=N`
- Builds and launches need no screen takeover while Buck is away. Verified: build-cli.sh ran through it with 0 errors
- To turn it off: `launchctl bootout gui/$(id -u) ~/Library/LaunchAgents/local.buck.claude-runner.plist` and delete the plist

## Dec 5, 2026: sprint integration (Claude, remote)
Every batch goes through `tools/import_batch.py <envelope.json>`. It enforces the KIA-028 sprint rules and writes nothing if any rule fails. After each import, build-cli.sh compiles the app and runs `content-check`.
- 0.18: KIA-028 Energy e21 to e25 (superseded by KIA-034 in 0.19)
- 0.19: KIA-034 Energy e21 to e25 with unit ids negative-wti and strategic-stocks, KIA-029 History h26 to h30
- 0.20: KIA-045 Grid checkpoints gc4 to gc7, KIA-035 Energy e26 to e30
- 0.21: KIA-047 Energy checkpoints ec4 to ec6, KIA-040 Grid g37 to g41
- 0.22: KIA-030 History h31 to h35, KIA-048 History checkpoints hc4 to hc7. 106 lessons, 20 checkpoints, 11 bridges
The source envelopes are in the session container. The Content files on the mini are the source of truth.
- 0.23: KIA-036 Energy e31 to e35, KIA-031 History h36 to h40

- 0.24: KIA-041 Grid g42 to g46 (units line-ratings, critical-loads), KIA-046 Grid checkpoints gc8 to gc10
- 0.25: KIA-037 Energy e36 to e40 (units server-halls, clean-power), KIA-032 History h41 to h45 (unit political-order)
- 0.26: KIA-042 Grid g47 to g51 (units feeder-relief, transformer-award), KIA-038 Energy e41 to e45 (unit supply-shock), KIA-033 History h46 to h50 (unit berlin-to-south-africa)
- 0.27: KIA-024 Field Book Discoveries territory (d11 to d14, d16, d26 to d28, 32 lessons); ContentLibrary and content-check now load discovery.json
- 0.28: KIA-043 Grid g52 to g56 (unit meter-acceptance), KIA-052 six fact-check fixes (g18, g20, e7, e17, h7)
- 0.29: KIA-039 Energy e46 to e50 (unit settle-the-block), KIA-054 History h51 to h55 (unit deciding-the-future), KIA-044 Grid g57 to g60 (unit pole-inspection)
- 0.30: KIA-024 discovery d05, d08, d09, d10 (units ordered by Buck picks via tools/order_discovery.py), KIA-055 Energy e51 to e55 (unit fuel-escalators), KIA-056 History h56 to h60 (unit records-new-century)
- 0.31: KIA-057 Grid g61 to g65 (unit cable-cost), KIA-058 Energy e56 to e60 (unit gas-transport-rights)
- 0.32: KIA-060 Grid g66 to g70 (unit cable-reels), KIA-059 History h61 to h65 (unit public-records-2006), KIA-061 Energy e61 to e65 (unit read-gas-storage)
