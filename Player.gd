extends Node2D
## Playable hero: movement, jump, dodge, stamina, katana combat, horse riding.
## Supports keyboard/gamepad plus the mobile virtual controls (external_* API).

const HeroRig := preload("res://scripts/player/HeroRig.gd")

signal stats_changed
signal died
signal interact_requested
signal mount_changed(mounted: bool)
signal sfx(name: String)
signal hit_landed(targets: int)
signal attack_started
signal check_point(pos: Vector2)

const GRAVITY := 2400.0
const JUMP_V := 880.0
const RUN_SPEED := 250.0
const SPRINT_SPEED := 390.0
const ACCEL := 1900.0
const DECEL := 2300.0
const AIR_ACCEL := 1300.0
const DODGE_SPEED := 560.0
const DODGE_TIME := 0.30
const DODGE_COST := 24.0
const ATTACK_COST := 9.0
const ATTACK_TIME := 0.38
const ATTACK_HIT_T := 0.14
const ATTACK_RANGE := 132.0
const LAND_TIME := 0.12
const BOUNDS := Vector2(90.0, 5100.0)

# --- external (touch) input written by Gameplay
var external_move: Vector2 = Vector2.ZERO
var _queued: Dictionary = {}

# --- tuning from character selection
var char_id: String = "akai"
var max_hp: float = 100.0
var hp: float = 100.0
var max_stamina: float = 100.0
var stamina: float = 100.0
var run_speed: float = RUN_SPEED
var sprint_speed: float = SPRINT_SPEED
var dmg_mult: float = 1.0
var regen_mult: float = 1.0

# --- state
var facing: float = 1.0
var vx: float = 0.0
var vy: float = 0.0
var on_ground: bool = true
var dodge_t: float = 0.0
var dodge_dir: float = 1.0
var attack_t: float = 0.0
var attack_hit_done: bool = false
var hurt_t: float = 0.0
var invuln_t: float = 0.0
var land_t: float = 0.0
var expr_t: float = 0.0
var _step_t: float = 0.0
var _stamina_delay: float = 0.0
var _hitstop: float = 0.0
var _sprint_drain: float = 0.0
var _attack_dir_y: float = 0.0
var dead: bool = false
var controls_enabled: bool = true

# --- horse riding
var horse: Node2D = null
var mounted: bool = false
var mount_cooldown: float = 0.0

# --- rig
var rig: Node2D
var _flash: float = 0.0


func _ready() -> void:
	rig = HeroRig.new()
	add_child(rig)
	add_to_group("player")
	apply_character(char_id)


func apply_character(id: String) -> void:
	char_id = id
	var d: Dictionary = Game.char_data(id)
	max_hp = 100.0 * float(d.get("hp_mult", 1.0))
	max_stamina = 100.0 * float(d.get("stamina_mult", 1.0))
	run_speed = RUN_SPEED * float(d.get("speed_mult", 1.0))
	sprint_speed = SPRINT_SPEED * float(d.get("speed_mult", 1.0))
	dmg_mult = float(d.get("dmg_mult", 1.0))
	regen_mult = float(d.get("regen_mult", 1.0))
	hp = max_hp
	stamina = max_stamina
	if rig != null:
		rig.set_character(d)
	stats_changed.emit()


func reset_at(pos: Vector2) -> void:
	position = Vector2(pos.x, 0.0)
	vx = 0.0
	vy = 0.0
	on_ground = true
	dead = false
	hp = max_hp
	stamina = max_stamina
	dodge_t = 0.0
	attack_t = 0.0
	hurt_t = 0.0
	invuln_t = 0.0
	mounted = false
	if horse != null and horse.is_mounted:
		horse.dismount()
	stats_changed.emit()


# ------------------------------------------------------------------ external API
func queue_action(action: String) -> void:
	_queued[action] = true


func _consume(action: String) -> bool:
	if _queued.has(action):
		_queued.erase(action)
		return true
	return false


func is_invulnerable() -> bool:
	return invuln_t > 0.0 or dodge_t > 0.0 or dead


func is_mounted() -> bool:
	return mounted


func stamina_frac() -> float:
	return clampf(stamina / max_stamina, 0.0, 1.0)


func hp_frac() -> float:
	return clampf(hp / max_hp, 0.0, 1.0)


