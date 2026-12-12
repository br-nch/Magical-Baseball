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
- `gremlin.glb` idles, runs and catches on all fours, and sits up to bat, pitch and throw. During `catch` its tongue reaches about 1.1 m forward, fully out from 0.27 to 0.37 s. To stick a ball to it, use a `BoneAttachment3D` on `tongue_tip`. It needs no glove.
- `hedgehog.glb` is the deliberately modern one. Its previews use a warm key light and blue and orange rim lights that touch only the hedgehog. glTF does not carry that, so in Godot put the model on its own render layer and add lights whose cull mask is that layer.

Rebuild with `blender -b -P tools/blender/characters.py`.
