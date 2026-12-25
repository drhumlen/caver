class_name CaveLandmarks
extends Node3D
## Eerie, serene, storytelling landmarks & living ambient creatures for Cenote Obscura:
## - Drifting translucent glowing jellyfish in deep caverns
## - Shimmering schools of tiny cave fish darting through headlamp beams
## - Waitomo-style hanging glowworm silk strands on dark ceilings
## - Colossal ancient fossilized ribcage emerging from the Sunken Column Hall silt
## - Sunken stone archway with faint glowing carved runes
## - Deep Abyssal Obelisk pulsing softly in the Bioluminescent Grotto
## - Forgotten dry-cave camp lantern, crates & spare O2 tanks in Echoing Arch & Breathing Dome
## - Lost explorer's silent camera rig & blinking amber strobe in the West Siphon

var _time: float = 0.0
var _jellyfish: Array[Dictionary] = []
var _fish_schools: Array[Dictionary] = []
var _strobes: Array[Dictionary] = []
var _camp_flickers: Array[Dictionary] = []
var _obelisk_mat: StandardMaterial3D


func build_all(sdf: CaveSDF, seed_val: int = 1337) -> void:
	_build_ancient_archway(sdf)
	_build_fossil_ribcage(sdf)
	_build_abyssal_obelisk(sdf)
	_build_abandoned_camp(sdf)
	_build_lost_strobe_rig(sdf)
	_build_glowworms(sdf, seed_val)
	_build_jellyfish(seed_val)
	_build_cave_fish(seed_val)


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


func _build_ancient_archway(sdf: CaveSDF) -> void:
	"""Submerged ancient carved stone gateway framing the entry to Sunken Column Hall."""
	var base_pos := Vector3(-23.2, -13.2, -31.8)
	var hit := sdf.ray_to_surface(base_pos, Vector3.DOWN, 12.0, 0.25)
	var floor_y: float = hit["pos"].y if hit["hit"] else -18.5
	var root := Node3D.new()
	root.name = "SunkenArchway"
	root.position = Vector3(base_pos.x, floor_y - 0.3, base_pos.z)
	root.rotation_degrees = Vector3(0.0, 42.0, 0.0)
	add_child(root)

	var mat_stone := _mat(Color(0.24, 0.27, 0.29), 0.88, 0.0)
	var mat_rune := _mat(Color(0.18, 0.92, 1.0), 0.2, 0.0, Color(0.16, 0.90, 1.0), 2.1)

	for sx in [-2.6, 2.6]:
		var pillar := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.95, 5.8, 0.95)
		pillar.mesh = pm
		pillar.material_override = mat_stone
		pillar.position = Vector3(sx, 2.9, 0.0)
		root.add_child(pillar)

		var plinth := MeshInstance3D.new()
		var plm := BoxMesh.new()
		plm.size = Vector3(1.38, 0.65, 1.38)
		plinth.mesh = plm
		plinth.material_override = mat_stone
		plinth.position = Vector3(sx, 0.32, 0.0)
		root.add_child(plinth)

		# Faint vertical carved rune strip
		var rune := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(0.08, 2.8, 0.08)
		rune.mesh = rm
		rune.material_override = mat_rune
		rune.position = Vector3(sx, 2.8, 0.48)
		root.add_child(rune)

	# Heavy cracked lintel spanning overhead
	var lintel := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(6.8, 0.95, 1.25)
	lintel.mesh = lm
	lintel.material_override = mat_stone
	lintel.position = Vector3(0.0, 5.95, 0.0)
	lintel.rotation_degrees = Vector3(0.0, 0.0, 1.8)
	root.add_child(lintel)

	var keystone_rune := MeshInstance3D.new()
	var km := TorusMesh.new()
	km.inner_radius = 0.24
	km.outer_radius = 0.32
	keystone_rune.mesh = km
	keystone_rune.material_override = mat_rune
	keystone_rune.position = Vector3(0.0, 5.95, 0.62)
	keystone_rune.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	root.add_child(keystone_rune)

	var l := OmniLight3D.new()
	l.light_color = Color(0.18, 0.88, 1.0)
	l.light_energy = 1.25
	l.omni_range = 9.0
	l.position = Vector3(0.0, 5.2, 0.8)
	root.add_child(l)


