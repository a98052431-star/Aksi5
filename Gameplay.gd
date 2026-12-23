extends Node2D
## Gameplay orchestrator: builds the 2.5D world, wires hero / horse / ink spirits,
## camera, HUD, touch controls, and runs the data-driven mission state machine.

const MissionDB := preload("res://scripts/missions/MissionDB.gd")
const PlayerScript := preload("res://scripts/player/Player.gd")
const HorseScript := preload("res://scripts/horse/Horse.gd")
const InkSpiritScript := preload("res://scripts/combat/InkSpirit.gd")
const BackdropScript := preload("res://scripts/world/Backdrop.gd")
const CameraRigScript := preload("res://scripts/core/CameraRig.gd")
const HUDScript := preload("res://scripts/ui/HUD.gd")
const TouchScript := preload("res://scripts/ui/TouchControls.gd")
const PauseScript := preload("res://scripts/ui/PauseMenu.gd")
const ShrineScript := preload("res://scripts/world/ShrineMarker.gd")
const ENV := "res://assets/environments/"

## Horizontal zone → location name key (HUD location label)
const ZONES := [
	{"from": 0.0, "key": "loc_village"},
	{"from": 900.0, "key": "loc_bamboo"},
	{"from": 1900.0, "key": "loc_temple"},
	{"from": 2900.0, "key": "loc_bridge"},
	{"from": 3900.0, "key": "loc_castle"},
]
const SHRINE_X := [430.0, 2650.0]
const FONT := preload("res://scripts/ui/UiKit.gd")

var mission: Dictionary = {}
var mission_id: String = "m1"
var state: String = "playing"        # playing | paused | complete | dead
var backdrop: CanvasLayer
var cam: Camera2D
var player: Node2D
var horse: Node2D
var hud: Control
var touch: Control
var pause_menu: CanvasLayer
var ground: Sprite2D
var world: Node2D
var shrines: Array = []
var spirits: Array = []
var _zone_key: String = "loc_village"
var _tut: Dictionary = {}
var _mission_t: float = 0.0
var _foe_total: int = 0
var _foe_dead: int = 0
var _ride_start_dist: float = 0.0
var _ride_done: bool = false
var _interact_cd: float = 0.0
var _toast_cd: float = 0.0
var _flash: ColorRect
var _overlay: CanvasLayer
var _overlay_root: Control
var _music_mode: String = ""
var _hint_delay: float = 0.0
var _pause_request_pending: bool = false
var _finished: bool = false


func _ready() -> void:
	Game.session = {"foes": 0, "horse_distance": 0.0, "time": 0.0}
	var req := str(Game.pending_params.get("mission", ""))
	if req != "" and MissionDB.MISSIONS.has(req):
		Game.mission_id = req
	mission = Game.current_mission()
	mission_id = Game.mission_id
	_build_world()
	_build_ui()
	_spawn_mission()
	_connect_signals()
	Audio.play_music("music_explore", 1.2)
	Audio.play_ambience("wind_loop", 1.5)
	if Router.back_pressed.is_connected(_on_back) == false:
		Router.back_pressed.connect(_on_back)
	if Game.smoke_test:
		# leave the scene runnable; the smoke script drives the tree.
		pass
	_update_objective()


