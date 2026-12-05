---
id: TASK-335
title: 'Engine: a 303 tone above about 36 indexes past the pitch table'
status: Done
assignee:
  - '@agent-complex'
created_date: '2026-11-30T10:00:00Z'
updated_date: '2026-11-30T12:36:00Z'
labels:
  - engine
milestone: m-5
dependencies: []
references:
  - crates/orb-engine/src/tb303.rs
  - crates/orb-engine/src/tables/mod.rs
  - docs/original_bugs.md
  - task-319
priority: medium
type: bug
ordinal: 306700
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Why: task-319's format review (2026-11-30, read from the code, not run) found that a 303 step with a large tone can index past the pitch table. In crates/orb-engine/src/tb303.rs (about lines 443-496):
- the note-on computes semis = note + 12*up - 12*down (0x10023E61);
- the pitch is ((tune + semis) * 64 + 3072) * 16;
- the phase increment is PITCH[pitch >> 4], from a table of 6144 entries (tables/mod.rs:42).
Once tune + semis reaches about 48 (a tone of about 36 or more), the index passes the end. The original reads past its table; orb's indexing would panic. Inputs that could cause it:
- a crafted .rbs: the load copies the tone byte unchanged (sub_434309; load.rs:340);
- the clipboard: version 1 takes "note": 200. task-319 closes that path.
No song in the corpus or in ~/rb-songs has a tone above 12.

What to do:
- Reproduce it with a test: a song or engine call with tone 200, plus tune and up.
- Decide the behavior without a crash. Options: what the original reads past the table (the bytes after the table in ReBirth.dll, if they are known and fixed), or clamp the index, or clamp the tone at load. Prefer matching the original if that is deterministic and readable from the DLL. Otherwise clamp, and record it in docs/original_bugs.md with the addresses.
- Check the other tables indexed by song bytes for the same kind of overrun (the 808/909 step bytes, knob values above 127), and list them in the notes.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 A test plays a 303 step with tone 200 (with tune and up) without a panic, and the behavior is the chosen one
- [x] #2 The choice (the original's read past the table, or a clamp) is justified with addresses in the notes and recorded in docs/original_bugs.md
- [x] #3 Other byte-indexed tables are checked for the same kind of overrun, the result in the notes; the corpus golden test, cargo test --workspace and clippy pass
<!-- AC:END -->

## Implementation Plan

<!-- SECTION:PLAN:BEGIN -->
1. Disassembly (copy of ReBirth.dll.i64, read only): the note-on's tune read and the two glide loads; what lies after the pitch table and after the tune table.
2. Model the original where its memory is known:
   - the tune table read past its 32 entries: the 32 i16 after it, in the file (the 303 vtable at the preferred base);
   - the pitch load past 6144: FILT, which follows the pitch table and is built in every 303 ctor (orb holds it bit for bit);
   - past FILT, and for a wrapped (negative) index: 0.0, as task-339 A does for memory orb cannot know [G].
   One accessor Tables::tb303_inc for both glides.
3. Tests: a song with tone 200, up and tune (rbs::Song::empty, the 303 playing it) exports without a panic; unit tests of the accessor (pitch, FILT, past FILT, wrapped) and of the tune table past 32; the 32 extra i16 checked against the DLL bytes (ORB_CD_ISO).
4. Survey every byte-indexed table lookup in orb-engine with bytes 128..255 (a probe test rendering crafted songs), list each with its address and what the original reads; the panics outside the 303 pitch path go to a follow-up task.
5. Docs: original_bugs.md (new entry), initial_investigation.md 6.1, midi.md if needed.
6. Corpus golden, cargo test --workspace, clippy, nightly fmt.
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Branch: worktree-agent-a45f9d5c2a2e55fa2 (worktree .claude/worktrees/agent-a45f9d5c2a2e55fa2), based on local main 3ae4fac.

