# EZbass

Both commands read MIDI files only. EZbass does not need to run.

## Inspect clips

```bash
downbeat ezbass inspect clip.mid
```

Lists each note, bar by bar, with its keyswitches, bend, vibrato, damping, sustain and pitch wheel. `--json` for the same as data.

## Survey libraries

```bash
downbeat ezbass survey "/Library/Application Support/EZbass/MIDI"
```

- Counts articulations, combinations, transitions, unused keyswitches and unknown events per library.
- A folder below one named `MIDI` is a library of its own.
- `--top` sets the rows per list. `--json` lists every row, with its files.

## How MIDI is read

Calibrated with one clip programmed in the EZbass Grid Editor.

| Event | Read as | Basis |
| --- | --- | --- |
| Pitch 33 and higher | Played note | Calibration |
| Key 13, 14, 15, 16, 20 | Bend, up stroke, percussive mute, ghost note, tapping | Calibration |
| Key 22, 23, 25, 30, 32 | Harmonic, slap, down stroke, slide, legato | Calibration |
| Key 21, 24, 26 to 29, 31 | Names of the Key Switch Layout | Layout only |
| Key 12 and 18 | Unknown, shown as `key 18` | |
| Key 15 or 16 with the slap key | Left hand percussive mute, ghost slap | Calibration |
| Slap key, velocity 120 and up | Pop | Calibration |
| Key 17 and 19 | One passing note of a slide, down or up | Calibration (19), library (17) |
| Note of 1/64 quarter or less, just before another | Grace slide | Calibration |
| Poly pressure | Bend of that pitch. 31 is a semitone, 63 a whole tone | Calibration |
| Poly pressure on key 30 | Smooth slide, from that pitch | Calibration |
| CC 1, 67 at 8 or higher | Vibrato, damping | Calibration |
| CC 64 at 64 or higher | Sustain | Calibration |
| Pitch wheel | Bend of all notes | Manual |
| NRPN 1:1 | Pitches of a legato among ringing notes. Ignored | Calibration |
| Other events | Counted as unknown | |

## Slides

- Passing notes are counted as `slide steps`, not listed.
- `slide` and `smooth slide` name the note arrived at.
- `slide out` names the note left, when the last step is under half as loud as the first.
- A slide in shows as `smooth slide, legato` on its notes.

## Keyswitches

- A keyswitch applies to a note if it starts no later than 1/16 quarter after the note starts, and lasts past that start.
- A keyswitch shorter than that counts as 1/16 quarter long.
- `bend`, `vibrato` and `damping` show raw MIDI values.
- A note end written before its start, at the same tick, is a note of no length.
