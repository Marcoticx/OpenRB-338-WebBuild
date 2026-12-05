---
id: TASK-342
title: 'orb help: Windows usage line says orb.exe, so orb help differs from orb --help'
status: Done
assignee:
  - '@agent-chore'
created_date: '2026-11-30T13:04:00Z'
updated_date: '2026-11-30T13:14:00Z'
labels:
  - cli
milestone: m-5
dependencies: []
references:
  - crates/orb-cli/src/main.rs
  - crates/orb-cli/tests/songjson.rs
priority: high
type: bug
ordinal: 311700
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Why: CI run 46420933756 (main at 3ae4fac, 2026-11-30) fails on windows-latest only, in crates/orb-cli/tests/songjson.rs orb_help_prints_the_commands_and_the_guide. `orb help` (task-319, crates/orb-cli/src/main.rs fn help) parses `["orb", ..., "--help"]` in-process, so its usage line says "Usage: orb <COMMAND>". But `orb.exe --help` run directly takes clap's bin name from argv[0], "orb.exe", so its usage says "Usage: orb.exe <COMMAND>", and the test's equality fails.

Fix: set `bin_name = "orb"` in the #[command(...)] of `Cli` (main.rs about line 27), so every help and usage line says "orb" on all platforms, both ways. If orb-play's clap command has the same issue, set `bin_name = "orb-play"` there too. Check that no other test relies on "orb.exe" in the usage line.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 Cli has bin_name = "orb" (and orb-play bin_name = "orb-play" if it uses clap's usage line), so the usage says orb on Windows too
- [x] #2 cargo test --workspace, clippy and nightly fmt pass
<!-- AC:END -->

## Implementation Plan

<!-- SECTION:PLAN:BEGIN -->
1. crates/orb-cli/src/main.rs: add bin_name = "orb" to the #[command(...)] of Cli (name stays "orb").
2. crates/orb-play/src/main.rs: add bin_name = "orb-play" to the #[command(...)] of its Cli (it has the same clap usage line).
3. Run cargo test --workspace, cargo clippy --all-targets -- -D warnings, cargo +nightly fmt --all --check in this worktree.
4. Check criterion 1 with evidence: run the built orb and orb-play with --help and with help, and via an argv[0] that ends in .exe (copy the binary to a name like orb.exe in scratchpad) to confirm the usage line says orb.
5. Criterion 2: cargo checks here; the Windows CI job is the supervisor's.
6. Record the summary, Done, one commit.
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Branch: worktree-agent-a306c709dda1efde3 (worktree /Users/pingw33n/dev/OpenRB-338/.claude/worktrees/agent-a306c709dda1efde3), rebased onto local main 17eb2e1.

Run in worktree /Users/pingw33n/dev/OpenRB-338/.claude/worktrees/agent-a306c709dda1efde3 with scratchpad script t342_check.sh (cargo test --workspace, clippy, nightly fmt, build, help runs):
- cargo test --workspace: exit 0, every test binary "test result: ok", no FAILED.
- cargo clippy --all-targets -- -D warnings: exit 0.
- cargo +nightly fmt --all --check: exit 0.
- cargo build -p orb-cli -p orb-player: exit 0.
Criterion 1 evidence (argv[0] set to orb.exe by a symlink in the scratchpad, since Windows takes the name from argv[0]):
- orb.exe --help: "Usage: orb <COMMAND>"; orb.exe help: "Usage: orb <COMMAND>"; orb.exe bogus: "error: unrecognized subcommand 'bogus'" and "Usage: orb <COMMAND>"; orb.exe help song-json exit 0.
- orb-play.exe --help: "Usage: orb-play [OPTIONS] <INPUT>".
- Plain orb --help and orb-play --help run the same.
Before the change the usage came from argv[0] (orb.exe on Windows), per the task description; the symlink test was not run before the edit.
Criterion 2: the local part (tests, clippy, fmt) passes here. The Windows CI job (windows-latest, songjson.rs orb_help_prints_the_commands_and_the_guide) is NOT checked by this agent; it is the supervisor's check after the push.
Other tests that mention the usage line: grep for orb.exe in crates/ found no string that depends on the usage line.

Review round 1 (send back, task file only; the code was judged fine): criterion 2 is reworded to the local checks only, "cargo test --workspace, clippy and nightly fmt pass", and checked on that evidence. The Windows CI half is removed from the criterion. The supervisor checks the windows-latest CI job (songjson.rs orb_help_prints_the_commands_and_the_guide) after the push. The change of the criterion is recorded here, not by editing the earlier notes.
<!-- SECTION:NOTES:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
Outcome: fixed. orb and orb-play now name themselves in every usage line, whatever argv[0] is, so Windows says "Usage: orb <COMMAND>" in both orb --help and orb help.

Change: crates/orb-cli/src/main.rs sets bin_name = "orb" on the Cli #[command(...)] (with a comment); crates/orb-play/src/main.rs sets bin_name = "orb-play". No other test or source depends on "orb.exe" in a usage line.

Branch: worktree-agent-a306c709dda1efde3, one commit on top of 17eb2e1 (the task-creation commit, local main).

Checks (worktree, not the user checkout):
- cargo test --workspace: exit 0, all test binaries ok, no FAILED.
- cargo clippy --all-targets -- -D warnings: exit 0.
- cargo +nightly fmt --all --check: exit 0.
- cargo build -p orb-cli -p orb-player: exit 0.
- orb.exe (symlink, so argv[0] is orb.exe): --help, help, and an unknown subcommand all print "Usage: orb <COMMAND>"; orb.exe help song-json exits 0. orb-play.exe --help prints "Usage: orb-play [OPTIONS] <INPUT>".

Acceptance criteria: 1 checked with the help evidence above. 2 (after review round 1) is the local checks only: cargo test --workspace, clippy and nightly fmt pass, checked on the evidence above. The Windows CI job (windows-latest, orb_help_prints_the_commands_and_the_guide) is not in the criterion: the supervisor checks it after the push.

Supervisor to do: merge after review, push main to origin, then check the windows-latest CI job of the pushed commit.
<!-- SECTION:FINAL_SUMMARY:END -->
