extends Node2D
## Procedural painted hero rig. Draws an original, multi-part silhouette with
## pose-driven animation so every direction and action (idle / walk / run / jump /
## dodge / slash / hurt / ride) is animated without a rigid sprite-sheet dependency.
## A custom _draw keeps the character crisp at any Android resolution.

enum Pose { IDLE, WALK, RUN, JUMP, DODGE, SLASH, HURT, RIDE }

var pose: int = Pose.IDLE
var facing: float = 1.0            # +1 right, -1 left
var anim_time: float = 0.0
var move_speed: float = 0.0        # px/s, drives stride amplitude
var attack_dir_y: float = 0.0      # -1 high, 0 mid, +1 low
var air_time: float = 0.0
var tint_flash: float = 0.0
var palette: Dictionary = {}
var is_mounted: bool = false
var show_shadow: bool = true

const OUTLINE := Color("070708")


func _ready() -> void:
	set_process(true)


func set_character(data: Dictionary) -> void:
	palette = data


func set_pose(p: int, speed := 0.0, dir := 0.0) -> void:
	if pose != p:
		pose = p
		if p == Pose.SLASH or p == Pose.DODGE:
			anim_time = 0.0
		match p:
			Pose.JUMP: air_time = 0.0
			Pose.WALK, Pose.RUN: move_speed = speed
			Pose.RIDE: pass
	if speed > 0.0:
		move_speed = speed
	if dir != 0.0:
		attack_dir_y = dir


func _process(delta: float) -> void:
	anim_time += delta
	if pose == Pose.JUMP:
		air_time += delta
	if tint_flash > 0.0:
		tint_flash = maxf(0.0, tint_flash - delta * 4.5)


func _accent() -> Color:
	return palette.get("accent", Color("b51220"))


func _accent2() -> Color:
	return palette.get("accent2", Color("e8dfcf"))


func _sash() -> Color:
	return palette.get("sash", Color("b51220"))


