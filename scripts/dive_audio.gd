class_name DiveAudio
extends Node
## Real-time procedural stereo audio engine for Cenote Obscura (zero external assets).
## Features:
## - Gentle, clean ambience (no harsh foreground brushing/hiss!)
## - Crisp scuba bubbles and cavern water drips
## - Depth-reactive eerie musical score (minor Dorian chord progression, rhythmic pulse,
##   warm humming choir pad, sparse glass-bell arpeggio descending lower with pressure)
## - Real stereo damped cavern echo/reverb that deepens as you descend

var _player: AudioStreamPlayer
var _playback: AudioStreamGeneratorPlayback
var _sample_rate: float = 22050.0
var _phase: float = 0.0
var _rng := RandomNumberGenerator.new()

var submerged: bool = false
var depth_norm: float = 0.0
var pressure_bar: float = 1.0
var oxygen_pct: float = 1.0
var in_squeeze: bool = false

# Smooth audio parameters to avoid clicks/jumps while descending
var _smooth_depth: float = 0.0
var _smooth_sub: float = 0.0
var _drone_phase: float = 0.0
var _sub_phase: float = 0.0
var _fifth_phase: float = 0.0
var _choir_phase_a: float = 0.0
var _choir_phase_b: float = 0.0
var _choir_phase_c: float = 0.0
var _hum_lp: float = 0.0

# 4-bar minor Dorian chord roots (ratios) & melodic arpeggio intervals
const CHORD_ROOTS := [1.0, 0.8909, 0.8409, 0.7492] # i, VII, VI, v
const MELODY_INTERVALS := [1.0, 1.1892, 1.4983, 1.7818, 1.4983, 1.3348, 1.1892, 1.0]
const ARP_PATTERN := [0, 2, 1, 3, 2, 4, 1, 5]
var _chord_idx: int = 0
var _beat_time: float = 0.0
var _beat_idx: int = 0
var _target_root_ratio: float = 1.0
var _smooth_root_ratio: float = 1.0
var _target_hum_ratio: float = 1.0
var _smooth_hum_ratio: float = 1.0
var _pulse_env: float = 0.0

# Warm low-pass noise state (kept super quiet so zero harsh brushing!)
var _lp_state: float = 0.0
var _lp_state2: float = 0.0
var _drip_timer: float = 2.0
var _bubble_timer: float = 2.2
var _moan_timer: float = 10.0
var _breath_timer: float = 3.2
var _heartbeat_timer: float = 1.0

# Stereo damped cavern echo / reverb delay lines (prime-ish lengths for lush non-metallic tail)
var _echo_l := PackedFloat32Array()
var _echo_r := PackedFloat32Array()
var _echo_len_l: int = 8191   # ~0.37 s @ 22050 Hz
var _echo_len_r: int = 11689  # ~0.53 s @ 22050 Hz
var _echo_idx_l: int = 0
var _echo_idx_r: int = 0
var _echo_lp_l: float = 0.0
var _echo_lp_r: float = 0.0

# Active one-shot voices: {type, t, dur, freq, gain, wet}
var _voices: Array[Dictionary] = []


func _ready() -> void:
	_rng.randomize()
	_echo_l.resize(_echo_len_l)
	_echo_l.fill(0.0)
	_echo_r.resize(_echo_len_r)
	_echo_r.fill(0.0)

	var gen := AudioStreamGenerator.new()
	gen.mix_rate = _sample_rate
	gen.buffer_length = 0.16

	_player = AudioStreamPlayer.new()
	_player.stream = gen
	_player.volume_db = -3.5
	add_child(_player)
	_player.play()
	_playback = _player.get_stream_playback() as AudioStreamGeneratorPlayback


func play_splash(entering: bool) -> void:
	_voices.append({"type": "splash", "t": 0.0, "dur": 0.48 if entering else 0.34, "gain": 0.28, "freq": 165.0 if entering else 280.0, "wet": 0.65})


func play_sonar() -> void:
	_voices.append({"type": "sonar", "t": 0.0, "dur": 1.6, "gain": 0.34, "freq": 1180.0, "wet": 1.0})


