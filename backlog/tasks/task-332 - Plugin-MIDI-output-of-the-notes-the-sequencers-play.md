---
id: TASK-332
title: 'Plugin: MIDI output of the notes the sequencers play'
status: To Do
assignee:
  - '@agent-complex'
created_date: '2026-11-29T09:54:00Z'
labels:
  - player
  - ui
  - docs
milestone: m-7
dependencies:
  - TASK-331
references:
  - task-331
  - task-196
  - task-203
  - docs/midi.md
  - docs/plugin.md
  - crates/orb-plugin/src/clip.rs
priority: medium
type: feature
ordinal: 303700
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Why: the plugin's sequencers play the 303 and drum patterns, but the host never sees those notes. MIDI output sends them live, so the host can record them or drive other instruments. Today the only way out is the offline pattern drag-out (task-203). This was item 6 of task-196, deferred until after the first plugin release; the user asked for it on 2026-11-29. task-331 decides the details. Follow its outcome where it differs from the defaults below.

Context:
- The note mapping is in docs/midi.md 5: channels 1..4 for 303-1, 303-2, 808 and 909; the drums on GM notes; the drag-out velocities in 5.6.
- crates/orb-plugin/src/clip.rs::notes already turns a pattern into these notes, in engine ticks: gate lengths, slide as an overlap of OVERLAP ticks, ties, rests after a slide, and shuffle. The live output must give the same notes as that clip for the same pattern, at the sample where the engine plays each step.
- The plugin runs the engine in 64-frame calls (orb-player, task-197). The plugin's own resampling is crates/orb-plugin/src/resample.rs. Event offsets must be in the host's block, at the host's sample rate.
- nice-plug: set `MIDI_OUTPUT` (lib.rs:187 sets only MIDI_INPUT) and send NoteEvent through the process context.
- The released plugin's states and parameter ids must keep loading (docs/plugin.md). Adding an event output bus must not change the audio buses (the Mix, and the device and drum outputs of task-217 and task-305).

What to do:
- Take the events at the source. The sequencer's note-on, note-off and slide in orb-engine and orb-player happen at known frames. Prefer a hook there over re-deriving them from clip::notes, and share the mapping code with clip.rs so the two can't drift apart.
- Send note-offs for every sounding note on Stop, on a pattern change, on a transport jump or loop, when a device is muted (per task-331), on deactivate, and on state load. No note may hang.
- Leave out what task-331 excludes (by default, notes played into the plugin in note mode are not echoed).
- Docs: docs/plugin.md (a new section: the output, its mapping, the hosts checked) and docs/midi.md 5.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [ ] #1 A unit test plays a pattern of each device, through the plugin's process path, for several loops at 44.1 and 48 kHz with odd host block sizes. The events it sends equal clip::notes for that pattern, converted to the host's samples, within one sample. Slides, ties, accents, flams and shuffle are covered
- [ ] #2 No hanging notes: tests cover Stop, a pattern change, a loop or transport jump, mute, deactivate and state load mid-note, and each sends note-offs for every sounding note
- [ ] #3 Notes played in note mode are not sent, unless task-331 decided otherwise; the audio output is unchanged bit for bit (the existing plugin render tests pass)
- [ ] #4 A state saved by the released plugin loads, and its parameter ids are unchanged
- [ ] #5 A REAPER test, opt-in with ORB_REAPER, records the plugin's MIDI out into an item and compares it to the drag-out clip, or the agent records why it can't and the user checks it in REAPER
- [ ] #6 docs/plugin.md and docs/midi.md describe the output; cargo test --workspace, clippy (including the Windows lints) and nightly fmt pass
<!-- AC:END -->
