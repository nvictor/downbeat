# PAN bass gap report

Approved on November 29, 2026. Applied as PAN 1.1.0.

## Evidence
- 1,479 library files, 72,032 notes: core, EBX Fretless, EBX Hard Rock.
- `calibration.mid`, decoded with `downbeat ezbass inspect`.
- Counts: `downbeat ezbass survey "/Library/Application Support/EZbass/MIDI"`. A note can count in several rows.

## Decisions to approve

| # | Change | Recommendation |
| ---: | :--- | :--- |
| 1 | New set, attack: `th` slap, `pl` pop | Add |
| 2 | `sh`: shift slide (target is picked), transition set | Add |
| 3 | `fi`: fall in (slide in from above), pitch set | Add |
| 4 | `d`, `u` on single picked notes | Relax the rule |
| 5 | Percussive mutes are `x` | Reuse, widen the definition |
| 6 | Fix `p` before `sc`, `si`, `so` | Add a reading rule |

## Articulations

| EZbass | Notes | MIDI | PAN 1.0.0 | Proposal |
| :--- | ---: | :--- | :--- | :--- |
| Percussive mute, right hand | 7,224 incl. slap | Key 15 | Full | `x` |
| Percussive mute, left hand | 131 | Keys 15 + slap | None | `xth` |
| Damping | 4,196 | CC 67 | Full | `pm` |
| Ghost note | 3,858 incl. slap | Key 16 | Full | `g` |
| Ghost slap | 269 | Keys 16 + slap | None | `gth` |
| Grace slide up | 2,715 | Short note | Full | `si` |
| Hammer-on, pull-off | 2,549 | Key 32 | Full | `h`, `p` |
| Slap | 793 | Key 23 | None | `th` |
| Down stroke | 371 | Key 25 | Partial (chords) | `d` |
| Slide out | 283 | Keys 30, 17, 19 | Full | `so` |
| Slide (picked target) | 246 | Keys 30, 17, 19 | None | `sh` |
| Pop | 193 | Key 23, velocity 120+ | None | `pl` |
| Smooth slide | 171 | Same, with pressure on key 30 | Full | `s` |
| Vibrato | 132 | CC 1 | Full | `~` |
| Bend | 120 | Key 13, poly pressure | Full | `b1` to `b4`, `br`, `rb` |
| Grace slide down | 105 | Short note | None | `fi` |
| Pitch wheel | 85 | Pitch wheel | Full | Bend marks |
| Harmonic | 12 | Key 22 | Full | `nh`, `ah` |
| Polyphony | 7 | Key 21 | Out of scope | None |
| Up stroke | 0 | Key 14 | Partial (chords) | `u` |
| Tapping | 0 | Key 20 | Full | `t` |
| Sustain | 0 | CC 64 | Out of scope | None |
| Slide in | Not counted apart | Keys 30, 32 | Full | `si` |
| Poly legato | Not counted apart | NRPN 1:1 | Full | `h`, `p` |
| Middle, index finger | As down, up stroke | Keys 25, 14 | Out of scope | Fingering |

## Notes on the proposals

### `th`, `pl`
- Both compose: `th>`, `gth`, `xth`, `thh`.
- `sl` was the first candidate. Dropped: it reads as "slide", and `p` + `sl` reads as `ps` first.

### `sh`
- `s` stays the legato slide.
- `ss` was rejected: `ss` + `th` and `s` + `sc` become hard to read.
- Sets: one of `h` `p` `s` `sh` `t`.

### `fi`
- Mirrors `si`. Pitch set: one of `sc` `si` `fi` `b` `br` `rb`.
- Weakest case: 105 notes.

### Down strokes
- EZbass uses one key for a pick down stroke and a middle finger.
- In PAN, `d` and `u` mean pick direction only.

### Existing grammar bug
- `p` + `sc` is written `psc`. "Longest mark first" reads `ps`, then fails on `c`.
- Same for `psi`, `pso`.
- Rule: read the longest mark first; if the rest cannot be read, try the next longest.
- A script over every pair of marks from different sets found no second valid reading, with or without the new marks.

## Limits of the evidence
- Slide kinds rest on one calibration bar each. `slide out` is a loudness rule.
- Grace slides are read from note length, with no keyswitch.
- Slide in decodes as `smooth slide, legato` on two notes.
- Bend values above 63 are not calibrated.
- The slide arrival notes in the calibration clip have no length.
- Keys 12 and 18 are unknown. No surveyed note carries them.
- The libraries are three bass styles. Slap and pop come from the core library only.

## MIDI packs
- None needed: every proposed mark has library or calibration evidence.

## Version
- 1.1.0: added marks, relaxed rules, no existing expression changes meaning.