func _build_fossil_ribcage(sdf: CaveSDF) -> void:
	"""Colossal pale fossilized ribs arching silently out of the deep cave silt."""
	var center := Vector3(-28.8, -14.5, -37.2)
	var hit := sdf.ray_to_surface(center, Vector3.DOWN, 12.0, 0.25)
	var floor_y: float = hit["pos"].y if hit["hit"] else -19.8

	var root := Node3D.new()
	root.name = "AncientRibcage"
	root.position = Vector3(center.x, floor_y - 0.55, center.z)
	root.rotation_degrees = Vector3(0.0, -28.0, 0.0)
	add_child(root)

	var mat_bone := _mat(Color(0.68, 0.66, 0.58), 0.78, 0.0)

	# Spine ridge partly buried in silt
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

		# Pair of huge curved ribs arching up and inward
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


func _build_abyssal_obelisk(sdf: CaveSDF) -> void:
	"""Monolithic submerged obelisk pulsing softly inside the Bioluminescent Grotto."""
	var target := Vector3(-11.2, -29.0, -52.4)
	var hit := sdf.ray_to_surface(target, Vector3.DOWN, 14.0, 0.25)
	var fy: float = hit["pos"].y if hit["hit"] else -35.2
	var root := Node3D.new()
	root.name = "AbyssalObelisk"
	root.position = Vector3(target.x, fy - 0.3, target.z)
	add_child(root)

	var mat_obs := _mat(Color(0.05, 0.07, 0.10), 0.22, 0.35)
	_obelisk_mat = _mat(Color(0.14, 0.96, 0.92), 0.15, 0.0, Color(0.10, 0.94, 0.92), 2.8)

	var shaft := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.22
	sm.bottom_radius = 0.85
	sm.height = 7.4
	sm.radial_segments = 4
	shaft.mesh = sm
	shaft.material_override = mat_obs
	shaft.position = Vector3(0.0, 3.7, 0.0)
	shaft.rotation_degrees = Vector3(0.0, 45.0, 0.0)
	root.add_child(shaft)

	for h in [1.4, 2.8, 4.2, 5.6]:
		var band := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		var r := lerpf(0.82, 0.25, h / 7.4) + 0.02
		bm.top_radius = r
		bm.bottom_radius = r + 0.02
		bm.height = 0.11
		bm.radial_segments = 4
		band.mesh = bm
		band.material_override = _obelisk_mat
		band.position = Vector3(0.0, h, 0.0)
		band.rotation_degrees = Vector3(0.0, 45.0, 0.0)
		root.add_child(band)

	var l := OmniLight3D.new()
	l.light_color = Color(0.12, 0.96, 0.90)
	l.light_energy = 2.0
	l.omni_range = 13.0
	l.position = Vector3(0.0, 4.4, 0.0)
	root.add_child(l)


func _build_abandoned_camp(sdf: CaveSDF) -> void:
	"""Forgotten explorer gear & flickering lantern in the Echoing Arch dry gallery."""
	var spots := [
		Vector3(23.2, 5.5, -4.6),   # Echoing Arch dry upper gallery
		Vector3(23.4, 3.6, -31.8),  # Crystal Cathedral central dry island!
	]
	var mat_crate := _mat(Color(0.28, 0.20, 0.13), 0.9)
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

		# Weathered wooden expedition crate
		var crate := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(0.75, 0.52, 0.58)
		crate.mesh = cm
		crate.material_override = mat_crate
		crate.position = Vector3(-0.55, 0.26, -0.3)
		crate.rotation_degrees = Vector3(0.0, 22.0, 0.0)
		camp.add_child(crate)

		# Leaning rusted spare O2 tank
		var tank := MeshInstance3D.new()
		var tm := CapsuleMesh.new()
		tm.radius = 0.11
		tm.height = 0.58
		tank.mesh = tm
		tank.material_override = mat_tank
		tank.position = Vector3(0.45, 0.28, -0.15)
		tank.rotation_degrees = Vector3(18.0, 0.0, -24.0)
		camp.add_child(tank)

		# Flickering expedition lantern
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
		bm.radius = 0.075
		bm.height = 0.15
		bulb.mesh = bm
		bulb.material_override = mat_lantern
		bulb.position = Vector3(0.0, 0.22, 0.15)
		camp.add_child(bulb)

		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.62, 0.22)
		l.light_energy = 1.9
		l.omni_range = 10.5
		l.omni_attenuation = 1.45
		l.position = Vector3(0.0, 0.52, 0.15)
		camp.add_child(l)
		_camp_flickers.append({"light": l, "base": 1.9, "phase": float(i) * 3.1})


