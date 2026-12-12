class_name PlayerInput
extends InputSource
## Local player: the Nth connected controller, plus a keyboard fallback.
## Player 1 keyboard: WASD stick, J=A, K=B, U=X, I=Y, O=RB, Enter=Start.
## Player 2 keyboard: arrows, Num1=A, Num2=B, Num4=X, Num5=Y, Num6=RB, NumEnter=Start.

const DEADZONE := 0.22

var player_index := 0


func _init(index: int) -> void:
	player_index = index


func joypad_id() -> int:
	var pads := Input.get_connected_joypads()
	if player_index < pads.size():
		return pads[player_index]
	return -1


func describe() -> String:
	var id := joypad_id()
	if id >= 0:
		return Input.get_joy_name(id)
	return "Keyboard"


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
	var kb := _keyboard(held)
	held = kb[0]
	if kb[1] != Vector2.ZERO:
		stick = kb[1]
	f.stick = stick
	return finish(f, held)


func _keyboard(held: int) -> Array:
	var s := Vector2.ZERO
	var keys: Array
	if player_index == 0:
		keys = [KEY_A, KEY_D, KEY_W, KEY_S, KEY_J, KEY_K, KEY_U, KEY_I, KEY_O, KEY_ENTER, KEY_Q]
	else:
		keys = [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_KP_1, KEY_KP_2, KEY_KP_4, KEY_KP_5, KEY_KP_6, KEY_KP_ENTER, KEY_KP_3]
	if Input.is_physical_key_pressed(keys[0]): s.x -= 1.0
	if Input.is_physical_key_pressed(keys[1]): s.x += 1.0
	if Input.is_physical_key_pressed(keys[2]): s.y += 1.0
	if Input.is_physical_key_pressed(keys[3]): s.y -= 1.0
	var bits := [InputFrame.A, InputFrame.B, InputFrame.X, InputFrame.Y, InputFrame.RB, InputFrame.START, InputFrame.LB]
	for i in bits.size():
		if Input.is_physical_key_pressed(keys[4 + i]):
			held |= bits[i]
	return [held, s.limit_length(1.0)]
