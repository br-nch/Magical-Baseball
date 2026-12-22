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

## Goose (`characters/goose.glb`)

One hostile Canada goose in a ballcap, about 0.8 m to the top of the cap. Standard sockets and animation names: the wings are the arms, so the wingtips grip the standard bat and wear `goose_glove.glb` (the standard glove at 60%). The long neck rides on the `head` bone from its base, so turning the head swings the whole neck. A `jaw` bone opens the lower bill: it honks during `pitch` (open from about 0.17 to 0.67 s) and in its own `honk` clip (1.33 s, neck thrust out, wings spread, bill open from 0.17 to 1.27 s). Only the cap uses `TeamPrimary` and `TeamSecondary`; feather scallops, the chinstrap and the furious eye are painted on. Its strike zone is the smallest on the roster. Built by `tools/blender/goose.py`.

## Sterling (`characters/sterling.glb`)

A butler on the player's own skeleton: black tailcoat with tails to the knee, starched shirt front and black bow tie painted on, white gloves, pressed trousers with a satin stripe, slicked hair greying at the temples and one eyebrow permanently raised. The waistcoat is `TeamPrimary` and its buttons `TeamSecondary`; everything else keeps its own colours. Standard bat and animation names, his own white glove (`sterling_glove.glb`, on `glove_socket`) and a silver platter (`sterling_platter.glb`).

- Put the platter on a `BoneAttachment3D` for `platter_socket` (on the right hand), with no offset. It sits level whenever he is in `carry` or `serve`; hide it while he bats.
- `platter_ball` is the centre of a ball resting on the platter: attach the ball there with no offset.
- `carry` (0.53 s, loops): an upright run with the platter held high and the other hand behind his back. Set `loop_mode` on it like `run`.
- `serve` (0.87 s): presents the platter low and forward with a slight bow; it is furthest out from 0.33 to 0.53 s, the moment to count a tag or a delivered force out.

Built by `tools/blender/sterling.py`.

## Wilbur (`characters/wilbur.glb`)

A goat-faced farm boy who is only about half a man, an homage to Wilbur Whateley from The Dunwich Horror (original design). His right arm has swollen into a ribbed, fleshy cannon with eyes in the hide, feelers round the muzzle and a clutch of tentacles underneath for a hand; the barrel sits on the outside of the wrist so the bat stays clear of it. Below the knee his legs bend back like a goat's and end in three long clawed toes, and more tentacles hang out from under his untucked jersey. Player's skeleton, standard bat, glove and animation names. He bats one-handed with his human hand, so his `bat_socket` hangs off `hand.L` (next to `glove_socket`) and the cannon hangs back by his hip in `bat_idle`, `swing` and the game's own `bunt` (`PoseRig.retarget`). The jersey and cap use `TeamPrimary` and `TeamSecondary`; flesh and leg scales are painted tiles. Built by `tools/blender/wilbur.py`.

## Home Run (`characters/home_run.glb`)

A yellow-skinned, balding, paunchy everyman dad and offense-first catcher: a round belly under an untucked jersey, a flat-sided thumb-shaped head, two lonely wisps on top, big touching bulging eyes, a tiny nose and a tan bulging muzzle with a wide grin. Standard bat, glove, sockets and animation names, plus the catcher's looping `crouch` (shared with Occasius). The jersey, pants and socks use `TeamPrimary` and `TeamSecondary`; skin, hair and shoes are fixed colours. Built by `tools/blender/home_run.py`.

## Pierrot (`characters/pierrot.glb`)

The sad clown of the commedia dell'arte, on the player's own skeleton with the standard bat, glove, sockets and animation names. A loose white blouse with three black pom-poms and a pleated ruff, billowing sleeves, wide white trousers and black slippers. White greasepaint face with high sad brows and one painted tear; a black skullcap shows under the ballcap, snug where the house head has hair. Only the ballcap takes team colours (`TeamPrimary` crown, `TeamSecondary` brim, button and sparkle); the costume is always white. Built by `tools/blender/pierrot.py`.

`tools/blender/preview.py -- <id>` renders a sign-off sheet (front, face, back, batting, pitching, swing) to `art/previews/<id>.png`, and `characters.py -- <id>` rebuilds just that character.

## Grok (`characters/grok.glb`)

