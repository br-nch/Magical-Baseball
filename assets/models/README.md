# Prototype models

Built by the scripts in `tools/blender/`. Rebuild with `sh tools/blender/build_player.sh`; don't hand-edit the `.glb` files.

1 unit = 1 m. Characters stand with feet at the origin and face +Z in Godot.

## player.glb

About 1.66 m tall. For team colours, duplicate the `TeamPrimary` and `TeamSecondary` materials and change only `albedo_color`, which keeps the painted texture and the baked vertex shading. Leave texture filtering on linear for the soft N64 look.

| Animation | Length | Loops | Key moment |
|---|---|---|---|
| `idle` | 1.33 s | yes | fielding ready stance |
| `run` | 0.53 s | yes | runs in place |
| `bat_idle` | 0.93 s | yes | batting stance |
| `swing` | 0.80 s | no | bat meets ball at 0.30 s |
| `pitch` | 1.60 s | no | release at 0.97 s |
| `throw` | 0.80 s | no | release at 0.33 s |
| `catch` | 1.07 s | no | glove is out at 0.20 to 0.33 s |

Godot imports these with looping off, so set `loop_mode` on the three that loop.

The batter is right-handed. The pitch arrives from the character's left, so turn the batter side-on to the mound.

## bat.glb, glove.glb, ball.glb

Add a `BoneAttachment3D` under the player's `Skeleton3D`, set its bone to `bat_socket` or `glove_socket`, and add the model as a child with no offset. The ball's radius is 0.075 m.

## characters/: hedgehog.glb, stilts.glb, gremlin.glb

Three test characters with the same animation names and sockets as `player.glb`. Each has its own look on purpose, so don't unify their materials.

- `stilts.glb` is about 3 m tall. Its feet (stilt tips) are still at the origin.
- `gremlin.glb` is about 1.05 m and uses the standard animations, bat and glove. It also has a `tongue` animation (1.07 s): the tongue reaches about 1.2 m forward, fully out from 0.27 to 0.37 s, and is hidden in every other animation. To stick a ball to it, use a `BoneAttachment3D` on `tongue_tip`.
- `hedgehog.glb` is the deliberately modern one: smooth and clean, under the game's normal lighting.

Rebuild with `blender -b -P tools/blender/characters.py`.

## strike_zones.json

Each batter's rulebook strike zone, measured from the batting stance by `tools/blender/strike_zones.py`. Heights are metres above the batter's feet. The batting camera needs to move to frame the zone, since `stilts` is far off the ground.

## characters/triple_t.glb and characters/triple_t_bat.glb

Triple T, a parody log batter with his own face, about 1.8 m, in dark stained wood. Same bones, sockets and animation names as the player; no team colour slots. `triple_t_bat.glb` is his own bat, with the same origin and axis as `bat.glb`, so it goes on `bat_socket` in its place. Textures are painted by `tools/blender/log_guy.py`.

## characters/entity.glb

The Entity, a preview: a pale, hunched figure about 2.25 m tall, in a tattered jersey that is far too big and pants that are too short. Same bones, sockets and animation names as the player; the uniform uses `TeamPrimary` and `TeamSecondary`. Built by `tools/blender/entity.py`.

## characters/butterfingers.glb

Butterfingers, a lanky pitcher about 2.05 m tall in purple overalls with a big droopy mustache and a purple page boy cap. Same bones, sockets and animation names as the player; the uniform under the overalls uses `TeamPrimary` and `TeamSecondary`. Built by `tools/blender/butterfingers.py`.

## characters/tratchuar.glb and tratchuar_wand.glb

Tratchuar, a wizard shortstop in robe and pointed hat. Same bones, sockets and animation names as the player, plus `wand_catch` (36 frames: wand up and out, held from frame 7 to 20, then a flick to float the ball back). His blue robe and gold trim are his own colours and do not change with the team; the stars are painted into the robe texture. `tratchuar_wand.glb` attaches to `bat_socket` and is used both for batting and fielding; he has no glove. Built by `tools/blender/tratchuar.py`.

## Seamus O'Tawny (`characters/seamus.glb`)

An Irish two-way player on the player's own skeleton, with the standard bat, glove, sockets and animation names. The white jersey, blue script and blue cap are fixed and painted into textures; only the pants use `TeamPrimary` and `TeamSecondary`. He bats left: `PlayerFigure.mirror()` flips materials named `...Text` so the lettering still reads. Built by `tools/blender/seamus.py`.

## Occasius (`characters/occasius.glb`)

A broad knight-catcher sealed in blackened steel plate with oil-painted sunset details with a faceless helm, on wider joints than the player's. Standard bat, glove, sockets and animation names, plus a looping `crouch` (the catcher's squat). The tabard and belt use `TeamPrimary` and `TeamSecondary`; rivets, plate edges and dents are painted into the armour texture. Built by `tools/blender/occasius.py`.

## "Deadball" Dooley (the Ghost)

A lanky, moth-eaten 1910s ballplayer glowing a cold spectral blue: handlebar mustache, glowing eyes, a tipped striped pillbox, DOOLEY and an unlucky 13 on his back, wisps where his feet should be and a ball and chain on one leg. Every material is a shade of blue with film grain painted in and a faint glow, so he ignores team colours. He has his own bat (`ghost_bat.glb`) and tiny flat glove (`ghost_glove.glb`). Built by `tools/blender/ghost.py`.

## Grok (`characters/grok.glb`)

A boxy factory robot in putty-coloured enamel, about 1.55 m to the top of the cap and 1.7 m to the antenna tip (the game shows her at 1.08x), with bolt ears and an antenna poking up through her ballcap. Her face screen shows an anime girl: a pink fringe, huge glossy violet eyes, blush and a tiny mouth, painted in pixels. The jersey and cap use `TeamPrimary` and `TeamSecondary`; rivets, chips, hazard stripes and the face are painted textures. Her right forearm is a ball launcher: one rigid octagonal barrel from the elbow to the muzzle, all weighted to `forearm.R` so it only pivots at the elbow (the `hand.R` bone carries no mesh), with a feed hopper on top and two rubber throwing wheels near the end. The muzzle's mouth is 0.19 m past the wrist along the forearm, and a held ball sits at 0.21 m (`ModelDB.LAUNCHER_REACH`), so the barrel aims wherever the forearm points. Her left is a big three-fingered working hand; she has no glove. Same bones and animation names as the player, on wider shoulders, except that `bat_socket` hangs off `hand.L`: she bats with her left hand only. Her `swing` and `bat_idle` keep the launcher tucked at her side, and her `throw` aims the launcher and fires on the usual frame (0.33 s), then takes the recoil. Built by `tools/blender/grok.py`; `blender -b -P tools/blender/characters.py -- grok` rebuilds just her, and `tools/blender/preview.py -- grok` renders her turnaround and poses to `art/previews/grok/`.