func play_tool(kind: String) -> void:
	match kind:
		"light":
			_voices.append({"type": "click", "t": 0.0, "dur": 0.05, "gain": 0.20, "freq": 1350.0, "wet": 0.45})
		"flicker":
			_voices.append({"type": "click", "t": 0.0, "dur": 0.08, "gain": 0.12, "freq": 620.0, "wet": 0.4})
		"glowstick":
			_voices.append({"type": "pop", "t": 0.0, "dur": 0.13, "gain": 0.22, "freq": 420.0, "wet": 0.75})
		"piton":
			_voices.append({"type": "clink", "t": 0.0, "dur": 0.30, "gain": 0.24, "freq": 2150.0, "wet": 0.9})
		"rescue":
			# Subtle, grounded underwater moment: soft buddy-air refill + quiet low sub swell (no popup chime!)
			_voices.append({"type": "refill", "t": 0.0, "dur": 1.1, "gain": 0.16, "freq": 220.0, "wet": 0.35})
			_voices.append({"type": "pulse", "t": -0.1, "dur": 1.6, "gain": 0.14, "freq": 55.0, "wet": 0.45})
		"beacon":
			_voices.append({"type": "pulse", "t": 0.0, "dur": 1.4, "gain": 0.14, "freq": 82.4, "wet": 0.45})
		"step":
			_voices.append({"type": "step", "t": 0.0, "dur": 0.08, "gain": 0.10, "freq": _rng.randf_range(95.0, 140.0), "wet": 0.65})
		"low_o2":
			_voices.append({"type": "beep", "t": 0.0, "dur": 0.15, "gain": 0.26, "freq": 1040.0, "wet": 0.55})
			_voices.append({"type": "beep", "t": -0.20, "dur": 0.15, "gain": 0.20, "freq": 880.0, "wet": 0.55})
		"refill":
			_voices.append({"type": "refill", "t": 0.0, "dur": 0.85, "gain": 0.22, "freq": 280.0, "wet": 0.6})