func _draw() -> void:
	var t := anim_time
	var bob := 0.0
	var leg_a := 0.0
	var leg_b := 0.0
	var arm_a := 0.0
	var lean := 0.0
	var squash := 1.0
	var alpha := 1.0
	var blade_angle := -0.65
	var blade_vis := 0.0
	var robe_sway := 0.0
	var sprint := 0.0

	match pose:
		Pose.IDLE:
			bob = sin(t * 2.0) * 2.0
			arm_a = 0.05 + sin(t * 2.0) * 0.04
			leg_a = 0.0
			leg_b = 0.0
			robe_sway = sin(t * 1.4) * 0.06
		Pose.WALK:
			var ph := t * 7.0
			sprint = clampf(move_speed / 360.0, 0.0, 1.0)
			leg_a = sin(ph) * 0.55
			leg_b = sin(ph + PI) * 0.55
			arm_a = sin(ph + PI) * 0.45
			bob = absf(sin(ph)) * -3.0
			lean = -0.06 - 0.05 * sprint
			robe_sway = sin(ph) * 0.12
		Pose.RUN:
			var ph := t * 11.0
			sprint = 1.0
			leg_a = sin(ph) * 0.95
			leg_b = sin(ph + PI) * 0.95
			arm_a = sin(ph + PI) * 0.7
			bob = absf(sin(ph)) * -6.0 - 2.0
			lean = -0.20
			robe_sway = sin(ph) * 0.22 - 0.1
		Pose.JUMP:
			var k := clampf(air_time / 0.45, 0.0, 1.0)
			leg_a = -0.55 * (1 - k) + 0.35
			leg_b = 0.55 * (1 - k) - 0.25
			arm_a = -0.8
			bob = -6.0
			lean = -0.08
			robe_sway = 0.25
			blade_vis = 0.0
		Pose.DODGE:
			var k := clampf(t / 0.34, 0.0, 1.0)
			lean = -0.55 * sin(k * PI)
			bob = sin(k * PI) * 10.0
			leg_a = 0.7
			leg_b = -0.5
			arm_a = 0.5
			alpha = 1.0 - 0.35 * sin(k * PI)
			robe_sway = 0.35 * sin(k * PI)
			blade_angle = -2.2
			blade_vis = 0.4
		Pose.SLASH:
			var k := clampf(t / 0.38, 0.0, 1.0)
			var swing := sin(k * PI)
			blade_vis = 1.0
			blade_angle = lerp(-2.5, 1.15 + attack_dir_y * 0.9, ease(swing, 0.6))
			arm_a = -0.9 + swing * 1.5
			lean = 0.10 * swing - 0.06
			leg_a = 0.35
			leg_b = -0.3
			bob = -2.0 * swing
			robe_sway = 0.16
		Pose.HURT:
			lean = 0.32
			bob = 4.0
			leg_a = 0.25
			leg_b = -0.2
			arm_a = 0.5
			robe_sway = -0.2
		Pose.RIDE:
			var ph := t * (5.0 + clampf(move_speed / 240.0, 0.0, 3.0) * 3.0)
			bob = sin(ph * 2.0) * 3.5
			lean = -0.16
			leg_a = 0.55 + sin(ph * 2.0) * 0.05
			leg_b = 0.45 - sin(ph * 2.0) * 0.05
			arm_a = 0.35
			robe_sway = sin(ph) * 0.25 - 0.12
			blade_vis = 0.0

	var scale_y := 1.0 + bob * 0.004
	var body := Color(0.075, 0.075, 0.085)
	var body_hi := Color(0.16, 0.16, 0.18)
	var skin := Color(0.84, 0.76, 0.68)
	var hair := Color(0.05, 0.05, 0.055)
	var accent := _accent()
	var accent2 := _accent2()
	var sash := _sash()
	if tint_flash > 0.0:
		var fl := Color(1.0, 0.94, 0.86)
		body = body.lerp(fl, tint_flash)
		accent = accent.lerp(fl, tint_flash * 0.7)
		skin = skin.lerp(fl, tint_flash * 0.5)

	var root := Vector2(0, 0 if not is_mounted else -74.0)

	# ----- ground shadow (drawn in local space, skewed by height)
	if show_shadow:
		var sh_w: float = 46.0 if not is_mounted else 60.0
		var sh_y: float = 2.0 if not is_mounted else 2.0
		if pose == Pose.JUMP:
			sh_w *= lerpf(1.0, 0.62, clampf(air_time / 0.6, 0, 1))
		_ellipse(Vector2(0, sh_y), sh_w, 9.0, Color(0.02, 0.02, 0.025, 0.42))

	draw_set_transform(Vector2(root.x, root.y + bob), lean * facing, Vector2(facing * 1.0, scale_y))
	# NOTE: negative X scale would mirror colour winding; instead we pass facing into x offsets.
	draw_set_transform(Vector2(root.x, root.y + bob), 0.0, Vector2.ONE)

	var S := 1.0
	var hip := Vector2(0, -84)

	# ----- long trailing scarf (drawn behind body)
	var scarf_len := 92.0 + sprint * 60.0
	var sway := sin(t * 3.2) * 9.0
	var sc_pts: PackedVector2Array = PackedVector2Array()
	var sc_back := Vector2(-facing * scarf_len, -84 + sin(t * 2.6) * 6 - sprint * 10)
	var sc_ctrl := Vector2(-facing * scarf_len * 0.45, -102 + sway * 0.5 - sprint * 18)
	for i in range(13):
		var u := float(i) / 12.0
		var p := hip.lerp(sc_ctrl, u).lerp(sc_ctrl.lerp(sc_back, u), u)
		sc_pts.append(p + Vector2(0, sin(u * 7.0 + t * 5.0) * (3.0 + 4.0 * u) - (1.0 - u) * 18.0))
	for i in range(sc_pts.size() - 1):
		var w0: float = lerpf(11.0, 5.0, float(i) / 12.0)
		var w1: float = lerpf(11.0, 5.0, float(i + 1) / 12.0)
		_thick_line(sc_pts[i], sc_pts[i + 1], w0, w1, sash)

	# ----- back leg
	_limb(hip + Vector2(-facing * 4, 0), 38.0, leg_b * 0.9, 15.0, body.darkened(0.25), OUTLINE.lightened(0.08))
	# ----- back arm
	_limb(Vector2(-facing * 6, -142), 30.0, -arm_a * 0.9 - 0.25, 12.0, body.darkened(0.2), OUTLINE.lightened(0.08))

	# ----- hakama / lower robe (split, sways with robe_sway)
	var sw := robe_sway * 26.0
	var hem_l := Vector2(-26 + sw, -4)
	var hem_r := Vector2(26 + sw, -4)
	var waist := Vector2(-16, -86)
	var waist_r := Vector2(16, -86)
	_poly([waist, waist_r, Vector2(hem_r.x, hem_r.y), Vector2(-2 + sw * 0.7, -6), hem_l], Color(0.10, 0.10, 0.12), OUTLINE)
	# accent inner lining flash
	_poly([Vector2(6 + sw * 0.5, -22), Vector2(hem_r.x - 2, hem_r.y + 1), Vector2(hem_r.x + 1, hem_r.y + 1), Vector2(10 + sw, -20)], accent2.darkened(0.25), Color(0, 0, 0, 0), 0.0)

	# ----- front leg
	_limb(hip + Vector2(facing * 4, 0), 38.0, leg_a * 0.9, 16.0, body, OUTLINE)

	# ----- torso (layered kimono)
	_poly([Vector2(-22, -152), Vector2(20, -152), Vector2(27, -86), Vector2(-25, -86)], body_hi, OUTLINE)
	# crossing collar
	_poly([Vector2(-18, -150), Vector2(2, -150), Vector2(14, -112), Vector2(6, -108)], accent, Color(0, 0, 0, 0), 0.0)
	_poly([Vector2(8, -150), Vector2(18, -150), Vector2(-6, -114), Vector2(-12, -118)], accent2.darkened(0.15), Color(0, 0, 0, 0), 0.0)
	# obi sash
	_rect(Rect2(-24, -98, 50, 14), sash, OUTLINE, 1.0)
	_rect(Rect2(-24, -91, 50, 4), sash.darkened(0.35), Color(0, 0, 0, 0), 0.0)
	# obi knot tails
	var kt := Vector2(-facing * 16, -88)
	_thick_line(kt, kt + Vector2(-facing * 10 + sin(t * 3.0) * 3, 30), 7, 4, sash.darkened(0.15))
	_thick_line(kt, kt + Vector2(-facing * 4 + sin(t * 2.2 + 1) * 3, 24), 6, 3, sash)

	# ----- head + neck
	_poly([Vector2(-9, -170), Vector2(10, -170), Vector2(11, -148), Vector2(-10, -148)], skin.darkened(0.12), OUTLINE)
	# conical kasa (straw hat)
	var hat_y := -176.0
	_disc(Vector2(0, hat_y - 8), 9.0, 11.0, skin, OUTLINE)                 # face hint
	_poly([Vector2(-22, hat_y + 4), Vector2(22, hat_y + 4), Vector2(9, hat_y - 22), Vector2(-9, hat_y - 22)], Color(0.20, 0.18, 0.15), OUTLINE)
	_poly([Vector2(-22, hat_y + 4), Vector2(0, hat_y + 4), Vector2(0, hat_y - 22), Vector2(-9, hat_y - 22)], Color(0.26, 0.235, 0.20), Color(0, 0, 0, 0), 0.0)
	_thick_line(Vector2(-22, hat_y + 4), Vector2(22, hat_y + 4), 3.0, 3.0, accent.darkened(0.1))
	# hair tail
	var hair_sw := sin(t * 2.4) * 6.0 - sprint * 16.0
	_thick_line(Vector2(-facing * 8, -168), Vector2(-facing * 20 + hair_sw, -106), 7.0, 2.5, hair)
	# red hair ribbon
	_thick_line(Vector2(-facing * 10, -166), Vector2(-facing * 24 + hair_sw * 0.6, -150), 3.0, 2.0, accent)
	# face mark
	_tri(Vector2(facing * 6, -172), Vector2(facing * 9, -176), Vector2(facing * 9 + facing * 2, -170), accent)

	# ----- front arm + katana
	var shoulder := Vector2(facing * 8, -144)
	var elbow := shoulder + Vector2(facing * 14, 26 + arm_a * 14)
	var hand := elbow + Vector2(facing * 10 + blade_vis * facing * 10, 20 - arm_a * 8)
	_limb(shoulder, 30.0, arm_a, 13.0, body_hi, OUTLINE)
	# forearm explicitly for better silhouette during slash
	_thick_line(elbow, hand, 11.0, 9.0, body_hi, OUTLINE)

	# scabbard at hip
	_thick_line(Vector2(-facing * 10, -88), Vector2(-facing * 34, -52), 7.0, 4.0, Color(0.05, 0.05, 0.055))

	if blade_vis > 0.0:
		var ang := blade_angle * facing
		var dir := Vector2(cos(ang), sin(ang))
		var blade_base := hand + dir * 6.0
		var blade_tip := hand + dir * (104.0 * blade_vis + 30.0)
		_thick_line(blade_base - dir * 12.0, blade_base + dir * 8.0, 6.0, 6.0, Color(0.10, 0.10, 0.11))   # hilt
		_thick_line(blade_base + dir * 8.0, blade_base + dir * 12.0, 12.0, 12.0, accent.darkened(0.1))     # tsuba
		_thick_line(blade_base + dir * 12.0, blade_tip, 6.0, 1.6, Color(0.92, 0.90, 0.86, 0.96))
		_thick_line(blade_base + dir * 12.0 + Vector2(dir.y, -dir.x) * 1.5, blade_tip + Vector2(dir.y, -dir.x) * 1.0, 2.0, 0.6, Color(1, 1, 1, 0.85))
		# slash arc
		if pose == Pose.SLASH:
			var k := clampf(t / 0.34, 0.0, 1.0)
			var a0: float = lerpf(-2.5, 1.15 + attack_dir_y * 0.9, ease(clampf(k - 0.12, 0.0, 1.0), 0.6)) * facing
			var a1 := a0 + facing * 0.95
			_arc(hand, 96.0, a0, a1, Color(accent.r, accent.g, accent.b, 0.85 * sin(k * PI)), 6.0)
			_arc(hand, 88.0, a0 + 0.1 * facing, a1 - 0.1 * facing, Color(1, 0.97, 0.92, 0.55 * sin(k * PI)), 2.0)
			# ink spray dots
			for i in range(7):
				var aa := a0 + (a1 - a0) * (float(i) / 6.0)
				var rr := 92.0 + 20.0 * sin(k * PI) + float(i % 3) * 7.0
				_disc(hand + Vector2(cos(aa), sin(aa)) * rr, 2.2 + (i % 2), 2.2 + (i % 2), Color(0.06, 0.06, 0.07, 0.8 * sin(k * PI)), Color(0, 0, 0, 0))

	if tint_flash > 0.0:
		# brief warm rim flash on hurt
		_arc(Vector2(0, -90), 74.0, 0.0, TAU, Color(1, 0.9, 0.85, tint_flash * 0.35), 3.0)