func _physics_process(delta: float) -> void:
	if dead:
		_vx_decay(delta)
		return
	if _hitstop > 0.0:
		_hitstop -= delta
		return
	if mount_cooldown > 0.0:
		mount_cooldown -= delta
	if invuln_t > 0.0:
		invuln_t -= delta
	if expr_t > 0.0:
		expr_t -= delta

	var left := Input.is_action_pressed("move_left") or Input.is_action_pressed("ui_left")
	var right := Input.is_action_pressed("move_right") or Input.is_action_pressed("ui_right")
	var kx := (1.0 if right else 0.0) - (1.0 if left else 0.0)
	var move_x := clampf(kx + external_move.x, -1.0, 1.0)
	var want_jump: bool = Input.is_action_just_pressed("jump") or _consume("jump")
	var want_attack: bool = Input.is_action_just_pressed("attack") or _consume("attack")
	var want_dodge: bool = Input.is_action_just_pressed("dodge") or _consume("dodge")
	var want_interact: bool = Input.is_action_just_pressed("interact") or _consume("interact")
	var want_run: bool = Input.is_action_pressed("run") or Input.is_action_pressed("move_right") and Input.is_key_pressed(KEY_SHIFT)
	if not controls_enabled:
		move_x = 0.0
		want_jump = false
		want_attack = false
		want_dodge = false
		want_interact = false
		want_run = false

	# touch "run" button is a toggle-like held state handled via external_move length
	var touch_gallop: bool = _queued.has("run")
	if touch_gallop:
		_queued.erase("run")

	if mounted:
		_tick_ride(delta, move_x, want_run or touch_gallop, want_jump, want_attack, want_dodge, want_interact)
	else:
		_tick_foot(delta, move_x, want_jump, want_attack, want_dodge, want_interact, want_run)

	# regen
	if _stamina_delay > 0.0:
		_stamina_delay -= delta
	elif stamina < max_stamina and dodge_t <= 0.0 and attack_t <= 0.0:
		stamina = minf(max_stamina, stamina + (20.0 if on_ground else 9.0) * regen_mult * delta)
	position.x = clampf(position.x, BOUNDS.x, BOUNDS.y)
	queue_redraw()
	stats_changed.emit()


func _vx_decay(delta: float) -> void:
	vx = move_toward(vx, 0.0, DECEL * delta)
	if not mounted:
		position.x += vx * delta


