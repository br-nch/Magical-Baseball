class_name Sfx
extends RefCounted
## Every sound in the game goes through here.
##
## A sound is a file: assets/sounds/<name>.wav, or several takes of it,
## <name>_1.wav, <name>_2.wav and so on, picked at random without playing the
## same one twice running. Names can have a folder in them (powers/honk). Long
## ones can be .ogg instead, which is a tenth of the size. The files are made by the scripts in tools/sounds/.
##
## In a match, call MatchController.sound() or sound_loop(): they keep quiet in
## the game behind the menu and stop when the match goes away. Menus call ui().
##
## Buses (default_bus_layout.tres): SFX, Voice (umpire calls and other
## speech), Crowd and UI, all into Master, which has a limiter so a pile-up of
## sounds can't distort.

const DIR := "res://assets/sounds/"
const SFX := &"SFX"
const VOICE := &"Voice"
const CROWD := &"Crowd"
const UI := &"UI"
const FULL_VOLUME := 10   # the top of the volume settings

static var last_played: StringName   # for tests

static var _takes := {}      # name -> Array[AudioStream]
static var _last_take := {}  # name -> index


## Play a sound once as a child of `parent`: it pauses and dies with it.
## `at` places it in the world (global position); leave it out for a sound
## that should be equally clear from every camera.
static func play(parent: Node, name: StringName, volume_db := 0.0, pitch := 1.0, bus := SFX, at := Vector3.INF) -> Node:
	var s := stream(name)
	if s == null:
		return null
	last_played = name
	var p: Node
	if at.is_finite():
		var p3 := AudioStreamPlayer3D.new()
		# the cameras sit far back: fade gently, or the outfield is silent
		p3.unit_size = 25.0
		p3.panning_strength = 0.6
		p3.attenuation_filter_cutoff_hz = 20500.0
		p3.top_level = true
		p3.position = at
		p = p3
	else:
		p = AudioStreamPlayer.new()
	p.stream = s
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.bus = bus
	if bus == UI:
		p.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
	return p


## A menu sound. Keeps playing while the game is paused and after the menu
## that made it closes.
static func ui(name: StringName, volume_db := 0.0, pitch := 1.0) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	play(tree.root, name, volume_db, pitch, UI)


## Start a sound that repeats until its player is freed. Change volume_db on
## the player this returns to fade it.
static func loop(parent: Node, name: StringName, volume_db := 0.0, bus := SFX) -> AudioStreamPlayer:
	var s := stream(name)
	if s == null:
		return null
	s = s.duplicate()
	if s is AudioStreamWAV:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = roundi(s.get_length() * s.mix_rate)
	elif s is AudioStreamOggVorbis:
		s.loop = true
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.volume_db = volume_db
	p.bus = bus
	parent.add_child(p)
	p.play()
	return p


## One take of a sound, or null (with a warning) if there is no such file.
static func stream(name: StringName) -> AudioStream:
	if not _takes.has(name):
		var found: Array[AudioStream] = []
		var file := _file(name)
		if file != "":
			found.append(load(file))
		var n := 1
		while _file("%s_%d" % [name, n]) != "":
			found.append(load(_file("%s_%d" % [name, n])))
			n += 1
		if found.is_empty():
			push_warning("no sound called %s" % name)
		_takes[name] = found
	var takes: Array[AudioStream] = _takes[name]
	if takes.is_empty():
		return null
	var i := randi() % takes.size()
	if takes.size() > 1 and i == int(_last_take.get(name, -1)):
		i = (i + 1) % takes.size()
	_last_take[name] = i
	return takes[i]


static func _file(name: String) -> String:
	for ext: String in [".wav", ".ogg"]:
		if ResourceLoader.exists(DIR + name + ext):
			return DIR + name + ext
	return ""


## The volume settings (0 to FULL_VOLUME): "sound" is everything, "crowd" is
## the crowd on top of that.
static func apply_volumes(settings: Dictionary) -> void:
	_set_volume(&"Master", int(settings.sound))
	_set_volume(CROWD, int(settings.crowd))


static func _set_volume(bus: StringName, v: int) -> void:
	var i := AudioServer.get_bus_index(bus)
	# squared, so each step sounds about as big as the last
	AudioServer.set_bus_volume_linear(i, pow(float(v) / FULL_VOLUME, 2.0))
	AudioServer.set_bus_mute(i, v <= 0)
