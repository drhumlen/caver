extends Node3D
## Root scene controller for Cenote Obscura.
## Sets up Forward+ Environment, volumetric fog, cenote sunlight, cave generation,
## diving player, post-FX underwater overlay, procedural audio, and HUD.

## Default 0 picks a fresh random seed every launch; pass --seed=<id> to pin one.
@export var cave_seed: int = 0

const SURVEY_SITES := [1337, 6, 7, 8, 9, 4242, 1, 2, 3, 5] # All 10 biome archetypes!
var _site_idx: int = 0

var _world_env: WorldEnvironment
var _env: Environment
var _sun: DirectionalLight3D
var _cave: CaveGenerator
var _rescue: RescueMission
var _player: DiverPlayer
var _audio: DiveAudio
var _hud: DiveHUD
var _fx_mat: ShaderMaterial

var _playing: bool = false
var _paused: bool = false
var _preview_time: float = 0.0
var _preview_cam_base: Vector3 = Vector3(0.0, 3.2, 8.8)


func _resolve_seed() -> int:
	# Allow passing seed via CLI:
	#   godot --path . -- --seed=4242
	#   godot --path . -- --seed 4242
	#   godot --path . -- --seed=random
	var args := PackedStringArray()
	args.append_array(OS.get_cmdline_user_args())
	args.append_array(OS.get_cmdline_args())
	for i in range(args.size()):
		var a := args[i]
		var val := ""
		if a.begins_with("--seed="):
			val = a.substr(7)
		elif a == "--seed" and i + 1 < args.size():
			val = args[i + 1]
		else:
			continue
		val = val.strip_edges().to_lower()
		if val == "random" or val == "rand":
			var rng := RandomNumberGenerator.new()
			rng.randomize()
			return int(rng.randi() & 0x7fffffff)
		if val.is_valid_int():
			return val.to_int()
		# Allow arbitrary string seeds (hashed deterministically to positive int)
		return absi(val.hash())
	if cave_seed != 0:
		return absi(cave_seed)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return int(rng.randi() & 0x7fffffff)


func _ready() -> void:
	cave_seed = _resolve_seed()
	print("Cenote Obscura seed: %d" % cave_seed)
	_setup_environment()
	_setup_sunlight()

	# Cave system
	_cave = CaveGenerator.new()
	_cave.name = "CaveGenerator"
	add_child(_cave)
	_cave.build_world(cave_seed)
	_cave.beacon_activated.connect(_on_beacon_activated)
	_apply_theme_environment(_cave.theme)

	# Post-FX fullscreen underwater tint / optical distortion / O2 vignette
	var fx_layer := CanvasLayer.new()
	fx_layer.layer = 1
	add_child(fx_layer)
	_fx_mat = ShaderMaterial.new()
	_fx_mat.shader = load("res://shaders/underwater_fx.gdshader") as Shader
	_fx_mat.set_shader_parameter("tint_shallow", _cave.theme.fx_shallow)
	_fx_mat.set_shader_parameter("tint_mid", _cave.theme.fx_mid)
	_fx_mat.set_shader_parameter("tint_deep", _cave.theme.fx_deep)
	_fx_mat.set_shader_parameter("silt_tint_fx", _cave.theme.fx_silt)
	var fx_rect := ColorRect.new()
	fx_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	fx_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx_rect.material = _fx_mat
	fx_layer.add_child(fx_rect)

	# Search & Rescue mission (rare red flare breadcrumb trail + missing diver deep in abyss)
	_rescue = RescueMission.new()
	_rescue.name = "RescueMission"
	add_child(_rescue)
	_rescue.build_mission(_cave.sdf)
	_rescue.survivor_rescued.connect(_on_survivor_rescued)
	_rescue.mission_complete.connect(_on_mission_complete)

	# Player controller
	_player = DiverPlayer.new()
	_player.name = "DiverPlayer"
	add_child(_player)
	_player.setup(_cave, _fx_mat, _rescue)
	_player.state_changed.connect(_on_player_state)
	_player.splash_occurred.connect(_on_splash)
	_player.sonar_triggered.connect(_on_sonar)
	_player.tool_event.connect(_on_tool_event)
	_player.site_cycle_requested.connect(_on_site_cycle_requested)
	_player.site_travel_requested.connect(_on_site_travel_requested)
	_player.gear_changed.connect(_on_gear_changed)
	_player.flares_refilled.connect(_on_flares_refilled)
	_player.respawned.connect(_on_respawned)

	# Drop a starter cyan glowstick right beside the player OUTSIDE the cave entrance
	var starter_gs := Glowstick.create(Vector3(1.1, 10.6, 26.2), Vector3(0.0, 0.0, 0.0), Color(0.14, 1.0, 0.80), 0.044, 0.34, 8.6, 22.0, 6.8)
	add_child(starter_gs)

	# Procedural audio engine
	_audio = DiveAudio.new()
	_audio.name = "DiveAudio"
	add_child(_audio)

	# HUD layer (above underwater post-FX so text stays razor sharp!)
	var hud_layer := CanvasLayer.new()
	hud_layer.layer = 2
	add_child(hud_layer)
	_hud = DiveHUD.new()
	hud_layer.add_child(_hud)
	_hud.set_seed_label(cave_seed, _cave.theme.display_name)
	_hud.start_requested.connect(_start_game)
	_hud.resume_requested.connect(_resume_game)
	_hud.set_mode(false, false)


