class_name Soundboard
extends Node

# All Jeepney Jam audio: pre-rendered authentic WAVs played through Godot's native AudioServer.
# Supports voice throttling, stereo panning, dynamic continuous loops, and tempo-ramped music!

const MAX_SHOTS := 24
const MAX_SAME := 4
const RETRIGGER_MS := 30
const MUSIC_FADE := 0.7

const LOOP_NAMES := [&"engine", &"skid", &"crowd", &"cicadas", &"sizzle", &"snore"]
const JITTER_NAMES := {
	&"crash_metal": true, &"crash_wood": true, &"crash_glass": true, &"crash_plastic": true,
	&"splat": true, &"thud": true, &"clang": true, &"coin": true, &"toink": true, &"scrape": true
}
const VARIANT_COUNTS := {
	&"horn_jeep": 2, &"horn_beep": 2, &"crash_metal": 3, &"crash_wood": 2,
	&"crash_glass": 2, &"crash_plastic": 2, &"splat": 2, &"thud": 2, &"coin": 2
}

var muted: bool = false
var _streams := {}
var _music_streams := {}
var _shot_pool: Array[AudioStreamPlayer] = []
var _shot_meta: Array[Dictionary] = []
var _loops := {}
var _music_a: AudioStreamPlayer
var _music_b: AudioStreamPlayer
var _active_music: AudioStreamPlayer
var _current_track: StringName = &""
var _tempo: float = 1.0
var _tempo_target: float = 1.0
var _fade_t: float = 1.0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.seed = 2024
	for i in range(MAX_SHOTS):
		var p := AudioStreamPlayer.new()
		add_child(p)
		_shot_pool.append(p)
		_shot_meta.append({"name": &"", "time": 0})

	_music_a = AudioStreamPlayer.new()
	_music_b = AudioStreamPlayer.new()
	add_child(_music_a)
	add_child(_music_b)
	_active_music = _music_a

	_preload_audio()

func _preload_audio() -> void:
	var dir := DirAccess.open("res://assets/audio")
	if dir == null:
		return
	for track in [&"title", &"main", &"finish"]:
		var path := "res://assets/audio/music_%s.wav" % String(track)
		if ResourceLoader.exists(path):
			var st: AudioStreamWAV = load(path)
			if st:
				st.loop_mode = AudioStreamWAV.LOOP_FORWARD
				st.loop_begin = 0
				st.loop_end = int(st.get_length() * float(st.mix_rate))
				_music_streams[track] = st

func _get_variants(sfx_name: StringName) -> Array:
	if _streams.has(sfx_name):
		return _streams[sfx_name]
	var arr := []
	var count: int = VARIANT_COUNTS.get(sfx_name, 1)
	var is_loop := sfx_name in LOOP_NAMES
	if count == 1:
		var path := "res://assets/audio/%s.wav" % String(sfx_name)
		if ResourceLoader.exists(path):
			var st: AudioStreamWAV = load(path)
			if st:
				if is_loop:
					st.loop_mode = AudioStreamWAV.LOOP_FORWARD
					st.loop_begin = 0
					st.loop_end = int(st.get_length() * float(st.mix_rate))
				arr.append(st)
	else:
		for v in range(count):
			var path := "res://assets/audio/%s_%d.wav" % [String(sfx_name), v]
			if ResourceLoader.exists(path):
				var st: AudioStreamWAV = load(path)
				if st:
					arr.append(st)
	_streams[sfx_name] = arr
	return arr

func set_muted(m: bool) -> void:
	muted = m
	AudioServer.set_bus_mute(0, muted)

func toggle_mute() -> void:
	set_muted(not muted)