Evidence (a read-only copy of ReBirth.dll.i64 opened headless through idalib; closed with save=false):
- Note-on 0x10023CD4: 0x10023E88 `mov dl,[ebx+0C7Eh]` (Tune), 0x10023E90 `sar edx,2`, 0x10023EA1 `movsx edx, word_10033F90[edx*2]`: a Tune byte gives index 0..63 into a 32-entry table, no cmp. Semitones `(i16)(note + 12*up - 12*down)` at 0x10023E65..0x10023E9E, target `((tune << 6) + (semis << 6) + 0xC00) << 4` at 0x10023EA9..0x10023EBF, stored to +0xCB0.
- Glides: Vintage (sub_10023F10) 0x10023F9F..0x10023FC8 `(11*p + target)/12` (`div esi`, unsigned), 0x10024014 `shr eax,4`, 0x10024037 `mov eax, flt_10125364[eax*4]`; 2.0 (sub_100248C4) 0x100248EB..0x10024936, 0x10024983 `shr eax,4`, 0x1002499E the same load. No bound; the f32 is moved as raw bits.
- Memory after the pitch table: 0x10125364 + 4*6144 = 0x1012B364 = FILT (f32[8][1024][4], docs/initial_investigation.md table of section 10 item 4; built by sub_100234A0 in every 303 ctor, so before any note). FILT ends at 0x1014B364; past it run-time state (T808 at 0x1014CBD8 etc., unmapped content in between).
- Memory after the tune table: the file's .data (below 0x10034400, so the bytes are in the file) at 0x10033FD0..0x1003400F: dwords 0x10034070 0x10023470 0x100253A0 0x100255E0 0x100255B0 0x100106C0 0x10026CC0 0x10025630 0x10026C40 0x10025650 0x10026B60 0x100256E0 0x10026180 0x100261F0 0x10026700 0x10023F10 (the 303's vtable [G]: it holds sub_100253A0, the step, sub_10026180, slot 11, and sub_10023F10, the Vintage process). As i16 the smallest is 0x06C0 = 1728 semitones, so Tune 128..255 puts every file step past FILT (index >= (1728 - 12)*64 + 3072 = 112896).
- A file's up and down are bits (rbs parse `fl >> 2 & 1`, `fl >> 3 & 1`), so a file step's semitones are -12..267; the tone byte is copied unchanged.

Reproduced before the fix with a probe song (rbs::Song::empty, 303 steps note 200 + up, Tune 0): panic "index out of bounds: the len is 6144 but the index is 15872" at tb303.rs glide. After: no panic.

Choice: model the original where orb knows the memory, as the task prefers. Pitch index 0..6143 the table, 6144..38911 FILT read flat (deterministic: orb's FILT is bit-identical to the DLL dump, tables::tests::tb303_filter_matches_dump), 38912 and up (past FILT, and a wrapped index from a pitch below 0, about 1 GB past the table, likely a fault) 0.0, the rule task-339 A set for memory orb cannot know; not a clamp, because the original does not clamp and the FILT part is exact. The tune table carries the 32 i16 after it (the file's bytes at the preferred base [G: not rebased]). Code: Tables::tb303_inc (tables/mod.rs), Tb303::glide, TUNE_TABLE [i16; 64] (tb303.rs). The extra i16 are checked against the CD's DLL by tables::tests::static_tables_match_dll (new row "tb303::TUNE_TABLE"; ORB_CD_ISO is not set on this machine, so it skipped here; the bytes were read from the IDB, whose .data below 0x10034400 is the file's).

Failed hypothesis: that a Tune byte above 127 could land inside FILT; it cannot for a file step (all 32 extra entries are at least 1728 semitones), only for a crafted Down byte through the engine API.

Byte-indexed tables, checked for the same overrun (criterion 3). Method: a throwaway probe test (crates/orb-engine/tests/probe_tmp.rs, not committed) built rbs::Song::empty() with every device playing (303 steps, drum steps all 1, effects enabled, mixer level 100), set ONE song byte to 128 (also 160, 200, 255 in a first pass) per render, and caught panics with catch_unwind, printing the location. Only the pattern-mode chunk bytes of a .rbs can carry 128..255: TRAK events are range-checked 0..127 by the exe's load (control_range), the 303 up/down/slide/accent/rest are bits (rbs parse fl >> n & 1), and the panel sends 0..127. A render stops at its first panic, so a site behind another may hide; the list adds those found by reading the code.

