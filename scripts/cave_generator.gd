class_name CaveGenerator
extends Node3D
## Builds the complete cave mesh, collision, water surface, lighting landmarks,
## stalactites, crystal clusters, bioluminescent flora, vines, droplets, and beacons.

signal beacon_activated(count: int, total: int, beacon_name: String)

var sdf: CaveSDF
var theme: CaveTheme
var fish: CaveFish
var crabs: CaveCrabs
var birds: CaveBirds
var dressing: CaveDressing
var cave_material: ShaderMaterial
var water_material: ShaderMaterial
var halocline_layers: Array[Dictionary] = []
var _wall_torches: Array[Dictionary] = []
var beacon_nodes: Array[Dictionary] = []
var activated_beacons: int = 0

var _total_beacons: int = 0
var _water_drops: Array[Node3D] = []
var _beacon_rings: Array[Dictionary] = []
var _fireflies: Array[Dictionary] = []
var _time: float = 0.0


func build_world(seed_value: int = 1337) -> void:
	sdf = CaveSDF.new(seed_value)
	theme = CaveTheme.from_seed(seed_value)
	var t0 := Time.get_ticks_msec()
	print("Cave biome: %s | spiral=%s flipX=%.0f yaw=%.0fdeg xz=%.2f depth=%.2f extra=%d" % [
		theme.display_name,
		"EAST" if sdf.spiral_sign > 0.0 else "WEST",
		sdf.flip_x,
		rad_to_deg(sdf.maze_yaw),
		sdf.xz_scale,
		sdf.depth_scale,
		sdf.extra_branch_count,
	])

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
	cave_material.set_shader_parameter("bio_center", sdf.bio_world)
	cave_material.set_shader_parameter("crystal_center", sdf.crystal_world)
	cave_material.set_shader_parameter("vault_center", sdf.vault_world)
	cave_material.set_shader_parameter("rock_tint", theme.rock_tint)
	cave_material.set_shader_parameter("moss_amount", theme.moss_amount)
	cave_material.set_shader_parameter("snow_amount", theme.snow_amount)
	cave_material.set_shader_parameter("ice_amount", theme.ice_amount)
	cave_material.set_shader_parameter("silt_tint", theme.silt_tint)
	cave_material.set_shader_parameter("shimmer_pattern", theme.shimmer_pattern)
	cave_material.set_shader_parameter("shimmer_strength", theme.shimmer_strength)
	cave_material.set_shader_parameter("shimmer_color_a", theme.shimmer_color_a)
	cave_material.set_shader_parameter("shimmer_color_b", theme.shimmer_color_b)
	cave_material.set_shader_parameter("shimmer_scale", theme.shimmer_scale)
	cave_material.set_shader_parameter("shimmer_seed", theme.shimmer_seed)

	# 3. Generate organic cave mesh via Smooth Surface Nets
	var cave_mesh := CaveMesher.build_cave_mesh(sdf, 1.38, 8)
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
	water_material.set_shader_parameter("shallow_color", theme.water_shallow)
	water_material.set_shader_parameter("deep_color", theme.water_deep)
	water_material.set_shader_parameter("absorb_rate", theme.water_absorb)

	var water_mesh := PlaneMesh.new()
	water_mesh.size = Vector2(130.0, 130.0)
	water_mesh.subdivide_width = 56
	water_mesh.subdivide_depth = 52
	var water_inst := MeshInstance3D.new()
	water_inst.name = "WaterSurface"
	water_inst.mesh = water_mesh
	water_inst.material_override = water_material
	water_inst.position = Vector3(0.0, CaveSDF.WATER_LEVEL, -18.0)
	water_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water_inst)

	# 5. Dramatic cenote sunbeam god-ray shafts & surreal mid-water halocline layers
	_build_god_rays()
	_build_haloclines(tex_wnrm)

	# 6. Procedural dressing (all raycast-anchored to real SDF rock!)
	_build_cenote_vines(seed_value)
	_build_icicles(seed_value)
	_build_speleothems(seed_value)
	_build_crystals(tex_cnrm, seed_value)
	_build_bio_flora(seed_value)
	_build_underwater_corals(seed_value)
	_build_amber_vault_deposits(seed_value)
	_build_wall_torches(seed_value)
	_build_cave_vegetation(seed_value)
	_build_underwater_pebbles(seed_value)
	_build_biome_lights()
	_build_ambient_particles()
	_build_snow_particles()
	_build_ground_fog_banks(seed_value)
	_build_cave_fireflies(seed_value)
	_build_water_drips()

	var landmarks := CaveLandmarks.new()
	landmarks.name = "CaveLandmarks"
	add_child(landmarks)
	landmarks.build_all(sdf, seed_value)

	fish = CaveFish.new()
	fish.name = "CaveFish"
	add_child(fish)
	fish.build_all(sdf, seed_value)

	crabs = CaveCrabs.new()
	crabs.name = "CaveCrabs"
	add_child(crabs)
	crabs.build_all(sdf, seed_value)

	birds = CaveBirds.new()
	birds.name = "CaveBirds"
	add_child(birds)
	birds.build_all(sdf, seed_value)

	dressing = CaveDressing.new()
	dressing.name = "CaveDressing"
	add_child(dressing)
	dressing.build_all(sdf, theme, seed_value)

	var dt := Time.get_ticks_msec() - t0
	print("Cenote Obscura cave built in %d ms (%d vertices)" % [dt, cave_mesh.surface_get_array_len(0)])


