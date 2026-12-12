# Magical Baseball

A 1v1 arcade baseball game with absurd characters, built in Godot 4.8 (GDScript).
This is the first gameplay prototype: plain players, one park, 3 innings, local 2 players (or vs CPU).

## Run it

- Double-click `play.cmd` (uses Godot at `D:\Tools\Godot`), or `edit.cmd` to open the editor.
- Main menu: stick / WASD to move, **A / Enter** to pick. Versus CPU, Two Players, Tutorial, Draft (listed, not open yet), Options (innings, park, roster; saved between sessions), Quit.
- Tutorial: one card with every control. **A** starts a practice game against the CPU, **B** goes back to the menu.
- Command-line options go after `--`, for example `play.cmd -- --p2cpu --innings=6`.
  See the top of `scripts/main.gd` for all of them (`--bots`, `--log`, `--shots=DIR`, ...).

## Controls (Xbox layout; P1 = first pad, P2 = second pad)

| | Batting | Pitching | Fielding | Running |
|---|---|---|---|---|
| Stick | move the swing ring | aim before the pitch, curve it in flight | run | |
| A | press once the ball is thrown: contact swing. Hold from before the throw, let go to swing: power swing (a ring closes in as it charges, gold at full power) | tap: control pitch (slower, bends a lot). Hold: a ring shrinks onto your aim; let go when it's smallest for a full-speed fastball (it flashes gold) | with stick: throw (right 1B, up 2B, left 3B, down home); alone: throw ahead of the lead runner | |
| B | hold to bunt | changeup | | all runners back |
| X | | | | all runners go one base |
| Y | arm star swing (uses a star) | special pitch (uses a star) | | |
| RB | power (hook only for now) | power | power | |

Keyboard fallback: P1 = WASD + J/K/U/I/O, Enter. P2 = arrows + numpad 1/2/4/5/6, numpad Enter.

How pitching works: aim with the stick (up/down as well as left/right, unlike Mario Baseball), then bend the pitch with the stick in flight. A mistimed fastball is barely faster than a control pitch, and the harder a pitch is thrown the less it bends. Aiming slows while you charge, and well-timed fastballs tire the pitcher twice as fast.

How hitting works: the timing of your swing sets where the ball goes (early pulls, late goes the other way, very early or late goes foul).
The swing reticle has a filled dot in the middle, the sweet spot of the bat, and a dashed circle around it showing everywhere the bat can make contact. A ball on the dot is full-quality contact; quality falls off toward the dashed edge, and outside it you miss. The dashed circle grows with Contact, shrinks while charging, grows with a star swing, and shows bunt reach while you hold B.
Where the ball is on the reticle sets the launch: reticle above the ball hits grounders, below it lifts flies.
Contact or power is decided by when you press A. Pressing after the pitcher lets go is a contact swing, right on the press, with a slightly more forgiving timing window. Holding A from before the throw is a power swing: a ring closes onto the reticle as it charges (full, and gold, after 0.9 s) and letting go swings, so time the let-go to the ball. A part-charged power swing is only partly harder, and power swings have a smaller reach and timing window. Letting go before the throw cancels.

## Character stats

Every player has twelve visible 1-10 stats plus a trajectory, loosely inspired by Mario Superstar Baseball's hidden stats:

- Batting: Slap Power, Charge Power, Contact (ring size and timing window), Bunting, Trajectory (low / medium / high launch tendency).
- Pitching: Fastball (speed), Curve (how much you can bend pitches), Changeup (how slow and deceptive), Stamina (pitches before getting tired).
- Fielding and running: Speed, Arm (throw speed), Glove (catch radius), Reach (catch height; bigger bodies reach higher too).

Press **F1** (or the controller's Back / View button) in a game to open the Stat Lab and drag the sliders for the current batter, pitcher and fielder live.
Stats also have sliders in the Godot Inspector on `CharacterData`. How much each stat matters is set in one place: the helper functions at the bottom of `scripts/data/character_data.gd`.

The strike zone box only shows before the pitch: it disappears the moment the pitcher lets go, so balls and strikes are judged by eye. The box is the rulebook zone stretched 15% taller, and any part of the ball touching it is a strike.

Each batter gets a rulebook strike zone (midpoint of shoulders and belt down to the hollow under the kneecap, 17 inches wide), measured per body model by the art pipeline in `assets/models/strike_zones.json`. The batting camera re-frames for each batter. Set **Options > Roster > Test characters** to swap the test characters (Sonnet, Stilts, Gremlin, Triple T) into both teams.

`tests/batted_ball_report.ps1` summarises hit rates by grounder / liner / fly ball from `--log` runs, for tuning fielder range.

## Layout

- `scripts/main.gd` - boot, the main menu and launching modes. `scripts/core/game_modes.gd` lists the menu entries and saved settings; a new mode (the draft) is an entry there plus a case in `Main._launch()`.
- `scripts/ui/main_menu.gd`, `scripts/ui/menu_style.gd` - the menu and the shared look for menus and cards.
- `scripts/modes/tutorial.gd` - the tutorial's controls card.
- `scripts/gameplay/match_controller.gd` - the game loop and rules (pitch, swing, fielding, running, outs, innings).
- `scripts/core/` - `GameState` (serialisable rules state), `InputFrame` / `InputSource` (local pad, CPU bot; a network source slots in here), `BotInput`.
- `scripts/data/` - `CharacterData` (stats + ability ids), `TeamData`, placeholder rosters.
- `scripts/abilities/` - `AbilityDB` (star swings, special pitches, powers by id), `Power` base class.
- `scripts/stages/` - `Stage` base (bases, fence, fair/foul), `SandlotPark` (the default: model and collision data from the field pipeline) and `ClassicPark` (`--stage=classic`). New parks subclass `Stage`.
- `assets/models/` - player, bat, glove and ball from the art pipeline (`magical-baseball-art`).

World space: 1 unit = 1 m, home plate at the origin, center field toward -Z, first base on +X. Base paths 20 m, mound 13.5 m, fences 48 m (lines) to 58 m (center).

## Online plan

The batter side owns the simulation from the pitch until contact, then the fielding side takes over while the ball is in play.
The match already only reads `InputFrame`s, steps at a fixed 60 Hz, and keeps rules state in `GameState`, so that hand-off can be added without restructuring.