orb panics (a crafted file's byte, one at a time):
- 303 PATTERN (param 1) 32..255: tb303.rs pattern() slice; the original reads past the 32 patterns into the live block and the object (task-337/task-339's area; task-337 covers lengths and steps, not the pattern number).
- 303 RESONANCE 128..255: tb303.rs interpolate (2.0; FILT row l and l+1 up to 15) and process_vintage (FILT[reso >> 4]). Original: sub_10023800 0x10023892..0x100238A0 `fld/fsub flt_1012B364[ebx*8]`, `[ecx*8]` with rows from a `fistp`, no bound [C, read]; rows 8..15 are past FILT (0x1014B364..), run-time state.
- 808 PATTERN 32..255: tr808.rs pattern().
- 808 bass tone, cymbal tone (params 4, 24): tr808.rs TR808_TONE[tone >> 4] (8 entries, 0x100340E4 in the file's .data; TR808_DECAY follows at 0x10034104).
- 808 bass decay, cymbal decay (5, 25): TR808_DECAY[decay >> 3] (16 entries, 0x10034104; file .data follows).
- 808 snare tone (7): TR808_SD_SAMPLE[(tone*5) >> 7] (5 entries, 0x10034090; TR808_SD_NOISE_SEQ follows at 0x1003409C).
- 909 PATTERN 32..255: tr909.rs pattern().
- 909 bass attack (5): TR909_BD_ATTACK[(attack << 3) >> 7] (8 entries, 0x10034264; orb comment 0x1002DBBC).
- 909 decays (6 bass, 13 low tom, 19 hi tom, 23 closed hat, 24 open hat; 16 mid tom is masked by OB-1, the loader copies byte 13 into it): tr909.rs dt() DT[(d << 4) >> 7] (16 entries, DT 0x1014E64C, BSS).
- 909 snare tune (8): TR909_SD_SAMPLE[(tune*5) >> 7] (5 entries, 0x10034210; TR909_SD_NOISE_SEQ follows).
- Mixer level, pan: frame/mod.rs PAN[lev][pan]. Original 0x10012C9A `shl eax,7`, 0x10012C9D `add edx,eax`, 0x10012CA7 `fadd dword_10034550[edx*8]` (flat level*128 + pan, no bound) [C, read]: pan 128..255 reads the next level's row, level 128..255 reads past PAN (0x10034550..0x10054550) into T (0x10054550) and beyond.
- Mixer send: T[send] (0x10012CD4 `fmul flt_10054550[eax*4]`, no bound [C, read]); T[level] at 0x10012CCD likewise.
- Mixer master: T[master] (orb comment 0x100130D7, not re-read).
The drum addresses above are orb's comments and the static-table addresses checked by tables::tests::static_tables_match_dll; their instructions were not re-read in this task.

No panic in orb: the delay pan, distortion amount and shape, PCF decay and resonance (clamped: OB-9, OB-10, OB-11, task-071 (a)); the compressor; mixer comp_id, pcf_id, dist, enabled; the global shuffle; drum step bytes (each a flag tested for != 0); the 303 note (now, this task) and Tune (now, this task). The 808 and 909 tom tune index `tom_step[tune & 127]` (tr808.rs, tr909.rs) masks the byte, which the original's tables may not do (not checked here).

Follow-ups: task-340 (Decide: model or clamp) and task-341 (the fix), created by this task.

Results: cargo test -p orb-engine --test corpus_golden: 4 passed (every corpus entry EQUAL). cargo test --workspace: 128 test binaries ok, 1269 passed, 6 ignored, 0 failed. cargo clippy --all-targets -- -D warnings: clean. cargo +nightly fmt --all --check: clean. New: tb303::tests::pitch_past_the_table, tests/tb303_tone_overrun.rs.
<!-- SECTION:NOTES:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
A 303 step whose tone (with Tune and Up) indexes past the 6144-entry pitch table no longer panics: orb reads on as the original does. Both glide loads (0x10024037, 0x1002499E, `flt_10125364[(p >> 4)*4]`, no bound) read FILT next (0x1012B364, right after the table, built in every 303 ctor), which orb holds bit for bit; past FILT and for a wrapped index orb reads 0.0 (memory it cannot know, the task-339 A rule) [G]. A Tune byte of 128..255 reads the 32 i16 after the tune table (0x10033FD0.., the 303's vtable in the file at the preferred base). Code: Tables::tb303_inc (crates/orb-engine/src/tables/mod.rs), Tb303::glide and TUNE_TABLE (crates/orb-engine/src/tb303.rs). Docs: docs/original_bugs.md OB-28, docs/initial_investigation.md 6.1.

The other byte-indexed tables were surveyed with a probe of crafted songs (list with addresses in the notes): the 303 resonance, the 808 and 909 tone/decay/attack/snare tables, the mixer's PAN and T, and the pattern number of all three devices also panic for a file byte above its range. They go to task-340 (Decide: clamp or model, recommendation in it) and task-341 (the fix, depends on task-340).

Tests: new unit test tb303::tests::pitch_past_the_table, new integration test crates/orb-engine/tests/tb303_tone_overrun.rs (tone 200 with Up at Tune 0, 64, 127, 128, 255, both sound models), a new row in tables::tests::static_tables_match_dll (skips without ORB_CD_ISO, unset here). Corpus golden 4 passed (diag, app, shipped all EQUAL: no corpus song reaches the change); cargo test --workspace 1269 passed, 6 ignored, 0 failed; clippy --all-targets -D warnings clean; nightly fmt clean.

Branch worktree-agent-a45f9d5c2a2e55fa2, one commit (engine: read the 303 pitch and tune tables past their ends as the DLL does).
<!-- SECTION:FINAL_SUMMARY:END -->
