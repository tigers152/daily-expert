# Lesson ID map: old numbering to native-app

On Dec 10, 2026 the Mac mini's local build 0.32 was reconciled into `native-app` (PRs #18 and #19). GitHub's lesson IDs stayed. Local lessons that were not on `native-app` took the next free ID in their territory.

| Territory | Old | native-app | Rule |
|---|---|---|---|
| Energy | e1 to e20 | same | unchanged |
| Energy | e21 to e65 | e23 to e67 | old + 2 |
| Grid | g1 to g36 | same | unchanged |
| Grid | g37 to g70 | g39 to g72 | old + 2 |
| History | h1 to h65 | same | unchanged |
| Discovery | d05 to d28 (d12a style) | same | new territory, no clash |

Native-app's own e21, e22, g37 and g38 are different lessons from the old e21, e22, g37 and g38. Always say which numbering a note uses.

**Envelopes through KIA-342 use the old numbering. New envelopes should use native-app numbering.** Map old IDs with `tools/id-map.json` before importing: lesson IDs, question IDs (`e21.q1` to `e23.q1`), checkpoint `requires` lists and bridge ends. Objective IDs do not change.

**Next free IDs:** e68, g73, h66 (before anything imported after this file was written).

Machine-readable copy: `tools/id-map.json`.

## Energy
| Old | native-app |
|---|---|
| e21 | e23 |
| e22 | e24 |
| e23 | e25 |
| e24 | e26 |
| e25 | e27 |
| e26 | e28 |
| e27 | e29 |
| e28 | e30 |
| e29 | e31 |
| e30 | e32 |
| e31 | e33 |
| e32 | e34 |
| e33 | e35 |
| e34 | e36 |
| e35 | e37 |
| e36 | e38 |
| e37 | e39 |
| e38 | e40 |
| e39 | e41 |
| e40 | e42 |
| e41 | e43 |
| e42 | e44 |
| e43 | e45 |
| e44 | e46 |
| e45 | e47 |
| e46 | e48 |
| e47 | e49 |
| e48 | e50 |
| e49 | e51 |
| e50 | e52 |
| e51 | e53 |
| e52 | e54 |
| e53 | e55 |
| e54 | e56 |
| e55 | e57 |
| e56 | e58 |
| e57 | e59 |
| e58 | e60 |
| e59 | e61 |
| e60 | e62 |
| e61 | e63 |
| e62 | e64 |
| e63 | e65 |
| e64 | e66 |
| e65 | e67 |

## Grid
| Old | native-app |
|---|---|
| g37 | g39 |
| g38 | g40 |
| g39 | g41 |
| g40 | g42 |
| g41 | g43 |
| g42 | g44 |
| g43 | g45 |
| g44 | g46 |
| g45 | g47 |
| g46 | g48 |
| g47 | g49 |
| g48 | g50 |
| g49 | g51 |
| g50 | g52 |
| g51 | g53 |
| g52 | g54 |
| g53 | g55 |
| g54 | g56 |
| g55 | g57 |
| g56 | g58 |
| g57 | g59 |
| g58 | g60 |
| g59 | g61 |
| g60 | g62 |
| g61 | g63 |
| g62 | g64 |
| g63 | g65 |
| g64 | g66 |
| g65 | g67 |
| g66 | g68 |
| g67 | g69 |
| g68 | g70 |
| g69 | g71 |
| g70 | g72 |
