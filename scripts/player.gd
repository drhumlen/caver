class_name DiverPlayer
extends CharacterBody3D
## Third-person cave explorer & cave diver controller with:
## - Articulated little diver character with forehead headlamp & diegetic tank O2 bar
## - Smooth SpringArm3D chase camera with wall-collision avoidance
## - Full PS5 DualSense / standard gamepad support (Right-stick Y INVERTED by default!)
## - Seamless dry walking <-> 6DOF buoyancy diving, bubbles, marine snow, and silt clouds

signal state_changed(info: Dictionary)
signal respawned()
signal splash_occurred(entering_water: bool)
signal sonar_triggered(origin: Vector3)
signal tool_event(kind: String)
signal site_cycle_requested()
signal site_travel_requested(archetype: int, is_random: bool, dest_name: String)
signal gear_changed(rig_name: String, rig_desc: String)
signal flares_refilled()

const WALK_SPEED: float = 4.8
const SPRINT_SPEED: float = 7.0
const JUMP_VEL: float = 5.6
const SWIM_SPEED: float = 5.2
const SWIM_FAST_SPEED: float = 8.0
const GRAVITY: float = 13.5
const MAX_OXYGEN: float = 330.0
const MAX_GLOWSTICKS: int = 20
const MAX_HEADLAMP_ENERGY: float = 100.0
# Generous drain per second for headlamp levels 0 (off), 1 (red ~20m), 2 (dim ~10m), 3 (med ~5m), 4 (high ~2.5m), 5 (flood ~74s)
const LAMP_DRAIN := [0.0, 0.08, 0.16, 0.34, 0.68, 1.35]
const MOUSE_SENS: float = 0.0028
const PAD_LOOK_SENS: float = 2.85
const PAD_DEADZONE: float = 0.14

var active: bool = false
var is_submerged: bool = false
var oxygen: float = MAX_OXYGEN
var glowsticks_left: int = MAX_GLOWSTICKS
var headlamp_energy: float = MAX_HEADLAMP_ENERGY
var lamp_level: int = 3 # 1=Red, 2=Dim white, 3=Medium, 4=High, 5=Floodlight
var _prev_lamp_level: int = 3 # Remembered white/flood level for Circle quick-red toggle
var lamp_on: bool = true
var max_depth_reached: float = 0.0
var beam_mode: int = 1 # Kept for compatibility (0=Off, >0=active)
# Distinct torch/glowstick tiers: rare ultra-bright shimmering Blue-White XL flares down to near-hovering Pink S trail markers!
const GLOW_TYPES := [
	{"name": "BLUE", "tag": "XL", "col": Color(0.62, 0.82, 1.0), "max": 3, "radius": 0.058, "length": 0.44, "energy": 22.5, "range": 44.0, "emit": 13.5, "regen": 0.0, "shimmer": 0.24, "w_grav": 0.22, "w_damp": 2.3, "hover": false},
	{"name": "CYAN", "tag": "L", "col": Color(0.14, 1.0, 0.80), "max": 8, "radius": 0.044, "length": 0.34, "energy": 8.6, "range": 22.0, "emit": 6.8, "regen": 12.0, "shimmer": 0.07, "w_grav": 0.16, "w_damp": 2.6, "hover": false},
	{"name": "AMBER", "tag": "M", "col": Color(1.0, 0.62, 0.16), "max": 14, "radius": 0.034, "length": 0.25, "energy": 4.8, "range": 13.5, "emit": 5.0, "regen": 7.5, "shimmer": 0.06, "w_grav": 0.12, "w_damp": 3.0, "hover": false},
	{"name": "PINK", "tag": "S", "col": Color(1.0, 0.34, 0.72), "max": 28, "radius": 0.023, "length": 0.16, "energy": 2.1, "range": 6.5, "emit": 4.0, "regen": 3.2, "shimmer": 0.05, "w_grav": 0.012, "w_damp": 5.4, "hover": true},
]
# Scuba rig difficulty presets equippable inside the cenote entrance ledge before diving!
const RIG_PRESETS := [
	{"id": 0, "name": "EXPLORER", "desc": "EXTRA O2 · LONG BATTERY · +FLARES", "o2": 478.0, "drain_mul": 0.65, "silt_mul": 0.60, "caps": [4, 10, 16, 32]},
	{"id": 1, "name": "DIVER", "desc": "BALANCED STANDARD RIG", "o2": 330.0, "drain_mul": 1.00, "silt_mul": 1.00, "caps": [3, 8, 14, 28]},
	{"id": 2, "name": "ABYSSAL", "desc": "SLIM TANK · LESS O2 · SCARCE FLARES", "o2": 224.0, "drain_mul": 1.45, "silt_mul": 1.50, "caps": [1, 4, 8, 18]},
]
var rig_id: int = 1
var rig_max_oxygen: float = MAX_OXYGEN
var rig_lamp_drain_mul: float = 1.0
var rig_silt_mul: float = 1.0
var glow_caps: Array[int] = [3, 8, 14, 28]
var glow_counts: Array[int] = [3, 8, 14, 28]
var _glow_regen_timers: Array[float] = [0.0, 0.0, 0.0, 0.0]
var active_glow_color_idx: int = 1 # Start on bright Cyan; L1/R1 flips to Blue XL / Amber M / Pink S!
var invert_controller_y: bool = true

var glow_colors: Array[Color] = [
	Color(0.62, 0.82, 1.0), # Blue-White XL
	Color(0.14, 1.0, 0.80), # Cyan L
	Color(1.0, 0.62, 0.16), # Amber M
	Color(1.0, 0.34, 0.72), # Pink S
]
var glow_color_names: Array[String] = ["BLUE", "CYAN", "AMBER", "PINK"]

var diver: DiverModel
var camera_rig: Node3D
var spring_arm: SpringArm3D
var camera: Camera3D

var _cave: CaveGenerator
var _rescue: RescueMission
var _bubbles: GPUParticles3D
var _silt: GPUParticles3D
var _sand_swirl: GPUParticles3D
var _silt_fog: FogVolume
var _silt_fog_mat: FogMaterial
var _marine_snow: GPUParticles3D
var _fx_mat: ShaderMaterial

