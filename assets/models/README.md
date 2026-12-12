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
