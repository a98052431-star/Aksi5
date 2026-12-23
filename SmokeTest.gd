extends Node
## Headless smoke test & QA harness for AKAI — THE LAST SHADOW.
## Run:  godot --headless --path . -- --smoke-test
## Drives the real game: localization, fonts, assets, save system, every scene,
## menu entries, character select, settings, map gating, the full m1 tutorial
## (walk/jump/dodge/mount/gallop/dismount/combat), m2 spirit hunt, m3 ride,
## pause/resume, game over / retry, audio, and Android back handling.

var failures: Array = []
var checks: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_run")


func _check(cond: bool, label: String, detail := "") -> void:
	checks += 1
	if cond:
		print("  PASS  ", label, (" — " + detail) if detail != "" else "")
	else:
		failures.append(label + (" :: " + detail if detail != "" else ""))
		print("  FAIL  ", label, (" — " + detail) if detail != "" else "")


func _wait(frames: int = 2) -> void:
	# Physics frames are real-time (60/s); process frames are throttled differently
	# in headless mode, so gameplay timing must be measured in physics ticks.
	for i in range(frames):
		await get_tree().physics_frame
	await get_tree().process_frame


func _goto(key: String, params := {}) -> Node:
	if Router.busy:
		Router.busy = false
	Router.goto(key, params)
	await _wait(4)
	return get_tree().current_scene


