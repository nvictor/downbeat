# PAN drum gap report

Approved on November 29, 2026. Applied as PAN 1.2.0 and `downbeat` 0.4.0.

## Verdict
PAN can annotate drum grooves with one new rule and a few drum marks.

## Evidence
- 2,879 files, 202,871 notes in `EZDrummer/Midi/02_@EZDRUMMER_3`.
- Names: the `# MAPPING` table in the Main Room library `Configs`, and the pad names in its `uberconf`.
- Every note in those files has a name. No CC and no aftertouch.
- `calibration.mid`: all note rows play the pitch the library map names.
- Not broken down: Seventies Rock (119 files, 6,822 notes), percussion (254 files).

## The structural gap
- PAN gives notes that start together one number.
- 36% of onsets (51,700 of 141,699) hit two or more kit pieces.
- So `4:rs` cannot say which piece takes the rimshot.

### Proposed rule
One drum expression annotates one voice. Name the voice in metadata:

```text
snare · 2:rs 4:rs> 3:g
```

```text
hi-hat · 1-8:ti 8:o2
```

- No grammar change.
- Matches GUS lines and `downbeat` voices.
- Positions stay in GUS, form stays in PAL.

## Decisions to approve

| # | Change | Recommendation |
| ---: | :--- | :--- |
| 1 | One expression per drum voice | Add |
| 2 | Strike spot: `rs` rimshot, `ks` cross stick, `bl` bell, `eg` edge, `ti` tip | Add |
| 3 | Hi-hat opening: `o1`, `o2`, `o3` | Add |
| 4 | `kc`: choke | Add |
| 5 | `fl`: flam | Add, weak evidence |
| 6 | Foot hi-hat is its own voice, `hi-hat foot` | No mark |
| 7 | `downbeat`: full drum map and `ezdrummer survey` | Add |

## Normal hits
A normal hit stays unmarked: kick, snare and tom center, ride bow, crash, closed hi-hat on the edge, and pedal closed for the foot.

## Articulations

| EZdrummer | Notes | PAN 1.1.0 | Proposal |
| :--- | ---: | :--- | :--- |
| Snare center, below velocity 40 | 19,142 | Full | `g` |
| Hard hits | 11,688 snare at 110+ | Full | `>` |
| Hi-hat open, any level | 18,242 | None | `o1` to `o3` |
| Hi-hat tip | 12,803 | None | `ti` |
| Hi-hat edge | 42,231 | None | Unmarked |
| Hi-hat foot | 11,108 | None | Voice |
| Rimshot, snare and toms | 9,977 | None | `rs` |
| Ride bell | 4,381 | None | `bl` |
| Sidestick | 2,383 | None | `ks` |
| Ride edge | 2,116 | None | `eg` |
| Flam shape (quieter hit just before) | 329 | None | `fl` |
| Other hits under 1/12 quarter apart | 3,237 | Out of scope | Timing |
| Choke, muted cymbal | 0 | None | `kc` |
| Snare edge, rim only, Open 5 | 0 | None | `eg`, none, `o3` |

## Mark rules
- Unmarked: the voice's usual stroke. Closed and tight hi-hat are both unmarked.
- Sets, one per note:
  - `rs` `ks` `bl` `eg` `ti`
  - `o1` `o2` `o3`
- `fl` and `kc` combine with any.
- Levels for `downbeat`, not for PAN: Open 0 to 1 is `o1`, 2 to 3 is `o2`, 4 to 5 is `o3`.
- `cs`, `tp` and `ck` were rejected: they allow two readings (`scs`, `tph`, `psck`).
- A script found one reading for every tested combination of up to four marks.

## Calibration results

| Bars | Result |
| :--- | :--- |
| 1 to 23 | Pitches 36, 38, 40, 33, 37, 71, 62, 63, 22, 61, 24, 26, 124, 21, 23, 48, 75, 51, 53, 59, 118, 86, 49 |
| 24, Choke row | Polyphonic aftertouch, 127 then 0 after 1/20 quarter, on pitches 86, 84 and 83 (Crash 1: crash, bow tip, muted) |
| 25, Choke All | Channel aftertouch: 0, 127, then 0 |
| 26, flam | Two snare notes: velocity 50, 53 ticks (28 ms) before velocity 100 |

- A choke is not a note. It follows the hit, so `kc` marks the note it silences.
- The library grooves contain neither kind.

## `downbeat` coverage before 0.4.0

| Area | Today |
| :--- | :--- |
| Drum map | 7 of 33 articulations in the grooves, 65% of notes |
| `midi inspect` | On the calibration clip: names 6 pitches, shows the rest as numbers. Reads the flam. Counts chokes only as other events |
| `ezdrummer inspect` | Saved projects only |
| Library survey | None |
| Kick, snare, tight edge | Marked inferred. The library map confirms 36, 38, 62 |

- Pitch 49 is `crash-1` in `downbeat`. Main Room calls that pad Crash 2; Crash 1 is 86.
- Cymbal pitches differ per library: 55 is Crash 1 in Main Room, a splash in Bright Room.

## Limits of the evidence
- Ghost and accent thresholds are my choice. EZdrummer has no ghost articulation.
- Flams are read from timing, and may include loose playing. `ezdrummer survey` uses a wider window and reports 1,506.
- Choke has no groove evidence, only the manual, the library map and the calibration clip.
- Drag, buzz roll and brushes are not covered.
- Mark names with `th`, `pl` and the rest of 1.1.0 were checked by script, not by use.

## Version
- 1.2.0: added marks and a rule. No existing expression changes meaning.