# ------------------------------------------------------------------ world
func _build_world() -> void:
	world = Node2D.new()
	world.name = "World"
	add_child(world)

	# parallax painting behind the world plane
	backdrop = BackdropScript.new()
	add_child(backdrop)

	# ground plane (tiled, world-space)
	ground = Sprite2D.new()
	var gtex: Texture2D = load(ENV + "ground.png")
	ground.texture = gtex
	ground.centered = false
	ground.region_enabled = true
	ground.region_rect = Rect2(0, 0, Game.WORLD_WIDTH + 200.0, gtex.get_height())
	ground.position = Vector2(-100.0, -34.0)
	ground.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	world.add_child(ground)

	# distant world-space silhouette strip for extra mid parallax (tinted)
	var mid := Sprite2D.new()
	mid.texture = load(ENV + "forest_dark.png")
	mid.centered = false
	mid.region_enabled = true
	mid.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	mid.region_rect = Rect2(0, 0, Game.WORLD_WIDTH + 400.0, mid.texture.get_height())
	mid.position = Vector2(-200.0, -420.0)
	mid.modulate = Color(1, 1, 1, 0.35)
	mid.z_index = -5
	world.add_child(mid)

	# shrines
	for sx in SHRINE_X:
		var s: Node2D = ShrineScript.new()
		s.position = Vector2(sx, 0)
		s.z_index = -1
		world.add_child(s)
		shrines.append(s)

	# horse
	horse = HorseScript.new()
	horse.position = Vector2(520, 0)
	horse.z_index = -1
	world.add_child(horse)
	horse.noise.connect(_on_horse_noise)

	# player
	player = PlayerScript.new()
	player.position = Vector2(260, 0)
	player.z_index = 1
	world.add_child(player)
	player.apply_character(Game.selected_character)
	player.horse = horse

	# camera
	cam = CameraRigScript.new()
	cam.target = player
	cam.world_bounds = Vector2(0.0, Game.WORLD_WIDTH)
	add_child(cam)
	cam.snap_to_target()


func _build_ui() -> void:
	_flash = ColorRect.new()
	_flash.color = Color(0.75, 0.08, 0.12, 0.0)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fl := CanvasLayer.new()
	fl.layer = 5
	add_child(fl)
	fl.add_child(_flash)

	hud = HUDScript.new()
	var hl := CanvasLayer.new()
	hl.layer = 6
	add_child(hl)
	hl.add_child(hud)
	hud.attach(player, horse)
	hud.set_mission(mission)
	hud.set_location(_zone_key)

	touch = TouchScript.new()
	var tl := CanvasLayer.new()
	tl.layer = 7
	add_child(tl)
	tl.add_child(touch)
	touch.move_changed.connect(_on_touch_move)
	touch.action_pressed.connect(_on_touch_action)
	hud.pause_requested.connect(_request_pause)

	pause_menu = PauseScript.new()
	add_child(pause_menu)
	pause_menu.resume_requested.connect(_resume)
	pause_menu.restart_requested.connect(_restart)
	pause_menu.settings_requested.connect(_open_settings)
	pause_menu.quit_to_map_requested.connect(_quit_to_map)
	pause_menu.quit_to_menu_requested.connect(_quit_to_menu)


func _spawn_mission() -> void:
	var sp: Dictionary = mission.get("spawn", {})
	var ppos: Vector2 = sp.get("player", Vector2(260, 0))
	var hpos: Vector2 = sp.get("horse", Vector2(520, 0))
	player.reset_at(ppos)
	if not Game.smoke_test:
		var saved = Game.slot().get("position", null)
		if typeof(saved) == TYPE_ARRAY and saved.size() == 2 and float(saved[0]) > 0.0:
			ppos = Vector2(float(saved[0]), 0.0)
			player.position = ppos
	horse.position = Vector2(hpos.x, 0)
	horse.set_facing(1.0)
	cam.snap_to_target()
	_zone_key = _zone_for_x(player.position.x)
	hud.set_location(_zone_key)

	# foes
	var foes: Array = mission.get("foes", [])
	if mission_id == "m1":
		foes = [1420.0]
	for fx in foes:
		_spawn_spirit(float(fx))
	_foe_total = spirits.size()
	_foe_dead = 0
	_ride_start_dist = horse.distance_travelled
	_ride_done = false
	_tut = {"move": false, "jump": false, "ride": false, "smash": false}
	_mission_t = 0.0
	_update_objective()


func _spawn_spirit(x: float) -> void:
	var s: Node2D = InkSpiritScript.new()
	s.z_index = 0
	add_child(s)
	s.setup(x, player, 1.0)
	s.defeated.connect(_on_spirit_defeated)
	s.struck.connect(_on_spirit_struck)
	spirits.append(s)


func _connect_signals() -> void:
	player.died.connect(_on_player_died)
	player.stats_changed.connect(_on_stats)
	player.sfx.connect(_on_player_sfx)
	player.hit_landed.connect(_on_hit_landed)
	player.attack_started.connect(_on_attack_started)
	player.mount_changed.connect(_on_mount_changed)
	player.interact_requested.connect(_on_interact)


