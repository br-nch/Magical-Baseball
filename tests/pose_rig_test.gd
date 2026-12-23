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
	var rolled := _rolled_limbs()
	for r in rolled:
		print("ROLLED ", r)
	print("RESULT ", "PASS" if worst_all < 12.0 and rolled.is_empty() else "FAIL", " worst %.2f, %d rolled limbs" % [worst_all, rolled.size()])
	quit()


## Limbs must only swing at their joints. A bone that rolls about its own length
## wrings the skin like a wet towel (Butterfingers' batting arm did).
func _rolled_limbs() -> Array:
	var bad := []
	var ids := ["player"]
	for file in DirAccess.get_files_at("res://assets/models/characters"):
		if file.ends_with(".glb"):
			ids.append(file.trim_suffix(".glb"))
	for id: String in ids:
		var fig := PlayerFigure.new()
		get_root().add_child(fig)
		fig.build(Color.RED, Color.WHITE, Color.WHEAT, false, false, 1.0, id)
		if fig.skeleton == null or fig.anim == null:
			fig.queue_free()   # a bat, glove or other prop
			continue
		var sk := fig.skeleton
		for clip in fig.anim.get_animation_list():
			var a := fig.anim.get_animation(clip)
			for limb: String in ["upper_arm.", "forearm.", "thigh.", "shin."]:
				for side: String in ["L", "R"]:
					var i := sk.find_bone(limb + side)
					var t := -1
					for k in a.get_track_count():
						if a.track_get_type(k) == Animation.TYPE_ROTATION_3D and String(a.track_get_path(k)).get_slice(":", 1) == limb + side:
							t = k
					if i < 0 or t < 0:
						continue
					var rest := sk.get_bone_rest(i).basis.get_rotation_quaternion()
					var worst := 0.0
					for f in int(round(a.length * 30)) + 1:
						var q := rest.inverse() * a.rotation_track_interpolate(t, f / 30.0)
						worst = maxf(worst, absf(rad_to_deg(wrapf(2.0 * atan2(q.y, q.w), -PI, PI))))
					if worst > 20.0:
						bad.append("%s %s %s%s %.0f deg" % [id, clip, limb, side, worst])
		fig.queue_free()
	return bad
