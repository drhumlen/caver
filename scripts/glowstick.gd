class_name Glowstick
extends RigidBody3D
## Throwable waterproof cave-diving torch / chemlight with per-tier size,
## luminosity, shimmer, buoyancy/sink rate, and local illumination.

var glow_color: Color = Color(0.14, 1.0, 0.80)
var base_energy: float = 8.0
var base_emit: float = 6.5
var shimmer_amp: float = 0.06
var water_gravity: float = 0.16
var water_damp: float = 2.6
var water_ang_damp: float = 2.2
var hover_drift: bool = false
var _light: OmniLight3D
var _body_mat: StandardMaterial3D
var _age: float = 0.0
var _phase: float = 0.0


static func create(
	pos: Vector3,
	impulse: Vector3,
	color: Color,
	stick_radius: float = 0.042,
	stick_length: float = 0.30,
	light_energy: float = 8.0,
	light_range: float = 20.0,
	emission_mult: float = 6.2,
	p_shimmer_amp: float = 0.06,
	p_water_gravity: float = 0.16,
	p_water_damp: float = 2.6,
	p_hover_drift: bool = false
) -> Glowstick:
	var gs := Glowstick.new()
	gs.glow_color = color
	gs.base_energy = light_energy
	gs.base_emit = emission_mult
	gs.shimmer_amp = p_shimmer_amp
	gs.water_gravity = p_water_gravity
	gs.water_damp = p_water_damp
	gs.water_ang_damp = 4.2 if p_hover_drift else 2.2
	gs.hover_drift = p_hover_drift
	gs.position = pos
	# Heavier feel for huge XL blue flares, feather-light tiny pink trail breadcrumbs
	gs.mass = clampf(0.14 + stick_length * 0.52, 0.16, 0.42)
	gs.gravity_scale = 1.0
	gs.linear_damp = 0.35
	gs.angular_damp = 0.55
	gs.continuous_cd = true
	# Layer 3 so player (layer 1) never snags or stops on glowsticks; still collides with rock (1) & other sticks (4)
	gs.collision_layer = 4
	gs.collision_mask = 1 | 4
	gs.add_to_group("glowsticks")
	gs._phase = randf_range(0.0, TAU)

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = stick_radius * 1.45
	cap.height = stick_length + stick_radius * 2.1
	col.shape = cap
	gs.add_child(col)

	var mesh := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = stick_radius
	cyl.bottom_radius = stick_radius
	cyl.height = stick_length
	cyl.radial_segments = 12
	mesh.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = emission_mult
	mat.roughness = 0.18
	mesh.material_override = mat
	gs._body_mat = mat
	gs.add_child(mesh)

	# Molded dark end-caps scaled to the torch diameter
	var cap_mat := StandardMaterial3D.new()
	cap_mat.albedo_color = Color(0.08, 0.09, 0.11)
	cap_mat.roughness = 0.48
	var cap_h := clampf(stick_radius * 1.05, 0.026, 0.062)
	var cap_off := stick_length * 0.5 + cap_h * 0.30
	for y_off in [-cap_off, cap_off]:
		var ec := MeshInstance3D.new()
		var ec_m := CylinderMesh.new()
		ec_m.top_radius = stick_radius * 1.12
		ec_m.bottom_radius = stick_radius * 1.12
		ec_m.height = cap_h
		ec_m.radial_segments = 10
		ec.mesh = ec_m
		ec.material_override = cap_mat
		ec.position = Vector3(0.0, y_off, 0.0)
		gs.add_child(ec)

	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = light_energy
	l.omni_range = light_range
	l.omni_attenuation = 1.06 if light_energy >= 18.0 else (1.12 if light_energy >= 11.0 else 1.25)
	l.shadow_enabled = false
	gs.add_child(l)
	gs._light = l

	gs.linear_velocity = impulse
	gs.angular_velocity = Vector3(randf_range(-4.0, 4.0), randf_range(-3.0, 3.0), randf_range(-4.0, 4.0))
	return gs


func _physics_process(delta: float) -> void:
	_age += delta
	# High-energy flares (like Blue XL) shimmer briskly with white-hot flashes
	var wave := sin(_age * 3.8 + _phase)
	if shimmer_amp > 0.10:
		wave = 0.6 * sin(_age * 9.5 + _phase) * cos(_age * 14.7 + _phase * 0.7) + 0.4 * sin(_age * 21.3 + _phase)
	var mul := 1.0 + shimmer_amp * wave
	if _light:
		_light.light_energy = base_energy * mul
	if _body_mat:
		_body_mat.emission_energy_multiplier = base_emit * mul

	# Per-tier buoyancy: pink/rose breadcrumbs hang nearly motionless in water!
	if global_position.y < CaveSDF.WATER_LEVEL:
		gravity_scale = water_gravity
		linear_damp = water_damp
		angular_damp = water_ang_damp
		if hover_drift:
			apply_central_force(Vector3(0.0, sin(_age * 1.4 + _phase) * 0.015, 0.0))
	else:
		gravity_scale = 0.95
		linear_damp = 0.45
		angular_damp = 0.65
