extends CanvasLayer
## Shared screen dressing: drifting red leaves + warm paper dust for menus.

var _leaves: Array = []
var _layer: Control
var _t: float = 0.0
var _count: int = 16


func _ready() -> void:
	layer = 3
	_layer = Control.new()
	_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_layer)
	var leaf_tex: Texture2D = load("res://assets/ui/leaf_red.png")
	var petal_tex: Texture2D = load("res://assets/ui/petal.png")
	_count = int(round(18.0 * Game.particle_budget()))
	for i in range(_count):
		var s := Sprite2D.new()
		s.texture = leaf_tex if i % 3 != 0 else petal_tex
		s.position = Vector2(randf_range(0, 1280), randf_range(0, 720))
		s.rotation = randf() * TAU
		var sc := randf_range(0.35, 0.9)
		s.scale = Vector2(sc, sc) * (1.0 if i % 3 != 0 else 0.75)
		s.modulate = Color(1, 1, 1, randf_range(0.45, 0.85))
		_layer.add_child(s)
		_leaves.append({"s": s, "vx": randf_range(-58.0, -20.0), "vy": randf_range(18.0, 46.0), "rot": randf_range(-1.1, 1.1), "ph": randf() * TAU, "sw": randf_range(0.6, 1.5)})


func _process(delta: float) -> void:
	_t += delta
	var vp: Vector2 = get_viewport().get_visible_rect().size
	if vp.x < 8.0:
		return
	for it in _leaves:
		var s: Sprite2D = it["s"]
		s.position.x += float(it["vx"]) * delta
		s.position.y += float(it["vy"]) * delta
		s.position.x += sin(_t * float(it["sw"]) + float(it["ph"])) * 22.0 * delta
		s.rotation += float(it["rot"]) * delta
		if s.position.y > vp.y + 20.0:
			s.position.y = -20.0
			s.position.x = randf_range(0, vp.x * 1.1)
		if s.position.x < -30.0:
			s.position.x = vp.x + 20.0
			s.position.y = randf_range(-20.0, vp.y * 0.6)
