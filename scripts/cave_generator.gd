class_name CaveGenerator
extends Node3D
## Builds the complete cave mesh, collision, water surface, lighting landmarks,
## stalactites, crystal clusters, bioluminescent flora, vines, droplets, and beacons.

signal beacon_activated(count: int, total: int, beacon_name: String)

var sdf: CaveSDF
var cave_material: ShaderMaterial
var water_material: ShaderMaterial
var beacon_nodes: Array[Dictionary] = []
var activated_beacons: int = 0

var _total_beacons: int = 0
var _water_drops: Array[Node3D] = []
var _beacon_rings: Array[Dictionary] = []
var _time: float = 0.0


func build_world(seed_value: int = 1337) -> void:
	sdf = CaveSDF.new(seed_value)
	var t0 := Time.get_ticks_msec()

	# 1. Load generated seamless PBR textures
	var tex_alb := load("res://assets/textures/limestone_albedo.png") as Texture2D
	var tex_nrm := load("res://assets/textures/limestone_normal.png") as Texture2D
	var tex_rgh := load("res://assets/textures/limestone_rough.png") as Texture2D
	var tex_ao := load("res://assets/textures/limestone_ao.png") as Texture2D
	var tex_cau := load("res://assets/textures/caustics.png") as Texture2D
	var tex_wnrm := load("res://assets/textures/water_normal.png") as Texture2D
	var tex_cnrm := load("res://assets/textures/crystal_normal.png") as Texture2D

	# 2. Build cave rock ShaderMaterial
	cave_material = ShaderMaterial.new()
	cave_material.shader = load("res://shaders/cave_rock.gdshader") as Shader
	cave_material.set_shader_parameter("albedo_tex", tex_alb)
	cave_material.set_shader_parameter("normal_tex", tex_nrm)
	cave_material.set_shader_parameter("rough_tex", tex_rgh)
	cave_material.set_shader_parameter("ao_tex", tex_ao)
	cave_material.set_shader_parameter("caustics_tex", tex_cau)
	cave_material.set_shader_parameter("water_level", CaveSDF.WATER_LEVEL)
	cave_material.set_shader_parameter("cenote_center", CaveSDF.CENOTE_CENTER)
	cave_material.set_shader_parameter("bio_center", CaveSDF.BIO_CENTER)
	cave_material.set_shader_parameter("crystal_center", CaveSDF.CRYSTAL_CENTER)
	cave_material.set_shader_parameter("vault_center", CaveSDF.VAULT_CENTER)

	# 3. Generate organic cave mesh via Smooth Surface Nets
	var cave_mesh := CaveMesher.build_cave_mesh(sdf, 1.22, 8)
	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = "CaveRockMesh"
	mesh_inst.mesh = cave_mesh
	mesh_inst.material_override = cave_material
	mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mesh_inst)

	# Exact trimesh collision from the generated cave geometry
	var body := StaticBody3D.new()
	body.name = "CaveCollider"
	var col := CollisionShape3D.new()
	col.shape = cave_mesh.create_trimesh_shape()
	body.add_child(col)
	add_child(body)

	# 4. Dual-sided water surface spanning entire cave system at Y=0
	water_material = ShaderMaterial.new()
	water_material.shader = load("res://shaders/water_surface.gdshader") as Shader
	water_material.set_shader_parameter("water_normal", tex_wnrm)
	water_material.set_shader_parameter("cenote_center", Vector3(0.0, 0.0, 0.0))

	var water_mesh := PlaneMesh.new()
	water_mesh.size = Vector2(106.0, 96.0)
	water_mesh.subdivide_width = 56
	water_mesh.subdivide_depth = 52
	var water_inst := MeshInstance3D.new()
	water_inst.name = "WaterSurface"
	water_inst.mesh = water_mesh
	water_inst.material_override = water_material
	water_inst.position = Vector3(3.0, CaveSDF.WATER_LEVEL, -23.0)
	water_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water_inst)

	# 5. Dramatic cenote sunbeam god-ray shafts
	_build_god_rays()

	# 6. Procedural dressing (all raycast-anchored to real SDF rock!)
	_build_cenote_vines(seed_value)
	_build_speleothems(seed_value)
	_build_crystals(tex_cnrm, seed_value)
	_build_bio_flora(seed_value)
	_build_underwater_corals(seed_value)
	_build_amber_vault_deposits(seed_value)
	_build_biome_lights()
	_build_beacons()
	_build_ambient_particles()
	_build_water_drips()
	_build_initial_camp_flare()

	var landmarks := CaveLandmarks.new()
	landmarks.name = "CaveLandmarks"
	add_child(landmarks)
	landmarks.build_all(sdf, seed_value)

	var dt := Time.get_ticks_msec() - t0
	print("Cenote Obscura cave built in %d ms (%d vertices)" % [dt, cave_mesh.surface_get_array_len(0)])


