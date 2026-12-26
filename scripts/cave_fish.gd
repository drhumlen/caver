class_name CaveFish
extends Node3D
## Diverse underwater cave-fish ecosystems with organic sculpted bodies,
## undulating swim motion, and subtle shyness (mostly unbothered, gently drifting
## Deep-water habitats also host rare abyssal lanternfish that intermittently
## glow softly in the dark (dark most of the time, pulsing briefly in the abyss).

var player_pos: Vector3 = Vector3(0.0, 99.0, 0.0)

var _time: float = 0.0
var _fish: Array[Dictionary] = []
var _glow_fish: Array[Dictionary] = [] # Subset of deep-water lanternfish that pulse bioluminescently
var _sdf: CaveSDF


func build_all(sdf: CaveSDF, seed_val: int = 1337) -> void:
	_sdf = sdf
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 4409

	# 4 distinct sculpted organic fish species (zero BoxMesh, zero emission!)
	var mesh_tetra := PropMeshes.make_fish_mesh(0.24, 0.075, 0.032, 0.078, 0.055)
	var mesh_minnow := PropMeshes.make_fish_mesh(0.19, 0.058, 0.026, 0.052, 0.042)
	var mesh_darter := PropMeshes.make_fish_mesh(0.36, 0.115, 0.044, 0.110, 0.082)
	var mesh_glide := PropMeshes.make_fish_mesh(0.62, 0.165, 0.052, 0.185, 0.130)
	var mesh_lantern := PropMeshes.make_fish_mesh(0.42, 0.125, 0.040, 0.145, 0.095)

	var mat_tetra := _scale_mat(Color(0.76, 0.88, 0.98), 0.14, 0.82)    # Silver Cave Tetra
	var mat_minnow := _scale_mat(Color(0.92, 0.78, 0.62), 0.34, 0.18)   # Pale Amber Blindfish
	var mat_darter := _scale_mat(Color(0.24, 0.74, 0.68), 0.20, 0.64)   # Jade Reef Darter
	var mat_glide := _scale_mat(Color(0.26, 0.34, 0.56), 0.12, 0.78)    # Cobalt Glidefish

	# Populate distinct underwater habitats across the seed-transformed cave!
	var habitats := [
		# Cenote lagoon: lively shimmering school of silver tetras + a few jade darters
		{"c": Vector3(0.0, -2.8, -1.2), "r": 4.2, "yr": 1.6, "n": 11, "mesh": mesh_tetra, "mat": mat_tetra, "spd": 1.05, "shy": 3.4, "wag": 8.5},
		{"c": Vector3(2.8, -4.4, -2.2), "r": 3.8, "yr": 1.2, "n": 5, "mesh": mesh_darter, "mat": mat_darter, "spd": 0.78, "shy": 4.0, "wag": 6.2},
		# West Siphon: pale blind cave minnows drifting quietly near walls
		{"c": sdf.to_world(Vector3(-12.5, -6.5, -11.5)), "r": 3.0, "yr": 1.1, "n": 7, "mesh": mesh_minnow, "mat": mat_minnow, "spd": 0.68, "shy": 3.0, "wag": 7.0},
		# Sunken Column Hall: big serene school of silver tetras + blind minnows
		{"c": sdf.column_world + Vector3(0.0, 0.5, 0.0), "r": 5.2, "yr": 2.2, "n": 12, "mesh": mesh_tetra, "mat": mat_tetra, "spd": 0.96, "shy": 3.6, "wag": 8.0},
		{"c": sdf.column_world + Vector3(0.0, -2.2, 0.0), "r": 4.4, "yr": 1.4, "n": 6, "mesh": mesh_minnow, "mat": mat_minnow, "spd": 0.62, "shy": 2.8, "wag": 6.5},
		# Crystal Cathedral flooded basin: graceful jade darters
		{"c": sdf.crystal_world + Vector3(0.0, -6.2, 0.0), "r": 4.8, "yr": 1.8, "n": 8, "mesh": mesh_darter, "mat": mat_darter, "spd": 0.82, "shy": 3.8, "wag": 6.0},
		# Amber Vault: mixed warm blind minnows & jade darters
		{"c": sdf.vault_world + Vector3(0.0, -0.5, 0.0), "r": 4.2, "yr": 1.6, "n": 6, "mesh": mesh_minnow, "mat": mat_minnow, "spd": 0.66, "shy": 3.2, "wag": 6.8},
		{"c": sdf.vault_world + Vector3(0.0, 1.2, 0.0), "r": 3.6, "yr": 1.2, "n": 4, "mesh": mesh_darter, "mat": mat_darter, "spd": 0.74, "shy": 3.8, "wag": 5.8},
		# Deep Bio Grotto (-49m): rare silent Cobalt Glidefish & pulsing deep-water Lanternfish!
		{"c": sdf.bio_world + Vector3(0.0, 1.5, 0.0), "r": 6.2, "yr": 2.4, "n": 4, "mesh": mesh_glide, "mat": mat_glide, "spd": 0.56, "shy": 4.5, "wag": 4.2},
		{"c": sdf.bio_world + Vector3(0.0, -1.2, 0.0), "r": 6.8, "yr": 2.8, "n": 5, "mesh": mesh_lantern, "mat": mat_glide, "spd": 0.48, "shy": 4.8, "wag": 4.8, "glow": true},
	]
	# Also populate colossal deep flooded cathedrals with serene fish & rare glowing abyssal lanternfish!
	for vc in sdf.vast_caverns:
		habitats.append({"c": vc["center"], "r": vc["radii"].x * 0.52, "yr": 4.0, "n": 7, "mesh": mesh_glide, "mat": mat_glide, "spd": 0.52, "shy": 4.5, "wag": 4.0})
		habitats.append({"c": vc["center"] + Vector3(0.0, -2.5, 0.0), "r": vc["radii"].x * 0.45, "yr": 3.0, "n": 8, "mesh": mesh_darter, "mat": mat_darter, "spd": 0.72, "shy": 3.8, "wag": 5.8})
		habitats.append({"c": vc["center"] + Vector3(0.0, -3.2, 0.0), "r": vc["radii"].x * 0.58, "yr": 3.8, "n": 5, "mesh": mesh_lantern, "mat": mat_glide, "spd": 0.44, "shy": 5.0, "wag": 4.6, "glow": true})

	var glow_palette := [
		Color(0.10, 0.92, 0.96), # Electric Abyssal Cyan
		Color(0.32, 0.62, 1.00), # Ghostly Deep Blue
		Color(0.62, 0.36, 1.00), # Pale Phantom Violet
	]

	for h in habitats:
		var home: Vector3 = h["c"]
		var rad: float = h["r"]
		var yrad: float = h["yr"]
		# Skip habitat if center somehow isn't submerged open water
		if home.y > CaveSDF.WATER_LEVEL - 0.8 or sdf.evaluate(home) >= -0.4:
			continue
		for _i in range(h["n"]):
			var ang := rng.randf_range(0.0, TAU)
			var start_p := home + Vector3(cos(ang) * rad * rng.randf_range(0.2, 0.9), rng.randf_range(-yrad * 0.6, yrad * 0.6), sin(ang) * rad * rng.randf_range(0.2, 0.9))
			start_p.y = minf(start_p.y, CaveSDF.WATER_LEVEL - 0.45)
			if sdf.evaluate(start_p) >= -0.25:
				start_p = home

			var pivot := Node3D.new()
			pivot.position = start_p
			add_child(pivot)

			var mi := MeshInstance3D.new()
			mi.mesh = h["mesh"]
			if h.get("glow", false):
				var gcol: Color = glow_palette[rng.randi() % glow_palette.size()]
				var gmat := _scale_mat(Color(0.14, 0.19, 0.28), 0.18, 0.65)
				gmat.emission_enabled = true
				gmat.emission = gcol
				gmat.emission_energy_multiplier = 0.0
				mi.material_override = gmat
				_glow_fish.append({
					"mat": gmat,
					"col": gcol,
					"phase": rng.randf_range(0.0, TAU),
					"spd": rng.randf_range(0.45, 0.95),
					"peak": rng.randf_range(2.0, 3.2),
				})
			else:
				mi.material_override = h["mat"]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var sc := rng.randf_range(0.78, 1.24)
			mi.scale = Vector3(sc, sc, sc)
			pivot.add_child(mi)

			var dir := Vector3(-sin(ang), rng.randf_range(-0.1, 0.1), cos(ang)).normalized()
			_fish.append({
				"node": pivot,
				"body": mi,
				"pos": start_p,
				"vel": dir * float(h["spd"]),
				"home": home,
				"r": rad,
				"yr": yrad,
				"base_spd": float(h["spd"]) * rng.randf_range(0.84, 1.18),
				"shy_r": float(h["shy"]),
				"wag_spd": float(h["wag"]) * rng.randf_range(0.88, 1.14),
				"phase": rng.randf_range(0.0, TAU),
				"orbit_dir": 1.0 if rng.randf() < 0.5 else -1.0,
			})