var _pitch: float = -0.24
var _yaw: float = 0.0
var _smooth_pitch: float = -0.24
var _smooth_yaw: float = 0.0
var _cam_dist: float = 3.85
const CAM_DIST_MIN: float = 0.0
const CAM_DIST_MAX: float = 6.20
var _is_fp: bool = false
var _spawn_pos: Vector3 = CaveSDF.SPAWN_POS
var _glow_cooldown: float = 0.0
var _glow_regen_timer: float = 0.0
var _splash_flash: float = 0.0
var _blackout: float = 0.0
var _sonar_active: bool = false
var _sonar_radius: float = -10.0
var _sonar_origin: Vector3 = Vector3.ZERO
var _sonar_cooldown: float = 0.0
var _sonar_hint_timer: float = 0.0
var _bubble_timer: float = 0.0
var _step_timer: float = 0.0
var _o2_low_beep_timer: float = 0.0
var _refill_sfx_done: bool = true
var _cur_submerged: float = 0.0
var _drift_time: float = 0.0
var silt_level: float = 0.0 # 0.0 = crystal clear, 1.0 = provoked heavy silt-out!
var ambient_murk: float = 0.0 # Localized drifting cave mud/halocline fog

# Natural passing murky / silt-prone cave pockets
const MURK_ZONES := [
	{"pos": Vector3(-16.5, -8.5, -14.8), "r": 7.5, "strength": 0.48},  # West Siphon bend
	{"pos": Vector3(-2.5, -8.8, 0.8), "r": 6.5, "strength": 0.58},     # Serpent Squeeze
	{"pos": Vector3(-28.5, -17.5, -35.8), "r": 9.5, "strength": 0.52}, # Column Hall floor silt
	{"pos": Vector3(31.5, -15.5, -33.8), "r": 7.0, "strength": 0.55},  # Silt Corkscrew
	{"pos": Vector3(-25.8, -48.2, -48.5), "r": 7.5, "strength": 0.48}, # Abyssal Chimney base (-48m)
]


func setup(cave: CaveGenerator, fx_material: ShaderMaterial, rescue: RescueMission = null) -> void:
	_cave = cave
	_fx_mat = fx_material
	_rescue = rescue

	position = _spawn_pos
	_yaw = 0.0
	_pitch = -0.24

	# Smooth slope climbing & easy water-exit traction
	floor_max_angle = deg_to_rad(66.0)
	floor_snap_length = 0.35
	floor_stop_on_slope = true
	wall_min_slide_angle = deg_to_rad(12.0)

	# Physics capsule matching our tall articulated diver character
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.38
	cap.height = 1.72
	col.shape = cap
	add_child(col)

	# Visual 3rd-person diver model (boots sit flush at capsule bottom!)
	diver = DiverModel.new()
	diver.name = "DiverModel"
	diver.position = Vector3(0.0, 0.14, 0.0)
	add_child(diver)

	# Decoupled 3rd-person camera rig orbiting around diver's shoulder/head
	camera_rig = Node3D.new()
	camera_rig.name = "CameraRig"
	camera_rig.position = Vector3(0.0, 0.60, 0.0)
	add_child(camera_rig)

	spring_arm = SpringArm3D.new()
	spring_arm.spring_length = _cam_dist
	spring_arm.margin = 0.22
	var sp := SphereShape3D.new()
	sp.radius = 0.22
	spring_arm.shape = sp
	# Gentle right-shoulder offset so orbiting smoothly frames the diver from any angle
	spring_arm.position = Vector3(0.18, 0.18, 0.0)
	# Exclude player's own collider
	spring_arm.add_excluded_object(get_rid())
	camera_rig.add_child(spring_arm)

	camera = Camera3D.new()
	camera.fov = 72.0
	camera.near = 0.08
	camera.far = 160.0
	camera.current = true
	spring_arm.add_child(camera)

	_setup_particles()
	diver.set_beam_level(lamp_level if lamp_on else 0, false)
	_apply_rig_rotation()


func reset_camera_for_play() -> void:
	_yaw = 0.0
	_pitch = -0.22
	_smooth_yaw = 0.0
	_smooth_pitch = -0.22
	camera_rig.position = Vector3(0.0, 0.60, 0.0)
	spring_arm.spring_length = _cam_dist
	_apply_rig_rotation()