func _process(delta: float) -> void:
	if _playback == null:
		return

	# Haunting distant cavern resonance / abyssal hum
	_moan_timer -= delta
	if _moan_timer <= 0.0:
		_moan_timer = _rng.randf_range(12.0, 22.0)
		_voices.append({
			"type": "moan",
			"t": 0.0,
			"dur": _rng.randf_range(4.5, 7.2),
			"gain": (0.075 + 0.05 * depth_norm) if submerged else 0.045,
			"freq": lerpf(82.0, 44.0, depth_norm) if submerged else _rng.randf_range(78.0, 108.0),
			"wet": 1.0,
		})

	# Soft, subtle scuba breathing (ONLY noticeable & urgent when low on O2 — never loud foreground hiss!)
	if submerged:
		var stress := clampf((0.45 - oxygen_pct) / 0.45, 0.0, 1.0)
		_breath_timer -= delta
		if _breath_timer <= 0.0:
			_breath_timer = lerpf(4.8, 2.1, stress)
			var br_gain := lerpf(0.032, 0.10, stress)
			_voices.append({"type": "inhale", "t": 0.0, "dur": lerpf(1.15, 0.72, stress), "gain": br_gain, "freq": lerpf(360.0, 520.0, stress), "wet": 0.08})
			_voices.append({"type": "exhale", "t": -lerpf(1.30, 0.82, stress), "dur": lerpf(1.25, 0.78, stress), "gain": br_gain * 0.9, "freq": lerpf(160.0, 240.0, stress), "wet": 0.10})
			# Soft dry exhale bubble burst paired with the breath (zero echo clutter!)
			for bi in range(3):
				_voices.append({
					"type": "bubble",
					"t": -lerpf(1.32, 0.84, stress) - float(bi) * _rng.randf_range(0.07, 0.15),
					"dur": _rng.randf_range(0.10, 0.20),
					"gain": _rng.randf_range(0.06, 0.11),
					"freq": _rng.randf_range(240.0, 480.0),
					"wet": 0.0,
				})

		# Muffled heartbeat when low on O2 or inside tight claustrophobic squeezes
		var hb_intensity := clampf((0.35 - oxygen_pct) / 0.35, 0.0, 1.0)
		if in_squeeze:
			hb_intensity = maxf(hb_intensity, 0.38)
		if hb_intensity > 0.05:
			_heartbeat_timer -= delta
			if _heartbeat_timer <= 0.0:
				_heartbeat_timer = lerpf(1.15, 0.48, hb_intensity)
				var hb_gain := lerpf(0.20, 0.48, hb_intensity)
				_voices.append({"type": "heartbeat", "t": 0.0, "dur": 0.24, "gain": hb_gain, "freq": 54.0, "wet": 0.12})
				_voices.append({"type": "heartbeat", "t": -0.22, "dur": 0.20, "gain": hb_gain * 0.76, "freq": 45.0, "wet": 0.12})

	# Nice clean dry bubble clusters underwater & subtly echoing water drips in dry cave
	if submerged:
		_bubble_timer -= delta
		if _bubble_timer <= 0.0:
			_bubble_timer = _rng.randf_range(2.2, 4.2)
			var cnt := _rng.randi_range(2, 4)
			for i in range(cnt):
				_voices.append({
					"type": "bubble",
					"t": -float(i) * _rng.randf_range(0.06, 0.17),
					"dur": _rng.randf_range(0.09, 0.19),
					"gain": _rng.randf_range(0.07, 0.13),
					"freq": _rng.randf_range(210.0, 500.0),
					"wet": 0.0,
				})
	else:
		_drip_timer -= delta
		if _drip_timer <= 0.0:
			_drip_timer = _rng.randf_range(1.6, 4.4)
			_voices.append({
				"type": "drip",
				"t": 0.0,
				"dur": 0.19,
				"gain": _rng.randf_range(0.08, 0.15),
				"freq": _rng.randf_range(840.0, 1680.0),
				"wet": 1.0,
			})

	# Hypnotic rhythmic minor-Dorian musical engine (60 BPM shallow -> 45 BPM abyss!)
	var beat_len := lerpf(1.00, 1.34, depth_norm) if submerged else 1.18
	_beat_time += delta
	if _beat_time >= beat_len:
		_beat_time -= beat_len
		_beat_idx = (_beat_idx + 1) % 8
		if _beat_idx == 0:
			_chord_idx = (_chord_idx + 1) % CHORD_ROOTS.size()
			_target_root_ratio = CHORD_ROOTS[_chord_idx]

		var water_root_b := lerpf(73.42, 41.20, depth_norm) # D2 shallow -> E1 deep abyss!
		var base_f := lerpf(110.0, water_root_b, 1.0 if submerged else 0.0) * _target_root_ratio

		# Rhythmic deep bass pulse pocket (beats 0, 3, 6) swelling heavier deeper down
		if _beat_idx == 0 or _beat_idx == 3 or _beat_idx == 6:
			_pulse_env = 1.0 if _beat_idx == 0 else 0.72
			_voices.append({
				"type": "pulse",
				"t": 0.0,
				"dur": 0.85 if _beat_idx == 0 else 0.62,
				"gain": (lerpf(0.08, 0.19, depth_norm) if submerged else 0.045) * (1.2 if _beat_idx == 0 else 0.78),
				"freq": base_f * (1.0 if _beat_idx == 0 else (1.498 if _beat_idx == 6 else 1.189)),
				"wet": 0.85,
			})

		# Update warm humming choir lead note on alternating beats
		var note_step: int = ARP_PATTERN[_beat_idx]
		var mel_ratio: float = MELODY_INTERVALS[note_step % MELODY_INTERVALS.size()]
		_target_hum_ratio = mel_ratio

		# Eerie echoing arpeggio bell notes (darker & lower register as depth increases!)
		if _beat_idx == 0 or _beat_idx == 2 or _beat_idx == 5 or _beat_idx == 7:
			var oct := 4.0 if (not submerged or depth_norm < 0.35) else (3.0 if depth_norm < 0.7 else 2.0)
			var accent := 1.0 if _beat_idx == 0 else (0.76 if _beat_idx == 5 else 0.58)
			_voices.append({
				"type": "bell",
				"t": 0.0,
				"dur": 2.9,
				"gain": (lerpf(0.052, 0.070, depth_norm) if submerged else 0.036) * accent,
				"freq": base_f * mel_ratio * oct,
				"wet": 1.0,
			})

	var frames := _playback.get_frames_available()
	if frames <= 0:
		return

	var dt := 1.0 / _sample_rate
	var target_sub := 1.0 if submerged else 0.0
	var noise_cut := 0.022 if submerged else 0.042

	for _f in range(frames):
		_phase += dt
		_smooth_depth += (depth_norm - _smooth_depth) * 0.0003
		_smooth_sub += (target_sub - _smooth_sub) * 0.0006
		_smooth_root_ratio += (_target_root_ratio - _smooth_root_ratio) * 0.00025
		_smooth_hum_ratio += (_target_hum_ratio - _smooth_hum_ratio) * 0.0004
		_pulse_env *= 0.99982

		# Double-filtered super silky noise (zero harsh brushing!)
		var white := _rng.randf_range(-1.0, 1.0)
		_lp_state += (white - _lp_state) * noise_cut
		_lp_state2 += (_lp_state - _lp_state2) * noise_cut

		# Strong pitch descent with depth: Surface 110Hz -> Shallow 73.4Hz -> Deep Abyss 41.2Hz + 20.6Hz sub!
		var water_root := lerpf(73.42, 41.20, _smooth_depth)
		var root_f := lerpf(110.0, water_root, _smooth_sub) * _smooth_root_ratio
		var vib := 1.0 + 0.005 * sin(_phase * TAU * 3.8)
		var breathe := 0.72 + 0.28 * sin(_phase * lerpf(0.28, 0.52, _smooth_depth))

		_drone_phase = fmod(_drone_phase + root_f * dt, 1.0)
		_sub_phase = fmod(_sub_phase + (root_f * 0.5) * dt, 1.0)
		_fifth_phase = fmod(_fifth_phase + (root_f * 1.498) * dt, 1.0)
		var hum_f := root_f * _smooth_hum_ratio * 2.0 * vib
		_choir_phase_a = fmod(_choir_phase_a + hum_f * dt, 1.0)
		_choir_phase_b = fmod(_choir_phase_b + (hum_f * 1.006) * dt, 1.0)
		_choir_phase_c = fmod(_choir_phase_c + (hum_f * 0.994) * dt, 1.0)

		var d_main := sin(_drone_phase * TAU)
		var d_sub := sin(_sub_phase * TAU)
		var d_fifth := sin(_fifth_phase * TAU)

		# Warm rhythmic humming choir pad (gently swells on each rhythmic pulse!)
		var h_raw := (
			sin(_choir_phase_a * TAU) * 0.44
			+ sin(_choir_phase_b * TAU) * 0.28
			+ sin(_choir_phase_c * TAU) * 0.28
			+ sin(_choir_phase_a * TAU * 2.0) * 0.14
		)
		var hum_cut := lerpf(0.090, 0.036, _smooth_depth)
		_hum_lp += (h_raw - _hum_lp) * hum_cut
		var hum_swell := 0.62 + 0.38 * _pulse_env
		var hum_gain := lerpf(0.055, 0.145, _smooth_sub) * (0.85 + 0.35 * _smooth_depth) * hum_swell

		var sub_gain := lerpf(0.025, 0.175, _smooth_depth) * _smooth_sub
		var main_gain := lerpf(0.022, 0.105, _smooth_sub) * (0.75 + 0.45 * _smooth_depth)
		var fifth_gain := lerpf(0.015, 0.048, _smooth_sub) * (1.0 - 0.35 * _smooth_depth)

		var music := d_main * main_gain * breathe
		music += d_sub * sub_gain * (0.82 + 0.18 * sin(_phase * 0.24))
		music += d_fifth * fifth_gain * (0.65 + 0.35 * cos(_phase * 0.19))
		music += _hum_lp * hum_gain

		# Whisper-quiet silky ambience (no foreground brushing/static!)
		var ambience := _lp_state2 * lerpf(0.014, 0.026 + 0.018 * _smooth_depth, _smooth_sub)
		var dry := ambience + music
		var wet_send := music * (0.12 + 0.12 * _smooth_depth)

		# Mix active one-shot voices
		var idx := _voices.size() - 1
		while idx >= 0:
			var v: Dictionary = _voices[idx]
			var vt: float = v["t"] + dt
			v["t"] = vt
			var dur: float = v["dur"]
			if vt >= dur:
				_voices.remove_at(idx)
				idx -= 1
				continue
			if vt >= 0.0:
				var p := vt / dur
				var freq: float = v["freq"]
				var gain: float = v["gain"]
				var wsend: float = float(v.get("wet", 0.7))
				var vs := 0.0
				match v["type"]:
					"sonar":
						var env := exp(-vt * 2.6)
						vs = sin(vt * TAU * (freq * (1.0 - p * 0.05))) * env * gain
					"drip":
						var env := sin(p * PI) * exp(-p * 5.2)
						vs = sin(vt * TAU * (freq * (1.0 + p * 0.55))) * env * gain
					"bubble":
						var env := sin(p * PI)
						vs = sin(vt * TAU * (freq * (1.0 + p * 1.15))) * env * gain
					"splash":
						var env := (1.0 - p) * (1.0 - p)
						vs = (_lp_state * 0.9 + sin(vt * TAU * (freq * (1.0 - p * 0.45))) * 0.45) * env * gain
					"click":
						var env := exp(-p * 8.0)
						vs = (_lp_state * 0.5 + sin(vt * TAU * freq) * 0.55) * env * gain
					"pop":
						var env := exp(-p * 7.0)
						vs = sin(vt * TAU * (freq * (1.0 - p * 0.6))) * env * gain
					"clink":
						var env := exp(-p * 7.5)
						vs = (sin(vt * TAU * freq) + 0.5 * sin(vt * TAU * freq * 1.63)) * env * gain * 0.5
					"chime":
						var env := smoothstep(0.0, 0.03, vt) * exp(-vt * 1.55)
						vs = (sin(vt * TAU * freq) + 0.25 * sin(vt * TAU * freq * 2.0)) * env * gain
					"step":
						var env := exp(-p * 9.0)
						vs = (_lp_state * 0.35 + sin(vt * TAU * freq) * 0.72) * env * gain
					"beep":
						var env := sin(p * PI)
						vs = sin(vt * TAU * freq) * env * gain
					"refill":
						var env := sin(p * PI)
						vs = (_lp_state2 * 0.9 + sin(vt * TAU * (freq + p * 220.0)) * 0.25) * env * gain
					"moan":
						var env := sin(p * PI) * sin(p * PI)
						var pitch_slide := freq * (1.0 - 0.14 * sin(p * PI))
						vs = (sin(vt * TAU * pitch_slide) * 0.72 + sin(vt * TAU * pitch_slide * 1.5) * 0.28) * env * gain
					"inhale":
						var env := sin(p * PI) * (0.6 + 0.4 * p)
						vs = (_lp_state2 * 0.95 + sin(vt * TAU * freq) * 0.05) * env * gain
					"exhale":
						var env := sin(p * PI) * (1.0 - 0.35 * p)
						var wob := 1.0 + 0.22 * sin(vt * 22.0)
						vs = (_lp_state2 * 1.05 * wob) * env * gain
					"heartbeat":
						var env := exp(-p * 6.5) * sin(clampf(p * 6.0, 0.0, 1.0) * PI * 0.5)
						var f := freq * (1.0 - 0.35 * p)
						vs = sin(vt * TAU * f) * env * gain
					"pulse":
						var env := sin(clampf(p * 4.0, 0.0, 1.0) * PI * 0.5) * exp(-p * 3.4)
						vs = (sin(vt * TAU * freq) * 0.78 + sin(vt * TAU * freq * 0.5) * 0.22) * env * gain
					"bell":
						var env := sin(clampf(p * 14.0, 0.0, 1.0) * PI * 0.5) * exp(-vt * 1.25)
						vs = (sin(vt * TAU * freq) * 0.72 + sin(vt * TAU * freq * 2.0) * 0.18 + sin(vt * TAU * freq * 1.498) * 0.10) * env * gain
				dry += vs
				wet_send += vs * wsend
			idx -= 1

		# Very subtle damped cavern echo (never muddy or overwhelming!)
		var fb := lerpf(0.18, 0.34, _smooth_depth) * lerpf(0.85, 1.0, _smooth_sub)
		var damp := lerpf(0.26, 0.14, _smooth_depth)
		var wet_mix := lerpf(0.10, 0.24, _smooth_depth) * lerpf(0.80, 1.0, _smooth_sub)

		var dl := _echo_l[_echo_idx_l]
		var dr := _echo_r[_echo_idx_r]
		_echo_lp_l += (dl - _echo_lp_l) * damp
		_echo_lp_r += (dr - _echo_lp_r) * damp

		_echo_l[_echo_idx_l] = clampf(wet_send + _echo_lp_r * fb, -1.0, 1.0)
		_echo_r[_echo_idx_r] = clampf(wet_send * 0.92 + _echo_lp_l * fb, -1.0, 1.0)
		_echo_idx_l = (_echo_idx_l + 1) % _echo_len_l
		_echo_idx_r = (_echo_idx_r + 1) % _echo_len_r

		var out_l := clampf(dry + _echo_lp_l * wet_mix, -0.88, 0.88)
		var out_r := clampf(dry + _echo_lp_r * wet_mix, -0.88, 0.88)
		_playback.push_frame(Vector2(out_l, out_r))
