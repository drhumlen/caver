class_name CaveLandmarks
extends Node3D
## Sparse, organic underground landmarks for Cenote Obscura (less is more — zero boxy clutter):
## - Ancient fossilized ribcage buried in the deep cave silt
## - Minimal dry-cave camp lantern & spare capsule O2 tank
## - Waitomo-style dew beads hanging from dark ceilings
## - Rare solitary translucent jellyfish drifting silently in the abyss

var _time: float = 0.0
var _jellyfish: Array[Dictionary] = []
var _camp_flickers: Array[Dictionary] = []


func build_all(sdf: CaveSDF, seed_val: int = 1337) -> void:
	# Clean natural cave only — zero lanterns/globes/boxes!
	_build_fossil_ribcage(sdf)
	_build_glowworms(sdf, seed_val)
	_build_jellyfish(sdf, seed_val)


func _mat(col: Color, rough: float = 0.72, metal: float = 0.0, emit: Color = Color.BLACK, emit_mul: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if emit_mul > 0.0:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = emit_mul
	return m


func _build_fossil_ribcage(sdf: CaveSDF) -> void:
	"""Colossal pale fossilized ribs arching silently out of the deep cave silt."""
	var center := sdf.to_world(Vector3(-28.8, -14.5, -37.2))
	var hit := sdf.ray_to_surface(center, Vector3.DOWN, 12.0, 0.25)
	var floor_y: float = hit["pos"].y if hit["hit"] else -19.8

	var root := Node3D.new()
	root.name = "AncientRibcage"
	root.position = Vector3(center.x, floor_y - 0.55, center.z)
	root.rotation_degrees = Vector3(0.0, -28.0, 0.0)
	add_child(root)

	var mat_bone := _mat(Color(0.68, 0.66, 0.58), 0.78, 0.0)

	for s in range(7):
		var z_off := (float(s) - 3.0) * 1.45
		var arch_scale := 1.0 - absf(float(s) - 3.0) * 0.14
		var vert := MeshInstance3D.new()
		var vm := CylinderMesh.new()
		vm.top_radius = 0.28 * arch_scale
		vm.bottom_radius = 0.34 * arch_scale
		vm.height = 0.65
		vert.mesh = vm
		vert.material_override = mat_bone
		vert.position = Vector3(0.0, 0.25, z_off)
		vert.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		root.add_child(vert)

		for side in [-1.0, 1.0]:
			var rib := MeshInstance3D.new()
			var rm := TorusMesh.new()
			rm.inner_radius = 2.65 * arch_scale
			rm.outer_radius = (2.65 + 0.17) * arch_scale
			rm.rings = 24
			rm.ring_segments = 8
			rib.mesh = rm
			rib.material_override = mat_bone
			rib.position = Vector3(side * 0.2, 0.4, z_off)
			rib.rotation_degrees = Vector3(0.0, 0.0, side * 12.0)
			rib.scale = Vector3(0.85, 1.35, 0.55)
			root.add_child(rib)


func _build_abandoned_camp(sdf: CaveSDF) -> void:
	"""Minimal forgotten dry-cave lantern and spare O2 tank (no boxy crates)."""
	var spots := [
		sdf.to_world_dry(Vector3(23.2, 5.5, -4.6)),
		sdf.crystal_world + Vector3(-0.6, 5.6, 0.0),
	]
	var mat_tank := _mat(Color(0.56, 0.24, 0.14), 0.58, 0.35)
	var mat_lantern := _mat(Color(1.0, 0.68, 0.22), 0.1, 0.0, Color(1.0, 0.58, 0.14), 5.0)
	var mat_metal := _mat(Color(0.22, 0.24, 0.26), 0.45, 0.78)

	for i in range(spots.size()):
		var hit := sdf.ray_to_surface(spots[i], Vector3.DOWN, 10.0, 0.2)
		if not hit["hit"]:
			continue
		var p: Vector3 = hit["pos"]
		if p.y < CaveSDF.WATER_LEVEL + 0.15:
			continue

		var camp := Node3D.new()
		camp.name = "AbandonedCamp_%d" % i
		camp.position = p
		add_child(camp)

		var tank := MeshInstance3D.new()
		var tm := CapsuleMesh.new()
		tm.radius = 0.11
		tm.height = 0.58
		tank.mesh = tm
		tank.material_override = mat_tank
		tank.position = Vector3(0.45, 0.28, -0.15)
		tank.rotation_degrees = Vector3(18.0, 0.0, -24.0)
		camp.add_child(tank)

		var cage := MeshInstance3D.new()
		var cgm := CylinderMesh.new()
		cgm.top_radius = 0.11
		cgm.bottom_radius = 0.13
		cgm.height = 0.36
		cage.mesh = cgm
		cage.material_override = mat_metal
		cage.position = Vector3(0.0, 0.18, 0.15)
		camp.add_child(cage)

		var bulb := MeshInstance3D.new()
		var bm := SphereMesh.new()
		bm.radius = 0.08
		bm.height = 0.16
		bulb.mesh = bm
		bulb.material_override = mat_lantern
		bulb.position = Vector3(0.0, 0.22, 0.15)
		camp.add_child(bulb)

		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.64, 0.24)
		l.light_energy = 1.9
		l.omni_range = 10.0
		l.omni_attenuation = 1.6
		l.position = Vector3(0.0, 0.52, 0.15)
		l.shadow_enabled = false
		camp.add_child(l)
		_camp_flickers.append({"light": l, "base": 1.9, "phase": float(i) * 3.1})


