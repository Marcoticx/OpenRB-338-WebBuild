---
id: TASK-319
title: 'orb to-json / orb from-json: .rbs songs to and from a readable JSON format'
status: Done
assignee:
  - '@agent-complex'
created_date: '2026-11-27T07:48:00Z'
updated_date: '2026-11-30T12:12:00Z'
labels:
  - cli
  - docs
dependencies:
  - TASK-334
references:
  - crates/rbs/src/lib.rs
  - crates/orb-ui/src/pattern_json.rs
  - docs/RBS42.txt
priority: medium
type: feature
ordinal: 290700
---

## Description

<!-- SECTION:DESCRIPTION:BEGIN -->
Why: the user wants .rbs songs in a readable, editable text form (requested 2026-11-27). The main goal: an agent can write a whole song, or only a set of patterns, as text, and turn it into a song that ReBirth and OpenRB-338 load. Today the only text form is a single pattern: the clipboard JSON of Edit > Copy/Paste Pattern (crates/orb-ui/src/pattern_json.rs, task-287, version 1).

What to build:
- `orb to-json SONG.rbs [-o OUT.json]`: writes the song as JSON (stdout by default). It reads RBS 4.x and ReBirth 1.x songs, like `orb info`. The names are the user's (2026-11-27): orb's commands act on songs by default (info, render, play), so no `song` subcommand group.
- `orb from-json IN.json -o OUT.rbs [--merge-onto BASE.rbs]`: writes an RBS 4.2 song through rbs::Song::write.
- `orb from-json --check IN.json`: validates without writing.

The format (the supervisor's recommendation, accepted unless the user changes it in the format review below):
- Strict JSON, with "$schema" pointing at a JSON Schema (draft 2020-12). The schema is committed in the repo and published with the site, e.g. https://pingw33n.github.io/OpenRB-338/schema/song-v1.json. The document also carries a format name and a "version": 1.
- Why JSON and not YAML/TOML/a DSL: agents write JSON most reliably; JSON Schema gives editor completion and validation; YAML's implicit typing (no, 010) and whitespace errors are pitfalls; TOML gets verbose for 4 devices x 32 patterns x 16 steps; a custom DSL has no tooling.
- Compact, so a whole song stays small for an agent's context:
  - each drum instrument's 16 steps as one lane string ("x...x...x...x..." for the 808; the 909's levels as distinct characters);
  - a 303 step as a short token (note plus flags for up, down, accent, slide; a pause character);
  - patterns keyed by their bank names (A1..D8);
  - the song track's events with positions in bars and steps and named controls and values, not raw ctrl bytes.
  Any byte the compact form cannot express falls back to its number, as the clipboard JSON does, so nothing is lost.
