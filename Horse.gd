extends Node2D
## Rideable horse (Kuro). Physics-driven gait system shared with Player.gd.

const HorseRig := preload("res://scripts/player/HorseRig.gd")

enum Gait { IDLE, WALK, TROT, GALLOP }

var rig: Node2D
var facing: float = 1.0
var speed: float = 0.0
var gait: int = Gait.IDLE
var is_mounted: bool = false
var rider: Node2D = null
var max_speed_walk: float = 120.0
var max_speed_trot: float = 240.0
var max_speed_gallop: float = 470.0
var distance_travelled: float = 0.0
var _hoof_timer: float = 0.0
var _whinny_cd: float = 0.0
var bounds := Vector2(140.0, 5060.0)
var rear_t: float = 0.0
signal noise(name: String)


func _ready() -> void:
	rig = HorseRig.new()
	add_child(rig)
	rig.set_gait(HorseRig.Gait.IDLE, 0.0)
	add_to_group("horse")


func set_facing(dir: float) -> void:
	if absf(dir) > 0.01:
		facing = signf(dir)
		if rig != null:
			rig.facing = facing


func mount(by: Node2D) -> void:
	is_mounted = true
	rider = by
	noise.emit("horse_whinny")


func dismount() -> void:
	is_mounted = false
	rider = null
	speed = 0.0
	gait = Gait.IDLE


func rear() -> void:
	rear_t = 0.42
	noise.emit("horse_whinny")


## Called by Player every physics frame. move_x in [-1,1], gallop = held run.
func tick(delta: float, move_x: float, gallop: bool, turn: float = 0.0) -> void:
	if _whinny_cd > 0.0:
		_whinny_cd -= delta
	if rear_t > 0.0:
		rear_t -= delta

	var target_speed := 0.0
	if absf(move_x) > 0.12:
		if signf(move_x) != facing and absf(turn) > 0.0:
			# player steers by holding opposite direction while turning
			if absf(turn) > 0.35:
				set_facing(signf(move_x))
		elif absf(turn) > 0.0:
			set_facing(signf(move_x))
		else:
			if facing == 0.0:
				facing = signf(move_x)
			if signf(move_x) != facing and speed > 280.0:
				speed = maxf(0.0, speed - 900.0 * delta)
				set_facing(signf(move_x))
		var throttle := absf(move_x)
		target_speed = max_speed_trot * throttle
		if gallop:
			target_speed = max_speed_gallop * throttle
		# uphill/backward consistency: allow reversing direction smoothly
		speed = move_toward(speed, target_speed, (720.0 if gallop else 460.0) * delta)
	else:
		speed = move_toward(speed, 0.0, 640.0 * delta)

	# world movement
	var step := facing * speed * delta
	position.x = clampf(position.x + step, bounds.x, bounds.y)
	distance_travelled += absf(step)

	# gait selection
	var g := Gait.IDLE
	if speed > 320.0:
		g = Gait.GALLOP
	elif speed > 24.0:
		g = Gait.TROT if speed > 105.0 else Gait.WALK
	if g != gait:
		gait = g
	if rig != null:
		rig.set_gait(int(gait), speed)

	# hoof sounds
	_hoof_timer -= delta
	if speed > 30.0 and _hoof_timer <= 0.0:
		match gait:
			Gait.WALK: _hoof_timer = 0.56
			Gait.TROT: _hoof_timer = 0.40
			Gait.GALLOP: _hoof_timer = 0.34
		noise.emit("horse_gallop" if gait == Gait.GALLOP else ("horse_trot" if gait == Gait.TROT else "step_3"))


func get_gait_name() -> String:
	match gait:
		Gait.WALK: return "walk"
		Gait.TROT: return "trot"
		Gait.GALLOP: return "gallop"
	return "idle"
