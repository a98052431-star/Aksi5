extends Node2D
## Procedural painted horse rig: idle / walk / trot / gallop gaits, original silhouette.

enum Gait { IDLE, WALK, TROT, GALLOP }

var gait: int = Gait.IDLE
var facing: float = 1.0
var t: float = 0.0
var speed: float = 0.0
var body_col := Color(0.14, 0.13, 0.14)
var body_hi := Color(0.22, 0.20, 0.20)
var mane_col := Color(0.045, 0.045, 0.05)
var tack := Color("b51220")
var OUTLINE := Color("060607")


func set_gait(g: int, spd: float) -> void:
	if gait != g:
		gait = g
	speed = spd


func _process(delta: float) -> void:
	t += delta


func _draw() -> void:
	var f := facing
	# shadow
	_ellipse(Vector2(0, 2), 96, 13, Color(0.02, 0.02, 0.025, 0.42))

	var bob := 0.0
	var stride := 0.0
	var front_sw := 0.0
	var back_sw := 0.0
	var neck := 0.0
	match gait:
		Gait.IDLE:
			bob = sin(t * 1.7) * 2.0
			neck = sin(t * 1.7 + 0.6) * 0.05
		Gait.WALK:
			stride = t * 5.5
			bob = sin(stride * 2.0) * 2.0
			front_sw = sin(stride) * 0.28
			back_sw = sin(stride + PI) * 0.28
			neck = sin(stride) * 0.05
		Gait.TROT:
			stride = t * 9.0
			bob = absf(sin(stride)) * -5.0
			front_sw = sin(stride) * 0.62
			back_sw = sin(stride + PI) * 0.62
			neck = sin(stride * 2.0) * 0.06
		Gait.GALLOP:
			stride = t * 13.0
			bob = sin(stride) * -11.0
			front_sw = sin(stride) * 0.95
			back_sw = sin(stride + PI * 0.85) * 0.95
			neck = 0.16 + sin(stride) * 0.09

	var body_y := -108.0 + bob
	# ----- tail
	var tail_sway := sin(t * 4.2) * 14.0 + (1.0 if gait == Gait.GALLOP else 0.0) * 20.0
	for i in range(6):
		var u := float(i) / 5.0
		var p0 := Vector2(-f * (76 + u * 46), body_y - 14 + u * 22 + sin(t * 3.0 + u * 3.0) * 5)
		var p1 := Vector2(-f * (76 + (u + 0.2) * 46), body_y - 6 + (u + 0.2) * 32 + tail_sway * 0.2 * u)
		_thick_line(p0, p1, 16.0 - u * 9.0, 14.0 - u * 9.0, mane_col, OUTLINE)

	# ----- far legs
	_horse_leg(Vector2(-f * 46, body_y + 22), back_sw, true)
	_horse_leg(Vector2(f * 58, body_y + 22), -front_sw, true)

	# ----- barrel
	_ellipse(Vector2(0, body_y), 92, 44, body_col, 0.0)
	_ellipse(Vector2(f * 18, body_y - 12), 66, 22, body_hi, -0.06 * f)
	_ellipse(Vector2(-f * 10, body_y + 16), 78, 22, body_col.darkened(0.25), 0.0)

	# ----- neck + head
	var nb := Vector2(f * 74, body_y - 26)
	var nh := Vector2(f * 118, body_y - 86 + neck * 90.0)
	_thick_line(nb, nh, 46.0, 28.0, body_col, OUTLINE)
	# mane along neck
	for i in range(7):
		var u := float(i) / 6.0
		var mp := nb.lerp(nh, u) + Vector2(-f * 12.0, -12.0)
		_thick_line(mp, mp + Vector2(-f * 22.0, -10 + sin(t * 6.0 + i) * 5.0), 9.0, 3.0, mane_col)
	# head
	var hd := nh + Vector2(f * 26, 12 + neck * 26.0)
	var muzzle := hd + Vector2(f * 42, 22)
	_thick_line(hd, muzzle, 34.0, 21.0, body_col, OUTLINE)
	_ellipse(muzzle, 13, 10, body_col.darkened(0.1), 0.2 * f)
	# ear + eye + forelock
	_thick_line(hd + Vector2(-f * 5, -12), hd + Vector2(-f * 12, -32), 7.0, 2.5, body_col, OUTLINE)
	_disc(hd + Vector2(f * 3, 2), 3.0, 3.0, Color(0.02, 0.02, 0.02), Color(0, 0, 0, 0))
	_thick_line(hd + Vector2(-f * 4, -10), hd + Vector2(f * 12, -16), 8.0, 3.0, mane_col)
	# bridle + red cord
	_thick_line(hd + Vector2(-f * 2, -6), hd + Vector2(f * 34, 14), 4.0, 4.0, tack.darkened(0.15))
	_thick_line(hd + Vector2(f * 2, 10), muzzle + Vector2(-f * 2, -10), 4.0, 4.0, tack.darkened(0.1))

	# ----- saddle + blanket
	_poly([Vector2(-f * 44, body_y - 36), Vector2(f * 34, body_y - 40), Vector2(f * 44, body_y + 14), Vector2(-f * 44, body_y + 22)], tack.darkened(0.12), OUTLINE, 2.0)
	_poly([Vector2(-f * 40, body_y - 38), Vector2(f * 30, body_y - 42), Vector2(f * 36, body_y - 26), Vector2(-f * 38, body_y - 22)], Color(0.10, 0.09, 0.09))
	_thick_line(Vector2(-f * 40, body_y + 18), Vector2(-f * 40, body_y + 40), 5, 5, tack.darkened(0.2))
	_thick_line(Vector2(f * 30, body_y + 12), Vector2(f * 30, body_y + 34), 5, 5, tack.darkened(0.2))

	# ----- near legs
	_horse_leg(Vector2(-f * 58, body_y + 22), -back_sw, false)
	_horse_leg(Vector2(f * 66, body_y + 22), front_sw, false)


