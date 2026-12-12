# Magical Baseball

A 1v1 arcade baseball game with absurd characters, built in Godot 4.8 (GDScript).
This is the first gameplay prototype: plain players, one park, 3 innings, local 2 players (or vs CPU).

## Run it

- Double-click `play.cmd` (uses Godot at `D:\Tools\Godot`), or `edit.cmd` to open the editor.
- Title screen: **A / Enter** = 2 players on one screen, **X / U** = play the CPU.
- Command-line options go after `--`, for example `play.cmd -- --p2cpu --innings=6`.
  See the top of `scripts/main.gd` for all of them (`--bots`, `--log`, `--shots=DIR`, ...).

## Controls (Xbox layout; P1 = first pad, P2 = second pad)

| | Batting | Pitching | Fielding | Running |
|---|---|---|---|---|
| Stick | move the swing ring | aim before the pitch, curve it in flight | run | |
| A | swing (hold before the pitch to charge, release to swing) | fastball | with stick: throw (right 1B, up 2B, left 3B, down home); alone: throw ahead of the lead runner | |
| B | hold to bunt | changeup | | all runners back |
| X | | control pitch (slower, curves a lot) | | all runners go one base |
| Y | arm star swing (uses a star) | special pitch (uses a star) | | |
| RB | power (hook only for now) | power | power | |

Keyboard fallback: P1 = WASD + J/K/U/I/O, Enter. P2 = arrows + numpad 1/2/4/5/6, numpad Enter.

How hitting works: the timing of your swing sets where the ball goes (early pulls, late goes the other way, very early or late goes foul).
The ring versus the ball sets the launch: ring above the ball hits grounders, below it lifts flies. Charging hits harder with a smaller ring and window.

## Layout

- `scripts/gameplay/match_controller.gd` - the game loop and rules (pitch, swing, fielding, running, outs, innings).
- `scripts/core/` - `GameState` (serialisable rules state), `InputFrame` / `InputSource` (local pad, CPU bot; a network source slots in here), `BotInput`.
- `scripts/data/` - `CharacterData` (stats + ability ids), `TeamData`, placeholder rosters.
- `scripts/abilities/` - `AbilityDB` (star swings, special pitches, powers by id), `Power` base class.
- `scripts/stages/` - `Stage` base (bases, fence, fair/foul) and `ClassicPark`. New parks subclass `Stage`.
- `assets/models/` - player, bat, glove and ball from the art pipeline (`magical-baseball-art`).

World space: 1 unit = 1 m, home plate at the origin, center field toward -Z, first base on +X. Base paths 20 m, mound 13.5 m, fences 48 m (lines) to 58 m (center).

## Online plan

The batter side owns the simulation from the pitch until contact, then the fielding side takes over while the ball is in play.
The match already only reads `InputFrame`s, steps at a fixed 60 Hz, and keeps rules state in `GameState`, so that hand-off can be added without restructuring.
