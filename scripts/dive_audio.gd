class_name DiveAudio
extends Node
## Real-time procedural audio synthesizer (zero external audio files needed).
## Produces cave air/underwater ambience, water drips, bubbles, splash, sonar ping,
## beacon harmonic chimes, piton clinks, glowstick pops, footsteps, and O2 alerts.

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
var _note_timer: float = 4.5
var _cur_note_ratio: float = 1.0
var _target_note_ratio: float = 1.0
var _smooth_note_ratio: float = 1.0
var _hum_lp: float = 0.0
# Haunting minor Dorian humming motif ratios relative to depth-shifted root
const HUM_NOTES := [1.0, 1.1892, 1.3348, 1.4983, 1.7818, 1.4983, 1.1892, 0.8909]
var _note_idx: int = 0
var _beat_time: float = 0.0
var _beat_idx: int = 0

# Low-pass filter state for ambient bed
var _lp_state: float = 0.0
var _drip_timer: float = 2.4
var _bubble_timer: float = 3.0
var _moan_timer: float = 8.0
var _breath_timer: float = 1.4
var _heartbeat_timer: float = 1.0

# Active one-shot voices: {type, t, dur, freq, gain, extra}
var _voices: Array[Dictionary] = []


func _ready() -> void:
	_rng.randomize()
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = _sample_rate
	gen.buffer_length = 0.15

	_player = AudioStreamPlayer.new()
	_player.stream = gen
	_player.volume_db = -4.0
	add_child(_player)
	_player.play()
	_playback = _player.get_stream_playback() as AudioStreamGeneratorPlayback


func play_splash(entering: bool) -> void:
	_voices.append({"type": "splash", "t": 0.0, "dur": 0.55 if entering else 0.38, "gain": 0.42, "freq": 180.0 if entering else 320.0})


func play_sonar() -> void:
	_voices.append({"type": "sonar", "t": 0.0, "dur": 2.4, "gain": 0.36, "freq": 1240.0})


func play_tool(kind: String) -> void:
	match kind:
		"light":
			_voices.append({"type": "click", "t": 0.0, "dur": 0.06, "gain": 0.25, "freq": 1400.0})
		"flicker":
			_voices.append({"type": "click", "t": 0.0, "dur": 0.09, "gain": 0.14, "freq": 640.0})
		"glowstick":
			_voices.append({"type": "pop", "t": 0.0, "dur": 0.14, "gain": 0.24, "freq": 420.0})
		"piton":
			_voices.append({"type": "clink", "t": 0.0, "dur": 0.32, "gain": 0.26, "freq": 2150.0})
		"beacon":
			_voices.append({"type": "chime", "t": 0.0, "dur": 2.2, "gain": 0.38, "freq": 523.25})
			_voices.append({"type": "chime", "t": -0.18, "dur": 2.0, "gain": 0.28, "freq": 659.25})
			_voices.append({"type": "chime", "t": -0.36, "dur": 1.9, "gain": 0.24, "freq": 783.99})
		"step":
			_voices.append({"type": "step", "t": 0.0, "dur": 0.09, "gain": 0.14, "freq": _rng.randf_range(95.0, 145.0)})
		"low_o2":
			_voices.append({"type": "beep", "t": 0.0, "dur": 0.16, "gain": 0.30, "freq": 1040.0})
			_voices.append({"type": "beep", "t": -0.20, "dur": 0.16, "gain": 0.24, "freq": 880.0})
		"refill":
			_voices.append({"type": "refill", "t": 0.0, "dur": 0.85, "gain": 0.34, "freq": 280.0})


