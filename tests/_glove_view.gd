extends SceneTree
var n := 0
func _init() -> void:
	var park := ClassicPark.new(); root.add_child(park); park.build()
	for k in 3:
		var g: Node3D = (load("res://assets/models/glove.glb") as PackedScene).instantiate()
		root.add_child(g)
		g.position = Vector3(-0.6 + k * 0.6, 1.0, -10)
		g.rotation = [Vector3.ZERO, Vector3(0, PI/2, 0), Vector3(0, PI, 0)][k]
		for ax in 3:
			var m := MeshInstance3D.new(); var b := BoxMesh.new()
			b.size = [Vector3(0.3,0.01,0.01), Vector3(0.01,0.3,0.01), Vector3(0.01,0.01,0.3)][ax]
			m.mesh = b; var mat := StandardMaterial3D.new(); mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.albedo_color = [Color.RED, Color.GREEN, Color.BLUE][ax]; m.material_override = mat
			m.position = [Vector3(0.15,0,0), Vector3(0,0.15,0), Vector3(0,0,0.15)][ax]
			g.add_child(m)
	var cam := Camera3D.new(); root.add_child(cam)
	cam.look_at_from_position(Vector3(0, 1.1, -8.2), Vector3(0, 1.05, -10))
func _process(_d: float) -> bool:
	n += 1
	if n == 5:
		root.get_viewport().get_texture().get_image().save_png("/tmp/lab/glove.png"); quit()
	return false