func _setup_particles() -> void:
	# 1. Scuba exhale bubbles anchored right at the diver's regulator mouthpiece!
	_bubbles = GPUParticles3D.new()
	_bubbles.emitting = false
	_bubbles.amount = 64
	_bubbles.lifetime = 3.0
	_bubbles.local_coords = false
	var bp := ParticleProcessMaterial.new()
	bp.direction = Vector3(0.0, 1.0, 0.0)
	bp.spread = 26.0
	bp.initial_velocity_min = 0.4
	bp.initial_velocity_max = 1.05
	bp.gravity = Vector3(0.0, 1.25, 0.0)
	bp.scale_min = 0.035
	bp.scale_max = 0.10
	_bubbles.process_material = bp
	var bq := SphereMesh.new()
	bq.radius = 0.055
	bq.height = 0.11
	bq.radial_segments = 6
	bq.rings = 4
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(0.82, 0.96, 1.0, 0.56)
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.roughness = 0.03
	bm.metallic = 0.38
	bm.clearcoat_enabled = true
	bm.clearcoat = 1.0
	bm.rim_enabled = true
	bm.rim = 1.0
	bq.material = bm
	_bubbles.draw_pass_1 = bq
	diver.bubble_anchor.add_child(_bubbles)

	var soft_silt_tex := PropMeshes.make_soft_dot_texture(64, 0.08)
	var fine_dot_tex := PropMeshes.make_soft_dot_texture(64, 0.24)

	# 2. Billowing particle-based ground silt cloud provoked near floors/walls
	_silt = GPUParticles3D.new()
	_silt.emitting = false
	_silt.amount = 96
	_silt.lifetime = 5.4
	_silt.local_coords = false
	var sp := ParticleProcessMaterial.new()
	sp.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	sp.emission_box_extents = Vector3(1.15, 0.35, 1.15)
	sp.direction = Vector3(0.0, 0.22, 0.0)
	sp.spread = 135.0
	sp.initial_velocity_min = 0.14
	sp.initial_velocity_max = 0.58
	sp.gravity = Vector3(0.0, -0.028, 0.0)
	sp.scale_min = 0.9
	sp.scale_max = 2.2
	_silt.process_material = sp
	var sq := QuadMesh.new()
	sq.size = Vector2(0.85, 0.85)
	var sm := StandardMaterial3D.new()
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sm.albedo_texture = soft_silt_tex
	sm.albedo_color = Color(0.30, 0.28, 0.20, 0.32)
	sq.material = sm
	_silt.draw_pass_1 = sq
	add_child(_silt)
	_silt.position = Vector3(0.0, -0.62, 0.0)

	# 2a. Swirling tiny tumbling sand grains & micro-pebbles kicked up when swimming near the bottom!
	_sand_swirl = GPUParticles3D.new()
	_sand_swirl.name = "SwirlingSandPebbles"
	_sand_swirl.emitting = false
	_sand_swirl.amount = 140
	_sand_swirl.lifetime = 2.6
	_sand_swirl.local_coords = false
	var sand_p := ParticleProcessMaterial.new()
	sand_p.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	sand_p.emission_box_extents = Vector3(1.15, 0.35, 1.15)
	sand_p.direction = Vector3(0.0, 0.55, 1.0)
	sand_p.spread = 85.0
	sand_p.initial_velocity_min = 0.55
	sand_p.initial_velocity_max = 1.65
	sand_p.angular_velocity_min = -180.0
	sand_p.angular_velocity_max = 180.0
	sand_p.turbulence_enabled = true
	sand_p.turbulence_noise_strength = 1.35
	sand_p.turbulence_noise_scale = 2.2
	sand_p.gravity = Vector3(0.0, -0.65, 0.0)
	sand_p.damping_min = 0.35
	sand_p.damping_max = 0.85
	sand_p.scale_min = 0.45
	sand_p.scale_max = 1.55
	_sand_swirl.process_material = sand_p
	var sand_mesh := SphereMesh.new()
	sand_mesh.radius = 0.022
	sand_mesh.height = 0.036
	sand_mesh.radial_segments = 6
	sand_mesh.rings = 3
	var sand_mat := StandardMaterial3D.new()
	var sc: Color = _cave.theme.silt_tint if (_cave and _cave.theme) else Color(0.42, 0.40, 0.32)
	sand_mat.albedo_color = Color(clampf(sc.r * 1.15, 0.12, 0.9), clampf(sc.g * 1.12, 0.12, 0.9), clampf(sc.b * 1.10, 0.12, 0.9))
	sand_mat.roughness = 0.86
	sand_mesh.material = sand_mat
	_sand_swirl.draw_pass_1 = sand_mesh
	add_child(_sand_swirl)
	_sand_swirl.position = Vector3(0.0, -0.78, 0.25)

	# 2b. Real 3D volumetric provoked silt FogVolume hovering low around the diver
	var snoise := FastNoiseLite.new()
	snoise.seed = 909
	snoise.frequency = 0.14
	snoise.fractal_octaves = 2
	var sntex := NoiseTexture3D.new()
	sntex.noise = snoise
	sntex.width = 32
	sntex.height = 16
	sntex.depth = 32
	sntex.seamless = true

	_silt_fog = FogVolume.new()
	_silt_fog.name = "ProvokedSiltFog"
	_silt_fog.size = Vector3(9.5, 3.6, 9.5)
	_silt_fog.position = Vector3(0.0, -0.65, 0.0)
	_silt_fog.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
	_silt_fog_mat = FogMaterial.new()
	_silt_fog_mat.density = 0.0
	_silt_fog_mat.albedo = Color(0.28, 0.26, 0.18)
	_silt_fog_mat.emission = Color(0.0, 0.0, 0.0)
	_silt_fog_mat.height_falloff = 1.4
	_silt_fog_mat.edge_fade = 0.72
	_silt_fog_mat.density_texture = sntex
	_silt_fog.material = _silt_fog_mat
	add_child(_silt_fog)

	# 3. Rare fine-grained round marine snow / cave dust surrounding the diver
	_marine_snow = GPUParticles3D.new()
	_marine_snow.emitting = true
	_marine_snow.amount = 46
	_marine_snow.lifetime = 7.5
	_marine_snow.local_coords = false
	var mp := ParticleProcessMaterial.new()
	mp.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mp.emission_box_extents = Vector3(8.0, 5.5, 8.0)
	mp.direction = Vector3(0.15, 0.10, -0.08)
	mp.spread = 180.0
	mp.initial_velocity_min = 0.03
	mp.initial_velocity_max = 0.11
	mp.gravity = Vector3(0.0, -0.01, 0.0)
	mp.scale_min = 0.42
	mp.scale_max = 0.92
	_marine_snow.process_material = mp
	var mq := QuadMesh.new()
	mq.size = Vector2(0.038, 0.038)
	var mm := StandardMaterial3D.new()
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mm.albedo_texture = fine_dot_tex
	mm.albedo_color = Color(0.72, 0.86, 0.94, 0.28)
	mm.roughness = 0.25
	mm.metallic = 0.45
	mq.material = mm
	_marine_snow.draw_pass_1 = mq
	add_child(_marine_snow)


