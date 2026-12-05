# Progress sync spec (phase 2)

Status: proposal. Nothing here is implemented. It describes how the Mac mini becomes the source of truth for `ProgressState` and how the phone and laptop stay in step with it.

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

## Open questions for Buck

- Is Tailscale acceptable for away-from-home sync, or should the phone only sync at home?
- Is one learner enough, or does Christine or Brooks get a profile on the same mini?
- Can the event log replace the stored counters in the same release as sync?

## Test plan

Engine tests, no simulator needed:

- Merge is commutative, associative and idempotent over randomized states
- Two devices complete different lessons offline, then merge: both appear, totals are right once the event log exists
- Replaying a receipt changes nothing
- A state decoded from an older file merges without loss