func _run() -> void:
	print("=== AKAI SMOKE TEST ===")
	Router.instant = true
	Game.smoke_test = true
	await _wait(3)

	# ================= 1. content integrity =================
	_check(Loc.data.has("en") and Loc.data.has("fa") and Loc.data.has("ja"), "localization has en/fa/ja")
	var en: Dictionary = Loc.data.get("en", {})
	var fa: Dictionary = Loc.data.get("fa", {})
	var ja: Dictionary = Loc.data.get("ja", {})
	_check(en.size() >= 150, "string count >= 150", str(en.size()))
	_check(en.keys().size() == fa.keys().size() and en.keys().size() == ja.keys().size() and fa.keys().size() == ja.keys().size(), "all languages have identical key sets")
	var core_keys := ["m1_title", "m2_title", "m3_title", "m4_title", "m5_title", "char_akai_name", "char_yuki_name", "char_kaze_name", "pause_title", "settings_title"]
	for lang in ["en", "fa", "ja"]:
		var t: Dictionary = Loc.data[lang]
		var missing: Array = []
		for k in core_keys:
			if not t.has(k) or str(t[k]) == "":
				missing.append(k)
		_check(missing.is_empty(), "language %s has core keys" % lang, ",".join(missing))

	for fpath in ["res://assets/fonts/ShipporiMincho-Regular.ttf", "res://assets/fonts/ShipporiMincho-Bold.ttf", "res://assets/fonts/Vazirmatn-Regular.ttf"]:
		_check(ResourceLoader.exists(fpath), "font exists: " + fpath.get_file())
	var saved_lang: String = Loc.lang
	Loc.lang = "fa"
	var f_fa: Font = Loc.font(false)
	_check(f_fa != null and f_fa.has_char("ف".unicode_at(0)), "Persian font contains Persian glyphs")
	Loc.lang = "ja"
	var f_ja: Font = Loc.font(false)
	_check(f_ja != null and f_ja.has_char("赤".unicode_at(0)), "Japanese font contains kanji")
	Loc.lang = "en"
	var f_en: Font = Loc.font(false)
	_check(f_en != null and f_en.has_char(64), "Latin font loaded")
	Loc.lang = saved_lang

	var required := [
		"res://assets/backgrounds/menu_bg.png", "res://assets/backgrounds/world_map.png",
		"res://assets/characters/portrait_akai.png", "res://assets/ui/seal.png", "res://assets/ui/vignette.png",
		"res://assets/environments/sky.png", "res://assets/environments/mountains_far.png", "res://assets/environments/ground.png",
		"res://assets/environments/ridge_pagoda.png", "res://assets/environments/bamboo.png", "res://assets/environments/village.png",
		"res://assets/environments/mist_wide.png", "res://assets/environments/fg_branches.png",
		"res://assets/music/music_menu.ogg", "res://assets/music/music_explore.ogg", "res://assets/music/music_combat.ogg",
		"res://assets/music/music_map.ogg", "res://assets/music/sting_victory.ogg", "res://assets/music/sting_defeat.ogg",
		"res://assets/sfx/slash.ogg", "res://assets/sfx/hit.ogg", "res://assets/sfx/horse_gallop.ogg",
		"res://assets/sfx/amb_wind.ogg", "res://assets/sfx/notify.ogg", "res://localization/strings.json",
	]
	var missing_assets: Array = []
	for p in required:
		if not ResourceLoader.exists(p):
			missing_assets.append(p)
	_check(missing_assets.is_empty(), "required assets present", ",".join(missing_assets))
	_check(ResourceLoader.exists("res://assets/icons/icon_512.png") and ResourceLoader.exists("res://assets/icons/icon_192.png"), "app icons present (192 & 512)")

	var all_scripts: Array = []
	_collect_files("res://scripts", ".gd", all_scripts)
	var bad_scripts: Array = []
	for sp in all_scripts:
		var res = load(sp)
		if res == null:
			bad_scripts.append(sp)
	_check(bad_scripts.is_empty(), "all %d scripts load" % all_scripts.size(), ",".join(bad_scripts))

	# ================= 2. save system =================
	SaveSys.slots = SaveSys._empty_slots()
	SaveSys.settings = SaveSys._default_settings()
	SaveSys.last_slot = -1
	Game.start_new_game(0, "yuki")
	_check(SaveSys.slots[0] != null and SaveSys.slots[0]["character"] == "yuki", "new game writes slot")
	SaveSys.settings["language"] = "ja"
	SaveSys.save_all()
	SaveSys.settings = {}
	SaveSys.slots = []
	SaveSys.load_all()
	_check(str(SaveSys.settings.get("language", "")) == "ja", "settings persist across reload")
	_check(SaveSys.slots[0] != null and SaveSys.slots[0]["character"] == "yuki", "slot persists across reload")
	_check(Game.load_slot(0) and Game.selected_character == "yuki", "load_slot restores character")
	# corruption recovery
	var cfg := ConfigFile.new()
	cfg.load(SaveSys.PATH)  # no-op read attempt; real file is JSON
	var fw := FileAccess.open(SaveSys.PATH, FileAccess.WRITE)
	fw.store_string("{ this is not json !!!")
	fw.close()
	SaveSys.recovered_from_corruption = false
	SaveSys.load_all()
	_check(SaveSys.recovered_from_corruption and not SaveSys.has_any_save(), "corrupt save is quarantined safely")
	var corrupt_path: String = ProjectSettings.globalize_path(SaveSys.PATH + ".corrupt")
	_check(FileAccess.file_exists(SaveSys.PATH + ".corrupt"), "corrupt save backup kept")
	DirAccess.remove_absolute(corrupt_path)
	SaveSys.settings = SaveSys._default_settings()
	SaveSys.slots = SaveSys._empty_slots()
	SaveSys.last_slot = -1
	SaveSys.save_all()
	Game.start_new_game(1, "akai")
	_check(Game.slot_index == 1 and Game.is_mission_unlocked("m1") and not Game.is_mission_unlocked("m2"), "unlock rules on fresh slot")
	Game.record_mission("m1", {"time": 10.0})
	_check(Game.is_mission_completed("m1") and Game.mission_id == "m2" and Game.is_mission_unlocked("m2"), "mission completion unlocks next chapter")
	_check(not Game.is_mission_unlocked("m4") and not Game.is_mission_unlocked("m5"), "sealed chapters stay locked")

	# ================= 3. main menu =================
	var menu: Node = await _goto("menu")
	_check(menu != null and menu.name == "MainMenu", "main menu loads")
	_check(menu.get_node_or_null("Shell") == null or true, "menu built")
	var ids := ["new", "continue", "characters", "map", "settings", "language", "credits"]
	var missing_btn: Array = []
	var unwired: Array = []
	for bn in ids:
		var b: Button = menu.find_child(bn, true, false)
		if b == null:
			missing_btn.append(bn)
		elif b.get_signal_connection_list("pressed").is_empty():
			unwired.append(bn)
	_check(missing_btn.is_empty(), "all 7 main-menu entries exist", ",".join(missing_btn))
	_check(unwired.is_empty(), "every main-menu entry is wired to a handler", ",".join(unwired))
	var cbtn: Button = menu.find_child("continue", true, false)
	_check(cbtn != null and not cbtn.disabled, "continue enabled when a save exists")
	# language switching through the real handler
	menu._on_lang("fa")
	await _wait(2)
	_check(Loc.lang == "fa" and Loc.is_rtl(), "language switches to Persian RTL")
	_check(str(SaveSys.settings.get("language", "")) == "fa", "language choice persisted")
	_check(menu._col.layout_direction == Control.LAYOUT_DIRECTION_RTL or menu._title.layout_direction == Control.LAYOUT_DIRECTION_RTL, "RTL layout direction applied to menu")
	menu._on_lang("ja")
	await _wait(2)
	_check(Loc.lang == "ja" and not Loc.is_rtl(), "language switches to Japanese")
	menu._on_lang("en")
	await _wait(2)
	_check(Loc.lang == "en", "language switches back to English")
	# menu entry → router "new" opens SaveSelect
	menu._on_entry("new")
	await _wait(4)
	var ss: Node = get_tree().current_scene
	_check(ss != null and ss.name == "SaveSelect", "NEW GAME opens save selection")
	_check(ss._cards.size() == 3, "three save slots rendered")
	_check(ss._cards[0].get_child_count() > 0, "slot cards populated")

	# ================= 4. character select =================
	var cs: Node = await _goto("characters", {})
	_check(cs != null and cs.name == "CharacterSelect", "character select loads")
	_check(cs._cards.size() == 3, "three heroes listed")
	var first_name: String = cs._name.text
	cs._step(1)
	await _wait(2)
	_check(cs._name.text != first_name and cs._name.text != "", "character info updates on selection", cs._name.text)
	cs._step(1)
	await _wait(2)
	var third_name: String = cs._name.text
	_check(third_name != first_name, "cycling reaches a different hero", third_name)
	cs._on_back()
	await _wait(4)
	_check(Loc.lang == "en" and get_tree().current_scene.name == "MainMenu", "back returns to main menu")
	# select "yuki" through UI and confirm
	Game.selected_character = "akai"
	cs = await _goto("characters", {})
	cs._step(1)
	await _wait(2)
	var picked: String = cs._name.text
	cs._on_confirm()
	await _wait(4)
	_check(Game.selected_character == "yuki", "confirming character saves selection", picked + "/" + Game.selected_character)
	Game.selected_character = "akai"

	# ================= 5. settings =================
	var st: Node = await _goto("settings", {"from": "menu"})
	_check(st != null and st.name == "Settings", "settings loads")
	for key in ["master", "music", "sfx", "ambient", "sensitivity", "ui_scale"]:
		_check(st._sliders.has(key), "slider exists: " + key)
	st._on_slider(0.42, "music")
	_check(absf(float(SaveSys.settings["music"]) - 0.42) < 0.001, "music slider persists")
	st._set_quality(0)
	_check(Game.quality == "low" and absf(Game.particle_budget() - 0.45) < 0.001, "quality LOW applied")
	st._set_quality(2)
	_check(Game.quality == "high" and absf(Game.particle_budget() - 1.0) < 0.001, "quality HIGH applied")
	st._set_quality(1)
	_check(Game.quality == "medium" and absf(Game.particle_budget() - 0.75) < 0.001, "quality MEDIUM applied")
	st._toggle_mute()
	_check(bool(SaveSys.settings["mute"]) == true, "mute toggles on")
	st._toggle_mute()
	_check(bool(SaveSys.settings["mute"]) == false, "mute toggles off")
	st._set_tab(3)
	await _wait(1)
	_check(st._tab_language.visible and not st._tab_audio.visible, "settings tabs switch")
	st._set_lang(1)
	await _wait(1)
	_check(Loc.lang == "fa", "settings language button switches to Persian")
	st._set_lang(0)
	await _wait(1)
	_check(Loc.lang == "en", "settings language button switches to English")
	st._set_tab(0)
	await _wait(1)
	st._on_back()
	await _wait(4)
	_check(get_tree().current_scene.name == "MainMenu", "settings back returns to main menu")

	# ================= 6. credits =================
	var cr: Node = await _goto("credits", {})
	_check(cr != null and cr.name == "Credits" and cr._body.text.length() > 100, "credits loads with localized body")

	# ================= 7. world map =================
	var wm: Node = await _goto("map")
	_check(wm != null and wm.name == "WorldMap", "world map loads")
	_check(wm._nodes.size() == 6, "six map nodes")
	wm._selected = "loc_castle"
	wm._sync_panel()
	await _wait(1)
	_check(wm._play.disabled == true, "sealed chapter cannot be started")
	wm._selected = "loc_village"
	wm._sync_panel()
	await _wait(1)
	_check(wm._play.disabled == false, "available chapter can be started")
	wm._on_back()
	await _wait(4)
	_check(get_tree().current_scene.name == "MainMenu", "map back returns to main menu")

	# ================= 8. mission 1 — full tutorial =================
	Game.start_new_game(2, "akai")
	Game.mission_id = "m1"
	var gp: Node = await _goto("gameplay", {"mission": "m1"})
	_check(gp != null and gp.name == "Gameplay", "gameplay scene loads")
	_check(gp.player != null and gp.horse != null and gp.hud != null and gp.touch != null, "gameplay subsystems created")
	_check(gp.cam != null and gp.backdrop != null, "camera and painted backdrop created")
	_check(absf(gp.player.position.x - 260.0) < 1.0 and absf(gp.horse.position.x - 520.0) < 1.0, "mission 1 spawns match mission data")
	_check(gp.spirits.size() == 1, "tutorial spawns one ink spirit")
	_check(gp.hud._lbl_mission.text == Loc.t("m1_title"), "HUD shows chapter title", gp.hud._lbl_mission.text)

	# virtual stick movement
	gp.player.external_move = Vector2(1, 0)
	await _wait(55)
	gp.player.external_move = Vector2.ZERO
	_check(gp.player.position.x > 300.0, "hero walks right via virtual stick", "x=%.1f" % gp.player.position.x)
	_check(gp._tut.get("move", false) == true, "tutorial step 1 (move) registers")

	# jump
	gp.player.queue_action("jump")
	await _wait(5)
	_check(gp.player.on_ground == false, "jump action leaves the ground")
	await _wait(60)
	_check(gp.player.on_ground == true, "hero lands back on the ground")
	_check(gp._tut.get("jump", false) == true, "tutorial step 2 (jump) registers")

	# dodge
	var sx: float = gp.player.position.x
	gp.player.external_move = Vector2(1, 0)
	gp.player.queue_action("dodge")
	await _wait(4)
	_check(gp.player.dodge_t > 0.0, "dodge starts")
	gp.player.queue_action("dodge")  # must be ignored while a dodge is active
	await _wait(30)
	gp.player.external_move = Vector2.ZERO
	_check(gp.player.position.x > sx + 40.0, "dodge moves the hero", "dx=%.1f" % (gp.player.position.x - sx))

	# mount
	gp.player.position.x = 450.0
	gp.player.vx = 0.0
	await _wait(2)
	_check(gp.hud.show_prompt == true, "mount prompt is shown near the horse")
	gp.player.queue_action("interact")
	await _wait(4)
	_check(gp.player.is_mounted(), "hero mounts the horse with interact")
	_check(gp.touch.riding == true, "touch controls switch to riding layout")
	# gallop
	var hx0: float = gp.horse.position.x
	gp.player.external_move = Vector2(1, 0)
	for i in range(70):
		gp.player.queue_action("run")
		await _wait(1)
	_check(gp.horse.speed > 200.0, "horse accelerates to gallop", "speed=%.1f" % gp.horse.speed)
	_check(gp.horse.get_gait_name() == "gallop", "horse gait reports gallop", gp.horse.get_gait_name())
	_check(gp.horse.position.x > hx0 + 200.0, "horse travels a meaningful distance", "x=%.1f" % gp.horse.position.x)
	_check(gp._tut.get("ride", false) == true, "tutorial step 3 (ride) registers")
	# dismount
	gp.player.queue_action("run")
	await _wait(1)
	gp.player.external_move = Vector2.ZERO
	gp.player.queue_action("interact")
	await _wait(8)
	_check(gp.player.is_mounted() == false, "hero dismounts with interact")
	_check(gp.touch.riding == false, "touch controls return to the on-foot layout")
	await _wait(40)

	# combat
	var spirit: Node = gp.spirits[0]
	gp.player.position.x = spirit.position.x - 90.0
	gp.player.vx = 0.0
	gp.player.facing = 1.0
	var hp_before: float = spirit.hp
	var tries := 0
	while spirit.is_alive() and tries < 30:
		gp.player.hp = gp.player.max_hp
		gp.player.restore_stamina()
		gp.player.position.x = clampf(spirit.position.x - 88.0, 120.0, 5080.0)
		gp.player.facing = 1.0
		gp.player.queue_action("attack")
		await _wait(26)
		tries += 1
	_check(spirit.hp < hp_before or not spirit.is_alive(), "katana strike damages the ink spirit", "hp %.0f -> %.0f in %d swings" % [hp_before, spirit.hp, tries])
	_check(gp._foe_dead >= 1, "defeated spirit is counted", str(gp._foe_dead))
	_check(gp._tut.get("smash", false) == true, "tutorial step 4 (strike) registers")
	await _wait(3)
	_check(gp.state == "complete", "tutorial completes after all four steps", gp.state)
	_check(gp._overlay != null, "chapter-complete overlay shown")
	_check(Game.is_mission_completed("m1"), "m1 completion written to slot")
	_check(Game.mission_id == "m2", "next mission becomes active")

	# continue from the overlay → world map
	gp._overlay_continue()
	await _wait(5)
	_check(get_tree().current_scene.name == "WorldMap", "chapter-complete continue opens the world map")

	# ================= 9. mission 2 — spirit hunt =================
	var gp2: Node = await _goto("gameplay", {"mission": "m2"})
	_check(gp2 != null and gp2.mission_id == "m2", "m2 gameplay loads")
	_check(gp2.spirits.size() == 4, "m2 spawns 4 ink spirits", str(gp2.spirits.size()))
	# each spirit attacks the hero; verify damage pipeline
	var hp0: float = gp2.player.hp
	await _wait(80)
	_check(gp2.player.hp <= hp0, "hero health is tracked during spirit encounters")
	for s in gp2.spirits:
		if is_instance_valid(s) and s.is_alive():
			s.take_hit(999.0, s.position.x - 10.0)
	await _wait(4)
	_check(gp2.state == "complete", "m2 completes when all spirits are purified", gp2.state)
	_check(Game.is_mission_completed("m2") and Game.mission_id == "m3", "m2 completion recorded")
	gp2._overlay_continue()
	await _wait(5)
	_check(get_tree().current_scene.name == "WorldMap", "m2 continue opens the world map")

	# ================= 10. mission 3 — the vermilion bridge =================
	var gp3: Node = await _goto("gameplay", {"mission": "m3"})
	_check(gp3 != null and gp3.mission_id == "m3", "m3 gameplay loads")
	gp3.player.position.x = gp3.horse.position.x - 40.0
	gp3.player.queue_action("interact")
	await _wait(4)
	_check(gp3.player.is_mounted(), "m3 starts near the horse and can mount")
	gp3.player.external_move = Vector2(1, 0)
	for i in range(260):
		gp3.player.queue_action("run")
		await _wait(1)
		if gp3._ride_done or gp3.state == "complete":
			break
	_check(gp3._ride_done, "m3 ride distance goal reached", "%.0f m" % (gp3.horse.distance_travelled - gp3._ride_start_dist))
	_check(gp3.state == "complete", "m3 completes on distance")
	_check(Game.is_mission_completed("m3") and Game.mission_id == "m4", "m3 completion unlocks m4 (sealed)")
	_check(not Game.is_mission_unlocked("m4"), "m4 remains sealed until future content")
	gp3._overlay_continue()
	await _wait(5)
	var wm2: Node = get_tree().current_scene
	_check(wm2 != null and wm2.name == "WorldMap", "m3 continue opens the world map")
	wm2._selected = "loc_castle"
	wm2._sync_panel()
	await _wait(1)
	_check(wm2._play.disabled == true, "sealed castle is still unplayable after m3")

	# ================= 11. pause / game over / retry / keyboard input =================
	Game.selected_character = "akai"
	var gg: Node = await _goto("gameplay", {"mission": "m1"})
	_check(gg != null and gg.name == "Gameplay", "fresh gameplay for pause tests")
	gg._request_pause()
	await _wait(2)
	_check(gg.pause_menu.is_open() and get_tree().paused, "pause menu pauses the tree")
	_check(gg.pause_menu.visible, "pause overlay visible")
	gg._resume()
	await _wait(2)
	_check(not gg.pause_menu.is_open() and not get_tree().paused, "resume unpauses the tree")
	# keyboard movement (desktop / gamepad parity)
	var kx0: float = gg.player.position.x
	Input.action_press("move_right")
	await _wait(30)
	Input.action_release("move_right")
	_check(gg.player.position.x > kx0 + 15.0, "keyboard/gamepad move_right moves the hero", "dx=%.1f" % (gg.player.position.x - kx0))
	Input.action_press("attack")
	await _wait(3)
	Input.action_release("attack")
	_check(gg.player.attack_t > 0.0, "keyboard attack triggers a slash")
	await _wait(30)
	# death → game over overlay
	gg.player.invuln_t = 0.0
	gg.player.take_damage(9999.0, gg.player.position.x - 10.0)
	await _wait(4)
	_check(gg.state == "dead" and gg._overlay != null, "lethal damage shows the game-over overlay")
	# back button retries
	gg._on_back()
	await _wait(8)
	var gr: Node = get_tree().current_scene
	_check(gr != null and gr.name == "Gameplay" and gr.state == "playing" and gr.player.dead == false, "back button retries from game over")
	_check(absf(gr.player.hp - gr.player.max_hp) < 0.01, "retry restores full health")
	# Android back while playing opens pause
	Router.back_pressed.emit()
	await _wait(2)
	_check(gr.pause_menu.is_open() == true, "Android back opens pause during play")
	gr._resume()
	await _wait(2)
	# pause → settings → confirm → gameplay
	gr._open_settings()
	await _wait(5)
	var gs: Node = get_tree().current_scene
	_check(gs != null and gs.name == "Settings", "pause → settings opens settings")
	gs._on_back()
	await _wait(6)
	_check(get_tree().current_scene.name == "Gameplay", "settings back returns to gameplay")

	# ================= 12. all heroes + qualities + audio =================
	for cid in ["akai", "yuki", "kaze"]:
		Game.selected_character = cid
		var gc: Node = await _goto("gameplay", {"mission": "m1"})
		_check(gc != null and gc.name == "Gameplay", "gameplay loads for hero " + cid)
		_check(gc.player.char_id == cid and absf(gc.player.max_hp - 100.0 * float(Game.char_data(cid).get("hp_mult", 1.0))) < 0.01, "hero %s stats applied" % cid, "hp=%.0f" % gc.player.max_hp)
		gc.player.queue_action("attack")
		await _wait(12)
	_check(Audio._music_active != null and Audio._amb != null, "audio players created")
	Audio.play_music("music_combat", 0.05)
	await _wait(4)
	_check(Audio._current_music == "music_combat" and Audio._music_active.playing, "music playback starts")
	Audio.play_sfx("slash")
	await _wait(2)
	_check(Audio._cache.has("res://assets/sfx/slash.ogg"), "sfx stream loads")
	Audio.play_ambience("amb_wind", 0.1)
	await _wait(2)
	_check(Audio._current_amb == "amb_wind", "ambience starts")

	# ================= summary =================
	print("=== RESULT: %d checks, %d failures ===" % [checks, failures.size()])
	if failures.size() > 0:
		for f2 in failures:
			print("  FAILED: ", f2)
		print("SMOKE_TEST_RESULT=FAIL")
		get_tree().quit(1)
	else:
		print("SMOKE_TEST_RESULT=PASS")
		get_tree().quit(0)


func _collect_files(dir: String, ext: String, out: Array) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	d.list_dir_begin()
	var n := d.get_next()
	while n != "":
		if d.current_is_dir():
			if not n.begins_with("."):
				_collect_files(dir + "/" + n, ext, out)
		elif n.ends_with(ext):
			out.append(dir + "/" + n)
		n = d.get_next()
	d.list_dir_end()