A boxy factory robot in putty-coloured enamel, about 1.55 m to the top of the cap and 1.7 m to the antenna tip (the game shows her at 1.08x), with bolt ears and an antenna poking up through her ballcap. Her face is a monochrome pocket LCD behind glass, with a green power light, showing 1-bit anime pixel art in dark ink on a lit mint panel (a 64x44 cell grid): a side-swept fringe, one heavy-lidded winged eye, a wink, a glossy smirk, a beauty mark, blush, a heart and sparkles. The jersey and cap use `TeamPrimary` and `TeamSecondary`; rivets, chips, hazard stripes and the face are painted textures. Her right forearm is a ball launcher: one rigid octagonal barrel from the elbow to the muzzle, all weighted to `forearm.R` so it only pivots at the elbow (the `hand.R` bone carries no mesh), with a feed hopper on top and two rubber throwing wheels near the end. The muzzle's mouth is 0.19 m past the wrist along the forearm, and a held ball sits at 0.21 m (`ModelDB.LAUNCHER_REACH`), so the barrel aims wherever the forearm points. Her left is a big three-fingered working hand; she has no glove. Same bones and animation names as the player, on wider shoulders, except that `bat_socket` hangs off `hand.L`: she bats with her left hand only. Her `swing` and `bat_idle` keep the launcher tucked at her side, and her `throw` aims the launcher and fires on the usual frame (0.33 s), then takes the recoil. Built by `tools/blender/grok.py`; `blender -b -P tools/blender/characters.py -- grok` rebuilds just her, and `tools/blender/turnaround.py -- grok [outdir] [--quick]` renders her turnaround and every pose separately (with a ball in the launcher) for checking.

## Barge

Built from a mesh Isaac supplied (an OBJ, not committed to the repo), imported unchanged by `tools/blender/barge_rig.py`, painted with the textures Isaac supplied (head, body and a small accent swatch, on the model's own UVs; the hair is the swatch's flat blue) and skinned to the standard skeleton. The skeleton's joints are moved to sit inside the model, like the other non-standard bodies, so the shared animations, bat and glove sockets all work. About 2.1 m tall with the hair. The mesh is dense (about 5 MB as a glb), much heavier than the other characters. The textures are embedded in the glb; the source images are not committed. Her dress is a fixed green with no team colours.

Rebuild just her with `BARGE_OBJ=path/to/model.obj BARGE_TEXTURES=path/to/folder blender -b -P tools/blender/characters.py -- barge` and render her preview sheet with `BARGE_OBJ=... BARGE_TEXTURES=... blender -b -P tools/blender/preview.py -- barge art/previews/barge.png`.

## Blobber (`characters/blobber.glb`)

An all-consuming green ooze from a pulp horror paperback, about 1 m tall (Gremlin size). A deliberate style break: one smooth, high-resolution (about 80k triangles), glossy skin of clear green goo (`BlobberGoo`, flat colour, alpha 0.38, faint glow), with opaque things he has eaten floating inside: two baseballs, a bone and a red cap. His face is a round white mask with a smiley face (`BlobberMask`) pressed into the front of the goo. Never takes team colours. Same bones, sockets and animation names as the player, on gremlin-sized joints, plus:

- `pseudopod` (child of `bat_socket`, +Y along the club): his bat is part of his body. Its scale is keyed `1` in `bat_idle` and `swing` and tucked to a nub `(0.55, 0.06, 0.55)` in every other clip, so don't attach `bat.glb`. To grow the club on its own, multiply the bone's Y scale after the AnimationPlayer has run (a `SkeletonModifier3D` is simplest); the club is 0.72 m from the palm at scale 1.
- `pseudopod_tip` at the end of the club, for contact and ball effects.
- `belly_socket` (on the spine), the middle of the goo, for a swallowed pitch.
- `mask` (on the chest) carries the mask, on the flat front of the goo between his arms. It is a decoration, not his eyes, so it never turns with the head. It must not grow with him: set its scale to `1 / body scale`, after the AnimationPlayer like the club.

Scale the whole model uniformly for his growth; the strike zone in `strike_zones.json` scales with it, and the club's extra stretch goes on top. He uses the standard glove. Built by `tools/blender/blobber.py`; review renders by `tools/blender/blobber_preview.py` (`art/previews/blobber.png`, `blobber_growth.png`).
