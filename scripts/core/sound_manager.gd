extends Node

const MIX_RATE: int = 22050

var _wind_player: AudioStreamPlayer = null
var _snow_player: AudioStreamPlayer = null
var _ice_player: AudioStreamPlayer = null
var _grind_player: AudioStreamPlayer = null
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_cursor: int = 0

var _sfx_beep: AudioStreamWAV = null
var _sfx_go: AudioStreamWAV = null
var _sfx_jump: AudioStreamWAV = null
var _sfx_land: AudioStreamWAV = null
var _sfx_trick_good: AudioStreamWAV = null
var _sfx_trick_bad: AudioStreamWAV = null
var _sfx_checkpoint: AudioStreamWAV = null
var _sfx_checkpoint_fast: AudioStreamWAV = null
var _sfx_boost: AudioStreamWAV = null
var _sfx_finish: AudioStreamWAV = null

var _smooth_wind: float = 0.0
var _smooth_snow: float = 0.0
var _smooth_ice: float = 0.0
var _smooth_grind: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_streams()
	_build_players()
	apply_audio_settings()


func apply_audio_settings() -> void:
	var bus_idx: int = AudioServer.get_bus_index("Master")
	if bus_idx < 0:
		return
	AudioServer.set_bus_mute(bus_idx, not GameState.sound_enabled)
	var vol: float = clampf(GameState.master_volume, 0.01, 1.0)
	AudioServer.set_bus_volume_db(bus_idx, linear_to_db(vol))


func update_riding_ambience(
	delta: float,
	speed_kmh: float,
	carve_intensity: float,
	is_grounded: bool,
	on_ice: bool,
	active: bool,
	is_grinding: bool = false
) -> void:
	var speed_norm: float = clampf(speed_kmh / 135.0, 0.0, 1.25)
	var target_wind: float = speed_norm * 0.42 if active else 0.0
	var target_snow: float = 0.0
	var target_ice: float = 0.0
	var target_grind: float = 0.44 if (active and is_grinding and speed_kmh > 5.0) else 0.0

	if active and is_grounded and not is_grinding and speed_kmh > 8.0:
		var edge_drive: float = clampf(0.18 + carve_intensity * 0.85, 0.0, 1.1) * clampf(speed_kmh / 95.0, 0.0, 1.1)
		if on_ice:
			target_ice = edge_drive * 0.36
			target_snow = edge_drive * 0.08
		else:
			target_snow = edge_drive * 0.38

	var rate: float = minf(1.0, delta * 9.0)
	_smooth_wind = lerpf(_smooth_wind, target_wind, rate)
	_smooth_snow = lerpf(_smooth_snow, target_snow, rate)
	_smooth_ice = lerpf(_smooth_ice, target_ice, rate)
	_smooth_grind = lerpf(_smooth_grind, target_grind, minf(1.0, delta * 16.0))

	_apply_loop_player(_wind_player, _smooth_wind, lerpf(0.76, 1.48, clampf(speed_norm, 0.0, 1.0)))
	_apply_loop_player(_snow_player, _smooth_snow, lerpf(0.85, 1.28, clampf(carve_intensity, 0.0, 1.0)))
	_apply_loop_player(_ice_player, _smooth_ice, lerpf(0.95, 1.38, clampf(speed_norm, 0.0, 1.0)))
	_apply_loop_player(_grind_player, _smooth_grind, lerpf(0.92, 1.32, clampf(speed_norm, 0.0, 1.0)))


func stop_riding_ambience() -> void:
	_smooth_wind = 0.0
	_smooth_snow = 0.0
	_smooth_ice = 0.0
	_smooth_grind = 0.0
	for p: AudioStreamPlayer in [_wind_player, _snow_player, _ice_player, _grind_player]:
		if p != null and p.playing:
			p.stop()


func play_countdown(is_go: bool) -> void:
	_play_sfx(_sfx_go if is_go else _sfx_beep, -4.0 if is_go else -7.0, 1.0)


func play_jump() -> void:
	_play_sfx(_sfx_jump, -6.0, randf_range(0.96, 1.06))


func play_land(strength: float) -> void:
	var db: float = lerpf(-12.0, -3.5, clampf(strength, 0.0, 1.0))
	_play_sfx(_sfx_land, db, randf_range(0.90, 1.05))


func play_trick(clean: bool) -> void:
	if clean:
		_play_sfx(_sfx_trick_good, -5.0, randf_range(0.98, 1.08))
	else:
		_play_sfx(_sfx_trick_bad, -6.0, 1.0)


