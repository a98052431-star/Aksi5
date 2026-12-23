extends Node2D
## Painted roadside shrine stone: interactive save / rest point.

const HeroRigScript := preload("res://scripts/player/HeroRig.gd")

var active: bool = false
var _t: float = 0.0
var label_key: String = "shrine_name"


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var ink := Color(0.06, 0.06, 0.065)
	var ivory := Color(0.91, 0.87, 0.81)
	var red := Color("b51220")
	# shadow
	for i in range(3):
		draw_circle(Vector2(0, 2), 40.0 - i * 8.0, Color(0.02, 0.02, 0.025, 0.18))
	# stone base
	draw_colored_polygon(PackedVector2Array([Vector2(-34, 0), Vector2(34, 0), Vector2(26, -26), Vector2(-26, -26)]), ink.lightened(0.08))
	# pillar
	draw_colored_polygon(PackedVector2Array([Vector2(-15, -26), Vector2(15, -26), Vector2(12, -112), Vector2(-12, -112)]), ink.lightened(0.14))
	# carved red kanji-like seal
	var pulse := 0.55 + 0.45 * sin(_t * 2.0)
	draw_circle(Vector2(0, -70), 11.0, Color(red.r, red.g, red.b, 0.85))
	draw_circle(Vector2(0, -70), 18.0 + pulse * 6.0, Color(red.r, red.g, red.b, 0.16 * (1.0 - pulse * 0.5)))
	draw_line(Vector2(-6, -76), Vector2(6, -76), ivory, 2.0)
	draw_line(Vector2(0, -76), Vector2(0, -62), ivory, 2.0)
	# little roof
	draw_colored_polygon(PackedVector2Array([Vector2(-42, -112), Vector2(42, -112), Vector2(22, -140), Vector2(-22, -140)]), ink)
	draw_line(Vector2(-42, -112), Vector2(42, -112), red.darkened(0.1), 4.0)
	# hanging paper streamers
	for k in [-1.0, 1.0]:
		draw_line(Vector2(k * 20.0, -108), Vector2(k * 24.0, -86 + sin(_t * 3.0 + k) * 3.0), ivory, 3.0)
	# interaction ring when the player is near
	if active:
		var r := 58.0 + 4.0 * sin(_t * 4.0)
		draw_arc(Vector2(0, -60), r, 0.0, TAU, 30, Color(0.95, 0.9, 0.83, 0.55), 2.0, true)
