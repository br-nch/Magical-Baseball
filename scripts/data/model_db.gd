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


## The tray a body carries the ball on in the field (characters/
## <model_id>_platter.glb, on platter_socket), or "" for everyone without one.
static func platter_scene_path(model_id: String) -> String:
	var path := "res://assets/models/characters/%s_platter.glb" % model_id
	return path if model_id != "" and ResourceLoader.exists(path) else ""


## Bodies that bat with a part of themselves (Blobber's pseudopod): the club's
## length in metres along bat_socket's +Y. They hold no bat model.
const BODY_BATS := {"blobber": 0.72}


static func body_bat_length(model_id: String) -> float:
	return BODY_BATS.get(model_id, 0.0)


## Launcher forearms (Grok): one rigid barrel from elbow to muzzle, so a held
## ball sits this many metres past the right wrist along the forearm, in the
## muzzle's mouth (and throws and pitches leave from there). Everyone else
## holds the ball in the palm (PlayerFigure.hold_world).
const LAUNCHER_REACH := {"grok": 0.21}


static func launcher_reach(model_id: String) -> float:
	return LAUNCHER_REACH.get(model_id, 0.0)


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