- Lossless: everything rbs::Song holds is in the document, including the Head/Glob/Usri fields, the mixer, the effects, the track trailers and the unknown chunks (raw bytes as hex or base64 in a clearly raw section).
- Partial documents: every field may be omitted; an omitted field takes a documented default (an empty new song), or the --merge-onto song's value. A pattern set is a document with only patterns; `--merge-onto` merges it into an existing song.
- Errors: each refusal names the JSON path and the reason (e.g. /patterns/303-1/A3/steps/5: note "H" is not a note name), exit code 1.
- One pattern format (the user's requirement, 2026-11-30): a pattern in the song document has exactly the same form as the clipboard's pattern (Edit > Copy/Paste Pattern, crates/orb-ui/src/pattern_json.rs). The clipboard format may change to follow the song format: Copy writes the new form, and Paste reads it, so a pattern copied in the app can be pasted into a song document and back. Share the code: one module (in a crate both orb-cli and orb-ui use) defines the pattern's JSON and its schema, and pattern_json.rs uses it. Whether Paste still reads the old clipboard version 1 is a question for the format review (the clipboard is short-lived; task-287 shipped in a release).

Agent-facing documentation: docs/song_json.md describes what every field means musically, written so an agent can compose a song from it alone:
- knob ranges and what they do;
- the 303's notes, octaves and transpose;
- what accent, slide and flam do;
- the pattern banks;
- what each song-track control does and how pattern changes and mutes are written;
- the tempo and shuffle units;
- a worked example of a short song.

Format review first: before implementing, the agent writes the format proposal into the task notes and stops for the user's review; the supervisor relays it. The proposal covers BOTH schemas (the user wants to review both, 2026-11-30):
- the song document: the schema outline plus a sample of a short song with one pattern per device and a few song-track events;
- the clipboard document: its full schema and one sample per device (303, 808, 909), showing that its pattern object is the song's, and what changes from the current clipboard version 1 (with a current v1 sample beside it).
Implement only after the user approves.

Not needed: separate editing commands (set step, transpose). An agent edits the JSON directly; to-json/from-json plus --merge-onto, --check and good errors are enough. `orb info` and `orb render` already give the check loop.

Context: crates/rbs/src/lib.rs (Song, parse, write, TRACK_NAMES), docs/RBS42.txt, docs/song_load.md, crates/orb-cli/src/info.rs (1.x reading), crates/orb-ui/src/pattern_json.rs.
<!-- SECTION:DESCRIPTION:END -->

## Acceptance Criteria
<!-- AC:BEGIN -->
- [x] #1 The user approved the format proposal (schema outline and sample) recorded in the notes before implementation
- [x] #2 orb to-json then orb from-json gives, for every song of the corpus (tests/refs/manifest.json, RBS 4.x and 1.x) and, with ORB_THIRDPARTY_SONGS_DIR set, every third-party song, an RBS 4.2 song whose orb render hashes as the original's and whose orb info output is the same in every field but the format version (the counts in the notes)
- [x] #3 Every to-json document validates against the committed JSON Schema (tested), and the schema is published with the site
- [x] #4 A partial document (only patterns, or only some fields) converts with the documented defaults, and --merge-onto merges it into an existing song; both tested
- [x] #5 Invalid input is refused with the JSON path and the reason; from-json --check validates without writing; tested
- [x] #6 Paste Pattern accepts a pattern object taken from a to-json document (tested)
- [x] #7 docs/song_json.md documents every field's musical meaning with a worked example; a song written by hand from the doc alone converts and renders (the example is a test)
- [x] #8 Copy Pattern writes, and Paste Pattern reads, the clipboard document whose pattern object is the song document's pattern form (one shared module and schema); a pattern copied in the app pastes into a song document and back (tested)
<!-- AC:END -->

## Implementation Plan

<!-- SECTION:PLAN:BEGIN -->
The approved format: round 2, plus the round 2 answers.

1. crates/rbs/src/json.rs, the shared module.
   - The song document: song_to_json, song_from_json, default_song.
   - The pattern object: tokens, lanes, read_303 and read_drum.
   - The clipboard document: clipboard_text, read_clipboard (pattern documents and bare objects).
   - A strict reader that refuses a key written twice. Errors carry a JSON pointer path.
2. crates/orb-cli/src/songjson.rs and two commands, orb to-json and orb from-json (-o, --merge-onto, --check).
   - engine_view turns the engine's song after the load (orb_engine::load, 4.0, 4.1 and 1.x) into an RBS 4.2 rbs::Song.
   - The DLL's insert rules give one value per tick and controller, sorted.
3. orb-ui.
   - pattern_json.rs runs on rbs::json. Copy writes pattern-v1, Paste reads pattern-v1 and bare objects, and there is no version 1 reader.
   - The template's patterns are rewritten in the new form, their bytes unchanged.
   - The tests are updated.
4. The schemas schema/song-v1.json and schema/pattern-v1.json are written by tools/song_schema.py (with --check).
   - tools/build_site.py copies them to the site under /schema/.
5. Docs: docs/song_json.md (with the worked example as a test), docs/ui_spec.md section 16, docs/song_load.md (the 303 tone and 909 step facts), README.
6. Tests: crates/orb-cli/tests/songjson.rs.
   - The corpus round trip, plus a gated third-party round trip. Each checks the engine state, the render, orb info and the schema.
   - The CLI: partial documents, merge, check, refusals.
   - The worked example.
   - The defaults against the engine's constructor values, and the track ranges against control_range.
<!-- SECTION:PLAN:END -->

## Implementation Notes

<!-- SECTION:NOTES:BEGIN -->
Branch: worktree-agent-affb5e0044ed312b8 (worktree .claude/worktrees/agent-affb5e0044ed312b8, rebased on 6465337).

## Format review: the proposal (phase 1, 2026-11-30)

Sources studied: crates/rbs/src/lib.rs (Song and every chunk, TRACK_NAMES, the *_PARAMS and *_COLUMNS tables, controller_name), docs/RBS42.txt with its errata (docs/song_load.md section 10, track validation section 5), crates/orb-ui/src/pattern_json.rs (clipboard version 1), docs/ui_spec.md section 16 ("The pattern on the clipboard"), crates/orb-ui/src/document.rs (how the link's pattern bytes go back into the song).

### Corpus facts that shaped the format

Counted with tools/rbs.py over tests/songs (169 RBS 4.x songs) and the user's third-party folder (5266 RBS 4.x songs and 1227 1.x songs). The script is scratch/scan.py; it reads only.
- Song-track events at an odd 32nd (the second half of a 16th step): 31 918 of 99 024 in the corpus, 6 782 250 of 16 105 811 in the third-party songs (about 42 percent). The position syntax needs a short form for them.
- 303 steps that are a pause but keep a note or flags: 2 250 in the corpus, 877 590 in the third-party songs. The pause token has to carry data, and readably.
- 909 accent byte 1 (the panel writes 2): 288 in the corpus, 265 in the third-party songs. A 909 drum byte above 3: 509 (third-party). An 808 byte above 1: 1.
- The song text: CR (0x0d) line breaks in 16 corpus and 4323 third-party songs. CR LF in 6 third-party songs. A lone LF in none.
- RBS versions: 4.1 in 17 corpus and 1165 third-party songs, 4.0 in 12 third-party songs. The version has to round-trip.
- A loop start or end that is not a whole bar: 1 third-party song. A fractional tempo (BPM*1000 not a multiple of 1000): 4 corpus songs.
- The largest song has 54 893 events (third-party). The corpus maximum is 13 003.

### Principles

- Strict JSON. "$schema" points at the published JSON Schema (draft 2020-12). "openrb338" names the document kind ("song" or "pattern") and "version" its version.
- Names are those of crates/rbs (TB303_PARAMS and so on), devices are "303-1", "303-2", "808", "909" (never TB-/TR-), and patterns are "A1".."D8" (index = bank * 8 + number - 1, so value 0 is A1 and 31 is D8).
- Lossless. Every byte rbs::Song holds has a place. A value the readable form names is written as its name, and any other byte is written as its number in the same place. A string field takes chars U+0000..U+00FF (latin-1).
- Complete versus partial. to-json writes every key, so its output is complete. from-json fills an omitted key with the default (Song::empty's value), or with the --merge-onto song's value. Merge granularity:
  - each scalar field on its own;
  - a pattern given replaces that whole pattern;
  - a track given replaces that whole track;
  - a raw entry given replaces that chunk's patches.
- All raw (unnamed) data is in one top-level "raw" section. A reader composing music ignores it.

### 1. The song document: schema outline

```
{
  "$schema": "https://pingw33n.github.io/OpenRB-338/schema/song-v1.json",
  "openrb338": "song",                  required
  "version": 1,                         required
  "rbs_version": "4.2",                 HEAD major.minor, ".R" appended when the revision byte is not 0; default "4.2"
  "info": {                             USRI + HEAD copyright
    "title": str (<=40), "text": str (<=400), "web_page": str (<=100),
    "show_on_open": bool, "copyright": str (<=128)
  },
  "mod": { "name": str (<=64, default "Standard ReBirth"), "ftp": str, "www": str },
  "global": {
    "mode": "pattern" | "song",
    "tempo": number                     BPM, at most 3 decimals (GLOB stores BPM*1000)
    "shuffle": 0..127,
    "vintage": bool,                    false = ReBirth 2.0 sound
    "loop": { "on": bool, "start": bar (1-based), "length": bars }
            fallback when not whole bars or end <= start: { "on", "start_ticks", "end_ticks" }
  },
  "mixer": {
    "master": 0..127,
    "comp": "off"|"master"|"303-1"|"303-2"|"808"|"909",
    "pcf":  "off"|"303-1"|"303-2"|"808"|"909",
    "channels": { "303-1"|"303-2"|"808"|"909": {
        "enabled": bool, "level": 0..127, "pan": 0..127 (64 center),
        "delay_send": 0..127, "dist": bool } }
  },
  "effects": {
    "delay": { "enabled", "steps": 1..32, "mode": "triplets"|"sixteenths", "feedback", "pan" },
    "pcf":   { "enabled", "frequency", "resonance", "amount", "wave", "decay",
               "mode": "bandpass"|"lowpass" },
    "dist":  { "enabled", "amount", "shape" },
    "comp":  { "enabled", "amount", "threshold" }
  },
  "devices": {                          the pattern-mode settings (the device chunks' parameters)
    "303-1"|"303-2": { "enabled", "pattern": "A1".."D8", "waveform": "saw"|"square",
                       "tune", "cutoff", "resonance", "env_mod", "decay", "accent" },
    "808": { "enabled", "pattern", + the 27 knobs of TR808_PARAMS[2..] },
    "909": { "enabled", "pattern", + the 28 knobs of TR909_PARAMS[2..] }
  },
  "patterns": {
    "303-1"|"303-2"|"808"|"909": { "A1".."D8": PATTERN }    the shared pattern object, section 3
  },
  "song": {                             the song tracks (TRKL), in file order
    "mixer"|"303-1"|"303-2"|"808"|"909"|"delay"|"dist"|"pcf"|"comp": [ EVENT, ... ]
  },
  "raw": {                              everything the names above do not cover
    "HEAD"|"GLOB"|"USRI"|"MIXR"|"DELY"|"PCF"|"DIST"|"COMP"|"808"|"909": [ [offset, "hex"], ... ],
    "trailers": { track: "hex" },       bytes after a track's last event
    "chunks": [ { "index": n, "tag": "XXXX", "hex": "..." } ]   unknown RB40 chunks
  }
}
```

The other value rules:
- EVENT is `[POSITION, CONTROL, VALUE]`.
  - POSITION is "bar.step": the bar is 1-based (as the panel's bar display), the step is 1..16 (a 16th), and a trailing "+" means the second 32nd of that step. So "5.1" is the start of bar 5 and "5.3+" is the 32nd after step 3. Event position = (bar-1)*32 + (step-1)*2 + (1 if "+").
  - CONTROL is the controller's name: a device track takes the device's names above ("pattern", "enabled", "cutoff"...). The mixer track takes "comp", "pcf" and "<channel>.level|pan|delay_send|dist", for example "303-1.level".
  - VALUE is in the same form as the device setting ("A3", true, "square", 64).
  - A controller id without a name (the mixer's 3, 4, 5, 10, 11...) is written as its number, and so is a value outside the named range.
  - The array keeps the file's order, so events at the same position stay in order. The engine applies a pattern change only at a bar start (RBS42.txt).
- Every byte field with names (mode, booleans, "comp", "pattern", "waveform"...) takes its number in their place for a byte the names do not cover, for example "pattern": 32.
- A "raw" patch is a byte run at an offset in the chunk body that differs from what from-json builds from the named fields alone (zeros, and the HEAD signature 5b 54 5b 54 bc). Examples: the USRI junk after byte 544, junk after a string's terminator, the MIXR channel bytes 5..11 of a 4.0 file, the effect chunks' reserved bytes, the drum chunks' reserved byte. from-json builds the chunk, applies the patches, then writes the named fields over them (as Song::write does with its raw copy today). An empty section is "raw": {}.

### 2. The song document: a sample

A short song: 8 bars in song mode, one pattern per device, and a few events. The empty patterns of a complete document are written as {} (all defaults). In this sample, "..." stands for the other 31 patterns per device.

```json
{
  "$schema": "https://pingw33n.github.io/OpenRB-338/schema/song-v1.json",
  "openrb338": "song",
  "version": 1,
  "rbs_version": "4.2",
  "info": {
    "title": "Acid Sketch",
    "text": "Eight bars of acid.\nMade with orb.",
    "web_page": "",
    "show_on_open": false,
    "copyright": "(c)1997 Propellerhead Software, all rights reserved"
  },
  "mod": {"name": "Standard ReBirth", "ftp": "", "www": ""},
  "global": {
    "mode": "song",
    "tempo": 128.5,
    "shuffle": 40,
    "vintage": false,
    "loop": {"on": true, "start": 1, "length": 8}
  },
  "mixer": {
    "master": 110,
    "comp": "master",
    "pcf": "off",
    "channels": {
      "303-1": {"enabled": true, "level": 100, "pan": 64, "delay_send": 30, "dist": false},
      "303-2": {"enabled": true, "level": 90, "pan": 40, "delay_send": 0, "dist": true},
      "808": {"enabled": true, "level": 110, "pan": 64, "delay_send": 0, "dist": false},
      "909": {"enabled": true, "level": 100, "pan": 80, "delay_send": 10, "dist": false}
    }
  },
  "effects": {
    "delay": {"enabled": true, "steps": 3, "mode": "sixteenths", "feedback": 60, "pan": 64},
    "pcf": {"enabled": false, "frequency": 64, "resonance": 20, "amount": 64, "wave": 0,
            "decay": 64, "mode": "lowpass"},
    "dist": {"enabled": true, "amount": 70, "shape": 0},
    "comp": {"enabled": true, "amount": 64, "threshold": 64}
  },
  "devices": {
    "303-1": {"enabled": true, "pattern": "A1", "waveform": "saw",
              "tune": 64, "cutoff": 40, "resonance": 90, "env_mod": 70, "decay": 50, "accent": 80},
    "303-2": {"enabled": true, "pattern": "A1", "waveform": "square",
              "tune": 64, "cutoff": 60, "resonance": 60, "env_mod": 40, "decay": 70, "accent": 60},
    "808": {"enabled": true, "pattern": "A1",
            "accent_level": 100, "bass_level": 120, "bass_tone": 64, "bass_decay": 90,
            "snare_level": 100, "snare_tone": 64, "snare_snappy": 64,
            "low_tom_level": 100, "low_tom_tuning": 64, "low_tom_selector": 0,
            "mid_tom_level": 100, "mid_tom_tuning": 64, "mid_tom_selector": 0,
            "hi_tom_level": 100, "hi_tom_tuning": 64, "hi_tom_selector": 0,
            "rim_shot_level": 100, "rim_shot_selector": 0, "clap_level": 100, "clap_selector": 0,
            "cow_bell_level": 100, "cymbal_level": 100, "cymbal_tone": 64, "cymbal_decay": 64,
            "open_hihat_level": 100, "open_hihat_decay": 64, "closed_hihat_level": 100},
    "909": {"enabled": true, "pattern": "A1",
            "accent_level": 100, "bass_level": 120, "bass_tune": 64, "bass_attack": 64,
            "bass_decay": 80, "snare_level": 100, "snare_tune": 64, "snare_tone": 64,
            "snare_snappy": 64, "low_tom_level": 100, "low_tom_tune": 64, "low_tom_decay": 64,
            "mid_tom_level": 100, "mid_tom_tune": 64, "mid_tom_decay": 64,
            "hi_tom_level": 100, "hi_tom_tune": 64, "hi_tom_decay": 64,
            "rim_shot_level": 100, "clap_level": 100, "hihat_level": 100,
            "closed_hihat_decay": 40, "open_hihat_decay": 80, "crash_level": 100,
            "crash_tune": 64, "ride_level": 100, "ride_tune": 64, "flam_interval": 30}
  },
  "patterns": {
    "303-1": {
      "A1": {"length": 16, "shuffle": false,
             "steps": ["C", "C^!", ".", "D#~", "D#", ".G", "F!", "G~",
                       "C'", ".", "A#v", "A#", "C!", ".", "G^~", "F"]},
      "A2": {}
    },
    "303-2": {
      "A1": {"length": 8, "shuffle": true,
             "steps": ["Cv!", ".", "Cv", ".", "D#v", ".", "Cv~", "G",
                       ".", ".", ".", ".", ".", ".", ".", "."]}
    },
    "808": {
      "A1": {"length": 16, "shuffle": false, "lanes": {
        "ac": "x... .... x... ....",
        "bd": "x... x... x... x...",
        "sd": ".... x... .... x...",
        "lt": ".... .... .... ....",
        "mt": ".... .... .... ....",
        "ht": ".... .... .... ....",
        "rs": ".... .... .... ..x.",
        "cp": ".... .... .... ....",
        "cb": ".... .... .... ....",
        "cy": ".... .... .... ....",
        "oh": "..x. ..x. ..x. ..x.",
        "ch": "x.x. x.x. x.x. x.x."
      }}
    },
    "909": {
      "A1": {"length": 16, "shuffle": false, "lanes": {
        "ac": "X... .... X... ....",
        "bd": "X... x... X... x..x",
        "sd": ".... x... .... f...",
        "lt": ".... .... .... ....",
        "mt": ".... .... .... ....",
        "ht": ".... .... .... ....",
        "rs": ".... .... .... ....",
        "cp": ".... X... .... X...",
        "ch": "xxXx xxXx xxXx xxXx",
        "oh": ".... .... .... ....",
        "cc": "X... .... .... ....",
        "rc": ".... .... .... ...."
      }}
    }
  },
  "song": {
    "mixer": [["1.1", "303-1.level", 100], ["5.1", "303-1.level", 80], ["7.1", "comp", "808"]],
    "303-1": [
      ["1.1", "enabled", true], ["1.1", "pattern", "A1"],
      ["3.1", "cutoff", 40], ["3.5", "cutoff", 52], ["3.9+", "cutoff", 64], ["4.1", "cutoff", 80],
      ["5.1", "pattern", "A2"]
    ],
    "303-2": [["1.1", "enabled", false], ["1.1", "pattern", "A1"], ["5.1", "enabled", true]],
    "808": [["1.1", "enabled", true], ["1.1", "pattern", "A1"]],
    "909": [["1.1", "enabled", true], ["1.1", "pattern", "A1"], ["8.1", "enabled", false]],
    "delay": [["1.1", "enabled", true], ["5.1", "steps", 6]],
    "dist": [],
    "pcf": [],
    "comp": []
  },
  "raw": {}
}
```

A third-party song with leftovers would carry, for example:

```json
  "raw": {
    "USRI": [[544, "48656c6c6f2c20726562697274682100..."]],
    "MIXR": [[21, "0101"], [33, "01"]],
    "trailers": {"909": "aabb"}
  }
```

A pattern set to merge is a partial document:

```json
{"openrb338": "song", "version": 1,
 "patterns": {"303-1": {"B1": {"steps": ["C", ".", "C'^!", "."]}}}}
```

Note: as written, "steps" has only 4 items. Open question 6 decides whether that is allowed (padded with "." to 16) or refused.

### 3. The shared pattern object (the song's and the clipboard's)

One module defines it, and one schema file (pattern-v2.json) has it in $defs. song-v1.json uses those definitions through $ref.

```
PATTERN (303)  = { "length": 1..16 (default 16), "shuffle": bool (default false),
                   "steps": [ 16 x STEP303 ] (default 16 x ".") }
PATTERN (drum) = { "length", "shuffle",
                   "lanes": { LANE_NAME: LANE } (an omitted lane is all off) }
```

The 303 step token (STEP303):
- The grammar is `["."] NOTE [MODS]`, or "." alone.
- NOTE is C C# D D# E F F# G G# A A# B C' (tone 0..12, as in version 1).
- MODS, in any order on reading and written in this order:
  - "^" is transpose up (an octave);
  - "v" is transpose down;
  - "!" is accent;
  - "~" is slide.
- A leading "." means pause (the rest bit). The pause keeps the note and the flags that follow, so ".G" is a pause step holding G. "." alone is the empty step: pause, note C, no flags. That is what Clear writes.
- A step the token cannot express (a tone above 12, or the unused flag bits 5..7) is written as an object: {"note": 13, "up": false, "down": false, "accent": true, "slide": false, "pause": false, "bits": 5}. Each key is optional with false/0 as its default, and "note" takes a name or a number.

Examples: "C" is C. "C^!" is C an octave up, accented. "D#~" is D# sliding into the next step. "C'" is the top C. ".G" is a pause that remembers G. "." is a plain pause.

The drum lanes (LANE):
- 808 lane names, in byte order: ac bd sd lt mt ht rs cp cb cy oh ch.
- 909 lane names, in byte order: ac bd sd lt mt ht rs cp ch oh cc rc. These are the version 1 keys.
- A lane is a string of 16 step characters. Spaces are ignored on reading, and the writer groups the steps by 4.
- Both machines use one alphabet, a character per byte:
  - "." is 0 (off);
  - "x" is 1 (on; a 909 low hit);
  - "X" is 2 (a 909 high hit; on the 909 AC lane, the "on" the panel writes);
  - "f" is 3 (a 909 flam).
- The 808 uses only "." and "x". "X" and "f" are bytes 2 and 3, which the 808 plays as plain hits (it reads nonzero).
- A lane holding a byte above 3 is written as a list of 16 items, characters or numbers: ["x", ".", 5, ".", ...].

### 4. The clipboard document (Edit > Copy/Paste Pattern), version 2

The schema is the pattern object plus three header keys in the same object:

```
{
  "$schema": "https://pingw33n.github.io/OpenRB-338/schema/pattern-v2.json",   optional
  "openrb338": "pattern",               required: identifies the clipboard text
  "version": 2,                         required
  "device": "303" | "808" | "909",      required ("303" pastes into either 303)
  "length", "shuffle", "steps" | "lanes"   exactly PATTERN of section 3
}
```

Dropping the three header keys leaves exactly the song's pattern object. Paste also accepts a bare pattern object copied out of a song document (no header; the device is the target row's, and it must be valid for it). Such an object is recognized by having "steps" or "lanes".

The samples: a version 2 copy of each device, with the current version 1 beside it.

303, version 2:

```json
{
  "openrb338": "pattern",
  "version": 2,
  "device": "303",
  "length": 16,
  "shuffle": false,
  "steps": ["C!", ".C'v~", "C", ".", "D#~", "D#", ".", "G!",
            "F", ".", "C^", ".", "A#~", "A#", "C!", "."]
}
```

303, version 1 (today; only steps 1 to 3 shown, a real copy has 16 lines):

```json
{
  "openrb338": "pattern",
  "version": 1,
  "device": "303",
  "length": 16,
  "shuffle": false,
  "steps": [
    {"note": "C", "slide": false, "accent": true, "up": false, "down": false, "gate": "note"},
    {"note": "C'", "slide": true, "accent": false, "up": false, "down": true, "gate": "pause"},
    {"note": "C", "slide": false, "accent": false, "up": false, "down": false, "gate": "note"}
  ]
}
```

808, version 2:

```json
{
  "openrb338": "pattern",
  "version": 2,
  "device": "808",
  "length": 12,
  "shuffle": true,
  "lanes": {
    "ac": "x... .... .... ....",
    "bd": "x... ..x. x... ....",
    "sd": ".... x... .... ....",
    "lt": ".... .... .... ....",
    "mt": ".... .... .... ....",
    "ht": ".... .... .... ....",
    "rs": ".... .... .... ....",
    "cp": ".x.. .... .... ....",
    "cb": ".... .... .... ....",
    "cy": ".... .... .... ....",
    "oh": ".... .... ..x. ....",
    "ch": "x.x. x.x. x... ...."
  }
}
```

808, version 1 (steps 1 and 2 of 16):

```json
{
  "openrb338": "pattern", "version": 1, "device": "808", "length": 12, "shuffle": true,
  "steps": [
    {"ac": true, "bd": true, "sd": false, "lt": false, "mt": false, "ht": false, "rs": false, "cp": false, "cb": false, "cy": false, "oh": false, "ch": true},
    {"ac": false, "bd": false, "sd": false, "lt": false, "mt": false, "ht": false, "rs": false, "cp": true, "cb": false, "cy": false, "oh": false, "ch": false}
  ]
}
```

909, version 2 (the "cc" lane shows the list fallback for a byte 4):

```json
{
  "openrb338": "pattern",
  "version": 2,
  "device": "909",
  "length": 16,
  "shuffle": false,
  "lanes": {
    "ac": "X... .... X... ....",
    "bd": "X... x... X... x...",
    "sd": ".f.. x... .... x...",
    "lt": ".... .... .... ....",
    "mt": ".... .... .... ....",
    "ht": ".... .... .... ....",
    "rs": ".... .... .... ....",
    "cp": ".... .... .... ....",
    "ch": "x.x. x.x. x.x. x.x.",
    "oh": ".... .... .... ....",
    "cc": [".", 4, ".", ".", ".", ".", ".", ".", ".", ".", ".", ".", ".", ".", ".", "."],
    "rc": ".... .... .... ...."
  }
}
```

909, version 1 (steps 1 and 2 of 16):

```json
{
  "openrb338": "pattern", "version": 1, "device": "909", "length": 16, "shuffle": false,
  "steps": [
    {"ac": true, "bd": "high", "sd": "off", "lt": "off", "mt": "off", "ht": "off", "rs": "off", "cp": "off", "ch": "low", "oh": "off", "cc": "off", "rc": "off"},
    {"ac": false, "bd": "off", "sd": "flam", "lt": "off", "mt": "off", "ht": "off", "rs": "off", "cp": "off", "ch": "off", "oh": "off", "cc": 4, "rc": "off"}
  ]
}
```

What changes from version 1 to version 2:
1. "version" goes from 1 to 2. Paste reads only version 2 (decided, see below); a version 1 text is refused with "version 1 is not supported (this program reads version 2)".
2. 303 steps: 16 objects become 16 tokens. "gate": "pause" becomes the leading "." of the token. "up"/"down"/"accent"/"slide" become "^"/"v"/"!"/"~". The note names stay.
3. Drum steps: 16 step objects of 12 keys become 12 lanes of 16 characters (rows become instrument lanes, as the pattern editors draw them). The lane keys are the version 1 keys.
4. 909 values: "off"/"low"/"high"/"flam" become "."/"x"/"X"/"f". The 909 accent: true (byte 2) becomes "X"; byte 1 (no name in version 1) becomes "x".
5. 808 values: false/true become "."/"x".
6. The number fallback:
   - version 1 put a number in any field;
   - version 2 puts a number in a lane list for a drum byte above 3;
   - a 303 tone above 12 goes in the 303 step object.
   - The 303 flag bytes become bits (true/false only). This matches what a song file can hold. Copy writes a link flag byte above 1 as set. Only a version 1 paste of a hand-written number could have put such a byte into the engine. (Side finding: document.rs line 287 stores those link bytes into rbs::Step303 unmasked, so a version 1 paste of "slide": 3 followed by Save sets the accent bit as well. Version 2 can no longer produce such a byte.)
7. New: the optional "$schema"; a bare pattern object (from a song document) pastes too; the 303 step object has "bits" (the flag bits 5..7, kept in songs; always 0 from the engine).
8. Unchanged: "openrb338": "pattern", "device", "length" (a paste refuses a length outside 1..16, a copy writes any byte), "shuffle", any JSON layout, unknown keys refused, and the last of a duplicate key wins.

### 5. Decided

- Paste reads version 1: no. The user decided (2026-11-30, relayed by the supervisor): "no backward compatibility is needed for clipboard schema". Paste reads only version 2, and there is no version 1 reader. The version 1 parser and its tests are replaced.

### 6. Open questions, each with a recommendation

1. The 303 step token. Recommended: `["."] NOTE [^][v][!][~]`, as above ("C^!~", ".G", "."). Alternatives:
   - (b) letter flags "C#uas" (u up, d down, a accent, s slide). This is harder to read next to the note letters.
   - (c) "+"/"-" for up/down ("E-" reads like a tracker or a flat).
   - Also recommended: on reading, accept flat names (Db, Eb, Gb, Ab, Bb) as aliases; the writer writes sharps.
2. The 909 characters. Recommended: one alphabet for both drums, "." 0, "x" 1, "X" 2, "f" 3, with the AC lane using it too ("X" is the panel's accent "on" byte 2, and "x" is byte 1, which 288 corpus steps hold). Alternatives:
   - (b) digits "0123";
   - (c) "." "o" "O" "f";
   - (d) a separate AC alphabet where "x" means 2. This is not one-to-one with byte 1, so it would need a fallback.
3. How song-track events are written. Recommended: `[POSITION, CONTROL, VALUE]` arrays in file order, with POSITION "bar.step" (1-based bar, step 1..16, a trailing "+" for the odd 32nd, which 42 percent of events have). Alternatives:
   - (b) objects {"at": "5.1", "cutoff": 64}. These are longer, and JSON object order is not guaranteed, but the file order of events at one position matters for byte identity.
   - (c) position "bar.step.half" ("5.3.2") or plain 32nds.
   - (d) group the events per bar.
4. How raw and unknown data is kept. Recommended: one top-level "raw" section of byte patches `[offset, "hex"]` per chunk against what from-json builds from the named fields, plus "trailers" and "chunks" (unknown RB40 chunks with their index), all in lowercase hex. Alternative: (b) each chunk's whole raw body in base64. That is simpler, but it puts every chunk's whole body into every document (the USRI alone is 712 bytes, the 909 6239), duplicates the named fields, and leaves it unclear which one wins when an agent edits a field.
5. The song text's line breaks. ReBirth's line break is CR (0x0d); 6 third-party songs hold CR LF, and none holds a lone LF. Recommended: swap them, CR written as "\n" and LF as "\r", so an agent writes "\n" and the mapping stays one-to-one. Alternative: (b) verbatim (CR is "\r"). Agents will write "\n" and get an LF that ReBirth does not break on.
6. Steps and lanes shorter than 16. Recommended: from-json refuses anything but exactly 16 steps/characters (spaces aside), naming the count, because a miscount is otherwise silent. Alternative: pad with off/"." to 16.
7. Empty patterns in to-json output. Recommended: write every pattern, an all-default one as {}, and inside a pattern always write all 16 steps and all 12 lanes, so a complete document merged onto any song gives itself. Alternative: omit empty patterns (smaller, but then --merge-onto keeps the base's pattern there).
8. Where the shared module lives. Recommended: a module `json` in crates/rbs (both orb-cli and orb-ui depend on rbs; it moves serde_json from dev- to normal dependency), with the schemas under `schema/` at the repository root (song-v1.json, pattern-v2.json), published with the site under /schema/.
9. Mixer channel "enabled" (the channel's on switch, not automatable) is kept as "enabled": bool, matching the devices' "enabled". The alternative is "mute" (inverted), which reads more musically but differs from every other on/off.
10. A 1.x song in to-json. Recommended: written as the 4.2 song orb would save ("rbs_version": "4.2"), so from-json writes a 4.2 file whose render hashes as the original's (criterion 2).

## Format review, round 1: the user's answers (2026-11-30, relayed by the supervisor)

- **New goal.** "it's not a goal to produce byte-matching rbs files, they only need to sound the same and have all the observable metadata intact."
  - Criterion 2 is rewritten to match: the render hash plus orb info.
  - The description's "Lossless" bullet (everything rbs::Song holds, raw bytes) is superseded by this goal.
- **Clipboard compatibility.** "no backward compatibility is needed for clipboard schema": Paste reads only the new format.
- **Schema names.**
  - The clipboard schema is a new family, so it is pattern-v1.json, not pattern-v2.json.
  - The clipboard drops "openrb338" and "version". A required "$schema" identifies the document and its version.
- **Section 6 of the first proposal:**
  1. 303 token: as proposed.
  2. Drum alphabet: as proposed.
  3. Events: file order, or a better form if ReBirth's order at one position is not audible.
  4. Raw data: see Q4.
  5. Line breaks: "\n" in JSON, CR in the file.
  6. Exactly 16 steps or characters.
  7. Write every pattern.
  8. The module in crates/rbs, the schemas in schema/.
  9. "enabled".
  10. A 1.x song becomes 4.2.
- **The loop (decided).** It uses the event POSITION syntax ("start": "5.1", "end": "13.1", "+" for the odd 32nd). A tick suffix is added only if a song needs a point finer than a 32nd; none does (Q1).

## Format review, round 2: the revised proposal (2026-11-30)

### Evidence

Two read-only Python scripts survey the songs:
- scratch/scan2.py: every byte kind;
- scratch/scan3.py: the odd values in detail.

They ran over tests/songs (169 RBS 4.x songs, 99 024 events) and ~/rb-songs/songs (5266 RBS 4.x songs, 16 105 811 events). Engine facts are cited from orb-engine (which reproduces the DLL; addresses in its comments) and docs/song_load.md / docs/initial_investigation.md.

#### Q1. The loop

**What the engine does.**
- GLOB loop start and end are ticks (768 a bar). The exe passes them on unscaled: msg 36 bytes 12..19, msg 35 ids 12 and 16 (`sub_1001C000`, `sub_1001C050`; docs/song_load.md section 3; section 8, "the loop points (already in ticks)").
- The DLL wraps at the exact loop-end tick: `pos += loopStart - loopEnd` at 0x1001F135, and chases every track to loopStart (docs/initial_investigation.md, the frame pseudocode near 0x1001F135).
- The export renders exactly loopStart..loopEnd.

So a loop point that is not a whole bar is audible. It sets where the loop wraps and the length of `orb render`.

**Resolution.**
- All 169 corpus songs have whole-bar loop points.
- One third-party song does not: propellerheads.se/2001/4/foulalander-flame.rbs.
  - Start 185856 = bar 243 exactly, so "243.1".
  - End 219456 = 285 * 768 + 576. 576 ticks = 24 32nds, so "286.13".
  - It is in song mode with the loop off, so the odd end changes the export range (and the loop display), not the playback.
- No loop point in either set is finer than a 32nd (all are multiples of 24 ticks). The position syntax covers them, and no tick suffix is needed.
- to-json refuses a loop point finer than a 32nd, naming the tick. No song has one.

The fallback object goes. The loop is {"on": bool, "start": POSITION, "end": POSITION}, as decided.

#### Q2. The 303 step object fallback: drop it

**Tone 13..255.**
- The load copies the tone unchanged (`sub_434309`, docs/song_load.md 4.6; orb `load.rs:340`).
- The note-on uses it only in `semis = (int16)(note + 12*up - 12*down)` (0x10023E61, orb `tb303.rs:443`).
- The pitch is `((tune + semis) * 64 + 3072) * 16` (`tb303.rs:474`), and the phase increment is `PITCH[pitch >> 4]` from a 6144-entry table (`tb303.rs:496`, `tables/mod.rs:42`).

So tones 13..23 play as higher pitches (13 is C# above C'). A tone of 13..24 without "up" plays exactly as tone - 12 with "up". A higher tone indexes past the table once tune + semis reaches 48. That reads beyond the table in the original, and in orb I expect an out-of-bounds panic [G, read from the code, not run]. No song in either set has a tone above 12.

Proposed:
- The token has no fallback.
- to-json writes a tone of 13..24 without "up" as (tone - 12) + "^", which plays the same.
- to-json refuses any other tone above 12, naming the step. No song has one.
- from-json takes only C..C'.

**Flag bits 5..7.**
- The load drops them: `sub_434309` normalizes bits 0..4 to 0/1 and ignores the rest (orb `load.rs:333`, "the bits above 4 are dropped").
- No song in either set has one.
- Not observable, so not written.

**A pause that keeps a note ('.G').** This stays, because it is audible.
- The note-on of a rest step still sets the pitch, the slide flag and the accent coefficients; only the gate stays closed (0x10023CD4, `tb303.rs:437`).
- A following slide therefore glides from that pitch.
- 2 250 corpus steps and 877 590 third-party steps are such pauses.

#### Q3. Drum bytes

**808.**
- The load reads every step byte, the accent included, as `raw != 0` (`sub_432F8D`, docs/song_load.md 4.7). Any nonzero byte plays as 1.
- One third-party step holds a byte above 1.
- The 808 lane is "." and "x" only. to-json writes any nonzero byte as "x", and from-json refuses "X", "f" and the others on an 808 lane.

**909 drum lanes.** The step function (0x1002AAC0, orb `tr909.rs:687..770`) plays:
- 0: nothing.
- 1: a hit at x0.8.
- 2: a hit at x2.0.
- 3: a hit at x0.8 plus the flam retrigger (x1.5).
- 4: a hit at x2.0 plus the flam retrigger.
- 5..255: no main hit, only the flam retrigger (the main pass skips them, `_ => continue`; the flam pass takes every value above 2).

So 1 and 2 differ (x0.8 against x2.0), 4 is a sound of its own (a high flam), and every byte from 5 up plays the same.

Counts:
- byte 4: 1 step (DJFranklin-Confusion.rbs);
- byte 32: 466 steps;
- byte 0..3: all others.

Proposed alphabet (an extension of the approved one, all audible):

| Character | Byte | Sound |
|---|---|---|
| "." | 0 | off |
| "x" | 1 | low |
| "X" | 2 | high |
| "f" | 3 | low flam |
| "F" | 4 | high flam |
| "g" | 5 (any byte 5..255) | the flam retrigger alone, a "ghost" |

The panel and the 909 editor draw 4 and up as flam. The list fallback goes from the drum lanes.

**909 AC lane.**
- The accent is `f32(AC * accent_level * 0.03125 + 1)` (0x1002ACAF, `tr909.rs:427`), linear in the byte, so every value sounds different.
- Counts: byte 1 in 288 corpus and 265 third-party steps; byte 32 in 42 third-party steps; every other step is 0 or 2.
- "." 0, "x" 1, "X" 2. A lane holding another byte keeps the list form ([".", 32, ...]) on this one lane, the 909 AC. Mapping it would change the sound.

**Pattern flags.**
- "shuffle": the step functions test `!= 0` (`tr909.rs:697`), so a byte above 1 is written as true. That happens in one song, love_sees_no_colour.rbs: two 909 patterns with shuffle 32.
- "length" stays a number. The same song has length 32 on those two patterns, which changes the step period (48 * len), so it is audible.
  - The song document takes 1..255.
  - The clipboard and the pattern editors keep 1..16.

#### Q4. Raw data: drop it

What each kind of raw byte holds, and whether anything observable reads it:

| Kind | Corpus | Third-party | Read by anything observable? |
|---|---|---|---|
| HEAD signature, byte 8, reserved 138.., copyright tail | 0 | 0 | No. The copyright is not read by the exe (docs/song_load.md 13, the peeks at 0x434B26 and 0x434ECC read only the magic and version); orb info shows the string up to its zero. |
| GLOB reserved 483..511 | 17 songs | 4620 | No. The parse `sub_433F96` reads GLOB 0..14, the three strings and 482 only (docs/song_load.md 3). |
| GLOB / USRI string tails after the zero | 0 | 0 | No. |
| USRI 544..711 | 169 | 5256 | No. The reader `sub_434955` copies only the three strings and the show-on-open byte. |
| MIXR reserved 3..15 | 0 | 0 | No. |
| MIXR channel bytes 5..11 of a 4.0 file | 0 | 7 songs | Yes (the PCF and comp flags), but the 4.0 converter (0x4352C0, orb `load.rs:268`) turns them into the comp and PCF ids. Those are named fields. |
| DELY/PCF/DIST reserved | 0 | 0 | No. |
| COMP bytes 3..7 (7f 00 00 00 00) | 165 | 1180 | No. The payload's bytes 3, 4 are the exe's own 127, 0 (`sub_42314F`, docs/song_load.md 4.5). |
| 808 byte 29, 909 byte 30 | 11 / 169 | 84 / 109 values | No. Payload bytes 29..31 / 30..32 are 0 (docs/song_load.md 4.7, 4.8). |
| Track trailers | 0 | 0 | No. |
| Unknown RB40 chunks | 0 | 0 | No (tools/rbs.py refuses one, and no song failed). |
| Events the exe drops: unnamed controllers or values out of range | 0 | 4255 events | No. `sub_42FCE5` / `sub_42FD00` drop them (docs/song_load.md 5). |
| Events at bar 1001 or later (position 32000 and up) | 627 | 68 192 | Not heard (`sub_42FD60` drops them). orb info's last event counts them today (below). |
| GLOB vintage byte 2 or 3 in a 4.1 file | 0 | 19 | Not heard (the exe sends 0 before 4.2, `load.rs:262`). orb info shows "vintage" for them today (below). |

Nothing observable depends on raw data, so the "raw" section, "rbs_version" and the numeric controller fallback in tracks all go.

The one kind that matters, the 4.0 mixer flags, is carried by converting the song the way the exe's load does. **to-json writes the song as the engine holds it after the load**, which is what the original's Save of the opened song would write:
- the device parameters and patterns from `orb_engine::load::convert`, with the 4.0 mixer conversion, the 4.1 channels all enabled, the vintage byte 0 before 4.2, and the pre-4.2 808 tom tuning `v/2 + 32` (`sub_432E1B`);
- the events the exe accepts, at the positions it gives them, from `orb_engine::load::track_batches`. Note: after a dropped tick the exe does not advance the running position (docs/song_load.md 5), so the later events' real positions differ from a naive sum.

A 1.x song takes the same path through `load_1x`.

**Side effects worth knowing.**
- The 909 pattern-mode mid_tom_decay is the low tom's (OB-1, 0x433558): the JSON shows what plays, and editing mid_tom_decay has an effect only through song-track events. docs/song_json.md says so.
- The text: from-json writes each "\n" as CR (decided). 6 third-party songs hold CR LF; orb info shows both as one line break (`info.rs:56`), so they come back as CR. ReBirth's reader adds an LF after every CR (`sub_465D8D`, 0x465DDA), so those 6 songs also lose an extra LF in ReBirth's dialog.

**Two orb info misreports block criterion 2 as written.** orb info, not the conversion, is wrong in both:
1. It shows "vintage" for the 19 RBS 4.1 songs whose GLOB[482] is 2 or 3, which play the ReBirth 2.0 sound (`info.rs:151` reads the byte for every version; the exe sends 0 before 4.2).
2. Its last event (last_event_bar / last_event_tick, `info.rs:153`) counts events past bar 1000 and sums positions naively. The engine drops those events. The 1.x branch already uses the engine's lists (`info.rs:198`).

Recommendation: a separate bug task, a dependency of this one, so that orb info reports both as the engine reads them. Criterion 2 then compares orb info whole, the format version aside. To be created when the user agrees.

**Another finding for a separate bug task.** By reading `tb303.rs:494..496` (not run), a 303 tone of about 36 or more (tune + up) indexes past the 6144-entry pitch table, which I expect to panic. Two ways in:
- a crafted .rbs;
- today's clipboard version 1, which takes "note": 200.

The new token closes the clipboard path, but not the file path.

#### Event order (section 6 point 3)

- In both sets, no track goes back in position, and none has the same position and controller twice: 0 of 16 204 835 events.
- The DLL's insert (`sub_10014750`, 0x10014794..0x10014820; docs/song_load.md 12.6) keeps each track sorted by tick and holds at most one node per (tick, controller). A repeated pair takes the last value, and a new controller at a tick goes before those already there, so a tick's events come out reversed from the file anyway.
- So the state a tick leaves is one value per controller. I know of no setParam that reads another controller's value at the same tick [G]. The render-hash test over all 5435 songs checks this, since from-json writes a canonical order.

Proposed: a track is an object keyed by POSITION, each value an object of CONTROL: VALUE.
- Positions are unique by construction, and so are the controllers at one position.
- The writer sorts by position. from-json writes each position's controllers in id order.
- A repeated key is refused (a strict reader, not serde's last-wins).
- It is shorter than the arrays, and a bar's changes read together.

### Decided: identification by "$schema"

Both documents drop "openrb338" and "version" and require "$schema":
- the song: https://pingw33n.github.io/OpenRB-338/schema/song-v1.json
- the clipboard: https://pingw33n.github.io/OpenRB-338/schema/pattern-v1.json

How the URL is matched:
- A reader matches the exact URL.
- For the prefix …/schema/song-v / …/schema/pattern-v with another number, it says "song-vN / pattern-vN is not supported (this program reads v1)".
- Any other value is "not an OpenRB-338 document".

I see no reason against it. Editors and JSON Schema tools read "$schema" from instance documents this way. The only cost is that a hand-written document must carry the long URL, and the error message gives it.

**Paste.** Paste takes either of two forms:
- a pattern-v1 document whose "device" fits the target;
- a bare pattern object with no "$schema", meaning one copied out of a song document's "patterns". It is recognized by having "steps" (303) or "lanes" (808/909), and pastes into the target row if it is valid for that device.

Any other text gives "The clipboard holds no pattern".

### 1. The song document (song-v1.json): schema outline

```
{
  "$schema": "https://pingw33n.github.io/OpenRB-338/schema/song-v1.json",   required
  "info": {                             orb info's song information
    "title": str (<=40), "text": str (<=400, "\n" = line break, written as CR),
    "web_page": str (<=100), "show_on_open": bool, "copyright": str (<=128)
  },
  "mod": { "name": str (<=64, default "Standard ReBirth"), "ftp": str, "www": str },
  "global": {
    "mode": "pattern" | "song",
    "tempo": number,                    BPM, at most 3 decimals
    "shuffle": 0..127,
    "vintage": bool,                    false = ReBirth 2.0 sound
    "loop": { "on": bool, "start": POSITION, "end": POSITION }
  },
  "mixer": {
    "master": 0..127,
    "comp": "off"|"master"|"303-1"|"303-2"|"808"|"909",
    "pcf":  "off"|"303-1"|"303-2"|"808"|"909",
    "channels": { "303-1"|"303-2"|"808"|"909": {
        "enabled": bool, "level", "pan" (64 center), "delay_send", "dist": bool } }
  },
  "effects": {
    "delay": { "enabled", "steps": 1..32, "mode": "triplets"|"sixteenths", "feedback", "pan" },
    "pcf":   { "enabled", "frequency", "resonance", "amount", "wave", "decay",
               "mode": "bandpass"|"lowpass" },
    "dist":  { "enabled", "amount", "shape" },
    "comp":  { "enabled", "amount", "threshold" }
  },
  "devices": {                          the pattern-mode settings
    "303-1"|"303-2": { "enabled", "pattern": "A1".."D8", "waveform": "saw"|"square",
                       "tune", "cutoff", "resonance", "env_mod", "decay", "accent" },
    "808": { "enabled", "pattern", + the 27 knobs of TR808_PARAMS[2..] },
    "909": { "enabled", "pattern", + the 28 knobs of TR909_PARAMS[2..] }
  },
  "patterns": { "303-1"|"303-2"|"808"|"909": { "A1".."D8": PATTERN } },
  "song": {                             the song tracks
    "mixer"|"303-1"|"303-2"|"808"|"909"|"delay"|"dist"|"pcf"|"comp":
      { POSITION: { CONTROL: VALUE, ... }, ... }
  }
}
```

Gone from the first proposal: "openrb338", "version", "rbs_version", "raw", the loop fallback, and the event arrays.

**POSITION** is "bar.step" (a 1-based bar, step 1..16), with "+" for the second 32nd of the step. The engine tick = ((bar-1)*32 + (step-1)*2 + plus) * 24.

**CONTROL** is a name:
- on a device track, the device's names ("pattern", "enabled", "cutoff"...);
- on the mixer track, "comp", "pcf" and "<channel>.level|pan|delay_send|dist".

A track holds only the events the engine accepts, so every control has a name and every value is in range.

**Knobs** are numbers 0..255. A byte above 127 reaches the engine unchanged (docs/song_load.md 8).

**Named switches** take their number for a byte outside the names. The DLL reads them as they are (docs/song_load.md 8, OB-23), so the number can be audible:
- the 303 waveform and the delay mode play `!= 0`;
- the PCF mode plays `== 1`;
- a pattern-mode comp id outside 0..5 (877 third-party songs hold 33..127) routes no compressor, but the mixer update leaves it in the stack word the PCF reads with an unlisted wave (0x10012C3A; docs/initial_investigation.md, the PCF block, task-072).

Each switch's number is kept rather than mapped.

**Defaults and merging** are as in round 1. to-json writes every key and every pattern, an empty one as {}. A partial document fills omitted keys from Song::empty or from --merge-onto. A given pattern or track replaces the whole one.

### 2. The song document: a sample

The other 31 patterns of each device are left out here; to-json writes them, as {} when empty.

```json
{
  "$schema": "https://pingw33n.github.io/OpenRB-338/schema/song-v1.json",
  "info": {
    "title": "Acid Sketch",
    "text": "Eight bars of acid.\nMade with orb.",
    "web_page": "",
    "show_on_open": false,
    "copyright": "(c)1997 Propellerhead Software, all rights reserved"
  },
  "mod": {"name": "Standard ReBirth", "ftp": "", "www": ""},
  "global": {
    "mode": "song",
    "tempo": 128.5,
    "shuffle": 40,
    "vintage": false,
    "loop": {"on": true, "start": "1.1", "end": "9.1"}
  },
  "mixer": {
    "master": 110,
    "comp": "master",
    "pcf": "off",
    "channels": {
      "303-1": {"enabled": true, "level": 100, "pan": 64, "delay_send": 30, "dist": false},
      "303-2": {"enabled": true, "level": 90, "pan": 40, "delay_send": 0, "dist": true},
      "808": {"enabled": true, "level": 110, "pan": 64, "delay_send": 0, "dist": false},
      "909": {"enabled": true, "level": 100, "pan": 80, "delay_send": 10, "dist": false}
    }
  },
  "effects": {
    "delay": {"enabled": true, "steps": 3, "mode": "sixteenths", "feedback": 60, "pan": 64},
    "pcf": {"enabled": false, "frequency": 64, "resonance": 20, "amount": 64, "wave": 0,
            "decay": 64, "mode": "lowpass"},
    "dist": {"enabled": true, "amount": 70, "shape": 0},
    "comp": {"enabled": true, "amount": 64, "threshold": 64}
  },
  "devices": {
    "303-1": {"enabled": true, "pattern": "A1", "waveform": "saw",
              "tune": 64, "cutoff": 40, "resonance": 90, "env_mod": 70, "decay": 50, "accent": 80},
    "303-2": {"enabled": true, "pattern": "A1", "waveform": "square",
              "tune": 64, "cutoff": 60, "resonance": 60, "env_mod": 40, "decay": 70, "accent": 60},
    "808": {"enabled": true, "pattern": "A1",
            "accent_level": 100, "bass_level": 120, "bass_tone": 64, "bass_decay": 90,
            "snare_level": 100, "snare_tone": 64, "snare_snappy": 64,
            "low_tom_level": 100, "low_tom_tuning": 64, "low_tom_selector": 0,
            "mid_tom_level": 100, "mid_tom_tuning": 64, "mid_tom_selector": 0,
            "hi_tom_level": 100, "hi_tom_tuning": 64, "hi_tom_selector": 0,
            "rim_shot_level": 100, "rim_shot_selector": 0, "clap_level": 100, "clap_selector": 0,
            "cow_bell_level": 100, "cymbal_level": 100, "cymbal_tone": 64, "cymbal_decay": 64,
            "open_hihat_level": 100, "open_hihat_decay": 64, "closed_hihat_level": 100},
    "909": {"enabled": true, "pattern": "A1",
            "accent_level": 100, "bass_level": 120, "bass_tune": 64, "bass_attack": 64,
            "bass_decay": 80, "snare_level": 100, "snare_tune": 64, "snare_tone": 64,
            "snare_snappy": 64, "low_tom_level": 100, "low_tom_tune": 64, "low_tom_decay": 64,
            "mid_tom_level": 100, "mid_tom_tune": 64, "mid_tom_decay": 64,
            "hi_tom_level": 100, "hi_tom_tune": 64, "hi_tom_decay": 64,
            "rim_shot_level": 100, "clap_level": 100, "hihat_level": 100,
            "closed_hihat_decay": 40, "open_hihat_decay": 80, "crash_level": 100,
            "crash_tune": 64, "ride_level": 100, "ride_tune": 64, "flam_interval": 30}
  },
  "patterns": {
    "303-1": {
      "A1": {"length": 16, "shuffle": false,
             "steps": ["C", "C^!", ".", "D#~", "D#", ".G", "F!", "G~",
                       "C'", ".", "A#v", "A#", "C!", ".", "G^~", "F"]},
      "A2": {}
    },
    "303-2": {
      "A1": {"length": 8, "shuffle": true,
             "steps": ["Cv!", ".", "Cv", ".", "D#v", ".", "Cv~", "G",
                       ".", ".", ".", ".", ".", ".", ".", "."]}
    },
    "808": {
      "A1": {"length": 16, "shuffle": false, "lanes": {
        "ac": "x... .... x... ....",
        "bd": "x... x... x... x...",
        "sd": ".... x... .... x...",
        "lt": ".... .... .... ....",
        "mt": ".... .... .... ....",
        "ht": ".... .... .... ....",
        "rs": ".... .... .... ..x.",
        "cp": ".... .... .... ....",
        "cb": ".... .... .... ....",
        "cy": ".... .... .... ....",
        "oh": "..x. ..x. ..x. ..x.",
        "ch": "x.x. x.x. x.x. x.x."
      }}
    },
    "909": {
      "A1": {"length": 16, "shuffle": false, "lanes": {
        "ac": "X... .... X... ....",
        "bd": "X... x... X... x..x",
        "sd": ".... x... .... f...",
        "lt": ".... .... .... ....",
        "mt": ".... .... .... ....",
        "ht": ".... .... .... ....",
        "rs": ".... .... .... ....",
        "cp": ".... X... .... F...",
        "ch": "xxXx xxXx xxXx xxXx",
        "oh": ".... .... .... ....",
        "cc": "X... .... .... ....",
        "rc": ".... .... .... ...."
      }}
    }
  },
  "song": {
    "mixer": {
      "1.1": {"303-1.level": 100},
      "5.1": {"303-1.level": 80},
      "7.1": {"comp": "808"}
    },
    "303-1": {
      "1.1": {"enabled": true, "pattern": "A1"},
      "3.1": {"cutoff": 40},
      "3.5": {"cutoff": 52},
      "3.9+": {"cutoff": 64},
      "4.1": {"cutoff": 80},
      "5.1": {"pattern": "A2"}
    },
    "303-2": {"1.1": {"enabled": false, "pattern": "A1"}, "5.1": {"enabled": true}},
    "808": {"1.1": {"enabled": true, "pattern": "A1"}},
    "909": {"1.1": {"enabled": true, "pattern": "A1"}, "8.1": {"enabled": false}},
    "delay": {"1.1": {"enabled": true}, "5.1": {"steps": 6}},
    "dist": {},
    "pcf": {},
    "comp": {}
  }
}
```

A pattern set to merge is a partial document, for example:

```json
{"$schema": "https://pingw33n.github.io/OpenRB-338/schema/song-v1.json",
 "patterns": {"303-1": {"B1": {"steps": ["C", ".", "C'^!", ".", ".", ".", ".", ".",
                                         ".", ".", ".", ".", ".", ".", ".", "."]}}}}
```

### 3. The shared pattern object

pattern-v1.json $defs; song-v1.json uses them with $ref.

```
PATTERN (303)  = { "length": 1..16 (song: 1..255; default 16), "shuffle": bool (default false),
                   "steps": [ exactly 16 STEP303 ] (default 16 x ".") }
PATTERN (drum) = { "length", "shuffle",
                   "lanes": { LANE_NAME: LANE } (an omitted lane is all off) }
```

**STEP303** is `["."] NOTE [^][v][!][~]`, or "." alone. There is no object fallback.
- NOTE is C C# D D# E F F# G G# A A# B C'.
- "^" is up an octave, "v" down an octave, "!" accent, "~" slide.
- A leading "." means pause, and the pause keeps its note and flags (audible, Q2).

**LANE** is a string of exactly 16 characters (spaces ignored; the writer groups them by 4).
- 808 lanes are ac bd sd lt mt ht rs cp cb cy oh ch, with "." off and "x" on.
- 909 lanes are ac bd sd lt mt ht rs cp ch oh cc rc:
  - the drums use "." "x" "X" "f" "F" "g" (off, low, high, low flam, high flam, flam only);
  - the AC lane uses "." "x" "X" (bytes 0, 1, 2), plus a list of 16 items (characters or numbers 0..255) only when it holds another byte (42 third-party steps).

### 4. The clipboard document (pattern-v1.json)

```
{
  "$schema": "https://pingw33n.github.io/OpenRB-338/schema/pattern-v1.json",  required, identifies it
  "device": "303" | "808" | "909",      required ("303" pastes into either 303)
  "length", "shuffle", "steps" | "lanes"   exactly PATTERN of section 3, length 1..16
}
```

Dropping "$schema" and "device" leaves the song's pattern object. A bare pattern object (no "$schema") pastes into the target row.

**303, new:**

```json
{
  "$schema": "https://pingw33n.github.io/OpenRB-338/schema/pattern-v1.json",
  "device": "303",
  "length": 16,
  "shuffle": false,
  "steps": ["C!", ".C'v~", "C", ".", "D#~", "D#", ".", "G!",
            "F", ".", "C^", ".", "A#~", "A#", "C!", "."]
}
```

**303, today's version 1** (steps 1 to 3 of 16):

```json
{
  "openrb338": "pattern",
  "version": 1,
  "device": "303",
  "length": 16,
  "shuffle": false,
  "steps": [
    {"note": "C", "slide": false, "accent": true, "up": false, "down": false, "gate": "note"},
    {"note": "C'", "slide": true, "accent": false, "up": false, "down": true, "gate": "pause"},
    {"note": "C", "slide": false, "accent": false, "up": false, "down": false, "gate": "note"}
  ]
}
```

**808, new:**

```json
{
  "$schema": "https://pingw33n.github.io/OpenRB-338/schema/pattern-v1.json",
  "device": "808",
  "length": 12,
  "shuffle": true,
  "lanes": {
    "ac": "x... .... .... ....",
    "bd": "x... ..x. x... ....",
    "sd": ".... x... .... ....",
    "lt": ".... .... .... ....",
    "mt": ".... .... .... ....",
    "ht": ".... .... .... ....",
    "rs": ".... .... .... ....",
    "cp": ".x.. .... .... ....",
    "cb": ".... .... .... ....",
    "cy": ".... .... .... ....",
    "oh": ".... .... ..x. ....",
    "ch": "x.x. x.x. x... ...."
  }
}
```

**808, today's version 1** (steps 1 and 2 of 16):

```json
{
  "openrb338": "pattern", "version": 1, "device": "808", "length": 12, "shuffle": true,
  "steps": [
    {"ac": true, "bd": true, "sd": false, "lt": false, "mt": false, "ht": false, "rs": false, "cp": false, "cb": false, "cy": false, "oh": false, "ch": true},
    {"ac": false, "bd": false, "sd": false, "lt": false, "mt": false, "ht": false, "rs": false, "cp": true, "cb": false, "cy": false, "oh": false, "ch": false}
  ]
}
```

**909, new:**

```json
{
  "$schema": "https://pingw33n.github.io/OpenRB-338/schema/pattern-v1.json",
  "device": "909",
  "length": 16,
  "shuffle": false,
  "lanes": {
    "ac": "X... .... X... ....",
    "bd": "X... x... X... x...",
    "sd": ".f.. x... .... x...",
    "lt": ".... .... .... ....",
    "mt": ".... .... .... ....",
    "ht": ".... .... .... ....",
    "rs": ".... .... .... ....",
    "cp": ".... F... .... ....",
    "ch": "x.x. x.x. x.x. x.x.",
    "oh": ".... .... .... ....",
    "cc": "g... .... .... ....",
    "rc": ".... .... .... ...."
  }
}
```

**909, today's version 1** (steps 1 and 2 of 16):

```json
{
  "openrb338": "pattern", "version": 1, "device": "909", "length": 16, "shuffle": false,
  "steps": [
    {"ac": true, "bd": "high", "sd": "off", "lt": "off", "mt": "off", "ht": "off", "rs": "off", "cp": "off", "ch": "low", "oh": "off", "cc": 4, "rc": "off"},
    {"ac": false, "bd": "off", "sd": "flam", "lt": "off", "mt": "off", "ht": "off", "rs": "off", "cp": "off", "ch": "off", "oh": "off", "cc": "off", "rc": "off"}
  ]
}
```

**What changes from today's version 1:**
1. **Identification.** "openrb338" and "version" are replaced by a required "$schema" (pattern-v1.json). Paste reads only the new form (decided); a version 1 text gives "The clipboard holds no pattern".
2. **303 steps.** 16 objects become 16 tokens: "gate": "pause" becomes the leading "."; up, down, accent and slide become "^", "v", "!" and "~".
3. **Drum steps.** 16 step objects become 12 lanes of 16 characters, with the same keys.
4. **909 values.** "off", "low", "high" and "flam" become ".", "x", "X" and "f". The two byte values version 1 had no word for get one: "F" (4, the high flam) and "g" (5 and up, the flam alone). AC true (2) becomes "X", and AC byte 1 becomes "x".
5. **808 values.** false and true become "." and "x".
6. **Numbers.** Version 1 took a number in any field. The new form takes one only in a 909 AC list. A 303 tone above 12, a 303 flag byte above 1, an 808 byte above 1 and a 909 drum byte above 4 are not written as such: Copy writes the value that plays the same (Q2, Q3).
7. **New.** A bare pattern object from a song document pastes.
8. **Unchanged.** "device", "length" 1..16, "shuffle", any JSON layout, and the refusal of unknown keys. A duplicate key is now refused.

### 5. Criterion 2 (rewritten)

orb to-json then orb from-json gives, for every song of the corpus (tests/refs/manifest.json, RBS 4.x and 1.x) and, with ORB_THIRDPARTY_SONGS_DIR set, every third-party song, an RBS 4.2 song with two properties:
- its orb render hashes as the original's;
- its orb info output is the same in every field but the format version.

The counts go in the notes. This depends on the orb info fix proposed in Q4.

### 6. Open points for the user

1. **The orb info fix.** Create the orb info bug task (vintage of 4.1 songs, the last event past bar 1000), as a dependency of this task? Recommended: yes.
2. **The pitch-table bug.** Create the bug task for the 303 pitch-table index (a tone of 36 or more)? Recommended: yes, as a separate bug.
3. **The 909 extension.** Accept "F" (high flam, byte 4) and "g" (flam only, bytes 5..255) in the approved 909 alphabet? Recommended: yes, since both are audible and distinct. The alternative is the list fallback on every lane.
4. **The event form.** Accept the position-keyed track objects (section 1) instead of the arrays? Recommended: yes.

## Format review, round 2: the user's answers (2026-11-30, relayed by the supervisor)

The user accepted all four open points of round 2:
1. The orb info bug is filed as task-334, and task-319 depends on it. The dependency is added after the rebase: task-334 is not in this worktree's base yet.
2. The pitch-table bug is filed as task-335.
3. The 909 alphabet adds "F" (byte 4, high flam) and "g" (bytes 5..255, flam only).
4. Song tracks are objects keyed by position.

The format of round 2 is approved (criterion 1).

Still open with the user: whether every pattern in a song document carries "$schema". Until the user answers, the bare-object paste stays as proposed.

Implementation waits for task-334 to merge. The supervisor resumes this task with the new main sha to rebase onto.

## Implementation (2026-11-30, rebased on 1cad627)

### Code
- **crates/rbs/src/json.rs**, the shared module (rbs gains serde and serde_json as dependencies).
  - The song document: `song_to_json`, `song_from_json(text, base)` and `default_song`, which is the engine constructor's new song (docs/song_load.md 4.9).
  - The pattern object: `step_token` / `parse_step`, the lanes, `read_303` / `read_drum`.
  - The clipboard document: `clipboard_text` and `read_clipboard`, which reads a pattern-v1 document or a bare object with "steps"/"lanes" for the target row.
  - `parse_strict` refuses a key written twice, through a serde visitor.
  - `track_range` gives the exe's ranges.
  - Every error is a JSON pointer plus a reason.
- **crates/orb-cli/src/songjson.rs**.
  - `engine_view` builds the RBS 4.2 rbs::Song from the engine's song after `orb_engine::load::convert` / `convert_1x`:
    - the globals, the blocks and the patterns;
    - each track as the DLL list, one value per (tick, controller), the last inserted (sub_10014750), sorted by position then controller;
    - the USRI from the file, or `Usri1x::of` for a 1.x song;
    - for a 1.x song, the 909 enabled 0 (the import's `4/74 {0, 0}`, TR909_OFF).
  - The commands `orb to-json` and `orb from-json` (-o, --merge-onto, --check) are in main.rs.
- **orb-ui**.
  - pattern_json.rs runs on rbs::json. `to_json` returns a Result (a 303 tone without a note name is refused, and the menu shows "cannot be copied"). `parse_for(text, target)` serves Paste.
  - There is no version 1 reader.
  - assets/patterns/*.json are rewritten in pattern-v1. The bytes are unchanged; the SHA-256 of each pattern's bytes, from the old files, is pinned, and each file must equal Copy's text.
- **Schemas.**
  - schema/song-v1.json and schema/pattern-v1.json are written by tools/song_schema.py. Its --check is a cargo test.
  - tools/build_site.py copies schema/ to the site's /schema/; build_site_test.py checks the two files.
  - pages.yml needs no change, because it runs build_site.py. No workflow was triggered.
- **Docs.**
  - docs/song_json.md is new: every field's musical meaning, the defaults, the clipboard document, and the worked example in section 9.
  - docs/ui_spec.md section 16 describes the new clipboard format.
  - docs/song_load.md 4.6 and 4.8 gain the facts below.
  - The README lists the two commands.

### Facts
Recorded in docs/song_load.md, from orb's engine code, which carries the DLL addresses:
- **303 tone.** It is used only in `semis = note + 12*up - 12*down` (0x10023E61), so a tone of 13..24 without "up" plays as tone - 12 with it.
- **909 step.** A byte of 4 is a hit at x2.0 plus the flam. Every byte from 5 up is the flam retrigger alone (0x1002B320), all alike.
- **Corpus counts** (from the review): no tone above 12 and no flag bits 5..7 anywhere.

### Failed and changed during the work
- The bare-object check took version 1 text (it has "steps") as a bare pattern. A bare object must now have only the pattern keys.
- An unknown mark in a token reached `unreachable!`; it is now an error.
- The merge test compared models with their private raw copies; it now compares the written and re-read songs.
- clippy: `is_multiple_of`, `fill`.
- The gated third-party run failed once, on love_sees_no_colour.rbs ("device Tr909 differs"): its 909 bytes 32 and shuffle 32 are written as "g" and true by design.
  - The test now compares the blocks as they play: shuffle != 0, 909 drums min(5), the 303 tone octave.
  - The render check stays exact. That song's renders are equal, and it passes.

### Results
- **Corpus** (`every_corpus_song_round_trips`, every .rbs under tests/songs, which covers every song of tests/refs/manifest.json): 169 of 169 RBS 4.x songs round-trip.
  - Each gives a 4.2 song with equal globals, device blocks and track lists.
  - Each has equal orb info facts (the format aside), an equal render (idle 9088, the built-in kit for both) and a schema-valid document.
  - About 4 s in release.
- **Third-party** (ORB_THIRDPARTY_SONGS_DIR=~/rb-songs/songs, read in place): 6493 files, all equal.
  - 5266 are RBS 4.x and 1227 are ReBirth 1.x.
  - The run took 980 s in release.
- **Reproduce**: `ORB_THIRDPARTY_SONGS_DIR=~/rb-songs/songs cargo test --release -p orb-cli --test songjson thirdparty -- --nocapture`
- **Size**: Calm.rbs (172 bars) gives a 129 KB document.
- One more fix: the workspace run failed in orb-ui tests/wired.rs, because its `full_pattern` held 303 tones 13..14, which the clipboard now writes as their octave-up equals. The helper keeps tones at 0..12.

### Checks (all in the worktree)
- `cargo test --workspace --no-fail-fast`: 1263 passed, 0 failed.
- The third-party run is gated and not part of it. It ran on its own: 6493 equal.
- `cargo clippy --all-targets -- -D warnings`: clean.
- `cargo clippy --locked --target wasm32-unknown-unknown -p orb-web --all-targets -- -D warnings`: clean.
- `cargo build --locked --target wasm32-unknown-unknown -p orb-engine -p rbs -p rbm`: ok.
- `cargo +nightly fmt --all --check`: clean.
- `python3 -m unittest tools/build_site_test.py`: ok.
- `tools/song_schema.py --check`: ok.
- New dev-dependency: boon 0.6.1 (JSON Schema draft 2020-12), in orb-cli's tests only.

### The acceptance criteria
1. The user approved round 2 and its answers (2026-11-30, relayed); checked before the implementation.
2. The corpus and third-party round trips (above).
   - `every_corpus_song_round_trips`: 169 of 169 songs.
   - `thirdparty`: 6493 files, 5266 RBS 4.x and 1227 1.x, all equal.
   - Each song gives an RBS 4.2 song with an equal render (in-process `Renderer::render`, idle 9088) and the same orb info `SongFacts`, the version aside.
3. Every to-json document of both runs validates against schema/song-v1.json (boon, draft 2020-12, in `round_trip`).
   - `a_clipboard_document_validates` checks pattern-v1.json.
   - tools/build_site.py copies schema/ to the site (pages.yml builds the site with it), and build_site_test.py checks the two files are there.
4. A partial document converts with the documented defaults, and `--merge-onto` merges it.
   - CLI: `the_commands_convert_and_merge` (a pattern set and the tempo, merged onto Calm.rbs and alone).
   - rbs: `a_partial_document_takes_the_base`.
   - `the_default_song_is_the_engines_new_song` checks the defaults against the engine's constructor values.
5. Refusals name the path and the reason, and --check writes nothing.
   - CLI: `a_refusal_names_the_path_and_writes_nothing` (exit 1, `/patterns/303-1/A3/steps/5: "H": ...`, no file written, --check, a missing $schema, usage exit 2).
   - rbs: `a_wrong_value_is_refused_with_its_path` (20 cases) and `identification_and_duplicate_keys`.
6. Paste takes a song document's pattern object: orb-ui `tests/pattern_clipboard.rs` `a_song_documents_pattern_object_pastes_and_a_copy_goes_into_a_song` (Fast Forward.rbs, all four rows; the A1 objects of to-json paste into A2 byte for byte).
7. docs/song_json.md and its worked example.
   - It documents every field: knob ranges, the 303 notes, octaves and transpose, accent, slide, flam, the banks, the song controls, pattern changes and mutes, the tempo and shuffle units.
   - Its section 9 example is extracted by `the_worked_example_converts_and_renders`: schema-valid, from-json, orb render not silent, and to-json reads back equal.
8. Copy writes and Paste reads pattern-v1 through the one shared module (rbs::json) and schema.
   - The same test as 6: a copy's object put under "patterns" of a song document gives the same pattern back, and its clipboard text is the copy's.
   - pattern_json unit tests and `every_corpus_pattern_round_trips`: every pattern of tests/songs.

## The user's first review (2026-11-30, relayed): the guide in the CLI
The user asked for song_json.md as `orb help song-json`, self-contained and user-facing.

**`orb help`.** clap's help subcommand is disabled (`disable_help_subcommand`). Our own `Help { topic }` takes its place:
- `orb help` and `orb help CMD...` re-parse `orb CMD... --help`, so the output is byte for byte what it was. The listing line is unchanged too.
- `orb help song-json` prints the guide.
- An unknown topic exits 2 and lists the guides.
- `orb --help` changed only in the to-json/from-json lines, which no longer name a doc path.
- `orb to-json --help` and `orb from-json --help` end with "The format: orb help song-json".

**The guide.** docs/song_json.md is rewritten as a plain-text guide, embedded with include_str!.
- Sections 1 to 9: what a document keeps, every field's musical meaning, the patterns, 303 steps, drum lanes, song tracks, the clipboard, a new song's values, and the worked example.
- No task ids, paths, doc links or addresses. Its only links are the two schema URLs, named so that editors can validate.
- I added no command that prints the schema.

**The developer notes** (code, the engine view, values written as their equals, text, checks) moved to docs/song_load.md section 15. The README points to `orb help song-json`.

**Tests**, in crates/orb-cli/tests/songjson.rs:
- `orb_help_prints_the_commands_and_the_guide`: help equals --help for the top level, render, to-json, from-json, mod pack and help; the listing line; the guide equals the file; the unknown-topic error; the closing line of both help texts.
- `the_guide_is_self_contained`: every line under 100 columns, no repository references.
- The worked-example test now finds the plain heading "9. A worked example".

After the review round: `cargo test --workspace --no-fail-fast` 1265 passed, 0 failed. clippy (native, and wasm32 for orb-web) and nightly fmt are clean.

## Review round 2 (send back, 2026-11-30)
1. The commit subject was 77 characters. It is now "cli,ui: orb to-json, from-json and one pattern format".
2. Copy wrote a length that Paste refuses.
   - `rbs::json::clipboard_text` now refuses a length outside 1..16 ("length N; the clipboard holds 1 to 16"), so Copy and Cut say "cannot be copied" and change nothing.
   - New tests: `a_pattern_the_clipboard_cannot_hold_is_not_copied` (orb-ui, a 909 pattern of length 32) and the pattern_json unit test. The corpus clipboard loop expects the refusal.
   - The pattern_json module doc and ui_spec 16 ("What round-trips", "The format") are corrected.
3. Two lines were over 100 columns; the literals are split.
4. The guide now gives the length range: 1..16 on the clipboard; in a song also 17..255 (the pattern lasts that many steps, and the steps after the 16th are not its own) and 0. The guide says to write 1..16.
5. **The global shuffle keeps 0..255.** Values above 127 are audible and distinct: `seq::shuffled` (0x1001F3D0..0x1001F429) moves the second 16th of each 8th by `shuffle/6` ticks, so 127 gives 21 and 255 gives 42. The guide says so.
6. The garbled pcf, dist and comp lines in the guide are rewritten.
7. The schema's 303 step regex now lists the 64 orders of the marks, so each of ^ v ! ~ appears at most once in any order, as the reader takes them. The schemas are regenerated, and `a_clipboard_document_validates` checks "C#!!", "C#^^" and "C#~v~" are refused and "C#~!v^" is accepted.
8. song_load section 15 now marks the event order inside a tick as a guess [G], backed by the equal renders.
9. **Length 0.** The step functions of the 303, 808 and 909 divide by `48*len`, so the original faults on 0; orb skips the step (tb303.rs:671, tr808.rs:616, tr909.rs:700). No song in either set has length 0, and 0 plays like no other length. So a song document now takes 0..255 and keeps 0, while the clipboard keeps 1..16. Test: `a_song_keeps_any_length_and_the_clipboard_only_1_to_16`. The song schema's pattern length is 0..255.

After round 2: `cargo test --workspace --no-fail-fast` 1267 passed, 0 failed. clippy (native, and wasm32 for orb-web) and nightly fmt are clean. The last literal split, in rbs tests only, was rerun with `cargo test -p rbs`: 26 passed.

Review round 3 (send back: 9, 5, optional 9d).

9. Pattern length 0 and 17..255, checked in the disassembly (copies of ReBirth.dll.i64 and Rebirth.exe.i64 in the scratchpad, idalib headless, closed with save=false):
- The exe's header parse copies flag and length unchanged: 303 sub_434202, 808 sub_432E6E, 909 sub_43363E (two byte moves each).
- The step functions: 303 sub_100253A0 (div ebx at 0x10025423; 0x10025407, cited in the old tb303.rs comment, is the `sub esi, ecx` before it, now corrected), 808 sub_10027690 (div ecx at 0x10027713), 909 sub_1002AAC0 (div ebx at 0x1002AB49). Each takes the unsigned (t - base) mod (48*len), then the step = that idiv 48 (& 0xFFFF on the 303 and 909, & 0xFF on the 808). No bound on length or step.
- The step's bytes: 303 at pattern + 2 + 6*step (0x1002557D..0x10025582, passed to the note-on loc_10023CD4), 808 at pattern + 2 + 12*step (0x1002780F), 909 the same (0x1002AC98). Patterns are 98 bytes apart (303 +0x3C + 98p) or 194 (808 +0x50, 909 +0x51 + 194p).
- Length 0: a divide error on every call, before the bar-line latch (303 0x1002553F, 808 0x100277CD, 909 0x1002AC4E), so the device never leaves the pattern; the divide precedes the enabled check. The render call faults as in OB-6 (SafeSoundCallback) and the export repeats a stale buffer (OB-8): [G], by analogy, not run on the test machine.
- Length 17..255: step 16 is the next pattern's flag and length, then its step 0 shifted by 2 bytes; past pattern 31, the live parameter block (303 +0xC7C, 808 +0x1890, 909 +0x1891: enabled, pending pattern, knobs) and beyond [G: what lies there].
- orb differs on both: period == 0 returns from the step (the device is silent, stays on that pattern, the song plays on); a step past 16 reads zeros (p.get(at+i).unwrap_or(0) on a one-pattern slice). Not fixed here: follow-up task-337 (engine, m-5, @agent-complex).
- love_sees_no_colour.rbs: in tests/refs/thirdparty_songs.json (render_sha256 e9025b0a...). orb render --idle-blocks 9088 --standard-kit hashes e9025b0af85bb4d8c8f23d5d0974ddf9c1da2c053152d3446dbb448eff95ad04, equal. Its 909 D2 and D3 have length 32 but neither the device data (pattern D8) nor any 909 track event (A1..A7, D8) selects them: the equality proves only that an unplayed odd pattern changes nothing; it proves nothing about how a length above 16 or of 0 plays.
- Scan (scratchpad scan.py, orb to-json of every file): third-party 6493 files, only those two patterns have a length of 0 or above 16, never selected; corpus tests/songs 169 files, none.
- Recorded: docs/song_load.md 4.6 "The pattern length" (with pointers from 4.7 and 4.8), docs/original_bugs.md OB-27 [C: the code; G: the effect]. The guide (docs/song_json.md section 3) now says what orb does: 17..255 plays that many steps, the steps after the 16th are rests (303) or silent (drums), ReBirth plays whatever follows the pattern; a length of 0 leaves that machine silent on that pattern in orb, where ReBirth stops rendering. Comments in tb303.rs, tr808.rs, tr909.rs and json.rs say the same with OB-27 and task-337. No engine behavior changed.

5. The guide's global shuffle: "the second 16th of each 8th note comes shuffle/6 ticks late (rounded down; an 8th is 96 ticks, a 16th 48)" (docs/initial_investigation.md: 96*(t/96) + max(0, t%96 - shuffle/6), 0x1001F3D0).

9d. json.rs: read_303, read_drum and read_head take the lengths as a RangeInclusive<u8>, with the constants CLIPBOARD_LENGTHS (1..=16) and SONG_LENGTHS (0..=255); no inference from max_len == 16.

Review round 4 (send back, wording; code only item 6).
1. Verified: a zero 303 step has rest = 0, so note_on_semis (tb303.rs, `if rest == 0` sets the gate and the amp) plays note 0, a C, with the gate open, no accent, no slide. Fixed the tb303.rs comment, the SONG_LENGTHS doc comment in json.rs, docs/song_json.md section 3 (a 303 step past the 16th plays a C), docs/song_load.md 4.6 (the orb bullet) and OB-27's orb line. task-337 now says orb's 303 must change too.
2. The guide no longer states the length-0 effect as fact: "ReBirth is expected to stop rendering there, which has not been confirmed".
3. task-337 points at docs/song_json.md section 3 ("A pattern").
4. OB-27 and song_load 4.6 now say the same, which is what the layout gives: a drum step 16 has AC (byte 0) = the next pattern's shuffle flag and the bass drum (byte 1) = its length, so the bass drum hits whenever that length is not 0; a 303 step 16 has the note = the flag and the slide = the length.
5. Created task-339, "Decide: what a step past the 16th reads beyond the live parameter block" (spike, decision,engine, @pingw33n, m-5; options A zeros past the live block, B map the object, C keep reads within the pattern; recommendation A). task-337 depends on it.
6. clipboard_text uses CLIPBOARD_LENGTHS.
<!-- SECTION:NOTES:END -->

## Final Summary

<!-- SECTION:FINAL_SUMMARY:BEGIN -->
`orb to-json` and `orb from-json` turn songs into readable JSON and back. The format is the one the user approved in two review rounds. `orb help song-json` prints the user-facing guide. Branch worktree-agent-affb5e0044ed312b8, one commit on 1cad627.

What it does:
- **to-json** writes the song as the engine holds it after the original's load (the 4.0 and 4.1 conversions, a 1.x import, the accepted events at their positions), as song-v1 JSON.
- **from-json** writes RBS 4.2, with defaults from a new song or `--merge-onto`. `--check` validates only.
- **Errors** name the JSON path and the reason, with exit code 1.
- **The clipboard** (Copy/Paste Pattern) is pattern-v1. It shares the pattern object and the module (crates/rbs/src/json.rs) with the song document. Paste takes a bare object from a song document, and there is no version 1 reader (the user's decision).
- **The schemas** are schema/song-v1.json and schema/pattern-v1.json, written by tools/song_schema.py and published with the site by tools/build_site.py.
- **The guide** docs/song_json.md is self-contained and embedded in `orb help song-json`, with a worked example that is a test. `orb help` is our own subcommand: `orb help`, `orb help CMD` and `orb --help` are unchanged. The developer notes are in docs/song_load.md section 15.

Numbers:
- The corpus round trip: 169 of 169 songs.
- The third-party round trip: 6493 files (5266 RBS 4.x, 1227 1.x), all equal.
- "Equal" means an equal engine load state, an equal render and equal orb info (the format aside), and a schema-valid document.

Tests:
- cargo test --workspace: 1267 passed.
- clippy native and wasm32 (orb-web): clean. Nightly fmt: clean.
- build_site_test: ok.

The engine is unchanged (comments only). Review round 3 checked the original's pattern length handling in the disassembly: a length of 0 divides by zero in the 303, 808 and 909 step functions and a length above 16 reads the bytes after the pattern, where orb skips the step and reads zeros. Recorded in docs/song_load.md 4.6 and docs/original_bugs.md OB-27; the guide states orb's behavior; the engine follow-up is task-337 (m-5, @agent-complex), which depends on the decision task-339 (@pingw33n).
<!-- SECTION:FINAL_SUMMARY:END -->
