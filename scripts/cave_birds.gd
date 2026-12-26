class_name CaveBirds
extends Node3D
## Sculpted cave swiftlets/birds gliding, banking, and gently flapping high inside
## the outside clearing and spacious dry caverns. Matte plumage, zero self-emission!

var _time: float = 0.0
var _birds: Array[Dictionary] = []


func build_all(sdf: CaveSDF, seed_val: int = 1337) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val + 8821

	var body_mesh := PropMeshes.make_bird_body_mesh(0.26)
	var wing_mesh := PropMeshes.make_bird_wing_mesh(0.30)

	var mat_bird := StandardMaterial3D.new()
	mat_bird.albedo_color = Color(0.14, 0.13, 0.15)
	mat_bird.roughness = 0.82
	mat_bird.metallic = 0.05
	mat_bird.cull_mode = BaseMaterial3D.CULL_DISABLED

	var roosts: Array[Dictionary] = [
		{"c": Vector3(0.0, 16.5, 29.5), "r": 7.5, "n": rng.randi_range(3, 5)},
	]
	for dc in sdf.dry_caverns:
		if dc.get("has_birds", false):
			var dr: Vector3 = dc["radii"]
			roosts.append({
				"c": dc["center"] + Vector3(0.0, dr.y * 0.28, 0.0),
				"r": maxf(minf(dr.x, dr.z) * 0.56, 3.2),
				"n": rng.randi_range(3, 6),
			})

	for roost in roosts:
		var c: Vector3 = roost["c"]
		var rad: float = roost["r"]
		for _i in range(roost["n"]):
			if sdf.evaluate(c) >= -0.35:
				continue
			var pivot := Node3D.new()
			add_child(pivot)

			var body := MeshInstance3D.new()
			body.mesh = body_mesh
			body.material_override = mat_bird
			body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pivot.add_child(body)

			var wing_l := MeshInstance3D.new()
			wing_l.mesh = wing_mesh
			wing_l.material_override = mat_bird
			wing_l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pivot.add_child(wing_l)

			var wing_r := MeshInstance3D.new()
			wing_r.mesh = wing_mesh
			wing_r.material_override = mat_bird
			wing_r.scale.x = -1.0
			wing_r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pivot.add_child(wing_r)

			var sc := rng.randf_range(0.78, 1.24)
			pivot.scale = Vector3(sc, sc, sc)

			_birds.append({
				"node": pivot,
				"wing_l": wing_l,
				"wing_r": wing_r,
				"center": c + Vector3(0.0, rng.randf_range(-1.2, 1.6), 0.0),
				"r": rad * rng.randf_range(0.55, 1.05),
				"angle": rng.randf_range(0.0, TAU),
				"spd": rng.randf_range(0.45, 0.85) * (1.0 if rng.randf() < 0.5 else -1.0),
				"phase": rng.randf_range(0.0, TAU),
				"flap_spd": rng.randf_range(6.0, 9.5),
			})


func _process(delta: float) -> void:
	_time += delta
	for b in _birds:
		b["angle"] = float(b["angle"]) + float(b["spd"]) * delta
		var a: float = b["angle"]
		var c: Vector3 = b["center"]
		var r: float = b["r"]
		var ph: float = b["phase"]
		var pos := c + Vector3(cos(a) * r, sin(a * 2.0 + ph) * 0.9, sin(a) * r * 0.82)
		var dir_sign := 1.0 if float(b["spd"]) > 0.0 else -1.0
		var next_a := a + 0.08 * dir_sign
		var next_pos := c + Vector3(cos(next_a) * r, sin(next_a * 2.0 + ph) * 0.9, sin(next_a) * r * 0.82)

		var node: Node3D = b["node"]
		node.look_at_from_position(pos, next_pos, Vector3.UP)
		node.rotation.z += clampf(-dir_sign * 0.32, -0.45, 0.45)

		# Alternating quick flaps and calm serene glides!
		var glide := 0.25 + 0.75 * maxf(sin(_time * 1.4 + ph), 0.0)
		var flap := sin(_time * float(b["flap_spd"]) + ph) * 0.62 * glide
		(b["wing_l"] as Node3D).rotation.z = flap
		(b["wing_r"] as Node3D).rotation.z = -flap
