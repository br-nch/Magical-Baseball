class_name CharacterData
extends Resource
## One draftable player. Stats are multipliers around 1.0. Abilities are
## referenced by id and looked up in AbilityDB, so each wacky character later
## is mostly data plus a small ability script.

@export var display_name := "Player"
@export var number := 0
@export_group("Batting")
@export var power := 1.0          # exit speed
@export var contact := 1.0        # timing window and reach
@export var bats_left := false
@export var star_swing_id: StringName = &"moonshot"
@export_group("Pitching")
@export var pitch_speed := 1.0    # shorter flight time
@export var pitch_control := 1.0  # how much you can curve it
@export var special_pitch_id: StringName = &"wobbler"
@export_group("Fielding and running")
@export var speed := 1.0
@export var arm := 1.0
@export var fielding := 1.0       # catch radius
@export_group("Power")
@export var power_id: StringName = &""   # one-button active or passive power
@export_group("Look")
@export var skin_color := Color(0.93, 0.76, 0.6)
@export var model_scale := 1.0