func set_sonar(origin: Vector3, radius: float, strength: float) -> void:
	if cave_material:
		cave_material.set_shader_parameter("sonar_origin", origin)
		cave_material.set_shader_parameter("sonar_radius", radius)
		cave_material.set_shader_parameter("sonar_strength", strength)


func _build_haloclines(water_nrm: Texture2D) -> void:
	"""Eerie, glassy salt/freshwater boundary mirrors suspended inside deep chambers (zero self-glow!)."""
	halocline_layers.clear()
	var sh := load("res://shaders/halocline.gdshader") as Shader
	var defs: Array[Dictionary] = [
		{"pos": sdf.column_world + Vector3(0.0, -0.8, 0.0), "r": 14.5}, # Sunken Column Hall mirror layer
		{"pos": sdf.bio_world + Vector3(0.0, 2.2, 0.0), "r": 15.0},    # Deep Bio Grotto boundary
	]
	for vc in sdf.vast_caverns:
		defs.append({"pos": vc["center"] + Vector3(0.0, -1.5, 0.0), "r": maxf(vc["radii"].x, vc["radii"].z) * 0.92})

	var container := Node3D.new()
	container.name = "HaloclineLayers"
	add_child(container)

	for i in range(defs.size()):
		var d: Dictionary = defs[i]
		var r: float = d["r"]
		var mat := ShaderMaterial.new()
		mat.shader = sh
		mat.set_shader_parameter("water_normal", water_nrm)
		mat.set_shader_parameter("radius", r)
		mat.set_shader_parameter("layer_tint", Color(0.36, 0.72, 0.76) if theme.water_clarity > 0.45 else Color(0.46, 0.56, 0.36))

		var pm := PlaneMesh.new()
		pm.size = Vector2(r * 2.0, r * 2.0)
		pm.subdivide_width = 24
		pm.subdivide_depth = 24

		var mi := MeshInstance3D.new()
		mi.name = "Halocline_%d" % i
		mi.mesh = pm
		mi.material_override = mat
		mi.position = d["pos"]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		container.add_child(mi)

		halocline_layers.append({"pos": d["pos"], "r": r})


func _build_god_rays() -> void:
	var ray_mat := ShaderMaterial.new()
	ray_mat.shader = load("res://shaders/god_ray.gdshader") as Shader
	ray_mat.set_shader_parameter("beam_color", Vector3(0.58, 0.94, 1.0))
	ray_mat.set_shader_parameter("intensity", 0.045)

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
	if theme.vine_mult <= 0.05:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 17

	var vine_mat := StandardMaterial3D.new()
	vine_mat.albedo_color = Color(0.11, 0.28, 0.10) if theme.moss_amount > 0.5 else Color(0.16, 0.22, 0.12)
	vine_mat.roughness = 0.85
	vine_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var count := int(round(28.0 * theme.vine_mult))
	for i in range(count):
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


func _build_icicles(seed_val: int) -> void:
	"""Hanging glossy translucent glacial icicles across cave mouth & cold vaults."""
	if theme.ice_amount < 0.35:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 313

	var ice_mat := StandardMaterial3D.new()
	ice_mat.albedo_color = Color(0.74, 0.90, 1.0, 0.78)
	ice_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ice_mat.roughness = 0.07
	ice_mat.metallic = 0.12
	ice_mat.clearcoat_enabled = true
	ice_mat.clearcoat = 1.0
	ice_mat.clearcoat_roughness = 0.04

	var icicle_meshes: Array[ArrayMesh] = []
	for k in range(4):
		icicle_meshes.append(PropMeshes.make_stalactite(rng.randf_range(1.4, 3.6), rng.randf_range(0.11, 0.24), 7, 5, seed_val + 640 + k * 29))

	var container := Node3D.new()
	container.name = "GlacialIcicles"
	add_child(container)

	var zones := [
		{"c": sdf.entrance_mouth, "r": 3.0, "n": 18},                  # Cave entrance arch curtain!
		{"c": sdf.entrance_mid + Vector3(0.0, 2.4, 0.0), "r": 2.4, "n": 12}, # Spiraling throat ceiling
		{"c": Vector3(0.0, 5.5, 9.2), "r": 7.0, "n": 22},              # Cenote ledge ceiling
		{"c": sdf.to_world_dry(Vector3(22.0, 5.8, -5.0)), "r": 7.5, "n": 22}, # Echoing Arch ceiling
		{"c": sdf.air_bell_world + Vector3(0.0, 1.0, 0.0), "r": 5.2, "n": 16}, # Breathing Dome ceiling
	]
	for z in zones:
		var c: Vector3 = z["c"]
		var rad: float = z["r"]
		for _i in range(z["n"]):
			var p := c + Vector3(rng.randf_range(-rad, rad), rng.randf_range(-1.0, 1.5), rng.randf_range(-rad * 0.65, rad * 0.65))
			if sdf.evaluate(p) >= -0.35:
				continue
			var hit := sdf.ray_to_surface(p, Vector3.UP, 14.0, 0.35)
			if hit["hit"] and hit["normal"].y < -0.32 and hit["pos"].y > CaveSDF.WATER_LEVEL + 1.0:
				var mi := MeshInstance3D.new()
				mi.mesh = icicle_meshes[rng.randi() % icicle_meshes.size()]
				mi.material_override = ice_mat
				mi.position = hit["pos"] + Vector3(0.0, 0.22, 0.0)
				mi.rotation = Vector3(PI, rng.randf_range(0.0, TAU), rng.randf_range(-0.04, 0.04))
				var sc := rng.randf_range(0.55, 1.45)
				mi.scale = Vector3(sc * 0.85, sc * rng.randf_range(0.9, 1.5), sc * 0.85)
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				container.add_child(mi)