func _setup_environment() -> void:
	_world_env = WorldEnvironment.new()
	_world_env.name = "WorldEnvironment"
	_env = Environment.new()

	# Starlight sky with flowing emerald/cyan/violet auroras illuminating the outside clearing!
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/aurora_sky.gdshader") as Shader
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_256

	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(0.16, 0.36, 0.42)
	_env.ambient_light_energy = 0.22
	_env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	# Film-grade ACES tonemapping + true blacks + luminous glowstick bloom
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.tonemap_exposure = 0.92
	_env.glow_enabled = true
	_env.glow_intensity = 0.92
	_env.glow_strength = 1.0
	_env.glow_bloom = 0.24
	_env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	# Contact crevice depth via SSAO
	_env.ssao_enabled = true
	_env.ssao_radius = 1.6
	_env.ssao_intensity = 2.6
	_env.ssao_power = 1.8

	# Outside starlight/aurora fog at spawn; smoothly transitions to pure abyssal darkness inside
	_env.fog_enabled = true
	_env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	_env.fog_light_color = Color(0.018, 0.052, 0.068)
	_env.fog_density = 0.010
	_env.fog_sky_affect = 0.0

	_env.volumetric_fog_enabled = true
	_env.volumetric_fog_density = 0.014
	_env.volumetric_fog_albedo = Color(0.06, 0.18, 0.26)
	_env.volumetric_fog_anisotropy = 0.65
	_env.volumetric_fog_length = 38.0
	_env.volumetric_fog_sky_affect = 0.0

	_world_env.environment = _env
	add_child(_world_env)


func _setup_sunlight() -> void:
	_sun = DirectionalLight3D.new()
	_sun.name = "CenoteSun"
	_sun.light_color = Color(0.56, 0.88, 0.84)
	_sun.light_energy = 0.64
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 72.0
	_sun.rotation_degrees = Vector3(-74.0, -24.0, 0.0)
	add_child(_sun)


func _apply_theme_environment(t: CaveTheme) -> void:
	var sky_mat := _env.sky.sky_material as ShaderMaterial
	if sky_mat:
		sky_mat.set_shader_parameter("zenith_color", t.zenith_color)
		sky_mat.set_shader_parameter("horizon_color", t.horizon_color)
		sky_mat.set_shader_parameter("aurora_a", t.aurora_a)
		sky_mat.set_shader_parameter("aurora_b", t.aurora_b)
		sky_mat.set_shader_parameter("aurora_c", t.aurora_c)
	_env.ambient_light_color = t.ambient_color
	_env.ambient_light_energy = t.ambient_energy
	_env.fog_light_color = t.outside_fog_color
	_sun.light_color = t.sun_color
	_sun.light_energy = t.sun_energy


func _start_game() -> void:
	_playing = true
	_paused = false
	_player.active = true
	_player.position = CaveSDF.SPAWN_POS
	_player.reset_camera_for_play()
	_hud.set_mode(true, false)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_hud.show_toast("%s  •  FOLLOW THE RED FLARES INTO THE ABYSS" % _cave.theme.display_name, Color(1.0, 0.36, 0.28), 5.5)