func set_sonar(origin: Vector3, radius: float, strength: float) -> void:
	if cave_material:
		cave_material.set_shader_parameter("sonar_origin", origin)
		cave_material.set_shader_parameter("sonar_radius", radius)
		cave_material.set_shader_parameter("sonar_strength", strength)


func _build_god_rays() -> void:
	var ray_mat := ShaderMaterial.new()
	ray_mat.shader = load("res://shaders/god_ray.gdshader") as Shader
	ray_mat.set_shader_parameter("beam_color", Vector3(0.58, 0.94, 1.0))
	ray_mat.set_shader_parameter("intensity", 0.22)

	var ray_specs := [
		{"pos": Vector3(-0.6, 8.8, -1.6), "top": 4.2, "bot": 7.8, "h": 27.0, "rot": Vector3(0.11, 0.0, -0.09)},
		{"pos": Vector3(1.8, 9.2, -2.8), "top": 2.4, "bot": 5.2, "h": 25.0, "rot": Vector3(0.12, 0.5, -0.08)},
		{"pos": Vector3(-2.6, 8.2, 0.8), "top": 1.8, "bot": 4.4, "h": 23.0, "rot": Vector3(0.09, -0.3, -0.1)},
	]
	for i in range(ray_specs.size()):
		var spec: Dictionary = ray_specs[i]
		var cyl := CylinderMesh.new()
		cyl.top_radius = spec["top"]
		cyl.bottom_radius = spec["bot"]
		cyl.height = spec["h"]
		cyl.radial_segments = 24
		cyl.cap_top = false
		cyl.cap_bottom = false

		var mi := MeshInstance3D.new()
		mi.name = "GodRay_%d" % i
		mi.mesh = cyl
		mi.material_override = ray_mat
		mi.position = spec["pos"]
		mi.rotation = spec["rot"]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