func _build_snow_particles() -> void:
	"""Gentle drifting snow flurries outside the cave mouth and inside the cenote skylight."""
	if theme.snow_amount < 0.35:
		return
	var dot_tex := PropMeshes.make_soft_dot_texture(48, 0.28)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.085, 0.085)
	var qmat := StandardMaterial3D.new()
	qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qmat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	qmat.albedo_texture = dot_tex
	qmat.albedo_color = Color(0.86, 0.94, 1.0, 0.72)
	quad.material = qmat

	var spots := [
		{"name": "OutsideSnow", "pos": Vector3(0.0, 18.0, 27.0), "ext": Vector3(13.0, 6.5, 9.5), "amt": 140},
		{"name": "CenoteSnow", "pos": Vector3(0.0, 10.5, -1.2), "ext": Vector3(6.8, 9.5, 6.8), "amt": 85},
	]
	for sp in spots:
		var pts := GPUParticles3D.new()
		pts.name = sp["name"]
		pts.position = sp["pos"]
		pts.amount = sp["amt"]
		pts.lifetime = 7.5
		var pmat := ParticleProcessMaterial.new()
		pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pmat.emission_box_extents = sp["ext"]
		pmat.direction = Vector3(0.18, -1.0, 0.12)
		pmat.spread = 22.0
		pmat.initial_velocity_min = 0.55
		pmat.initial_velocity_max = 1.25
		pmat.gravity = Vector3(0.0, -0.18, 0.0)
		pmat.scale_min = 0.45
		pmat.scale_max = 1.25
		pts.process_material = pmat
		pts.draw_pass_1 = quad
		add_child(pts)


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
		{"c": sdf.air_bell_world, "r": 5.8, "n": 24, "up": true, "down": true},
		{"c": sdf.column_world, "r": 11.5, "n": 40, "up": true, "down": true},
		{"c": sdf.crystal_world + Vector3(0.0, 4.0, 0.0), "r": 11.0, "n": 34, "up": true, "down": true},
		{"c": sdf.vault_world, "r": 8.5, "n": 32, "up": true, "down": true},
		{"c": sdf.bio_world, "r": 10.5, "n": 30, "up": true, "down": true},
		{"c": sdf.to_world(Vector3(-16.0, -8.5, -15.0)), "r": 6.5, "n": 18, "up": false, "down": true},
	]

	for vc in sdf.vast_caverns:
		anchor_zones.append({
			"c": vc["center"],
			"r": vc["radii"].x * 0.72,
			"n": 42,
			"up": true,
			"down": true,
		})
	for dc in sdf.dry_caverns:
		anchor_zones.append({
			"c": dc["center"],
			"r": dc["radii"].x * 0.72,
			"n": 24,
			"up": true,
			"down": true,
		})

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
	mat_amethyst.set_shader_parameter("emission_strength", 0.58)

	var mat_aqua := ShaderMaterial.new()
	mat_aqua.shader = load("res://shaders/crystal.gdshader") as Shader
	mat_aqua.set_shader_parameter("crystal_normal", crystal_nrm)
	mat_aqua.set_shader_parameter("base_color", Vector3(0.24, 0.78, 0.98))
	mat_aqua.set_shader_parameter("glow_color", Vector3(0.35, 0.94, 1.0))
	mat_aqua.set_shader_parameter("emission_strength", 0.52)

	var mat_quartz := ShaderMaterial.new()
	mat_quartz.shader = load("res://shaders/crystal.gdshader") as Shader
	mat_quartz.set_shader_parameter("crystal_normal", crystal_nrm)
	mat_quartz.set_shader_parameter("base_color", Vector3(0.82, 0.88, 0.96))
	mat_quartz.set_shader_parameter("glow_color", Vector3(0.90, 0.95, 1.0))
	mat_quartz.set_shader_parameter("emission_strength", 0.36)

	var mat_amber_c := ShaderMaterial.new()
	mat_amber_c.shader = load("res://shaders/crystal.gdshader") as Shader
	mat_amber_c.set_shader_parameter("crystal_normal", crystal_nrm)
	mat_amber_c.set_shader_parameter("base_color", Vector3(0.94, 0.56, 0.20))
	mat_amber_c.set_shader_parameter("glow_color", Vector3(1.0, 0.70, 0.28))
	mat_amber_c.set_shader_parameter("emission_strength", 0.46)

	var crys_mats := [mat_amethyst, mat_aqua, mat_quartz, mat_amber_c]

	var meshes: Array[ArrayMesh] = []
	for k in range(4):
		meshes.append(PropMeshes.make_crystal_cluster(rng.randi_range(4, 6), rng.randf_range(0.85, 1.25), seed_val + 300 + k * 19))

	var container := Node3D.new()
	container.name = "Crystals"
	add_child(container)

	# Populate every seed-chosen crystal room (varies count, location, and palette per seed!)
	var rooms: Array[Dictionary] = sdf.crystal_rooms if sdf.crystal_rooms.size() > 0 else [{"center": sdf.crystal_world + Vector3(0.0, 2.5, 0.0), "r": 12.2, "is_hero": true}]
	for ri in range(rooms.size()):
		var rm: Dictionary = rooms[ri]
		var center: Vector3 = rm["center"]
		var rr: float = rm["r"]
		var primary_mat: ShaderMaterial = crys_mats[rng.randi() % crys_mats.size()]
		var accent_mat: ShaderMaterial = crys_mats[rng.randi() % crys_mats.size()]
		var cluster_cnt := rng.randi_range(16, 36)
		for i in range(cluster_cnt):
			var dir := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.65, 0.65), rng.randf_range(-1.0, 1.0)).normalized()
			var hit := sdf.ray_to_surface(center, dir, rr + 4.5, 0.35)
			if not hit["hit"]:
				continue
			var mi := MeshInstance3D.new()
			mi.mesh = meshes[i % meshes.size()]
			mi.material_override = primary_mat if rng.randf() < 0.72 else accent_mat
			mi.position = hit["pos"] - hit["normal"] * 0.16
			mi.quaternion = Quaternion(Vector3.UP, hit["normal"]) * Quaternion(Vector3.UP, rng.randf_range(0.0, TAU))
			var sc := rng.randf_range(0.55, 1.42)
			mi.scale = Vector3(sc, sc * rng.randf_range(0.85, 1.35), sc)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			container.add_child(mi)

		# Optional hero crystal spire (NOT guaranteed on every seed or in the same room!)
		if rm.get("is_hero", false):
			var island_hit := sdf.ray_to_surface(center + Vector3(0.0, 3.5, 0.0), Vector3.DOWN, 12.0, 0.2)
			if island_hit["hit"]:
				var hero := MeshInstance3D.new()
				hero.mesh = PropMeshes.make_crystal_cluster(rng.randi_range(5, 8), rng.randf_range(1.15, 1.75), seed_val + 999 + ri * 41)
				hero.material_override = primary_mat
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
	mat_cyan.set_shader_parameter("intensity", 0.92)

	var mat_violet := ShaderMaterial.new()
	mat_violet.shader = load("res://shaders/bio_glow.gdshader") as Shader
	mat_violet.set_shader_parameter("base_color", Vector3(0.14, 0.10, 0.30))
	mat_violet.set_shader_parameter("glow_color", Vector3(0.38, 0.56, 1.0))
	mat_violet.set_shader_parameter("pulse_speed", 1.15)
	mat_violet.set_shader_parameter("phase", 1.9)
	mat_violet.set_shader_parameter("intensity", 0.95)

	var meshes: Array[ArrayMesh] = []
	for k in range(4):
		meshes.append(PropMeshes.make_mushroom_cluster(seed_val + 500 + k * 23))

	var container := Node3D.new()
	container.name = "BioFlora"
	add_child(container)

	# Strictly rare & isolated inside the deepest Bioluminescent Grotto biome only
	var origins := [
		sdf.to_world(Vector3(-12.0, -49.2, -52.0)),
		sdf.to_world(Vector3(0.5, -48.8, -51.4)),
	]
	for o in origins:
		for _i in range(11):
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
	mat_amber.set_shader_parameter("emission_strength", 0.56)

	var mesh := PropMeshes.make_crystal_cluster(5, 1.0, seed_val + 777)
	var container := Node3D.new()
	container.name = "AmberDeposits"
	add_child(container)

	for _i in range(22):
		var dir := Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.7, 0.6), rng.randf_range(-1.0, 1.0)).normalized()
		var hit := sdf.ray_to_surface(sdf.vault_world, dir, 12.0, 0.35)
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