func _scale_mat(col: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if metal > 0.5:
		m.clearcoat_enabled = true
		m.clearcoat = 0.65
		m.clearcoat_roughness = 0.14
	return m


func _process(delta: float) -> void:
	_time += delta
	var dt := minf(delta, 0.05)

	# Intermittent bioluminescence on deep-water lanternfish: dark ~75% of the time, flaring softly briefly!
	for gf in _glow_fish:
		var w := sin(_time * float(gf["spd"]) + float(gf["phase"]))
		var pulse := pow(maxf(w, 0.0), 6.0)
		(gf["mat"] as StandardMaterial3D).emission_energy_multiplier = pulse * float(gf["peak"])

	for f in _fish:
		var pos: Vector3 = f["pos"]
		var vel: Vector3 = f["vel"]
		var home: Vector3 = f["home"]
		var rad: float = f["r"]
		var yrad: float = f["yr"]
		var base_spd: float = f["base_spd"]
		var shy_r: float = f["shy_r"]
		var ph: float = f["phase"]

		# Gentle meandering cruise around home pocket (mostly calm and indifferent!)
		var to_home := home - pos
		var h_dist := Vector2(to_home.x, to_home.z).length()
		var tangent := Vector3(-to_home.z, 0.0, to_home.x).normalized() * float(f["orbit_dir"])
		if h_dist < 0.2:
			tangent = Vector3(cos(_time * 0.4 + ph), 0.0, sin(_time * 0.4 + ph))
		var desired_dir := tangent * 0.85
		if h_dist > rad * 0.72:
			desired_dir += Vector3(to_home.x, 0.0, to_home.z).normalized() * clampf((h_dist - rad * 0.6) / rad, 0.0, 1.4)
		desired_dir.y += clampf((home.y + sin(_time * 0.55 + ph) * yrad * 0.45 - pos.y) * 0.65, -0.45, 0.45)

		# Subtle shyness: only gently steer aside when diver swims quite close!
		var from_player := pos - player_pos
		var p_dist := from_player.length()
		var shy_boost := 0.0
		if p_dist < shy_r and p_dist > 0.05:
			var shy_t := (1.0 - p_dist / shy_r)
			shy_boost = shy_t * shy_t * 1.45 # Mild drift-away, never frantic panic!
			desired_dir += (from_player / p_dist) * (shy_t * 1.9)

		# Softly stay inside open water and below water surface
		if pos.y > CaveSDF.WATER_LEVEL - 0.5:
			desired_dir.y -= 1.2
		if _sdf != null and _sdf.evaluate(pos + vel.normalized() * 0.9) > -0.35:
			var wall_n := _sdf.outward_normal(pos)
			desired_dir += wall_n * 2.2

		var target_spd := base_spd * (1.0 + shy_boost)
		var target_vel := desired_dir.normalized() * target_spd if desired_dir.length_squared() > 0.001 else vel
		vel = vel.lerp(target_vel, clampf(dt * (2.6 + shy_boost * 2.0), 0.0, 1.0))
		pos += vel * dt
		pos.y = minf(pos.y, CaveSDF.WATER_LEVEL - 0.35)

		f["pos"] = pos
		f["vel"] = vel

		var node: Node3D = f["node"]
		node.position = pos
		if vel.length_squared() > 0.01:
			var look_tgt := pos + vel
			node.look_at(look_tgt, Vector3.UP)

		# Smooth sinusoidal tail-swish wag (speeds up gently when dodging diver!)
		var body: Node3D = f["body"]
		var wag := sin(_time * (float(f["wag_spd"]) * (1.0 + shy_boost * 0.85)) + ph)
		body.rotation.y = wag * (0.14 + shy_boost * 0.08)
		body.rotation.z = wag * 0.04
