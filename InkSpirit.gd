extends Node2D
## "Ink Spirit" foe: a fictional blob of shadow-ink with a mask. Defeated by
## striking it — it disperses into ink and rewards the player with spirit motes.
## Purely non-graphic fantasy combat.

signal defeated(spirit: Node2D)
signal struck(spirit: Node2D, dmg: float)

enum State { IDLE, CHASE, WINDUP, STRIKE, RECOVER, HURT, DEAD }

var max_hp: float = 44.0
var hp: float = 44.0
var state: int = State.IDLE
var state_t: float = 0.0
var facing: float = -1.0
var home_x: float = 0.0
var player: Node2D = null
var vision_range: float = 560.0
var attack_range: float = 92.0
var move_speed: float = 120.0
var damage: float = 12.0
var attack_cooldown: float = 0.0
var hit_flash: float = 0.0
var phase: float = 0.0
var is_dead: bool = false
var dir_lock: float = 0.0


func _ready() -> void:
	add_to_group("ink_spirits")


func setup(spawn_x: float, target: Node2D, hp_scale: float = 1.0) -> void:
	home_x = spawn_x
	position = Vector2(spawn_x, 0.0)
	player = target
	max_hp *= hp_scale
	hp = max_hp
	facing = -1.0 if player != null and player.position.x < spawn_x else 1.0
	phase = randf() * TAU


func _physics_process(delta: float) -> void:
	phase += delta
	state_t += delta
	if hit_flash > 0.0:
		hit_flash = maxf(0.0, hit_flash - delta * 5.0)
	if attack_cooldown > 0.0:
		attack_cooldown -= delta
	queue_redraw()
	if is_dead or player == null or not is_instance_valid(player):
		return

	var dist_vec := player.position - position
	var dist := dist_vec.length()
	var dir_sign := signf(dist_vec.x) if absf(dist_vec.x) > 4.0 else facing

	match state:
		State.IDLE:
			if dist < vision_range:
				state = State.CHASE
				state_t = 0.0
		State.CHASE:
			facing = dir_sign
			if dist < attack_range and attack_cooldown <= 0.0:
				state = State.WINDUP
				state_t = 0.0
			elif dist < vision_range * 1.2 and dist > attack_range * 0.7:
				position.x += move_speed * dir_sign * delta
			if dist > vision_range * 1.6:
				state = State.IDLE
		State.WINDUP:
			facing = dir_sign
			# telegraph: pulls in, pauses
			if state_t > 0.62:
				state = State.STRIKE
				state_t = 0.0
		State.STRIKE:
			if state_t > 0.18 and state_t - delta <= 0.18:
				# impact once
				if player.has_method("take_damage") and dist < attack_range + 30.0 and not player.is_invulnerable():
					player.take_damage(damage, position)
			if state_t > 0.34:
				state = State.RECOVER
				state_t = 0.0
		State.RECOVER:
			if state_t > 0.55:
				state = State.CHASE
				state_t = 0.0
				attack_cooldown = 0.7
		State.HURT:
			position.x -= facing * dir_lock * delta
			dir_lock = maxf(0.0, dir_lock - delta * 380.0)
			if state_t > 0.26:
				state = State.CHASE
				state_t = 0.0
		State.DEAD:
			pass

	# keep inside world bounds
	position.x = clampf(position.x, 120.0, Game.WORLD_WIDTH - 120.0)
	position.y = 0.0


func take_hit(dmg: float, from_x: float) -> void:
	if is_dead:
		return
	hp -= dmg
	hit_flash = 1.0
	state = State.HURT
	state_t = 0.0
	facing = -1.0 if from_x > position.x else 1.0
	dir_lock = 260.0 + dmg * 3.0
	struck.emit(self, dmg)
	if hp <= 0.0:
		_die()


func _die() -> void:
	is_dead = true
	state = State.DEAD
	defeated.emit(self)
	var t := create_tween().set_parallel(true)
	t.tween_property(self, "modulate:a", 0.0, 0.45)
	t.tween_property(self, "scale", Vector2(1.35, 0.45), 0.45)
	t.chain().tween_callback(queue_free)


func is_alive() -> bool:
	return not is_dead