func _build_cenote_vines(seed_val: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 17

	var vine_mat := StandardMaterial3D.new()
	vine_mat.albedo_color = Color(0.13, 0.28, 0.11)
	vine_mat.roughness = 0.85
	vine_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	for i in range(28):
		var ang := rng.randf_range(0.0, TAU)
		var rad := rng.randf_range(5.4, 8.2)
		var origin := Vector3(cos(ang) * rad, 14.5 + rng.randf_range(-2.0, 2.5), -1.8 + sin(ang) * rad)
		# Attach to nearest rim wall
		var hit := sdf.ray_to_surface(Vector3(0.0, origin.y, -1.8), Vector3(cos(ang), 0.08, sin(ang)), 13.0, 0.4)
		var pos: Vector3 = hit["pos"] - hit["normal"] * 0.15 if hit["hit"] else origin
		var length := rng.randf_range(6.0, 14.5)
		var mi := MeshInstance3D.new()
		mi.mesh = PropMeshes.make_vine_ribbon(length, rng.randf_range(0.14, 0.28), seed_val + i * 11)
		mi.material_override = vine_mat
		mi.position = pos
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


func _build_speleothems(seed_val: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 55

	# Reuse rock-tinted material matching damp limestone
	var speleo_mat := cave_material.duplicate() as ShaderMaterial
	speleo_mat.set_shader_parameter("normal_strength", 0.75)

	var variants_up: Array[ArrayMesh] = []
	var variants_down: Array[ArrayMesh] = []
	for k in range(5):
		variants_up.append(PropMeshes.make_stalactite(rng.randf_range(1.6, 3.3), rng.randf_range(0.28, 0.48), 8, 6, seed_val + k * 31))
		variants_down.append(PropMeshes.make_stalactite(rng.randf_range(1.4, 3.8), rng.randf_range(0.22, 0.42), 8, 6, seed_val + 100 + k * 37))

	var anchor_zones := [
		{"c": Vector3(0.0, 4.0, 9.0), "r": 7.5, "n": 18, "up": true, "down": true},
		{"c": Vector3(22.0, 5.2, -5.0), "r": 8.5, "n": 34, "up": true, "down": true},
		{"c": Vector3(-8.0, 2.2, -22.0), "r": 5.8, "n": 24, "up": true, "down": true},
		{"c": Vector3(-28.0, -13.0, -35.0), "r": 11.5, "n": 40, "up": true, "down": true},
		{"c": Vector3(24.0, 2.0, -32.0), "r": 11.0, "n": 34, "up": true, "down": true},
		{"c": Vector3(37.0, -15.0, -11.0), "r": 8.5, "n": 32, "up": true, "down": true},
		{"c": Vector3(-8.0, -29.0, -51.5), "r": 10.5, "n": 30, "up": true, "down": true},
		{"c": Vector3(-16.0, -8.5, -15.0), "r": 6.5, "n": 18, "up": false, "down": true},
	]

	var container := Node3D.new()
	container.name = "Speleothems"
	add_child(container)

	for z in anchor_zones:
		var c: Vector3 = z["c"]
		var rad: float = z["r"]
		var n: int = z["n"]
		for _i in range(n):
			var p := c + Vector3(rng.randf_range(-rad, rad), rng.randf_range(-2.0, 2.0), rng.randf_range(-rad, rad))
			# Keep spawn walkway clear
			if Vector2(p.x - CaveSDF.SPAWN_POS.x, p.z - CaveSDF.SPAWN_POS.z).length() < 3.2 and p.y > 0.0:
				continue
			if sdf.evaluate(p) >= -0.4:
				continue

			# Ceiling stalactite
			if z["down"] and rng.randf() < 0.72:
				var hit_up := sdf.ray_to_surface(p, Vector3.UP, 15.0, 0.4)
				if hit_up["hit"] and hit_up["normal"].y < -0.35:
					var mi := MeshInstance3D.new()
					mi.mesh = variants_down[rng.randi() % variants_down.size()]
					mi.material_override = speleo_mat
					mi.position = hit_up["pos"] + Vector3(0.0, 0.28, 0.0)
					mi.rotation = Vector3(PI, rng.randf_range(0.0, TAU), rng.randf_range(-0.06, 0.06))
					var sc := rng.randf_range(0.65, 1.55)
					mi.scale = Vector3(sc * rng.randf_range(0.8, 1.25), sc, sc * rng.randf_range(0.8, 1.25))
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					container.add_child(mi)

			# Floor stalagmite
			if z["up"] and rng.randf() < 0.55:
				var hit_dn := sdf.ray_to_surface(p, Vector3.DOWN, 14.0, 0.4)
				if hit_dn["hit"] and hit_dn["normal"].y > 0.55:
					# Keep crystal island walkway fairly open
					if Vector2(hit_dn["pos"].x - 24.0, hit_dn["pos"].z + 31.8).length() < 2.2 and hit_dn["pos"].y > 0.0:
						continue
					var mi := MeshInstance3D.new()
					mi.mesh = variants_up[rng.randi() % variants_up.size()]
					mi.material_override = speleo_mat
					mi.position = hit_dn["pos"] - Vector3(0.0, 0.25, 0.0)
					mi.rotation = Vector3(rng.randf_range(-0.06, 0.06), rng.randf_range(0.0, TAU), rng.randf_range(-0.06, 0.06))
					var sc := rng.randf_range(0.55, 1.35)
					mi.scale = Vector3(sc, sc * rng.randf_range(0.8, 1.4), sc)
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					container.add_child(mi)


func _build_crystals(crystal_nrm: Texture2D, seed_val: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 211

	var mat_amethyst := ShaderMaterial.new()
	mat_amethyst.shader = load("res://shaders/crystal.gdshader") as Shader
	mat_amethyst.set_shader_parameter("crystal_normal", crystal_nrm)
	mat_amethyst.set_shader_parameter("base_color", Vector3(0.68, 0.28, 0.98))
	mat_amethyst.set_shader_parameter("glow_color", Vector3(0.82, 0.42, 1.0))
	mat_amethyst.set_shader_parameter("emission_strength", 1.35)

	var mat_aqua := ShaderMaterial.new()
	mat_aqua.shader = load("res://shaders/crystal.gdshader") as Shader
	mat_aqua.set_shader_parameter("crystal_normal", crystal_nrm)
	mat_aqua.set_shader_parameter("base_color", Vector3(0.24, 0.78, 0.98))
	mat_aqua.set_shader_parameter("glow_color", Vector3(0.35, 0.94, 1.0))
	mat_aqua.set_shader_parameter("emission_strength", 1.25)

	var meshes: Array[ArrayMesh] = []
	for k in range(4):
		meshes.append(PropMeshes.make_crystal_cluster(rng.randi_range(4, 6), rng.randf_range(0.85, 1.25), seed_val + 300 + k * 19))

	var container := Node3D.new()
	container.name = "Crystals"
	add_child(container)

	# Rich formations filling the Crystal Cathedral walls, rim, and center island
	var center := Vector3(24.0, 0.5, -32.0)
	for i in range(44):
		var dir := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.65, 0.65), rng.randf_range(-1.0, 1.0)).normalized()
		var hit := sdf.ray_to_surface(center, dir, 16.0, 0.35)
		if not hit["hit"]:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = meshes[i % meshes.size()]
		mi.material_override = mat_amethyst if rng.randf() < 0.68 else mat_aqua
		mi.position = hit["pos"] - hit["normal"] * 0.16
		mi.quaternion = Quaternion(Vector3.UP, hit["normal"]) * Quaternion(Vector3.UP, rng.randf_range(0.0, TAU))
		var sc := rng.randf_range(0.62, 1.48)
		mi.scale = Vector3(sc, sc * rng.randf_range(0.85, 1.35), sc)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		container.add_child(mi)

	# Signature hero spire on the central Crystal Island!
	var island_hit := sdf.ray_to_surface(Vector3(24.0, 4.0, -31.8), Vector3.DOWN, 8.0, 0.2)
	if island_hit["hit"]:
		var hero := MeshInstance3D.new()
		hero.mesh = PropMeshes.make_crystal_cluster(7, 1.55, seed_val + 999)
		hero.material_override = mat_amethyst
		hero.position = island_hit["pos"] - Vector3(0.0, 0.15, 0.0)
		hero.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		container.add_child(hero)


func _build_bio_flora(seed_val: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 409

	var mat_cyan := ShaderMaterial.new()
	mat_cyan.shader = load("res://shaders/bio_glow.gdshader") as Shader
	mat_cyan.set_shader_parameter("base_color", Vector3(0.05, 0.22, 0.30))
	mat_cyan.set_shader_parameter("glow_color", Vector3(0.08, 0.98, 0.88))
	mat_cyan.set_shader_parameter("intensity", 1.8)

	var mat_violet := ShaderMaterial.new()
	mat_violet.shader = load("res://shaders/bio_glow.gdshader") as Shader
	mat_violet.set_shader_parameter("base_color", Vector3(0.14, 0.10, 0.30))
	mat_violet.set_shader_parameter("glow_color", Vector3(0.38, 0.56, 1.0))
	mat_violet.set_shader_parameter("pulse_speed", 1.15)
	mat_violet.set_shader_parameter("phase", 1.9)
	mat_violet.set_shader_parameter("intensity", 1.9)

	var meshes: Array[ArrayMesh] = []
	for k in range(4):
		meshes.append(PropMeshes.make_mushroom_cluster(seed_val + 500 + k * 23))

	var container := Node3D.new()
	container.name = "BioFlora"
	add_child(container)

	var origins := [
		Vector3(-18.0, -30.5, -52.0),
		Vector3(-8.0, -29.8, -51.5),
		Vector3(3.5, -29.5, -51.0),
		Vector3(14.0, -28.0, -45.5),
		Vector3(-26.5, -26.0, -46.5),
	]
	for o in origins:
		for _i in range(18):
			var dir := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.9, 0.45), rng.randf_range(-1.0, 1.0)).normalized()
			var hit := sdf.ray_to_surface(o, dir, 14.0, 0.35)
			if not hit["hit"]:
				continue
			var mi := MeshInstance3D.new()
			mi.mesh = meshes[rng.randi() % meshes.size()]
			mi.material_override = mat_cyan if rng.randf() < 0.65 else mat_violet
			mi.position = hit["pos"] - hit["normal"] * 0.04
			mi.quaternion = Quaternion(Vector3.UP, hit["normal"]) * Quaternion(Vector3.UP, rng.randf_range(0.0, TAU))
			var sc := rng.randf_range(0.75, 1.85)
			mi.scale = Vector3(sc, sc, sc)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			container.add_child(mi)


