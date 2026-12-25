class_name RescueMission
extends Node3D
## Search & Rescue mission controller for Cenote Obscura:
## - Places 5 VERY rare, dim flickering red rescue flares along the dark cave -> abyss route
## - Spawns the stranded missing diver deep inside the Deep Abyssal Pocket (-32m)
## - Handles Rescue -> Escort follow with glowing rescue tether -> Surface Extraction!

signal survivor_rescued()
signal mission_complete(elapsed_sec: float, max_depth: float)

enum Phase { SEARCH, ESCORT, COMPLETE }

var phase: Phase = Phase.SEARCH
var survivor_pos: Vector3 = Vector3(-26.8, -51.4, -59.2)
var elapsed_time: float = 0.0

var _survivor_root: Node3D
var _survivor_model: DiverModel
var _survivor_strobe: OmniLight3D
var _survivor_strobe_mat: StandardMaterial3D
var _tether_mesh: MeshInstance3D
var _flares: Array[Dictionary] = []
var _time: float = 0.0
var _rescue_radius: float = 4.2


func build_mission(sdf: CaveSDF) -> void:
	_build_red_flares(sdf)
	_build_stranded_diver(sdf)
	_build_rescue_tether()


func _build_red_flares(sdf: CaveSDF) -> void:
	# Strictly ONLY 5 rare red rescue flares guiding from OUTSIDE cave mouth down to -52m!
	var flare_targets := [
		Vector3(1.6, 11.4, 19.8),     # 1. Outside cave entrance threshold
		Vector3(-4.2, -2.5, -4.0),    # 2. West Siphon water entry
		Vector3(-26.8, -14.2, -31.8), # 3. Sunken Column Hall threshold
		Vector3(-26.8, -39.0, -47.8), # 4. Deep inside Abyssal Chimney (-39m)
		Vector3(-22.2, -50.8, -57.2), # 5. Final turn to trapped diver (-51m)
	]

	var mat_body := StandardMaterial3D.new()
	mat_body.albedo_color = Color(0.32, 0.06, 0.06)
	mat_body.roughness = 0.65

	var mat_flame := StandardMaterial3D.new()
	mat_flame.albedo_color = Color(1.0, 0.14, 0.10)
	mat_flame.emission_enabled = true
	mat_flame.emission = Color(1.0, 0.10, 0.06)
	mat_flame.emission_energy_multiplier = 7.5

	for i in range(flare_targets.size()):
		var t: Vector3 = flare_targets[i]
		# Snap flare cleanly onto rock floor beneath target point
		var hit := sdf.ray_to_surface(t, Vector3.DOWN, 10.0, 0.22)
		var pos: Vector3 = hit["pos"] + Vector3(0.0, 0.08, 0.0) if hit["hit"] else t

		var root := Node3D.new()
		root.name = "RescueFlare_%d" % i
		root.position = pos
		add_child(root)

		var stick := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.042
		cyl.bottom_radius = 0.042
		cyl.height = 0.42
		stick.mesh = cyl
		stick.material_override = mat_body
		stick.rotation_degrees = Vector3(82.0, float(i) * 53.0, 12.0)
		root.add_child(stick)

		var tip := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.065
		sm.height = 0.13
		tip.mesh = sm
		tip.material_override = mat_flame
		tip.position = Vector3(0.0, 0.09, 0.18)
		root.add_child(tip)

		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.14, 0.09)
		l.light_energy = 1.65
		l.omni_range = 10.5
		l.omni_attenuation = 1.45
		l.position = Vector3(0.0, 0.26, 0.18)
		l.shadow_enabled = false
		root.add_child(l)

		# Subtle rising crimson flare sparks/bubbles
		var spark := GPUParticles3D.new()
		spark.amount = 10
		spark.lifetime = 2.2
		var pm := ParticleProcessMaterial.new()
		pm.direction = Vector3(0.0, 1.0, 0.0)
		pm.spread = 24.0
		pm.initial_velocity_min = 0.18
		pm.initial_velocity_max = 0.42
		pm.gravity = Vector3(0.0, 0.25, 0.0)
		pm.scale_min = 0.4
		pm.scale_max = 0.9
		spark.process_material = pm
		var sq := QuadMesh.new()
		sq.size = Vector2(0.055, 0.055)
		var sq_mat := StandardMaterial3D.new()
		sq_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sq_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sq_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		sq_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		sq_mat.albedo_texture = PropMeshes.make_soft_dot_texture(32, 0.25)
		sq_mat.albedo_color = Color(1.0, 0.24, 0.14, 0.65)
		sq.material = sq_mat
		spark.draw_pass_1 = sq
		spark.position = Vector3(0.0, 0.18, 0.18)
		root.add_child(spark)

		_flares.append({"light": l, "base": 1.65, "phase": float(i) * 2.13})


