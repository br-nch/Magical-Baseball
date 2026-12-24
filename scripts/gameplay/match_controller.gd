class_name MatchController
extends Node3D
## Runs one game of 1v1 baseball: pitch, swing, field, run, score.
##
## Netcode-minded layout: everything advances in _physics_process at a fixed
## tick, reads only InputFrames from `inputs` (local pad, bot, or later a
## network peer), and uses the seeded `rng`. Ownership for the planned online
## model: the batting side drives PRE_PITCH .. PITCH_FLIGHT, the fielding side
## drives IN_PLAY.

signal game_finished
signal restart_requested
signal pause_requested

enum Phase { INTRO, PRE_PITCH, WINDUP, PITCH_FLIGHT, PITCH_RESULT, IN_PLAY, PLAY_OVER, GAME_OVER }

const SWING_LAG := 0.08          # press -> bat reaches the zone
## The zone is as wide as the plate on the field (the art scales the plate up
## with the game-sized ball), not the real 17 inches, which looked narrower
## than the plate.
const ZONE_HALF_W := ModelDB.GAME_PLATE_WIDTH * 0.5
## The drawn box is the zone. Off the sides, the middle of the ball may be only
## a sliver outside the plate: the game-sized ball is so big that counting any
## touch made the called zone 40% wider than the plate. Over the top and
## bottom, any part of the ball touching the box is a strike.
const ZONE_CALL_MARGIN := Vector2(0.04, Ball.RADIUS)
const ZONE_HEIGHT_GROW := 0.25   # fraction of the rulebook height, split top and bottom
const CURSOR_SPEED := 1.7
const AIM_SPEED := 1.3
## No aiming reticle: before the release the stick sets roughly where the
## pitch goes, and the pitcher's body shows it. Left/right walks him along
## the mound (in and out); up makes him stand tall on his toes and release
## high, down makes him crouch and release low. After the release the stick
## steers the ball.
const MOUND_HALF_X := 0.6
const MOUND_FWD := 0.8          # "low" end of the height range (stick down)
const MOUND_BACK := 0.8         # "high" end (stick up)
const MOUND_MOVE_SPEED := 1.4
const AIM_FROM_X := 0.8         # plate x per metre the pitcher stands off-centre
const AIM_FROM_Y := 0.6         # plate height per metre back from the rubber
## Batters whose zone sits higher than a normal one (Stilts, the Entity...): with
## the stick alone the pitch only goes this far up from the normal height toward
## the middle of their zone, so the pitcher has to aim up for the rest.
const RAISED_ZONE_FOLLOW := 0.65
const PITCH_SCATTER := 0.07     # metres: pitches only go roughly where you mean
const WINDUP_TIME := 0.6
const DIRT_HOP := 0.35           # how much of its drop a pitch in the dirt keeps coming back up
const PITCH_RELEASE_AT := 0.97   # in the "pitch" animation
const SWING_CONTACT_AT := 0.30   # in the "swing" animation
const CATCH_RADIUS := 1.1
const CATCH_HEIGHT := 1.95
const PATH_DT := 0.05
const LOW_BALL_SPEED := 4.0   # m/s: slower than this, a fielder who can't bend leaves it to a teammate
const CANT_FIELD := 100.0     # s added to the time of a fielder who can't pick the ball up at all
const DIRT_THROW_CHANCE := 0.04   # throws that come in at the receiver's shoes, plus DIRT_THROW_ERR times the thrower's error chance
const DIRT_THROW_ERR := 1.5
const TAG_RADIUS := 0.9
const BASE_TOUCH := 1.1
const THROW_MIN_DIST := 2.5   # closer to the base than this, the fielder runs instead of throwing
const ON_BASE := 0.35
const CARRY_EDGE := 0.25       # s a CPU fielder who is fast with the ball gives up to run it rather than throw
const THROW_SPEED := 20.5
const INFIELD_FLY_MIN_HANG := 2.2    # a pop-up, not a line drive
const RUNNER_HIT_RADIUS := 0.45
const PLAY_TIME_LIMIT := 30.0
const DIVE_BUTTON := InputFrame.LT
const JUMP_BUTTON := InputFrame.RT
## Fielding: the face buttons sit like the diamond. B first, Y second, X third, A home.
const THROW_BUTTONS := {1: InputFrame.B, 2: InputFrame.Y, 3: InputFrame.X, 4: InputFrame.A}
const BATTER_X := 1.0
const GROW_TIME := 0.8     # s a batter takes to swell to a new size
const LEAD_OFF := 1.5
const SLIDE_DIST := 2.6   # runners start a slide this far from the base

var state := GameState.new()
var teams: Array[TeamData] = []
var clean_hit := true   # this ball in play is a hit if the batter gets on: no error, no force out
var _powers := {}   # CharacterData -> Power (or null), kept for the whole game; see power_of
var stage: Stage
var inputs: Array[InputSource] = []
var rng := RandomNumberGenerator.new()
var log_events := false
var audible := true   # off for the game behind the menu

var phase: Phase = Phase.INTRO
var phase_time := 0.0
var result_wait := 1.0

var ball: Ball
var camera: BroadcastCamera
var split: SplitView
## Which camera each player sees during the pitch: 0 = none (shared TV view).
var pitch_view := [BroadcastCamera.Mode.PITCH, BroadcastCamera.Mode.PITCH]
var _split_on := false
var _flip_aim := false
## Per-player pitch cameras are shelved until online play: off = one shared TV camera.
var pitch_cams_enabled := false
var pitch_charging := false
var pitch_button := InputFrame.A   # which button is charging (A fastball, B changeup)
var mound_off := [Vector2.ZERO, Vector2.ZERO]   # each fielding team's spot on the mound (x, forward); kept between pitches
var pitch_hold := 0.0
var charge_ring: MeshInstance3D
var swing_charge_ring: MeshInstance3D
## Pitch charge: hold A and let go when the shrinking ring is smallest.
const PITCH_TAP_MAX := 0.15        # shorter than this = a control pitch (tap)
const PITCH_PERFECT_AT := 0.6      # seconds of holding for the tightest ring
const PITCH_PERFECT_WINDOW := 0.05
const PITCH_FALLOFF := 0.4         # seconds off the sweet spot until it's no faster than a control pitch
const PITCH_AUTO_RELEASE := 1.3
const PITCH_READY_AT := 0.4         # seconds into PRE_PITCH before the pitcher may throw
## Swing charge works the same way: hold A and let go (that's the swing) when
## the ring closing on your swing ring is smallest. A tap is a slap swing.
## Contact vs power is decided by when A goes down: pressed after the pitch
## is released = contact swing, right on the press. Held from before the
## release = power swing on the let-go, charging up over SWING_FULL_CHARGE.
const SWING_FULL_CHARGE := 0.9
## Still counts as "held from before the release" when A goes down this soon
## after it (a contact swing that early could never hit anything).
const LATE_CHARGE_GRACE := 0.2
const CONTACT_WINDOW_BONUS := 1.2   # contact swings get a more forgiving timing window
const LAYER_SWING_RING := 2
const LAYER_AIM := 4
const LAYER_CATCHER := BroadcastCamera.LAYER_CATCHER
const ALL_LAYERS := 0xFFFFF
var hud: Hud
var crowd: Crowd
var fielders: Array[Fielder] = []
var fielder_by_pos := {}
var runners: Array[Runner] = []
var batter_fig: PlayerFigure
var batter_anim: BatterAnimator   # aims the swing and puts the bat on the ball
var contact_t := -1.0             # pitch time the ball meets the bat (a timed swing or a bunt)
var ball_on_bat := false
var loose_bat: Node3D             # the bat dropped on the way to first
var zone_node: Node3D
var cursor_ring: MeshInstance3D    # dashed circle: everywhere the bat can make contact
var _reticle_key := []             # what the reticle's shape was last drawn for
var _round_ring: Mesh
var _round_sweet: Mesh
var _round_charge: TorusMesh
var _reticle_on := false           # the reticle is up for this pitch (hidden while bunting)
var sweet_spot: MeshInstance3D     # filled dot: the sweet spot of the bat
var pitch_mark: MeshInstance3D     # after a taken pitch: where it crossed the plate
## Swing reticle: the dashed circle is the real contact reach, the dot in the
## middle is the sweet spot. Contact inside the dot is full quality; it falls
## off toward the dashed edge.
const SWING_REACH := 0.21
const SWING_WINDOW := 0.11        # seconds either side of perfect, before Contact and swing type
const CALL_DELAY := 0.035         # the pitch is called this long after it reaches the plate...
const CALL_DELAY_MAX := 0.06      # ...or up to this, while a late swing could still catch it
const AIR_CARRY := 0.0           # extra exit speed for any ball in the air; only a big park needs it (0.17 at 78/91 m)
const CARRY := 0.04              # more on top for a perfect one
const SWEET_SPOT_FRAC := 0.2       # sweet spot radius as a fraction of the reach
## Bunting: hold B and the swing reticle goes away; the bat itself is the aim,
## its sweet spot always drawn at `cursor` (BatterAnimator). The bunt's reach
## is a circle around that, never shown (bigger than a swing's, there's no
## timing). Where the ball meets the bat decides the bunt:
## left / right of centre steers it down the third / first base line (the
## outer edge goes foul), under the ball pops it up, over the ball chops it
## into the dirt, and dead centre is a soft roller that stays near the plate.
const BUNT_REACH := 0.32
const BUNT_POP := 0.45             # this far above centre (fraction of the reach) pops it up
const BUNT_CHOP := 0.5             # this far below centre chops it
const BUNT_SPRAY := 52.0           # degrees off centre at the edge of the reach (fair is 45)
const BUNT_AIM_X := 0.45           # the bat covers this far either side of the plate's middle
const BUNT_AIM_LOW := 0.05         # and from this far under the strike zone
const BUNT_AIM_HIGH := 0.2         # to this far over it
const BUNT_CHARGE_TO := 0.5        # third baseman charges to this far from home (fraction of a base path)
## Off a shaped bat's handle (BatShape) it's never square: the lowest quality
## the timing allows, and then this much of the speed.
const HANDLE_SPEED := 0.6
const HANDLE_BUNT := 1.2           # and a bunt goes this far past the edge of the spray: always foul
## Foul tips: contact out on the rim of the reach is sometimes only a nick that
## goes sharp and straight back. Caught by the catcher it's a strike (and can be
## strike three); dropped, it's an ordinary foul ball.
const FOUL_TIP_EDGE := 0.85        # fraction of the reach where contact can be a nick
const FOUL_TIP_CHANCE := 0.35      # chance a rim contact is a tip
const FOUL_TIP_FLIGHT := 0.09      # seconds from the bat into the mitt
var sounds: FieldSounds
var aim_ring: MeshInstance3D
var control_ring: MeshInstance3D
var coverage := {}
var ball_path := PackedVector3Array()
var transfer_time := 0.0
var queued_throw := -1
var hold_go := false     # X held: runners keep taking the next base
var run_to_base := -1   # the ball holder is carrying it to this base himself
var throw_bases := {}   # Runner -> last base touched when the latest throw left the hand

# at-bat
var pitch := {}
var pitch_t := 0.0
var pitch_start := Vector3.ZERO
var zone_min := Vector2(-ZONE_HALF_W, 0.28)
var zone_max := Vector2(ZONE_HALF_W, 0.78)
var aim := Vector2(0, 0.8)
var break_off := Vector2.ZERO
var break_vel := Vector2.ZERO
var cursor := Vector2(0, 0.8)
var charging := false
var charge_hold := 0.0       # seconds A has been held for this swing
var swing_time := -1.0
var swing_charged := false
var swing_power := 0.0       # 0..1 charge timing quality (charged swings)
var bunting := false
var star_armed := false
var bat_mood := {"contact": 1.0, "power": 1.0}   # friends and enemies around this at-bat (Relationships.batting)
var plate_pos := Vector3.ZERO
var arrived := false
var tip_t := -1.0            # time since a held foul tip left the bat (-1 = none)
var tip_from := Vector3.ZERO
var tip_to := Vector3.ZERO

# ball in play
var controlled: Fielder
var holder: Fielder
var pulled_by: Fielder   # a pull-catch fielder drawing the ball in this play
var pull_wait: Array[Fielder] = []   # pull-catch fielders the ball was hit right next to: no pull until it has left their range
var throw_target := -1
var throw_receiver: Fielder
var pending_throw := -1        # base the holder is winding up to throw to
var pending_throw_time := 0.0  # s until the ball leaves his hand
var fly_out := false
var infield_fly := false     # declared on this play: batter is out, runners aren't forced
var play_was_bunt := false
var last_play_hr := false
var fair_locked := false
var ball_touched := false
var runs_this_play := 0
var idle_time := 0.0
var play_time := 0.0


func setup(away: TeamData, home: TeamData, stage_: Stage, innings: int, sources: Array[InputSource]) -> void:
	teams = [away, home]
	stage = stage_
	state.innings_total = innings
	inputs = sources
	rng.seed = Time.get_ticks_usec()


func _ready() -> void:
	add_child(stage)
	stage.build()
	ball = Ball.new()
	add_child(ball)
	sounds = FieldSounds.new(self)
	add_child(sounds)
	camera = BroadcastCamera.new()
	camera.mound_dist = stage.mound_dist
	camera.fence_center = stage.fence_center
	add_child(camera)
	camera.make_current()
	var split_layer := CanvasLayer.new()
	split_layer.layer = 0
	add_child(split_layer)
	split = SplitView.new()
	split_layer.add_child(split)
	hud = Hud.new()
	add_child(hud)
	hud.set_teams(teams)
	crowd = Crowd.new(self)
	add_child(crowd)
	_build_markers()
	_start_half_inning()


func _log(s: String) -> void:
	if log_events:
		print("[%s%d %d-%d %do] %s" % ["T" if state.top else "B", state.inning, state.score[0], state.score[1], state.outs, s])


