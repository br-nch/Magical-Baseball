extends SceneTree
## Dev helper: scripted fielding drills for tuning FielderAnim, filmed close up.
##   xvfb-run godot --fixed-fps 60 --resolution 640x360 --path . -s res://tests/fielding_drill.gd -- --out=/tmp/drill --only=grounder
## Each drill: a character, where he stands, a ball launched at him, then a
## throw to first. Same catch rule as the match (radius and height).
const DRILLS := {
	# name: [character, fielder pos, ball from, ball velocity, run?, cam side]
	"grounder": [&"seamus", Vector3(-8, 0, -18), Vector3(0, 0.8, 0), Vector3(-8.0, -1.0, -17.0), false, 1.0],
	"backhand": [&"seamus", Vector3(-7, 0, -18), Vector3(0, 0.8, 0), Vector3(-9.5, -1.0, -16.5), true, 1.0],
	"liner": [&"seamus", Vector3(-8, 0, -18), Vector3(0, 1.0, 0), Vector3(-10.0, 2.3, -22.0), false, -1.0],
	"fly": [&"seamus", Vector3(-3, 0, -33), Vector3(0, 1.0, 0), Vector3(0.0, 13.0, -11.0), true, 1.0],
	"dive": [&"seamus", Vector3(-7, 0, -18), Vector3(0, 0.8, 0), Vector3(-7.95, -0.5, -18.0), false, -1.0],
	"stilts": [&"stilts", Vector3(-8, 0, -18), Vector3(0, 0.8, 0), Vector3(-8.0, -1.0, -17.0), false, 1.0],
	"stilts_fly": [&"stilts", Vector3(-3, 0, -33), Vector3(0, 1.0, 0), Vector3(0.0, 13.0, -11.0), true, 1.0],
	"gremlin": [&"gremlin", Vector3(-8, 0, -18), Vector3(0, 1.0, 0), Vector3(-8.0, 4.2, -17.0), false, 1.0],
	# a number at the end: the dive button, that many seconds in, straight at the ball's line
	"tongue_gb": [&"gremlin", Vector3(-4, 0, -18), Vector3(0, 0.8, 0), Vector3(-8.0, -1.0, -17.0), false, -1.0, 1.1],
	"tongue_liner": [&"gremlin", Vector3(-8.5, 0, -20), Vector3(0, 1.0, 0), Vector3(-15.0, 2.6, -24.0), false, 1.0, 0.58],
	"tongue_miss": [&"gremlin", Vector3(-4, 0, -18), Vector3(0, 0.8, 0), Vector3(-8.0, -1.0, -17.0), false, -1.0, 0.7],
	"gremlin_gb": [&"gremlin", Vector3(-8, 0, -18), Vector3(0, 0.8, 0), Vector3(-8.0, -1.0, -17.0), false, 1.0],
	"wizard": [&"tratchuar", Vector3(-8, 0, -18), Vector3(0, 0.8, 0), Vector3(-10.0, -1.0, -16.0), false, 1.0],
	"entity": [&"entity", Vector3(-8, 0, -18), Vector3(0, 0.8, 0), Vector3(-8.0, -1.0, -17.0), false, 1.0],
	"grok": [&"grok", Vector3(-8, 0, -18), Vector3(0, 0.8, 0), Vector3(-8.0, -1.0, -17.0), false, 1.0],
	"grok_liner": [&"grok", Vector3(-8, 0, -18), Vector3(0, 1.0, 0), Vector3(-10.0, 2.3, -22.0), false, -1.0],
	"tag": [&"seamus", Vector3(0, 0, -20), Vector3(-14, 1.6, -18), Vector3(13.0, 1.5, -1.5), false, -1.0],
}
var out := "/tmp/drill"
var only := ""
var names: Array = []
var stage: Stage
var cam: Camera3D
var team: TeamData
var f: Fielder
var ball: Ball
var holder: Fielder
var t := 0.0
var tick := 0
var frame := 0
var cur := -1
var threw := false
var throw_at := -1.0
var transfer := 0.0
var runner: PlayerFigure


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		if kv[0] == "out": out = kv[1]
		if kv[0] == "only": only = kv[1]
	for k in DRILLS.keys():
		if only == "" or k in only.split(","):
			names.append(k)
	stage = SandlotPark.new()
	root.add_child(stage)
	stage.build()
	cam = Camera3D.new()
	cam.fov = 40
	root.add_child(cam)
	cam.current = true
	team = TeamData.new()
	team.primary = Color(0.75, 0.15, 0.15)
	team.secondary = Color(0.95, 0.95, 0.9)
	ball = Ball.new()
	root.add_child(ball)
	_next()


func _next() -> void:
	cur += 1
	if f:
		f.queue_free()
		f = null
	if runner:
		runner.queue_free()
		runner = null
	if cur >= names.size():
		quit()
		return
	var d: Array = DRILLS[names[cur]]
	f = Fielder.new()
	root.add_child(f)
	f.power = AbilityDB.create_power(CharacterDB.get_character(d[0]).power_id)
	f.setup(CharacterDB.instance(d[0]), "SS", d[1], team)
	f.face_point(d[2])
	ball.launch(d[2], d[3])
	ball.stage = stage
	ball.allow_exit = false
	holder = null
	threw = false
	throw_at = -1.0
	t = 0.0
	frame = 0
	DirAccess.make_dir_recursive_absolute("%s/%s" % [out, names[cur]])
	if names[cur] == "tag":
		runner = PlayerFigure.new()
		root.add_child(runner)
		runner.build(Color(0.2, 0.3, 0.8), Color.WHITE, Color(0.6, 0.45, 0.3), false, false)
		runner.position = d[1] + Vector3(-8, 0, 4)
		runner.face(Vector3(1, 0, -0.5))
		runner.play("run")