func _build_amber_vault_deposits(seed_val: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 601

	var mat_amber := ShaderMaterial.new()
	mat_amber.shader = load("res://shaders/crystal.gdshader") as Shader
	mat_amber.set_shader_parameter("crystal_normal", load("res://assets/textures/crystal_normal.png") as Texture2D)
	mat_amber.set_shader_parameter("base_color", Vector3(0.95, 0.52, 0.14))
	mat_amber.set_shader_parameter("glow_color", Vector3(1.0, 0.66, 0.18))
	mat_amber.set_shader_parameter("emission_strength", 1.25)

	var mesh := PropMeshes.make_crystal_cluster(5, 1.0, seed_val + 777)
	var container := Node3D.new()
	container.name = "AmberDeposits"
	add_child(container)

	for _i in range(22):
		var dir := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.7, 0.6), rng.randf_range(-1.0, 1.0)).normalized()
		var hit := sdf.ray_to_surface(CaveSDF.VAULT_CENTER, dir, 12.0, 0.35)
		if not hit["hit"]:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat_amber
		mi.position = hit["pos"] - hit["normal"] * 0.12
		mi.quaternion = Quaternion(Vector3.UP, hit["normal"]) * Quaternion(Vector3.UP, rng.randf_range(0.0, TAU))
		var sc := rng.randf_range(0.55, 1.15)
		mi.scale = Vector3(sc, sc, sc)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		container.add_child(mi)