func _resume_game() -> void:
	_paused = false
	_player.active = true
	_hud.set_mode(true, false)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _pause_game() -> void:
	_paused = true
	_player.active = false
	_hud.set_mode(true, true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE and _playing:
			if _paused:
				_resume_game()
			else:
				_pause_game()
	if event is InputEventJoypadButton and event.pressed and _playing:
		if event.button_index == JOY_BUTTON_START:
			if _paused:
				_resume_game()
			else:
				_pause_game()
		elif _paused and (event.button_index == JOY_BUTTON_A or event.button_index == JOY_BUTTON_B):
			_resume_game()
	if _playing and not _paused and event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(delta: float) -> void:
	if not _playing:
		# Gentle cinematic 3rd-person orbit framing our diver, cave mouth, and aurora sky!
		_preview_time += delta
		_player.camera_rig.rotation = Vector3(0.12 + sin(_preview_time * 0.22) * 0.025, sin(_preview_time * 0.30) * 0.24, 0.0)
		_player.spring_arm.spring_length = 4.6
		return

	# Dynamically shift fog & ambient between serene dry cave air and dark glowing underwater depths
	var cam_pos := _player.camera.global_position
	var cam_y := cam_pos.y
	var sub := _cave.sdf.is_underwater(cam_pos)
	var depth_norm := clampf(maxf(CaveSDF.WATER_LEVEL - cam_y, 0.0) / 52.0, 0.0, 1.0)
	_audio.submerged = sub
	_audio.depth_norm = depth_norm
	_audio.pressure_bar = 1.0 + maxf(CaveSDF.WATER_LEVEL - cam_y, 0.0) * 0.1
	_audio.oxygen_pct = _player.oxygen / _player.rig_max_oxygen
	_audio.in_squeeze = (-_cave.sdf.evaluate(_player.global_position)) < 1.55
	if _cave.fish:
		_cave.fish.player_pos = _player.global_position
	if _cave.crabs:
		_cave.crabs.player_pos = _player.global_position

	var target_fog_col: Color
	var target_fog_dens: float
	var target_vol_dens: float
	var target_amb: float
	var target_sky_fog: float
	if sub:
		var t := _cave.theme
		var murk := clampf(_player.ambient_murk * 0.65 + _player.silt_level * 0.92, 0.0, 1.0)
		var shallow := t.fog_shallow
		var deep := t.fog_deep
		var mud_fog := t.mud_fog_color
		target_fog_col = shallow.lerp(deep, depth_norm).lerp(mud_fog, murk * 0.72)
		# Water clarity & silt murk driven directly by cave theme!
		target_fog_dens = lerpf(0.044, 0.058, depth_norm) * t.fog_density_mult + murk * 0.065
		target_vol_dens = lerpf(0.030, 0.040, depth_norm) * t.vol_fog_mult + murk * 0.045
		target_amb = 0.0
		target_sky_fog = 1.0
		# Classic headlamp backscatter shimmer inside thick murky silt
		if _player.diver.beam_cone.visible:
			var cm := _player.diver.beam_cone.material_override as ShaderMaterial
			cm.set_shader_parameter("intensity", lerpf(0.20, 0.36, murk))
	else:
		# Theme-tinted starlight & aurora clearing fading cleanly to pitch black inside the cave!
		var t := _cave.theme
		var near_outside := clampf(1.0 - Vector2(_player.global_position.x, _player.global_position.z - 27.5).length() / 16.0, 0.0, 1.0)
		var near_cenote := clampf(1.0 - Vector2(_player.global_position.x, _player.global_position.z).length() / 14.0, 0.0, 1.0)
		var open_sky := maxf(near_outside, near_cenote * 0.45)
		target_fog_col = Color(0.0, 0.0, 0.0).lerp(t.outside_fog_color, open_sky)
		target_fog_dens = lerpf(0.034, 0.010, open_sky)
		target_vol_dens = lerpf(0.022, 0.014, open_sky)
		target_amb = lerpf(0.0, t.ambient_energy, near_outside) + near_cenote * 0.03
		target_sky_fog = 0.0

	var k := clampf(delta * 4.5, 0.0, 1.0)
	_env.fog_light_color = _env.fog_light_color.lerp(target_fog_col, k)
	_env.fog_density = lerpf(_env.fog_density, target_fog_dens, k)
	_env.volumetric_fog_density = lerpf(_env.volumetric_fog_density, target_vol_dens, k)
	_env.ambient_light_energy = lerpf(_env.ambient_light_energy, target_amb, k)
	_env.fog_sky_affect = lerpf(_env.fog_sky_affect, target_sky_fog, k)
	_env.volumetric_fog_sky_affect = lerpf(_env.volumetric_fog_sky_affect, target_sky_fog, k)


func _on_player_state(info: Dictionary) -> void:
	_hud.update_state(info)


func _on_splash(entering: bool) -> void:
	_audio.play_splash(entering)


func _on_sonar(_origin: Vector3) -> void:
	_audio.play_sonar()


func _on_tool_event(kind: String) -> void:
	_audio.play_tool(kind)


func _on_respawned() -> void:
	_hud.show_toast("OXYGEN DEPLETED  •  RETURNED TO CENOTE SURFACE", Color(1.0, 0.45, 0.38), 4.0)


func _on_beacon_activated(count: int, total: int, beacon_name: String) -> void:
	if count >= total:
		_hud.show_toast("ALL %d SURVEY BEACONS ACTIVATED" % total, Color(0.28, 1.0, 0.72), 4.5)
	else:
		_hud.show_toast("%s ACTIVATED (%d/%d)" % [beacon_name.to_upper(), count, total], Color(0.32, 0.96, 1.0), 4.0)


func _on_survivor_rescued() -> void:
	_hud.show_toast("DIVER FOUND! BUDDY-AIR REFILLED  •  RETURN TO THE OUTSIDE", Color(0.28, 1.0, 0.68), 6.5)


func _on_mission_complete(elapsed_sec: float, max_depth: float) -> void:
	var mins := int(floor(elapsed_sec / 60.0))
	var secs := int(floor(fmod(elapsed_sec, 60.0)))
	_hud.show_toast("RESCUE COMPLETE!  TIME %02d:%02d  •  MAX DEPTH -%.1fm" % [mins, secs, max_depth], Color(0.35, 1.0, 0.76), 10.0)


func _on_gear_changed(rig_name: String, rig_desc: String) -> void:
	_hud.show_toast("%s RIG EQUIPPED  •  %s" % [rig_name, rig_desc], Color(0.28, 0.96, 0.88), 4.2)


func _on_flares_refilled() -> void:
	_hud.show_toast("FLARES & HEADLAMP BATTERY REFILLED", Color(0.45, 0.92, 1.0), 3.4)


func _pick_fresh_seed(target_archetype: int, is_random: bool) -> int:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for _i in range(400):
		var cand := int(rng.randi() & 0x7fffffff)
		if cand == 0 or cand == cave_seed:
			continue
		if is_random:
			return cand
		if CaveTheme.from_seed(cand).archetype == target_archetype:
			return cand
	return absi(cave_seed + 137)


func _on_site_travel_requested(archetype: int, is_random: bool, dest_name: String) -> void:
	var new_seed := _pick_fresh_seed(archetype, is_random)
	_switch_site(new_seed, dest_name)


func _on_site_cycle_requested() -> void:
	var new_seed := _pick_fresh_seed(-1, true)
	_switch_site(new_seed)


func _switch_site(new_seed: int, dest_label: String = "") -> void:
	cave_seed = new_seed
	print("Switching to dive site seed: %d" % cave_seed)
	if _cave:
		_cave.queue_free()
	if _rescue:
		_rescue.queue_free()
	# Remove any previously dropped glowsticks from old site
	for gs in get_tree().get_nodes_in_group("glowsticks"):
		gs.queue_free()

	_cave = CaveGenerator.new()
	_cave.name = "CaveGenerator"
	add_child(_cave)
	_cave.build_world(cave_seed)
	_cave.beacon_activated.connect(_on_beacon_activated)
	_apply_theme_environment(_cave.theme)
	_fx_mat.set_shader_parameter("tint_shallow", _cave.theme.fx_shallow)
	_fx_mat.set_shader_parameter("tint_mid", _cave.theme.fx_mid)
	_fx_mat.set_shader_parameter("tint_deep", _cave.theme.fx_deep)
	_fx_mat.set_shader_parameter("silt_tint_fx", _cave.theme.fx_silt)

	_rescue = RescueMission.new()
	_rescue.name = "RescueMission"
	add_child(_rescue)
	_rescue.build_mission(_cave.sdf)
	_rescue.survivor_rescued.connect(_on_survivor_rescued)
	_rescue.mission_complete.connect(_on_mission_complete)

	_player.reset_for_site(_cave, _rescue)
	_player.global_position = CaveSDF.SPAWN_POS
	_hud.set_seed_label(cave_seed, _cave.theme.display_name)
	var tag := dest_label if dest_label != "" else _cave.theme.display_name
	_hud.show_toast("TRAVELED TO %s  •  SEED %d" % [tag, cave_seed], Color(0.32, 0.96, 0.84), 4.5)
