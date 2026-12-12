extends SceneTree
## Dev helper: godot --headless --path . -s res://tests/inspect_model.gd


func _init() -> void:
	var path := "res://assets/models/player.glb"
	for a in OS.get_cmdline_user_args():
		path = a
	var scene: PackedScene = load(path)
	var root := scene.instantiate()
	_dump(root, 0)
	quit()


func _dump(n: Node, depth: int) -> void:
	var extra := ""
	if n is MeshInstance3D and depth > 6:
		pass
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		extra += " aabb=" + str(mi.get_aabb().size.snapped(Vector3.ONE * 0.1))
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s)
			extra += " [%s]" % (m.resource_name if m else "none")
	if n is AnimationPlayer:
		extra = " anims=" + str((n as AnimationPlayer).get_animation_list())
	if n is Skeleton3D:
		var sk := n as Skeleton3D
		var names := []
		for i in sk.get_bone_count():
			names.append(sk.get_bone_name(i))
		extra = " bones=" + str(names)
	print("  ".repeat(depth) + n.name + " (" + n.get_class() + ")" + extra)
	for c in n.get_children():
		_dump(c, depth + 1)
