extends SceneTree
func _init() -> void:
	for path in ["res://assets/models/glove.glb", "res://assets/models/characters/tratchuar_wand.glb", "res://assets/models/bat.glb"]:
		var r: Node3D = (load(path) as PackedScene).instantiate()
		for mi in r.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			print(path, " ", m.name, " aabb pos=", m.get_aabb().position, " size=", m.get_aabb().size, " xf=", m.transform)
	quit()