# ------------------------------------------------------------------ draw helpers
func _ellipse(c: Vector2, rx: float, ry: float, col: Color, rot := 0.0) -> void:
	var pts := PackedVector2Array()
	for i in range(18):
		var a := TAU * float(i) / 18.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry).rotated(rot))
	draw_colored_polygon(pts, col)


func _disc(c: Vector2, rx: float, ry: float, col: Color, outline: Color) -> void:
	if outline.a > 0.0:
		_ellipse(c, rx + 2.0, ry + 2.0, outline)
	_ellipse(c, rx, ry, col)


func _poly(pts: Array, col: Color, outline: Color = Color(0, 0, 0, 0), outline_w := 2.0) -> void:
	var pv := PackedVector2Array(pts)
	if outline.a > 0.0 and outline_w > 0.0:
		# expanded silhouette approximation: draw edge strokes
		for i in range(pv.size()):
			var a := pv[i]
			var b := pv[(i + 1) % pv.size()]
			_thick_line(a, b, outline_w * 2.0, outline_w * 2.0, outline)
	draw_colored_polygon(pv, col)


func _rect(r: Rect2, col: Color, outline: Color, outline_w := 2.0) -> void:
	_poly([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)], col, outline, outline_w)


func _tri(a: Vector2, b: Vector2, c: Vector2, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([a, b, c]), col)