func play_checkpoint(faster: bool) -> void:
	_play_sfx(_sfx_checkpoint_fast if faster else _sfx_checkpoint, -5.5, 1.0)


func play_boost() -> void:
	_play_sfx(_sfx_boost, -4.0, 1.0)


func play_finish() -> void:
	_play_sfx(_sfx_finish, -3.5, 1.0)


func _apply_loop_player(player: AudioStreamPlayer, linear_vol: float, pitch: float) -> void:
	if player == null:
		return
	if linear_vol < 0.006 or not GameState.sound_enabled:
		if player.playing:
			player.stop()
		return
	player.volume_db = linear_to_db(linear_vol)
	player.pitch_scale = pitch
	if not player.playing:
		player.play()


func _play_sfx(stream: AudioStreamWAV, volume_db: float, pitch: float) -> void:
	if not GameState.sound_enabled or stream == null or _sfx_pool.is_empty():
		return
	var p: AudioStreamPlayer = _sfx_pool[_sfx_cursor]
	_sfx_cursor = (_sfx_cursor + 1) % _sfx_pool.size()
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.play()


func _build_players() -> void:
	_wind_player = AudioStreamPlayer.new()
	_wind_player.name = "WindLoop"
	_wind_player.stream = _make_filtered_noise_loop(2.2, 0.038, 0.0, 101)
	add_child(_wind_player)

	_snow_player = AudioStreamPlayer.new()
	_snow_player.name = "SnowCarveLoop"
	_snow_player.stream = _make_filtered_noise_loop(1.8, 0.22, 0.04, 202)
	add_child(_snow_player)

	_ice_player = AudioStreamPlayer.new()
	_ice_player.name = "IceScrapeLoop"
	_ice_player.stream = _make_filtered_noise_loop(1.5, 0.62, 0.30, 303)
	add_child(_ice_player)

	_grind_player = AudioStreamPlayer.new()
	_grind_player.name = "RailGrindLoop"
	_grind_player.stream = _make_metallic_grind_loop(1.4, 404)
	add_child(_grind_player)

	for i: int in range(6):
		var sp := AudioStreamPlayer.new()
		sp.name = "SfxPlayer_%d" % i
		add_child(sp)
		_sfx_pool.append(sp)


func _build_streams() -> void:
	_sfx_beep = _make_tone_chord([440.0], 0.16, 0.45)
	_sfx_go = _make_tone_chord([587.33, 880.0], 0.34, 0.55)
	_sfx_jump = _make_sweep(190.0, 480.0, 0.18, 0.35)
	_sfx_land = _make_land_thump(0.24)
	_sfx_trick_good = _make_arpeggio([523.25, 659.25, 783.99], 0.30, 0.48)
	_sfx_trick_bad = _make_sweep(210.0, 95.0, 0.24, 0.42)
	_sfx_checkpoint = _make_tone_chord([587.33, 739.99], 0.20, 0.40)
	_sfx_checkpoint_fast = _make_arpeggio([659.25, 987.77], 0.24, 0.45)
	_sfx_boost = _make_sweep(260.0, 920.0, 0.36, 0.46)
	_sfx_finish = _make_arpeggio([523.25, 659.25, 783.99, 1046.5], 0.58, 0.52)


