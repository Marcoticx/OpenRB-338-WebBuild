---
id: TASK-334
title: >-
  orb info: vintage and last event as the engine reads them, not the file's
  bytes
status: Done
assignee:
  - '@agent-worker'
created_date: '2026-11-30T10:00:00Z'
updated_date: '2026-11-30T10:24:00Z'
labels:
  - cli
milestone: m-5
dependencies: []
references:
  - crates/orb-cli/src/info.rs
  - crates/orb-engine/src/load.rs
  - docs/song_load.md
  - task-319
priority: high
type: bug
ordinal: 305700
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Why: task-319's format review (2026-11-30) found that `orb info`, and File > Info, which shares crates/orb-cli/src/info.rs, misreport two facts of RBS 4.x songs. They report the file's bytes, where the original's load reads something else. task-319's round-trip criterion compares orb info whole, so it depends on this task.

1. Vintage. `SongInfo::of_source` (info.rs, `vintage: s.glob.vintage != 0`) reads GLOB byte 482 for every version. But the exe sends 0 before RBS 4.2 (orb-engine load.rs, about line 262), so those songs play the ReBirth 2.0 sound. 19 RBS 4.1 songs in ~/rb-songs/songs hold 2 or 3 there and show "vintage" wrongly.
2. The last event. `last_event_tick` (info.rs) takes the largest file position * 24 over every track event. The exe drops some events:
   - positions of bar 1001 and later (position 32000 and up; sub_42FD60);
   - unnamed controllers and out-of-range values (sub_42FCE5, sub_42FD00).
   After a dropped event the exe does not advance the running position, so later positions differ from the file's (docs/song_load.md 5). 627 corpus events and 68 192 third-party events lie past bar 1000. The 1.x branch (`of_1x`) already uses the engine's track lists.

What to do: make of_source report both as the engine reads them. Take vintage and the events from `orb_engine::load` (convert and track_batches), as the 1.x branch does. Check the other fields for the same kind of difference against the load (for example the loop points and the tempo), and fix any you find, with evidence in the notes. Update docs (docs/song_load.md or the info section of docs/building.md) if they describe these fields.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 orb info shows vintage only where the engine plays the vintage sound: an RBS 4.1 song with GLOB byte 482 = 2 is not vintage (a test with a hand-made song)
- [x] #2 The last event comes from the events the engine accepts: an event past bar 1000, and the positions after a dropped event, are tested
- [x] #3 The other SongInfo fields are checked against the load, and the result is in the notes; cargo test --workspace and clippy pass
<!-- AC:END -->

## Implementation Plan

<!-- SECTION:PLAN:BEGIN -->
1. of_source reads vintage, tempo, loop, mode, shuffle and the events from orb_engine::load::convert (of_loaded), as of_1x does; fallback to file bytes on load error.
2. Tests with hand-made songs (vintage by version; events past bar 1000, after a dropped event, unnamed controller).
3. Check the other fields against load::globals; docs/song_load.md section 14.
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Branch: worktree-agent-ab5802ca327c9923e
Evidence: orb_engine::load::globals gives vintage 0 before 4.2 and passes tempo, loop_on, loop_start, loop_end, song_mode, shuffle unchanged from GLOB; track_batches drops invalid-tick (bar 1001+) events and control_range-less/out-of-range events. So only vintage and last event differed; the other SongInfo fields (tempo, loop points, mode, shuffle) equal the file bytes by construction (no change needed).
Change: info.rs of_source now converts the song (orb_engine::load::convert) and reads globals and tracks from it (of_loaded); of_file uses the Loaded song it already has; load failure falls back to file bytes with the 4.2 vintage rule. UI callers of of_source unchanged.
Tests: crates/orb-cli/tests/info.rs vintage_is_the_engines_not_the_files_byte (4.1 byte 2 and 3 -> rebirth2, 4.2 byte 1 -> vintage); last_event_is_the_one_the_engine_keeps (past bar 1000, positions after a dropped event = 110*24, only dropped -> none, pos 31999 -> bar 1000, unnamed controller and out-of-range value dropped).
Docs: docs/song_load.md section 14.

Survey (orb info --json over 5423 songs of ~/rb-songs/songs after the change): RBS 4.0 12 rebirth2; 4.1 1098 rebirth2 (none vintage); 4.2 3725 rebirth2 and 289 vintage; 1.x songs 299 vintage by their import.
Test run: cargo test --workspace passed except orb-ui menu the_last_event_row_is_the_engine_tracks_before_and_after_save, which asserted the file's bar 1001 through of_file; it now asserts the engine's bar 3 (menu.rs), 76 pass. clippy -D warnings and nightly fmt --check clean.

Review round 1 (send back), fixed in the amended commit:
1. File > Info per-frame load. Measured SongFacts::of_source (full load::convert) in a release-like test build, 200 runs averaged: Mutilated Species II (the largest shipped song, 13003 events) 103 us; Calm (3115 events) 27 us; the old file scan was 6.9 us and 1.8 us. Fix: new SongFacts::of_source_no_events (the file's facts, vintage by the 4.2 rule, no load, no event scan); orb-ui SongInfo::of uses it when the engine's tracks are given (the case with a player, which supplies the last event), and runs the load only without a player. So the per-frame cost with a player is the old header copy without the event scan. Cost after: no load per frame.
2. docs/song_load.md section 14 now says "by construction (load.rs 250-265)"; no collection comparison was claimed or run.
3. The fallback vintage rule now also requires major <= 4, as at_least_4_2.
4. of_loaded no longer builds the file's event scan: it overrides on of_source_no_events; of_file_bytes (the fallback) adds the scan.
Final run: cargo test --workspace, clippy -D warnings, nightly fmt --check (results below).
Final run after the fixes: cargo test --workspace no failure, clippy -D warnings and nightly fmt --check clean.
<!-- SECTION:NOTES:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
orb info and File > Info report an RBS 4.x song as the engine loads it: SongFacts::of_source now converts the song (orb_engine::load::convert) and reads the globals (vintage is 0 before RBS 4.2) and the kept events from it; of_file reuses the loaded song. Tempo, loop, mode and shuffle are passed through by the load unchanged, so they already equalled the file. Tests in crates/orb-cli/tests/info.rs; one orb-ui test updated; docs/song_load.md section 14. Branch worktree-agent-ab5802ca327c9923e, one commit. cargo test --workspace, clippy, fmt pass.
<!-- SECTION:FINAL_SUMMARY:END -->