# ------------------------------------------------------------------ on foot
func _tick_foot(delta: float, move_x: float, want_jump: bool, want_attack: bool, want_dodge: bool, want_interact: bool, want_run: bool) -> void:
	var sm: float = float(Game.char_data(char_id).get("speed_mult", 1.0))
	var accel := ACCEL if on_ground else AIR_ACCEL

	if dodge_t > 0.0:
		dodge_t -= delta
		vx = dodge_dir * DODGE_SPEED * sm
		if dodge_t <= 0.0:
			vx = dodge_dir * run_speed * 0.6
	else:
		# attack locks movement briefly
		var speed_scale := 1.0
		if attack_t > 0.0:
			speed_scale = 0.36
		var sprinting: bool = want_run and absf(move_x) > 0.2 and on_ground and stamina > 2.0
		var target := move_x * (sprint_speed if sprinting else run_speed) * speed_scale
		vx = move_toward(vx, target, (accel if absf(target) > absf(vx) else DECEL) * delta)
		if sprinting:
			stamina = maxf(0.0, stamina - 16.0 * delta)
			_stamina_delay = 0.35
			_sprint_drain += delta
		if absf(move_x) > 0.12 and attack_t <= 0.0 and dodge_t <= 0.0:
			facing = signf(move_x)

	# jump
	if want_jump and on_ground and dodge_t <= 0.0 and attack_t <= 0.0 and stamina >= 6.0:
		vy = -JUMP_V
		on_ground = false
		stamina = maxf(0.0, stamina - 6.0)
		_stamina_delay = 0.3
		sfx.emit("jump")
		if rig != null:
			rig.set_pose(HeroRig.Pose.JUMP)

	# gravity
	if not on_ground:
		vy += GRAVITY * delta
		position.y += vy * delta
		if position.y >= Game.GROUND_Y:
			position.y = Game.GROUND_Y
			on_ground = true
			vy = 0.0
			land_t = LAND_TIME
			sfx.emit("land")
	else:
		position.y = Game.GROUND_Y
		vy = 0.0

	# dodge
	if want_dodge and dodge_t <= 0.0 and stamina >= DODGE_COST and hurt_t <= 0.0:
		dodge_t = DODGE_TIME
		dodge_dir = signf(move_x) if absf(move_x) > 0.2 else facing
		if absf(move_x) > 0.2:
			facing = dodge_dir
		stamina = maxf(0.0, stamina - DODGE_COST)
		_stamina_delay = 0.55
		sfx.emit("dodge")
		if rig != null:
			rig.set_pose(HeroRig.Pose.DODGE)

	# attack
	if want_attack and attack_t <= 0.0 and dodge_t <= 0.0 and hurt_t <= 0.0 and stamina >= ATTACK_COST:
		attack_t = ATTACK_TIME
		attack_hit_done = false
		stamina = maxf(0.0, stamina - ATTACK_COST)
		_stamina_delay = 0.6
		_attack_dir_y = 0.0 if external_move.y == 0.0 else signf(external_move.y)
		if absf(move_x) > 0.2:
			facing = signf(move_x)
		sfx.emit("slash")
		attack_started.emit()
		if rig != null:
			rig.set_pose(HeroRig.Pose.SLASH, 0.0, _attack_dir_y)
	if attack_t > 0.0:
		attack_t -= delta
		if not attack_hit_done and attack_t <= ATTACK_TIME - ATTACK_HIT_T:
			attack_hit_done = true
			_resolve_attack()

	# interact
	if want_interact:
		interact_requested.emit()

	# hurt recovery
	if hurt_t > 0.0:
		hurt_t -= delta

	if land_t > 0.0:
		land_t -= delta

	position.x += vx * delta
	_update_foot_pose(delta)


func _update_foot_pose(_delta: float) -> void:
	if rig == null:
		return
	rig.facing = facing
	if hurt_t > 0.0:
		rig.set_pose(HeroRig.Pose.HURT)
	elif attack_t > 0.0:
		rig.set_pose(HeroRig.Pose.SLASH, 0.0, _attack_dir_y)
	elif dodge_t > 0.0:
		rig.set_pose(HeroRig.Pose.DODGE)
	elif not on_ground:
		rig.set_pose(HeroRig.Pose.JUMP)
	elif absf(vx) > 275.0:
		rig.set_pose(HeroRig.Pose.RUN, absf(vx))
	elif absf(vx) > 22.0:
		rig.set_pose(HeroRig.Pose.WALK, absf(vx))
	else:
		rig.set_pose(HeroRig.Pose.IDLE)

	# footsteps
	if on_ground and absf(vx) > 40.0 and dodge_t <= 0.0:
		_step_t -= absf(vx) * _delta * 0.004
		if _step_t <= 0.0:
			_step_t = 1.0
			sfx.emit("step_%d" % (1 + randi() % 3))


func _resolve_attack() -> void:
	var d: Dictionary = Game.char_data(char_id)
	var base_dmg := 22.0 * dmg_mult
	var dir_y := _attack_dir_y
	var hits := 0
	for foe in get_tree().get_nodes_in_group("ink_spirits"):
		if not is_instance_valid(foe) or not foe.has_method("take_hit"):
			continue
		if not foe.is_alive():
			continue
		var dvec: Vector2 = foe.position - position
		# must be on the swinging side, regardless of facing sign (slash arcs both ways from the body)
		if absf(dvec.x) <= ATTACK_RANGE and signf(dvec.x) * facing >= -0.15:
			if dir_y == 0.0 or signf(dvec.y) >= 0.0:
				foe.take_hit(base_dmg, position.x)
				hits += 1
	if hits > 0:
		_hitstop = 0.055
		sfx.emit("hit")
		hit_landed.emit(hits)