func _thick_line(a: Vector2, b: Vector2, wa: float, wb: float, col: Color, outline: Color = Color(0, 0, 0, 0)) -> void:
	var d := b - a
	if d.length_squared() < 0.0001:
		return
	var n := Vector2(-d.y, d.x).normalized()
	if outline.a > 0.0:
		var o := 2.4
		draw_colored_polygon(PackedVector2Array([a + n * (wa * 0.5 + o), b + n * (wb * 0.5 + o), b - n * (wb * 0.5 + o), a - n * (wa * 0.5 + o)]), outline)
		draw_colored_polygon(PackedVector2Array([a + n * (wa * 0.5 + o) - d.normalized() * o, a - n * (wa * 0.5 + o) - d.normalized() * o, a - n * (wa * 0.5) - d.normalized() * o, a + n * (wa * 0.5) - d.normalized() * o]), outline)
	draw_colored_polygon(PackedVector2Array([a + n * wa * 0.5, b + n * wb * 0.5, b - n * wb * 0.5, a - n * wa * 0.5]), col)


func _limb(root: Vector2, length: float, swing: float, width: float, col: Color, outline: Color) -> void:
	var mid := root + Vector2(sin(swing * 0.6) * length * 0.5, length * 0.52)
	var endp := mid + Vector2(sin(swing) * length * 0.5, length * 0.5)
	_thick_line(root, mid, width, width * 0.9, col, outline)
	_thick_line(mid, endp, width * 0.9, width * 0.75, col, outline)
	# foot / shoe
	_thick_line(endp, endp + Vector2(facing * 9.0, 2.0), width * 0.85, width * 0.6, Color(0.05, 0.05, 0.06), outline)


func _arc(c: Vector2, r: float, a0: float, a1: float, col: Color, w: float) -> void:
	var steps := 18
	var prev := c + Vector2(cos(a0), sin(a0)) * r
	for i in range(1, steps + 1):
		var a: float = lerpf(a0, a1, float(i) / float(steps))
		var cur := c + Vector2(cos(a), sin(a)) * r
		_thick_line(prev, cur, w, w * 0.65, col)
		prev = cur