func _build_underwater_corals(seed_val: int) -> void:
	"""Glowing sway-animated staghorn, tube, and sea-fan corals across flooded zones."""
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 809

	var palettes := [
		{"base": Vector3(0.03, 0.14, 0.22), "tip": Vector3(0.10, 0.96, 0.88), "light": Color(0.10, 0.96, 0.88)}, # Luminous Aqua
		{"base": Vector3(0.18, 0.06, 0.16), "tip": Vector3(1.0, 0.44, 0.56), "light": Color(1.0, 0.46, 0.58)},   # Reef Rose-Coral
		{"base": Vector3(0.08, 0.06, 0.24), "tip": Vector3(0.56, 0.48, 1.0), "light": Color(0.58, 0.48, 1.0)},   # Deep Lavender
		{"base": Vector3(0.18, 0.11, 0.04), "tip": Vector3(1.0, 0.72, 0.26), "light": Color(1.0, 0.70, 0.24)},   # Warm Amber-Gold
		{"base": Vector3(0.03, 0.18, 0.14), "tip": Vector3(0.24, 1.0, 0.64), "light": Color(0.24, 1.0, 0.64)},   # Seafoam Mint
	]

	var coral_mats: Array[ShaderMaterial] = []
	for i in range(palettes.size()):
		var p: Dictionary = palettes[i]
		var cm := ShaderMaterial.new()
		cm.shader = load("res://shaders/coral_glow.gdshader") as Shader
		cm.set_shader_parameter("base_color", p["base"])
		cm.set_shader_parameter("tip_color", p["tip"])
		cm.set_shader_parameter("glow_intensity", 2.05)
		cm.set_shader_parameter("sway_amount", 0.09)
		cm.set_shader_parameter("phase", float(i) * 1.4)
		coral_mats.append(cm)

	var meshes: Array[ArrayMesh] = []
	for k in range(3):
		meshes.append(PropMeshes.make_staghorn_coral(seed_val + 900 + k * 13))
		meshes.append(PropMeshes.make_tube_coral(seed_val + 950 + k * 17))
		meshes.append(PropMeshes.make_fan_coral(seed_val + 990 + k * 19))

	var container := Node3D.new()
	container.name = "UnderwaterCorals"
	add_child(container)

	var coral_zones := [
		{"c": Vector3(0.0, -3.2, -1.0), "r": 8.5, "n": 24, "pal": [0, 4, 1]},
		{"c": Vector3(-11.0, -6.2, -10.5), "r": 6.5, "n": 18, "pal": [0, 2, 1]},
		{"c": Vector3(-19.0, -9.8, -19.0), "r": 7.0, "n": 20, "pal": [0, 4, 2]},
		{"c": Vector3(-28.0, -14.5, -35.0), "r": 11.5, "n": 38, "pal": [0, 2, 1, 4]},
		{"c": Vector3(-2.0, -9.5, -35.8), "r": 9.5, "n": 20, "pal": [0, 2, 4]},
		{"c": Vector3(-27.0, -24.5, -45.5), "r": 7.0, "n": 16, "pal": [0, 2]},
		{"c": Vector3(-8.0, -30.0, -51.5), "r": 12.0, "n": 38, "pal": [0, 2, 4, 1]},
		{"c": Vector3(14.5, -24.0, -43.5), "r": 8.0, "n": 16, "pal": [0, 2, 1]},
		{"c": Vector3(24.0, -6.8, -32.0), "r": 9.5, "n": 26, "pal": [2, 0, 1]},
		{"c": Vector3(36.8, -15.8, -11.2), "r": 8.5, "n": 28, "pal": [3, 1, 0]},
		{"c": Vector3(18.5, -8.5, -5.2), "r": 7.0, "n": 14, "pal": [3, 1]},
	]

	var light_budget := 18
	for z in coral_zones:
		var c: Vector3 = z["c"]
		var rad: float = z["r"]
		var n: int = z["n"]
		var pals: Array = z["pal"]
		var lights_in_zone := 0
		for _i in range(n):
			var dir := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.95, 0.25), rng.randf_range(-1.0, 1.0)).normalized()
			var start := c + Vector3(rng.randf_range(-rad * 0.45, rad * 0.45), rng.randf_range(-1.2, 1.2), rng.randf_range(-rad * 0.45, rad * 0.45))
			if sdf.evaluate(start) >= -0.4:
				continue
			var hit := sdf.ray_to_surface(start, dir, rad * 1.1, 0.35)
			if not hit["hit"]:
				continue
			var hp: Vector3 = hit["pos"]
			# Strictly underwater corals!
			if hp.y > CaveSDF.WATER_LEVEL - 0.75:
				continue
			# Prefer upward/side rock ledges rather than flat ceilings
			if hit["normal"].y < -0.25:
				continue

			var pal_idx: int = pals[rng.randi() % pals.size()]
			var mi := MeshInstance3D.new()
			mi.mesh = meshes[rng.randi() % meshes.size()]
			mi.material_override = coral_mats[pal_idx]
			mi.position = hp - hit["normal"] * 0.05
			mi.quaternion = Quaternion(Vector3.UP, hit["normal"]) * Quaternion(Vector3.UP, rng.randf_range(0.0, TAU))
			var sc := rng.randf_range(0.68, 1.55)
			mi.scale = Vector3(sc, sc * rng.randf_range(0.85, 1.25), sc)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			container.add_child(mi)

			# Sprinkle soft real glow lights on select coral patches
			if light_budget > 0 and lights_in_zone < 2 and rng.randf() < 0.24:
				var cl := OmniLight3D.new()
				cl.light_color = palettes[pal_idx]["light"]
				cl.light_energy = 1.45
				cl.omni_range = 8.2
				cl.omni_attenuation = 1.55
				cl.position = hp + hit["normal"] * 0.55
				cl.shadow_enabled = false
				container.add_child(cl)
				light_budget -= 1
				lights_in_zone += 1