func _build_glowworms(sdf: CaveSDF, seed_val: int) -> void:
	"""Delicate reflective dew beads hanging on silk threads from dark cave ceilings."""
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 1401

	var mat_thread := _mat(Color(0.72, 0.88, 0.96), 0.14, 0.85)
	var mat_bead := _mat(Color(0.84, 0.96, 1.0), 0.03, 0.96)
	mat_bead.clearcoat_enabled = true
	mat_bead.clearcoat = 1.0

	var bead_mesh := SphereMesh.new()
	bead_mesh.radius = 0.032
	bead_mesh.height = 0.064
	var thread_mesh := CylinderMesh.new()
	thread_mesh.top_radius = 0.005
	thread_mesh.bottom_radius = 0.005

	var zones := [
		{"c": sdf.air_bell_world + Vector3(0.0, 1.0, 0.0), "r": 4.8, "n": 18},
		{"c": sdf.crystal_world + Vector3(0.0, 8.2, 0.0), "r": 8.0, "n": 12},
	]
	var container := Node3D.new()
	container.name = "CaveGlowworms"
	add_child(container)

	for z in zones:
		var c: Vector3 = z["c"]
		var rad: float = z["r"]
		for _i in range(z["n"]):
			var p := c + Vector3(rng.randf_range(-rad, rad), rng.randf_range(-1.2, 1.2), rng.randf_range(-rad, rad))
			if sdf.evaluate(p) >= -0.4:
				continue
			var hit := sdf.ray_to_surface(p, Vector3.UP, 10.0, 0.35)
			if not hit["hit"] or hit["normal"].y > -0.35:
				continue
			var length := rng.randf_range(0.45, 2.2)
			var anchor: Vector3 = hit["pos"]

			var line := MeshInstance3D.new()
			line.mesh = thread_mesh
			line.material_override = mat_thread
			line.position = anchor - Vector3(0.0, length * 0.5, 0.0)
			line.scale = Vector3(1.0, length, 1.0)
			line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			container.add_child(line)

			var bead := MeshInstance3D.new()
			bead.mesh = bead_mesh
			bead.material_override = mat_bead
			bead.position = anchor - Vector3(0.0, length, 0.0)
			bead.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			container.add_child(bead)


func _build_jellyfish(sdf: CaveSDF, seed_val: int) -> void:
	"""Rare solitary translucent jellyfish drifting silently through the dark depths."""
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 1607

	var specs := [
		{"pos": sdf.to_world(Vector3(-13.5, -47.5, -51.5)), "col": Color(0.14, 0.88, 0.78), "sc": 1.15},
		{"pos": sdf.to_world(Vector3(-2.5, -46.8, -52.6)), "col": Color(0.38, 0.56, 0.96), "sc": 0.92},
		{"pos": sdf.to_world(Vector3(-27.2, -37.0, -47.0)), "col": Color(0.22, 0.78, 0.92), "sc": 0.85},
	]

	for i in range(specs.size()):
		var sp: Dictionary = specs[i]
		var col: Color = sp["col"]
		var sc: float = sp["sc"]
		var root := Node3D.new()
		root.name = "Jellyfish_%d" % i
		root.position = sp["pos"]
		add_child(root)

		var mat_bell := StandardMaterial3D.new()
		mat_bell.albedo_color = Color(col.r, col.g, col.b, 0.46)
		mat_bell.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat_bell.roughness = 0.05
		mat_bell.metallic = 0.42
		mat_bell.clearcoat_enabled = true
		mat_bell.clearcoat = 1.0
		mat_bell.rim_enabled = true
		mat_bell.rim = 1.0
		mat_bell.rim_tint = 0.9
		mat_bell.cull_mode = BaseMaterial3D.CULL_DISABLED

		var bell := MeshInstance3D.new()
		var bm := SphereMesh.new()
		bm.radius = 0.42 * sc
		bm.height = 0.56 * sc
		bm.is_hemisphere = true
		bm.radial_segments = 14
		bm.rings = 8
		bell.mesh = bm
		bell.material_override = mat_bell
		root.add_child(bell)

		for t in range(5):
			var ang := (float(t) / 5.0) * TAU
			var tent := MeshInstance3D.new()
			var tm := CylinderMesh.new()
			tm.top_radius = 0.014 * sc
			tm.bottom_radius = 0.004 * sc
			tm.height = rng.randf_range(0.95, 1.55) * sc
			tent.mesh = tm
			tent.material_override = mat_bell
			tent.position = Vector3(cos(ang) * 0.16 * sc, -tm.height * 0.5, sin(ang) * 0.16 * sc)
			root.add_child(tent)

		_jellyfish.append({
			"node": root,
			"bell": bell,
			"origin": sp["pos"],
			"phase": float(i) * 1.63,
			"speed": rng.randf_range(0.45, 0.72),
		})


func _process(delta: float) -> void:
	_time += delta

	for jf in _jellyfish:
		var ph: float = jf["phase"]
		var spd: float = jf["speed"]
		var pulse := sin(_time * spd * 2.2 + ph)
		var root: Node3D = jf["node"]
		var origin: Vector3 = jf["origin"]
		root.position = origin + Vector3(
			sin(_time * 0.22 + ph) * 0.85,
			sin(_time * spd + ph) * 1.15,
			cos(_time * 0.19 + ph) * 0.85
		)
		var bell: Node3D = jf["bell"]
		bell.scale = Vector3(1.0 + pulse * 0.14, 1.0 - pulse * 0.18, 1.0 + pulse * 0.14)

	for cf in _camp_flickers:
		var ph: float = cf["phase"]
		var base: float = cf["base"]
		var f := 0.88 + 0.12 * sin(_time * 7.3 + ph) * cos(_time * 11.1 + ph * 0.5)
		(cf["light"] as OmniLight3D).light_energy = base * f
