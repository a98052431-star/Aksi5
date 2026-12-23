extends CanvasLayer
## 2.5D painted backdrop: seven parallax planes built from original sumi-e layers.
## Runs in a CanvasLayer so the painting always fills the screen, while the
## gameplay plane (ground, hero, horse, spirits) lives in camera world-space.

const ENV := "res://assets/environments/"
const TEX_W := 1280.0

## p = parallax factor: 0 = pinned to screen (sky), 1 = world-locked.
const LAYERS := [
	{"tex": "sky.png", "p": 0.0, "y": -0.06, "h": 1.12, "alpha": 1.0, "drift": 0.0, "vignette": 0.0},
	{"tex": "snow_ridge.png", "p": 0.06, "y": 0.08, "h": 0.50, "alpha": 0.50, "drift": 0.3, "vignette": 0.0},
	{"tex": "mountains_far.png", "p": 0.10, "y": 0.19, "h": 0.52, "alpha": 0.85, "drift": 0.0, "vignette": 0.0},
	{"tex": "mist_wide.png", "p": 0.14, "y": 0.30, "h": 0.42, "alpha": 0.85, "drift": 2.4, "vignette": 0.0},
	{"tex": "mountains_mid.png", "p": 0.20, "y": 0.24, "h": 0.52, "alpha": 0.95, "drift": 0.0, "vignette": 0.0},
	{"tex": "ridge_pagoda.png", "p": 0.27, "y": 0.205, "h": 0.55, "alpha": 1.0, "drift": 0.0, "vignette": 0.0},
	{"tex": "bamboo.png", "p": 0.42, "y": 0.215, "h": 0.70, "alpha": 0.92, "drift": 0.0, "vignette": 0.0},
	{"tex": "village.png", "p": 0.58, "y": 0.395, "h": 0.60, "alpha": 1.0, "drift": 0.0, "vignette": 0.0},
	{"tex": "mountains_near.png", "p": 0.70, "y": 0.40, "h": 0.44, "alpha": 0.94, "drift": 0.0, "vignette": 0.0},
	{"tex": "mist_low.png", "p": 0.74, "y": 0.60, "h": 0.34, "alpha": 0.80, "drift": -1.8, "vignette": 0.0},
]

var camera_x: float = 0.0
var speed_ratio: float = 0.0
var _rects: Array = []
var _time: float = 0.0
var _haze: ColorRect
var _speed_boost: float = 0.0
var _fg: CanvasLayer
var _fg_rect: TextureRect
var _leaves: Array = []
var _leaf_layer: Control


func _ready() -> void:
	layer = -8
	_build()
	_build_foreground()


func _build() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# painted red sun disc + halo behind everything
	var sun := Control.new()
	sun.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sun.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sun.draw.connect(_draw_sun.bind(sun))
	add_child(sun)
	sun.name = "Sun"

	for def in LAYERS:
		var r := TextureRect.new()
		var tex: Texture2D = load(ENV + str(def["tex"]))
		r.texture = tex
		r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		r.stretch_mode = TextureRect.STRETCH_TILE
		r.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.modulate.a = float(def["alpha"])
		r.name = str(def["tex"]).get_basename()
		add_child(r)
		_rects.append({"node": r, "def": def, "tex": tex})

	# soft dark gradient bottom + vignette
	_haze = ColorRect.new()
	_haze.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_haze.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var grad := Gradient.new()
	grad.set_color(0, Color(0.03, 0.03, 0.035, 0.0))
	grad.set_color(1, Color(0.03, 0.03, 0.035, 0.0))
	grad.add_point(0.55, Color(0.03, 0.03, 0.035, 0.06))
	grad.add_point(1.0, Color(0.03, 0.03, 0.035, 0.62))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 8
	gt.height = 256
	var tr := TextureRect.new()
	tr.texture = gt
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.name = "BottomHaze"
	_haze.add_child(tr)
	add_child(_haze)
	_haze.name = "Haze"

	var vig := TextureRect.new()
	vig.texture = load("res://assets/ui/vignette.png")
	vig.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vig.stretch_mode = TextureRect.STRETCH_SCALE
	vig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vig.modulate.a = 0.85
	vig.name = "Vignette"
	add_child(vig)
	_haze.queue_free()  # replaced by the gradient overlay above (kept simple)
	_haze = null


func _draw_sun(c: Control) -> void:
	var vp := c.size
	if vp.x < 8.0:
		return
	var cx := vp.x * 0.235
	var cy := vp.y * 0.205
	var rad := vp.y * 0.118
	# outer pale halo rings
	for i in range(9, 0, -1):
		var a := 0.035 * (10 - i) / 10.0 + 0.02
		c.draw_circle(Vector2(cx, cy), rad * (1.0 + i * 0.16), Color(0.93, 0.36, 0.28, a * 0.6))
	# glowing disc
	c.draw_circle(Vector2(cx, cy), rad * 1.045, Color(0.98, 0.86, 0.74, 0.35))
	c.draw_circle(Vector2(cx, cy), rad, Color(0.71, 0.075, 0.125, 0.95))
	c.draw_circle(Vector2(cx - rad * 0.10, cy - rad * 0.12), rad * 0.74, Color(0.76, 0.10, 0.15, 0.75))
	# ink edge ring
	c.draw_arc(Vector2(cx, cy), rad, 0.0, TAU, 72, Color(0.42, 0.05, 0.085, 0.55), maxf(1.5, rad * 0.035), true)


