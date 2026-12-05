---
id: TASK-345
title: >-
  Radio mode: review leftovers (a manual jump counts as a wrap, frame gaps,
  small cleanups)
status: To Do
assignee:
  - '@agent-worker'
created_date: '2026-11-30T16:24:00Z'
labels:
  - ui
  - docs
milestone: m-6
dependencies: []
references:
  - crates/orb-ui/src/collection.rs
  - crates/orb-ui/src/menu.rs
  - docs/web.md
priority: low
type: chore
ordinal: 314700
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Why: task-338's review (merged as e09ce14, 2026-11-30) left these non-blocking items:
1. crates/orb-ui/src/collection.rs loop_wrapped treats any fall from the loop's last bar to its first bar as a wrap. So a manual locate from inside the last bar back to the start also switches songs in radio mode. Distinguish it if the transport can tell a locate from a wrap (e.g. a locate event or flag the page already sees); otherwise document the limit in docs/web.md 9.5.
2. Wrap detection needs a frame within one bar of the loop end, so a frame gap longer than a bar (2 s at 120 BPM) misses that loop's pick. Note it in docs/web.md 9.5.1 next to the hidden-tab note, or make the detection robust to gaps (e.g. compare the absolute tick or a loop counter if one exists).
3. crates/orb-ui/src/menu.rs radio_form takes short_w and discards it (`let _ = short_w;`): remove the parameter or use it.
4. docs/web.md 9.5 names the function `wrapped`; it is collection::loop_wrapped.
5. docs/web.md 9.5 has lines over 100 columns and broken line wraps (the menu-bar bullet, "The\n  skip picks").
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 A manual locate from the loop's last bar to its start either no longer switches songs or is documented as a limit; the frame-gap case is handled or documented
- [ ] #2 radio_form has no unused parameter; docs/web.md 9.5 names loop_wrapped and is rewrapped
- [ ] #3 cargo test --workspace, clippy (native and wasm32 orb-web) and nightly fmt pass
<!-- AC:END -->