func _build_wall_torches(seed_val: int) -> void:
	"""Occasional weathered wooden torches pinned to dry cave walls by previous explorers."""
	_wall_torches.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 9413

	var mat_wood := StandardMaterial3D.new()
	mat_wood.albedo_color = Color(0.24, 0.16, 0.10)
	mat_wood.roughness = 0.90

	var mat_iron := StandardMaterial3D.new()
	mat_iron.albedo_color = Color(0.20, 0.22, 0.24)
	mat_iron.metallic = 0.72
	mat_iron.roughness = 0.48

	var flame_shader := load("res://shaders/torch_flame.gdshader") as Shader
	var spark_tex := PropMeshes.make_soft_dot_texture(16, 0.18)

	var stick_mesh := CylinderMesh.new()
	stick_mesh.top_radius = 0.036
	stick_mesh.bottom_radius = 0.026
	stick_mesh.height = 0.56

	var ring_mesh := CylinderMesh.new()
	ring_mesh.top_radius = 0.048
	ring_mesh.bottom_radius = 0.048
	ring_mesh.height = 0.06

	var container := Node3D.new()
	container.name = "ExplorerWallTorches"
	add_child(container)

	for dc in sdf.dry_caverns:
		if not dc.get("has_torches", false):
			continue
		var c: Vector3 = dc["center"]
		var rr: float = maxf(dc["radii"].x, dc["radii"].z)
		var count := rng.randi_range(1, 2)
		for _i in range(count):
			var ang := rng.randf_range(0.0, TAU)
			var dir := Vector3(cos(ang), rng.randf_range(-0.18, 0.12), sin(ang)).normalized()
			var origin := Vector3(c.x, maxf(c.y - 1.2, 3.0), c.z)
			if sdf.evaluate(origin) >= -0.35:
				origin = c
			var hit := sdf.ray_to_surface(origin, dir, rr + 5.0, 0.3)
			if not hit["hit"]:
				continue
			var hp: Vector3 = hit["pos"]
			var hn: Vector3 = hit["normal"]
			# Mount strictly on dry side walls above water!
			if hp.y < CaveSDF.WATER_LEVEL + 0.9 or absf(hn.y) > 0.70:
				continue

			var root := Node3D.new()
			root.position = hp + hn * 0.08
			var h_nrm := Vector3(hn.x, 0.0, hn.z).normalized()
			if h_nrm.length_squared() < 0.01:
				h_nrm = Vector3.FORWARD
			root.look_at_from_position(root.position, root.position + h_nrm, Vector3.UP)
			container.add_child(root)

			# Angled wooden torch shaft pinned out from the rock wall
			var shaft := MeshInstance3D.new()
			shaft.mesh = stick_mesh
			shaft.material_override = mat_wood
			shaft.position = Vector3(0.0, 0.08, -0.18)
			shaft.rotation_degrees = Vector3(32.0, 0.0, 0.0)
			root.add_child(shaft)

			var collar := MeshInstance3D.new()
			collar.mesh = ring_mesh
			collar.material_override = mat_iron
			collar.position = Vector3(0.0, -0.02, -0.06)
			collar.rotation_degrees = Vector3(32.0, 0.0, 0.0)
			root.add_child(collar)

			var flame := CaveDressing.make_realistic_flame(flame_shader, spark_tex, Vector2(0.24, 0.42), rng.randf_range(0.0, 50.0), 2.5, true)
			flame.position = Vector3(0.0, 0.30, -0.32)
			root.add_child(flame)

			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.62, 0.22)
			l.light_energy = 1.85
			l.omni_range = 11.5
			l.omni_attenuation = 1.45
			l.position = Vector3(0.0, 0.42, -0.36)
			l.shadow_enabled = false
			root.add_child(l)

			_wall_torches.append({"light": l, "flame": flame, "base": 1.85, "phase": rng.randf_range(0.0, TAU)})


