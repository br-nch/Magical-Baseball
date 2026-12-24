class_name PlayerInput
extends InputSource
## Local player: a controller of their own, plus a keyboard fallback.
## Player 1 keyboard: WASD stick, J=A, K=B, U=X, I=Y, O=RB, Enter=Start,
## E=LT, Space=RT.
## Player 2 keyboard: arrows, Num1=A, Num2=B, Num4=X, Num5=Y, Num6=RB, NumEnter=Start,
## Num7=LT, Num0=RT.

const DEADZONE := 0.22
const TRIGGER_ON := 0.4   # how far a trigger is pulled before it counts as pressed

## Which controller each player holds (device id, -1 = none). A controller
## stays with its player: when one drops out, nobody else's changes hands.
static var seats: Array[int] = [-1, -1]

var player_index := 0
var _ignored := 0   # buttons that don't count until they're let go

func _init(index: int) -> void:
	player_index = index


func joypad_id() -> int:
	return seats[player_index]


## Deal the connected controllers out afresh, in order.
static func reseat(pads: Array[int] = Input.get_connected_joypads()) -> void:
	seats = [-1, -1]
	fill_seats(pads)


## Give players without a controller a connected one nobody is using.
static func fill_seats(pads: Array[int] = Input.get_connected_joypads()) -> void:
	for i in seats.size():
		if seats[i] != -1:
			continue
		for id in pads:
			if not id in seats:
				seats[i] = id
				break


## Returns the player who was holding that controller, or -1.
static func pad_lost(id: int) -> int:
	var who := seats.find(id)
	if who >= 0:
		seats[who] = -1
	return who


## After a pause: buttons pressed since the last poll (the ones that worked
## the pause menu) don't count until they are let go.
func ignore_new_presses() -> void:
	var before := _prev
	_ignored = 0
	_ignored = poll(null).held & ~before
	_prev = before


func describe() -> String:
	var id := joypad_id()
	if id >= 0:
		return Input.get_joy_name(id)
	return "Keyboard"


func nudge() -> void:
	if joypad_id() >= 0:
		Input.start_joy_vibration(joypad_id(), 0.4, 0.0, 0.15)


func poll(_match) -> InputFrame:
	var f := InputFrame.new()
	var held := 0
	var stick := Vector2.ZERO
	var dev := joypad_id()
	if dev >= 0:
		stick = Vector2(Input.get_joy_axis(dev, JOY_AXIS_LEFT_X), -Input.get_joy_axis(dev, JOY_AXIS_LEFT_Y))
		if stick.length() < DEADZONE:
			stick = Vector2.ZERO
		if Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_LEFT): stick.x = -1.0
		if Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_RIGHT): stick.x = 1.0
		if Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_UP): stick.y = 1.0
		if Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_DOWN): stick.y = -1.0
		if Input.is_joy_button_pressed(dev, JOY_BUTTON_A): held |= InputFrame.A
		if Input.is_joy_button_pressed(dev, JOY_BUTTON_B): held |= InputFrame.B
		if Input.is_joy_button_pressed(dev, JOY_BUTTON_X): held |= InputFrame.X
		if Input.is_joy_button_pressed(dev, JOY_BUTTON_Y): held |= InputFrame.Y
		if Input.is_joy_button_pressed(dev, JOY_BUTTON_RIGHT_SHOULDER): held |= InputFrame.RB
		if Input.is_joy_button_pressed(dev, JOY_BUTTON_START): held |= InputFrame.START
		if Input.is_joy_button_pressed(dev, JOY_BUTTON_LEFT_SHOULDER): held |= InputFrame.LB
		if Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_LEFT) > TRIGGER_ON: held |= InputFrame.LT
		if Input.get_joy_axis(dev, JOY_AXIS_TRIGGER_RIGHT) > TRIGGER_ON: held |= InputFrame.RT
	var kb := _keyboard(held)
	held = kb[0]
	if kb[1] != Vector2.ZERO:
		stick = kb[1]
	f.stick = stick
	_ignored &= held
	return finish(f, held & ~_ignored)


func _keyboard(held: int) -> Array:
	var s := Vector2.ZERO
	var keys: Array
	if player_index == 0:
		keys = [KEY_A, KEY_D, KEY_W, KEY_S, KEY_J, KEY_K, KEY_U, KEY_I, KEY_O, KEY_ENTER, KEY_Q, KEY_E, KEY_SPACE]
	else:
		keys = [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_KP_1, KEY_KP_2, KEY_KP_4, KEY_KP_5, KEY_KP_6, KEY_KP_ENTER, KEY_KP_3, KEY_KP_7, KEY_KP_0]
	if Input.is_physical_key_pressed(keys[0]): s.x -= 1.0
	if Input.is_physical_key_pressed(keys[1]): s.x += 1.0
	if Input.is_physical_key_pressed(keys[2]): s.y += 1.0
	if Input.is_physical_key_pressed(keys[3]): s.y -= 1.0
	var bits := [InputFrame.A, InputFrame.B, InputFrame.X, InputFrame.Y, InputFrame.RB, InputFrame.START, InputFrame.LB, InputFrame.LT, InputFrame.RT]
	for i in bits.size():
		if Input.is_physical_key_pressed(keys[4 + i]):
			held |= bits[i]
	return [held, s.limit_length(1.0)]