func _build_biome_lights() -> void:
	# Deep, eerie, serene darkness — only soft whispered pockets of light remain so the
	# diver's headlamp, glowworms, jellyfish, corals, crystals, and camp lantern feel alive!
	var lights := [
		# Cenote hushed twilight sanctuary bounce
		{"pos": Vector3(0.0, 2.2, -1.2), "col": Color(0.36, 0.76, 0.94), "energy": 1.65, "range": 17.0},
		{"pos": Vector3(0.0, -3.5, -1.5), "col": Color(0.10, 0.56, 0.78), "energy": 1.25, "range": 13.0},
		# Breathing Dome faint eerie skylight leak
		{"pos": Vector3(-8.0, 3.6, -22.0), "col": Color(0.18, 0.60, 0.72), "energy": 0.55, "range": 9.5},
		# Sunken Column Hall hushed sapphire gloom
		{"pos": Vector3(-28.0, -10.5, -35.0), "col": Color(0.09, 0.36, 0.66), "energy": 0.72, "range": 14.0},
		# Bioluminescent Grotto quiet emerald/indigo depths
		{"pos": Vector3(-16.0, -29.8, -51.8), "col": Color(0.05, 0.80, 0.72), "energy": 1.15, "range": 14.0},
		{"pos": Vector3(-3.0, -28.0, -51.5), "col": Color(0.18, 0.42, 0.92), "energy": 1.25, "range": 15.0},
		{"pos": Vector3(11.5, -27.5, -46.8), "col": Color(0.06, 0.76, 0.74), "energy": 0.95, "range": 12.0},
		# Crystal Cathedral brooding amethyst glow
		{"pos": Vector3(24.0, 3.8, -32.0), "col": Color(0.68, 0.32, 0.96), "energy": 1.45, "range": 17.0},
		{"pos": Vector3(24.0, -5.5, -32.5), "col": Color(0.18, 0.62, 0.92), "energy": 1.05, "range": 13.0},
		# Flooded Amber Vault warm ember glow
		{"pos": Vector3(37.2, -14.2, -10.8), "col": Color(1.0, 0.54, 0.16), "energy": 1.35, "range": 13.0},
	]
	for i in range(lights.size()):
		var spec: Dictionary = lights[i]
		var l := OmniLight3D.new()
		l.name = "BiomeLight_%d" % i
		l.position = spec["pos"]
		l.light_color = spec["col"]
		l.light_energy = spec["energy"]
		l.omni_range = spec["range"]
		l.omni_attenuation = 1.35
		l.shadow_enabled = false
		add_child(l)