## Play a sound (see Sfx). `at` is where in the park it comes from, in this
## node's own space like ball.position; leave it out for sounds that should be
## as clear from any camera. Silent in the game behind the menu.
func sound(name: StringName, volume_db := 0.0, pitch_scale := 1.0, at := Vector3.INF, bus := Sfx.SFX) -> void:
	if audible:
		Sfx.play(self, name, volume_db, pitch_scale, bus, to_global(at) if at.is_finite() else at)


## Start a repeating sound; null in the game behind the menu.
func sound_loop(name: StringName, volume_db := 0.0, bus := Sfx.SFX) -> AudioStreamPlayer:
	return Sfx.loop(self, name, volume_db, bus) if audible else null


# ---------------------------------------------------------------- helpers

func bat_team() -> int:
	return state.batting_team()


func fld_team() -> int:
	return state.fielding_team()


func batter_char() -> CharacterData:
	return teams[bat_team()].lineup[state.batter_idx[bat_team()]]


## This character's power, the same object all game so it can remember things.
## Null if he has none.
func power_of(c: CharacterData) -> Power:
	if not _powers.has(c):
		var pw := AbilityDB.create_power(c.power_id)
		if pw:
			pw.owner_character = c
		_powers[c] = pw
	return _powers[c]


func pitcher() -> Fielder:
	return fielder_by_pos["P"]


func base_pos(i: int) -> Vector3:
	return stage.base_position(i)


func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _set_phase(p: Phase) -> void:
	phase = p
	phase_time = 0.0


# ---------------------------------------------------------------- setup

func _build_markers() -> void:
	zone_node = Node3D.new()
	add_child(zone_node)
	_rebuild_zone_marker()
	cursor_ring = _dashed_ring(1.0, 0.08, 20, Color(1.0, 0.9, 0.2, 0.9))
	sweet_spot = _disc(SWEET_SPOT_FRAC, Color(1.0, 0.9, 0.2, 0.75))
	cursor_ring.add_child(sweet_spot)
	sweet_spot.layers = LAYER_SWING_RING
	_round_ring = cursor_ring.mesh
	_round_sweet = sweet_spot.mesh
	pitch_mark = _disc(Ball.RADIUS, Color.WHITE)   # the ball's real size, so overlap reads true
	add_child(pitch_mark)
	pitch_mark.visible = false
	aim_ring = _ring(0.09, 0.02, Color(1.0, 0.3, 0.3, 0.8))
	# render layers so each player can see only their own marker
	cursor_ring.layers = LAYER_SWING_RING
	aim_ring.layers = LAYER_AIM
	charge_ring = _ring(1.0, 0.03, Color(1, 1, 1, 0.9))
	charge_ring.layers = LAYER_AIM
	charge_ring.visible = false
	swing_charge_ring = _ring(1.0, 0.03, Color(1, 1, 1, 0.9))
	swing_charge_ring.layers = LAYER_SWING_RING
	swing_charge_ring.visible = false
	swing_charge_ring.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED   # the wand's star is flat
	_round_charge = swing_charge_ring.mesh
	control_ring = _ring(0.8, 0.1, Color(0.3, 1.0, 1.0, 0.85))
	control_ring.rotation = Vector3.ZERO
	control_ring.top_level = true


func _rebuild_zone_marker() -> void:
	for ch in zone_node.get_children():
		ch.queue_free()
	var zc := Color(1, 1, 1, 0.55)
	var w := zone_max.x - zone_min.x
	var h := zone_max.y - zone_min.y
	var cx := (zone_min.x + zone_max.x) * 0.5
	var cy := (zone_min.y + zone_max.y) * 0.5
	for e in [[Vector3(w, 0.015, 0.015), Vector3(cx, zone_max.y, 0)], [Vector3(w, 0.015, 0.015), Vector3(cx, zone_min.y, 0)],
			[Vector3(0.015, h, 0.015), Vector3(zone_min.x, cy, 0)], [Vector3(0.015, h, 0.015), Vector3(zone_max.x, cy, 0)]]:
		var bm := BoxMesh.new()
		bm.size = e[0]
		var mi := MeshInstance3D.new()
		mi.mesh = bm
		mi.material_override = _unshaded(zc)
		mi.position = e[1]
		zone_node.add_child(mi)


func zone_center() -> Vector2:
	return (zone_min + zone_max) * 0.5


func in_zone(p: Vector2) -> bool:
	var lo := zone_min - ZONE_CALL_MARGIN
	var hi := zone_max + ZONE_CALL_MARGIN
	return p.x >= lo.x and p.x <= hi.x and p.y >= lo.y and p.y <= hi.y


## Height of a pitch thrown with the stick left alone.
func default_pitch_height() -> float:
	var z := ModelDB.strike_zone("", 1.0)
	var normal := (z.x + z.y) * 0.5
	var c := zone_center().y
	return c if c <= normal else lerpf(normal, c, RAISED_ZONE_FOLLOW)


## Plate height per metre back from the rubber on the "high" side: standing
## fully tall always reaches the top of the zone, however high it is.
func _aim_up_gain() -> float:
	return maxf(AIM_FROM_Y, (zone_max.y - default_pitch_height()) / MOUND_BACK)


## Pitch height for a spot on the mound (mound_off.y), and the other way round.
func pitch_height_at(off: float) -> float:
	return default_pitch_height() - off * (AIM_FROM_Y if off > 0.0 else _aim_up_gain())


func mound_off_for_height(y: float) -> float:
	var d := default_pitch_height() - y
	return clampf(d / (AIM_FROM_Y if d > 0.0 else _aim_up_gain()), -MOUND_BACK, MOUND_FWD)