func _make_metallic_grind_loop(duration: float, seed_val: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var count: int = int(duration * float(MIX_RATE))
	var samples := PackedFloat32Array()
	samples.resize(count)
	var lp: float = 0.0
	for i: int in range(count):
		var t: float = float(i) / float(MIX_RATE)
		var white: float = rng.randf_range(-1.0, 1.0)
		lp += 0.32 * (white - lp)
		var rasp: float = white - lp
		var ring: float = (sin(TAU * 410.0 * t) * 0.22 + sin(TAU * 795.0 * t) * 0.16) * (0.65 + 0.35 * sin(TAU * 9.0 * t))
		samples[i] = rasp * 0.65 + ring
	var fade_n: int = maxi(int(float(count) * 0.10), 1)
	for i: int in range(fade_n):
		var u: float = float(i) / float(fade_n)
		samples[i] = lerpf(samples[count - fade_n + i], samples[i], u)
	return _pack_wav(samples, 0.72, true)


func _make_filtered_noise_loop(duration: float, lp_high: float, lp_low: float, seed_val: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var count: int = int(duration * float(MIX_RATE))
	var samples := PackedFloat32Array()
	samples.resize(count)

	var state_hi: float = 0.0
	var state_lo: float = 0.0
	for i: int in range(count):
		var white: float = rng.randf_range(-1.0, 1.0)
		state_hi += lp_high * (white - state_hi)
		var out_s: float = state_hi
		if lp_low > 0.0:
			state_lo += lp_low * (white - state_lo)
			out_s = state_hi - state_lo
		samples[i] = out_s

	# Seamless loop crossfade over last 10%
	var fade_n: int = maxi(int(float(count) * 0.10), 1)
	for i: int in range(fade_n):
		var t: float = float(i) / float(fade_n)
		var tail_idx: int = count - fade_n + i
		samples[i] = lerpf(samples[tail_idx], samples[i], t)

	# Normalize safely
	var peak: float = 0.001
	for i: int in range(count):
		peak = maxf(peak, absf(samples[i]))
	var gain: float = 0.72 / peak

	return _pack_wav(samples, gain, true)


func _make_tone_chord(freqs: Array[float], duration: float, amp: float) -> AudioStreamWAV:
	var count: int = int(duration * float(MIX_RATE))
	var samples := PackedFloat32Array()
	samples.resize(count)
	var inv_n: float = 1.0 / maxf(float(freqs.size()), 1.0)
	for i: int in range(count):
		var t: float = float(i) / float(MIX_RATE)
		var env: float = clampf(t / 0.012, 0.0, 1.0) * pow(maxf(0.0, 1.0 - t / duration), 1.6)
		var val: float = 0.0
		for f: float in freqs:
			val += sin(TAU * f * t) * 0.75 + sin(TAU * f * 2.0 * t) * 0.25
		samples[i] = val * inv_n * env * amp
	return _pack_wav(samples, 1.0, false)


func _make_arpeggio(notes: Array[float], duration: float, amp: float) -> AudioStreamWAV:
	var count: int = int(duration * float(MIX_RATE))
	var samples := PackedFloat32Array()
	samples.resize(count)
	var step_dur: float = duration / maxf(float(notes.size()), 1.0)
	for i: int in range(count):
		var t: float = float(i) / float(MIX_RATE)
		var idx: int = mini(int(t / step_dur), notes.size() - 1)
		var local_t: float = t - float(idx) * step_dur
		var env: float = clampf(local_t / 0.008, 0.0, 1.0) * pow(maxf(0.0, 1.0 - local_t / (step_dur * 1.35)), 1.3)
		var f: float = notes[idx]
		samples[i] = (sin(TAU * f * t) * 0.8 + sin(TAU * f * 1.5 * t) * 0.2) * env * amp
	return _pack_wav(samples, 1.0, false)


func _make_sweep(f_start: float, f_end: float, duration: float, amp: float) -> AudioStreamWAV:
	var count: int = int(duration * float(MIX_RATE))
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase: float = 0.0
	for i: int in range(count):
		var u: float = float(i) / maxf(float(count - 1), 1.0)
		var freq: float = lerpf(f_start, f_end, u)
		phase += TAU * freq / float(MIX_RATE)
		var env: float = clampf(u * 12.0, 0.0, 1.0) * (1.0 - u)
		samples[i] = sin(phase) * env * amp
	return _pack_wav(samples, 1.0, false)


func _make_land_thump(duration: float) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	var count: int = int(duration * float(MIX_RATE))
	var samples := PackedFloat32Array()
	samples.resize(count)
	var lp: float = 0.0
	var phase: float = 0.0
	for i: int in range(count):
		var u: float = float(i) / maxf(float(count - 1), 1.0)
		var freq: float = lerpf(115.0, 42.0, u)
		phase += TAU * freq / float(MIX_RATE)
		lp += 0.14 * (rng.randf_range(-1.0, 1.0) - lp)
		var thump_env: float = pow(1.0 - u, 2.4)
		var puff_env: float = clampf(u * 10.0, 0.0, 1.0) * pow(1.0 - u, 1.4)
		samples[i] = sin(phase) * thump_env * 0.45 + lp * puff_env * 0.48
	return _pack_wav(samples, 1.0, false)


func _pack_wav(samples: PackedFloat32Array, gain: float, looping: bool) -> AudioStreamWAV:
	var count: int = samples.size()
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i: int in range(count):
		var v: int = clampi(int(round(samples[i] * gain * 32767.0)), -32767, 32767)
		bytes.encode_s16(i * 2, v)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = bytes
	if looping:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = count
	return wav
