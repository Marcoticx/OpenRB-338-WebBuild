---
id: TASK-340
title: >-
  Decide: song-file bytes above their range in the 808, 909, mixer, 303
  resonance and pattern lookups
status: Done
assignee:
  - '@pingw33n'
created_date: '2026-11-30T12:30:00Z'
updated_date: '2026-11-30T12:41:00Z'
labels:
  - decision
  - engine
milestone: m-5
dependencies: []
references:
  - docs/original_bugs.md
  - task-335
  - task-071
  - task-339
priority: low
type: spike
ordinal: 309700
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Context: task-335 found (a probe rendering crafted songs, one byte at a time) that a .rbs whose pattern-mode chunk bytes are above their range makes orb panic in a table lookup. The original reads past its tables with no bound. Only the file's chunk bytes can do it: TRAK events are range-checked 0..127 at load and the panel sends 0..127. No corpus song and no song of the user's third-party collection has such a byte.

The sites (full list with addresses in task-335's notes):
- 303 resonance 128..255: FILT rows 8..15 (sub_10023800 0x10023892, the Vintage row); past FILT is run-time state.
- 808 bass/cymbal tone and decay, snare tone; 909 bass attack, the decays (DT), snare tune: small static tables in the file's .data (0x10034090..0x10034284) or DT (0x1014E64C, BSS). What follows each is mostly other tables of the file, so the read is deterministic at the preferred base.
- Mixer level, pan, send, master: PAN (0x10034550, read flat as level*128 + pan at 0x10012CA7) and T (0x10054550) — a pan byte reads the next row of PAN, a level byte past PAN reads T, then run-time state.
- The pattern byte 32..255 of the 303, 808 and 909: reads past the 32 patterns into the live block and the object, the area task-337 models for steps (task-339 A: zeros past the live block).

Already decided for some bytes: task-071 (a) keeps the clamp to 127 for the delay pan and the distortion amount/shape (OB-9, OB-10), and the PCF bytes are clamped too (OB-11). task-335 modeled the 303 pitch read (the pitch table, then FILT, then zeros; OB-28), and task-339 A reads zeros for memory orb cannot know.

Options:
A. Clamp each byte to its range (127; the pattern to 31) at the lookup, as task-071 (a) did. Small; differs from the original for every such byte.
B. Model the original's read where orb knows the memory (the file's static tables at the preferred base, PAN then T, FILT rows past 7 = zeros, the pattern number through task-337's object layout), zeros elsewhere, as task-335 and task-339 A. Exact where knowable; needs the bytes after each static table (from the DLL file, checked by static_tables_match_dll) and care for the BSS tables.
C. Reject such a file at load. The original loads it.

Recommendation: B for the pattern number (it comes with task-337's model at little cost) and A for the knob bytes, which keeps task-071's rule for every knob; B for the knobs only if exact renders of crafted files matter.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 The user picked an option, recorded with the date in the final summary
<!-- AC:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
Decided by the user on 2026-11-30: the recommendation. The pattern byte 32..255 of the 303, 808 and 909 is modeled as the original reads it (option B), together with task-337's model of the reads past the patterns (zeros past the live block, task-339 A). The knob bytes (the 303 resonance, the 808 and 909 tone, decay, attack and snare tables, the mixer's level, pan, send and master, and the tom tune index if the original reads past its table) are clamped to their range at the lookup (option A), as task-071 (a) did for the delay and distortion. The user's words: "340 accept recommendation".
<!-- SECTION:FINAL_SUMMARY:END -->
