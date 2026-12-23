extends Node
## Music, ambience and SFX. All streams are original procedural compositions in res://assets/.

const MUSIC_DIR := "res://assets/music/"
const SFX_DIR := "res://assets/sfx/"
const SFX_POOL_SIZE := 8

var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _music_active: AudioStreamPlayer
var _amb: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_index: int = 0
var _current_music: String = ""
var _current_amb: String = ""
var _music_tween: Tween
var _amb_tween: Tween
var _cache: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus in ["Music", "SFX", "Ambient"]:
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus)
			AudioServer.set_bus_send(idx, "Master")
	_music_a = _make_player("Music")
	_music_b = _make_player("Music")
	_music_active = _music_a
	_amb = _make_player("Ambient")
	for i in range(SFX_POOL_SIZE):
		_sfx_pool.append(_make_player("SFX"))
	apply_settings()


func _make_player(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(p)
	return p


func _stream(dir: String, name: String, looped := false) -> AudioStream:
	var path := dir + name + ".ogg"
	if not ResourceLoader.exists(path):
		return null
	if _cache.has(path):
		return _cache[path]
	var s := load(path) as AudioStream
	if s == null:
		return null
	if looped and s is AudioStreamOggVorbis:
		var ogg := s as AudioStreamOggVorbis
		ogg.loop = true
	_cache[path] = s
	return s


func apply_settings() -> void:
	var s: Dictionary = SaveSys.settings
	if AudioServer.get_bus_index("Master") == 0:
		AudioServer.set_bus_mute(0, bool(s.get("mute", false)))
	_set_bus("Master", float(s.get("master", 0.9)))
	_set_bus("Music", float(s.get("music", 0.72)))
	_set_bus("SFX", float(s.get("sfx", 0.88)))
	_set_bus("Ambient", float(s.get("ambient", 0.7)))


func _set_bus(bus: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus)
	if idx < 0:
		return
	AudioServer.set_bus_volume_db(idx, linear_to_db(clampf(linear, 0.0001, 1.0)))


func play_music(name: String, fade := 1.0) -> void:
	if name == _current_music:
		return
	_current_music = name
	var stream := _stream(MUSIC_DIR, name, true)
	if stream == null:
		return
	var incoming: AudioStreamPlayer = _music_b if _music_active == _music_a else _music_a
	var outgoing: AudioStreamPlayer = _music_active
	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	incoming.stream = stream
	incoming.volume_db = -40.0
	incoming.play()
	_music_tween = create_tween().set_parallel(true)
	_music_tween.tween_property(incoming, "volume_db", -3.0, maxf(0.05, fade))
	_music_tween.tween_property(outgoing, "volume_db", -40.0, maxf(0.05, fade))
	_music_tween.chain().tween_callback(func() -> void:
		if outgoing != incoming:
			outgoing.stop())
	_music_active = incoming


func stop_music(fade := 0.8) -> void:
	_current_music = ""
	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	_music_tween = create_tween()
	_music_tween.tween_property(_music_active, "volume_db", -40.0, maxf(0.05, fade))
	_music_tween.tween_callback(_music_active.stop)


func play_ambience(name: String, fade := 1.2) -> void:
	if name == _current_amb:
		return
	_current_amb = name
	var stream := _stream(SFX_DIR, name, true)
	if stream == null:
		return
	if _amb_tween != null and _amb_tween.is_valid():
		_amb_tween.kill()
	_amb.stream = stream
	_amb.volume_db = -40.0
	_amb.play()
	_amb_tween = create_tween()
	_amb_tween.tween_property(_amb, "volume_db", -4.0, maxf(0.05, fade))


func stop_ambience(fade := 0.8) -> void:
	_current_amb = ""
	if _amb_tween != null and _amb_tween.is_valid():
		_amb_tween.kill()
	_amb_tween = create_tween()
	_amb_tween.tween_property(_amb, "volume_db", -40.0, maxf(0.05, fade))
	_amb_tween.tween_callback(_amb.stop)


func play_sfx(name: String, pitch_variation := 0.05, volume_db := 0.0) -> void:
	var stream := _stream(SFX_DIR, name, false)
	if stream == null:
		return
	var p: AudioStreamPlayer = null
	for i in range(_sfx_pool.size()):
		var cand: AudioStreamPlayer = _sfx_pool[(_sfx_index + i) % _sfx_pool.size()]
		if not cand.playing:
			p = cand
			_sfx_index = (_sfx_index + i + 1) % _sfx_pool.size()
			break
	if p == null:
		p = _sfx_pool[_sfx_index]
		_sfx_index = (_sfx_index + 1) % _sfx_pool.size()
	p.stream = stream
	p.pitch_scale = 1.0 + randf_range(-pitch_variation, pitch_variation)
	p.volume_db = volume_db
	p.play()


func play_sting(name: String) -> void:
	var stream := _stream(MUSIC_DIR, name, false)
	if stream == null:
		return
	var p := _make_player("Music")
	p.stream = stream
	p.volume_db = -2.0
	p.play()
	p.finished.connect(p.queue_free)


func ui_move() -> void:
	play_sfx("ui_move", 0.03, -4.0)


func ui_confirm() -> void:
	play_sfx("ui_confirm", 0.02, -2.0)


func ui_back() -> void:
	play_sfx("ui_back", 0.02, -3.0)