func _build_stranded_diver(sdf: CaveSDF) -> void:
	# Place the missing diver deep inside the farthest chamber: Deep Abyssal Pocket (-32m)
	var hit := sdf.ray_to_surface(survivor_pos, Vector3.DOWN, 10.0, 0.2)
	if hit["hit"]:
		survivor_pos = hit["pos"] + Vector3(0.0, 1.05, 0.0)

	_survivor_root = Node3D.new()
	_survivor_root.name = "MissingDiver"
	_survivor_root.position = survivor_pos
	add_child(_survivor_root)

	_survivor_model = DiverModel.new()
	_survivor_model.name = "SurvivorModel"
	_survivor_root.add_child(_survivor_model)
	# Switch off survivor's headlamp (battery died!) so only the pulsing distress beacon glints
	_survivor_model.set_beam_mode(0, true)
	_survivor_model.fill_light.light_energy = 0.0
	_survivor_model.update_oxygen_visual(0.08) # Flashing red empty O2 bar on their tank!

	# Blinking distress beacon hovering at their helmet collar
	_survivor_strobe_mat = StandardMaterial3D.new()
	_survivor_strobe_mat.albedo_color = Color(1.0, 0.18, 0.12)
	_survivor_strobe_mat.emission_enabled = true
	_survivor_strobe_mat.emission = Color(1.0, 0.14, 0.08)
	_survivor_strobe_mat.emission_energy_multiplier = 8.0

	var beacon := MeshInstance3D.new()
	var bm := SphereMesh.new()
	bm.radius = 0.085
	bm.height = 0.17
	beacon.mesh = bm
	beacon.material_override = _survivor_strobe_mat
	beacon.position = Vector3(0.0, 0.72, 0.0)
	_survivor_root.add_child(beacon)

	_survivor_strobe = OmniLight3D.new()
	_survivor_strobe.light_color = Color(1.0, 0.18, 0.12)
	_survivor_strobe.light_energy = 3.2
	_survivor_strobe.omni_range = 12.0
	_survivor_strobe.position = Vector3(0.0, 0.85, 0.0)
	_survivor_strobe.shadow_enabled = false
	_survivor_root.add_child(_survivor_strobe)


func _build_rescue_tether() -> void:
	_tether_mesh = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.02
	cyl.bottom_radius = 0.02
	cyl.height = 1.0
	cyl.radial_segments = 6
	_tether_mesh.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.24, 1.0, 0.68)
	mat.emission_enabled = true
	mat.emission = Color(0.20, 1.0, 0.62)
	mat.emission_energy_multiplier = 2.4
	_tether_mesh.material_override = mat
	_tether_mesh.visible = false
	_tether_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_tether_mesh)


func is_player_near_survivor(player_pos: Vector3) -> bool:
	return phase == Phase.SEARCH and player_pos.distance_to(_survivor_root.global_position) < _rescue_radius