# ------------------------------------------------------------------ loop
func _process(delta: float) -> void:
	if get_tree().paused:
		return
	_mission_t += delta
	Game.session["time"] = _mission_t
	if state == "playing":
		_tick_mission(delta)
	if _interact_cd > 0.0:
		_interact_cd -= delta
	_update_camera_and_backdrop(delta)
	_update_prompt()
	_update_hud_bits(delta)


func _update_camera_and_backdrop(delta: float) -> void:
	var spd: float = absf(player.vx) if not player.is_mounted() else absf(horse.speed)
	backdrop.update_camera(cam.global_position.x, delta, spd)
	backdrop.set_speed_boost(1.0 if player.is_mounted() and spd > 320.0 else (0.45 if player.is_mounted() and spd > 120.0 else 0.0))
	# look-ahead in facing direction so the player sees more of the road ahead
	var look: float = clampf(spd * 0.32, 0.0, 190.0) * player.facing
	cam.look_ahead = lerpf(cam.look_ahead, look, 1.0 - exp(-delta * 2.4))
	cam.add_trauma(0.0)
	cam.zoom_multiplier = 1.0


func _update_prompt() -> void:
	var text := ""
	var show := false
	if state == "playing" and not player.dead:
		if player.is_mounted():
			show = true
			text = Loc.t("prompt_dismount")
			if horse != null and absf(horse.speed) < 30.0:
				text = Loc.t("prompt_dismount_still")
		else:
			var h: Node2D = player.nearest_horse()
			if h != null:
				show = true
				text = Loc.t("prompt_mount")
			else:
				for s in shrines:
					if absf(player.position.x - s.position.x) < 96.0:
						show = true
						text = Loc.t("prompt_shrine")
						break
	hud.show_prompt = show
	hud.prompt_text = text
	hud._lbl_prompt.visible = show
	if show:
		var pw: float = clampf(hud._lbl_prompt.get_minimum_size().x + 84.0, 240.0, hud.size.x * 0.62)
		hud._lbl_prompt.size = Vector2(pw, 40.0)
		hud._lbl_prompt.position = Vector2((hud.size.x - pw) * 0.5, hud.size.y - 208.0)


func _update_hud_bits(delta: float) -> void:
	if horse != null and is_instance_valid(horse) and player != null:
		if player.is_mounted():
			match horse.get_gait_name():
				"gallop": hud.horse_hint = Loc.t("horse_gallop")
				"trot": hud.horse_hint = Loc.t("horse_trot")
				"walk": hud.horse_hint = Loc.t("horse_walk")
				_: hud.horse_hint = Loc.t("horse_idle")
		else:
			hud.horse_hint = ""
		hud._lbl_horse.text = hud.horse_hint

	# damage / hurt vignette flash
	if _flash.color.a > 0.0:
		_flash.color.a = maxf(0.0, _flash.color.a - delta * 2.4)
	# location zone
	var zk := _zone_for_x(player.position.x)
	if zk != _zone_key:
		_zone_key = zk
		hud.set_location(zk)
	# music mood: combat tracks when spirits are close
	var nearest: float = 99999.0
	for s in spirits:
		if is_instance_valid(s) and s.is_alive():
			nearest = minf(nearest, absf(s.position.x - player.position.x))
	var want := "music_explore"
	if nearest < 620.0:
		want = "music_combat"
	if want != _music_mode:
		_music_mode = want
		Audio.play_music(want, 1.0)


func _zone_for_x(x: float) -> String:
	var key := "loc_village"
	for z in ZONES:
		if x >= float(z["from"]):
			key = str(z["key"])
	return key