func _unshaded(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.no_depth_test = true
	return m


func _ring(radius: float, thickness: float, c: Color) -> MeshInstance3D:
	var t := TorusMesh.new()
	t.inner_radius = radius - thickness
	t.outer_radius = radius
	t.rings = 24
	t.ring_segments = 6
	var mi := MeshInstance3D.new()
	mi.mesh = t
	mi.material_override = _unshaded(c)
	mi.rotation = Vector3(PI / 2.0, 0, 0)
	add_child(mi)
	return mi


## Flat in the XY plane (facing the batter), radius 1 so it can be scaled.
func _dashed_ring(radius: float, thickness: float, dashes: int, c: Color) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := TAU / dashes
	var steps := 4
	for d in dashes:
		var a0 := d * seg
		var a1 := a0 + seg * 0.55
		for i in steps:
			var t0 := lerpf(a0, a1, float(i) / steps)
			var t1 := lerpf(a0, a1, float(i + 1) / steps)
			var o0 := Vector3(cos(t0), sin(t0), 0) * radius
			var o1 := Vector3(cos(t1), sin(t1), 0) * radius
			var i0 := Vector3(cos(t0), sin(t0), 0) * (radius - thickness)
			var i1 := Vector3(cos(t1), sin(t1), 0) * (radius - thickness)
			for v in [o0, i0, o1, o1, i0, i1]:
				st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _unshaded(c)
	mi.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
	add_child(mi)
	return mi


func _disc(radius: float, c: Color) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 24
	for i in n:
		var t0 := TAU * i / n
		var t1 := TAU * (i + 1) / n
		st.add_vertex(Vector3.ZERO)
		st.add_vertex(Vector3(cos(t0), sin(t0), 0) * radius)
		st.add_vertex(Vector3(cos(t1), sin(t1), 0) * radius)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _unshaded(c)
	mi.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mi


func bunt_reach() -> float:
	return _bat_reach(BUNT_REACH * batter_char().bunt_mult() * float(bat_mood.contact))


func _bat_reach(reach: float) -> float:
	var pw := power_of(batter_char())
	return pw.modify_bat_reach(reach) if pw else reach


## How far from the reticle's center the ball can be and still be hit,
## for the swing that's coming (charging shrinks it, a star swing grows it).
func swing_reach() -> float:
	var c := batter_char()
	if bunting:
		return bunt_reach()
	var reach := _bat_reach(SWING_REACH * c.contact_mult() * float(bat_mood.contact))
	if swing_charged or charging:
		reach *= 0.82
	if star_armed:
		reach *= 1.25
	return reach


## How the ball at b2 meets the bat aimed at `cursor` (see BatShape.meet).
func bat_meet(b2: Vector2, reach: float) -> Dictionary:
	return BatShape.meet(batter_char().bat_shape, b2 - cursor, reach, _hands_side(), 0.0 if bunting else BatShape.SWING_TILT)


## Which side of the plate the batter's hands are: -1 left (a righty), 1 right.
func _hands_side() -> float:
	return 1.0 if batter_char().bats_left else -1.0


## The reticle is the bat's own shape: the circle, or the wand's outline.
func _shape_reticle(reach: float) -> void:
	var shape := batter_char().bat_shape
	var key := [shape] if shape == BatShape.Kind.ROUND else [shape, reach, _hands_side()]
	if key != _reticle_key:
		_reticle_key = key
		if shape == BatShape.Kind.ROUND:
			cursor_ring.mesh = _round_ring
			sweet_spot.mesh = _round_sweet
		else:
			cursor_ring.mesh = BatShape.line_mesh(BatShape.outline(reach, _hands_side()), reach * 0.08, reach * 0.32)
			sweet_spot.mesh = BatShape.star_mesh(reach * SWEET_SPOT_FRAC, _hands_side())
	# the circle is drawn at radius 1, the wand at its real size
	cursor_ring.rotation.z = 0.0 if shape == BatShape.Kind.ROUND else _hands_side() * BatShape.SWING_TILT
	cursor_ring.scale = Vector3.ONE * (reach if shape == BatShape.Kind.ROUND else 1.0)


## A held ball goes where the hand was actually drawn this frame (after the
## IK and crouch layers), so it sits in his hand instead of floating nearby.
func _on_fielder_posed(f: Fielder) -> void:
	if f == holder and ball.state == Ball.State.HELD:
		ball.position = f.hand_pos()


func _start_half_inning() -> void:
	for f in fielders:
		f.queue_free()
	fielders.clear()
	fielder_by_pos.clear()
	var team := teams[fld_team()]
	var spots := stage.fielder_spots()
	for pos in TeamData.POSITIONS:
		var f := Fielder.new()
		f.outfield_range = stage.outfield_range
		add_child(f)
		f.power = power_of(team.player_at(pos))
		f.setup(team.player_at(pos), pos, spots[pos], team)
		f.figure.posed.connect(_on_fielder_posed.bind(f))
		fielders.append(f)
		fielder_by_pos[pos] = f
	_clear_runners()
	if batter_fig:
		batter_fig.queue_free()
		batter_fig = null
	var half := "TOP" if state.top else "BOTTOM"
	hud.flash("%s %d" % [half, state.inning], Color.WHITE, 2.0)
	hud.sub_label.text = "%s batting" % teams[bat_team()].team_name
	_set_split(false)
	_flip_aim = false
	camera.set_mode(BroadcastCamera.Mode.OVERVIEW)
	_show_markers(false)
	ball.visible = false
	_set_phase(Phase.INTRO)
	crowd.react(&"cheer" if state.inning == 1 and state.top else &"clap")
	_log("half inning starts")


func _show_markers(on: bool) -> void:
	zone_node.visible = on
	_reticle_on = on
	cursor_ring.visible = on and not bunting
	aim_ring.visible = false   # no aiming reticle: the pitcher's spot on the mound sets the location


func _clear_runners() -> void:
	for r in runners:
		r.queue_free()
	runners.clear()


func _spawn_runner(idx: int, base: int) -> Runner:
	var r := Runner.new()
	add_child(r)
	var team := teams[bat_team()]
	var pos := base_pos(base) if base > 0 else (batter_fig.position if batter_fig else Vector3(-BATTER_X, 0, 0))
	if base == 0:   # a grown batter stands further off, but his run to first is the same
		pos.x = clampf(pos.x, -BATTER_X, BATTER_X)
	r.power = power_of(team.lineup[idx])
	r.setup(team.lineup[idx], idx, base, team, pos)
	runners.append(r)
	return r


func _begin_pitch() -> void:
	_set_phase(Phase.PRE_PITCH)
	_read_bat_mood()
	if loose_bat:
		loose_bat.queue_free()
		loose_bat = null
	_setup_batter()
	aim = zone_center()
	cursor = zone_center()
	charging = false
	charge_hold = 0.0
	swing_time = -1.0
	swing_charged = false
	swing_power = 0.0
	bunting = false
	star_armed = false
	arrived = false
	tip_t = -1.0
	break_off = Vector2.ZERO
	break_vel = Vector2.ZERO
	holder = null
	controlled = null
	throw_receiver = null
	throw_target = -1
	pending_throw = -1
	for f in fielders:
		f.reset_position()
		f.position.y = stage.stand_height(f.position.x, f.position.z)
		f.figure.play("idle")
	var c := fielder_by_pos["C"] as Fielder
	# the batting camera looks out from the catcher's eyes, so it leaves him out
	for fl in fielders:
		_set_layers(fl, LAYER_CATCHER if fl == c else 1)
	c.face_point(stage.mound_position())
	c.position.z = 1.6
	c.position.z = 1.8
	# crouch so the zone stays visible: a real squat if the model has one
	if c.figure.has_anim("crouch"):
		c.figure.play("crouch")
		c.figure.scale = Vector3(1.05, 0.82, 1.05)
	else:
		c.figure.scale = Vector3(1.15, 0.5, 1.15)
	_place_pitcher()
	pitcher().face_point(Vector3.ZERO)
	pitcher().figure.set_on_mound()
	_clear_runners()
	for b in 3:
		if state.bases[b] >= 0:
			var r := _spawn_runner(state.bases[b], b + 1)
			var lead_dir := (base_pos(b + 2) - r.position).normalized()
			r.position += lead_dir * LEAD_OFF
			r.figure.face(lead_dir)
			r.figure.play("lead")
	holder = pitcher()
	holder.has_ball = true
	ball.hold()
	ball.visible = true
	_apply_pitch_views()
	pitch_charging = false
	charge_ring.visible = false
	swing_charge_ring.visible = false
	pitch_mark.visible = false
	_show_markers(true)
	control_ring.visible = false
	hud.sub_label.text = ""


## Works out what the runners and the pitcher mean to the batter.
func _read_bat_mood() -> void:
	var on_base: Array[CharacterData] = []
	for idx in state.bases:
		if idx >= 0:
			on_base.append(teams[bat_team()].lineup[idx])
	bat_mood = Relationships.batting(batter_char(), on_base, pitcher().character)
	if bat_mood.contact != 1.0 or bat_mood.power != 1.0:
		_log("bat mood: contact x%.2f power x%.2f" % [bat_mood.contact, bat_mood.power])


## Each human gets their own view of the pitch: the batter from behind the
## plate, the pitcher from behind the mound. Two humans on one screen get a
## split screen (P1 left); against the CPU the human's view fills the screen.
func _apply_pitch_views() -> void:
	if not pitch_cams_enabled:
		_set_split(false)
		_flip_aim = false
		camera.cull_mask = ALL_LAYERS
		camera.set_mode(BroadcastCamera.Mode.PITCH)
		return
	var human := [inputs[0] is PlayerInput, inputs[1] is PlayerInput]
	var z := Vector2(zone_min.y, zone_max.y)
	var b := bat_team()
	var f := fld_team()
	if human[0] and human[1]:
		split.set_view(b, BroadcastCamera.Mode.PITCH, z.x, z.y)
		split.set_view(f, BroadcastCamera.Mode.PITCHER, z.x, z.y)
		split.cams[b].cull_mask = ALL_LAYERS & ~LAYER_AIM
		split.cams[f].cull_mask = ALL_LAYERS & ~LAYER_SWING_RING
		_set_split(true)
		camera.set_mode(BroadcastCamera.Mode.PITCH)
	else:
		_set_split(false)
		camera.set_mode(BroadcastCamera.Mode.PITCHER if human[f] and not human[b] else BroadcastCamera.Mode.PITCH)
		var mask := ALL_LAYERS
		if human[b] and not human[f]:
			mask &= ~LAYER_AIM
		elif human[f] and not human[b]:
			mask &= ~LAYER_SWING_RING
		camera.cull_mask = mask
	# from behind the mound, screen-right is the batter's left: flip the pitcher's stick
	_flip_aim = human[f] and (_split_on or camera.mode == BroadcastCamera.Mode.PITCHER)


func _set_layers(n: Node, layers: int) -> void:
	for v in n.find_children("*", "VisualInstance3D", true, false):
		(v as VisualInstance3D).layers = layers


func _set_split(on: bool) -> void:
	_split_on = on
	split.set_active(on)
	camera.cull_mask = 0 if on else ALL_LAYERS  # main view hidden behind the halves


func _setup_batter() -> void:
	if batter_fig:
		batter_fig.queue_free()
	var c := batter_char()
	var team := teams[bat_team()]
	batter_fig = PlayerFigure.new()
	add_child(batter_fig)
	batter_fig.build(team.primary, team.secondary, c.skin_color, true, false, c.model_scale, c.model_id, c.bat_id)
	var pw := power_of(c)
	if pw:
		pw.dress(batter_fig)
		pw.on_batter_ready(self)
	# switch hitters take the box opposite the pitcher's throwing arm
	c.face_pitcher(teams[fld_team()].player_at("P"))
	var z := c.strike_zone() * (pw.body_size() if pw else 1.0)
	var grow := (z.y - z.x) * ZONE_HEIGHT_GROW * 0.5
	z = Vector2(z.x - grow, z.y + grow)
	zone_min = Vector2(-ZONE_HALF_W, z.x)
	zone_max = Vector2(ZONE_HALF_W, z.y)
	_rebuild_zone_marker()
	var side := 1.0 if c.bats_left else -1.0
	batter_fig.position = Vector3(BATTER_X * side, 0, 0.0)
	batter_fig.face(Vector3(-side, 0, 0))
	# lefties stand in the other box with a mirrored body so the swing faces the pitcher
	if c.bats_left:
		batter_fig.mirror()
	batter_fig.play("bat_idle")
	batter_anim = BatterAnimator.attach(batter_fig)
	if pw:
		batter_fig.position.x = side * _batter_stand(pw)
	camera.frame_zone(z.x, z.y, side, absf(batter_fig.position.x))
	contact_t = -1.0
	ball_on_bat = false


## How far from the middle of the plate the batter stands: a grown one backs
## off so his swing still meets the ball over the plate.
func _batter_stand(pw: Power) -> float:
	if batter_anim == null:
		return BATTER_X
	return BATTER_X + batter_anim.plate_reach(pw.body_size(), pw.bat_stretch()) - batter_anim.plate_reach(1.0, 1.0)


## A power made the batter bigger mid at-bat: show it happening. The strike
## zone follows on the next pitch.
func batter_grew() -> void:
	var pw := power_of(batter_char())
	batter_fig.swell(pw.body_size(), pw.bat_stretch(), GROW_TIME)
	var tw := batter_fig.create_tween().set_parallel()
	tw.tween_property(batter_fig, "body_shift", Vector3.ZERO, GROW_TIME * 0.5)
	tw.tween_property(batter_fig, "position:x", signf(batter_fig.position.x) * _batter_stand(pw), GROW_TIME * 0.5)


func _batter_takes_pitch() -> bool:
	var pw := power_of(batter_char())
	return pw != null and pw.takes_pitch()


# ---------------------------------------------------------------- main loop

func _physics_process(dt: float) -> void:
	var frames: Array[InputFrame] = [inputs[0].poll(self), inputs[1].poll(self)]
	var bat_in := frames[bat_team()]
	var fld_in := frames[fld_team()]
	if _flip_aim and phase in [Phase.PRE_PITCH, Phase.WINDUP, Phase.PITCH_FLIGHT]:
		fld_in.stick.x = -fld_in.stick.x
	for i in 2:
		if inputs[i] is PlayerInput and frames[i].just(InputFrame.START) and phase != Phase.GAME_OVER:
			pause_requested.emit()
	phase_time += dt
	match phase:
		Phase.INTRO:
			if phase_time > 2.0:
				_begin_pitch()
		Phase.PRE_PITCH:
			_tick_pre_pitch(dt, bat_in, fld_in)
		Phase.WINDUP:
			_tick_windup(dt, bat_in, fld_in)
		Phase.PITCH_FLIGHT:
			_tick_flight(dt, bat_in, fld_in)
		Phase.PITCH_RESULT, Phase.PLAY_OVER:
			# a dead ball (foul, homer) keeps flying so you can watch it land
			if ball.visible and ball.state == Ball.State.LIVE:
				ball.step(dt, stage)
			elif tip_t >= 0.0:
				# a held foul tip: off the bat and into the mitt
				tip_t += dt
				ball.position = tip_from.lerp(tip_to, minf(tip_t / FOUL_TIP_FLIGHT, 1.0))
			if phase_time > result_wait:
				_after_play()
		Phase.IN_PLAY:
			_tick_in_play(dt, bat_in, fld_in)
		Phase.GAME_OVER:
			if phase_time > 2.0 and ((frames[0].pressed | frames[1].pressed) & (InputFrame.START | InputFrame.A)) != 0:
				restart_requested.emit()
	_animate_fielders(dt)
	_update_visuals()
	_update_hud()


# ---------------------------------------------------------------- pitching / batting

func _tick_pre_pitch(dt: float, bat_in: InputFrame, fld_in: InputFrame) -> void:
	_batter_controls(dt, bat_in, false)
	if phase != Phase.PRE_PITCH:
		return   # the batter's power made him throw
	var bat_pw := power_of(batter_char())
	if bat_pw:
		bat_pw.tick_at_bat(self)
	# left/right walks the pitcher along the mound, up/down sets the height
	# (slower while charging); up is always high
	var mv := Vector2(fld_in.stick.x, -fld_in.stick.y) * MOUND_MOVE_SPEED * (0.5 if pitch_charging else 1.0) * dt
	var o: Vector2 = mound_off[fld_team()] + mv
	mound_off[fld_team()] = Vector2(clampf(o.x, -MOUND_HALF_X, MOUND_HALF_X), clampf(o.y, -MOUND_BACK, MOUND_FWD))
	_place_pitcher()
	if fld_in.just(InputFrame.RB):
		_use_power(pitcher().character)
	if phase_time < PITCH_READY_AT:
		return
	# A and B charge the same way with the same ring, so the batter can't
	# tell which is coming: tap = plain pitch (control / changeup), hold and
	# let go on the smallest ring = perfect fastball / nastier changeup.
	if pitch_charging:
		pitch_hold += dt
		_update_charge_ring()
		if fld_in.let_go(pitch_button) or not fld_in.is_held(pitch_button) or pitch_hold >= PITCH_AUTO_RELEASE:
			_let_go_pitch()
		return
	var kind := ""
	if fld_in.just(InputFrame.A) or fld_in.just(InputFrame.B):
		pitch_charging = true
		pitch_button = InputFrame.A if fld_in.just(InputFrame.A) else InputFrame.B
		pitch_hold = 0.0
		return
	elif fld_in.just(InputFrame.Y):
		if state.stars[fld_team()] > 0:
			kind = "special"
		else:
			hud.flash("NO STARS LEFT", Color(1, 0.6, 0.6), 0.8)
			sound(&"ui/deny")
	if kind != "":
		_start_windup(kind)


## Throws what's being charged, as far as it has got.
func _let_go_pitch() -> void:
	pitch_charging = false
	charge_ring.visible = false
	var tap := pitch_hold < PITCH_TAP_MAX
	if pitch_button == InputFrame.A:
		_start_windup("control" if tap else "fastball", 0.0 if tap else pitch_quality(pitch_hold))
	else:
		_start_windup("changeup", 0.0 if tap else pitch_quality(pitch_hold))


## The pitcher throws right now, ready or not (Goose's honk).
func force_pitch() -> void:
	if phase != Phase.PRE_PITCH:
		return
	_log("forced to pitch")
	if pitch_charging:
		_let_go_pitch()
	else:
		_start_windup("control")


func _place_pitcher() -> void:
	var p := pitcher()
	var o: Vector2 = mound_off[fld_team()]
	p.position = stage.mound_position() + Vector3(o.x, 0.0, 0.0)
	p.position.y = stage.stand_height(p.position.x, p.position.z)
	p.face_point(Vector3.ZERO)
	# low pitch: crouch; high: stand tall on the toes
	p.figure.set_pitch_height(clampf(o.y / MOUND_FWD, -1.0, 1.0))


## Where the pitch is headed before any steering: set by where the pitcher
## stands, plus a little scatter (more when tired).
func _pitch_target() -> Vector2:
	var o: Vector2 = mound_off[fld_team()]
	var spread := PITCH_SCATTER * (1.0 + float(pitch.get("tired", 0.0)) * 3.0)
	return Vector2(o.x * AIM_FROM_X + rng.randfn(0.0, spread), pitch_height_at(o.y) + rng.randfn(0.0, spread))


func _batter_controls(dt: float, bat_in: InputFrame, in_flight: bool) -> void:
	if swing_time >= 0.0:
		return
	cursor = (cursor + bat_in.stick * CURSOR_SPEED * dt).clamp(Vector2(-0.75, zone_min.y - 0.4), Vector2(0.75, zone_max.y + 0.45))
	bunting = bat_in.is_held(InputFrame.B) and not charging
	if bunting:
		# only as far as the bat really goes: with no circle, the bat has to show the aim
		cursor = cursor.clamp(Vector2(-BUNT_AIM_X, zone_min.y - BUNT_AIM_LOW), Vector2(BUNT_AIM_X, zone_max.y + BUNT_AIM_HIGH))
	if bat_in.just(InputFrame.RB):
		_use_power(batter_char())
	if _batter_takes_pitch():
		charging = false
		charge_hold = 0.0
		bunting = false
		return
	if not in_flight and bat_in.just(InputFrame.Y):
		if star_armed:
			star_armed = false
			sound(&"powers/star_off")
		elif state.stars[bat_team()] > 0:
			star_armed = true
			hud.flash(AbilityDB.star_swing_name(batter_char().star_swing_id) + " READY", Color(1, 0.9, 0.3), 1.0)
			sound(&"powers/star_ready")
		else:
			hud.flash("NO STARS LEFT", Color(1, 0.6, 0.6), 0.8)
			sound(&"ui/deny")
	# Press A once the ball is in the air: contact swing, right away.
	# Hold A from before the release: power swing, which goes on the let-go
	# (time it to the ball). Letting go before the release cancels. Starting the
	# hold a moment after the release still counts.
	if charging:
		charge_hold += dt
		if bat_in.let_go(InputFrame.A) or not bat_in.is_held(InputFrame.A):
			charging = false
			if in_flight:
				_swing(true)
			charge_hold = 0.0
	elif bat_in.just(InputFrame.A) and not bunting:
		if in_flight and pitch_t > _late_charge_until():
			_swing(false)
		else:
			charging = true
			charge_hold = 0.0


func charge_level() -> float:
	return clampf(charge_hold / SWING_FULL_CHARGE, 0.0, 1.0)


func _swing(charged: bool) -> void:
	swing_charged = charged
	swing_power = charge_level() if charged else 0.0
	swing_time = pitch_t
	charging = false
	if batter_anim:
		# the timing decides where the bat meets the ball: early is out in
		# front (pulled), late is deep; the clip's contact frame is moved there
		var err := swing_time + SWING_LAG - float(pitch.duration)
		contact_t = -1.0
		if absf(err) <= _swing_window(charged, star_armed):
			contact_t = float(pitch.duration) + clampf(err * 4.0, -0.35, 0.2) / _pitch_speed()
		var meet := contact_t if contact_t >= 0.0 else pitch_t + SWING_LAG
		batter_anim.swing(meet - pitch_t, "star" if star_armed else ("power" if charged else "contact"), swing_power)
	else:
		batter_fig.play("swing", SWING_CONTACT_AT - SWING_LAG, 1.0)
	if charged and swing_power >= 1.0:
		hud.flash("FULL POWER!", Color(1.0, 0.85, 0.2), 0.6)
	sounds.swing(charged or star_armed)
	_log("SWING %s%s hold=%.2f power=%.2f" % ["star " if star_armed else "", "power" if charged else "contact", charge_hold, swing_power])


## Seconds either side of perfect that still make contact.
func _swing_window(charged: bool, star: bool) -> float:
	var window := SWING_WINDOW * batter_char().contact_mult() * float(bat_mood.contact)
	window *= 0.75 if charged else CONTACT_WINDOW_BONUS
	if star:
		window *= 1.2
	return window


## Pitch time up to which a new press of A still starts a power swing: never
## late enough to swallow a contact swing that could have hit the ball.
func _late_charge_until() -> float:
	return minf(LATE_CHARGE_GRACE, float(pitch.duration) - SWING_LAG - _swing_window(false, star_armed))


## Seconds past the plate at which the pitch is called. Waits a little longer
## for a late swing if the batter hasn't swung yet.
func _call_delay() -> float:
	if swing_time >= 0.0 or bunting:
		return CALL_DELAY
	return clampf(_swing_window(charging, star_armed) - SWING_LAG, CALL_DELAY, CALL_DELAY_MAX)


## Metres per second of the pitch on its way in.
func _pitch_speed() -> float:
	return maxf(pitch_start.distance_to(Vector3(aim.x, aim.y, 0.0)) / float(pitch.duration), 1.0)


## Where the pitch will cross the plate if it keeps its current break.
func _predicted_crossing() -> Vector2:
	var p := _pitch_position(float(pitch.duration) - 0.0001)
	return Vector2(p.x, p.y)


## Batter's body follows the controls: lean toward the swing ring, coil while
## a power swing charges, square around to bunt, and in a swing aim the bat at
## the ball if it's going to be hit (at the ring if not).
func _drive_batter_anim() -> void:
	if batter_anim == null or not phase in [Phase.PRE_PITCH, Phase.WINDUP, Phase.PITCH_FLIGHT]:
		return
	var ring := to_global(Vector3(cursor.x, cursor.y, 0.0))
	if not batter_anim.swinging():
		batter_anim.aim_world = ring
		batter_anim.aim_weight = 0.18
		if charging:
			if batter_anim.mode != BatterAnimator.Mode.CHARGE:
				batter_anim.start_charge()
			batter_anim.charge = charge_level()
		else:
			batter_anim.cancel_charge()
			batter_anim.set_bunt(bunting)
	if phase != Phase.PITCH_FLIGHT:
		return
	var dur := float(pitch.duration)
	var bunt_hit := swing_time < 0.0 and bunting
	if bunt_hit:
		contact_t = dur - 0.1 / _pitch_speed()
	elif swing_time < 0.0:
		contact_t = -1.0
	if contact_t < 0.0:
		ball_on_bat = false
		return
	var reach := bunt_reach() if bunt_hit else swing_reach()
	var crossing := _predicted_crossing()
	var met := bat_meet(crossing, reach)
	var will_hit: bool = met.hit
	if bunt_hit:
		# the bat stays level across the plate at the ring and meets the ball
		# where it is along the barrel, so the bunt's direction is visible;
		# it only comes up or down to the ball's height
		var meet := _pitch_position(contact_t)
		var y := meet.y if will_hit else cursor.y
		batter_anim.aim_world = to_global(Vector3(cursor.x, y, meet.z))
		ball_on_bat = will_hit and pitch_t >= contact_t
		if ball_on_bat:
			ball.position = meet
		batter_anim.hold(null)
		return
	if will_hit:
		var meet := _pitch_position(contact_t)
		if met.handle:
			# the star stays where it was aimed; the ball runs into the handle
			meet += Vector3(cursor.x - crossing.x, cursor.y - crossing.y, 0.0)
		batter_anim.aim_world = to_global(meet)
	elif batter_anim.swinging() or bunt_hit:
		batter_anim.aim_world = ring
	# from the moment it reaches the bat until the hit is decided, the ball rides the sweet spot
	ball_on_bat = will_hit and pitch_t >= contact_t
	batter_anim.hold(ball if ball_on_bat else null, met.back)


## 0..1 from how close a held button was let go to its sweet spot
## (pitching fastball and charged swing share this).
static func charge_quality(hold: float, perfect_at: float, window: float, falloff: float) -> float:
	var off := absf(hold - perfect_at)
	if off <= window:
		return 1.0
	return clampf(1.0 - (off - window) / falloff, 0.0, 0.95)


## 0..1 speed from how close the release was to the sweet spot.
static func pitch_quality(hold: float) -> float:
	return charge_quality(hold, PITCH_PERFECT_AT, PITCH_PERFECT_WINDOW, PITCH_FALLOFF)


## The power swing's ring closes onto the reticle as it charges and turns
## gold at full power. For the wand it's a star that closes onto its star.
func _update_swing_charge_ring(show: bool, base_r: float) -> void:
	swing_charge_ring.visible = show
	if not show:
		return
	var lvl := charge_level()
	var gap := 0.01 + (1.0 - lvl) * 0.3
	swing_charge_ring.position = Vector3(cursor.x, cursor.y, 0.02)
	if batter_char().bat_shape == BatShape.Kind.ROUND:
		swing_charge_ring.mesh = _round_charge
		swing_charge_ring.rotation = Vector3(PI / 2.0, 0.0, 0.0)
		_round_charge.outer_radius = base_r + gap
		_round_charge.inner_radius = base_r + gap - 0.03
	else:
		var side := _hands_side()
		var star := BatShape.star_points(base_r + gap / BatShape.STAR_TIP, side)
		swing_charge_ring.mesh = BatShape.line_mesh(star, 0.02)
		swing_charge_ring.rotation = Vector3(0.0, 0.0, side * BatShape.SWING_TILT)
	var hot := lvl >= 1.0
	(swing_charge_ring.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.85, 0.2, 1.0) if hot else Color(1, 1, 1, 0.85)


func _update_charge_ring() -> void:
	# shrinks onto the pitcher's throwing hand, then opens up again if you hold too long
	var off := absf(pitch_hold - PITCH_PERFECT_AT)
	var r := 0.11 + off * 1.1
	charge_ring.visible = true
	charge_ring.position = pitcher().position + Vector3(-0.35, 1.9, 0.8)
	var tm := charge_ring.mesh as TorusMesh
	tm.outer_radius = r
	tm.inner_radius = r - 0.03
	var hot := off <= PITCH_PERFECT_WINDOW
	(charge_ring.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.85, 0.2, 1.0) if hot else Color(1, 1, 1, 0.85)


func _start_windup(kind: String, quality := 0.0) -> void:
	hud.sub_label.text = ""
	var p := pitcher()
	# a charged fastball tires the arm faster
	var cost := 2 if kind == "fastball" and quality > 0.7 else 1
	state.pitch_count[fld_team()] += cost
	var over: int = state.pitch_count[fld_team()] - p.character.stamina_pitches()
	pitch = PitchTypes.make(kind, p.character, maxi(0, over), quality)
	# same pitch speed on any size diamond: a longer throw takes longer
	pitch.duration *= stage.mound_dist / Stage.REF_MOUND_DIST
	if quality >= 1.0:   # same for both charged pitches: the flash doesn't give the type away
		hud.flash("PERFECT PITCH!", Color(1.0, 0.85, 0.2), 0.7)
	_log("PITCH %s q=%.2f dur=%.2f" % [kind, quality, pitch.duration])
	if over > 0 and over <= cost:
		hud.flash("%s IS GETTING TIRED" % p.character.display_name.to_upper(), Color(1, 0.7, 0.4), 1.2)
	if kind == "special":
		state.stars[fld_team()] -= 1
		hud.flash(pitch.name + "!", Color(0.6, 0.9, 1.0), 1.0)
	var pw := power_of(p.character)
	if pw:
		pw.modify_pitch(pitch)
	p.figure.deliver(kind, WINDUP_TIME)
	aim_ring.visible = false
	_set_phase(Phase.WINDUP)
	_log("pitch: " + pitch.name)


func _tick_windup(dt: float, bat_in: InputFrame, _fld_in: InputFrame) -> void:
	_batter_controls(dt, bat_in, false)
	if phase_time >= WINDUP_TIME:
		_release_pitch()


func _release_pitch() -> void:
	var p := pitcher()
	# the ball leaves from the throwing hand, wherever the delivery (and the
	# crouch or stretch for the pitch height) put it
	pitch_start = p.hand_pos()   # where the ball is drawn in his hand right now
	aim = _pitch_target()
	p.figure.ease_pitch_height_out(0.35)
	p.has_ball = false
	holder = null
	ball.state = Ball.State.PITCHED
	ball.position = pitch_start
	pitch_t = 0.0
	sounds.pitch()
	# the strike zone vanishes once the ball is in the air: judge it by eye
	zone_node.visible = false
	_set_phase(Phase.PITCH_FLIGHT)


## Where the pitch is headed at the plate, before the ground gets in the way
## (can be below it). Balls and strikes are called on this.
func pitch_heading() -> Vector2:
	return aim + break_off


## Where the ball actually crosses the plate: a pitch in the dirt hops up.
func pitch_crossing() -> Vector2:
	var p := _pitch_position(float(pitch.duration))
	return Vector2(p.x, p.y)


func _pitch_position(t: float) -> Vector3:
	var dur: float = pitch.duration
	var s := t / dur
	var target := Vector3(aim.x + break_off.x, aim.y + break_off.y, 0.0)
	var p := pitch_start.lerp(target, s)
	if s < 1.0:
		p.y += float(pitch.arc) * 4.0 * s * (1.0 - s)
		p.x += float(pitch.get("bow", 0.0)) * 4.0 * s * (1.0 - s)
		if float(pitch.wobble_amp) > 0.0:
			p.x += sin(s * TAU * float(pitch.wobble_freq)) * float(pitch.wobble_amp) * sin(PI * s)
	# a pitch steered into the dirt skips off it instead of going through
	var floor_y := stage.stand_height(p.x, p.z) + Ball.RADIUS
	if p.y < floor_y:
		p.y = floor_y + (floor_y - p.y) * DIRT_HOP
	return p


func _tick_flight(dt: float, bat_in: InputFrame, fld_in: InputFrame) -> void:
	pitch_t += dt
	var dur: float = pitch.duration
	if pitch_t < dur:
		break_vel += Vector2(fld_in.stick.x, fld_in.stick.y * 0.5) * float(pitch.break_accel) * dt
		break_off = (break_off + break_vel * dt).limit_length(0.9)
	_batter_controls(dt, bat_in, true)
	ball.position = _pitch_position(minf(pitch_t, dur + 0.12))
	ball.spin_pitch(pitch.kind, break_vel, float(pitch.wobble_amp) > 0.0)
	_drive_batter_anim()
	if _batter_takes_pitch():
		power_of(batter_char()).pull_pitch(self)
	if not arrived and pitch_t >= dur:
		arrived = true
		var cross := pitch_crossing()
		plate_pos = Vector3(cross.x, cross.y, 0.0)
	if arrived and pitch_t >= dur + _call_delay():
		_resolve_pitch()


func _resolve_pitch() -> void:
	if batter_anim:
		batter_anim.hold(null)
	var b2 := Vector2(plate_pos.x, plate_pos.y)
	var strike_zone := in_zone(pitch_heading())   # hopping up into the zone off the dirt is no strike
	_log("PLATE x=%.2f y=%.2f zone=%s aim=%.2f,%.2f" % [b2.x, b2.y, "in" if strike_zone else "out", aim.x, aim.y])
	var c := batter_char()
	var pw := power_of(c)
	var flipped := pw != null and pw.flips_call()
	if pw:
		pw.on_pitch_over()
	if _batter_takes_pitch():
		power_of(c).on_pitch_taken(self)
		_strike("ATE THE PITCH")
		return
	if swing_time < 0.0 and bunting:
		if bat_meet(b2, bunt_reach()).hit:
			_contact_bunt(b2)
		else:
			sounds.mitt()
			_strike("BUNT MISSED")
		return
	if swing_time >= 0.0:
		var star := star_armed
		var window := _swing_window(swing_charged, star)
		var reach := swing_reach()
		var err := swing_time + SWING_LAG - float(pitch.duration)
		var met := bat_meet(b2, reach)
		var dist: float = met.dist
		if star:
			state.stars[bat_team()] -= 1
			star_armed = false
		_log("swing err=%.3f dist=%.2f window=%.3f reach=%.2f" % [err, dist, window, reach])
		if absf(err) <= window and met.hit:
			if not star and dist >= reach * FOUL_TIP_EDGE and rng.randf() < FOUL_TIP_CHANCE:
				_foul_tip()
			else:
				_contact_swing(met, err, window, reach, star)
		else:
			if batter_anim:
				batter_anim.missed()
			sounds.mitt()
			_strike("SWING AND A MISS")
		return
	sounds.mitt()
	# a pitch in the dirt is marked down where it hit, not at the top of its hop
	var mark := Vector2(b2.x, minf(b2.y, maxf(pitch_heading().y, Ball.RADIUS)))
	if flipped:
		CallReview.start(self, strike_zone, mark)
		return
	if strike_zone:
		_strike("STRIKE")
	else:
		_ball()
	_show_call(mark, strike_zone)


## After a taken pitch the zone comes back with a dot where the ball crossed
## (red = strike, blue = ball), so the call can be checked.
func _show_call(b2: Vector2, strike: bool) -> void:
	zone_node.visible = true
	pitch_mark.position = Vector3(b2.x, b2.y, 0.03)
	(pitch_mark.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.35, 0.3, 0.95) if strike else Color(0.4, 0.75, 1.0, 0.95)
	pitch_mark.visible = true


func _contact_swing(met: Dictionary, err: float, window: float, reach: float, star: bool) -> void:
	var c := batter_char()
	var qt := 1.0 - absf(err) / window
	# full quality anywhere on the sweet spot, falling off to the dashed edge
	var sweet := reach * SWEET_SPOT_FRAC
	var qp := 0.0 if met.handle else clampf(1.0 - (float(met.dist) - sweet) / (reach - sweet), 0.0, 1.0)
	var q := clampf(0.55 * qt + 0.45 * qp, 0.0, 1.0)
	var hand := -1.0 if c.bats_left else 1.0
	var spray := (err / window) * 52.0 * hand
	spray += met.at.x / reach * 8.0
	spray += rng.randf_range(-6.0, 6.0) * (1.2 - q) * c.spread_mult()
	# the hitter's favourite side: pull is toward third for a righty
	spray -= c.pull_bias() * hand
	var dy: float = -met.at.y
	var launch := 14.0 + c.launch_bias() - (dy / reach) * 40.0 + rng.randf_range(-5.0, 5.0) + (1.0 - q) * rng.randf_range(-20.0, 25.0)
	launch = clampf(launch, -25.0, 75.0)
	var speed := 12.0 + 13.6 * q
	# a half-charged power swing is only partly harder than a contact swing
	# (and still has the power swing's smaller reach and window)
	speed *= lerpf(c.slap_power_mult(), c.charge_power_mult() * 1.12, swing_power) if swing_charged else c.slap_power_mult()
	speed *= float(bat_mood.power)
	# carry: well-struck balls in the air jump off the bat a bit more, and
	# AIR_CARRY adds to all of them in a big park (grounders are untouched)
	speed *= 1.0 + (AIR_CARRY + CARRY * q) * smoothstep(10.0, 24.0, launch)
	var hit := {"speed": speed, "launch": launch, "spray": spray, "quality": q}
	if star:
		AbilityDB.apply_star_swing(c.star_swing_id, hit)
		hud.flash(AbilityDB.star_swing_name(c.star_swing_id) + "!", Color(1, 0.85, 0.2), 1.2)
	var pw := power_of(c)
	if pw:
		pw.modify_hit(hit)
	if met.handle:
		hit.speed *= HANDLE_SPEED
		hud.flash("OFF THE HANDLE", Color(1, 0.8, 0.5), 0.8)
	_log(("handle " if met.handle else "") + "contact q=%.2f speed=%.1f launch=%.0f spray=%.0f" % [q, hit.speed, hit.launch, hit.spray])
	play_was_bunt = false
	# where on the bat: out toward the end or in by the hands (a swing that's
	# early catches it out there, a late one is jammed), and over or under it
	BatSounds.swing(self, Vector2(met.at.x * hand / reach - 0.5 * err / window, -dy / reach), q, hit.speed)
	_launch_hit(hit, met.handle)


## The bat only nicked it: the ball goes sharp and straight back at the catcher.
## If he holds it, it's a strike like a swing and miss, so it can be strike
## three. If he doesn't, it's a plain foul ball.
func _foul_tip() -> void:
	BatSounds.tip(self)
	if batter_anim:
		batter_anim.contact()
	var catcher := fielder_by_pos["C"] as Fielder
	if rng.randf() < catcher.character.error_chance(1.0):
		_foul_tip_dropped()
	else:
		_foul_tip_held()


func _foul_tip_held() -> void:
	_log("foul tip, caught")
	tip_from = ball.position
	tip_to = to_local((fielder_by_pos["C"] as Fielder).figure.glove_world())
	tip_t = 0.0
	holder = null
	ball.hold()
	sounds.mitt(FOUL_TIP_FLIGHT)
	_strike("FOUL TIP")
	ball.visible = true


func _foul_tip_dropped() -> void:
	_log("foul tip, dropped")
	play_was_bunt = false
	infield_fly = false
	runs_this_play = 0
	ball.launch(ball.position, Vector3(rng.randf_range(-3.0, 3.0), rng.randf_range(2.0, 4.5), rng.randf_range(9.0, 13.0)))
	_foul_ball()


func _contact_bunt(b2: Vector2) -> void:
	if batter_anim:
		batter_anim.swing(0.0, "bunt")
		batter_anim.contact()
	else:
		batter_fig.play("swing", SWING_CONTACT_AT - 0.02, 0.4)
	var met := bat_meet(b2, bunt_reach())
	var off: Vector2 = met.at * Vector2(HANDLE_BUNT if met.handle else 1.0, 1.0)
	var hit := bunt_result(off, bunt_reach(), batter_char().bunt_mult(), _pitch_speed(), rng)
	if hit.kind == "pop":
		hud.flash("POPPED IT UP", Color(1, 0.7, 0.5), 0.8)
	elif hit.kind == "chop":
		hud.flash("CHOPPED IT", Color(1, 0.8, 0.5), 0.8)
	_log("bunt %s off=%.2f,%.2f speed=%.1f launch=%.0f spray=%.0f" % [hit.kind, off.x / bunt_reach(), off.y / bunt_reach(), hit.speed, hit.launch, hit.spray])
	play_was_bunt = true
	BatSounds.bunt(self, hit.kind)
	_launch_hit(hit)


## How a bunt comes off the bat. off = where the ball met the bat,
## relative to the sweet spot (metres); skill = CharacterData.bunt_mult();
## pace = pitch speed in m/s (harder pitches deaden less).
static func bunt_result(off: Vector2, reach: float, skill: float, pace: float, r: RandomNumberGenerator) -> Dictionary:
	var o := off / reach
	var good := clampf((skill - 0.65) / 0.7, 0.0, 1.0)   # 0 = worst bunter, 1 = best
	var hard := clampf(pace / 22.0, 0.8, 1.25)
	var spray := o.x * BUNT_SPRAY + r.randfn(0.0, lerpf(7.0, 3.0, good))
	var kind := "bunt"
	var speed: float
	var launch: float
	if o.y > BUNT_POP:
		# bat under the ball: up it goes, an easy catch
		kind = "pop"
		var u := (o.y - BUNT_POP) / (1.0 - BUNT_POP)
		launch = lerpf(45.0, 72.0, u) + r.randf_range(-5.0, 5.0)
		speed = lerpf(7.5, 10.5, u)
	elif o.y < -BUNT_CHOP:
		# bat on top of the ball: chopped down hard, gets to the infield quick
		kind = "chop"
		var u := (-o.y - BUNT_CHOP) / (1.0 - BUNT_CHOP)
		launch = lerpf(-14.0, -32.0, u)
		speed = lerpf(6.5, 9.5, u) * hard
	else:
		# a real bunt: soft off the sweet spot, firmer further out
		launch = -3.0 + o.y * 10.0 + r.randf_range(-3.0, 3.0)
		speed = (6.0 + 2.6 * o.length_squared()) * hard * lerpf(1.08, 0.92, good) + r.randf_range(-0.4, 0.4)
	return {"speed": speed, "launch": launch, "spray": spray, "quality": 0.3, "kind": kind}


func _launch_hit(hit: Dictionary, off_handle := false) -> void:
	var phi := deg_to_rad(float(hit.spray))
	var th := deg_to_rad(float(hit.launch))
	var dir := Vector3(sin(phi), 0.0, -cos(phi))
	var v := dir * cos(th) * float(hit.speed) + Vector3.UP * sin(th) * float(hit.speed)
	# off the bat where they met (out front when pulled), else just in front of the plate
	var from := plate_pos + Vector3(0, 0, -0.2)
	if (play_was_bunt or off_handle) and ball_on_bat:
		from = ball.position
		from.z = minf(from.z, -0.05)
	elif ball_on_bat and batter_anim:
		batter_anim.hold(null)
		from = to_local(batter_anim.sweet_spot_world())
		from.z = minf(from.z, -0.05)
	ball.launch(from, v)
	crowd.ball_hit()
	ball_on_bat = false
	var land := ball.predict_landing()
	_log("BATTED la=%.0f ev=%.1f land=%.1f hang=%.2f ang=%.0f" % [hit.launch, hit.speed, Vector2(land.x, land.z).length(), ball.time_to_landing(), rad_to_deg(atan2(land.x, -land.z))])
	_begin_play()


## The pop-up only ever says STRIKE (or OUT on strike three); `reason` is
## for the log so playtest reports still tell a whiff from a called strike.
func _strike(reason: String) -> void:
	state.strikes += 1
	sounds.call_strike(state.strikes)
	if state.strikes >= 3:
		state.outs += 1
		hud.flash("OUT", Color(1, 0.4, 0.4), 1.2)
		_log("strikeout (%s)" % reason)
		crowd.react(&"big_cheer", fld_team())
		_tell_pitcher_strikeout()
		_batter_done()
	else:
		hud.flash("STRIKE", Color(1, 0.6, 0.4), 0.9)
		_log(reason)
		if state.strikes == 2:
			crowd.react(&"clap", fld_team())
	_pause_result(1.1)


func _ball() -> void:
	state.balls += 1
	sounds.call_ball(state.balls)
	if state.balls >= 4:
		hud.flash("WALK", Color(0.6, 0.9, 1.0), 1.2)
		_log("walk")
		crowd.react(&"clap" if -1 in state.bases else &"big_cheer", bat_team())
		var batter: int = state.batter_idx[bat_team()]
		if state.bases[0] != -1:
			if state.bases[1] != -1:
				if state.bases[2] != -1:
					_score_runs(1)
				state.bases[2] = state.bases[1]
			state.bases[1] = state.bases[0]
		state.bases[0] = batter
		_batter_done()
	else:
		hud.flash("BALL", Color(0.7, 0.85, 1.0), 0.8)
		_log("ball")
	_pause_result(1.1)


func _batter_done() -> void:
	var pw := power_of(batter_char())
	if pw:
		pw.on_at_bat_over(self)
	state.advance_batter(teams[bat_team()].lineup.size())
	state.reset_count()


func _pause_result(wait: float, keep_ball := false) -> void:
	result_wait = wait
	_show_markers(false)
	ball.visible = keep_ball
	_set_phase(Phase.PITCH_RESULT)


func _tell_pitcher_strikeout() -> void:
	var pw := power_of(pitcher().character)
	if pw:
		pw.on_strikeout(pitcher(), self)


## The batter reached base on a ball in play.
func _tell_pitcher_hit() -> void:
	if not clean_hit:
		return
	_log("hit off " + pitcher().character.display_name)
	var pw := power_of(pitcher().character)
	if pw:
		pw.on_hit_allowed(pitcher(), self)


func _score_runs(n: int) -> void:
	state.score[bat_team()] += n
	_update_scoreboard()


func _use_power(c: CharacterData) -> void:
	var pw := power_of(c)
	if pw and pw.is_active_power():
		if pw.activate(self) and not pw.is_secret():
			hud.flash(pw.display_name() + "!", Color(0.9, 0.6, 1.0), 1.0)
	else:
		hud.flash("%s has no power yet" % c.display_name, Color(0.8, 0.8, 0.8), 0.8)
		sound(&"ui/deny")


# ---------------------------------------------------------------- ball in play

func _begin_play() -> void:
	_set_phase(Phase.IN_PLAY)
	_show_markers(false)
	fly_out = false
	clean_hit = true
	throw_bases.clear()
	hold_go = false
	run_to_base = -1
	fair_locked = false
	ball_touched = false
	pulled_by = null
	pull_wait.clear()
	for f in fielders:
		if _in_pull_range(f):
			pull_wait.append(f)
	ball.allow_exit = true
	runs_this_play = 0
	idle_time = 0.0
	play_time = 0.0
	holder = null
	throw_receiver = null
	throw_target = -1
	pending_throw = -1
	if batter_anim:
		loose_bat = batter_anim.toss_bat(self, rng)
	batter_fig.visible = false
	(fielder_by_pos["C"] as Fielder).figure.scale = Vector3.ONE
	var br := _spawn_runner(state.batter_idx[bat_team()], 0)
	br.is_batter = true
	br.forced = true
	br.heading = 1
	if br.power:
		br.power.on_batter_runs(br, self)
	var chain := true
	for b in [1, 2, 3]:
		var r := _runner_starting_at(b)
		if r == null:
			chain = false
		elif chain:
			r.forced = true
			r.heading = b + 1
	controlled = null
	_refresh_path()
	_update_controlled()
	_set_split(false)
	_flip_aim = false
	camera.set_mode(BroadcastCamera.Mode.FOLLOW)
	control_ring.visible = true
	infield_fly = false
	last_play_hr = false
	_check_infield_fly(br)


## Infield fly rule: fewer than two outs, runners on first and second, and a
## fair pop-up an infielder can settle under. The batter is out right away so
## the defence can't drop it on purpose for a double play; runners aren't
## forced and only have to tag up if it's caught. Foul, it's just a foul.
func _check_infield_fly(batter_runner: Runner) -> void:
	if play_was_bunt or state.outs >= 2 or state.bases[0] == -1 or state.bases[1] == -1:
		return
	var land := ball.predict_landing()
	# lands no deeper than the infielders can drift (1.5 base paths)
	if ball.time_to_landing() < INFIELD_FLY_MIN_HANG or Vector2(land.x, land.z).length() > stage.base_dist * 1.5:
		return
	if not stage.is_fair(land):
		return
	infield_fly = true
	_make_out(batter_runner, "INFIELD FLY", false)
	for r in runners:
		r.forced = false
	hud.sub_label.text = "Batter out. Runners at their own risk"


func _runner_starting_at(b: int) -> Runner:
	for r in runners:
		if r.start_base == b and not r.is_batter:
			return r
	return null


func _tick_in_play(dt: float, bat_in: InputFrame, fld_in: InputFrame) -> void:
	play_time += dt
	# 1. ball flight
	if ball.state == Ball.State.LIVE:
		ball.allow_exit = not ball_touched
		for e in ball.step(dt, stage):
			if e == "over_fence" and not ball_touched:
				if stage.is_fair(ball.position):
					if ball.has_bounced:
						_ground_rule_double()
					else:
						_home_run()
				else:
					_foul_ball()
				return
			if e == "wall" and not ball_touched:
				if stage.is_fair(ball.position):
					fair_locked = true
					hud.flash("OFF THE WALL!", Color(1, 0.9, 0.5), 1.0)
					crowd.react(&"ooh")
					_log("off the wall")
				else:
					_foul_ball()
					return
		if throw_receiver and ball.on_ground:
			throw_receiver = null
		if _check_runner_hit():
			return
		if _check_out_of_play():
			return
		if not ball_touched and ball.has_bounced and not fair_locked:
			var d := Vector2(ball.position.x, ball.position.z).length()
			var fair := stage.is_fair(ball.position)
			if fair and d > stage.infield_depth():
				fair_locked = true
			elif not fair and (d > stage.infield_depth() or (ball.on_ground and ball.vel.length() < 0.4)):
				_foul_ball()
				return
	elif holder:
		holder.carry_time += dt
		ball.position = holder.hand_pos()
	# 2. fielders
	_refresh_path()
	_update_controlled()
	coverage = _compute_coverage()
	for f in fielders:
		f.no_catch_time = maxf(0.0, f.no_catch_time - dt)
		f.anim.auto_dive = f != controlled
		var mv := Vector3(fld_in.stick.x, 0, -fld_in.stick.y)
		if f == controlled and f != holder and not f.busy():
			if fld_in.just(DIVE_BUTTON):
				f.dive(mv)
				_log("%s dives" % f.pos_name)
			elif fld_in.just(JUMP_BUTTON):
				f.jump(mv)
				_log("%s jumps" % f.pos_name)
		if f.busy():
			f.tick_move(dt)
		elif f == controlled:
			if f == holder and run_to_base >= 0:
				var to_base := base_pos(run_to_base) - f.position
				if mv.length() < 0.1 or mv.normalized().dot(Vector3(to_base.x, 0, to_base.z).normalized()) > 0.2:
					f.move_to(base_pos(run_to_base), dt)
				else:
					run_to_base = -1   # the player steered away: back to manual
					f.move_dir(mv, dt)
			elif mv.length() < 0.1 and f == throw_receiver:
				f.move_to(base_pos(throw_target), dt)
			else:
				f.move_dir(mv, dt)
		else:
			f.move_to(_ai_target(f), dt)
		f.position = stage.clamp_in_play(f.position)
		f.position.y = stage.stand_height(f.position.x, f.position.z) + f.air
		if f.power:
			f.power.on_play_tick(f, self, dt)
	# 3. catches
	if holder == null and ball.state == Ball.State.LIVE:
		for f in fielders:
			if f.no_catch_time > 0.0 or (f.diving() and not f.going_for_it()):
				continue
			if not f.can_catch(ball.position.y - f.position.y):
				f.power.on_cant_catch(f, self)
				continue
			var reach := f.catch_radius(CATCH_RADIUS, ball.vel.length())
			var away := _flat_dist(ball.position, f.catch_center(ball.position))
			if _pull_toward(f, reach):
				continue
			if away < reach and ball.position.y - f.position.y < f.catch_height(CATCH_HEIGHT):
				var edge := 0.0 if pulled_by == f else away / reach
				if _rolls_error(f, edge):
					if phase != Phase.IN_PLAY:
						return
					break
				_on_catch(f)
				if phase != Phase.IN_PLAY:
					return
				break
	# 4. throws
	transfer_time = maxf(0.0, transfer_time - dt)
	if holder and holder == controlled:
		for b in [1, 2, 3, 4]:
			if fld_in.just(THROW_BUTTONS[b]):
				queued_throw = b
	if holder and queued_throw >= 0 and transfer_time <= FielderAnim.THROW_WIND:
		var bag_dist := _flat_dist(holder.position, base_pos(queued_throw))
		if bag_dist > BASE_TOUCH:
			# too close to throw, or nobody's closer: he runs it there himself
			if bag_dist <= THROW_MIN_DIST or _should_run_it(queued_throw):
				if run_to_base != queued_throw:
					_log("%s runs it to %d" % [holder.pos_name, queued_throw])
				run_to_base = queued_throw
			else:
				_throw_to(queued_throw)
		queued_throw = -1
	if fld_in.just(InputFrame.RB) and controlled:
		_use_power(controlled.character)
	# 5. runners
	# X sends everyone to the next base; held, it's a standing go-ahead: each
	# runner keeps going as soon as he touches a base, until you let go or
	# send them back with B
	if bat_in.just(InputFrame.X):
		hold_go = true
	if bat_in.let_go(InputFrame.X) or bat_in.just(InputFrame.B):
		hold_go = false
	if hold_go:
		for r in runners:
			r.advance()
	if bat_in.just(InputFrame.B):
		for r in runners:
			r.retreat()
	for r in runners:
		if r.live():
			_move_runner(r, dt)
			if phase != Phase.IN_PLAY:
				return
			if r.power:
				r.power.on_play_tick(r, self, dt)
	_check_passing()
	if phase != Phase.IN_PLAY:
		return
	# 6. outs
	if holder:
		_check_outs()
		if phase != Phase.IN_PLAY:
			return
	# 7. play over?
	var all_safe := true
	for r in runners:
		if r.live() and not _settled(r):
			all_safe = false
	if holder and all_safe:
		idle_time += dt
	else:
		idle_time = 0.0
	if idle_time > 0.5:
		_end_play(false)
	elif play_time > PLAY_TIME_LIMIT:
		# failsafe: never let a play hang, whatever happened to the ball
		_log("play timed out")
		if holder == null and ball_touched:
			_ball_out_of_play()
		else:
			_end_play(false)


func _settled(r: Runner) -> bool:
	return r.heading == r.base_from and _flat_dist(r.position, base_pos(r.base_from)) < 0.05 and not r.must_retag


func _refresh_path() -> void:
	if ball.state == Ball.State.LIVE:
		ball_path = ball.predict_path(PATH_DT, 90)
	else:
		ball_path = PackedVector3Array([ball.position])


## Earliest point on the ball's path this fielder can get to: [time, point].
func intercept(f: Fielder) -> Array:
	var reach := CATCH_RADIUS * 0.8
	var top := f.plan_height(CATCH_HEIGHT)
	var low := []   # first point he could only get to by going down for it
	for i in ball_path.size():
		var p := ball_path[i]
		if p.y > top:
			continue
		var t := (i + 1) * PATH_DT
		if not low.is_empty() and t >= low[0]:
			break
		if _flat_dist(f.position, p) - reach <= f.speed_toward(p - f.position) * t:
			if f.can_catch(p.y - f.position.y):
				return [t, p]
			if low.is_empty():
				low = [t + f.dive_move.low_ball_delay, p]
	# a hot one he can go down for as it comes by; a slow or dead one he'd only
	# stand over, so that's somebody else's
	if not low.is_empty() and ball.vel.length() > LOW_BALL_SPEED:
		return low
	var last := ball_path[ball_path.size() - 1] if ball_path.size() > 0 else ball.position
	var late := 0.0 if f.can_catch(last.y - f.position.y) else CANT_FIELD
	return [late + ball_path.size() * PATH_DT + _flat_dist(f.position, last) / f.run_speed(), last]


## Where the receiver of a throw should stand: of the points on the throw he
## can get to in time, the one closest to the base it was thrown to (so he can
## tag the bag), or the base itself if the ball's already there.
func _receive_point(f: Fielder) -> Vector3:
	var bp := base_pos(throw_target)
	if ball.state != Ball.State.LIVE or ball_path.is_empty():
		return bp
	var reach := CATCH_RADIUS * 0.8
	var best := Vector3.INF
	var best_d := INF
	for i in ball_path.size():
		var p := ball_path[i]
		if p.y - f.position.y > f.catch_height(CATCH_HEIGHT) or p.y < 0.3 or not f.can_catch(p.y - f.position.y):
			continue
		var t := (i + 1) * PATH_DT
		if _flat_dist(f.position, p) - reach > f.speed_toward(p - f.position) * t:
			continue
		var d := _flat_dist(p, bp)
		if d < best_d:
			best_d = d
			best = Vector3(p.x, 0, p.z)
	if best == Vector3.INF:
		return intercept(f)[1]
	# no need to leave the bag if the ball comes within reach of it
	if best_d < BASE_TOUCH:
		return bp
	return best


func ball_target_point() -> Vector3:
	if controlled:
		return intercept(controlled)[1]
	return ball.position


func _update_controlled() -> void:
	if holder:
		controlled = holder
		return
	if throw_receiver:
		# nobody is yours while a throw is in the air: the receiver runs to
		# take it on his own, and you get him once he has caught it
		controlled = null
		return
	if controlled and controlled.going_for_it():
		return   # see the dive or jump through before handing over
	var best: Fielder = null
	var best_t := INF
	for f in fielders:
		var t: float = intercept(f)[0] + f.recover_left()
		if t < best_t:
			best_t = t
			best = f
	if controlled == null:
		controlled = best
	elif best != controlled:
		var cur_t: float = intercept(controlled)[0] + controlled.recover_left()
		if best_t < cur_t * 0.7 - 0.15:
			controlled = best

func _compute_coverage() -> Dictionary:
	var res := {}
	var used := {}
	var prefs := {
		1: ["1B", "P", "2B"],
		2: ["SS", "2B"] if ball.position.x >= 0.0 else ["2B", "SS"],
		3: ["3B", "SS", "P"],
		4: ["C", "P"],
	}
	for b in [4, 1, 3, 2]:
		for p in prefs[b]:
			var f: Fielder = fielder_by_pos[p]
			if f == controlled or used.has(f) or f == throw_receiver:
				continue
			res[b] = f
			used[f] = true
			break
	if throw_receiver:
		res[throw_target] = throw_receiver
	return res


func _ai_target(f: Fielder) -> Vector3:
	if f == throw_receiver:
		return _receive_point(f)
	for b in coverage.keys():
		if coverage[b] == f:
			return base_pos(b)
	return f.home_spot


## Sure Hands: maybe the fielder boots a batted ball. Hard chances (rockets,
## balls at the edge of the glove) go wrong far more often than routine ones.
## Thrown balls are never dropped; bad throws are rolled in _throw_to.
func _rolls_error(f: Fielder, edge: float) -> bool:
	if ball_touched:
		return false
	var diff := clampf((ball.vel.length() - 8.0) / 22.0, 0.0, 1.0) * 0.65 + clampf(edge, 0.0, 1.0) * 0.35
	if rng.randf() >= f.character.error_chance(diff):
		return false
	if not fair_locked and not stage.is_fair(ball.position):
		# touched over foul ground before it was fair (on the fly or before
		# passing a base): the ball is foul, not loose in play
		_log("%s drops it in foul territory" % f.pos_name)
		_foul_ball()
		return true
	# the ball squirts off the glove; it can't be a fly out any more
	ball_touched = true
	clean_hit = false
	var away := Vector3(ball.vel.x, 0, ball.vel.z) * -0.15
	ball.vel = away + Vector3(rng.randf_range(-2.0, 2.0), rng.randf_range(1.5, 3.0), rng.randf_range(-2.0, 2.0))
	f.no_catch_time = 0.45
	sounds.bobble()
	hud.flash("ERROR!", Color(1, 0.45, 0.35), 0.9)
	crowd.react(&"gasp")
	_log("error: %s bobbles it (difficulty %.2f)" % [f.pos_name, diff])
	return true


## Pull catches (CharacterData.pull_catch_range): a ball passing near him is
## drawn into his hand instead of needing to reach the glove radius. It has to
## come to him: a catcher doesn't pull in a hit on its way off the bat.
func _pull_toward(f: Fielder, reach: float) -> bool:
	if not _in_pull_range(f):
		pull_wait.erase(f)
		return false
	if ball_touched:
		if throw_receiver != f:
			return false
	elif f in pull_wait:
		return false
	if _flat_dist(ball.position, f.position) < reach:
		return false
	if pulled_by != f:
		pulled_by = f
		f.figure.play(f.character.catch_anim, 0.0)
		sound(&"powers/wand_pull", 0.0, 1.0, f.position)
		_log("%s pulls the ball in" % f.pos_name)
	var to := f.hand_pos() - ball.position
	ball.vel = to.normalized() * maxf(14.0, ball.vel.length())
	return true


func _in_pull_range(f: Fielder) -> bool:
	var range := f.character.pull_catch_range
	# reaches up for flies as well as out for grounders
	return range > 0.0 and _flat_dist(ball.position, f.position) <= range \
			and ball.position.y - f.position.y <= f.character.catch_height(CATCH_HEIGHT) + range * 0.6


func _on_catch(f: Fielder) -> void:
	var batted_in_air := not ball_touched and not ball.has_bounced
	if not ball_touched and ball.has_bounced and not fair_locked and not stage.is_fair(ball.position):
		_foul_ball()
		return
	sounds.caught(f)
	ball_touched = true
	throw_receiver = null
	holder = f
	f.has_ball = true
	ball.hold()
	controlled = f
	queued_throw = -1
	run_to_base = -1
	transfer_time = 0.3 if ball.has_bounced else 0.4  # glove-to-hand before a throw
	transfer_time = maxf(transfer_time, f.recover_left())   # after a dive he has to get up first
	f.carry_time = -transfer_time
	f.anim.on_catch(ball.position, transfer_time, f.last_speed > 2.0)
	pulled_by = null
	if f.power:
		f.power.on_catch(f, self)
	if batted_in_air:
		fly_out = true
		_log("fly out caught by " + f.pos_name)
		for r in runners:
			if r.is_batter and r.live():
				_make_out(r, "CAUGHT!", false)
				if phase != Phase.IN_PLAY:
					return
		for r in runners:
			if not r.live() or r.is_batter:
				continue
			r.forced = false
			if r.scored:
				continue
			r.base_from = r.start_base
			r.heading = r.start_base
			if _flat_dist(r.position, base_pos(r.start_base)) > 0.05:
				r.must_retag = true
		# runners who crossed home before the catch left too early
		for r in runners:
			if r.scored and not r.is_batter:
				r.scored = false
				state.score[bat_team()] -= 1
				runs_this_play -= 1
				_make_out(r, "LEFT TOO EARLY!", false)
				if phase != Phase.IN_PLAY:
					return
	else:
		_log("fielded by " + f.pos_name)


## A fair batted ball that hits a runner off base before any fielder touches it:
## the runner is out, the ball is dead, the batter gets first and only forced
## runners move up.
func _check_runner_hit() -> bool:
	if ball_touched or ball.position.y > 1.9:
		return false
	if Vector2(ball.position.x, ball.position.z).length() > stage.infield_depth() + 4.0 or not stage.is_fair(ball.position):
		return false
	for r in runners:
		if not r.live() or r.is_batter:
			continue
		if _flat_dist(r.position, base_pos(r.base_from)) < ON_BASE:
			continue
		if _flat_dist(ball.position, r.position) < RUNNER_HIT_RADIUS:
			_runner_hit(r)
			return true
	return false


func _runner_hit(hit_r: Runner) -> void:
	_score_runs(-runs_this_play)
	runs_this_play = 0
	ball.visible = false
	ball.hold()
	hit_r.out = true
	hit_r.visible = false
	state.outs += 1
	sounds.tag(hit_r.position)
	sounds.call_out()
	hud.flash("HIT BY THE BALL - OUT!", Color(1, 0.4, 0.4), 1.4)
	_log("OUT: runner hit by batted ball")
	crowd.react(&"gasp")
	var nb := [-1, -1, -1]
	if state.outs < 3:
		for r in runners:
			if r.live() and not r.is_batter and r.start_base >= 1:
				nb[r.start_base - 1] = r.lineup_idx
		var carry: int = state.batter_idx[bat_team()]
		if infield_fly:
			carry = -1  # batter already out on the infield fly
		for b in 3:
			if carry == -1:
				break
			var here: int = nb[b]
			nb[b] = carry
			carry = here
		if carry != -1:
			_score_runs(1)
	state.bases = nb
	for r in runners:
		if r.is_batter:
			_log("AB_RESULT %s base=%d" % ["OUT" if not r.live() else "SAFE", 0 if not r.live() else 1])
			if r.live():
				_tell_pitcher_hit()
	_batter_done()
	_finish_play(1.6)


## The ball has left the field of play, or ended up where no fielder may go.
## Thrown: every runner gets two bases from where they were at the throw.
## Batted and fair: ground rule double. Batted and foul: foul ball.
func _check_out_of_play() -> bool:
	if stage.play_area.size() < 3:
		return false
	var q := Vector2(ball.position.x, ball.position.z)
	if Geometry2D.is_point_in_polygon(q, stage.play_area):
		return false
	if not ball_touched:
		if not ball.has_bounced:
			return false   # still in the air: may yet be a homer or a catch at the wall
		if fair_locked or stage.is_fair(ball.position):
			_ground_rule_double()
		else:
			_foul_ball()
		return true
	_ball_out_of_play()
	return true


func _ball_out_of_play() -> void:
	_score_runs(-runs_this_play)
	runs_this_play = 0
	var nb := [-1, -1, -1]
	var runs := 0
	var order := runners.duplicate()
	order.sort_custom(func(a: Runner, b: Runner) -> bool: return a.start_base > b.start_base)
	for r: Runner in order:
		if not r.live() and not r.scored:
			continue
		var from: int = throw_bases.get(r, r.base_from)
		var dest := mini(from + 2, 4)
		if r.scored:
			dest = 4
		while dest < 4 and nb[dest - 1] != -1:
			dest += 1
		if dest >= 4:
			runs += 1
		else:
			nb[dest - 1] = r.lineup_idx
	_score_runs(runs)
	runs_this_play = runs
	state.bases = nb
	for r in runners:
		if r.is_batter:
			_log("AB_RESULT %s base=%d" % ["OUT" if r.out else "SAFE", mini(throw_bases.get(r, r.base_from) + 2, 4)])
			if throw_bases.get(r, r.base_from) >= 1:
				_tell_pitcher_hit()
	_batter_done()
	hud.flash("BALL OUT OF PLAY", Color(1, 0.9, 0.5), 1.6)
	hud.sub_label.text = "Two bases for every runner"
	_log("thrown ball out of play")
	crowd.react(&"big_cheer" if runs > 0 else &"gasp", bat_team())
	_finish_play(2.2)


## A runner who passes the runner ahead of him on the base path is out.
func _check_passing() -> void:
	for r in runners:
		if not r.live():
			continue
		for o in runners:
			if o == r or not o.live() or o.start_base <= r.start_base:
				continue
			if _path_progress(r) > _path_progress(o) + 0.02:
				_make_out(r, "PASSED THE RUNNER!", false)
				return


## How far around the bases a runner is (1.5 = halfway from first to second).
func _path_progress(r: Runner) -> float:
	var a := mini(r.base_from, r.heading)
	var b := maxi(r.base_from, r.heading)
	if a == b:
		return float(a)
	var pa := base_pos(a)
	var seg := _flat_dist(pa, base_pos(b))
	return a + clampf(_flat_dist(pa, r.position) / maxf(seg, 0.01), 0.0, 1.0)


## The base this runner is on his way to, or -1 if he's safely on one.
func runner_target(r: Runner) -> int:
	if not r.live() or _settled(r):
		return -1
	return r.start_base if r.must_retag else r.heading


## By how many seconds the ball (thrown or carried by the holder) would beat
## this runner to the base he is on his way to. Negative: he'd be safe.
func out_margin(r: Runner) -> float:
	var b := runner_target(r)
	if b < 0 or holder == null:
		return -INF
	var bp := base_pos(b)
	var runner_t := _flat_dist(r.position, bp) / maxf(r.current_speed(), 0.1)
	var carry := maxf(0.0, _flat_dist(holder.position, bp) - BASE_TOUCH)
	var run_t := _carry_time_to(b)
	var ball_t := run_t
	if carry > THROW_MIN_DIST - BASE_TOUCH and not _should_run_it(b):
		var cover := _cover_man(b, holder)
		var flight := _flat_dist(holder.position, bp) / _throw_speed(holder, cover)
		var cover_t := maxf(0.0, _flat_dist(cover.position, bp) - BASE_TOUCH) / cover.run_speed()
		ball_t = maxf(maxf(transfer_time, FielderAnim.THROW_WIND) + flight, cover_t)
		if holder.carry_speed() > holder.speed:
			ball_t = minf(ball_t, run_t)
	return runner_t - ball_t


## Seconds the ball holder needs to run the ball to base b himself.
func _carry_time_to(b: int) -> float:
	var d := maxf(0.0, _flat_dist(holder.position, base_pos(b)) - BASE_TOUCH)
	return d / holder.run_speed() if holder.carry_speed() <= holder.speed else maxf(transfer_time, 0.0) + d / holder.carry_speed()


## Should the CPU run it to base b instead of throwing? Only for someone faster
## with the ball than without (Sterling): when he's about as quick as his own
## throw, which can also miss.
func better_to_carry(b: int) -> bool:
	if holder == null or holder.carry_speed() <= holder.speed:
		return false
	var cover := _cover_man(b, holder)
	var flight := _flat_dist(holder.position, base_pos(b)) / _throw_speed(holder, cover)
	var cover_t := maxf(0.0, _flat_dist(cover.position, base_pos(b)) - BASE_TOUCH) / cover.run_speed()
	return _carry_time_to(b) < maxf(maxf(transfer_time, FielderAnim.THROW_WIND) + flight, cover_t) + CARRY_EDGE


## Where the CPU sends the ball: the furthest-along runner it can still get,
## or with two outs the surest out. If nobody can be had, an outfielder gets
## it in ahead of the lead runner and an infielder holds on to it (-1).
func best_throw_base() -> int:
	var best := -1
	var best_margin := 0.0
	var lead := -1
	for r in runners:
		var b := runner_target(r)
		if b < 0:
			continue
		lead = maxi(lead, b)
		var margin := out_margin(r)
		if margin < 0.0:
			continue
		if best == -1 or (margin > best_margin if state.outs >= 2 else b > best):
			best = b
			best_margin = margin
	if best == -1 and holder and _flat_dist(holder.position, stage.mound_position()) > stage.base_dist * 1.2:
		return lead
	return best


## Whoever can get to base b first, the ball holder included.
func _cover_man(b: int, skip: Fielder = null) -> Fielder:
	var bp := base_pos(b)
	var best: Fielder = null
	var best_t := INF
	for f in fielders:
		if f == skip:
			continue
		var t := _carry_time_to(b) if f == holder else maxf(0.0, _flat_dist(f.position, bp) - BASE_TOUCH) / f.run_speed()
		if t < best_t:
			best_t = t
			best = f
	return best


## The ball holder is closest to covering base b himself: he runs it there.
func _should_run_it(b: int) -> bool:
	return _cover_man(b) == holder


## Starts the throw: the fielder winds up and the ball leaves his hand at the
## release (FielderAnim.THROW_WIND later), from wherever his hand is then.
func _throw_to(b: int) -> void:
	run_to_base = -1
	if pending_throw >= 0:
		return
	pending_throw = b
	pending_throw_time = holder.anim.start_throw(base_pos(b))


func _tick_pending_throw(dt: float) -> void:
	if pending_throw < 0:
		return
	if holder == null or phase != Phase.IN_PLAY:
		pending_throw = -1
		return
	pending_throw_time -= dt
	if pending_throw_time <= 0.0:
		var b := pending_throw
		pending_throw = -1
		_launch_throw(b)


func _throw_speed(from: Fielder, to: Fielder) -> float:
	return from.throw_speed(THROW_SPEED) * float(Relationships.throwing(from.character, to.character).speed)


## Throws to the fielder closest to covering base b, leading him to where he
## will be on his way to the bag when the ball gets there.
func _launch_throw(b: int) -> void:
	run_to_base = -1
	var from := holder.hand_pos()
	throw_target = b
	throw_receiver = _cover_man(b, holder)
	var spd := _throw_speed(holder, throw_receiver)
	var mood := Relationships.throwing(holder.character, throw_receiver.character)
	var bp := base_pos(b)
	var aim := bp
	if throw_receiver:
		var rp := throw_receiver.position
		var to_base := Vector3(bp.x - rp.x, 0, bp.z - rp.z)
		var left := maxf(0.0, to_base.length() - 0.3)
		aim = rp
		for i in 3:
			var t_arrive := maxf(_flat_dist(from, aim) / spd, 0.15)
			aim = rp + to_base.normalized() * minf(left, throw_receiver.run_speed() * t_arrive) if left > 0.0 else rp
	var to := Vector3(aim.x, aim.y + 1.2, aim.z)
	# a little scatter on every throw, and now and then a wild one (Sure Hands)
	var miss := holder.character.throw_scatter() * float(mood.scatter)
	var wild := false
	var long_throw := clampf(_flat_dist(from, to) / 40.0, 0.0, 1.0)
	if rng.randf() < holder.character.error_chance(long_throw * 0.7) * 0.6 * float(mood.error):
		miss = rng.randf_range(2.5, 4.5)
		wild = true
		hud.flash("WILD THROW!", Color(1, 0.45, 0.35), 0.9)
		crowd.react(&"gasp")
		if b == 1:
			clean_hit = false
	var miss_dir := rng.randf() * TAU
	to += Vector3(cos(miss_dir) * miss, rng.randf_range(-0.3, 0.6) * minf(miss, 1.0), sin(miss_dir) * miss)
	if not wild and rng.randf() < DIRT_THROW_CHANCE + holder.character.error_chance(long_throw * 0.7) * DIRT_THROW_ERR * float(mood.error):
		# low, at his shoes: anyone who can bend digs it out
		to.y = aim.y + Ball.RADIUS
		_log("throw in the dirt")
	var flat := Vector3(to.x - from.x, 0, to.z - from.z)
	var t := maxf(flat.length() / spd, 0.15)
	var v := flat / t
	v.y = (to.y - from.y) / t + 0.5 * Ball.GRAVITY * t
	holder.has_ball = false
	holder.no_catch_time = 0.4
	holder.figure.face(flat)
	holder.anim.released()
	holder = null
	throw_bases.clear()
	for r in runners:
		if r.live():
			throw_bases[r] = r.base_from
	ball.launch(from, v)
	sounds.throw_ball(from, spd)
	_log("throw to %d (%s)" % [b, throw_receiver.pos_name if throw_receiver else "-"])


func _move_runner(r: Runner, dt: float) -> void:
	var target := base_pos(r.heading)
	var to := target - r.position
	to.y = 0
	var spd := r.current_speed()
	var step := spd * dt
	if to.length() <= step:
		r.position = target
		r.figure.locomotion(0.0)
		if r.must_retag and r.heading == r.start_base:
			r.must_retag = false
		if r.heading != r.base_from:
			r.base_from = r.heading
			if r.forced and r.base_from > r.start_base:
				r.forced = false
			sounds.reached(r)
			if r.base_from > r.start_base:
				crowd.runner_safe(r, r.base_from)
			if r.base_from == 4:
				r.scored = true
				r.visible = false
				runs_this_play += 1
				_score_runs(1)
				hud.flash("RUN SCORES!", Color(1, 0.9, 0.3), 1.0)
				_log("run scores")
	else:
		r.position += to.normalized() * step
		r.figure.face(to)
		if r.heading >= 2 and r.heading != r.base_from and to.length() < SLIDE_DIST and _close_play_at(r.heading):
			r.figure.slide()
		r.figure.locomotion(spd, "idle", r.run_clip())


## Is the ball coming to (or already near) base b? Runners slide into close plays.
func _close_play_at(b: int) -> bool:
	if holder:
		return _flat_dist(holder.position, base_pos(b)) < 9.0
	return throw_target == b and ball.state == Ball.State.LIVE


func _check_outs() -> void:
	var hp := holder.position
	for b in [1, 2, 3, 4]:
		if _flat_dist(hp, base_pos(b)) > BASE_TOUCH:
			continue
		for r in runners:
			if not r.live():
				continue
			if r.forced and r.start_base + 1 == b and r.base_from < b:
				holder.anim.serve()
				_make_out(r, "FORCE OUT!", true)
				if phase != Phase.IN_PLAY:
					return
			elif r.must_retag and r.start_base == b:
				_make_out(r, "DOUBLED OFF!", false)
				if phase != Phase.IN_PLAY:
					return
	for r in runners:
		if not r.live():
			continue
		var on_base := _flat_dist(r.position, base_pos(r.base_from)) < ON_BASE and not r.must_retag
		if not on_base and _flat_dist(hp, r.position) < TAG_RADIUS:
			holder.anim.start_tag(r.position)
			sounds.tag(r.position)
			# a runner who still had to advance is a force out even when he's tagged
			_make_out(r, "TAGGED OUT!", r.forced)
			if phase != Phase.IN_PLAY:
				return


func _make_out(r: Runner, msg: String, by_force: bool) -> void:
	r.out = true
	r.visible = false
	state.outs += 1
	if by_force:
		clean_hit = false
	for o in runners:
		if o != r and o.start_base > r.start_base:
			o.forced = false
	sounds.call_out()
	hud.flash(msg, Color(1, 0.4, 0.4), 1.2)
	_log("OUT: " + msg)
	crowd.out_made(fly_out and r.is_batter and holder != null and holder.going_for_it())
	if state.outs >= 3:
		# no run counts when the third out is a force, the batter short of
		# first, or his fly being caught (however far he had run by then)
		var nullify := by_force or (r.is_batter and (r.base_from == 0 or fly_out))
		_end_play(nullify)


func _end_play(nullify_runs: bool) -> void:
	if phase != Phase.IN_PLAY:
		return
	for r in runners:
		if r.is_batter:
			_log("AB_RESULT %s base=%d" % ["OUT" if r.out else "SAFE", r.base_from])
			if r.base_from >= 1:
				_tell_pitcher_hit()
	if nullify_runs and runs_this_play > 0:
		_score_runs(-runs_this_play)
		_log("runs wiped by third-out force")
	var nb := [-1, -1, -1]
	var order := runners.duplicate()
	order.sort_custom(func(a: Runner, b: Runner) -> bool: return a.start_base > b.start_base)
	for r: Runner in order:
		if not r.live():
			continue
		var b := r.base_from
		if b < 1 or b > 3:
			continue
		if nb[b - 1] == -1:
			nb[b - 1] = r.lineup_idx
		elif state.outs < 3:
			state.outs += 1
			sounds.call_out()
			hud.flash("TWO ON ONE BASE - OUT!", Color(1, 0.4, 0.4), 1.2)
	if state.outs >= 3:
		nb = [-1, -1, -1]
	state.bases = nb
	_batter_done()
	_finish_play(1.3)


func _finish_play(wait: float) -> void:
	result_wait = wait
	control_ring.visible = false
	_set_phase(Phase.PLAY_OVER)
	_log("play over, bases " + str(state.bases))


func _home_run() -> void:
	var runs := 0
	for r in runners:
		if r.live():
			runs += 1
			r.scored = true
			r.visible = false
	last_play_hr = true
	var bonus := stage.home_run_bonus(ball)
	var pw := power_of(batter_char())
	var extra := pw.home_run_bonus(self) if pw else 0
	runs += bonus + extra
	_score_runs(runs)
	state.bases = [-1, -1, -1]
	_batter_done()
	if bonus > 0:
		hud.flash("THROUGH THE DONUT", Color(1, 0.85, 0.15), 3.0)
		hud.sub_label.text = "%d run%s (+%d)" % [runs, "" if runs == 1 else "s", bonus]
		_log("through the donut, +%d" % bonus)
	else:
		hud.flash("HOME RUN!!", Color(1, 0.85, 0.15), 3.0)
		hud.sub_label.text = "%d run%s" % [runs, "" if runs == 1 else "s"]
	if extra > 0:
		hud.sub_label.text = "%d runs (+%d %s)" % [runs, bonus + extra, pw.display_name().to_lower()]
		pw.on_home_run_bonus(self)
	_log("HOME RUN, %d runs" % runs)
	crowd.react(&"roar", bat_team())
	_log("AB_RESULT HR base=4")
	clean_hit = true   # over the fence is a hit whatever a glove did to it
	_tell_pitcher_hit()
	_finish_play(3.0)


func _ground_rule_double() -> void:
	_score_runs(-runs_this_play)
	var nb := [-1, -1, -1]
	var runs := 0
	for r in runners:
		if r.out:
			continue
		var dest := 2 if r.is_batter else r.start_base + 2
		if dest >= 4:
			runs += 1
		else:
			nb[dest - 1] = r.lineup_idx
	_score_runs(runs)
	state.bases = nb
	_batter_done()
	hud.flash("GROUND RULE DOUBLE", Color(0.7, 1.0, 0.7), 2.0)
	_log("ground rule double")
	crowd.react(&"big_cheer", bat_team())
	_log("AB_RESULT SAFE base=2")
	_tell_pitcher_hit()
	_finish_play(2.0)


func _foul_ball() -> void:
	crowd.foul()
	if runs_this_play != 0:
		_score_runs(-runs_this_play)
	if infield_fly:
		# "infield fly, if fair": a foul takes the out back
		infield_fly = false
		state.outs -= 1
		hud.sub_label.text = ""
	control_ring.visible = false
	if play_was_bunt and state.strikes >= 2:
		# a foul bunt with two strikes is strike three
		state.strikes = 3
		state.outs += 1
		hud.flash("OUT", Color(1, 0.4, 0.4), 1.2)
		sounds.call_strike(3)
		_log("strikeout (foul bunt)")
		crowd.react(&"big_cheer", fld_team())
		_tell_pitcher_strikeout()
		_batter_done()
		_pause_result(1.4)
		return
	if state.strikes < 2:
		state.strikes += 1
	sounds.call_foul()
	hud.flash("FOUL", Color(1, 0.8, 0.5), 1.0)
	_log("foul")
	_pause_result(1.6, true)


# ---------------------------------------------------------------- innings / game

func _after_play() -> void:
	hud.sub_label.text = ""
	pitch_mark.visible = false
	zone_node.visible = false
	if not state.top and state.inning >= state.innings_total and state.score[1] > state.score[0]:
		# walk-off: the game ends when the winning run scores, so only a ball
		# out of the park counts every runner
		if not last_play_hr and state.score[1] > state.score[0] + 1:
			state.score[1] = state.score[0] + 1
			_update_scoreboard()
		_game_over()
		return
	if state.outs >= 3:
		_end_half()
		return
	_begin_pitch()


func _end_half() -> void:
	if state.top:
		if state.inning >= state.innings_total and state.score[1] > state.score[0]:
			_game_over()
			return
		state.top = false
	else:
		if state.inning >= state.innings_total and state.score[0] != state.score[1]:
			_game_over()
			return
		state.inning += 1
		state.top = true
	state.outs = 0
	state.bases = [-1, -1, -1]
	state.reset_count()
	_start_half_inning()


func _game_over() -> void:
	state.game_over = true
	var w := 0 if state.score[0] > state.score[1] else 1
	hud.flash("%s WIN!" % teams[w].team_name.to_upper(), teams[w].primary.lightened(0.3), 999.0)
	hud.sub_label.text = "Final: %d - %d    Press A / Start for a new game" % [state.score[0], state.score[1]]
	_set_split(false)
	_flip_aim = false
	camera.set_mode(BroadcastCamera.Mode.OVERVIEW)
	_show_markers(false)
	control_ring.visible = false
	_set_phase(Phase.GAME_OVER)
	_celebrate(w)
	crowd.react(&"roar", w)
	_log("GAME OVER %d-%d" % [state.score[0], state.score[1]])
	game_finished.emit()


## The winners celebrate, the losers slump.
func _celebrate(winner: int) -> void:
	for f in fielders:
		f.figure.play("celebrate" if fld_team() == winner else "slump")
	var bat_clip := "celebrate" if bat_team() == winner else "slump"
	if batter_fig:
		batter_fig.play(bat_clip)
	for r in runners:
		if r.visible:
			r.figure.play(bat_clip)


# ---------------------------------------------------------------- visuals & HUD

## Gloves, hands and bodies (FielderAnim), after the rules have moved everyone.
func _animate_fielders(dt: float) -> void:
	if phase == Phase.IN_PLAY:
		_tick_pending_throw(dt)
	elif bunting and phase in [Phase.WINDUP, Phase.PITCH_FLIGHT]:
		_charge_bunt(dt)
	var live := phase == Phase.IN_PLAY and holder == null and ball.state == Ball.State.LIVE
	for f in fielders:
		if f.busy() and phase != Phase.IN_PLAY:
			# the play ended mid-dive or mid-jump: finish it
			f.tick_move(dt)
			f.position = stage.clamp_in_play(f.position)
			f.position.y = stage.stand_height(f.position.x, f.position.z) + f.air
		var r := f.catch_radius(CATCH_RADIUS, ball.vel.length())
		if f.character.pull_catch_range > 0.0:
			r = maxf(r, f.character.pull_catch_range)
		var may := live and f.no_catch_time <= 0.0
		# the pitcher shows the ball in his bare hand until he comes set
		f.anim.on_mound = f == pitcher() and phase == Phase.PRE_PITCH and not pitch_charging
		f.anim.tick(dt, ball if may else null, f == holder, may, r, f.catch_height(CATCH_HEIGHT))


## The batter is showing bunt: once the pitcher commits, the third baseman
## charges in toward the plate (and stays there if the bat is pulled back,
## until the next pitch). The first baseman stays home to cover the bag.
func _charge_bunt(dt: float) -> void:
	var f: Fielder = fielder_by_pos["3B"]
	var spot := f.home_spot
	spot.y = 0.0
	var p := spot.normalized() * minf(spot.length(), stage.base_dist * BUNT_CHARGE_TO)
	p.y = stage.stand_height(p.x, p.z)
	f.move_to(p, dt)


func _update_visuals() -> void:
	if phase in [Phase.PRE_PITCH, Phase.WINDUP]:
		_drive_batter_anim()
	if holder and ball.state == Ball.State.HELD:
		ball.position = holder.hand_pos()
	cursor_ring.position = Vector3(cursor.x, cursor.y, 0.02)
	var holding := charging
	var reach := swing_reach() if phase != Phase.INTRO else SWING_REACH
	_shape_reticle(reach)
	# no circle on a bunt; the first tick of a pitch waits to see if B is still held
	cursor_ring.visible = _reticle_on and not bunting and not _batter_takes_pitch() and not (phase == Phase.PRE_PITCH and phase_time <= 0.0)
	_update_swing_charge_ring(holding and phase in [Phase.PRE_PITCH, Phase.WINDUP, Phase.PITCH_FLIGHT], reach)
	aim_ring.position = Vector3(aim.x, aim.y, 0.0)
	if phase == Phase.IN_PLAY:
		camera.follow_point = ball.position
		control_ring.visible = controlled != null
		if controlled:
			control_ring.global_position = Vector3(controlled.position.x, 0.05, controlled.position.z)
		for f in fielders:
			if f.has_ball and f != controlled:
				f.face_point(Vector3.ZERO)
	if batter_fig and batter_anim == null and phase in [Phase.PRE_PITCH, Phase.WINDUP]:
		# no bunt pose on this body: turn the whole figure instead
		var side := 1.0 if batter_char().bats_left else -1.0
		if bunting:
			batter_fig.face(Vector3(-side * 0.6, 0, -1.0))
		else:
			batter_fig.face(Vector3(-side, 0, 0))


func _update_scoreboard() -> void:
	stage.set_scoreboard("%s %d   %s %d" % [teams[0].short_name, state.score[0], teams[1].short_name, state.score[1]])


func _update_hud() -> void:
	var occ := [state.bases[0] >= 0, state.bases[1] >= 0, state.bases[2] >= 0]
	if phase == Phase.IN_PLAY:
		occ = [false, false, false]
		for r in runners:
			if r.live() and r.base_from >= 1 and r.base_from <= 3:
				occ[r.base_from - 1] = true
	hud.set_board(state.score, state.stars, state.inning, state.top, state.balls, state.strikes, state.outs, occ)
	var show_cards := phase in [Phase.PRE_PITCH, Phase.WINDUP, Phase.PITCH_FLIGHT] and fielders.size() > 0
	if show_cards:
		hud.set_players(true, batter_char(), teams[bat_team()].primary.lightened(0.4),
			pitcher().character, teams[fld_team()].primary.lightened(0.4), state.pitch_count[fld_team()])
	else:
		hud.set_players(false)
	for p in 2:
		var batting := p == bat_team()
		var role := ""
		match phase:
			Phase.PRE_PITCH, Phase.WINDUP, Phase.PITCH_FLIGHT:
				role = "batting" if batting else "pitching"
			Phase.IN_PLAY:
				role = "running" if batting else "fielding"
				if not batting and controlled and controlled.dive_move is TongueMove:
					role = "fielding_tongue"
		hud.set_controls(p, role, not (inputs[p] is BotInput))
