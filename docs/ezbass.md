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

| Event | Read as | Basis |
| --- | --- | --- |
| Pitch 33 and higher | Played note | Inferred from the library |
| Pitch 21 to 32 | Keyswitch of the Key Switch Layout | Inferred octave numbering |
| Pitch 12 to 20 | Keyswitch of unknown meaning, shown as `key 15` | Unknown |
| Slap key, velocity 120 and up | Pop | Manual |
| Poly pressure | Bend of that pitch | Manual |
| CC 1, 64, 67 | Vibrato, sustain, damping | Manual |
| Pitch wheel | Bend of all notes | Manual |
| Other events | Counted as unknown, such as CC 98, 99, 6 and 38 | |

- A keyswitch applies to a note if it starts no later than 1/16 quarter after the note starts, and lasts past that start.
- A keyswitch shorter than that counts as 1/16 quarter long.
- `bend`, `vibrato` and `damping` show raw MIDI values.
- Not checked yet against a clip programmed in EZbass.