func _build_beacons() -> void:
	_total_beacons = sdf.beacon_positions.size()
	for i in range(_total_beacons):
		var b: Dictionary = sdf.beacon_positions[i]
		# Snap beacon pedestal firmly onto actual cave floor below target point
		var anchor_pos: Vector3 = b["pos"]
		var hit_dn := sdf.ray_to_surface(anchor_pos, Vector3.DOWN, 14.0, 0.25)
		if hit_dn["hit"]:
			anchor_pos = hit_dn["pos"] + Vector3(0.0, 0.42, 0.0)
		var root := Node3D.new()
		root.name = "Beacon_%d" % i
		root.position = anchor_pos
		add_child(root)

		var col: Color = b["color"]
		var mat_metal := StandardMaterial3D.new()
		mat_metal.albedo_color = Color(0.18, 0.21, 0.25)
		mat_metal.metallic = 0.82
		mat_metal.roughness = 0.34

		var mat_core := StandardMaterial3D.new()
		mat_core.albedo_color = col
		mat_core.emission_enabled = true
		mat_core.emission = col
		mat_core.emission_energy_multiplier = 3.2

		# Pedestal cylinder
		var base := MeshInstance3D.new()
		var base_mesh := CylinderMesh.new()
		base_mesh.top_radius = 0.22
		base_mesh.bottom_radius = 0.42
		base_mesh.height = 0.9
		base.mesh = base_mesh
		base.material_override = mat_metal
		root.add_child(base)

		# Floating rotating glowing octahedron/sphere core
		var core := MeshInstance3D.new()
		var core_mesh := SphereMesh.new()
		core_mesh.radius = 0.28
		core_mesh.height = 0.56
		core_mesh.radial_segments = 8
		core_mesh.rings = 4
		core.mesh = core_mesh
		core.material_override = mat_core
		core.position = Vector3(0.0, 0.95, 0.0)
		root.add_child(core)

		# Outer halo ring
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.48
		torus.outer_radius = 0.54
		ring.mesh = torus
		ring.material_override = mat_core
		ring.position = Vector3(0.0, 0.95, 0.0)
		root.add_child(ring)

		var light := OmniLight3D.new()
		light.light_color = col
		light.light_energy = 2.6
		light.omni_range = 10.5
		light.position = Vector3(0.0, 1.0, 0.0)
		root.add_child(light)

		_beacon_rings.append({"core": core, "ring": ring, "light": light, "mat": mat_core, "activated": false, "phase": float(i) * 1.7})
		beacon_nodes.append({
			"name": b["name"],
			"pos": anchor_pos,
			"node": root,
			"activated": false,
			"color": col,
			"index": i,
		})


func try_activate_beacon(player_pos: Vector3) -> String:
	for b in beacon_nodes:
		if b["activated"]:
			continue
		if player_pos.distance_to(b["pos"] + Vector3(0, 0.8, 0)) < 3.6:
			b["activated"] = true
			activated_beacons += 1
			var idx: int = b["index"]
			var visual: Dictionary = _beacon_rings[idx]
			visual["activated"] = true
			var mat: StandardMaterial3D = visual["mat"]
			mat.emission_energy_multiplier = 6.5
			(visual["light"] as OmniLight3D).light_energy = 5.5
			(visual["light"] as OmniLight3D).omni_range = 16.0
			beacon_activated.emit(activated_beacons, _total_beacons, b["name"])
			return b["name"]
	return ""


func get_nearest_unactivated_beacon(player_pos: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var best_d := 99999.0
	for b in beacon_nodes:
		if b["activated"]:
			continue
		var d: float = player_pos.distance_to(b["pos"])
		if d < best_d:
			best_d = d
			best = {"name": b["name"], "pos": b["pos"], "dist": d}
	return best


func _build_initial_camp_flare() -> void:
	# Subtle explorer chemlight left near the dry upper arch entrance to subtly invite exploration!
	var pos := Vector3(7.2, 2.2, 6.2)
	var hit := sdf.ray_to_surface(pos, Vector3.DOWN, 4.0, 0.2)
	var flare_pos: Vector3 = hit["pos"] + Vector3(0, 0.08, 0) if hit["hit"] else pos
	var stick := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.045
	cyl.bottom_radius = 0.045
	cyl.height = 0.34
	stick.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.65, 0.18)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.56, 0.12)
	mat.emission_energy_multiplier = 4.2
	stick.material_override = mat
	stick.position = flare_pos
	stick.rotation = Vector3(PI * 0.48, 0.6, 0.0)
	add_child(stick)

	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.62, 0.22)
	l.light_energy = 2.0
	l.omni_range = 8.5
	l.position = flare_pos + Vector3(0, 0.18, 0)
	add_child(l)