# ------------------------------------------------------------------ mission logic
func _tick_mission(_delta: float) -> void:
	match mission_id:
		"m1":
			if not _tut["move"] and player.position.x > 330.0:
				_tut["move"] = true
				hud.toast(Loc.t("tut_move_done"))
				Audio.play_sfx("notify", 0.02, -4.0)
			if not _tut["jump"] and not player.on_ground:
				_tut["jump"] = true
			if not _tut["ride"] and player.is_mounted() and absf(horse.position.x - 520.0) > 160.0:
				_tut["ride"] = true
				hud.toast(Loc.t("tut_ride_done"))
				Audio.play_sfx("notify", 0.02, -4.0)
			if not _tut["smash"] and _foe_dead >= 1:
				_tut["smash"] = true
			if _tut["move"] and _tut["jump"] and _tut["ride"] and _tut["smash"]:
				_complete_mission()
		"m2":
			if _foe_total > 0 and _foe_dead >= _foe_total:
				_complete_mission()
		"m3":
			var dist: float = horse.distance_travelled - _ride_start_dist
			if not _ride_done and dist >= float(mission.get("target_distance", 900.0)):
				_ride_done = true
				_complete_mission()
		_:
			pass
	_update_objective()


func _update_objective() -> void:
	var text := ""
	var prog := 0.0
	match mission_id:
		"m1":
			if not _tut.get("move", false):
				text = Loc.t("tut_move")
				prog = clampf((player.position.x - 200.0) / 130.0, 0.0, 1.0)
			elif not _tut.get("jump", false):
				text = Loc.t("tut_jump")
				prog = 0.0
			elif not _tut.get("ride", false):
				text = Loc.t("tut_ride")
				prog = clampf(absf(horse.position.x - 520.0) / 160.0, 0.0, 1.0)
			elif not _tut.get("smash", false):
				text = Loc.t("tut_smash")
				prog = 0.0
			else:
				text = Loc.t("m1_objective")
				prog = 1.0
		"m2":
			text = Loc.t("m2_objective_progress", [_foe_dead, _foe_total])
			prog = float(_foe_dead) / maxf(1.0, float(_foe_total))
		"m3":
			var dist: float = horse.distance_travelled - _ride_start_dist
			var target: float = float(mission.get("target_distance", 900.0))
			text = Loc.t("m3_objective_progress", [int(clampf(dist, 0.0, target)), int(target)])
			prog = clampf(dist / target, 0.0, 1.0)
		_:
			text = Loc.t(str(mission.get("objective_key", "m1_objective")))
			prog = 0.0
	hud.set_objective(text, prog)


# ------------------------------------------------------------------ events
func _on_touch_move(v: Vector2) -> void:
	var sens: float = float(SaveSys.settings.get("sensitivity", 1.0))
	player.external_move = Vector2(clampf(v.x * sens, -1.0, 1.0), clampf(v.y * sens, -1.0, 1.0))


func _on_touch_action(action: String) -> void:
	if state != "playing":
		return
	if action == "mount":
		_on_interact()
	else:
		player.queue_action(action)


func _on_player_sfx(name: String) -> void:
	Audio.play_sfx(name, 0.06, -2.0)


func _on_attack_started() -> void:
	pass


func _on_hit_landed(hits: int) -> void:
	cam.add_trauma(0.22 + 0.06 * hits)


func _on_spirit_struck(_s: Node2D, _dmg: float) -> void:
	cam.add_trauma(0.24)


func _on_spirit_defeated(_s: Node2D) -> void:
	_foe_dead += 1
	Game.session["foes"] = _foe_dead
	Audio.play_sfx("enemy_down", 0.05, 0.0)
	cam.add_trauma(0.34)
	player.restore_stamina()
	hud.toast(Loc.t("toast_spirit_cleared"))
	_update_objective()


func _on_stats() -> void:
	if player != null and player.hp_frac() < 0.35 and _toast_cd <= 0.0:
		_toast_cd = 14.0
	if _toast_cd > 0.0:
		_toast_cd -= get_process_delta_time()


func _on_player_died() -> void:
	if state == "dead" or state == "complete":
		return
	state = "dead"
	touch.set_enabled(false)
	Audio.play_sting("sting_defeat")
	Audio.stop_music(0.5)
	_show_game_over()


func _on_horse_noise(name: String) -> void:
	Audio.play_sfx(name, 0.06, -3.0 if name.begins_with("horse") else -9.0)


func _on_mount_changed(m: bool) -> void:
	touch.set_riding(m)
	cam.set_ride_mode(m, 0.9)
	Audio.play_sfx("interact", 0.02, -3.0)
	if m:
		Audio.play_sfx("horse_whinny", 0.04, -4.0)
		hud.toast(Loc.t("toast_mounted"))
	_update_objective()


