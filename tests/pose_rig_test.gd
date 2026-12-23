extends SceneTree
## Checks the runtime pose solver against the clips the art pipeline baked:
## godot --headless --path . -s res://tests/pose_rig_test.gd

const MODELS := ["player", "butterfingers", "stilts", "gremlin", "entity", "triple_t", "tratchuar", "hedgehog", "grok", "blobber", "goose", "sterling"]


func _init() -> void:
	var worst_all := 0.0
	for id in MODELS:
		var m: Node3D = (load(ModelDB.scene_path(id)) as PackedScene).instantiate()
		get_root().add_child(m)
		var sk := m.find_child("Skeleton3D", true, false) as Skeleton3D
		var ap := m.find_child("AnimationPlayer", true, false) as AnimationPlayer
		var rig := PoseRig.new(sk, id, ap)
		for pair in [["pitch", MotionClips.reference_pitch(), false], ["run", MotionClips.reference_run(), true]]:
			var mine := rig.bake(pair[1], pair[2], pair[0] == "run")
			var theirs := ap.get_animation(pair[0])
			var worst := 0.0
			var worst_bone := ""
			for t in theirs.get_track_count():
				if theirs.track_get_type(t) != Animation.TYPE_ROTATION_3D:
					continue
				var path := theirs.track_get_path(t)
				if not PoseRig.SOLVED.has(String(path).get_slice(":", 1)):
					continue   # extras the solver leaves alone, like Goose's bill
				var mt := mine.find_track(path, Animation.TYPE_ROTATION_3D)
				if mt < 0:
					continue
				for f in range(0, int(round(theirs.length * 30)) + 1, 3):
					var a: Quaternion = theirs.rotation_track_interpolate(t, f / 30.0)
					var b: Quaternion = mine.rotation_track_interpolate(mt, f / 30.0)
					var ang := rad_to_deg(a.angle_to(b))
					if ang > worst:
						worst = ang
						worst_bone = "%s@%d" % [String(path).get_slice(":", 1), f]
			print("%-14s %-6s worst %.2f deg (%s)" % [id, pair[0], worst, worst_bone])
			worst_all = maxf(worst_all, worst)
		m.queue_free()
	print("RESULT ", "PASS" if worst_all < 12.0 else "FAIL", " worst %.2f" % worst_all)
	quit()
