# Importing ChatGPT envelopes

Each batch is one JSON envelope (lessons, checkpoints, bridges, supplemental reviews, fixes or voice lines), usually attached to its Notion hub page as `KIA-nnn.json`.

1. Get the file on disk. In the Notion hub, the envelope page has a file attachment named `KIA-nnn.json`. Download it into a scratch folder, not into the repo.
2. Dry run: `python3 tools/import_batch.py KIA-nnn.json --dry-run`. Nothing is written if any rule fails, and the reasons are listed.
3. Import: `python3 tools/import_batch.py KIA-nnn.json`.
4. Update the id baseline and validate: `node tools/validate-native.mjs --update-baseline`, then `node tools/validate-native.mjs` (0 errors).
5. Engine tests: `cd KnowItAll && swift test`.
6. About ten envelopes per branch and pull request. Merge when CI is green. Then comment the PR number on the Todoist card and move it to Done.

Numbering: envelopes through KIA-342 use the old lesson numbering and are mapped through `tools/id-map.json` automatically (Energy and Grid shift by 2 from e21 and g37, History unchanged). Later envelopes are already in native-app numbering. `--numbering old|native` overrides the guess from the KIA number.

The importer refuses an envelope that would put a lesson inside an earlier unit or below the highest existing id, because `tools/content-ids.baseline.json` fixes the order of existing lessons. Skip and list such an envelope instead of forcing it.

Tests: `python3 tools/test_import_batch.py`.