func _on_interact() -> void:
	if state != "playing" or _interact_cd > 0.0:
		return
	if player.is_mounted():
		_interact_cd = 0.1
		player._dismount()
		return
	# 1) nearest horse
	var h: Node2D = player.nearest_horse()
	if h != null:
		if player.try_mount(h):
			_interact_cd = 0.2
		return
	# 2) shrine: save & restore
	for s in shrines:
		if absf(player.position.x - s.position.x) < 96.0:
			_interact_cd = 0.4
			player.heal(player.max_hp)
			player.restore_stamina()
			Game.save_checkpoint(mission_id, player.position)
			Audio.play_sfx("interact", 0.02, -2.0)
			hud.toast(Loc.t("toast_saved"))
			_spawn_ink_burst(s.position + Vector2(0, -90), Color(0.71, 0.07, 0.125, 0.9))
			return


func _request_pause() -> void:
	if state != "playing" or pause_menu.is_open():
		return
	state = "paused"
	touch.set_enabled(false)
	pause_menu.open()
	Audio.stop_ambience(0.3)


func _resume() -> void:
	pause_menu.close()
	state = "playing"
	touch.set_enabled(true)
	Audio.play_ambience("wind_loop", 0.6)


func _restart() -> void:
	pause_menu.close()
	get_tree().paused = false
	_cleanup_and_goto("gameplay", {"mission": mission_id})


func _open_settings() -> void:
	pause_menu.close()
	get_tree().paused = false
	Router.goto("settings", {"from": "gameplay", "mission": mission_id})


func _quit_to_map() -> void:
	pause_menu.close()
	get_tree().paused = false
	if player != null and state == "playing":
		Game.save_checkpoint(mission_id, player.position)
	Router.goto("map")


func _quit_to_menu() -> void:
	pause_menu.close()
	get_tree().paused = false
	if player != null and state == "playing":
		Game.save_checkpoint(mission_id, player.position)
	Router.goto("menu")


func _on_back() -> void:
	if state == "paused":
		Audio.ui_back()
		_resume()
	elif state == "playing":
		_request_pause()
	elif state == "complete":
		_overlay_continue()
	elif state == "dead":
		_overlay_retry()


# ------------------------------------------------------------------ completion / retry overlays
func _complete_mission() -> void:
	if state == "complete" or _finished:
		return
	_finished = true
	state = "complete"
	touch.set_enabled(false)
	Audio.stop_music(0.6)
	Audio.play_sting("sting_victory")
	Audio.stop_ambience(0.6)
	Game.record_mission(mission_id, {
		"time": _mission_t, "foes": _foe_dead, "hp": player.hp_frac(),
	})
	_show_complete()


func _make_overlay(title: String, sub: String, btn_label: String, accent: Color, on_btn: Callable, secondary := "", on_secondary := Callable()) -> void:
	_overlay = CanvasLayer.new()
	_overlay.layer = 40
	_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_overlay)
	_overlay_root = Control.new()
	_overlay_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.add_child(_overlay_root)

	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.03, 0.035, 0.82)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay_root.add_child(dim)

	var card := Panel.new()
	card.add_theme_stylebox_override("panel", FONT.paper_card_style(0.97))
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.custom_minimum_size = Vector2(640, 430)
	card.size = Vector2(640, 430)
	card.position = Vector2(320, 145)
	_overlay_root.add_child(card)

	var seal := TextureRect.new()
	seal.texture = load("res://assets/ui/seal.png")
	seal.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	seal.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	seal.position = Vector2(284, -46)
	seal.size = Vector2(72, 72)
	card.add_child(seal)

	var t := Label.new()
	t.text = title
	t.add_theme_font_override("font", Loc.font(true))
	t.add_theme_font_size_override("font_size", 46)
	t.add_theme_color_override("font_color", Color(0.09, 0.09, 0.10))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.position = Vector2(40, 44)
	t.size = Vector2(560, 62)
	card.add_child(t)

	var line := TextureRect.new()
	line.texture = load("res://assets/ui/brush_line.png")
	line.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	line.stretch_mode = TextureRect.STRETCH_SCALE
	line.modulate = Color(accent.r, accent.g, accent.b, 0.9)
	line.position = Vector2(160, 110)
	line.size = Vector2(320, 18)
	card.add_child(line)

	var s := Label.new()
	s.text = sub
	s.add_theme_font_override("font", Loc.font(false))
	s.add_theme_font_size_override("font_size", 22)
	s.add_theme_color_override("font_color", Color(0.16, 0.16, 0.17))
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	s.position = Vector2(56, 144)
	s.size = Vector2(528, 130)
	s.layout_direction = Control.LAYOUT_DIRECTION_RTL if Loc.is_rtl() else Control.LAYOUT_DIRECTION_LTR
	card.add_child(s)

	var b := Button.new()
	b.text = btn_label
	FONT.style_button(b, true, 26)
	b.position = Vector2(170, 300)
	b.size = Vector2(300, 64)
	b.pressed.connect(func() -> void:
		Audio.ui_confirm()
		on_btn.call())
	card.add_child(b)

	if secondary != "":
		var b2 := Button.new()
		b2.text = secondary
		FONT.style_button(b2, false, 22)
		b2.position = Vector2(170, 372)
		b2.size = Vector2(300, 52)
		b2.pressed.connect(func() -> void:
			Audio.ui_back()
			on_secondary.call())
		card.add_child(b2)
	if Loc.is_rtl():
		t.layout_direction = Control.LAYOUT_DIRECTION_RTL
		b.layout_direction = Control.LAYOUT_DIRECTION_RTL