func _horse_leg(root: Vector2, swing: float, far: bool) -> void:
	var f := facing
	var c := body_col.darkened(0.3) if far else body_col
	var upper := root + Vector2(f * sin(swing) * 30.0, 36.0 + cos(swing) * 4.0)
	var knee_bend := maxf(0.0, -swing) * 34.0
	var lower := upper + Vector2(f * sin(swing) * 22.0 - f * knee_bend * 0.25, 38.0)
	var hoof := lower + Vector2(f * sin(swing) * 10.0 + f * knee_bend * 0.35, 22.0)
	_thick_line(root, upper, 22.0, 15.0, c, OUTLINE)
	_thick_line(upper, lower, 15.0, 10.0, c.darkened(0.1), OUTLINE)
	_thick_line(lower, hoof, 10.0, 8.0, c.darkened(0.1), OUTLINE)
	# hoof
	_thick_line(hoof, hoof + Vector2(f * 6.0, 3.0), 12.0, 9.0, Color(0.04, 0.04, 0.045), OUTLINE)
	# red leg wrap
	_thick_line(upper.lerp(root, 0.4), upper.lerp(root, 0.2), 17.0, 16.0, tack.darkened(0.2))


func _ellipse(c: Vector2, rx: float, ry: float, col: Color, rot := 0.0) -> void:
	var pts := PackedVector2Array()
	for i in range(20):
		var a := TAU * float(i) / 20.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry).rotated(rot))
	draw_colored_polygon(pts, col)


func _disc(c: Vector2, rx: float, ry: float, col: Color, outline: Color) -> void:
	if outline.a > 0.0:
		_ellipse(c, rx + 2, ry + 2, outline)
	_ellipse(c, rx, ry, col)


func _poly(pts: Array, col: Color, outline := Color(0, 0, 0, 0), w := 2.0) -> void:
	var pv := PackedVector2Array(pts)
	if outline.a > 0.0:
		for i in range(pv.size()):
			_thick_line(pv[i], pv[(i + 1) % pv.size()], w * 2, w * 2, outline)
	draw_colored_polygon(pv, col)


func _thick_line(a: Vector2, b: Vector2, wa: float, wb: float, col: Color, outline: Color = Color(0, 0, 0, 0)) -> void:
	var d := b - a
	if d.length_squared() < 0.0001:
		return
	var n := Vector2(-d.y, d.x).normalized()
	if outline.a > 0.0:
		var o := 2.2
		draw_colored_polygon(PackedVector2Array([a + n * (wa * 0.5 + o), b + n * (wb * 0.5 + o), b - n * (wb * 0.5 + o), a - n * (wa * 0.5 + o)]), outline)
	draw_colored_polygon(PackedVector2Array([a + n * wa * 0.5, b + n * wb * 0.5, b - n * wb * 0.5, a - n * wa * 0.5]), col)