func _build_cave_vegetation(seed_val: int) -> void:
	"""Natural matte cave ferns/moss tufts in damp dry rooms and swaying kelp blades in select flooded rooms."""
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 6101

	# Zero self-emission: matte organic greens that respond strictly to real light!
	var fern_mat := StandardMaterial3D.new()
	fern_mat.albedo_color = Color(0.14, 0.28, 0.11) if theme.moss_amount > 0.3 else Color(0.20, 0.26, 0.14)
	fern_mat.roughness = 0.88
	fern_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var kelp_mat := StandardMaterial3D.new()
	kelp_mat.albedo_color = Color(0.10, 0.24, 0.14) if theme.water_clarity > 0.5 else Color(0.16, 0.22, 0.11)
	kelp_mat.roughness = 0.72
	kelp_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var fern_meshes: Array[ArrayMesh] = []
	var kelp_meshes: Array[ArrayMesh] = []
	for k in range(3):
		fern_meshes.append(PropMeshes.make_fern_cluster(seed_val + 6200 + k * 17, 7, rng.randf_range(0.45, 0.78)))
		kelp_meshes.append(PropMeshes.make_kelp_blade(seed_val + 6300 + k * 23, rng.randf_range(1.1, 2.2)))

	var container := Node3D.new()
	container.name = "CaveVegetation"
	add_child(container)

	# 1. Dry-room fern & moss tufts (skipped when snow-covered!)
	if theme.snow_amount < 0.35:
		var dry_mult := 1.45 if theme.moss_amount > 0.7 else 0.75
		var dry_zones := [
			{"c": Vector3(0.0, 12.2, 26.8), "r": 7.5, "n": int(round(18.0 * dry_mult))}, # Outside clearing rim
			{"c": Vector3(0.0, 3.6, 9.5), "r": 5.5, "n": int(round(14.0 * dry_mult))},   # Cenote dry alcove
			{"c": sdf.air_bell_world, "r": 4.8, "n": int(round(10.0 * dry_mult))},       # Breathing Dome
			{"c": sdf.crystal_world + Vector3(0.0, 3.0, 0.0), "r": 3.5, "n": int(round(8.0 * dry_mult))}, # Crystal Island
		]
		for dc in sdf.dry_caverns:
			dry_zones.append({"c": dc["center"], "r": dc["radii"].x * 0.65, "n": int(round(16.0 * dry_mult))})
		for z in dry_zones:
			var c: Vector3 = z["c"]
			var rad: float = z["r"]
			for _i in range(z["n"]):
				var p := c + Vector3(rng.randf_range(-rad, rad), rng.randf_range(-1.5, 2.0), rng.randf_range(-rad, rad))
				if sdf.evaluate(p) >= -0.25:
					continue
				var hit := sdf.ray_to_surface(p, Vector3.DOWN, 10.0, 0.25)
				if not hit["hit"]:
					continue
				var hp: Vector3 = hit["pos"]
				var hn: Vector3 = hit["normal"]
				if hp.y < CaveSDF.WATER_LEVEL + 0.15 or hn.y < 0.60:
					continue
				# Keep spawn spot clear
				if Vector2(hp.x - CaveSDF.SPAWN_POS.x, hp.z - CaveSDF.SPAWN_POS.z).length() < 2.2 and hp.y > 7.0:
					continue
				var mi := MeshInstance3D.new()
				mi.mesh = fern_meshes[rng.randi() % fern_meshes.size()]
				mi.material_override = fern_mat
				mi.position = hp - hn * 0.04
				mi.quaternion = Quaternion(Vector3.UP, hn) * Quaternion(Vector3.UP, rng.randf_range(0.0, TAU))
				var sc := rng.randf_range(0.75, 1.45)
				mi.scale = Vector3(sc, sc, sc)
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				container.add_child(mi)

	# 2. Underwater kelp & seagrass blades in select submerged chambers
	var wet_zones := [
		{"c": Vector3(0.0, -3.5, 0.0), "r": 8.5, "n": 22},                             # Cenote pool
		{"c": sdf.to_world(Vector3(-12.5, -6.5, -11.5)), "r": 5.0, "n": 10},           # West Siphon
		{"c": sdf.column_world, "r": 9.0, "n": 18},                                    # Sunken Column Hall
		{"c": sdf.crystal_world + Vector3(0.0, -6.5, 0.0), "r": 7.5, "n": 14},         # Crystal Cathedral basin
	]
	for vc in sdf.vast_caverns:
		wet_zones.append({"c": vc["center"] - Vector3(0.0, vc["radii"].y * 0.25, 0.0), "r": vc["radii"].x * 0.60, "n": 20})
	for z in wet_zones:
		var c: Vector3 = z["c"]
		var rad: float = z["r"]
		for _i in range(z["n"]):
			var p := c + Vector3(rng.randf_range(-rad, rad), rng.randf_range(-1.5, 2.0), rng.randf_range(-rad, rad))
			if sdf.evaluate(p) >= -0.25:
				continue
			var hit := sdf.ray_to_surface(p, Vector3.DOWN, 14.0, 0.3)
			if not hit["hit"]:
				continue
			var hp: Vector3 = hit["pos"]
			var hn: Vector3 = hit["normal"]
			if hp.y > CaveSDF.WATER_LEVEL - 0.55 or hn.y < 0.55:
				continue
			var mi := MeshInstance3D.new()
			mi.mesh = kelp_meshes[rng.randi() % kelp_meshes.size()]
			mi.material_override = kelp_mat
			mi.position = hp - hn * 0.06
			mi.quaternion = Quaternion(Vector3.UP, hn) * Quaternion(Vector3.UP, rng.randf_range(0.0, TAU))
			var sc := rng.randf_range(0.70, 1.55)
			mi.scale = Vector3(sc, sc * rng.randf_range(0.85, 1.35), sc)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			container.add_child(mi)