func _build_ambient_particles() -> void:
	# Drifting dust motes / sunlit pollen in the cenote shaft
	var motes := GPUParticles3D.new()
	motes.name = "CenoteMotes"
	motes.position = Vector3(0.0, 5.5, -1.0)
	motes.amount = 140
	motes.lifetime = 8.0
	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = Vector3(8.5, 6.5, 8.5)
	pmat.direction = Vector3(0.2, -0.35, 0.1)
	pmat.initial_velocity_min = 0.08
	pmat.initial_velocity_max = 0.28
	pmat.gravity = Vector3(0.0, -0.04, 0.0)
	pmat.scale_min = 0.025
	pmat.scale_max = 0.06
	pmat.color = Color(0.82, 0.96, 1.0, 0.55)
	motes.process_material = pmat

	var quad := QuadMesh.new()
	quad.size = Vector2(0.08, 0.08)
	var qmat := StandardMaterial3D.new()
	qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qmat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	qmat.albedo_color = Color(0.85, 0.98, 1.0, 0.55)
	quad.material = qmat
	motes.draw_pass_1 = quad
	add_child(motes)

	# Glowing floating spores in the Bioluminescent Grotto
	var spores := GPUParticles3D.new()
	spores.name = "BioSpores"
	spores.position = Vector3(-4.0, -29.5, -51.5)
	spores.amount = 180
	spores.lifetime = 7.0
	var spmat := ParticleProcessMaterial.new()
	spmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	spmat.emission_box_extents = Vector3(16.0, 5.5, 9.0)
	spmat.initial_velocity_min = 0.06
	spmat.initial_velocity_max = 0.22
	spmat.gravity = Vector3(0.0, 0.04, 0.0)
	spmat.scale_min = 0.04
	spmat.scale_max = 0.1
	spores.process_material = spmat
	var squad := QuadMesh.new()
	squad.size = Vector2(0.11, 0.11)
	var sqmat := StandardMaterial3D.new()
	sqmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sqmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sqmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sqmat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sqmat.albedo_color = Color(0.18, 1.0, 0.88, 0.72)
	squad.material = sqmat
	spores.draw_pass_1 = squad
	add_child(spores)

	# Serene glowing coral/plankton wisps in Sunken Column Hall & Crystal Cathedral pool
	var wisp_spots := [
		{"pos": Vector3(-28.0, -13.0, -35.0), "ext": Vector3(11.0, 6.5, 11.0), "col": Color(0.28, 0.88, 1.0, 0.62)},
		{"pos": Vector3(24.0, -4.5, -32.0), "ext": Vector3(10.0, 6.0, 10.0), "col": Color(0.76, 0.48, 1.0, 0.62)},
		{"pos": Vector3(37.0, -14.8, -11.0), "ext": Vector3(8.5, 5.2, 8.5), "col": Color(1.0, 0.72, 0.28, 0.58)},
	]
	for i in range(wisp_spots.size()):
		var ws: Dictionary = wisp_spots[i]
		var w := GPUParticles3D.new()
		w.name = "SereneWisps_%d" % i
		w.position = ws["pos"]
		w.amount = 110
		w.lifetime = 8.0
		var wm := ParticleProcessMaterial.new()
		wm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		wm.emission_box_extents = ws["ext"]
		wm.initial_velocity_min = 0.04
		wm.initial_velocity_max = 0.16
		wm.gravity = Vector3(0.0, 0.025, 0.0)
		wm.scale_min = 0.045
		wm.scale_max = 0.11
		w.process_material = wm
		var wq := QuadMesh.new()
		wq.size = Vector2(0.11, 0.11)
		var wqm := StandardMaterial3D.new()
		wqm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		wqm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		wqm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		wqm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		wqm.albedo_color = ws["col"]
		wq.material = wqm
		w.draw_pass_1 = wq
		add_child(w)


func _build_water_drips() -> void:
	var drop_mat := StandardMaterial3D.new()
	drop_mat.albedo_color = Color(0.75, 0.94, 1.0, 0.85)
	drop_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drop_mat.emission_enabled = true
	drop_mat.emission = Color(0.42, 0.84, 1.0)
	drop_mat.emission_energy_multiplier = 0.9
	var drop_mesh := SphereMesh.new()
	drop_mesh.radius = 0.035
	drop_mesh.height = 0.11

	var drip_spots := [
		Vector3(1.5, 8.0, 4.0),
		Vector3(-2.5, 7.5, -1.0),
		Vector3(24.0, 9.0, -30.5),
		Vector3(-8.2, 6.0, -21.5),
		Vector3(21.5, 8.0, -4.5),
	]
	for i in range(drip_spots.size()):
		var d := MeshInstance3D.new()
		d.mesh = drop_mesh
		d.material_override = drop_mat
		d.position = drip_spots[i]
		d.set_meta("start_pos", drip_spots[i])
		d.set_meta("speed", 0.0)
		d.set_meta("delay", float(i) * 0.65)
		add_child(d)
		_water_drops.append(d)


func _process(delta: float) -> void:
	_time += delta

	# Animate survey beacon cores
	for br in _beacon_rings:
		var core: Node3D = br["core"]
		var ring: Node3D = br["ring"]
		var ph: float = br["phase"]
		var spd := 2.4 if br["activated"] else 1.0
		core.position.y = 0.98 + sin(_time * 1.8 * spd + ph) * 0.14
		core.rotation.y += delta * 1.1 * spd
		ring.position.y = core.position.y
		ring.rotation.x = sin(_time * 0.9 * spd + ph) * 0.65
		ring.rotation.y += delta * 1.5 * spd

	# Animate falling cave ceiling water drops
	for d in _water_drops:
		var delay: float = d.get_meta("delay")
		if delay > 0.0:
			d.set_meta("delay", delay - delta)
			continue
		var spd: float = d.get_meta("speed") + 9.8 * delta
		d.set_meta("speed", spd)
		d.position.y -= spd * delta
		if d.position.y < CaveSDF.WATER_LEVEL:
			d.position = d.get_meta("start_pos")
			d.set_meta("speed", 0.0)
			d.set_meta("delay", randf_range(0.6, 2.2))
