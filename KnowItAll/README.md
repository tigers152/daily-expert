# Know-It-All, build 0.17

Three territories, 81 lessons, 9 checkpoints. Build 0.17 adds History h21 to h25 (KIA-027): Baghdad, the Belitung wreck and Song paper money finish Unit 7, and Unit 8, Passes, pilgrims and port cities, opens with the Yuan travel pass and Mansa Musa on the Catalan Atlas. Cargo gains its third stop and Rulers is complete. A third bridge runs from h22 to Energy e12. Build 0.16 gives Atlas checkpoint commentary: a cleared line on the first clear and practice clears, and 12 new retry lines when a case isn't cleared yet. Build 0.15 adds History checkpoints after Units 1 to 3 (KIA-026): The labels fell off, Pieces of a Bronze Age crossing, Who gets to speak?, with landmarks The first gallery, The cargo hall and The listening room. Every territory now has a checkpoint after each of its first three units. Build 0.14 adds bridges across the map: finish a lesson that connects to another territory and Atlas leaves a card on the path pointing at it, shown once and only while the target is unplayed. The first two run from History h12 (Qin weights) and h16 (the Muziris loan) to Energy e3 (the barrel count on the invoice). New bridges go in Content/bridges.json. Build 0.13 adds Energy checkpoints after Units 1 to 3 (KIA-025): Sign for the right barrels, Find the missing gas, Book the send-out, with landmarks at the Beaumont refinery gate, the Barnett gathering line and the Sabine Pass loading berth. Build 0.12 adds a due-skills card under each territory header: one tap starts a three-question review across every due skill in that territory, due ones first. Checkpoints and these reviews no longer create lesson records, so the map's region count only counts real lessons. Build 0.11 adds Grid checkpoints (KIA-023) after Units 1 to 3: three scored decisions in a story case, cleared with two right on the first try plus fixing every miss. Misses come straight back, retries are free and swap in a fresh case, and the first clear charts a landmark (The lit block, The outage board, The hearing room) and counts as that day's lesson. Checkpoint answers never change skill mastery. Build 0.10 adds objective-level mastery (KIA-022): 133 skills, each with its own stage (Seen, Recalled, Steady, Surveyed) and due date, 283 backfilled question IDs, 15 new review variants, three-question reviews that put due skills first, and a skills list on every map region. Build 0.9 adds History h16 to h20 (Muziris, Milan, Aksum, Hagia Sophia, Palenque). Build 0.8 adds History h11 to h15 and the fifth campaign, One day in an ordinary life. Build 0.7 adds Energy e16 to e20 (Unit 6 marine fuel specifications, Unit 7 benchmarks). Build 0.6 adds Energy e11 to e15 (Valdez inventory and Unit 5, Inside a refinery). Build 0.5 adds Grid g27 to g36 (Units 8 to 11: rooftop solar, demand response, meter evidence, lead times) with question and objective IDs. Build 0.4 adds 35 lessons from ChatGPT (Grid g12 to g26, Energy Markets e1 to e10, History h1 to h10), four History story campaigns, Atlas's full voice bible (324 lines across 27 situations), the KIA-005 heavy-day slice (shield, fragment and scout on the third lesson, fragment chests), a blended path that rotates territories, and Atlas's discovery topics in the Field Book.

## What's in this build

- Duolingo-style winding path with daily goal (1 lesson), streaks, streak shields, XP and combo multipliers up to 3x
- Five question formats that rotate: multiple choice, true or false, match pairs, put in order, plus story cards with optional "Go deeper" and a source link
- Missed questions come back at the end of the lesson as a second chance
- Heavy-day rewards at 3 lessons: a shield, Atlas scouts a locked region open early, and an artifact
- Fog-of-war hex map. Regions light up as you learn, fade on a spaced-repetition clock, and relight with a quick review
- Ranks per territory from Recruit to Expert, based on what you've charted and still remember
- Field Book tab: stats, 5-week activity grid, 12 collectible artifacts with lore
- Atlas runs commentary on every answer, mixing explanations, story hooks and teasing
- One codebase runs on iPhone and Mac, with haptics on iPhone and light and dark mode

## Put it on the Mac mini

1. Install Xcode from the Mac App Store if it isn't there (version 16 or newer)
2. Unzip this folder somewhere like ~/Developer/KnowItAll
3. Double-click KnowItAll.xcodeproj
4. Xcode > Settings > Accounts > add your Apple ID
5. Click the KnowItAll target > Signing & Capabilities > Team: pick "Buck Baker (Personal Team)". If Xcode complains about the bundle ID, change it to anything unique, like com.tigers152.knowitall
6. Mac app: pick "My Mac" as the run destination and press Cmd+R

If the project won't open, run `brew install xcodegen && xcodegen` in this folder and open the project it generates.

## Put it on your iPhone (free Apple ID)

1. Plug the iPhone into the mini once and tap Trust
2. On the iPhone: Settings > Privacy & Security > Developer Mode > on, then restart
3. In Xcode, pick your iPhone as the run destination and press Cmd+R
4. First launch only: Settings > General > VPN & Device Management > trust your Apple ID
5. Free installs expire after 7 days. Re-running from Xcode renews it, and your progress stays. Phase 2 automates this from the mini on a weekly schedule

## Not in this build yet (phase 2)

- Progress sync with the Mac mini as source of truth
- Nightly card generation and fact-checking with your Max plan API credits
- Energy Markets and History territories
- Home screen widget, Live Activity, smart nudges, audio mode
- Final Atlas art (pick A, B or C)
- Atlas reading your personal Notion for topic signals

## Hand-off to ChatGPT

See CHATGPT_REVIEW.md for a ready-to-paste fact-check and question-variant prompt. Lesson content lives in KnowItAll/Content/grid.json.