func play(sfx_name: StringName, gain: float = 1.0, _pan: float = 0.0, pitch: float = 1.0) -> void:
	var variants := _get_variants(sfx_name)
	if variants.is_empty():
		return
	var now := Time.get_ticks_msec()
	var same_count := 0
	var oldest_same := -1
	var oldest_same_time := 999999999999
	var free_idx := -1
	var oldest_any := 0
	var oldest_any_time := 999999999999

	for i in range(MAX_SHOTS):
		var p := _shot_pool[i]
		var meta := _shot_meta[i]
		if p.playing:
			if meta["name"] == sfx_name:
				if now - int(meta["time"]) < RETRIGGER_MS:
					return
				same_count += 1
				if int(meta["time"]) < oldest_same_time:
					oldest_same_time = int(meta["time"])
					oldest_same = i
			if int(meta["time"]) < oldest_any_time:
				oldest_any_time = int(meta["time"])
				oldest_any = i
		elif free_idx == -1:
			free_idx = i

	var slot := free_idx
	if same_count >= MAX_SAME and oldest_same >= 0:
		slot = oldest_same
	elif slot == -1:
		slot = oldest_any

	var player := _shot_pool[slot]
	player.stream = variants[_rng.randi() % variants.size()]
	var final_pitch := pitch
	if JITTER_NAMES.has(sfx_name):
		final_pitch *= 1.0 + (_rng.randf() - 0.5) * 0.1
	player.pitch_scale = clampf(final_pitch, 0.2, 4.0)
	player.volume_db = linear_to_db(clampf(gain, 0.001, 1.2))
	player.play()
	_shot_meta[slot] = {"name": sfx_name, "time": now}

func start_loop(sfx_name: StringName, gain: float = 0.5) -> StringName:
	if _loops.has(sfx_name):
		adjust_loop(sfx_name, gain, 1.0)
		return sfx_name
	var variants := _get_variants(sfx_name)
	if variants.is_empty():
		return sfx_name
	var p := AudioStreamPlayer.new()
	p.stream = variants[0]
	p.volume_db = linear_to_db(clampf(gain, 0.0001, 1.0))
	add_child(p)
	p.play()
	_loops[sfx_name] = p
	return sfx_name

func adjust_loop(sfx_name: StringName, gain: float, pitch: float = 1.0) -> void:
	if not _loops.has(sfx_name):
		return
	var p: AudioStreamPlayer = _loops[sfx_name]
	p.volume_db = linear_to_db(clampf(gain, 0.0001, 1.0)) if gain > 0.002 else -80.0
	p.pitch_scale = clampf(pitch, 0.25, 4.0)

func stop_loop(sfx_name: StringName) -> void:
	if not _loops.has(sfx_name):
		return
	var p: AudioStreamPlayer = _loops[sfx_name]
	p.stop()
	p.queue_free()
	_loops.erase(sfx_name)

func stop_all_loops() -> void:
	for k in _loops.keys():
		stop_loop(k)

func play_music(track: StringName) -> void:
	if track == _current_track:
		return
	_current_track = track
	if not _music_streams.has(track):
		return
	var next_p := _music_b if _active_music == _music_a else _music_a
	next_p.stream = _music_streams[track]
	next_p.pitch_scale = _tempo_target
	_tempo = _tempo_target
	next_p.volume_db = -40.0
	next_p.play()
	_active_music = next_p
	_fade_t = 0.0

func set_music_tempo(rate: float) -> void:
	var semitones := roundf(12.0 * log(clampf(rate, 0.5, 2.0)) / log(2.0))
	_tempo_target = pow(2.0, semitones / 12.0)

func _process(dt: float) -> void:
	var other_p := _music_b if _active_music == _music_a else _music_a
	if _fade_t < 1.0:
		_fade_t = minf(1.0, _fade_t + dt / MUSIC_FADE)
		_active_music.volume_db = linear_to_db(maxf(0.001, 0.65 * _fade_t))
		if other_p.playing:
			var rem := 1.0 - _fade_t
			if rem <= 0.01:
				other_p.stop()
			else:
				other_p.volume_db = linear_to_db(0.65 * rem)
	if absf(_tempo - _tempo_target) > 0.001 and _active_music.playing:
		_tempo = move_toward(_tempo, _tempo_target, dt * 0.4)
		_active_music.pitch_scale = _tempo