func _build_foreground() -> void:
	_fg = CanvasLayer.new()
	_fg.layer = 2
	add_child(_fg)

	# drifting red maple leaves & petals between gameplay and backdrop
	_leaf_layer = Control.new()
	_leaf_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_leaf_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fg.add_child(_leaf_layer)
	var leaf_tex: Texture2D = load("res://assets/ui/leaf_red.png")
	var petal_tex: Texture2D = load("res://assets/ui/petal.png")
	var count := int(round(20.0 * Game.particle_budget()))
	for i in range(count):
		var s := Sprite2D.new()
		s.texture = leaf_tex if i % 4 != 0 else petal_tex
		s.position = Vector2(randf_range(0, 1280), randf_range(0, 720))
		s.rotation = randf() * TAU
		var sc := randf_range(0.35, 0.95) * (1.0 if i % 4 != 0 else 0.8)
		s.scale = Vector2(sc, sc) * (1.0 if i % 4 != 0 else 0.7)
		s.modulate = Color(1, 1, 1, randf_range(0.55, 0.95))
		_leaf_layer.add_child(s)
		_leaves.append({
			"s": s, "vx": randf_range(-70.0, -22.0), "vy": randf_range(24.0, 62.0),
			"rot": randf_range(-1.3, 1.3), "sway": randf_range(0.6, 1.8), "ph": randf() * TAU,
		})

	_fg_rect = TextureRect.new()
	_fg_rect.texture = load(ENV + "fg_branches.png")
	_fg_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_fg_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_fg_rect.texture_repeat = CanvasItem.TEXTURE_REPEAT_DISABLED
	_fg_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fg_rect.modulate.a = 0.96
	_fg.add_child(_fg_rect)


## Called by Gameplay with the camera's horizontal position and current speed.
func update_camera(cam_x: float, delta: float, speed: float = 0.0) -> void:
	_time += delta
	camera_x = cam_x
	speed_ratio = clampf(speed / 470.0, 0.0, 1.0)
	_layout()
	_update_leaves(delta, speed)


func _layout() -> void:
	var vp := get_viewport().get_visible_rect().size
	if vp.x < 8.0:
		return
	for item in _rects:
		var def: Dictionary = item["def"]
		var r: TextureRect = item["node"]
		if r.texture == null:
			continue
		var tex_h: float = float(r.texture.get_height())
		var tex_w: float = float(r.texture.get_width())
		var h: float = vp.y * float(def["h"]) * (tex_h / maxf(tex_h, 1.0))
		var w: float = h * (tex_w / tex_h)
		# vertical anchoring (y is fraction of viewport, 0 = top)
		var y: float = vp.y * float(def["y"])
		# horizontal parallax shift
		var p: float = float(def["p"])
		var drift: float = float(def["drift"]) * _time
		var off: float = -(camera_x * p * 1.35 + drift * (0.35 + p)) * (vp.y / 720.0)
		off = fposmod(off, w)
		r.position = Vector2(off - w, y)
		r.size = Vector2(vp.x + w * 2.0 + 4.0, h)
		r.modulate.a = float(def["alpha"])
	# foreground branches: closer than world, sways in the wind
	if _fg_rect != null:
		var fh: float = vp.y * 0.66
		var fw: float = fh * (1280.0 / 507.0)
		var foff: float = fposmod(-(camera_x * 1.32 * 1.35) * (vp.y / 720.0), fw)
		_fg_rect.position = Vector2(foff - fw, -vp.y * 0.02)
		_fg_rect.size = Vector2(vp.x + fw * 2.0 + 4.0, fh)
		_fg_rect.modulate.a = 0.92


func _update_leaves(delta: float, speed: float) -> void:
	var vp := get_viewport().get_visible_rect().size
	var wind := -34.0 * (1.0 + _speed_boost)
	for item in _leaves:
		var s: Sprite2D = item["s"]
		var vx: float = float(item["vx"]) + wind - (1.0 if s.texture else 0.0)
		s.position.x += (vx - speed * 0.16) * delta * 0.9
		s.position.y += float(item["vy"]) * delta * 0.85
		s.position.x += sin(_time * float(item["sway"]) * 1.6 + float(item["ph"])) * 26.0 * delta
		s.rotation += float(item["rot"]) * delta
		if s.position.y > vp.y + 30.0:
			s.position.y = -30.0
			s.position.x = randf_range(0.0, vp.x + 120.0)
		if s.position.x < -40.0:
			s.position.x = vp.x + randf_range(10.0, 130.0)
			s.position.y = randf_range(-40.0, vp.y * 0.7)
		if s.position.x > vp.x + 160.0:
			s.position.x = -30.0
	_leaves_fade = fposmod(_leaves_fade + delta * 0.02, TAU)


var _leaves_fade: float = 0.0


func set_speed_boost(v: float) -> void:
	_speed_boost = clampf(v, 0.0, 1.0)


func _process(delta: float) -> void:
	# gentle idle drift so the painting is alive even when the player stands still
	_time += delta * 0.0
	var sun := get_node_or_null("Sun")
	if sun != null:
		sun.queue_redraw()
