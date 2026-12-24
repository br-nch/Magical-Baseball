# Magical Baseball

A 1v1 arcade baseball game with absurd characters, built in Godot 4.8 (GDScript).
This is the first gameplay prototype: plain players, one park, 3 innings, local 2 players (or vs CPU).

## Run it

- Double-click `play.cmd` (uses Godot at `D:\Tools\Godot`), or `edit.cmd` to open the editor.
- Main menu: stick / WASD to move, **A / Enter** to pick. 1 Player (against the CPU) and 2 Players both open character select, which starts with a coin flip for first pick, then a snake draft: one pick, then two each. Options has innings, park and volume, saved between sessions.
- How to Play: every button for batting, pitching, fielding and running, read from `Hud.CONTROLS`. **A** starts a practice game against the CPU, **B** goes back.
- Command-line options go after `--`, for example `play.cmd -- --p2cpu --innings=6`.
  See the top of `scripts/main.gd` for all of them (`--bots`, `--log`, `--shots=DIR`, ...).

## Controls (Xbox layout; P1 = first pad, P2 = second pad)

| | Batting | Pitching | Fielding | Running |
|---|---|---|---|---|
| Stick | move the swing ring | before the pitch: left/right walks the mound, up/down stands tall or crouches (sets roughly where it goes); after the release: steer the ball | run | |
| A | press once the ball is thrown: contact swing. Hold from before the throw, let go to swing: power swing (a ring closes in as it charges, gold at full power) | tap: control pitch (slower, bends a lot). Hold: a ring shrinks onto your aim; let go when it's smallest for a full-speed fastball (it flashes gold) | throw home | |
| B | hold to bunt | tap: changeup. Hold: the same shrinking ring as A; let go when it's smallest for a slower changeup that fades more (the batter can't tell A from B by the ring) | throw to first | all runners back |
| X | | | throw to third | all runners go one base; hold: they keep going base to base until you let go |
| Y | arm star swing (uses a star) | special pitch (uses a star) | throw to second | |
| RB | power (if the character has one; Grok's works before the throw) | power | power | |
| LT | | | dive the way the stick points (low balls only; he's down for a moment after). Gremlin shoots his tongue out instead: longer and quicker than a dive but narrow, and he can't move until it's back | |
| RT | | | jump (nearly a metre more reach overhead) | |

START (or Esc) pauses: resume, or quit to the main menu. A controller stays with its player; if one drops out mid-game the game pauses until you plug it back in or resume (on the keyboard, or a spare controller).

Keyboard fallback: P1 = WASD + J/K/U/I/O, Enter, E = dive, Space = jump. P2 = arrows + numpad 1/2/4/5/6, numpad Enter, 7 = dive, 0 = jump.

How pitching works: there is no aiming reticle. Before the pitch the stick sets roughly where the pitch goes and the pitcher's body shows it: left/right walks him along the mound (pitch goes in or out), up makes him stand tall on his toes and release high (high pitch), down makes him crouch and release low (low pitch). Pitches scatter a few centimetres around that spot, more when the pitcher is tired. After the release the stick steers the ball. A mistimed fastball is barely faster than a control pitch, and the harder a pitch is thrown the less it bends. Walking slows while you charge, and well-timed fastballs tire the pitcher twice as fast.

How hitting works: the timing of your swing sets where the ball goes (early pulls, late goes the other way, very early or late goes foul). Contact right on the rim of the dashed circle is sometimes only a nick, a foul tip: if the catcher holds it, it's a strike and can be strike three; if he drops it, it's a plain foul.
The swing reticle has a filled dot in the middle, the sweet spot of the bat, and a dashed circle around it showing everywhere the bat can make contact. A ball on the dot is full-quality contact; quality falls off toward the dashed edge, and outside it you miss. The dashed circle grows with Contact, shrinks while charging, and grows with a star swing. It goes away while you hold B to bunt.
Tratchuar's reticle is his wand instead of a circle: a star, about as much area as the circle he'd have, plus a thin handle back toward his hands. The star works like any bat (full quality in the small star in the middle, falling off to its edge). A ball off the handle is always hit weakly, and a bunt off the handle rolls foul. The shape comes from `bat_shape` in the character file (`scripts/gameplay/bat_shape.gd`); `tests/bat_shape_test.gd` checks it.
Where the ball is on the reticle sets the launch: reticle above the ball hits grounders, below it lifts flies.
Bunting: hold B and the batter squares around (bat level across the plate, legs bending as the stick moves the bat up and down); let go before the ball arrives to pull the bat back and take the pitch. There is no circle on a bunt: the stick moves the bat itself, and you aim with its fat end. The reach around it is a bit bigger than a swing's since there's no timing, and where the ball meets the bat places the bunt: right on the fat end is a soft roller that dies near the plate, left or right of it pushes it down the third or first base line (the outer edge rolls foul, and a foul bunt with two strikes is strike three), bat below the ball pops it up, bat above the ball chops it hard into the dirt. Good bunters (Bunting stat) get a bigger reach, deader bunts and less scatter. Once the pitcher commits, the third baseman charges in on a batter showing bunt, so showing it early and pulling back to swing is a real option.
Contact or power is decided by when you press A. Pressing after the pitcher lets go is a contact swing, right on the press, with a slightly more forgiving timing window. Holding A from before the throw is a power swing: a ring closes onto the reticle as it charges (full, and gold, after 0.9 s) and letting go swings, so time the let-go to the ball. Starting the hold up to 0.2 s after the throw still counts. A part-charged power swing is only partly harder, and power swings have a smaller reach and timing window. Letting go before the throw cancels.

The ball never goes under the ground: a pitch steered into the dirt skips up off it (and is a ball if you take it), and hits bounce and roll over the mound and the hill. It spins too: backspin on fastballs, flies and throws, less on a changeup, the axis leaning with the break, and rolling on the ground. The spin is looks only. `tests/ball_ground_test.gd` checks all of it.

## Clubs and the HUD

Versus CPU and Two Players open on **Pick a team** (`scripts/ui/team_select.gd`), a wall of felt pennants: eight clubs, plus two made-up teams the players put together themselves (**Y** on one changes its place, name and two colours; saved between sessions). Both sides pick at once and can't take the same tile; the CPU picks after you. When the two main colours are too alike, the home side swaps its colours round, or wears white or black if that doesn't help.

Clubs, and the places, nicknames and colours for made-up teams, are lists in `scripts/data/clubs.gd`. `GameModes.TEAMS` holds the two playing now; anything that skips the screen gets the first two clubs. Colors feed the TeamPrimary / TeamSecondary uniform materials. Every club and nickname has a 16x16 pixel logo named after its short name, drawn in `tools/teams/draw.py` and `draw_more.py`; run `python tools/teams/export.py` to write `assets/teams/<short>.png`. `tests/clubs_test.gd` checks logos, colours and saving.

The in-game HUD (`scripts/ui/hud.gd`) keeps text to a minimum: a score bug top left (logos, runs, stars left, inning arrow, bases, ball / strike / out dots), a batter chip and a pitcher chip before each pitch (icon, number, rating pictures with stars, which side the batter hits from, the pitcher's arm-left bar and pitch count), big call-outs in the middle, and one row of button pictures along the bottom for each human player (CPU sides get none). What the buttons say for each role is the `CONTROLS` table at the top of `hud.gd`: change a binding there and the strip follows.

## Characters

Every character is one file in `data/characters/<id>.tres` (open it in the Godot Inspector). Adding a character is adding a file: the character select screen and the draft pick it up through `CharacterDB`. A file holds:

- Name: `display_name` (shown everywhere), and optionally `full_name` with a nickname, shown under the name on the select screen (`"Dead Ball" Dooley`).
- Model: `model_id` (`assets/models/characters/<id>.glb`, blank = the standard player), `bat_id` (blank = `<model_id>_bat.glb` if it exists, else the standard bat), glove `<model_id>_glove.glb` if it exists (else the standard glove), `model_scale`, skin colour. Team colours come from the TeamPrimary / TeamSecondary materials on the model. Home Run and Pierrot leave those out on purpose: their colours are fixed on every team.
- Strike zone: measured per model by the art pipeline (`assets/models/strike_zones.json`); `strike_zone_override` in the file wins if set.
- Hidden stats (1 to 10), each feeding a visible rating that players see as 0.5 to 5 stars:
  - Power: Slap Power, Charge Power
  - Contact: Contact, Bunting
  - Speed: Speed
  - Fielding: Glove (catch radius), Reach (catch height, on top of body size), Sure Hands (bobbles and wild throws)
  - Arm: Arm (throw speed)
  - Pitching: Velocity (every pitch, the fastball most), Control (how much a pitch bends in flight), Stamina. These three also show as their own stars on the select screen's pitching page. Changeup is a hidden pitch quirk players discover.
- Profile (the select screen's info page): bats Right / Left / Switch (switch hitters take the side opposite the pitcher's arm), throws, hit height (ground ball / line drive / fly ball), hit direction (pull / straightaway / opposite field) and spread (tight / normal / spray).
- Abilities: star swing, special pitch and `powers` (a list, only the first is used so far; see `AbilityDB`). A power is a script extending `Power` (`scripts/abilities/power.gd`, which lists every hook: batting, pitching, running, fielding). The match keeps one per character for the whole game (`MatchController.power_of`), so a power can remember things in plain variables. Pierrot's (`scripts/abilities/heartbreak.gd`) shows on his body through `scripts/gameplay/sad_mood.gd`.
  - Home Run's donut (`scripts/abilities/donut.gd`): RB before the pitch and he eats a donut (no star). For the rest of that at-bat a homer scores one extra run, but on any other hit he strolls to first at about half speed; from first on he runs normally. The frosting on his face shows it's on. If the pitcher starts his windup mid-donut he bolts the rest, so eating never delays the game. Animation: `scripts/gameplay/donut_snack.gd` on top of the `eat_donut` and `stroll` clips in `motion_clips.gd`; rules checked by `tests/donut_power_test.gd`.
  - Long Legs (Stilts, `long_legs`): catches higher and wider than anyone, but nothing below 0.9 m, so grounders and throws in the dirt go between his stilts. The dive button tips him over like a tree (`TimberMove`), the only way he stops a ball on the ground; he is slow to get up. Teammates fetch balls he can't pick up. `tests/long_legs_test.gd` checks it, and `tests/power_report.gd` plays CPU games with a power on and off to see what it's worth in the field.

Pictures: the select screen shows a headshot rendered live from each character's 3D model (`scripts/ui/portraits.gd`; `headshot_frame` in the file adjusts the framing for odd body shapes). Small icons next to names use `assets/icons/<id>.png` when it exists, otherwise the headshot (`Portraits.icon(c)`).

Spirit models listed in `ModelDB.SPECTRAL` (Dead Ball Dooley, the Ghost) get `Spectral` (`scripts/gameplay/spectral.gd`): a newsreel flicker on their glow and clips stepped at 14 poses a second (swings stay smooth, they are driven frame by frame).

Grok, the robot, has a ball launcher for a right forearm and one real hand. Her file sets `barehanded` (no glove: the left hand catches) and her model hangs `bat_socket` off the left hand, so she swings one-handed. One-handed batters bat from the side of that hand, so she and Wilbur are lefties. The launcher is one rigid barrel from the elbow, and `ModelDB.LAUNCHER_REACH` puts a held ball in its mouth, straight on from the elbow through the wrist (`PlayerFigure.hold_world()`), so throws and pitches leave from there. `MotionClips.for_model()` swaps in her own pitching-machine deliveries (feed the hopper, level the barrel, fire, recoil) and a one-handed bunt.

Grok's power, **Overturned call** (`scripts/abilities/overturned_call.gd`): RB while batting, any time before the ball leaves the pitcher's hand, on as many pitches as she likes. If she takes that pitch the call is turned round: a strike counts as a ball, but a ball counts as a strike. Swinging or bunting wastes it for that pitch. It's secret (`Power.is_secret()`): nothing shows on screen, only the batter's own controller buzzes. Instead of the call, `CallReview` (`scripts/gameplay/call_review.gd`) cuts to her while somebody asks "grok is this true?" (`scripts/ui/fact_check_card.gd`, and `GrokScreen` for her face). The CPU uses it now and then, more often with three balls or two strikes. `tests/overturned_call_test.gd` checks the rules.

**Relationships** are pairs of character ids in `data/relationships.json`, under `friends` or `enemies` (list a pair once, it goes both ways; anyone unlisted is neutral). A friend on base makes the batter better (bigger swing ring and timing window, harder hits), an enemy on base makes them worse, and an enemy on the mound is a bonus of its own. Runners count as one mood: whichever kind there are more of. In the field, throws to a friend are faster and straighter, throws to an enemy slower and wilder. The numbers are the tables at the top of `scripts/data/relationships.gd`; `--log` prints the batter's mood. `tests/relationship_test.gd` checks the file and the effects.

The roster is exactly eighteen, two teams of nine, so a full draft uses everybody. Goose can honk at bat (`HonkPower`, RB): once the pitcher has had three seconds to throw, a honk makes him throw at once, whatever he was charging as far as it had got, or a plain control pitch if he wasn't. Sterling runs three times as fast once the ball is on his platter (`PlatterRun`), but has one of the worst arms in the game.

Blobber eats pitches (`PitchEater`): RB at bat, before the pitch (press again to change his mind) or while it is in the air, and he swallows it wherever it goes. It always counts as a strike, so with two strikes he is out, but he grows each time and stays that size all game, at the plate, on the bases and in the field. His strike zone grows with him and his bat grows faster. Bigger also means he covers a bit more in the field; his running speed never changes. The numbers are at the top of `scripts/abilities/pitch_eater.gd`. The balls he has eaten float in his belly. His bat is part of his model (`ModelDB.BODY_BATS`), so he never holds or tosses one.

Sonnet's power is Ridiculous Speed (`scripts/abilities/ridiculous_speed.gd`): 2.5 times the speed any stat allows, first base in about a second. The bases are all upside. In the field Sonnet runs like on ice: the stick only pushes, so getting going, stopping and turning take room, and dives and jumps carry the momentum along. `BOOST` and `SKID_TIME` at the top of the file set how fast and how slippery. The CPU is late off the mark with Sonnet and brakes too late (`SKID_REACTION`, `SKID_BRAKE` in `bot_input.gd`), so it runs past balls. `tests/sonnet_speed_test.gd` checks it.

**Character select** (1 Player and 2 Players): a coin flip (`CoinFlip`; A skips it, `--first=1|2` fixes it) says who picks first, then the sides draft nine each in snake order (`DraftOrder`); a picked character is gone for the other side. The heads sit on one felt strip per category (`category` in the character file, listed in `CharacterDB.CATEGORIES`; a category nobody is in doesn't show, and a big one wraps). Stick moves, A picks, then the stick and A choose an open spot on your diamond, and that ends the turn. B backs out of placing, undoes your last pick, or goes back before your first one. Y shows pitching stars, X shows more info (hit profile, friends, enemies, powers), START fills the rest at random. Pick order is the starting batting order. Once both sides have nine, the **lineups** screen opens: each team on a drawn diamond with the batting order beside it, with positions as placed in the draft (START right away plays that). Stick jumps between players on the field and rows of the order; A picks one up, A on another swaps them (on the field: positions, on the order: batting slots). Y re-deals the positions at random, START is ready (B to change). The screen deliberately shows no "best position" hints; anyone can play anywhere and pitchers bat (no DH). There is no automatic optimal placement. The CPU places each pick on the best of three random open spots (`RosterFactory.cpu_spot`), and whole teams the same way (`cpu_positions`): a bit better than random, nowhere near optimal.

How much each stat matters is set in one place: the helper functions at the bottom of `scripts/data/character_data.gd`.

Press **F1** (or the controller's Back / View button) in a game to open the Stat Lab and drag the sliders for the current batter, pitcher and fielder live.

The strike zone box only shows before the pitch: it disappears the moment the pitcher lets go, so balls and strikes are judged by eye. Any part of the ball touching the top or bottom of the box is a strike; off the sides the middle of the ball may be only a sliver (4 cm) outside, so the zone plays about as wide as the plate.

Each batter gets a rulebook strike zone (midpoint of shoulders and belt down to the hollow under the kneecap, 17 inches wide), measured per body model by the art pipeline in `assets/models/strike_zones.json`. The zone is as wide as the plate on the field (0.6 m, scaled up like the ball), not the real 17 inches, and its height is the rulebook height stretched by a quarter. For batters with a raised zone (Stilts, the Entity, Butterfingers, Barge) an unaimed pitch only follows the zone about two thirds of the way up (`RAISED_ZONE_FOLLOW`), so the pitcher has to aim up; full stick up always reaches the top of the zone. The batting camera is a catcher cam: low, from about where the catcher's eyes are, so the zone faces it nearly square on (the catcher is hidden in that view only), nudged to the batter's side of the plate, and re-frames for each batter; it cuts to the field the moment the ball is hit. While a pitch is in the air the ball gets a dark rim so it reads against the field. Games that skip character select (the practice game, `--p2cpu`, `--2p`, `--bots`) deal both teams at random from the same eighteen.

`tests/batted_ball_report.ps1` summarises hit rates by grounder / liner / fly ball from `--log` runs, for tuning fielder range.

## Sound

Every sound goes through `Sfx` (`scripts/audio/sfx.gd`). A sound is a file, `assets/sounds/<name>.wav` (or `.ogg` for long ones), or several takes of it (`<name>_1.wav`, `<name>_2.wav`, ...) picked at random; names can include a folder.

- In a match: `sound(&"powers/honk", volume_db, pitch, at, bus)` on `MatchController` (all but the name optional; `at` is a spot in the park, leave it out for a sound that is equally clear from every camera), and `sound_loop(name, volume_db, bus)` for one that repeats. Both keep quiet in the game behind the menu, pause with the game and stop when it ends.
- In menus: `Sfx.ui(name)`.
- Buses are in `default_bus_layout.tres`: SFX, Voice, Crowd and UI into Master, which has a limiter. Sound and Crowd volume are in the Options menu.
- The files are made by Python scripts in `tools/sounds/` (needs numpy) with shared building blocks in `synth.py`. After adding files, open the project once and commit the `.import` files too.
- Bat on ball is `BatSounds` (`scripts/audio/bat_sounds.gd`): good contact snaps, louder and fuller with speed; mishits are hollow off the end of the bat (or early), a dull buzz off the hands (or late), a thin slap over or under the ball. Bunts and foul tips have their own, Blobber splats and Tratchuar's wand chimes. The cutoffs are at the top of the file. `tests/bat_sound_test.gd` checks them.
- `tests/sound_test.gd` checks the setup.
- Pitches, swings, gloves, throws, bounces, fences, footsteps, dives, slides and the umpire's calls are in `scripts/audio/field_sounds.gd` (`MatchController.sounds`). The ball says what it hits through `Ball.hit`; a park says what its outfield wall is made of in `fence_is_at` and names what its scenery is made of in `add_scenery_collision`. A pitch sounds the same leaving the hand whatever it is, so listening never gives it away. `tests/field_sounds_test.gd` checks what plays when. The umpire's voice is made by `tools/sounds/umpire.py`, which needs a voice model (link at the top of the file).
- The crowd is `Crowd` (`scripts/audio/crowd.gd`): a murmur that gets restless with the count, the runners and the score, and a table of what they do when something happens. New moment in a match: `crowd.react(&"cheer", team)`, where `team` is who it was good for (they lean towards the home side). The files are built by `tools/sounds/crowd.py` from public domain recordings in `tools/sounds/crowd_sources/` plus made-up voices. `tests/crowd_test.gd` checks the reactions.

## Layout

- `scripts/main.gd` - boot, the main menu and launching modes. `scripts/core/game_modes.gd` lists the menu entries and saved settings; a new mode is an entry there plus a case in `Main._launch()`.
- `scripts/ui/main_menu.gd` - the main menu and options.
- `scripts/ui/menu_art.gd` - the look of the menus: felt pennants and banners (`shaders/felt.gdshader`), varsity lettering, jersey-script title, button pictures. Fonts are Molle, Graduate and Zilla Slab (`assets/fonts/`, all OFL). `menu_style.gd` is the older, darker look, still used by the HUD, character select and Stat Lab. Keep menu text short: no descriptions under rows.
- `scripts/modes/tutorial.gd` - the How to Play card.
- `scripts/gameplay/match_controller.gd` - the game loop and rules (pitch, swing, fielding, running, outs, innings).
- `scripts/gameplay/fielder_anim.gd`, `fielding_pose.gd`, `fielding_ik.gd` - how fielders look while fielding: the glove meets the ball (crouch, lunge, hop, dive), the ball sits in the glove, moves to the throwing hand and leaves from it; tags; Tratchuar's wand, Gremlin's tongue. Visual only. What the dive button does is in `dive_move.gd`, and Gremlin's version in `tongue_move.gd`. `tests/fielding_drill.gd` films scripted drills of each.
- `scripts/gameplay/dive_move.gd` - what the dive button does (speed, reach, time on the ground, pose). A character with a move of their own instead gets a subclass returned from `DiveMove.for_character()`.
- `scripts/core/` - `GameState` (serialisable rules state), `InputFrame` / `InputSource` (local pad, CPU bot; a network source slots in here), `BotInput`.
- `scripts/data/` - `CharacterData` (stats, ratings, profile, ability ids), `CharacterDB` (loads `data/characters/`), `TeamData`, `RosterFactory` (teams from picks).
- `scripts/ui/character_select.gd` - the character select screen.
- `scripts/ui/lineup_screen.gd` - positions and batting order on a drawn diamond, after character select.
- `tests/character_test.gd` - checks the character files and team building: `godot --headless -s tests/character_test.gd`.
- `tools/icons/export.py` - redraws the 24x24 pixel icons in `assets/icons/` (one per character id, heads only). Edit the pixel art in `tools/icons/draw.py`, then run `python tools/icons/export.py`; it refuses art that would poke out of the round plates on the fielding screen and lists characters with no icon.
- `scripts/abilities/` - `AbilityDB` (star swings, special pitches, powers by id), `Power` base class.
- `scripts/stages/` - `Stage` base (bases, fence, fair/foul), `SandlotPark` (the only park in the menu, where it's called "Classic": model and collision data from the field pipeline) and `ClassicPark` (the plain starter park, `--stage=starter` only). New parks subclass `Stage`.
- `scripts/gameplay/batter_animator.gd` - batting animation on top of the clips: the swing goes where you aimed (stride, shoulder tilt and wrists), the clip's contact frame is moved to when the ball arrives so the bat's sweet spot is on the ball, early contact is out in front and late is deep, plus the power-swing coil, squared bunt, star/power swing trail, over-swing on big misses and the bat toss after a hit. Measures each body and bat once, so new characters need nothing extra. `tests/swing_lab.gd` replays scripted pitches at every body for checking it frame by frame (see the top of the file).
- `scripts/gameplay/pose_mirror.gd` - left-handed batters play the right-handed clips mirrored at the bone level; the model itself is never flipped, so lettering and faces read the right way round. One-handed batters (Grok, Wilbur) keep the bat in the same hand instead of trading arms (`tests/one_hand_test.gd`).
- `assets/models/` - player, bat, glove and ball from the art pipeline (`magical-baseball-art`).

World space: 1 unit = 1 m, home plate at the origin, center field toward -Z, first base on +X. Base paths 20 m, mound 13.5 m, fences 40 m (left line), 50 m (right line) and 58 m (center).

## Online plan

The batter side owns the simulation from the pitch until contact, then the fielding side takes over while the ball is in play.
The match already only reads `InputFrame`s, steps at a fixed 60 Hz, and keeps rules state in `GameState`, so that hand-off can be added without restructuring.