func _physics_process(dt: float) -> bool:
	if f == null:
		return false
	t += dt
	var d: Array = DRILLS[names[cur]]
	var catch_r := 1.1 * f.character.glove_mult() * clampf(14.0 / maxf(ball.vel.length(), 1.0), 0.45, 1.0)
	if f.character.pull_catch_range > 0.0:
		catch_r = maxf(catch_r, f.character.pull_catch_range)
	if holder == null and ball.state == Ball.State.LIVE:
		ball.step(dt, stage)
		if d.size() > 6 and t >= d[6] and t - dt < d[6]:
			var line := Vector3(ball.vel.x, 0, ball.vel.z).normalized()
			var past: Vector3 = d[2] + line * (f.position - d[2]).dot(line)
			f.dive(past - f.position)
		# chase: run to where the ball comes down (fly) or cut it off (grounder)
		if f.busy():
			f.tick_move(dt)
		elif d[4]:
			var goal := ball.predict_landing()
			if ball.on_ground or ball.position.y < 2.0:
				# cut it off: the nearest point on its line
				var dir := Vector3(ball.vel.x, 0, ball.vel.z).normalized()
				goal = ball.position + dir * maxf(0.0, (f.position - ball.position).dot(dir))
			if Vector2(goal.x - f.position.x, goal.z - f.position.z).length() > 0.5:
				f.move_to(goal, dt)
			else:
				f.move_to(f.position, dt)
		else:
			f.move_to(f.position, dt)
		var flat := Vector2(ball.position.x - f.position.x, ball.position.z - f.position.z).length()
		var real_r := 1.1 * f.character.glove_mult() * clampf(14.0 / maxf(ball.vel.length(), 1.0), 0.45, 1.0)
		if f.character.pull_catch_range > 0.0 and flat < f.character.pull_catch_range and flat > real_r:
			var to := f.hand_pos() - ball.position
			ball.vel = to.normalized() * maxf(14.0, ball.vel.length())
			if f.figure.current != f.character.catch_anim:
				f.figure.play(f.character.catch_anim)
		if f.busy():
			flat = Vector2(ball.position.x, ball.position.z).distance_to(Vector2(f.catch_center(ball.position).x, f.catch_center(ball.position).z))
			real_r = f.catch_radius(1.1, ball.vel.length()) if f.going_for_it() else 0.0
		if flat < real_r and ball.position.y - f.position.y < f.catch_height(1.95):
			holder = f
			f.has_ball = true
			transfer = 0.3 if ball.has_bounced else 0.4
			f.anim.on_catch(ball.position, transfer, f.last_speed > 2.0)
			ball.hold()
	elif holder:
		if f.busy():
			f.tick_move(dt)
		else:
			f.move_to(f.position, dt)
		transfer -= dt
		if runner and not threw:
			# tag the runner sliding in
			if throw_at < 0.0:
				throw_at = t
				f.anim.start_tag(runner.position)
			if t - throw_at > 0.9:
				threw = true
		elif not threw and transfer <= FielderAnim.THROW_WIND and t > 0.0:
			threw = true
			throw_at = t + f.anim.start_throw(Vector3(20, 0, 0))
		if threw and throw_at > 0.0 and t >= throw_at and runner == null:
			var from := f.hand_pos()
			var to := Vector3(20, 1.3, 0)
			var tt := from.distance_to(to) / 20.0
			var v := (to - from) / tt
			v.y += 0.5 * Ball.GRAVITY * tt
			f.figure.face(Vector3(to.x - from.x, 0, to.z - from.z))
			f.anim.released()
			holder = null
			f.has_ball = false
			f.no_catch_time = 5.0
			ball.launch(from, v)
	else:
		ball.step(dt, stage)
		f.move_to(f.position, dt)
	if runner:
		var rt := runner.position.distance_to(f.position)
		if rt > 0.9:
			runner.position += Vector3(1, 0, -0.5).normalized() * 6.0 * dt
	var live_ball := ball if holder == null and f.no_catch_time <= 0.0 else null
	f.no_catch_time = maxf(0.0, f.no_catch_time - dt)
	f.anim.tick(dt, live_ball, holder == f, live_ball != null, catch_r, f.character.catch_height(1.95))
	if holder:
		ball.position = f.hand_pos()
	if t > (5.0 if names[cur].contains("fly") else 3.6):
		_next()
	return false


func _process(_dt: float) -> bool:
	if f == null:
		return false
	tick += 1
	var d: Array = DRILLS[names[cur]]
	var sc := 1.8 if f.character.model_id == "stilts" or d.size() > 6 else 1.0
	var c := f.position + Vector3.UP * 0.7 * sc
	var away := Vector3(-f.position.x, 0, -f.position.z).normalized()
	var side := away.cross(Vector3.UP) * float(d[5])
	cam.look_at_from_position(c + (away * 3.2 + side * 2.6) * sc + Vector3.UP * 0.9 * sc, c)
	if tick % 2 == 0:
		frame += 1
		root.get_viewport().get_texture().get_image().save_png("%s/%s/f_%04d.png" % [out, names[cur], frame])
	return false
