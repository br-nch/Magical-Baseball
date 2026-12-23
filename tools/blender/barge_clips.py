"""Re-bake Barge's animations into barge.glb without her source mesh, which isn't in the repo.

blender -b -P barge_clips.py    (after changing player.py's solver or clips)

Her armature is rebuilt with a stand-in body, exported, and the new clip data is written over
the old in assets/models/characters/barge.glb. Mesh, skin and materials are left as they are.
"""
import json
import os
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy

import barge_rig
import characters
from common import Builder, export_glb, mat, reset

WIDTH = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}
FLOAT = 5126


def stand_in():
    b = Builder()
    b.ball((0, 0, 1), (0.1, 0.1, 0.1), mat("StandIn", "ffffff"), 8, 6, {"hips": 1})
    return b.make("Barge")


def read(path):
    with open(path, "rb") as f:
        data = f.read()
    size = struct.unpack("<I", data[12:16])[0]
    return json.loads(data[20:20 + size]), bytearray(data[28 + size:])


def write(path, doc, blob):
    doc["buffers"][0]["byteLength"] = len(blob)
    blob = bytes(blob) + b"\0" * (-len(blob) % 4)
    text = json.dumps(doc, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    with open(path, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(blob)))
        f.write(struct.pack("<I4s", len(text), b"JSON") + text)
        f.write(struct.pack("<I4s", len(blob), b"BIN\0") + blob)


def span(doc, i):
    """Byte offset and length of a float accessor."""
    acc = doc["accessors"][i]
    view = doc["bufferViews"][acc["bufferView"]]
    assert acc["componentType"] == FLOAT and "byteStride" not in view
    return view.get("byteOffset", 0) + acc.get("byteOffset", 0), acc["count"] * WIDTH[acc["type"]] * 4


def put(old, old_blob, i, new, new_blob, k):
    """Write new accessor k over old accessor i, or append it if the size changed. Returns its index."""
    at, size = span(new, k)
    data = new_blob[at:at + size]
    to, room = span(old, i)
    source = new["accessors"][k]
    if room == size:
        old_blob[to:to + size] = data
        for key in ("min", "max"):
            if key in source:
                old["accessors"][i][key] = source[key]
        return i
    old_blob.extend(b"\0" * (-len(old_blob) % 4))
    old["bufferViews"].append({"buffer": 0, "byteOffset": len(old_blob), "byteLength": size})
    old_blob.extend(data)
    acc = {key: v for key, v in source.items() if key != "byteOffset"}
    acc["bufferView"] = len(old["bufferViews"]) - 1
    old["accessors"].append(acc)
    return len(old["accessors"]) - 1


def channels(doc, clip):
    return {(doc["nodes"][c["target"]["node"]]["name"], c["target"]["path"]): clip["samplers"][c["sampler"]]
            for c in clip["channels"]}


def main():
    path = os.path.join(characters.OUT, "barge.glb")
    barge_rig.mesh = stand_in
    reset()
    bpy.context.scene.render.fps = characters.P.FPS
    arm, mesh, _ = characters.build("barge")
    for track in arm.animation_data.nla_tracks:
        track.mute = False
    for pb in arm.pose.bones:
        pb.matrix_basis.identity()
    baked = os.path.join(bpy.app.tempdir, "barge_clips.glb")
    export_glb(baked, [arm, mesh], animations=True)

    old, old_blob = read(path)
    new, new_blob = read(baked)
    clips = {clip["name"]: clip for clip in new["animations"]}
    assert set(clips) == {clip["name"] for clip in old["animations"]}, "clip list changed: export her from source"
    for clip in old["animations"]:
        ours, theirs = channels(old, clip), channels(new, clips[clip["name"]])
        assert set(ours) == set(theirs), f"{clip['name']}: bones changed"
        for key, sampler in ours.items():
            source = theirs[key]
            for part in ("input", "output"):
                sampler[part] = put(old, old_blob, sampler[part], new, new_blob, source[part])
            sampler["interpolation"] = source.get("interpolation", "LINEAR")
    write(path, old, old_blob)
    print("BUILT barge clips")


if __name__ == "__main__":
    main()