func _show_complete() -> void:
	var stats := Loc.t("complete_stats", [Game.format_time(_mission_t), _foe_dead, int(player.hp_frac() * 100.0)])
	_make_overlay(Loc.t("complete_title"), Loc.t("complete_reward") + "\n" + stats, Loc.t("btn_continue"), Game.RED, _overlay_continue, Loc.t("btn_map"), _overlay_map)
	_spawn_ink_burst(player.position + Vector2(0, -100), Color(0.71, 0.07, 0.125, 0.85))


func _show_game_over() -> void:
	_make_overlay(Loc.t("gameover_title"), Loc.t("gameover_body"), Loc.t("btn_retry"), Game.RED, _overlay_retry, Loc.t("btn_menu"), _overlay_menu)


func _overlay_continue() -> void:
	if _overlay != null:
		_overlay.queue_free()
		_overlay = null
	_cleanup_and_goto("map")


func _overlay_map() -> void:
	if _overlay != null:
		_overlay.queue_free()
		_overlay = null
	_cleanup_and_goto("map")


func _overlay_retry() -> void:
	if _overlay != null:
		_overlay.queue_free()
		_overlay = null
	_cleanup_and_goto("gameplay")


func _overlay_menu() -> void:
	if _overlay != null:
		_overlay.queue_free()
		_overlay = null
	_cleanup_and_goto("menu")


func _cleanup_and_goto(key: String, params := {}) -> void:
	state = "playing"
	_finished = false
	get_tree().paused = false
	Audio.stop_ambience(0.3)
	if touch != null:
		touch.set_enabled(true)
	if Router.back_pressed.is_connected(_on_back):
		Router.back_pressed.disconnect(_on_back)
	Router.goto(key, params)


# ------------------------------------------------------------------ ink burst FX
func _spawn_ink_burst(at: Vector2, col: Color) -> void:
	var holder := Node2D.new()
	holder.position = at
	holder.z_index = 3
	add_child(holder)
	var tex: Texture2D = load("res://assets/ui/ink_splash.png")
	for i in range(3):
		var s := Sprite2D.new()
		s.texture = tex
		s.modulate = col
		s.scale = Vector2(0.3, 0.3)
		s.rotation = randf() * TAU
		holder.add_child(s)
		var t := create_tween().set_parallel(true)
		t.tween_property(s, "scale", Vector2(1.25 + i * 0.25, 1.25 + i * 0.25), 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		t.tween_property(s, "modulate:a", 0.0, 0.55).set_delay(0.05)
		t.chain().tween_callback(holder.queue_free)


func _exit_tree() -> void:
	if Router.back_pressed.is_connected(_on_back):
		Router.back_pressed.disconnect(_on_back)
	get_tree().paused = false