func try_rescue(player_pos: Vector3) -> bool:
	if not is_player_near_survivor(player_pos):
		return false
	phase = Phase.ESCORT
	_tether_mesh.visible = true
	# Turn distress strobe from urgent crimson to relieved emerald-green!
	_survivor_strobe.light_color = Color(0.22, 1.0, 0.66)
	_survivor_strobe_mat.albedo_color = Color(0.22, 1.0, 0.66)
	_survivor_strobe_mat.emission = Color(0.20, 1.0, 0.60)
	_survivor_strobe_mat.emission_energy_multiplier = 4.5
	_survivor_model.update_oxygen_visual(0.62)
	survivor_rescued.emit()
	return true


func update_mission(delta: float, active: bool, player_pos: Vector3, player_yaw: float, max_depth: float) -> Dictionary:
	_time += delta
	if active and phase != Phase.COMPLETE:
		elapsed_time += delta

	# Organic eerie flicker on the 5 rare red flares
	for fl in _flares:
		var ph: float = fl["phase"]
		var base: float = fl["base"]
		var f := 0.78 + 0.22 * sin(_time * 8.4 + ph) * cos(_time * 13.7 + ph * 0.6)
		(fl["light"] as OmniLight3D).light_energy = base * f

	# Animate stranded / escorted survivor
	if phase == Phase.SEARCH:
		var pulse := pow(maxf(sin(_time * 2.8), 0.0), 6.0)
		_survivor_strobe.light_energy = 0.65 + pulse * 3.4
		_survivor_strobe_mat.emission_energy_multiplier = 1.4 + pulse * 8.0
		_survivor_model.update_animation(delta, true, 0.15, false, -0.35, false, 0.0)
	elif phase == Phase.ESCORT:
		# Smoothly tow & swim the rescued diver behind/beside player!
		var behind := Vector3(sin(player_yaw), 0.0, cos(player_yaw)) * 1.45 + Vector3(0.0, -0.05, 0.0)
		var target := player_pos + behind
		var move_speed := (_survivor_root.global_position.distance_to(target)) * 3.4
		_survivor_root.global_position = _survivor_root.global_position.lerp(target, clampf(delta * 3.6, 0.0, 1.0))
		_survivor_root.rotation.y = lerp_angle(_survivor_root.rotation.y, player_yaw, clampf(delta * 5.0, 0.0, 1.0))
		_survivor_model.update_animation(delta, _survivor_root.global_position.y < CaveSDF.WATER_LEVEL, move_speed, false, 0.0, false, 0.0)
		_survivor_strobe.light_energy = 1.6

		# Stretch glowing rescue tether rope between diver harnesses
		var a := player_pos + Vector3(0.0, 0.08, 0.0)
		var b := _survivor_root.global_position + Vector3(0.0, 0.08, 0.0)
		var d := a.distance_to(b)
		if d > 0.15:
			_tether_mesh.visible = true
			_tether_mesh.position = (a + b) * 0.5
			_tether_mesh.scale = Vector3(1.0, d, 1.0)
			var dir := (b - a).normalized()
			if absf(dir.dot(Vector3.UP)) < 0.99:
				_tether_mesh.quaternion = Quaternion(Vector3.UP, dir)
		else:
			_tether_mesh.visible = false

		# Check extraction ALL THE WAY BACK OUTSIDE the cave clearing!
		var horiz := Vector2(player_pos.x, player_pos.z - CaveSDF.EXIT_POS.z).length()
		if active and player_pos.y >= 8.2 and player_pos.z >= 18.0 and horiz < 16.0:
			phase = Phase.COMPLETE
			_tether_mesh.visible = false
			mission_complete.emit(elapsed_time, max_depth)

	var dist_target := player_pos.distance_to(_survivor_root.global_position) if phase == Phase.SEARCH else player_pos.distance_to(CaveSDF.EXIT_POS)
	return {
		"phase": int(phase),
		"dist": dist_target,
		"elapsed": elapsed_time,
		"can_rescue": is_player_near_survivor(player_pos),
		"survivor_pos": _survivor_root.global_position,
	}