func _build_underwater_pebbles(seed_val: int) -> void:
	"""Scattered tiny rounded pebbles & sand stones on submerged cave floors (single MultiMesh draw call!)."""
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 3011

	var zones := [
		{"c": Vector3(0.0, -3.5, 0.0), "r": 10.5, "n": 75},
		{"c": sdf.to_world(Vector3(-12.0, -7.0, -11.5)), "r": 7.0, "n": 36},
		{"c": sdf.column_world, "r": 11.5, "n": 65},
		{"c": sdf.crystal_world + Vector3(0.0, -6.5, 0.0), "r": 9.5, "n": 42},
		{"c": sdf.bio_world, "r": 11.0, "n": 55},
		{"c": sdf.vault_world, "r": 8.2, "n": 40},
		{"c": sdf.survivor_pos, "r": 4.2, "n": 24},
	]
	for vc in sdf.vast_caverns:
		zones.append({"c": vc["center"] - Vector3(0.0, vc["radii"].y * 0.25, 0.0), "r": vc["radii"].x * 0.75, "n": 55})

	var xforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	var base_col := theme.silt_tint

	for z in zones:
		var c: Vector3 = z["c"]
		var rad: float = z["r"]
		for _i in range(z["n"]):
			var p := c + Vector3(rng.randf_range(-rad, rad), rng.randf_range(-1.5, 1.8), rng.randf_range(-rad, rad))
			if sdf.evaluate(p) >= -0.25:
				continue
			var hit := sdf.ray_to_surface(p, Vector3.DOWN, 12.0, 0.3)
			if not hit["hit"]:
				continue
			var hp: Vector3 = hit["pos"]
			var hn: Vector3 = hit["normal"]
			if hp.y > CaveSDF.WATER_LEVEL - 0.3 or hn.y < 0.55:
				continue
			var sx := rng.randf_range(0.045, 0.145)
			var sy := sx * rng.randf_range(0.42, 0.72)
			var sz := sx * rng.randf_range(0.75, 1.25)
			var basis := Basis.from_euler(Vector3(rng.randf_range(-0.25, 0.25), rng.randf_range(0.0, TAU), rng.randf_range(-0.25, 0.25))).scaled(Vector3(sx, sy, sz))
			xforms.append(Transform3D(basis, hp + hn * (sy * 0.25)))
			var v := rng.randf_range(0.68, 1.26)
			colors.append(Color(clampf(base_col.r * v, 0.05, 0.95), clampf(base_col.g * v, 0.05, 0.95), clampf(base_col.b * v, 0.05, 0.95)))

	if xforms.is_empty():
		return

	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 7
	sphere.rings = 4

	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.88
	mat.metallic = 0.0

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = sphere
	mm.instance_count = xforms.size()
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, colors[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "UnderwaterPebbles"
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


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
		cm.set_shader_parameter("glow_intensity", 1.02)
		cm.set_shader_parameter("sway_amount", 0.08)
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

	# Rare, biome-exclusive reef oases — most of the cave remains stark dark limestone!
	var coral_zones := [
		{"c": sdf.bio_world, "r": 11.0, "n": 18, "pal": [0, 2, 4]},
		{"c": sdf.vault_world, "r": 7.8, "n": 14, "pal": [3, 1]},
	]

	# Corals are purely light-reactive (zero self-glow OmniLight3D)
	var light_budget := 0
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
				cl.light_energy = 0.09
				cl.omni_range = 2.6
				cl.omni_attenuation = 2.2
				cl.position = hp + hit["normal"] * 0.55
				cl.shadow_enabled = false
				container.add_child(cl)
				light_budget -= 1
				lights_in_zone += 1


func _build_biome_lights() -> void:
	# Zero ambient underwater glow lights — all natural underwater life, crystals,
	# and rock shine exclusively when lit by the diver's headlamp or glowsticks!
	pass


func _build_beacons() -> void:
	# Removed underwater glowing globes/pedestals for a cleaner, more authentic cave-diving world.
	_total_beacons = 0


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
			mat.emission_enabled = true
			mat.emission_energy_multiplier = 5.5
			(visual["light"] as OmniLight3D).light_energy = 5.0
			(visual["light"] as OmniLight3D).omni_range = 15.0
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
	# Zero self-illuminating underwater spores or wisps! Only faint matte cenote motes remain.
	var dot_tex := PropMeshes.make_soft_dot_texture(64, 0.22)
	var motes := GPUParticles3D.new()
	motes.name = "CenoteMotes"
	motes.position = Vector3(0.0, 5.5, -1.0)
	motes.amount = 34
	motes.lifetime = 9.0
	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = Vector3(8.5, 6.5, 8.5)
	pmat.direction = Vector3(0.2, -0.35, 0.1)
	pmat.initial_velocity_min = 0.06
	pmat.initial_velocity_max = 0.20
	pmat.gravity = Vector3(0.0, -0.025, 0.0)
	pmat.scale_min = 0.35
	pmat.scale_max = 0.85
	motes.process_material = pmat

	var quad := QuadMesh.new()
	quad.size = Vector2(0.042, 0.042)
	var qmat := StandardMaterial3D.new()
	qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qmat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	qmat.albedo_texture = dot_tex
	qmat.albedo_color = Color(0.68, 0.82, 0.90, 0.26)
	quad.material = qmat
	motes.draw_pass_1 = quad
	add_child(motes)


func _build_ground_fog_banks(seed_val: int) -> void:
	"""True 3D volumetric FogVolumes hugging the floors of murky passages like rolling fog over ground."""
	var noise := FastNoiseLite.new()
	noise.seed = seed_val + 444
	noise.frequency = 0.09
	noise.fractal_octaves = 3
	var ntex := NoiseTexture3D.new()
	ntex.noise = noise
	ntex.width = 48
	ntex.height = 24
	ntex.depth = 48
	ntex.seamless = true

	var bank_defs := [
		{"pos": sdf.to_world(Vector3(-16.5, -10.8, -14.8)), "size": Vector3(11.0, 3.2, 11.0), "dens": 0.42},
		{"pos": sdf.to_world(Vector3(-2.5, -9.8, 0.8)), "size": Vector3(10.0, 2.6, 8.5), "dens": 0.48},
		{"pos": sdf.to_world(Vector3(-28.5, -18.5, -35.8)), "size": Vector3(16.0, 3.8, 16.0), "dens": 0.46},
		{"pos": sdf.to_world(Vector3(31.5, -16.8, -33.8)), "size": Vector3(10.5, 3.0, 10.5), "dens": 0.44},
		{"pos": sdf.to_world(Vector3(-25.8, -48.2, -48.5)), "size": Vector3(12.0, 3.2, 12.0), "dens": 0.40},
		{"pos": sdf.bio_world + Vector3(0.0, -3.5, 0.0), "size": Vector3(18.0, 3.2, 12.0), "dens": 0.36},
	]

	var container := Node3D.new()
	container.name = "GroundFogBanks"
	add_child(container)

	for i in range(bank_defs.size()):
		var bd: Dictionary = bank_defs[i]
		var fv := FogVolume.new()
		fv.name = "FogBank_%d" % i
		fv.position = bd["pos"]
		fv.size = bd["size"]
		fv.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID

		var fmat := FogMaterial.new()
		fmat.density = float(bd["dens"]) * theme.fog_bank_mult
		fmat.albedo = theme.fog_bank_color
		fmat.emission = Color(0.0, 0.0, 0.0)
		fmat.height_falloff = 1.6 # Hugs the floor like low ground fog!
		fmat.edge_fade = 0.65
		fmat.density_texture = ntex
		fv.material = fmat
		container.add_child(fv)


func _build_cave_fireflies(seed_val: int) -> void:
	"""Occasional warm softly blinking fireflies drifting strictly ABOVE water in dry caves."""
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 2027
	var dot_tex := PropMeshes.make_soft_dot_texture(48, 0.32)

	var spots := [
		{"c": Vector3(0.0, 12.6, 26.2), "r": 6.5, "n": 6},  # Outside clearing under auroras
		{"c": sdf.entrance_mid, "r": 2.0, "n": 3},          # Spiraling entrance slope
		{"c": Vector3(0.0, 3.2, 8.8), "r": 4.2, "n": 3},    # Cenote dry alcove
		{"c": sdf.crystal_world + Vector3(0.0, 5.8, 0.0), "r": 6.5, "n": 4}, # Crystal Cathedral air dome
	]
	for dc in sdf.dry_caverns:
		spots.append({"c": dc["center"] + Vector3(0.0, 0.5, 0.0), "r": dc["radii"].x * 0.55, "n": 5})

	var container := Node3D.new()
	container.name = "CaveFireflies"
	add_child(container)

	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.11, 0.11)

	for s in spots:
		var c: Vector3 = s["c"]
		var rad: float = s["r"]
		var ff_count := maxi(0, int(round(float(s["n"]) * theme.firefly_mult)))
		for _i in range(ff_count):
			var pos := c + Vector3(rng.randf_range(-rad, rad), rng.randf_range(-0.6, 1.8), rng.randf_range(-rad, rad))
			# Keep strictly above water and inside open space!
			if pos.y < CaveSDF.WATER_LEVEL + 0.9 or sdf.evaluate(pos) >= -0.35:
				continue

			var col := theme.firefly_color_a if rng.randf() < 0.6 else theme.firefly_color_b
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			mat.albedo_texture = dot_tex
			mat.albedo_color = Color(col.r, col.g, col.b, 0.0)

			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			mi.material_override = mat
			mi.position = pos
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			container.add_child(mi)

			_fireflies.append({
				"node": mi,
				"mat": mat,
				"col": col,
				"origin": pos,
				"phase": rng.randf_range(0.0, TAU),
				"blink_spd": rng.randf_range(0.32, 0.68),
				"drift_r": rng.randf_range(0.45, 1.15),
			})


