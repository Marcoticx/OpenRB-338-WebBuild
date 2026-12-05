---
id: TASK-296
title: Split orb play into its own orb-play binary, so orb needs no audio output
status: Done
assignee:
  - '@agent-worker'
created_date: '2026-11-24T18:02:00Z'
updated_date: '2026-11-30T14:21:00Z'
labels:
  - cli
  - player
  - tools
  - docs
dependencies: []
references:
  - crates/orb-cli/src/main.rs
  - crates/orb-cli/Cargo.toml
  - scripts/build.sh
  - scripts/package.sh
  - docs/building.md
  - README.md
priority: low
type: enhancement
ordinal: 269700
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
**Why:** the user asked for this on 2026-11-24; it is unscheduled. Today the `orb` CLI (crate orb-cli) depends on orb-player for `orb play` (crates/orb-cli/src/main.rs around line 571, `orb_player::output::start`), so it links cpal and the platform's audio libraries. On Linux that means libasound. `orb render`, `compare`, `info` and `mod` need none of that: they should build and run on a machine with no audio output device or audio libraries, such as a server, a container or CI.

**What changes:**
- **A new binary `orb-play`**, in a new crate crates/orb-play, plays a song in the real-time player as `orb play` does today. It keeps the same arguments (the song, `--mod-dir` / `ORB_MOD_DIR`), the same start and exit lines, the same exit codes, and the default output with 2048 frames (task-191 left `orb play` unchanged). The shared argument and mod handling it needs comes from orb-cli as a library, or moves to wherever avoids duplication; orb-cli's lib must not pull in orb-player.
- **orb-cli no longer depends on orb-player or cpal**, directly or through another crate. Check with `cargo tree -p orb-cli -i cpal`, which must find nothing.
- **`orb play` stays as a subcommand and launches `orb-play`** (the user's change, 2026-11-30, replacing the earlier "print a message" plan). `orb play ARGS...` runs the `orb-play` executable from the same folder as the running `orb` (std::env::current_exe, symlinks resolved; `orb-play.exe` on Windows). It passes every argument through unchanged, with stdin, stdout and stderr inherited, and exits with orb-play's exit code. If orb-play is not there, orb prints an error naming the path it looked for (e.g. "orb play needs orb-play next to orb: /path/to/orb-play not found") and exits with a documented non-zero code. There is no PATH lookup, so a stray orb-play of another version is never run. `orb play --help` says it runs orb-play. Ctrl+C stops both: the child gets the signal from the terminal, and orb waits for it.
- **Packaging:** scripts/build.sh and scripts/package.sh build and ship `orb-play` next to `orb` on all six targets (orb-play.exe on Windows). Update the macOS app or DMG layout if it carries `orb`, the README.txt run lines and the release workflow if it names the binaries. docs/building.md gets the binary table and the Linux build-dependency note (orb builds without ALSA dev headers; orb-play and the app need them).
- **Docs:** every `orb play` mention in README.md, docs/building.md, docs/ui_spec.md, docs/plugin.md, docs/rbm.md and docs/midi.md (and the site if it mentions it) becomes `orb-play`. AGENTS.md's run line too, if it names `orb play`.
- **CI and the workflows** (the user's addition, 2026-11-30): install the audio libraries only where something that links cpal is built. Today libasound2-dev is installed in ci.yml (the test and clippy jobs and the plugin job), release.yml (the Linux package build, and the ui-art step, whose comment says "ui-art links the workspace's cpal") and pages.yml (the Install ALSA step, for `orb web-index`). After the split:
  - pages.yml builds only orb-cli, so it must not install ALSA;
  - a job that builds the whole workspace still needs it (orb-play, orb-ui, orb-plugin);
  - check each other job with `cargo tree -i cpal` for the packages it builds, and drop the install where nothing needs it; for ui-art, build it with `-p` so that the workspace's cpal is not linked if ui-art does not need it.
  Add a CI job (Linux, no libasound2-dev installed) that builds and tests orb-cli alone and runs `orb render` on a test song. That proves criterion 2.
- **Tests:** existing `orb play` tests move to orb-play. Tests cover `orb play` running orb-play from orb's folder with the arguments passed and the exit code returned (a stub orb-play in a temp folder next to a copied orb, or an injectable path), and the error and exit code when orb-play is missing.

**Not a compatibility concern:** `orb play` shipped in releases, which is why it is kept as a message rather than removed.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 A new orb-play binary plays a song exactly as orb play did (arguments, lines, exit codes, default output, 2048 frames)
- [x] #2 orb-cli has no orb-player or cpal dependency (cargo tree -p orb-cli -i cpal finds nothing); orb render works on a Linux box without ALSA libraries (checked in a container or CI job without libasound)
- [x] #3 The packages of all six targets ship orb-play next to orb; README.txt, README.md and the docs name orb-play
- [x] #4 cargo test --workspace, clippy -D warnings (macOS and Windows) and nightly fmt --check pass
- [x] #5 orb play runs orb-play from orb's own folder, passing the arguments and returning its exit code; without orb-play it prints the path it looked for and exits with a documented non-zero code; tests cover both
- [x] #6 No workflow installs libasound2-dev for a job that builds nothing linking cpal (pages.yml has no ALSA step); a Linux CI job without libasound2-dev builds and tests orb-cli and runs orb render
<!-- AC:END -->

## Implementation Plan

<!-- SECTION:PLAN:BEGIN -->
1. New crate crates/orb-play (bin orb-play): the play function moved verbatim from orb-cli's main.rs; clap args as before; same start and exit lines and exit codes; uses orb-cli as a library for load_song, Renderer, ModOpts, Fail.
2. orb-cli drops orb-player (cpal gone from cargo tree -p orb-cli). `orb play ARGS...` (trailing var args, no parsing) runs orb-play from the folder of current_exe (canonicalized), no PATH lookup, inherits streams, returns its exit code, ignores Ctrl+C itself and waits; exit code 3 with the path in the message when it is missing.
3. Tests: tests/play.rs in orb-cli (stub orb-play compiled with rustc next to a copy of orb: args, exit code, missing, no PATH lookup, help); tests/args.rs in orb-play (usage and song errors that end before the audio opens).
4. Packaging: build.sh (-p orb-play, copy), package.sh README, AppImage (usr/bin, rpath, smoke), Windows installer (stage, nsi File/Delete/lock check), macOS app (Contents/MacOS/orb-play, signed), README text.
5. Workflows: pages.yml no ALSA; release.yml appimage job no ALSA (ui-art is built with -p, no cpal); ci.yml new job `cli` without libasound2-dev (cargo tree check, build, test, orb render). Check with a YAML parse and actionlint.
6. Docs: README.md, docs/building.md (binary table, Linux dependency note, CI job), rbm.md, ui_spec.md, assets/README.md, doc comments.
7. cargo test --workspace, clippy -D warnings, nightly fmt --check, cargo xwin clippy for orb-cli and orb-play.
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Branch: worktree-agent-a9e0fed28435e27e4 (rebased on local main 478235f).

Evidence (macOS arm64):
- cargo tree -p orb-cli -i cpal: "package ID specification cpal did not match any packages". orb-ui-art has no cpal either.
- cargo test --workspace: 1278 passed, 0 failed (new: orb-cli tests/play.rs 5 tests with a stub orb-play compiled by rustc next to a copy of orb; orb-play tests/args.rs 4 tests). cargo clippy --workspace --all-targets --locked -D warnings clean; cargo +nightly fmt --all --check clean.
- cargo xwin clippy --target x86_64-pc-windows-msvc -p orb-cli -p orb-play --all-targets -D warnings: clean (needs CL=-Wno-incompatible-pointer-types VCINSTALLDIR=/xwin, as build.sh sets).
- Real run: `target/debug/orb play tests/songs/diag/songs/303_saw_lowcut.rbs --seconds 1` played on the default device with the same start line and exit line as before; `orb play nosuch.rbs` returned orb-play's exit code 1.
- Workflows: YAML parse of ci.yml, release.yml, pages.yml ok; actionlint exit 0 (first draft had a colon in a step name, actionlint caught it).
- The existing `orb play` had no tests, so none moved; the argument/song-error exits are now tested on orb-play.
Design: orb play = trailing var args passed unchanged; exit code 3 (new, documented in main.rs header and docs/building.md) when orb-play is missing or cannot be started; killed by signal gives 128+signal on Unix. orb ignores Ctrl+C (ctrlc no-op handler) while it waits.
Packaging changes (not runnable here): build.sh builds -p orb-play and copies it; package.sh README; AppImage (usr/bin, rpath, smoke test list); Windows installer (stage, nsi File/Delete/running-check); macOS app (macos-app.sh 4th arg, signed, package-dmg.sh). The .tar.gz/.zip copy bin/* so they carry it.
Only a CI run can prove: AC 2's Linux part (new ci.yml job `cli`, no libasound2-dev) and AC 3 (six-target packages, AppImage smoke, installer, dmg). pages.yml no longer installs ALSA and the release.yml AppImage job no longer installs it (ui-art is built with -p, no cpal); the Linux package job and the ci test and plugin jobs keep it (they build orb-play, orb-ui, orb-plugin).
Not confirmed: the `pkg-config --exists alsa` line in the cli job only prints whether the runner has libasound already.

Review round 1 (send back, 3 items), fixed in the amended commit: (1) play_stub.rs header wrapped to 100 columns (no line over 100 now); (2) docs/building.md quotes the message exactly: "orb: error: orb play needs orb-play next to orb: <path> not found"; (3) ci.yml job `cli`: the check now lists the whole tree with `cargo tree -p orb-cli --locked --prefix none` into a file (a cargo error fails the step) and then greps for a `cpal ` line; checked locally: 0 cpal lines, tree lists clap. YAML and actionlint clean. orb-cli tests, clippy and fmt rerun clean.

2026-11-30, after the push of 2a195a2: CI run 46435959850 passed on every job, including "orb without audio libraries (ubuntu-latest)" (orb-cli built and tested, and orb render run, with no libasound2-dev) and "clippy and test (ubuntu-latest)".
<!-- SECTION:NOTES:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
New crate crates/orb-play (binary orb-play): the real-time player moved out of orb-cli unchanged (arguments, start and exit lines, exit codes, 2048 frames). orb-cli no longer depends on orb-player or cpal (cargo tree finds no cpal). `orb play ARGS...` runs orb-play from orb's own folder (current_exe canonicalized, no PATH lookup), passes arguments through, inherits streams, returns its exit code; missing gives an error naming the path and exit code 3. Packaging (build.sh, package.sh, AppImage, Windows installer, macOS app and dmg), README, docs and doc comments name orb-play; docs/building.md has the binary table and the Linux build dependency note. Workflows: pages.yml and the release AppImage job no longer install ALSA; ci.yml has a new job `cli` (no libasound2-dev) that builds and tests orb-cli and runs orb render. Tests: cargo test --workspace 1278 pass; clippy, nightly fmt and the Windows (xwin) clippy of orb-cli and orb-play clean; actionlint clean. Criteria 2 (Linux job) and 3 (packages of the six targets) need a CI run and are checked here as far as local checks go. Branch worktree-agent-a9e0fed28435e27e4, one commit.
<!-- SECTION:FINAL_SUMMARY:END -->