func _build_lost_strobe_rig(sdf: CaveSDF) -> void:
	"""Eerie silent diver beacon/camera rig left behind in the dark West Siphon."""
	var spot := Vector3(-16.2, -8.5, -14.8)
	var hit := sdf.ray_to_surface(spot, Vector3.DOWN, 10.0, 0.2)
	var p: Vector3 = hit["pos"] if hit["hit"] else spot
	var rig := Node3D.new()
	rig.name = "LostDiveRig"
	rig.position = p
	add_child(rig)

	var mat_dark := _mat(Color(0.16, 0.18, 0.20), 0.45, 0.8)
	var mat_led := _mat(Color(1.0, 0.24, 0.18), 0.1, 0.0, Color(1.0, 0.18, 0.12), 6.0)

	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.38, 0.22, 0.26)
	body.mesh = bm
	body.material_override = mat_dark
	body.position = Vector3(0.0, 0.24, 0.0)
	body.rotation_degrees = Vector3(-12.0, 38.0, 14.0)
	rig.add_child(body)

	var led := MeshInstance3D.new()
	var lm := SphereMesh.new()
	lm.radius = 0.045
	lm.height = 0.09
	led.mesh = lm
	led.material_override = mat_led
	led.position = Vector3(0.08, 0.36, -0.06)
	rig.add_child(led)

	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.22, 0.16)
	l.light_energy = 1.6
	l.omni_range = 7.5
	l.position = Vector3(0.08, 0.45, -0.06)
	rig.add_child(l)
	_strobes.append({"light": l, "mat": mat_led, "phase": 0.4})