# ------------------------------------------------------------------ horse riding
func _tick_ride(delta: float, move_x: float, gallop: bool, want_jump: bool, want_attack: bool, want_dodge: bool, want_interact: bool) -> void:
	if horse == null or not is_instance_valid(horse):
		mounted = false
		return
	# dismount (interact / dodge)
	if (want_interact or want_dodge) and mount_cooldown <= 0.0:
		_dismount()
		return
	# Dismount with jump only when nearly stopped
	if want_jump and absf(horse.speed) < 40.0 and mount_cooldown <= 0.0:
		_dismount()
		return
	if want_jump and absf(horse.speed) >= 40.0:
		horse.rear()
		sfx.emit("horse_whinny")
	# attack from horseback: ride-by slash
	if want_attack and attack_t <= 0.0 and stamina >= 8.0:
		attack_t = ATTACK_TIME
		attack_hit_done = false
		_attack_dir_y = 0.0
		stamina = maxf(0.0, stamina - 8.0)
		sfx.emit("slash")
		attack_started.emit()
		if rig != null:
			rig.set_pose(HeroRig.Pose.SLASH)
	if attack_t > 0.0:
		attack_t -= delta
		if not attack_hit_done and attack_t <= ATTACK_TIME - ATTACK_HIT_T:
			attack_hit_done = true
			_resolve_attack()

	# steering: move_x relative to horse facing
	var hf: float = horse.facing
	var turn := move_x * hf    # +1 means "same direction as horse" (accelerate)
	horse.tick(delta, move_x, gallop, turn)
	facing = hf
	position.x = horse.position.x
	# smooth vertical bob is handled by rig offset; keep player rooted on ground
	position.y = 0.0

	if rig != null:
		rig.is_mounted = true
		rig.facing = facing
		if attack_t > 0.0:
			rig.set_pose(HeroRig.Pose.SLASH, 0.0, 0.0)
		else:
			rig.set_pose(HeroRig.Pose.RIDE, absf(horse.speed))
	stats_changed.emit()


func try_mount(h: Node2D) -> bool:
	if mounted or h == null or not is_instance_valid(h) or mount_cooldown > 0.0:
		return false
	var dx: float = absf(h.position.x - position.x)
	if dx > 150.0:
		return false
	horse = h
	mounted = true
	horse.mount(self)
	mount_cooldown = 0.3
	facing = horse.facing
	position.x = horse.position.x
	if rig != null:
		rig.is_mounted = true
	sfx.emit("horse_whinny")
	mount_changed.emit(true)
	return true


func _dismount() -> void:
	if not mounted:
		return
	mounted = false
	mount_cooldown = 0.35
	if horse != null and is_instance_valid(horse):
		horse.dismount()
		# step off to the side of the horse
		position.x = clampf(horse.position.x - horse.facing * 76.0, BOUNDS.x, BOUNDS.y)
	if rig != null:
		rig.is_mounted = false
		rig.set_pose(HeroRig.Pose.IDLE)
	mount_changed.emit(false)


func nearest_horse() -> Node2D:
	if horse != null and is_instance_valid(horse) and not mounted and absf(horse.position.x - position.x) <= 150.0:
		return horse
	return null


# ------------------------------------------------------------------ combat damage
func take_damage(amount: float, from_x: float) -> void:
	if dead or is_invulnerable():
		return
	hp = maxf(0.0, hp - amount)
	hurt_t = 0.34
	invuln_t = 0.9
	_flash = 1.0
	# knockback away from source
	var dir := signf(position.x - from_x)
	if dir == 0.0:
		dir = -facing
	vx = dir * 260.0
	if mounted and horse != null:
		horse.speed *= 0.4
	if rig != null:
		rig.tint_flash = 1.0
		rig.set_pose(HeroRig.Pose.HURT)
	sfx.emit("hurt")
	stats_changed.emit()
	if hp <= 0.0:
		dead = true
		mounted = false
		if horse != null and is_instance_valid(horse):
			horse.dismount()
		died.emit()


func heal(amount: float) -> void:
	hp = minf(max_hp, hp + amount)
	stats_changed.emit()


func restore_stamina() -> void:
	stamina = max_stamina
	stats_changed.emit()


func _draw() -> void:
	if invuln_t > 0.0 and not dead and dodge_t <= 0.0:
		# blink outline ring during invulnerability
		var a := 0.25 + 0.25 * sin(Time.get_ticks_msec() * 0.02)
		draw_arc(Vector2(0, -86), 62.0, 0.0, TAU, 28, Color(0.95, 0.9, 0.84, a), 2.0, true)