func _process(delta: float) -> void:
	if _playback == null:
		return

	# Schedule haunting distant cavern resonance / underwater whale-like hum
	_moan_timer -= delta
	if _moan_timer <= 0.0:
		_moan_timer = _rng.randf_range(11.0, 22.0)
		_voices.append({
			"type": "moan",
			"t": 0.0,
			"dur": _rng.randf_range(4.2, 6.8),
			"gain": 0.09 if submerged else 0.055,
			"freq": _rng.randf_range(58.0, 86.0) if submerged else _rng.randf_range(78.0, 112.0),
		})

	# Schedule dramatic scuba regulator inhale/exhale breathing & heartbeat underwater
	if submerged:
		var stress := clampf((0.45 - oxygen_pct) / 0.45, 0.0, 1.0)
		_breath_timer -= delta
		if _breath_timer <= 0.0:
			_breath_timer = lerpf(4.2, 1.85, stress)
			var br_gain := lerpf(0.14, 0.34, stress)
			# Filtered inhale hiss followed by deeper regulator exhale
			_voices.append({"type": "inhale", "t": 0.0, "dur": lerpf(1.25, 0.72, stress), "gain": br_gain, "freq": lerpf(420.0, 620.0, stress)})
			_voices.append({"type": "exhale", "t": -lerpf(1.45, 0.82, stress), "dur": lerpf(1.35, 0.76, stress), "gain": br_gain * 1.1, "freq": lerpf(190.0, 290.0, stress)})

		# Heavy muffled heartbeat when oxygen dips low OR inside a tight claustrophobic squeeze!
		var hb_intensity := clampf((0.35 - oxygen_pct) / 0.35, 0.0, 1.0)
		if in_squeeze:
			hb_intensity = maxf(hb_intensity, 0.42)
		if hb_intensity > 0.05:
			_heartbeat_timer -= delta
			if _heartbeat_timer <= 0.0:
				_heartbeat_timer = lerpf(1.15, 0.46, hb_intensity)
				var hb_gain := lerpf(0.24, 0.56, hb_intensity)
				_voices.append({"type": "heartbeat", "t": 0.0, "dur": 0.24, "gain": hb_gain, "freq": 56.0})
				_voices.append({"type": "heartbeat", "t": -0.22, "dur": 0.20, "gain": hb_gain * 0.78, "freq": 46.0})

	# Schedule random ambient drips above water & scuba bubbles below
	if submerged:
		_bubble_timer -= delta
		if _bubble_timer <= 0.0:
			_bubble_timer = _rng.randf_range(2.2, 4.0)
			for i in range(4):
				_voices.append({
					"type": "bubble",
					"t": -float(i) * _rng.randf_range(0.05, 0.14),
					"dur": _rng.randf_range(0.09, 0.18),
					"gain": _rng.randf_range(0.08, 0.15),
					"freq": _rng.randf_range(220.0, 460.0),
				})
	else:
		_drip_timer -= delta
		if _drip_timer <= 0.0:
			_drip_timer = _rng.randf_range(1.8, 5.2)
			_voices.append({
				"type": "drip",
				"t": 0.0,
				"dur": 0.18,
				"gain": _rng.randf_range(0.06, 0.13),
				"freq": _rng.randf_range(860.0, 1650.0),
			})

	# Slow hypnotic musical pulse (~50 BPM -> slightly slower/heavier deeper down!)
	var beat_len := lerpf(1.18, 1.42, depth_norm) if submerged else 1.55
	_beat_time += delta
	if _beat_time >= beat_len:
		_beat_time -= beat_len
		_beat_idx = (_beat_idx + 1) % 8
		var water_root_b := lerpf(82.4, 48.9, depth_norm)
		var root_b := lerpf(110.0, water_root_b, 1.0 if submerged else 0.0)
		# Soft downbeat sub-thrum every 2 beats (eerie underwater pulse, never harsh)
		if submerged and (_beat_idx % 2 == 0):
			_voices.append({
				"type": "pulse",
				"t": 0.0,
				"dur": 0.95,
				"gain": lerpf(0.08, 0.16, depth_norm) * (1.25 if _beat_idx == 0 else 0.78),
				"freq": root_b * (1.0 if _beat_idx == 0 else 0.75),
			})
		# Sparse ghostly glass-bell overtone on selected beats in the same minor Dorian scale
		if _beat_idx == 0 or _beat_idx == 5:
			var ratio: float = HUM_NOTES[(_note_idx + (0 if _beat_idx == 0 else 2)) % HUM_NOTES.size()]
			_voices.append({
				"type": "bell",
				"t": 0.0,
				"dur": 3.4,
				"gain": 0.048 if submerged else 0.032,
				"freq": root_b * ratio * (2.0 if _beat_idx == 0 else 3.0),
			})

	# Advance slow hypnotic humming music phrase (slides smoothly every 4-7s)
	_note_timer -= delta
	if _note_timer <= 0.0:
		_note_timer = beat_len * 4.0
		_note_idx = (_note_idx + (1 if _rng.randf() < 0.72 else 2)) % HUM_NOTES.size()
		_target_note_ratio = HUM_NOTES[_note_idx]

	var frames := _playback.get_frames_available()
	if frames <= 0:
		return

	var dt := 1.0 / _sample_rate
	var target_sub := 1.0 if submerged else 0.0
	var cutoff := 0.036 if submerged else 0.080

	for _f in range(frames):
		_phase += dt
		_smooth_depth += (depth_norm - _smooth_depth) * 0.00025
		_smooth_sub += (target_sub - _smooth_sub) * 0.0006
		_smooth_note_ratio += (_target_note_ratio - _smooth_note_ratio) * 0.00018

		var white := _rng.randf_range(-1.0, 1.0)
		_lp_state += (white - _lp_state) * cutoff

		# Mysterious deep humming music that transposes steadily LOWER as you descend!
		# Surface: airy 110 Hz (A2) -> Shallow: 82 Hz (E2) -> Deep abyss: heavy 49 Hz (G1) + 24.5 Hz sub!
		var water_root := lerpf(82.4, 48.9, _smooth_depth)
		var root_f := lerpf(110.0, water_root, _smooth_sub)
		var vib := 1.0 + 0.006 * sin(_phase * TAU * 4.2) * (0.4 + 0.6 * sin(_phase * 0.35))
		var breathe := 0.68 + 0.32 * sin(_phase * lerpf(0.24, 0.44, _smooth_depth))

		_drone_phase = fmod(_drone_phase + root_f * dt, 1.0)
		_sub_phase = fmod(_sub_phase + (root_f * 0.5) * dt, 1.0)
		_fifth_phase = fmod(_fifth_phase + (root_f * 1.498) * dt, 1.0)
		var hum_f := root_f * _smooth_note_ratio * 2.0 * vib
		_choir_phase_a = fmod(_choir_phase_a + hum_f * dt, 1.0)
		_choir_phase_b = fmod(_choir_phase_b + (hum_f * 1.007) * dt, 1.0)

		var d_main := sin(_drone_phase * TAU)
		var d_sub := sin(_sub_phase * TAU)
		var d_fifth := sin(_fifth_phase * TAU)

		# Warm vocal/bowed humming timbre: soft fundamental + gentle 2nd/3rd harmonics filtered warm
		var h_raw := (
			sin(_choir_phase_a * TAU) * 0.52
			+ sin(_choir_phase_b * TAU) * 0.36
			+ sin(_choir_phase_a * TAU * 2.0) * 0.18
			+ sin(_choir_phase_a * TAU * 3.0) * 0.07
		)
		var hum_cut := lerpf(0.095, 0.042, _smooth_depth)
		_hum_lp += (h_raw - _hum_lp) * hum_cut
		var hum_swell := 0.58 + 0.42 * sin(_beat_idx * PI * 0.25 + _phase * 0.45)
		var hum_gain := lerpf(0.065, 0.155, _smooth_sub) * (0.85 + 0.35 * _smooth_depth) * hum_swell

		# Pressure weight swells dramatically deeper down
		var sub_gain := lerpf(0.035, 0.17, _smooth_depth) * _smooth_sub
		var main_gain := lerpf(0.025, 0.105, _smooth_sub) * (0.75 + 0.45 * _smooth_depth)
		var fifth_gain := lerpf(0.015, 0.045, _smooth_sub) * (1.0 - 0.3 * _smooth_depth)

		var drone := d_main * main_gain * breathe
		drone += d_sub * sub_gain * (0.8 + 0.2 * sin(_phase * 0.21))
		drone += d_fifth * fifth_gain * (0.6 + 0.4 * cos(_phase * 0.17))
		drone += _hum_lp * hum_gain

		# Ambient bed: filtered water/air rush + deep mysterious humming music
		var rush := _lp_state * lerpf(0.07, 0.20 + 0.12 * _smooth_depth, _smooth_sub)
		var sample := rush + drone

		# Mix active voices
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
				match v["type"]:
					"sonar":
						# Crisp ping + gentle echoing tail
						var env := exp(-vt * 2.2)
						var echo1 := exp(-absf(vt - 0.58) * 5.0) * 0.35 if vt > 0.5 else 0.0
						var echo2 := exp(-absf(vt - 1.15) * 4.5) * 0.18 if vt > 1.05 else 0.0
						sample += sin(vt * TAU * (freq * (1.0 - p * 0.06))) * (env + echo1 + echo2) * gain
					"drip":
						var env := sin(p * PI) * exp(-p * 5.2)
						sample += sin(vt * TAU * (freq * (1.0 + p * 0.55))) * env * gain
					"bubble":
						var env := sin(p * PI)
						sample += sin(vt * TAU * (freq * (1.0 + p * 1.15))) * env * gain
					"splash":
						var env := (1.0 - p) * (1.0 - p)
						sample += (white * 0.7 + sin(vt * TAU * (freq * (1.0 - p * 0.45))) * 0.3) * env * gain
					"click":
						var env := exp(-p * 8.0)
						sample += (white * 0.65 + sin(vt * TAU * freq) * 0.35) * env * gain
					"pop":
						var env := exp(-p * 7.0)
						sample += sin(vt * TAU * (freq * (1.0 - p * 0.6))) * env * gain
					"clink":
						var env := exp(-p * 7.5)
						sample += (sin(vt * TAU * freq) + 0.5 * sin(vt * TAU * freq * 1.63)) * env * gain * 0.5
					"chime":
						var env := smoothstep(0.0, 0.03, vt) * exp(-vt * 1.65)
						sample += (sin(vt * TAU * freq) + 0.25 * sin(vt * TAU * freq * 2.0)) * env * gain
					"step":
						var env := exp(-p * 9.0)
						sample += (white * 0.35 + sin(vt * TAU * freq) * 0.65) * env * gain
					"beep":
						var env := sin(p * PI)
						sample += sin(vt * TAU * freq) * env * gain
					"refill":
						var env := sin(p * PI)
						sample += (_lp_state * 1.8 + sin(vt * TAU * (freq + p * 220.0)) * 0.15) * env * gain
					"moan":
						var env := sin(p * PI) * sin(p * PI)
						var pitch_slide := freq * (1.0 - 0.14 * sin(p * PI))
						sample += (sin(vt * TAU * pitch_slide) * 0.72 + sin(vt * TAU * pitch_slide * 1.5) * 0.28) * env * gain
					"inhale":
						var env := sin(p * PI) * (0.6 + 0.4 * p)
						sample += (_lp_state * 2.4 + sin(vt * TAU * freq) * 0.06) * env * gain
					"exhale":
						var env := sin(p * PI) * (1.0 - 0.35 * p)
						var wob := 1.0 + 0.28 * sin(vt * 26.0)
						sample += (_lp_state * 2.8 * wob) * env * gain
					"heartbeat":
						var env := exp(-p * 6.5) * sin(clampf(p * 6.0, 0.0, 1.0) * PI * 0.5)
						var f := freq * (1.0 - 0.35 * p)
						sample += sin(vt * TAU * f) * env * gain
					"pulse":
						var env := sin(clampf(p * 3.5, 0.0, 1.0) * PI * 0.5) * exp(-p * 3.8)
						sample += (sin(vt * TAU * freq) * 0.8 + sin(vt * TAU * freq * 0.5) * 0.2) * env * gain
					"bell":
						var env := sin(clampf(p * 12.0, 0.0, 1.0) * PI * 0.5) * exp(-vt * 1.15)
						sample += (sin(vt * TAU * freq) * 0.74 + sin(vt * TAU * freq * 2.0) * 0.18 + sin(vt * TAU * freq * 1.498) * 0.08) * env * gain
			idx -= 1

		sample = clampf(sample, -0.85, 0.85)
		_playback.push_frame(Vector2(sample, sample))
