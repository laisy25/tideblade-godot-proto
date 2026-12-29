# TIDEBLADE Proto

A compact, deterministic 1v1 fighting-game prototype for **Godot 4.8 stable**.
It is a pre-award technical sample for a larger Godot task package, not the
finished deliverable.

![Gameplay screenshot](screenshot.png)

## What this sample proves

- A playable side-view versus-AI scene at 1280x720.
- Deterministic 60 Hz combat simulation with no physics-node or random input in
  the simulation path.
- Hit, block, chip damage, hitstun, blockstun, hitstop, pushbox, meter, special
  move, round KO, timer, best-of-three match flow and deterministic replay.
- A headless TAP-style test runner: 11 checks, all passing.

## Run

Tested with the official Windows x64 build of Godot 4.8 stable:

```powershell
Godot_v4.8-stable_win64.exe --path .
```

Use the console build for terminal output:

```powershell
Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/run_tests.gd
```

Last local result (Godot `4.8.stable.official.6b1d9928d`):

```text
TAP version 13
ok 1 - initial state
ok 2 - walking moves stage position
ok 3 - auto facing after crossing
ok 4 - light attack hits once for 35
ok 5 - blocking chips 15% and applies blockstun
ok 6 - special requires and spends 50 meter
ok 7 - KO awards one round and enters round_end
ok 8 - best of three ends the match
ok 9 - time-over decides by remaining health
ok 10 - pushboxes keep a 64px gap
ok 11 - input sequence is deterministic
1..11
ALL TESTS PASSED (11 checks)
```

The optional screenshot helper runs the real scene in a window and writes
`screenshot.png`:

```powershell
Godot_v4.8-stable_win64_console.exe --path . --script res://tests/capture.gd
```

## Controls

| Action | Key |
| --- | --- |
| Move | A / D |
| Jump | W |
| Guard | S |
| Light attack | J |
| Heavy attack | K |
| Special (50 meter) | L |
| Reset match | R |
| Quit | Esc |

## Scope and limitations

This sample contains the combat core, one VS-AI scene and its tests. It does
**not** contain the final task brief, starter/reference project split, AI
playtest rubric, exported builds, audio, a second playable character with
unique move data, training mode, remapping, or the full source/licence
register. Those are planned deliverables, not claims about this repository.

## Sources and licence

All code, the SVG icon and all in-game vector shapes were authored for this
sample in this repository. There are no external art, audio, font or plugin
files. Text is rendered with Godot's bundled fallback font. Godot Engine is
MIT-licensed. The sample's source is released under the MIT License in
`LICENSE`.

Built by the ClawHunt team with AI assistance.
