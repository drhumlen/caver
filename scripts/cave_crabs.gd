class_name CaveCrabs
extends Node3D
## Occasional sculpted cave crabs scuttling calmly sideways on submerged floors
## and damp rock ledges. Matte stone-tinted shells, zero BoxMesh, zero self-glow!

var player_pos: Vector3 = Vector3(0.0, 99.0, 0.0)

var _time: float = 0.0
var _crabs: Array[Dictionary] = []
var _sdf: CaveSDF


func build_all(sdf: CaveSDF, seed_val: int = 1337) -> void:
	_sdf = sdf
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 7717

	var crab_mesh := PropMeshes.make_crab_mesh(0.24)
	var mats: Array[StandardMaterial3D] = []
	for col in [
		Color(0.46, 0.24, 0.16), # Rust rock-crab
		Color(0.38, 0.32, 0.24), # Sandy ochre crab
		Color(0.32, 0.28, 0.30), # Pale slate cave-crab
	]:
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.roughness = 0.72
		m.metallic = 0.08
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mats.append(m)

	var zones := [
		{"c": Vector3(0.0, -3.5, 0.0), "r": 8.5, "n": 4},
		{"c": sdf.to_world(Vector3(-12.0, -7.0, -11.5)), "r": 5.5, "n": 3},
		{"c": sdf.column_world, "r": 9.5, "n": 4},
		{"c": sdf.crystal_world + Vector3(0.0, -6.5, 0.0), "r": 7.5, "n": 3},
		{"c": sdf.vault_world, "r": 7.0, "n": 3},
		{"c": sdf.bio_world, "r": 9.0, "n": 3},
	]
	for vc in sdf.vast_caverns:
		zones.append({"c": vc["center"] - Vector3(0.0, vc["radii"].y * 0.25, 0.0), "r": vc["radii"].x * 0.65, "n": 4})

	for z in zones:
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
			if hn.y < 0.62:
				continue

			var pivot := Node3D.new()
			pivot.position = hp + hn * 0.035
			pivot.quaternion = Quaternion(Vector3.UP, hn) * Quaternion(Vector3.UP, rng.randf_range(0.0, TAU))
			add_child(pivot)

			var mi := MeshInstance3D.new()
			mi.mesh = crab_mesh
			mi.material_override = mats[rng.randi() % mats.size()]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var sc := rng.randf_range(0.75, 1.45)
			mi.scale = Vector3(sc, sc, sc)
			pivot.add_child(mi)

			_crabs.append({
				"node": pivot,
				"body": mi,
				"home": pivot.position,
				"pos": pivot.position,
				"phase": rng.randf_range(0.0, TAU),
				"move_dir": Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0)).normalized(),
				"wander_t": rng.randf_range(1.5, 4.5),
			})


func _process(delta: float) -> void:
	_time += delta
	var dt := minf(delta, 0.05)

	for cr in _crabs:
		var node: Node3D = cr["node"]
		var body: Node3D = cr["body"]
		var pos: Vector3 = cr["pos"]
		var home: Vector3 = cr["home"]
		var ph: float = cr["phase"]

		var away := pos - player_pos
		away.y = 0.0
		var p_dist := away.length()
		var scuttling := false
		var spd := 0.0
		var move_v := Vector3.ZERO

		if p_dist < 2.8 and p_dist > 0.05:
			# Shy crab briskly scuttles sideways away a short distance!
			scuttling = true
			spd = 1.25
			move_v = (away / p_dist)
		else:
			cr["wander_t"] = float(cr["wander_t"]) - dt
			if float(cr["wander_t"]) <= 0.0:
				cr["wander_t"] = randf_range(2.2, 5.5)
				var back := home - pos
				back.y = 0.0
				if back.length() > 2.2:
					cr["move_dir"] = back.normalized()
				else:
					cr["move_dir"] = Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)).normalized()
			if float(cr["wander_t"]) < 1.35:
				scuttling = true
				spd = 0.28
				move_v = cr["move_dir"]

		if scuttling and _sdf != null:
			var next_p := pos + move_v * spd * dt
			var hit := _sdf.ray_to_surface(next_p + Vector3.UP * 0.7, Vector3.DOWN, 1.9, 0.16)
			if hit["hit"] and hit["normal"].y > 0.58:
				pos = hit["pos"] + hit["normal"] * 0.035
				cr["pos"] = pos
				node.position = pos
				# Crabs walk sideways relative to shell heading!
				var side_yaw := atan2(move_v.x, move_v.z) + PI * 0.5
				node.rotation.y = lerp_angle(node.rotation.y, side_yaw, clampf(dt * 6.0, 0.0, 1.0))
			body.rotation.z = sin(_time * (18.0 if spd > 0.6 else 9.0) + ph) * 0.09
			body.position.y = absf(sin(_time * (18.0 if spd > 0.6 else 9.0) + ph)) * 0.015
		else:
			body.rotation.z = lerpf(body.rotation.z, 0.0, clampf(dt * 6.0, 0.0, 1.0))
			body.position.y = lerpf(body.position.y, 0.0, clampf(dt * 6.0, 0.0, 1.0))
