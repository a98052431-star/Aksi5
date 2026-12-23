extends Camera2D
## Cinematic side-view camera: smooth follow, look-ahead, zoom, trauma shake,
## and clamped bounds so the painted composition is never broken.

var target: Node2D = null
var base_zoom: float = 1.0
var zoom_goal: float = 1.0
var look_ahead: float = 0.0
var shake_trauma: float = 0.0
var shake_time: float = 0.0
var world_bounds := Vector2(0.0, 5200.0)
var focus_y: float = -190.0
var _pos: Vector2 = Vector2(640, -190)
var _time: float = 0.0
var ride_lock: bool = false
var _ride_zoom: float = 1.0
var _intro_tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	position_smoothing_enabled = false
	limit_left = 0
	limit_right = int(world_bounds.y)
	limit_top = -100000
	limit_bottom = 100000
	make_current()
	zoom = Vector2(base_zoom, base_zoom)


func snap_to_target() -> void:
	if target != null and is_instance_valid(target):
		_pos = Vector2(target.position.x, target.position.y + focus_y)
		global_position = _pos


func add_trauma(amount: float) -> void:
	shake_trauma = minf(1.0, shake_trauma + amount)


func set_ride_mode(on: bool, target_zoom: float = 0.88) -> void:
	ride_lock = on
	_ride_zoom = target_zoom if on else 1.0


func _process(delta: float) -> void:
	_time += delta
	if target == null or not is_instance_valid(target):
		return
	var tx: float = target.position.x + look_ahead
	var ty: float = target.position.y + focus_y
	# smooth critically-damped follow
	var k := 1.0 - exp(-delta * 5.2)
	_pos.x = lerpf(_pos.x, tx, k)
	_pos.y = lerpf(_pos.y, ty, k)
	_pos.y = lerpf(_pos.y, focus_y, 1.0 - exp(-delta * 2.0))

	# camera shake (trauma^2)
	var offset := Vector2.ZERO
	if shake_time > 0.0:
		shake_time -= delta
		shake_trauma = maxf(0.0, shake_trauma - delta * 1.6)
	var sh := shake_trauma * shake_trauma
	if sh > 0.0001:
		var t := _time * 38.0
		offset = Vector2(sin(t * 1.7), cos(t * 2.3)) * 18.0 * sh
	global_position = _pos + offset

	# zoom blending
	zoom_goal = _ride_zoom * zoom_multiplier
	var z := lerpf(zoom.x, zoom_goal, 1.0 - exp(-delta * 4.0))
	zoom = Vector2(z, z)


var zoom_multiplier: float = 1.0
