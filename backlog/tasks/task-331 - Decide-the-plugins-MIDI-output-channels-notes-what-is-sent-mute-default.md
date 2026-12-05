---
id: TASK-331
title: >-
  Decide: the plugin's MIDI output (channels, notes, what is sent, mute,
  default)
status: To Do
assignee:
  - '@pingw33n'
created_date: '2026-11-29T09:53:00Z'
labels:
  - decision
  - player
milestone: m-7
dependencies: []
references:
  - task-196
  - task-203
  - docs/midi.md
  - crates/orb-plugin/src/clip.rs
priority: medium
type: spike
ordinal: 302700
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Why: the plugin plays the 303 and drum patterns from its own sequencers. The host does not see those notes: it sends only pattern selection, transport and parameters. A user who wants ReBirth's patterns to drive another synth live, or to record them as MIDI while editing, has only the pattern drag-out (task-203), which is offline (a MIDI file per pattern, dragged again after each edit). task-196 deferred "Plugin MIDI output" (item 6) until after the first plugin release (the user's decision of 2026-11-16). The plugin has shipped, and the user asked for it on 2026-11-29, after a user on r/Rebirth338 asked to treat ReBirth like a hardware synth and drum machine with MIDI I/O. The implementation task depends on this decision.

Context:
- The plugin's note mapping (docs/midi.md 5): channels 1..4 = 303-1, 303-2, 808, 909 (5.1); the drums on General MIDI notes 36..50 (5.4); the drag-out's fixed velocities, 303 80/127, 808 80/127, 909 by value and accent (5.6). crates/orb-plugin/src/clip.rs already turns a pattern into these notes (gate length, slide as overlap, ties, shuffle baked in).
- nice-plug declares a note output with `MIDI_OUTPUT` (crates/orb-plugin/src/lib.rs:187 declares only `MIDI_INPUT`). REAPER, Bitwig and Cubase route a VST3's MIDI out to other tracks; some hosts' support is limited (task-185 survey: Ableton limited).
- Knob moves in the editor already reach the host as parameter automation, and incoming MIDI passes through the host, so neither needs echoing.

Questions and options (recommendation first):
1. The mapping: (a) exactly the input mapping and the drag-out's (channels 1..4, GM drum notes, the 5.6 velocities), so the output played back into another instance in note mode sounds the same, and the output equals the drag-out clip [recommended]; (b) per-device channel and note settings.
2. What is sent: (a) only what the plugin's sequencers play (pattern modes, and song mode if the plugin has it), never an echo of incoming notes, which avoids feedback loops [recommended]; (b) also the notes played in note mode.
3. Mute and mixer: (a) a device the mixer mutes or turns off sends nothing; drum instruments follow their mute too [recommended]; (b) the sequencer's notes regardless of the mixer.
4. On or off: (a) always on, no setting: the output does nothing until the host routes it [recommended]; (b) an Options menu switch, off by default.
5. The standalone app: (a) plugin only now; the standalone's MIDI out waits for its MIDI input (task-188) [recommended]; (b) both.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 Each of the five questions has the user's outcome and the date in the final summary
<!-- AC:END -->
