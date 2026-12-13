extends SceneTree
func _init() -> void:
	for id in ["", "stilts", "gremlin", "tratchuar", "hedgehog", "entity"]:
		var path := "res://assets/models/player.glb" if id == "" else "res://assets/models/characters/%s.glb" % id
		var root: Node3D = (load(path) as PackedScene).instantiate()
		var sk := root.find_child("Skeleton3D", true, false) as Skeleton3D
		print("== ", id)
		for b in ["hips","spine","chest","head","upper_arm.L","forearm.L","hand.L","glove_socket","upper_arm.R","forearm.R","hand.R","bat_socket","thigh.L","shin.L","foot.L"]:
			var i := sk.find_bone(b)
			var g := sk.get_bone_global_rest(i)
			print("  %-13s o=%s  y=%s z=%s" % [b, g.origin.snapped(Vector3.ONE*0.01), g.basis.y.snapped(Vector3.ONE*0.01), g.basis.z.snapped(Vector3.ONE*0.01)])
		root.free()
	quit()
