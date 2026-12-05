---
id: TASK-338
title: 'Web: Options > Radio Mode keeps playing random songs from the collection'
status: Done
assignee:
  - '@agent-worker'
created_date: '2026-11-30T12:05:00Z'
updated_date: '2026-11-30T16:14:00Z'
labels:
  - ui
  - cli
  - docs
milestone: m-6
dependencies: []
references:
  - crates/orb-ui/src/collection.rs
  - crates/orb-ui/src/web.rs
  - crates/orb-cli/src/webindex.rs
  - docs/web.md
  - docs/ui_spec.md
priority: medium
type: feature
ordinal: 308700
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Why: the user asked for a radio mode on 2026-11-30: the web page keeps playing random songs from the collection, one after another.

The feature (the user's spec):
- Options > Radio Mode, a check item, with the tooltip "Keep playing random songs."
- Turning it on (unchecked to checked) opens a random song, exactly as File > Open Random from Collection does. If the current song has unsaved changes, the same save prompt comes first. If the user cancels the prompt, radio mode stays off.
- While radio mode is on: when the playing song reaches its loop end (loop start + length), the next random song loads and plays, and so on.
- The random choice is changed, for both radio mode and File > Open Random from Collection:
  - songs in pattern mode are skipped;
  - songs whose loop is off are skipped (the user's change, 2026-11-30);
  - songs shorter than 1 minute or longer than 16 minutes are skipped;
  - only songs whose mod is available are picked (Song::can_open in crates/orb-ui/src/collection.rs already requires that; keep it and test it).

Context:
- The random song is crates/orb-ui/src/collection.rs Index::random_song, called from crates/orb-ui/src/web.rs web_open_random (task-326). File > Open Random from Collection exists only on the web page (natively the key does nothing). Radio mode is web-only too: the native app has no collection. Its Options item does not show natively or in the plugin.
- The collection index (crates/orb-cli/src/webindex.rs, SONG_COLUMNS, VERSION 1) has no song mode, loop or length today. Add what the choice needs, computed by orb web-index from the loaded song (as orb info reports it after task-334): the mode, the loop on flag, loop start and end, and the tempo (already there). Bump VERSION if the format requires it; the Pages cache key already covers webindex.rs (task-322). The page must handle the new columns.
- The length of a song is the time its loop region (loop start to loop end) takes at its tempo. Songs with the loop off are never picked, so they need no length. Give the counts of eligible songs in docs/web.md.
- "Reaches loop end": detect the wrap the player does at the loop end, from the transport position the page already gets. Switch at that moment, with no audible stall beyond the song load. A song the user has edited while radio mode is on is not replaced unasked: at its end, radio mode shows a status message and keeps it (the song loops on), and the next pick happens only after the user saves or turns radio mode off and on. Record this choice; it is the supervisor's default, which the user can change at review.
- Stop turns radio mode off? No: Stop only stops; radio mode resumes picking when the next song ends after Play. Opening another song by hand keeps radio mode on.
- The page title and the address (?song=) follow each new song, as Open Random does.
- Remember the setting per browser (as the other Options items are kept on the web), or not at all if the other Options items are not kept. Follow what the page does today.

Testing:
- Unit-test the choice (pattern mode, the length bounds, the mod) natively, with an index built in the test.
- In Brave (via the extension), on a local serve of the page, use a song with a short loop to check the switch at the loop end. Label the check as Brave's. The user reviews the page before merge.
- Docs: docs/web.md (radio mode, the random choice), docs/ui_spec.md (the Options item).
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 Options > Radio Mode (web page only) with the tooltip "Keep playing random songs."; turning it on opens a random song as Open Random from Collection does, with the save prompt for a modified song (cancel leaves it off)
- [x] #2 orb web-index writes the columns the choice needs; the Pages build and the page read them; docs/web.md and docs/ui_spec.md describe radio mode and the choice; cargo test --workspace, clippy (native and wasm32) and nightly fmt pass
- [x] #3 With radio mode on, the song's loop end loads and plays the next random song; an edited song is kept, with a status message; checked in Brave (via the extension) with a short loop
- [x] #4 The random choice (radio mode and Open Random) skips pattern-mode songs, songs with the loop off, songs under 1 minute or over 16 minutes, and songs whose mod is not available; unit-tested, with the counts of eligible songs in the notes
<!-- AC:END -->

## Implementation Plan

<!-- SECTION:PLAN:BEGIN -->
1. orb web-index: VERSION 2, four columns before mod_variants (mode, loop_on, loop_start_bar, loop_bars) from SongFacts; test in tests/web_index.rs.
2. collection.rs: Song.play (PlayFacts), is_radio_ok (song mode, loop on, 60..=960 s loop at the tempo), random_song filters by it; unit tests with an index built in the test.
3. web.rs/menu.rs/app.rs: Options > Radio Mode (web only, tooltip), Radio state (not persisted), turn-on = Open Random + play, Cancel leaves it off, loop-end wrap detection per frame, modified song kept with a status message.
4. docs/web.md 8.1 and new 9.5, docs/ui_spec.md Options row.
5. Build the page with a real index of ~/rb-songs and ~/rb-mods, serve over HTTPS on the LAN, check in Brave (via the extension); stop for the user's review before finalizing.
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Branch: worktree-agent-a4a53ccb28f049699

Work done on branch worktree-agent-a4a53ccb28f049699, awaiting the user's review of the page before finalizing (not committed).

Index (orb web-index, VERSION 2): 4 columns before mod_variants: mode, loop_on, loop_start_bar, loop_bars. Run on ~/rb-songs (2dc2afd) and ~/rb-mods (9e138c9): 6493 songs, 394 mods, 12 s, index 1,134,603 bytes (478,219 gzip).

Counts of eligible songs (each song counted at the first filter it fails): 6493 total; 0 read errors; 31 pattern mode; 1254 loop off; 575 loop under 1 minute; 51 over 16 minutes; 101 whose mod is not in rb-mods; 4481 can be picked. Script: scratchpad radio/count.py.

Decisions taken as defaults (the user can change at review): radio mode is not remembered between loads (turn-on opens a song and plays, which a load must not do; ?song= links); turning on also starts playing; an edited song is kept with a status message and a pick happens at the first loop end after it is saved (or after Radio Mode is turned off and on); the wrap is detected as a fall of the transport position from the last bar before the loop end to the first bar after the loop start, while playing a looping song in song mode; the old song keeps looping while the next downloads.

Checked in Brave (via the extension), see docs/web.md 9.5.1: turn-on opens and plays a random song; switch at the loop end (HopeSpurtin, 61.7 s loop, to Dispashion, playing, address followed); edited song kept with the status message; Cancel at the prompt leaves it off; Open Random three times. A first build did not play after turn-on (Radio::seen not set at turn-on): fixed and re-checked.

Served: https://192.168.88.223:8363/ (python3 https_serve.py, dist/web, PID in scratchpad radio/serve.pid).

Review round 1 (2026-11-30): every open plays while radio mode is on; menu bar indicator "Radio Mode" plus skip button (modified song asks the save prompt first; a click on the label turns radio off).
Review round 2: the skip icon is painted (U+23ED is in none of egui's fonts); the indicator is placed from the bar's right edge, "Radio" form where the menus leave no room; radio=true in the address (a link with it turns radio mode on, with its song or a random pick; status "Radio Mode: tap anywhere to start" until the audio runs); radio mode is therefore kept by links, not by the settings.
Supervisor's Brave (via the extension, localhost) check of round 2: ?radio=true picked a random song and showed the tap hint; the painted icon renders; skip on a modified song showed the save prompt and Don't Save loaded and played the next song; the address kept radio=true. Bug found there: label "Radio" at 1259 points. Cause: MenuBar::ui sets the bar ui's min size to the available width, so ui.min_rect() is as wide as the bar and the menus' width came out as the bar's; fixed with ui.cursor() (test the_menus_end_at_the_cursor_not_at_the_min_rect runs a real egui menu bar). The page logs once the bar, menus, full and short widths in the console. Phone width not emulated (the window will not shrink); the user checks it.

User approved the build on desktop and phone ("good", 2026-11-30). The console log of the menu widths was removed at finalization.
<!-- SECTION:NOTES:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
Outcome: Options > Radio Mode on the web page, with the narrower random choice, built and checked in Brave (via the extension), and approved by the user on desktop and phone ("good", 2026-11-30).

What was built:
- orb web-index VERSION 2: columns mode, loop_on, loop_start_bar, loop_bars before mod_variants (crates/orb-cli/src/webindex.rs, test tests/web_index.rs).
- collection.rs: PlayFacts and is_radio_ok (song mode, loop on, loop 60 to 960 s at the tempo), Index::random_song filters by it and by Song::can_open, loop_wrapped, radio_param and with_radio.
- web.rs, menu.rs, app.rs: Options > Radio Mode (tooltip "Keep playing random songs."), turn-on with the save prompt (Cancel leaves it off), play after every open while on, the switch at the loop end, the edited-song rule, menu bar indicator with a painted skip icon ("Next song"; a modified song asks the save prompt), radio=true in the address.
- Docs: docs/web.md 8.1, 9.5, 9.5.1, 9.5.2; docs/ui_spec.md Options row.
- Eligible songs in the 2026-11-30 index (rb-songs 2dc2afd, rb-mods 9e138c9): 4481 of 6493 (31 pattern mode, 1254 loop off, 575 under 1 minute, 51 over 16 minutes, 101 mod not in the collection).

Decisions taken (user approved the build): radio mode is kept by links (radio=true), not by the settings; turn-on plays; an edited song is kept with a status message at its loop end; the skip button asks the save prompt for a modified song; a click on the label turns radio off.

Tests: cargo test --workspace, clippy (native and wasm32 orb-web) and nightly fmt pass; new tests random_skips_pattern_mode_loop_off_and_lengths, the_loop_wrap_is_a_fall_from_the_end_to_the_start, the_radio_parameter_is_read_and_written, the_radio_indicator_is_short_where_the_menus_leave_no_room, the_menus_end_at_the_cursor_not_at_the_min_rect, the_skip_icon_is_two_triangles_and_a_bar_inside_its_button, and the column checks of index_of_a_fixture. The width console log was removed at finalization.
<!-- SECTION:FINAL_SUMMARY:END -->
