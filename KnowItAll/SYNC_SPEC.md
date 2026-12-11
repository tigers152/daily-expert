# Progress sync spec (phase 2)

Status: first release built (Dec 10, 2026). The merge, the mini's server and the app client are implemented as described below, except the event log (see Decisions). It describes how the Mac mini becomes the source of truth for `ProgressState` and how the phone and laptop stay in step with it.

## Goals

- One progress record per learner, owned by the mini
- Phone and laptop work offline and catch up later
- Two devices answering on the same day never lose each other's work
- No sync layer ever deletes progress

## Today

`ProgressState` is one Codable struct saved as `progress.json` in Application Support by `AppModel.save()`. Decoding is tolerant, so new fields default instead of wiping saved data. There is no version number on the file and no per-field timestamps.

## Wire format

One JSON document, the same shape the app already writes, wrapped in an envelope:

```json
{
  "schema": 1,
  "deviceId": "uuid",
  "savedAt": "2026-12-05T20:31:00Z",
  "state": { ...ProgressState... }
}
```

- `schema` bumps only on a breaking change. Adding a field is not breaking.
- `objectiveMigrationVersion` stays inside `state` and keeps its current job
- Dates are ISO 8601 UTC. Day keys stay `yyyy-MM-dd` in the learner's local calendar

## Transport

The mini runs a small HTTP service on the home network, reachable by Tailscale away from home.

- `GET /progress` returns the envelope the mini holds
- `POST /progress` takes a device envelope, merges it, and returns the merged envelope
- The client replaces its local state with the response

A device syncs on launch, after each completed lesson, and when the app returns to the foreground. A failed sync changes nothing locally and retries later.

## Merge rules

The merge is a pure function of two states and must be commutative, associative and idempotent. Run it on the mini, and run the same code in the app for tests.

| Field | Rule |
|---|---|
| `xp`, `answered`, `answeredCorrect`, `fragments` | Never sum two states. See "Counters" below |
| `xpByDay` | Per day key, take the larger value |
| `longestStreak`, `bestCombo` | Max |
| `lessons[id]` | Higher `completions` wins as the base. Take max `bestAccuracy`, max `halfLifeDays`, latest `lastReviewed` |
| `scouted`, `heavyDaysAwarded`, `seenBridges` | Union |
| `artifacts` | Union of ids, earliest date per id |
| `objectives[id]` | Higher `stage` wins. At equal stage, the later `lastEvidenceDay` wins and carries its `dueDay`, `repair` and evidence id |
| `checkpoints[id]` | Sum nothing. Max `attempts`, earliest `firstClearedAt`, max `bestFirstTry` |
| `territoryLastPlayed`, `questionLastShown` | Latest date per key |
| `acceptedTopics`, `dismissedTopics` | Union. A topic in both ends up dismissed |
| `receipts` | Union, newest 50 by arrival order |
| `lastGoalDay`, `lastGreetingDay`, `lastAnswerAt` | Latest |
| `streak`, `shields`, `nodesToday`, `todayKey`, `carriedCombo`, `scoutCredit`, `pendingBridge` | Derived or per-day. See "Derived fields" |

### Counters

`xp`, `answered`, `answeredCorrect` and `fragments` are totals, so a plain max drops work done on a second device and a plain sum double counts shared history.

Fix: stop treating them as stored truth. Phase 2 stores an append-only event log per device (lesson id, day, xp, answered, correct, receipt) and recomputes totals from the union of events. Until the log exists, use max and accept that two devices used offline on the same day can under-count. Say so in the release notes.

### Derived fields

`streak` and `shields` follow from `xpByDay`, the daily goal and shield rules in `AppModel`. After a merge, recompute them from the merged history instead of merging the numbers. `todayKey` and `nodesToday` are local to the device and reset by `rollDayIfNeeded()`. The mini does not store them.

## Receipts

`AppModel.complete(...)` takes a `receipt` string and returns the cached outcome when the same receipt arrives twice. That protects against a double tap inside one run. It is the right shape for sync idempotency too:

- Make receipts globally unique: `<deviceId>:<sessionUUID>`
- The mini rejects any event whose receipt it has already applied
- The 50-entry window is enough for dedupe only if devices sync often. With an event log, keep every receipt on the mini and trim only on the phone

## Conflicts that need a human answer

None are planned. Every rule above favors keeping more progress. If a rule ever needs to lose data, it should log the loss and keep the losing record under `conflicts` in the envelope instead of dropping it.

## Versioning and safety

- Mini keeps the last 30 daily snapshots of the merged state
- A client refuses a response with a higher `schema` than it knows and shows a plain update prompt
- A client never overwrites local state with a response that has lower `xp` and fewer `lessons` entries without keeping a backup copy first

## Decisions (Dec 10, 2026)

Buck asked Claude to decide without checking in, so these are defaults, easy to change later:

- **Away from home:** the server address in the app is any URL, so a Tailscale name works the same as `http://mini.local:8765`. Nothing is installed for it. Tailscale is optional and has not been set up.
- **Learners:** one learner. The envelope carries `learnerId` (default `default`) and the mini stores each learner in its own folder, so a second profile is a settings change later, not a format change.
- **Event log:** not in this release. Counters (`xp`, `answered`, `answeredCorrect`, `fragments`) use max, the spec's own fallback, so two devices used offline on the same day can under-count totals. Lessons, objectives, checkpoints, bridges and artifacts merge without loss. The event log is the next step.
- **Streak and shields:** taken from the device that reached the daily goal most recently, not recomputed from history, because shield spending is not stored. This keeps the merge a pure function. Recomputing arrives with the event log.
- **Auth:** the mini requires a shared token (header `X-KIA-Token`), created by `server.py init-token`. The app keeps it in the Keychain. The spec had no auth. Anyone on the home network could otherwise write progress.

## Built

- `Engine/ProgressMerge.swift`: `SyncEnvelope` and `ProgressMerge.merge`, a pure function. Rules follow the table above.
- `Engine/SyncClient.swift`: settings, Keychain token, one POST round trip. The app merges the reply into local state instead of replacing it, so a lesson finished mid-request is kept. A failed sync changes nothing. It runs at launch, on returning to the foreground and after each completed lesson.
- `Views/SyncSettingsView.swift`: the settings card in the Field Book. Sync stays off until an address is entered.
- `Tools/kia-merge`: the mini's merge step, built from the same `ProgressMerge` (`swift build -c release --product kia-merge -Xswiftc -enable-testing`).
- `tools/sync-server/server.py`: stdlib HTTP service. Token check, body limit, learner name check, atomic writes, daily snapshots (newest 30 kept).
- Receipts are now `<deviceId>:<uuid>`.

## Test plan

Engine tests, no simulator needed:

- Merge is commutative, associative and idempotent over randomized states
- Two devices complete different lessons offline, then merge: both appear, totals are right once the event log exists
- Replaying a receipt changes nothing
- A state decoded from an older file merges without loss
