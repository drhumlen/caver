class_name Glowstick
extends RigidBody3D
## Throwable waterproof cave-diving chemlight with buoyancy drag and local illumination.

var glow_color: Color = Color(0.18, 1.0, 0.78)
var _light: OmniLight3D
var _age: float = 0.0
var _phase: float = 0.0


static func create(pos: Vector3, impulse: Vector3, color: Color) -> Glowstick:
	var gs := Glowstick.new()
	gs.glow_color = color
	gs.position = pos
	gs.mass = 0.25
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
	cap.radius = 0.065
	cap.height = 0.34
	col.shape = cap
	gs.add_child(col)

	var mesh := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.036
	cyl.bottom_radius = 0.036
	cyl.height = 0.28
	cyl.radial_segments = 10
	mesh.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 6.2
	mat.roughness = 0.2
	mesh.material_override = mat
	gs.add_child(mesh)

	# Plastic end-caps
	var cap_mat := StandardMaterial3D.new()
	cap_mat.albedo_color = Color(0.09, 0.1, 0.12)
	cap_mat.roughness = 0.5
	for y_off in [-0.145, 0.145]:
		var ec := MeshInstance3D.new()
		var ec_m := CylinderMesh.new()
		ec_m.top_radius = 0.04
		ec_m.bottom_radius = 0.04
		ec_m.height = 0.04
		ec_m.radial_segments = 8
		ec.mesh = ec_m
		ec.material_override = cap_mat
		ec.position = Vector3(0.0, y_off, 0.0)
		gs.add_child(ec)

	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = 6.2
	l.omni_range = 17.5
	l.omni_attenuation = 1.15
	l.shadow_enabled = false
	gs.add_child(l)
	gs._light = l

	gs.linear_velocity = impulse
	gs.angular_velocity = Vector3(randf_range(-4.0, 4.0), randf_range(-3.0, 3.0), randf_range(-4.0, 4.0))
	return gs


func _physics_process(delta: float) -> void:
	_age += delta
	if _light:
		_light.light_energy = 6.0 + 0.42 * sin(_age * 3.8 + _phase)
	# Underwater viscous drag & gentle sinking buoyancy; crisp tumble & settle in dry cave
	if global_position.y < CaveSDF.WATER_LEVEL:
		gravity_scale = 0.16
		linear_damp = 2.6
		angular_damp = 2.2
	else:
		gravity_scale = 0.95
		linear_damp = 0.45
		angular_damp = 0.65
