---
id: TASK-339
title: 'Decide: what a step past the 16th reads beyond the live parameter block'
status: Done
assignee:
  - '@pingw33n'
created_date: '2026-11-30T12:11:00Z'
updated_date: '2026-11-30T12:19:00Z'
labels:
  - decision
  - engine
milestone: m-5
dependencies: []
references:
  - docs/song_load.md
  - docs/original_bugs.md
priority: low
type: spike
ordinal: 308700
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Context: the original's 303, 808 and 909 step functions read a step past the 16th from the bytes after the pattern (docs/song_load.md 4.6 "The pattern length", docs/original_bugs.md OB-27; found in task-319). For a pattern p < 31 that is the next patterns' bytes, which orb holds. Past pattern 31 the step reads the device's live parameter block (303 +0xC7C, 808 +0x1890, 909 +0x1891: enabled, pending pattern, the knobs) and, for long lengths, further into the DLL's device object (up to about 1.4 KB past the 303's patterns and 2.9 KB past a drum's), whose content is not mapped: run-time state such as voice, envelope and filter fields, possibly floats and pointers that depend on the run. task-337 models the reads; it needs a rule for the bytes orb cannot know.

No corpus song and no song of the user's third-party collection plays such a pattern, so the choice changes no existing render.

Options:
A. Model the patterns and the live parameter block exactly (orb holds them), and read zeros past the live block; document the zeros as a deviation [G]. Small and deterministic; exact for every pattern and length whose steps stay within the 32 patterns and the live block (all patterns but the last few at moderate lengths; pattern 31 only a few steps past the 16th).
B. Map the DLL's device object field by field (IDA, then rbhost renders) and reproduce every byte orb models in its own state; zeros only where the field has no counterpart. Exact for more cases, a large reverse-engineering job for data no known song plays.
C. Keep orb's reads within its own patterns (zeros past the pattern, as today) and only fix the 303 to read zeros as a rest instead of a C. Least work, still differs from the original for every pattern before 31.

Recommendation: A. It matches the original wherever the bytes are known to orb, costs little, and leaves the unknowable run-time state as a documented deviation.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 The user picked an option, recorded with the date in the final summary
<!-- AC:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
Decided by the user on 2026-11-30: option A. task-337 models the patterns and the live parameter block exactly as the original reads them, reads zeros past the live block, and documents the zeros as a deviation [G]. The user's words: "accept 339 A".
<!-- SECTION:FINAL_SUMMARY:END -->
