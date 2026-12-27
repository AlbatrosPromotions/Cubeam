# The new clean-up music, for the app

Olimjon chose the arrangement "Yangi, kuchli" on 2026-12-28 04:29 Tashkent, on the page https://claude.ai/artifact/VYSTHu7GHXczCfW4KKxpLB. This folder and one sound file are all it needs. **Remove this folder before the merge.**

It takes the place of the way through the finished piece in `MusicScore`: the walk over 72 bars, the estimate of the end, the question asked by guess, the breath, the door and the volume curve all go. The button that plays the whole piece stays as it is.

## 1. The sounds

`Resources/Music/Cubeam-asar.m4a`: 48 kHz, stereo, 190.4 s, 3.07 MB. `build-app.sh` copies it by itself. `Cubeam-yol.m4a` (1.58 MB) can go: the only part of it still needed, the ring after the whole piece, is here as `oxiri`. `Cubeam.m4a` stays for the button.

Everything lies on steps of 6400 frames, a sixteenth of a bar at 112.5 beats a minute. A guard for the length should ask for at least 1428 × 6400 frames.

| Slot | First step | Steps | First frame | |
|---|---|---|---|---|
| `O` | 1 | 27 | 6400 | the answer to the button |
| `C` | 29 | 146 | 185600 | the way, calm |
| `V` | 176 | 146 | 1126400 | the way, calm, a lone voice |
| `R` | 323 | 51 | 2067200 | the rise |
| `P` | 375 | 142 | 2400000 | the peak |
| `K` | 518 | 35 | 3315200 | the question, three notes |
| `G` | 554 | 142 | 3545600 | the peak, half as many drums |
| `N` | 697 | 145 | 4460800 | the light, after a peak |
| `S` | 843 | 113 | 5395200 | the light, straight after a rise |
| `E` | 957 | 52 | 6124800 | a quiet end |
| `Z` | 1010 | 40 | 6464000 | the small stroke when erasing begins, over what is playing |
| `C1` | 1051 | 14 | 6726400 | rings on where C is left before its bar 2 |
| `C2` | 1066 | 14 | 6822400 | rings on where C is left before its bar 3 |
| `C3` | 1081 | 14 | 6918400 | rings on where C is left before its bar 4 |
| `C4` | 1096 | 14 | 7014400 | rings on where C is left before its bar 5 |
| `C5` | 1111 | 14 | 7110400 | rings on where C is left before its bar 6 |
| `C6` | 1126 | 14 | 7206400 | rings on where C is left before its bar 7 |
| `C7` | 1141 | 14 | 7302400 | rings on where C is left before its bar 8 |
| `V1` | 1156 | 14 | 7398400 | rings on where V is left before its bar 2 |
| `V2` | 1171 | 14 | 7494400 | rings on where V is left before its bar 3 |
| `V3` | 1186 | 14 | 7590400 | rings on where V is left before its bar 4 |
| `V4` | 1201 | 14 | 7686400 | rings on where V is left before its bar 5 |
| `V5` | 1216 | 14 | 7782400 | rings on where V is left before its bar 6 |
| `V6` | 1231 | 14 | 7878400 | rings on where V is left before its bar 7 |
| `V7` | 1246 | 14 | 7974400 | rings on where V is left before its bar 8 |
| `P1` | 1261 | 14 | 8070400 | rings on where P is left before its bar 2 |
| `P3` | 1276 | 14 | 8166400 | rings on where P is left before its bar 4 |
| `P5` | 1291 | 14 | 8262400 | rings on where P is left before its bar 6 |
| `P7` | 1306 | 14 | 8358400 | rings on where P is left before its bar 8 |
| `G1` | 1321 | 14 | 8454400 | rings on where G is left before its bar 2 |
| `G3` | 1336 | 14 | 8550400 | rings on where G is left before its bar 4 |
| `G5` | 1351 | 14 | 8646400 | rings on where G is left before its bar 6 |
| `G7` | 1366 | 14 | 8742400 | rings on where G is left before its bar 8 |
| `oxiri` | 1381 | 45 | 8838400 | what rings on after the whole piece, the old `.last` |

Each slot fades out by itself. All loudness is in the file already: play every slot at the same gain, no curve. **Volume: about −3 dB** in place of the −4 dB of today's `MusicMixer.volume`; then the light is 0.7 dB softer than today's, and the sum of all voices peaks at 0.66.

## 2. The rules: `walk.js`

One class, `Walk`, to be carried over as it is. `step(rest)` is called once for each sixteenth and returns what begins on it:

- `["C", 0]`: the slot begins on this step. **It is read from 576 frames (12 ms) before its first frame, and begins 576 frames before the step.** Those 12 ms are a rise from nothing that leads into the first note.
- `["cut", "C", 0]`: the part `C` is left at this step. In the last 576 frames before the step it falls from 1 to 0, in a straight line. Its ring (`C4`) begins on the same step, and in those same 12 ms, read like those of any slot, it rises from 0 to 1. They are the same sound there, so together they are the part itself, and nothing ticks. **Without that fall the 12 ms are twice as loud and end in a jump.**
- `["cut", "C", 0.3]`: the part fades from this step on and is gone after so many seconds: gain (1 − t / s)^1.5.

`cut` always means the part that is playing. Rings and parts that have ended by themselves go on to the end of their slot, over what comes next.

A step has to be asked for a little before it is heard: 0.1 s is plenty. The earlier, the later the music hears of the end.

| In `Music.swift` | On the walk |
|---|---|
| `begin`, moving to the Trash | `clean()` |
| `begin`, erasing | `erase()` |
| `begin`, for good in one go | `clean()`, and `erase()` after the first step |
| `goOn` | nothing |
| `finish(.trash)` | `wait()` |
| `finish(.free)` | `end("free")` |
| `finish(.nothing)` | `end("less")` |
| `finish(.stopped)` | `end("stop")` |

- `clean()` while something older still rings: fade all of it out within 0.3 s.
- The clock of the steps begins with the first call out of silence, and goes on until `sleeps` is true **and** the last slot is over. While `sleeps` is true nothing has to be asked for, except in a long silence during erasing: there `sleeps` is true as well and `step` must still be called, for the next wave begins by itself. So: stop calling only when `sleeps` and the work is over or waiting.
- `rest` is the number of bars probably left, `MusicScore.rest(0)` as it is today. It matters only for work longer than about 40 s. Pass 1e6 when nothing is known. Short work needs no guess at all.
- `end("free")` may come after `end("less")`, when macOS counts the room late: then the music rises once more into the light.

What is promised, and has to stay so: a rise is never cut and always lands; a peak has at least four bars; the three notes are heard only when there really is room, and the light follows at once; only "To'xtatish" ends it on the next beat. The price: the light comes 3.8 s after the work on average, 8.5 s at the most.

## 3. To check it against

- `golden.json`: 165 clean-ups. `calls` is [step, what was said], `over` the step for `rest` (`max(0, over − n) / 16`, or 1e6 if null), `events` what began, `sleeps` the first step at which it slept. The order within a step: first what is said, then `step`. The seed is 32 bits, and one line makes a number of it, `chance()`.
- `node golden.mjs check` plays it again, `node any.mjs` says anything at any moment, 30,000 times.
- Measured with this file: no ticks at the seams of the first 15 cases, peak 0.93 before the volume. Nobody but Olimjon has listened, and they have heard the mp3s of the page, not this file.
- `mix.py` is the player these numbers come from: every slot, the 12 ms, the fall and the fade, in 40 lines.

How the sounds are made: `/mnt/project-files/musiqa/qisqa-asar/`.
