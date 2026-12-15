class_name ModelDB
extends RefCounted
## Where each body model lives and its rulebook strike zone (measured by the
## art pipeline in the batting stance: midpoint of shoulders and belt down to
## the hollow under the kneecap). See assets/models/strike_zones.json.

const ZONES_FILE := "res://assets/models/strike_zones.json"
const PLATE_WIDTH := 0.432   # 17 inches
const GAME_PLATE_WIDTH := 0.6   # the plate as modelled on the field, scaled up like the ball
const RULE_BALL_RADIUS := 0.037

static var _zones := {}


static func scene_path(model_id: String) -> String:
	if model_id == "" or model_id == "player":
		return "res://assets/models/player.glb"
	return "res://assets/models/characters/%s.glb" % model_id


## The bat named in the character file (characters/<bat_id>.glb), else the
## model's own bat (characters/<model_id>_bat.glb) if the art has one,
## otherwise the standard bat. Same origin and axis, so it goes on bat_socket.
static func bat_scene_path(model_id: String, bat_id := "") -> String:
	if bat_id != "":
		var named := "res://assets/models/characters/%s.glb" % bat_id
		if ResourceLoader.exists(named):
			return named
		push_warning("No bat model %s" % named)
	if model_id != "" and model_id != "player":
		var own := "res://assets/models/characters/%s_bat.glb" % model_id
		if ResourceLoader.exists(own):
			return own
	return "res://assets/models/bat.glb"


## The model's own glove (characters/<model_id>_glove.glb) if the art has one,
## otherwise the standard glove. Same origin and axis, so it goes on glove_socket.
static func glove_scene_path(model_id: String) -> String:
	if model_id != "" and model_id != "player":
		var own := "res://assets/models/characters/%s_glove.glb" % model_id
		if ResourceLoader.exists(own):
			return own
	return "res://assets/models/glove.glb"


## How far past the right wrist a held ball sits (and throws leave from):
## a palm for everyone, the mouth of Grok's launcher for him.
const HOLD_REACH := {"grok": 0.21}


static func hold_reach(model_id: String) -> float:
	return HOLD_REACH.get(model_id, 0.07)


## Bodies that are see-through spirits: they flicker and animate a little
## choppily, like an old newsreel (see Spectral).
const SPECTRAL := ["ghost"]


static func is_spectral(model_id: String) -> bool:
	return model_id in SPECTRAL


## Returns Vector2(bottom, top) in metres above the batter's feet.
static func strike_zone(model_id: String, model_scale: float) -> Vector2:
	if _zones.is_empty():
		var f := FileAccess.open(ZONES_FILE, FileAccess.READ)
		if f:
			var data = JSON.parse_string(f.get_as_text())
			if data is Dictionary:
				_zones = data.get("batters", {})
	var key := model_id if model_id != "" else "player"
	var z: Dictionary = _zones.get(key, _zones.get("player", {"bottom": 0.28, "top": 0.78}))
	return Vector2(float(z.bottom), float(z.top)) * model_scale