func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_yaw -= event.relative.x * MOUSE_SENS
		_pitch = clampf(_pitch - event.relative.y * MOUSE_SENS, -1.42, 1.35)
		_apply_rig_rotation()

	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_I:
			invert_controller_y = not invert_controller_y
			tool_event.emit("light")
		elif event.keycode == KEY_EQUAL or event.keycode == KEY_KP_ADD:
			_cam_dist = clampf(_cam_dist - 0.55, CAM_DIST_MIN, CAM_DIST_MAX)
		elif event.keycode == KEY_MINUS or event.keycode == KEY_KP_SUBTRACT:
			_cam_dist = clampf(_cam_dist + 0.55, CAM_DIST_MIN, CAM_DIST_MAX)
		elif event.keycode == KEY_LEFT:
			_step_lamp_level(-1)
		elif event.keycode == KEY_RIGHT:
			_step_lamp_level(1)
		elif event.keycode == KEY_C:
			_cycle_glow_color(1)

	if event.is_action_pressed("toggle_light"):
		_toggle_light()
	elif event.is_action_pressed("cycle_beam"):
		_cycle_beam()
	elif event.is_action_pressed("throw_glowstick"):
		_throw_glowstick()
	elif event.is_action_pressed("sonar_ping"):
		_trigger_sonar()
	elif event.is_action_pressed("interact"):
		_try_interact()

	# Scroll wheel cycles glowstick color; Left-click travels/interacts when aimed at a clearing signpost!
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_cycle_glow_color(1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cycle_glow_color(-1)
		elif event.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			var tgt := _find_targeted_site_post()
			if not tgt.is_empty():
				tool_event.emit("light")
				site_travel_requested.emit(int(tgt["archetype"]), bool(tgt["is_random"]), tgt["name"])

	# === PS5 DualSense / Standard Gamepad Buttons ===
	if event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_Y: # Triangle: toggle headlamp on/off
				_toggle_light()
			JOY_BUTTON_B: # Circle: quick red-light stealth / night-vision toggle (unique)
				_toggle_red_light()
			JOY_BUTTON_X: # Square: drop/throw glowstick
				_throw_glowstick()
			JOY_BUTTON_LEFT_SHOULDER: # L1: previous glowstick color
				_cycle_glow_color(-1)
			JOY_BUTTON_RIGHT_SHOULDER: # R1: next glowstick color
				_cycle_glow_color(1)
			JOY_BUTTON_DPAD_RIGHT: # Increase headlamp intensity (0 -> 5)
				_step_lamp_level(1)
			JOY_BUTTON_DPAD_LEFT: # Decrease headlamp intensity (5 -> 0)
				_step_lamp_level(-1)
			JOY_BUTTON_RIGHT_STICK: # R3: Sonar Ping
				_trigger_sonar()
			JOY_BUTTON_BACK, JOY_BUTTON_TOUCHPAD: # Share / Touchpad click: Rescue / Activate Beacon
				_try_interact()


func _toggle_light() -> void:
	if not lamp_on or lamp_level == 0:
		if lamp_level == 0:
			lamp_level = _prev_lamp_level
		lamp_on = true
	else:
		lamp_on = false
	var active_lvl := lamp_level if (lamp_on and headlamp_energy > 0.0) else 0
	beam_mode = 0 if active_lvl == 0 else (2 if active_lvl >= 5 else 1)
	diver.set_beam_level(active_lvl, is_submerged)
	tool_event.emit("light")


func _toggle_red_light() -> void:
	if lamp_on and lamp_level == 1:
		lamp_level = clampi(_prev_lamp_level, 2, 5)
	else:
		if lamp_level >= 2:
			_prev_lamp_level = lamp_level
		lamp_level = 1
		if headlamp_energy > 0.0:
			lamp_on = true
	var active_lvl := lamp_level if (lamp_on and headlamp_energy > 0.0) else 0
	beam_mode = 0 if active_lvl == 0 else (2 if active_lvl >= 5 else 1)
	diver.set_beam_level(active_lvl, is_submerged)
	tool_event.emit("light")


func _cycle_beam() -> void:
	_step_lamp_level(1 if lamp_level < 5 else -5)


func _step_lamp_level(dir: int) -> void:
	lamp_level = clampi(lamp_level + dir, 0, 5)
	if lamp_level >= 2:
		_prev_lamp_level = lamp_level
	if lamp_level == 0:
		lamp_on = false
	elif dir > 0 and not lamp_on and headlamp_energy > 0.0:
		lamp_on = true
	var active_lvl := lamp_level if (lamp_on and headlamp_energy > 0.0) else 0
	beam_mode = 0 if active_lvl == 0 else (2 if active_lvl >= 5 else 1)
	diver.set_beam_level(active_lvl, is_submerged)
	tool_event.emit("light")


func _cycle_glow_color(dir: int) -> void:
	var n := GLOW_TYPES.size()
	var step := 1 if dir >= 0 else -1
	for k in range(1, n + 1):
		var cand := (active_glow_color_idx + step * k + n * 4) % n
		if glow_counts[cand] > 0:
			active_glow_color_idx = cand
			glowsticks_left = glow_counts[cand]
			return
	# All tiers are currently depleted; keep current slot
	glowsticks_left = glow_counts[active_glow_color_idx]


func apply_rig(new_rig_id: int) -> void:
	rig_id = clampi(new_rig_id, 0, RIG_PRESETS.size() - 1)
	var p: Dictionary = RIG_PRESETS[rig_id]
	rig_max_oxygen = float(p["o2"])
	rig_lamp_drain_mul = float(p["drain_mul"])
	rig_silt_mul = float(p["silt_mul"])
	var caps_raw: Array = p["caps"]
	for i in range(4):
		glow_caps[i] = int(caps_raw[i])
		glow_counts[i] = glow_caps[i]
	glowsticks_left = glow_counts[active_glow_color_idx]
	oxygen = rig_max_oxygen
	headlamp_energy = MAX_HEADLAMP_ENERGY
	if diver:
		diver.set_rig_visual(rig_id)
		diver.update_oxygen_visual(1.0)
	tool_event.emit("refill")
	gear_changed.emit(p["name"], p["desc"])


func refill_flares() -> void:
	for i in range(4):
		glow_counts[i] = glow_caps[i]
	glowsticks_left = glow_counts[active_glow_color_idx]
	headlamp_energy = MAX_HEADLAMP_ENERGY
	tool_event.emit("refill")
	flares_refilled.emit()


func reset_for_site(cave: CaveGenerator, rescue: RescueMission) -> void:
	_cave = cave
	_rescue = rescue
	max_depth_reached = 0.0
	silt_level = 0.0
	ambient_murk = 0.0
	oxygen = rig_max_oxygen
	headlamp_energy = MAX_HEADLAMP_ENERGY
	for i in range(4):
		glow_counts[i] = glow_caps[i]
	glowsticks_left = glow_counts[active_glow_color_idx]
	is_submerged = false
	velocity = Vector3.ZERO
	_blackout = 0.0
	_sonar_active = false
	_sonar_hint_timer = 0.0
	_sonar_cooldown = 0.0


func _find_targeted_site_post() -> Dictionary:
	if not _cave or not _cave.dressing:
		return {}
	var best: Dictionary = {}
	var best_score := 999.0
	var cam_fwd := -camera.global_transform.basis.z
	var cam_pos := camera.global_position
	for sp in _cave.dressing.site_posts:
		var sp_p: Vector3 = sp["pos"] + Vector3(0.0, 1.0, 0.0)
		var d_player := global_position.distance_to(sp["pos"])
		var to_sp := sp_p - cam_pos
		var d_cam := to_sp.length()
		if d_player < 2.6:
			if d_player < best_score:
				best_score = d_player
				best = sp
		elif d_cam < 11.5 and d_cam > 0.2:
			var dot := cam_fwd.dot(to_sp / d_cam)
			if dot > 0.965: # ~15 deg comfortable gaze cone for direct click-to-travel!
				var sc := d_cam * (1.0 - dot + 0.02)
				if sc < best_score:
					best_score = sc
					best = sp
	return best


func _try_interact() -> void:
	if _rescue and _rescue.try_rescue(global_position):
		# Emergency buddy-air transfer refills O2, headlamp battery & all flare tiers (incl. rare Blue XL)!
		oxygen = rig_max_oxygen
		headlamp_energy = MAX_HEADLAMP_ENERGY
		for gi in range(4):
			glow_counts[gi] = glow_caps[gi]
		glowsticks_left = glow_counts[active_glow_color_idx]
		tool_event.emit("rescue")
		return
	if _cave and _cave.dressing:
		var dr := _cave.dressing
		var tgt := _find_targeted_site_post()
		if not tgt.is_empty():
			tool_event.emit("light")
			site_travel_requested.emit(int(tgt["archetype"]), bool(tgt["is_random"]), tgt["name"])
			return
		if dr.flare_crate_pos != Vector3.ZERO and global_position.distance_to(dr.flare_crate_pos) < 2.8:
			refill_flares()
			return
		for gs in dr.gear_stations:
			if global_position.distance_to(gs["pos"]) < 2.2:
				apply_rig(int(gs["id"]))
				return
	var bname := _cave.try_activate_beacon(global_position)
	if bname != "":
		tool_event.emit("beacon")


func _apply_rig_rotation() -> void:
	camera_rig.rotation = Vector3(_smooth_pitch, _smooth_yaw, 0.0)


func _stick_vec(axis_x: int, axis_y: int) -> Vector2:
	var raw := Vector2(Input.get_joy_axis(0, axis_x), Input.get_joy_axis(0, axis_y))
	var len := raw.length()
	if len < PAD_DEADZONE:
		return Vector2.ZERO
	var scaled := (len - PAD_DEADZONE) / (1.0 - PAD_DEADZONE)
	return raw.normalized() * clampf(scaled, 0.0, 1.0)


func _throw_glowstick() -> void:
	if _glow_cooldown > 0.0:
		return
	var idx := active_glow_color_idx
	if glow_counts[idx] <= 0:
		# Soft click feedback when this torch tier is depleted (switch with L1/R1 or Wheel!)
		tool_event.emit("flicker")
		return
	_glow_cooldown = 0.24
	glow_counts[idx] = maxi(0, glow_counts[idx] - 1)
	glowsticks_left = glow_counts[idx]
	var cfg: Dictionary = GLOW_TYPES[idx]
	var dir := -camera.global_transform.basis.z
	dir.y = clampf(dir.y, -0.7, 0.65)
	dir = dir.normalized()

	# Ray-check against cave SDF so glowsticks NEVER spawn clipped inside rock walls
	var origin := diver.global_position + Vector3(0.0, 0.34, 0.0)
	var hit := _cave.sdf.ray_to_surface(origin, dir, 0.95, 0.12)
	var spawn_dist := clampf(hit["dist"] - 0.22, 0.18, 0.72) if hit["hit"] else 0.72
	var spawn_p := origin + dir * spawn_dist

	# Toss cleanly in both dry cave air and underwater; tiny pink markers toss effortlessly!
	var throw_speed := (4.6 if is_submerged else 5.4) + (0.6 if idx == 3 else (-0.4 if idx == 0 else 0.0))
	var lift := Vector3.UP * (0.65 if is_submerged else 1.35)
	var gs := Glowstick.create(
		spawn_p,
		dir * throw_speed + lift + velocity * 0.25,
		cfg["col"],
		float(cfg["radius"]),
		float(cfg["length"]),
		float(cfg["energy"]),
		float(cfg["range"]),
		float(cfg["emit"]),
		float(cfg["shimmer"]),
		float(cfg["w_grav"]),
		float(cfg["w_damp"]),
		bool(cfg["hover"])
	)
	get_parent().add_child(gs)
	# Auto-cycle seamlessly to the next in-stock glowstick when this tier empties!
	if glow_counts[idx] <= 0:
		_cycle_glow_color(1)
	tool_event.emit("glowstick")


func _trigger_sonar() -> void:
	if _sonar_cooldown > 0.0:
		return
	_sonar_active = true
	_sonar_radius = 0.2
	_sonar_origin = global_position
	_sonar_cooldown = 2.6
	_sonar_hint_timer = 4.5
	sonar_triggered.emit(_sonar_origin)


func _physics_process(delta: float) -> void:
	if not active:
		# Keep subtle breathing idle animation on title screen
		diver.update_animation(delta, false, 0.0, false, -0.1, true, 0.0)
		return

	if _glow_cooldown > 0.0:
		_glow_cooldown = maxf(0.0, _glow_cooldown - delta)
	# Per-tier regeneration (BLUE XL stays rare with 0 regen; PINK trails replenish steadily!)
	for gi in range(GLOW_TYPES.size()):
		var regen_t: float = float(GLOW_TYPES[gi]["regen"])
		var max_c: int = glow_caps[gi]
		if regen_t > 0.0 and glow_counts[gi] < max_c:
			_glow_regen_timers[gi] += delta
			var interval := regen_t * (1.0 if not is_submerged else 1.35)
			if _glow_regen_timers[gi] >= interval:
				_glow_regen_timers[gi] = 0.0
				glow_counts[gi] += 1
				# Auto-select newly available stock if current slot was empty
				if glow_counts[active_glow_color_idx] <= 0:
					active_glow_color_idx = gi
	glowsticks_left = glow_counts[active_glow_color_idx]

	# Headlamp energy resource drain (scaled by equipped rig!); recharges at surface air!
	if is_submerged:
		if lamp_on and headlamp_energy > 0.0:
			headlamp_energy = maxf(0.0, headlamp_energy - float(LAMP_DRAIN[lamp_level]) * rig_lamp_drain_mul * delta)
			if headlamp_energy <= 0.0:
				beam_mode = 0
				diver.set_beam_level(0, is_submerged)
				tool_event.emit("flicker")
	else:
		if headlamp_energy < MAX_HEADLAMP_ENERGY:
			var was_empty := headlamp_energy <= 0.0
			headlamp_energy = minf(MAX_HEADLAMP_ENERGY, headlamp_energy + 32.0 * delta)
			if was_empty and lamp_on and headlamp_energy > 4.0:
				beam_mode = 2 if lamp_level >= 5 else 1
				diver.set_beam_level(lamp_level, is_submerged)

	# === PS5 Right Stick Look (with INVERTED Y AXIS!) ===
	var r_stick := _stick_vec(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)
	if r_stick.length_squared() > 0.0:
		_yaw -= r_stick.x * PAD_LOOK_SENS * delta
		# Pushing stick UP (r_stick.y < 0) looks DOWN when inverted, UP when normal
		var y_sign := 1.0 if invert_controller_y else -1.0
		_pitch = clampf(_pitch + r_stick.y * y_sign * PAD_LOOK_SENS * 0.9 * delta, -1.42, 1.35)

	# D-Pad Up / Down or Arrow Up / Down smoothly zoom camera (all the way into 1st person!)
	if Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_UP) or Input.is_key_pressed(KEY_UP):
		_cam_dist = clampf(_cam_dist - 3.2 * delta, CAM_DIST_MIN, CAM_DIST_MAX)
	elif Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_DOWN) or Input.is_key_pressed(KEY_DOWN):
		_cam_dist = clampf(_cam_dist + 3.2 * delta, CAM_DIST_MIN, CAM_DIST_MAX)

	# Silky camera rig damping for smooth orbiting
	_smooth_yaw = lerp_angle(_smooth_yaw, _yaw, clampf(delta * 18.0, 0.0, 1.0))
	_smooth_pitch = lerpf(_smooth_pitch, _pitch, clampf(delta * 18.0, 0.0, 1.0))
	_apply_rig_rotation()

	# Combine Keyboard + PS5 Left Stick movement smoothly
	var kb_vec := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var pad_vec := _stick_vec(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)
	var in_vec := kb_vec + pad_vec
	if in_vec.length_squared() > 1.0:
		in_vec = in_vec.normalized()

	var l2 := Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT)
	var r2 := Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT)
	var pad_up := Input.is_joy_button_pressed(0, JOY_BUTTON_A) or r2 > 0.15
	var pad_down := l2 > 0.15
	var want_up := Input.is_action_pressed("move_up") or pad_up
	var want_down := Input.is_action_pressed("move_down") or pad_down
	var sprinting := Input.is_action_pressed("sprint") or Input.is_joy_button_pressed(0, JOY_BUTTON_LEFT_STICK)

	# Determine submerged state using CaveSDF.is_underwater() so deep air-filled caverns are truly breathable!
	var diver_head_y := global_position.y + 0.36
	var now_submerged := _cave.sdf.is_underwater(Vector3(global_position.x, diver_head_y, global_position.z))
	if now_submerged != is_submerged:
		is_submerged = now_submerged
		_splash_flash = 0.85
		diver.set_beam_level(lamp_level if (lamp_on and headlamp_energy > 0.0) else 0, is_submerged)
		splash_occurred.emit(is_submerged)

	var cam_basis := camera.global_transform.basis

	if is_submerged:
		# Smooth 6DOF underwater cave-diving movement aligned with camera look direction
		var desired := cam_basis.x * in_vec.x + cam_basis.z * in_vec.y
		if want_up:
			var up_amt := maxf(r2, 1.0 if (Input.is_action_pressed("move_up") or Input.is_joy_button_pressed(0, JOY_BUTTON_A)) else 0.0)
			desired += Vector3.UP * (0.88 * up_amt)
		if want_down:
			var dn_amt := maxf(l2, 1.0 if Input.is_action_pressed("move_down") else 0.0)
			desired -= Vector3.UP * (0.88 * dn_amt)
		if desired.length_squared() > 1.0:
			desired = desired.normalized()

		var actively_swimming := in_vec.length() > 0.08 or want_up or want_down
		var speed := SWIM_FAST_SPEED if sprinting else SWIM_SPEED
		var target_vel := desired * speed

		# Gentle undulating subterranean current drift + very slow negative buoyancy when idle!
		_drift_time += delta
		var current_drift := Vector3(
			sin(_drift_time * 0.24 + global_position.z * 0.07) * 0.34,
			sin(_drift_time * 0.19 + global_position.x * 0.08) * 0.06,
			cos(_drift_time * 0.21 + global_position.x * 0.06) * 0.28
		)
		if actively_swimming:
			target_vel += current_drift * 0.45
		else:
			target_vel += current_drift
			target_vel.y -= 0.22 # Slow serene sink unless actively swimming!

		var accel := 4.4 if actively_swimming else 1.85
		velocity = velocity.lerp(target_vel, clampf(delta * accel, 0.0, 1.0))

		# Smooth shoreline exit assist: swimming forward near the surface against a bank lifts you right out!
		if global_position.y > CaveSDF.WATER_LEVEL - 1.45:
			if want_up:
				velocity.y = maxf(velocity.y, 5.8)
			elif is_on_wall() and in_vec.length() > 0.25:
				velocity.y = maxf(velocity.y, 4.6)

		# Free-orbit camera: only turn diver when actually swimming forward/actively moving!
		if in_vec.length() > 0.12 or want_up or want_down:
			diver.rotation.y = lerp_angle(diver.rotation.y, _smooth_yaw, clampf(delta * 7.2, 0.0, 1.0))

		camera.fov = lerpf(camera.fov, 76.0 if sprinting else 70.0, delta * 4.0)
		# Smooth 3rd-person -> 1st-person zoom transition keeping the diver's rig & lights alive!
		var target_len := _cam_dist + (0.30 if (sprinting and _cam_dist > 0.85) else 0.0)
		spring_arm.spring_length = lerpf(spring_arm.spring_length, target_len, delta * 8.0)
		var fp_blend := clampf((0.90 - spring_arm.spring_length) / 0.72, 0.0, 1.0)
		spring_arm.position = Vector3(0.18, 0.18, 0.0).lerp(Vector3.ZERO, fp_blend)
		camera_rig.position = Vector3(0.0, 0.60, 0.0).lerp(Vector3(0.0, 0.42, 0.0), fp_blend)
		_is_fp = spring_arm.spring_length < 0.62
		diver.set_first_person(_is_fp)
		if _is_fp:
			diver.rotation.y = lerp_angle(diver.rotation.y, _smooth_yaw, clampf(delta * 16.0, 0.0, 1.0))

		# Drain oxygen — hydrostatic pressure compresses gas so deeper dives consume O2 faster!
		var depth_now := maxf(CaveSDF.WATER_LEVEL - global_position.y, 0.0)
		var pressure_mul := 1.0 + depth_now * 0.018 # 1.0x surface -> 1.94x at -52m
		var drain := (1.48 if sprinting else 1.0) * pressure_mul
		oxygen = maxf(0.0, oxygen - drain * delta)
		_refill_sfx_done = false

		# Periodic scuba exhale bubble bursts
		_bubble_timer -= delta
		if _bubble_timer <= 0.0:
			_bubbles.emitting = true
			_bubble_timer = randf_range(1.8, 3.2)
		elif _bubble_timer < 1.3:
			_bubbles.emitting = false

		# Localized passing mud/silt pockets + provoked silt-out when kicking near walls/floor!
		var zone_murk := 0.0
		for mz in MURK_ZONES:
			var dist_mz: float = global_position.distance_to(mz["pos"])
			var rad_mz: float = mz["r"]
			if dist_mz < rad_mz:
				var drift := 0.72 + 0.28 * sin(Time.get_ticks_msec() * 0.0005 + mz["pos"].x)
				zone_murk = maxf(zone_murk, (1.0 - dist_mz / rad_mz) * mz["strength"] * drift)
		ambient_murk = lerpf(ambient_murk, zone_murk, clampf(delta * 2.4, 0.0, 1.0))

		var floor_dist := 99.0
		var hit_d := _cave.sdf.ray_to_surface(global_position, Vector3.DOWN, 3.6, 0.3)
		if hit_d["hit"]:
			floor_dist = hit_d["dist"]
		var wall_clear := -_cave.sdf.evaluate(global_position)
		var spd := velocity.length()
		var near_surface := floor_dist < 2.8 or (wall_clear > 0.0 and wall_clear < 1.95)

		if near_surface and spd > 0.95:
			# Stir up mud faster when sprinting / kicking hard close to limestone & silt!
			var provoke := clampf((spd - 0.7) / 5.0, 0.22, 1.5) * (1.85 if sprinting else 1.0)
			if zone_murk > 0.05:
				provoke *= 1.55
			silt_level = minf(1.0, silt_level + provoke * 0.30 * rig_silt_mul * delta)
			_silt.emitting = true
		else:
			# Calm hovering slowly lets silt settle back down!
			silt_level = maxf(0.0, silt_level - 0.11 * delta)
			_silt.emitting = silt_level > 0.35 and spd > 0.6

		# Swirl tiny pebbles & sand grains up from the bottom when swimming close past the floor!
		if _sand_swirl:
			_sand_swirl.emitting = floor_dist < 2.8 and spd > 0.65
			if floor_dist < 2.8:
				_sand_swirl.global_position = Vector3(global_position.x, global_position.y - floor_dist + 0.14, global_position.z)
	else:
		# Dry cavern exploration / walking on ledges
		var fwd := -cam_basis.z
		var right := cam_basis.x
		var move_dir := right * in_vec.x - fwd * in_vec.y
		move_dir.y = 0.0
		if move_dir.length_squared() > 0.001:
			move_dir = move_dir.normalized()

		var speed := SPRINT_SPEED if sprinting else WALK_SPEED
		if is_on_floor():
			velocity.x = lerpf(velocity.x, move_dir.x * speed, delta * 12.0)
			velocity.z = lerpf(velocity.z, move_dir.z * speed, delta * 12.0)
			if want_up:
				velocity.y = JUMP_VEL
			if move_dir.length() > 0.2:
				_step_timer -= delta
				if _step_timer <= 0.0:
					_step_timer = 0.34 if sprinting else 0.46
					tool_event.emit("step")
		else:
			velocity.x = lerpf(velocity.x, move_dir.x * speed, delta * 3.5)
			velocity.z = lerpf(velocity.z, move_dir.z * speed, delta * 3.5)

		# Smooth climbing / vaulting straight out of pool onto shoreline slopes
		if global_position.y < CaveSDF.WATER_LEVEL + 0.85 and (want_up or (is_on_wall() and move_dir.length() > 0.25)):
			velocity.y = maxf(velocity.y, 6.2 if want_up else 4.2)
		elif is_on_wall() and not is_on_floor() and move_dir.length() > 0.35 and velocity.y > -2.5:
			# Subtle steep-slope scramble assist when pushing into damp rock banks
			velocity.y = maxf(velocity.y, 2.8)
		else:
			velocity.y -= GRAVITY * delta

		# Free-orbit camera on land: turn diver smoothly toward travel direction when walking!
		if move_dir.length() > 0.12:
			var move_yaw := atan2(-move_dir.x, -move_dir.z)
			diver.rotation.y = lerp_angle(diver.rotation.y, move_yaw, clampf(delta * 9.0, 0.0, 1.0))

		camera.fov = lerpf(camera.fov, 76.0 if sprinting and move_dir.length() > 0.2 else 72.0, delta * 5.0)
		# Smooth 3rd-person -> 1st-person zoom transition on land too!
		spring_arm.spring_length = lerpf(spring_arm.spring_length, _cam_dist, delta * 8.0)
		var fp_blend := clampf((0.90 - spring_arm.spring_length) / 0.72, 0.0, 1.0)
		spring_arm.position = Vector3(0.18, 0.18, 0.0).lerp(Vector3.ZERO, fp_blend)
		camera_rig.position = Vector3(0.0, 0.60, 0.0).lerp(Vector3(0.0, 0.42, 0.0), fp_blend)
		_is_fp = spring_arm.spring_length < 0.62
		diver.set_first_person(_is_fp)
		if _is_fp:
			diver.rotation.y = lerp_angle(diver.rotation.y, _smooth_yaw, clampf(delta * 16.0, 0.0, 1.0))
		_bubbles.emitting = false
		_silt.emitting = false
		if _sand_swirl:
			_sand_swirl.emitting = false
		ambient_murk = lerpf(ambient_murk, 0.0, clampf(delta * 3.0, 0.0, 1.0))
		silt_level = maxf(0.0, silt_level - 0.28 * delta)

		if oxygen < rig_max_oxygen:
			oxygen = minf(rig_max_oxygen, oxygen + 76.0 * delta)
			if not _refill_sfx_done:
				_refill_sfx_done = true
				tool_event.emit("refill")

	move_and_slide()

	# Brush aside any lightweight glowsticks/torches in our path instead of stopping on them!
	var p_spd := velocity.length()
	if p_spd > 0.25:
		for node in get_tree().get_nodes_in_group("glowsticks"):
			var gs := node as RigidBody3D
			if gs == null:
				continue
			var delta_v := gs.global_position - (global_position - Vector3(0.0, 0.35, 0.0))
			var dist := delta_v.length()
			if dist < 0.85 and dist > 0.001:
				var away := delta_v / dist
				var push := (velocity.normalized() * 0.65 + away * 0.55).normalized()
				var strength := clampf(p_spd * 0.85, 1.4, 4.8) * (1.0 - dist / 0.85 + 0.35)
				gs.apply_central_impulse(push * strength * gs.mass * (delta * 18.0))
				gs.apply_torque_impulse(Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * 0.06)

	# Animate articulated diver character + diegetic O2 tank bar + deep headlamp flicker!
	var o2_pct := oxygen / rig_max_oxygen
	var cur_depth := maxf(CaveSDF.WATER_LEVEL - global_position.y, 0.0)
	diver.update_oxygen_visual(o2_pct)
	if diver.update_headlamp_stress(delta, cur_depth, is_submerged):
		tool_event.emit("flicker")
	diver.update_animation(delta, is_submerged, velocity.length(), sprinting, _smooth_pitch, is_on_floor(), in_vec.x)

	# Subtle rare marine snow underwater & very faint fine cave dust in dry air
	var snow_mat := (_marine_snow.draw_pass_1.material as StandardMaterial3D)
	snow_mat.albedo_color = Color(0.56, 0.86, 0.96, 0.34) if is_submerged else Color(0.80, 0.90, 0.96, 0.16)

	# Handle O2 blackout & safe cenote respawn
	if oxygen <= 0.0:
		_blackout = minf(1.0, _blackout + delta * 1.1)
		if _blackout >= 1.0:
			global_position = _spawn_pos
			velocity = Vector3.ZERO
			oxygen = rig_max_oxygen
			is_submerged = false
			_blackout = 0.0
			reset_camera_for_play()
			respawned.emit()
	else:
		_blackout = maxf(0.0, _blackout - delta * 1.6)

	var low_o2 := clampf((0.28 - o2_pct) / 0.28, 0.0, 1.0) if is_submerged else 0.0
	if low_o2 > 0.25:
		_o2_low_beep_timer -= delta
		if _o2_low_beep_timer <= 0.0:
			_o2_low_beep_timer = lerpf(1.3, 0.45, low_o2)
			tool_event.emit("low_o2")

	# Sonar expanding ring shader uniforms
	if _sonar_cooldown > 0.0:
		_sonar_cooldown = maxf(0.0, _sonar_cooldown - delta)
	if _sonar_hint_timer > 0.0:
		_sonar_hint_timer = maxf(0.0, _sonar_hint_timer - delta)
	if _sonar_active:
		_sonar_radius += delta * 32.0
		var str_val := clampf(1.0 - _sonar_radius / 58.0, 0.0, 1.0)
		_cave.set_sonar(_sonar_origin, _sonar_radius, str_val)
		if _sonar_radius >= 58.0:
			_sonar_active = false
			_cave.set_sonar(_sonar_origin, -10.0, 0.0)

	# Fullscreen underwater post-FX reacts to ACTUAL camera position!
	var cam_sub := _cave.sdf.is_underwater(camera.global_position)
	_splash_flash = maxf(0.0, _splash_flash - delta * 2.4)
	var depth := maxf(CaveSDF.WATER_LEVEL - global_position.y, 0.0)
	var elevation := global_position.y - CaveSDF.WATER_LEVEL
	if depth > max_depth_reached:
		max_depth_reached = depth
	# Drive 3D volumetric provoked silt fog bank around the diver
	if _silt_fog_mat:
		_silt_fog_mat.density = (silt_level * 1.15) if is_submerged else 0.0

	if _fx_mat:
		_cur_submerged = lerpf(_cur_submerged, 1.0 if cam_sub else 0.0, clampf(delta * 14.0, 0.0, 1.0))
		var total_murk := clampf(ambient_murk * 0.65 + silt_level * 0.92, 0.0, 1.0) if cam_sub else 0.0
		# Smooth oily-glass mixing blur when crossing a deep halocline density layer!
		var hc_blur := 0.0
		if cam_sub:
			var cp := camera.global_position
			for hl in _cave.halocline_layers:
				var hp: Vector3 = hl["pos"]
				var hr: float = hl["r"]
				if Vector2(cp.x - hp.x, cp.z - hp.z).length() < hr:
					var dy := absf(cp.y - hp.y)
					if dy < 1.35:
						hc_blur = maxf(hc_blur, clampf(1.0 - dy / 1.35, 0.0, 1.0))
		_fx_mat.set_shader_parameter("submerged", _cur_submerged)
		_fx_mat.set_shader_parameter("depth_norm", clampf(depth / 52.0, 0.0, 1.0))
		_fx_mat.set_shader_parameter("low_o2", low_o2)
		_fx_mat.set_shader_parameter("splash_flash", _splash_flash)
		_fx_mat.set_shader_parameter("blackout", _blackout)
		_fx_mat.set_shader_parameter("silt_haze", total_murk)
		_fx_mat.set_shader_parameter("halocline_blur", hc_blur)

	var zone := _cave.sdf.get_zone_name(global_position)
	var nearest := _cave.get_nearest_unactivated_beacon(global_position)
	var can_interact := false
	var interact_label := ""
	if _rescue and _rescue.is_player_near_survivor(global_position):
		# Auto-rescue seamlessly if diver swims right up close (< 2.8m), or prompt from 4.2m!
		if global_position.distance_to(_rescue.survivor_pos) < 2.8:
			_try_interact()
		else:
			can_interact = true
			interact_label = "RESCUE DIVER  ·  E / TOUCHPAD"
	elif _cave and _cave.dressing and not _find_targeted_site_post().is_empty():
		var tgt := _find_targeted_site_post()
		can_interact = true
		interact_label = "TRAVEL TO %s  ·  E / CLICK" % tgt["name"]
	elif _cave and _cave.dressing and _cave.dressing.flare_crate_pos != Vector3.ZERO and global_position.distance_to(_cave.dressing.flare_crate_pos) < 2.8:
		can_interact = true
		interact_label = "REFILL ALL FLARES & BATTERY  ·  E / TOUCHPAD"
	elif _cave and _cave.dressing:
		for gs in _cave.dressing.gear_stations:
			if global_position.distance_to(gs["pos"]) < 2.2:
				var gid: int = int(gs["id"])
				can_interact = true
				interact_label = ("%s RIG (EQUIPPED)" % gs["name"]) if gid == rig_id else ("EQUIP %s RIG  ·  E / TOUCHPAD" % gs["name"])
				break
	if not can_interact and not nearest.is_empty() and nearest["dist"] < 3.8:
		# Auto-activate survey beacons on close touch (< 2.2m) so controllers never get stuck
		if nearest["dist"] < 2.2:
			_try_interact()
		else:
			can_interact = true
			interact_label = "ACTIVATE %s  ·  E / TOUCHPAD" % nearest["name"].to_upper()

	# Detect claustrophobic tight squeeze corridors via SDF clearance
	var clearance := -_cave.sdf.evaluate(global_position)
	var in_squeeze := clearance > 0.0 and clearance < 1.55
	var pressure_bar := 1.0 + depth * 0.1

	var mission_info: Dictionary = {}
	if _rescue:
		mission_info = _rescue.update_mission(delta, active, global_position, _smooth_yaw, max_depth_reached)

	state_changed.emit({
		"oxygen_pct": o2_pct,
		"oxygen_sec": oxygen,
		"pressure_bar": pressure_bar,
		"in_squeeze": in_squeeze,
		"silt_level": clampf(ambient_murk * 0.65 + silt_level * 0.92, 0.0, 1.0),
		"mission": mission_info,
		"depth": depth,
		"elevation": elevation,
		"max_depth": max_depth_reached,
		"submerged": is_submerged,
		"zone": zone,
		"heading_deg": fposmod(rad_to_deg(-_yaw), 360.0),
		"glowsticks": glow_counts[active_glow_color_idx],
		"glow_color_idx": active_glow_color_idx,
		"glow_counts": glow_counts,
		"glow_color_name": glow_color_names[active_glow_color_idx],
		"glow_color_tag": GLOW_TYPES[active_glow_color_idx]["tag"],
		"glow_color": glow_colors[active_glow_color_idx],
		"beam_mode": beam_mode,
		"lamp_level": lamp_level,
		"lamp_on": lamp_on,
		"headlamp_energy": headlamp_energy / MAX_HEADLAMP_ENERGY,
		"is_fp": _is_fp,
		"cam_dist": _cam_dist,
		"sonar_ready": _sonar_cooldown <= 0.0,
		"sonar_hint": _sonar_hint_timer > 0.0,
		"nearest_beacon": nearest,
		"can_interact": can_interact,
		"interact_label": interact_label,
		"beacons_done": _cave.activated_beacons,
		"beacons_total": _cave.beacon_nodes.size(),
		"invert_y": invert_controller_y,
	})