func _build_glowworms(sdf: CaveSDF, seed_val: int) -> void:
	"""Waitomo-style tiny shimmering blue-cyan glowworms hanging from dark cave ceilings."""
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 1401

	var mat_thread := _mat(Color(0.35, 0.85, 1.0), 0.2, 0.0, Color(0.18, 0.72, 0.96), 0.65)
	var mat_bead := _mat(Color(0.42, 0.98, 1.0), 0.1, 0.0, Color(0.32, 0.95, 1.0), 5.2)

	var bead_mesh := SphereMesh.new()
	bead_mesh.radius = 0.036
	bead_mesh.height = 0.072
	var thread_mesh := CylinderMesh.new()
	thread_mesh.top_radius = 0.005
	thread_mesh.bottom_radius = 0.005

	var zones := [
		{"c": Vector3(23.0, 6.2, -5.0), "r": 7.5, "n": 24},
		{"c": Vector3(-8.0, 3.0, -22.0), "r": 5.2, "n": 28},
		{"c": Vector3(24.0, 6.0, -32.0), "r": 10.0, "n": 40},
		{"c": Vector3(0.0, 5.0, 10.0), "r": 6.5, "n": 18},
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


func _build_jellyfish(seed_val: int) -> void:
	"""Hauntingly serene drifting bioluminescent jellyfish pulsing silently through the dark."""
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 1607

	var specs := [
		{"pos": Vector3(-27.5, -10.5, -33.5), "col": Color(0.28, 0.92, 1.0), "sc": 1.0},
		{"pos": Vector3(-30.0, -14.0, -37.0), "col": Color(0.68, 0.48, 1.0), "sc": 0.78},
		{"pos": Vector3(-13.5, -28.0, -51.5), "col": Color(0.18, 1.0, 0.86), "sc": 1.25},
		{"pos": Vector3(-4.0, -27.2, -52.8), "col": Color(0.45, 0.62, 1.0), "sc": 0.95},
		{"pos": Vector3(6.5, -28.5, -49.5), "col": Color(0.95, 0.48, 0.82), "sc": 0.88},
		{"pos": Vector3(21.5, -5.2, -31.0), "col": Color(0.82, 0.46, 1.0), "sc": 0.82},
		{"pos": Vector3(36.0, -13.2, -11.5), "col": Color(1.0, 0.72, 0.32), "sc": 0.90},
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
		mat_bell.emission_enabled = true
		mat_bell.emission = col
		mat_bell.emission_energy_multiplier = 2.4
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

		# Delicate trailing tentacles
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

		var l := OmniLight3D.new()
		l.light_color = col
		l.light_energy = 1.15
		l.omni_range = 7.5
		l.shadow_enabled = false
		root.add_child(l)

		_jellyfish.append({
			"node": root,
			"bell": bell,
			"light": l,
			"origin": sp["pos"],
			"phase": float(i) * 1.63,
			"speed": rng.randf_range(0.45, 0.72),
		})


func _build_cave_fish(seed_val: int) -> void:
	"""Tiny shimmering silver-cyan cave fish orbiting serenely through the water."""
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 1901

	var mat_fish := _mat(Color(0.62, 0.88, 0.96), 0.2, 0.6, Color(0.24, 0.78, 0.92), 1.0)
	var fish_mesh := BoxMesh.new()
	fish_mesh.size = Vector3(0.055, 0.095, 0.28)

	var school_defs := [
		{"center": Vector3(0.0, -2.5, -1.5), "r": 3.4, "n": 14, "spd": 0.42},
		{"center": Vector3(-16.0, -8.5, -15.5), "r": 2.1, "n": 10, "spd": 0.55},
		{"center": Vector3(-28.0, -12.5, -34.5), "r": 4.2, "n": 16, "spd": 0.36},
		{"center": Vector3(24.0, -5.0, -32.0), "r": 3.2, "n": 12, "spd": 0.40},
	]
	for si in range(school_defs.size()):
		var sd: Dictionary = school_defs[si]
		var fish_list: Array[Dictionary] = []
		for fi in range(sd["n"]):
			var mi := MeshInstance3D.new()
			mi.mesh = fish_mesh
			mi.material_override = mat_fish
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			fish_list.append({
				"node": mi,
				"angle": rng.randf_range(0.0, TAU),
				"r_mul": rng.randf_range(0.65, 1.28),
				"y_off": rng.randf_range(-0.9, 0.9),
				"bob_p": rng.randf_range(0.0, TAU),
			})
		_fish_schools.append({
			"center": sd["center"],
			"r": sd["r"],
			"spd": sd["spd"],
			"fish": fish_list,
		})


func _process(delta: float) -> void:
	_time += delta

	# Pulse drifting jellyfish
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
		(jf["light"] as OmniLight3D).light_energy = 1.05 + pulse * 0.35

	# Orbit serene cave fish schools
	for sc in _fish_schools:
		var c: Vector3 = sc["center"]
		var r: float = sc["r"]
		var spd: float = sc["spd"]
		for f in sc["fish"]:
			f["angle"] += delta * spd
			var a: float = f["angle"]
			var rad: float = r * f["r_mul"]
			var node: Node3D = f["node"]
			var next_pos := c + Vector3(cos(a) * rad, f["y_off"] + sin(_time * 1.4 + f["bob_p"]) * 0.18, sin(a) * rad)
			node.look_at_from_position(next_pos, c + Vector3(cos(a + 0.2) * rad, next_pos.y - c.y, sin(a + 0.2) * rad), Vector3.UP)

	# Blink lost dive rig red warning LED silently in the gloom
	for st in _strobes:
		var ph: float = st["phase"]
		var blink := pow(maxf(sin(_time * 2.3 + ph), 0.0), 10.0)
		(st["light"] as OmniLight3D).light_energy = 0.25 + blink * 2.8
		(st["mat"] as StandardMaterial3D).emission_energy_multiplier = 0.6 + blink * 7.5

	# Subtle warm lantern flicker at abandoned dry-cave camps
	for cf in _camp_flickers:
		var ph: float = cf["phase"]
		var base: float = cf["base"]
		var f := 0.88 + 0.12 * sin(_time * 7.3 + ph) * cos(_time * 11.1 + ph * 0.5)
		(cf["light"] as OmniLight3D).light_energy = base * f

	# Slow serene pulse on Abyssal Obelisk bands
	if _obelisk_mat:
		_obelisk_mat.emission_energy_multiplier = 2.2 + 1.1 * sin(_time * 0.9)