func _draw() -> void:
	var t := phase
	var body := Color(0.055, 0.055, 0.062)
	var body_hi := Color(0.13, 0.13, 0.15)
	var red := Color("b51220")
	if hit_flash > 0.0:
		body = body.lerp(Color(1, 0.95, 0.9), hit_flash * 0.8)

	# shadow
	_ellipse(Vector2(0, 2), 46, 8, Color(0.02, 0.02, 0.025, 0.4))

	var lunge := 0.0
	if state == State.WINDUP:
		lunge = -10.0 * minf(state_t / 0.6, 1.0)
	elif state == State.STRIKE:
		lunge = 26.0 * sin(minf(state_t / 0.3, 1.0) * PI)
	elif state == State.RECOVER:
		lunge = 8.0 * (1.0 - minf(state_t / 0.5, 1.0))
	elif state == State.HURT:
		lunge = -12.0 * (1.0 - minf(state_t / 0.26, 1.0))

	var cx := facing * lunge
	var bob := sin(t * 3.2) * 5.0
	var core := Vector2(cx, -72.0 + bob)

	# trailing ink tendrils
	for i in range(5):
		var a := -PI * 0.5 + (float(i) - 2.0) * 0.42 + sin(t * 2.0 + i) * 0.16
		var ln := 58.0 + 22.0 * sin(t * 2.6 + i * 1.3)
		var tip := core + Vector2(cos(a) * ln - facing * 14.0, sin(a) * ln * 0.9 + 22.0)
		_thick_line(core + Vector2(-facing * 10.0, 22.0), tip, 26.0, 3.0, body.darkened(0.15))
	# body blob
	_ellipse(core, 46.0, 54.0 + sin(t * 2.4) * 3.0, body)
	_ellipse(core + Vector2(facing * 6, -10), 30.0, 34.0, body_hi)
	_ellipse(core + Vector2(-facing * 12, 26), 30.0, 24.0, body.darkened(0.28))

	# bone-white noh-style mask
	var mask_c := core + Vector2(facing * 16.0, -6.0)
	_ellipse(mask_c, 25.0, 30.0, Color(0.90, 0.86, 0.78), -0.08 * facing)
	_ellipse(mask_c + Vector2(facing * 2, 3), 19.0, 23.0, Color(0.96, 0.93, 0.86), -0.08 * facing)
	# eye slits + red marks
	for s in [-1.0, 1.0]:
		var ex: float = mask_c.x + facing * 5.0 + s * 8.0 * facing
		_ellipse(Vector2(ex, mask_c.y - 4.0), 5.0, 2.4, Color(0.04, 0.04, 0.05), 0.3 * s * facing)
		_thick_line(Vector2(ex, mask_c.y + 5.0), Vector2(ex + s * 4.0 * facing, mask_c.y + 12.0), 3.0, 1.0, red)
	# mask horns
	_thick_line(mask_c + Vector2(-facing * 12.0, -26.0), mask_c + Vector2(-facing * 22.0, -46.0), 7.0, 2.0, body)
	_thick_line(mask_c + Vector2(facing * 6.0, -28.0), mask_c + Vector2(facing * 10.0, -50.0), 7.0, 2.0, body)
	# mouth slits
	for k in range(3):
		var my := mask_c.y + 10.0 + k * 4.0
		_thick_line(Vector2(mask_c.x - 8.0, my), Vector2(mask_c.x + 8.0, my), 2.0, 2.0, Color(0.1, 0.1, 0.11, 0.8))

	# charge arc during windup
	if state == State.WINDUP:
		var k := minf(state_t / 0.6, 1.0)
		_arc(core, 76.0 + 14.0 * k, 0.0, TAU, Color(1.0, 0.92, 0.85, 0.25 + 0.55 * k), 3.5)
	elif state == State.STRIKE:
		var k := minf(state_t / 0.34, 1.0)
		_arc(core, 88.0, -0.9, 0.9, Color(red.r, red.g, red.b, 0.85 * (1.0 - k)), 7.0)
		_arc(core, 96.0, -0.55, 0.55, Color(1.0, 0.96, 0.9, 0.6 * (1.0 - k)), 2.5)

	# hp pips above when damaged or chasing
	if hp < max_hp and not is_dead:
		var w := 64.0
		var yy := -142.0
		_ellipse(Vector2(0, yy), w * 0.5 + 2.0, 6.0, Color(0.04, 0.04, 0.05, 0.85))
		var frac := clampf(hp / max_hp, 0.0, 1.0)
		_ellipse(Vector2(-w * 0.5 * (1.0 - frac), yy), w * 0.5 * frac, 3.6, red)


func _ellipse(c: Vector2, rx: float, ry: float, col: Color, rot := 0.0) -> void:
	var pts := PackedVector2Array()
	for i in range(20):
		var a := TAU * float(i) / 20.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry).rotated(rot))
	draw_colored_polygon(pts, col)


func _thick_line(a: Vector2, b: Vector2, wa: float, wb: float, col: Color) -> void:
	var d := b - a
	if d.length_squared() < 0.0001:
		return
	var n := Vector2(-d.y, d.x).normalized()
	draw_colored_polygon(PackedVector2Array([a + n * wa * 0.5, b + n * wb * 0.5, b - n * wb * 0.5, a - n * wa * 0.5]), col)


func _arc(c: Vector2, r: float, a0: float, a1: float, col: Color, w: float) -> void:
	var steps := 20
	var prev := c + Vector2(cos(a0), sin(a0)) * r
	for i in range(1, steps + 1):
		var a: float = lerpf(a0, a1, float(i) / float(steps))
		var cur := c + Vector2(cos(a), sin(a)) * r
		_thick_line(prev, cur, w, w * 0.7, col)
		prev = cur