func _build_water_drips() -> void:
	var drop_mat := StandardMaterial3D.new()
	drop_mat.albedo_color = Color(0.75, 0.94, 1.0, 0.72)
	drop_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drop_mat.roughness = 0.04
	drop_mat.metallic = 0.45
	drop_mat.clearcoat_enabled = true
	drop_mat.clearcoat = 1.0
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

	# Animate occasional glowing fireflies drifting & blinking softly above water
	for ff in _fireflies:
		var ph: float = ff["phase"]
		var node: Node3D = ff["node"]
		var origin: Vector3 = ff["origin"]
		var dr: float = ff["drift_r"]
		node.position = origin + Vector3(
			sin(_time * 0.42 + ph) * dr,
			sin(_time * 0.65 + ph * 1.3) * 0.35,
			cos(_time * 0.38 + ph * 0.8) * dr
		)
		# Soft organic blink: dark most of the time, glows warmly briefly!
		var wave := sin(_time * ff["blink_spd"] + ph)
		var glow := pow(maxf(wave, 0.0), 4.0) * 0.92
		var col: Color = ff["col"]
		(ff["mat"] as StandardMaterial3D).albedo_color = Color(col.r, col.g, col.b, glow)

	# Flicker rare explorer wall-torches warmly
	for wt in _wall_torches:
		var ph: float = wt["phase"]
		var base: float = wt["base"]
		var flk := 0.84 + 0.16 * sin(_time * 8.2 + ph) * cos(_time * 13.7 + ph * 0.7)
		(wt["light"] as OmniLight3D).light_energy = base * flk
		var flm: Node3D = wt["flame"]
		flm.scale = Vector3(1.0, 0.88 + 0.24 * flk, 1.0)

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
