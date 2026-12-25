class_name DiverModel
extends Node3D
## Procedural 3rd-person scuba diver / caver character with:
## - Dark wetsuit with cyan reflective seams & chest harness
## - Scuba tank with diegetic glowing O2 level strip on the back!
## - Diving helmet/mask + visible forehead headlamp casting real light + volumetric cone
## - Articulated arms, legs, and curved swim flippers with smooth walk/swim animations

var head_pivot: Node3D
var lamp_anchor: Node3D
var headlamp: SpotLight3D
var beam_cone: MeshInstance3D
var fill_light: OmniLight3D
var bubble_anchor: Node3D

var _body_pivot: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _o2_bar_mesh: MeshInstance3D
var _o2_bar_mat: StandardMaterial3D
var _lamp_lens_mat: StandardMaterial3D
var _visor_mat: StandardMaterial3D
var _swim_time: float = 0.0
var _cur_swim_blend: float = 0.0
var _cur_pitch: float = -0.2
var _cur_bank: float = 0.0


func _ready() -> void:
	_build_character()


func _mat(col: Color, rough: float = 0.65, metal: float = 0.0, emit: Color = Color.BLACK, emit_mul: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if emit_mul > 0.0:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = emit_mul
	return m


func _build_character() -> void:
	# Core materials for a charming, readable silhouette against dark cave rock
	var mat_suit := _mat(Color(0.08, 0.11, 0.15), 0.72, 0.05)
	var mat_suit_trim := _mat(Color(0.14, 0.62, 0.70), 0.42, 0.15, Color(0.08, 0.45, 0.52), 0.45)
	var mat_tank := _mat(Color(0.92, 0.66, 0.14), 0.34, 0.45)
	var mat_metal := _mat(Color(0.28, 0.32, 0.37), 0.32, 0.85)
	var mat_flipper := _mat(Color(0.06, 0.16, 0.22), 0.55, 0.05)
	var mat_flipper_tip := _mat(Color(0.16, 0.88, 0.82), 0.38, 0.05, Color(0.08, 0.65, 0.62), 0.55)
	_visor_mat = _mat(Color(0.16, 0.58, 0.74), 0.08, 0.4, Color(0.12, 0.52, 0.68), 0.55)
	_lamp_lens_mat = _mat(Color(0.96, 0.99, 1.0), 0.05, 0.0, Color(0.92, 0.97, 1.0), 6.5)

	_o2_bar_mat = _mat(Color(0.24, 1.0, 0.84), 0.2, 0.0, Color(0.24, 1.0, 0.84), 2.8)

	_body_pivot = Node3D.new()
	_body_pivot.name = "BodyPivot"
	add_child(_body_pivot)

	# === TORSO (slightly stylized, compact charming diver proportions) ===
	var torso := MeshInstance3D.new()
	var t_mesh := CapsuleMesh.new()
	t_mesh.radius = 0.21
	t_mesh.height = 0.64
	t_mesh.radial_segments = 14
	t_mesh.rings = 6
	torso.mesh = t_mesh
	torso.material_override = mat_suit
	torso.position = Vector3(0.0, 0.05, 0.0)
	torso.scale = Vector3(1.06, 1.0, 0.76)
	_body_pivot.add_child(torso)

	# Chest harness reflective teal stripe
	var strap := MeshInstance3D.new()
	var st_m := TorusMesh.new()
	st_m.inner_radius = 0.165
	st_m.outer_radius = 0.205
	strap.mesh = st_m
	strap.material_override = mat_suit_trim
	strap.position = Vector3(0.0, 0.08, 0.0)
	strap.scale = Vector3(1.05, 1.0, 0.85)
	_body_pivot.add_child(strap)

	# Weight belt
	var belt := MeshInstance3D.new()
	var bl_m := CylinderMesh.new()
	bl_m.top_radius = 0.195
	bl_m.bottom_radius = 0.205
	bl_m.height = 0.08
	bl_m.radial_segments = 12
	belt.mesh = bl_m
	belt.material_override = mat_metal
	belt.position = Vector3(0.0, -0.14, 0.0)
	belt.scale = Vector3(1.05, 1.0, 0.78)
	_body_pivot.add_child(belt)

	# === SCUBA TANK (on diver's back, +Z is back since forward is -Z) ===
	var tank := MeshInstance3D.new()
	var tk_m := CapsuleMesh.new()
	tk_m.radius = 0.105
	tk_m.height = 0.50
	tk_m.radial_segments = 12
	tank.mesh = tk_m
	tank.material_override = mat_tank
	tank.position = Vector3(0.0, 0.11, 0.22)
	_body_pivot.add_child(tank)

	# Tank valve manifold
	var valve := MeshInstance3D.new()
	var v_m := CylinderMesh.new()
	v_m.top_radius = 0.045
	v_m.bottom_radius = 0.055
	v_m.height = 0.10
	valve.mesh = v_m
	valve.material_override = mat_metal
	valve.position = Vector3(0.0, 0.36, 0.22)
	_body_pivot.add_child(valve)

	# Diegetic O2 level indicator strip on back of tank (super readable in 3rd person!)
	var o2_backing := MeshInstance3D.new()
	var ob_m := BoxMesh.new()
	ob_m.size = Vector3(0.06, 0.26, 0.025)
	o2_backing.mesh = ob_m
	o2_backing.material_override = mat_metal
	o2_backing.position = Vector3(0.0, 0.10, 0.325)
	_body_pivot.add_child(o2_backing)

	_o2_bar_mesh = MeshInstance3D.new()
	var om_m := BoxMesh.new()
	om_m.size = Vector3(0.036, 0.22, 0.022)
	_o2_bar_mesh.mesh = om_m
	_o2_bar_mesh.material_override = _o2_bar_mat
	_o2_bar_mesh.position = Vector3(0.0, 0.10, 0.335)
	_body_pivot.add_child(_o2_bar_mesh)

	# === HEAD & DIVING HELMET ===
	head_pivot = Node3D.new()
	head_pivot.name = "HeadPivot"
	head_pivot.position = Vector3(0.0, 0.44, -0.02)
	_body_pivot.add_child(head_pivot)

	var head := MeshInstance3D.new()
	var h_m := SphereMesh.new()
	h_m.radius = 0.195
	h_m.height = 0.37
	h_m.radial_segments = 16
	h_m.rings = 10
	head.mesh = h_m
	head.material_override = mat_suit
	head_pivot.add_child(head)

	# Cute wide dive mask / glass visor facing -Z
	var mask_frame := MeshInstance3D.new()
	var mf_m := BoxMesh.new()
	mf_m.size = Vector3(0.28, 0.15, 0.11)
	mask_frame.mesh = mf_m
	mask_frame.material_override = mat_metal
	mask_frame.position = Vector3(0.0, 0.01, -0.155)
	head_pivot.add_child(mask_frame)

	var visor := MeshInstance3D.new()
	var vs_m := BoxMesh.new()
	vs_m.size = Vector3(0.23, 0.105, 0.05)
	visor.mesh = vs_m
	visor.material_override = _visor_mat
	visor.position = Vector3(0.0, 0.01, -0.20)
	head_pivot.add_child(visor)

	# Regulator mouthpiece + bubble anchor
	var reg := MeshInstance3D.new()
	var rg_m := CylinderMesh.new()
	rg_m.top_radius = 0.04
	rg_m.bottom_radius = 0.045
	rg_m.height = 0.08
	reg.mesh = rg_m
	reg.material_override = mat_metal
	reg.position = Vector3(0.0, -0.10, -0.17)
	reg.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	head_pivot.add_child(reg)

	bubble_anchor = Node3D.new()
	bubble_anchor.position = Vector3(0.0, -0.09, -0.24)
	head_pivot.add_child(bubble_anchor)

	# === FOREHEAD FLASHLIGHT HOUSING + REAL LIGHT + VOLUMETRIC CONE ===
	lamp_anchor = Node3D.new()
	lamp_anchor.name = "HeadlampAnchor"
	lamp_anchor.position = Vector3(0.0, 0.195, -0.12)
	head_pivot.add_child(lamp_anchor)

	var lamp_strap := MeshInstance3D.new()
	var ls_m := TorusMesh.new()
	ls_m.inner_radius = 0.175
	ls_m.outer_radius = 0.198
	lamp_strap.mesh = ls_m
	lamp_strap.material_override = mat_suit_trim
	lamp_strap.position = Vector3(0.0, -0.035, 0.10)
	lamp_strap.scale = Vector3(1.0, 0.85, 1.0)
	lamp_anchor.add_child(lamp_strap)

	var lamp_body := MeshInstance3D.new()
	var lb_m := CylinderMesh.new()
	lb_m.top_radius = 0.058
	lb_m.bottom_radius = 0.048
	lb_m.height = 0.13
	lb_m.radial_segments = 12
	lamp_body.mesh = lb_m
	lamp_body.material_override = mat_metal
	lamp_body.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	lamp_anchor.add_child(lamp_body)

	var lamp_lens := MeshInstance3D.new()
	var ll_m := CylinderMesh.new()
	ll_m.top_radius = 0.048
	ll_m.bottom_radius = 0.048
	ll_m.height = 0.018
	ll_m.radial_segments = 12
	lamp_lens.mesh = ll_m
	lamp_lens.material_override = _lamp_lens_mat
	lamp_lens.position = Vector3(0.0, 0.0, -0.068)
	lamp_lens.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	lamp_anchor.add_child(lamp_lens)

	# Powerful dynamic headlamp shining straight out of the diver's forehead!
	headlamp = SpotLight3D.new()
	headlamp.light_color = Color(0.96, 0.99, 1.0)
	headlamp.light_energy = 24.0
	headlamp.spot_range = 58.0
	headlamp.spot_angle = 34.0
	headlamp.spot_angle_attenuation = 1.08
	headlamp.spot_attenuation = 0.92
	headlamp.shadow_enabled = true
	headlamp.position = Vector3(0.0, 0.0, -0.11)
	lamp_anchor.add_child(headlamp)

	# Tight personal fill so darkness presses in closely around the diver
	fill_light = OmniLight3D.new()
	fill_light.light_color = Color(0.42, 0.74, 0.94)
	fill_light.light_energy = 0.55
	fill_light.omni_range = 4.6
	fill_light.omni_attenuation = 1.85
	fill_light.shadow_enabled = false
	fill_light.position = Vector3(0.0, 0.12, -0.35)
	lamp_anchor.add_child(fill_light)

	# Visible soft volumetric beam cone projecting forward from headlamp lens
	var cone_mat := ShaderMaterial.new()
	cone_mat.shader = load("res://shaders/beam_cone.gdshader") as Shader
	cone_mat.set_shader_parameter("cone_color", Vector3(0.76, 0.94, 1.0))
	cone_mat.set_shader_parameter("intensity", 0.20)

	var cone_mesh := CylinderMesh.new()
	cone_mesh.top_radius = 0.075
	cone_mesh.bottom_radius = 3.9
	cone_mesh.height = 16.5
	cone_mesh.radial_segments = 20
	cone_mesh.cap_top = false
	cone_mesh.cap_bottom = false
	beam_cone = MeshInstance3D.new()
	beam_cone.mesh = cone_mesh
	beam_cone.material_override = cone_mat
	beam_cone.position = Vector3(0.0, 0.0, -8.35)
	beam_cone.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	beam_cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lamp_anchor.add_child(beam_cone)
	_lamp_lens_mat.emission_energy_multiplier = 9.0

	# === ARMS ===
	_arm_l = _make_arm(-1.0, mat_suit, mat_suit_trim)
	_arm_r = _make_arm(1.0, mat_suit, mat_suit_trim)
	_body_pivot.add_child(_arm_l)
	_body_pivot.add_child(_arm_r)

	# === LEGS + CURVED SWIM FLIPPERS ===
	_leg_l = _make_leg(-1.0, mat_suit, mat_flipper, mat_flipper_tip)
	_leg_r = _make_leg(1.0, mat_suit, mat_flipper, mat_flipper_tip)
	_body_pivot.add_child(_leg_l)
	_body_pivot.add_child(_leg_r)


func _make_arm(side: float, mat_suit: Material, mat_trim: Material) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = Vector3(side * 0.27, 0.20, 0.0)

	var arm := MeshInstance3D.new()
	var m := CapsuleMesh.new()
	m.radius = 0.068
	m.height = 0.44
	m.radial_segments = 10
	arm.mesh = m
	arm.material_override = mat_suit
	arm.position = Vector3(side * 0.02, -0.18, 0.0)
	pivot.add_child(arm)

	var cuff := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.072
	cm.bottom_radius = 0.068
	cm.height = 0.06
	cuff.mesh = cm
	cuff.material_override = mat_trim
	cuff.position = Vector3(side * 0.02, -0.34, 0.0)
	pivot.add_child(cuff)

	return pivot


func _make_leg(side: float, mat_suit: Material, mat_fin: Material, mat_tip: Material) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = Vector3(side * 0.115, -0.22, 0.0)

	var leg := MeshInstance3D.new()
	var lm := CapsuleMesh.new()
	lm.radius = 0.082
	lm.height = 0.48
	lm.radial_segments = 10
	leg.mesh = lm
	leg.material_override = mat_suit
	leg.position = Vector3(0.0, -0.21, 0.0)
	pivot.add_child(leg)

	# Long sleek diving flipper extending backward/downward
	var fin := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(0.145, 0.032, 0.40)
	fin.mesh = fm
	fin.material_override = mat_fin
	fin.position = Vector3(0.0, -0.45, -0.14)
	fin.rotation_degrees = Vector3(-18.0, 0.0, 0.0)
	pivot.add_child(fin)

	var tip := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(0.16, 0.024, 0.11)
	tip.mesh = tm
	tip.material_override = mat_tip
	tip.position = Vector3(0.0, -0.50, -0.35)
	tip.rotation_degrees = Vector3(-20.0, 0.0, 0.0)
	pivot.add_child(tip)

	return pivot


func set_beam_mode(mode: int, submerged: bool) -> void:
	match mode:
		0: # Off
			headlamp.visible = false
			beam_cone.visible = false
			fill_light.light_energy = 0.22
			fill_light.omni_range = 2.6
			_lamp_lens_mat.emission_energy_multiplier = 0.2
		1: # High-power focused spot beam
			headlamp.visible = true
			headlamp.spot_angle = 34.0
			headlamp.spot_range = 58.0
			headlamp.light_energy = 24.0
			beam_cone.visible = true
			beam_cone.scale = Vector3(1.0, 1.0, 1.0)
			fill_light.light_energy = 0.55
			fill_light.omni_range = 4.6
			_lamp_lens_mat.emission_energy_multiplier = 9.0
		2: # High-power wide flood beam
			headlamp.visible = true
			headlamp.spot_angle = 58.0
			headlamp.spot_range = 38.0
			headlamp.light_energy = 16.0
			beam_cone.visible = true
			beam_cone.scale = Vector3(1.62, 0.78, 1.62)
			fill_light.light_energy = 0.95
			fill_light.omni_range = 6.2
			_lamp_lens_mat.emission_energy_multiplier = 7.0
	if beam_cone.visible:
		var cm := beam_cone.material_override as ShaderMaterial
		cm.set_shader_parameter("intensity", 0.20 if submerged else 0.095)


static func oxygen_color(pct: float) -> Color:
	"""Shared oxygen color ramp: Blue -> Green -> Yellow -> Orange -> Red."""
	var c := clampf(pct, 0.0, 1.0)
	var col_blue := Color(0.20, 0.62, 1.0)
	var col_green := Color(0.22, 0.94, 0.50)
	var col_yellow := Color(1.0, 0.90, 0.18)
	var col_orange := Color(1.0, 0.50, 0.12)
	var col_red := Color(1.0, 0.16, 0.18)
	if c >= 0.72:
		return col_green.lerp(col_blue, (c - 0.72) / 0.28)
	elif c >= 0.48:
		return col_yellow.lerp(col_green, (c - 0.48) / 0.24)
	elif c >= 0.26:
		return col_orange.lerp(col_yellow, (c - 0.26) / 0.22)
	else:
		return col_red.lerp(col_orange, c / 0.26)


func update_oxygen_visual(pct: float) -> void:
	var c := clampf(pct, 0.0, 1.0)
	var col := oxygen_color(c)
	_o2_bar_mat.albedo_color = col
	_o2_bar_mat.emission = col
	_o2_bar_mesh.scale.y = maxf(c, 0.04)
	_o2_bar_mesh.position.y = 0.10 - (1.0 - maxf(c, 0.04)) * 0.11


func update_animation(delta: float, submerged: bool, speed: float, sprinting: bool, aim_pitch: float, on_floor: bool, strafe: float = 0.0) -> void:
	var target_blend := 1.0 if submerged else 0.0
	_cur_swim_blend = lerpf(_cur_swim_blend, target_blend, clampf(delta * 5.0, 0.0, 1.0))
	_cur_pitch = lerpf(_cur_pitch, aim_pitch, clampf(delta * 9.0, 0.0, 1.0))

	var move_factor := clampf(speed / 5.2, 0.0, 1.4)
	var kick_rate := (8.8 if sprinting else 5.4) if submerged else (10.8 if sprinting else 7.6)
	_swim_time += delta * lerpf(1.7, kick_rate, clampf(move_factor, 0.0, 1.0))

	# Smooth banking roll into lateral movement / turning
	var target_bank := -strafe * (0.28 if submerged else 0.08)
	_cur_bank = lerpf(_cur_bank, target_bank, clampf(delta * 6.5, 0.0, 1.0))

	if submerged:
		# Graceful streamlined horizontal cave-diving pose with natural pitch follow-through!
		var pitch_lean := lerpf(-0.92, -1.30, clampf(move_factor, 0.0, 1.0)) + clampf(_cur_pitch * 0.52, -0.52, 0.52)
		_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, pitch_lean, clampf(delta * 5.5, 0.0, 1.0))
		_body_pivot.rotation.z = _cur_bank + sin(_swim_time * 0.5) * 0.035 * move_factor
		_body_pivot.rotation.y = sin(_swim_time * 0.5) * 0.045 * move_factor
		_body_pivot.position.y = lerpf(_body_pivot.position.y, sin(_swim_time * 0.42) * 0.075, clampf(delta * 4.5, 0.0, 1.0))

		# Head smoothly tracks exact look pitch so forehead headlamp always lights your view
		var head_counter := -_body_pivot.rotation.x + _cur_pitch * 0.85
		head_pivot.rotation.x = lerpf(head_pivot.rotation.x, clampf(head_counter, -0.85, 1.65), clampf(delta * 10.0, 0.0, 1.0))
		head_pivot.rotation.z = lerpf(head_pivot.rotation.z, -_cur_bank * 0.45, clampf(delta * 7.0, 0.0, 1.0))

		# Rhythmic scuba flutter-kick with gentle phase offset
		var kick_amp := lerpf(0.16, 0.50 if sprinting else 0.38, clampf(move_factor, 0.0, 1.0))
		_leg_l.rotation.x = sin(_swim_time) * kick_amp
		_leg_r.rotation.x = sin(_swim_time + PI) * kick_amp

		# Relaxed arms sculling softly when hovering, tucked sleekly when kicking fast
		var arm_fwd := lerpf(0.42, 0.16, clampf(move_factor, 0.0, 1.0))
		var scull := sin(_swim_time * 0.55) * lerpf(0.18, 0.09, clampf(move_factor, 0.0, 1.0))
		_arm_l.rotation.x = lerpf(_arm_l.rotation.x, arm_fwd + scull, clampf(delta * 5.5, 0.0, 1.0))
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, arm_fwd - scull, clampf(delta * 5.5, 0.0, 1.0))
		_arm_l.rotation.z = lerpf(_arm_l.rotation.z, -0.32 + scull * 0.4, clampf(delta * 5.5, 0.0, 1.0))
		_arm_r.rotation.z = lerpf(_arm_r.rotation.z, 0.32 - scull * 0.4, clampf(delta * 5.5, 0.0, 1.0))
	else:
		# Upright dry cave explorer pose with gentle breathing & stride bounce
		var breath := sin(_swim_time * 0.85) * 0.015
		_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, -0.08 * move_factor, clampf(delta * 7.0, 0.0, 1.0))
		_body_pivot.rotation.z = _cur_bank
		_body_pivot.rotation.y = lerpf(_body_pivot.rotation.y, 0.0, clampf(delta * 7.0, 0.0, 1.0))
		var target_y := absf(sin(_swim_time)) * 0.055 * move_factor if on_floor else 0.04
		_body_pivot.position.y = lerpf(_body_pivot.position.y, target_y + breath, clampf(delta * 9.0, 0.0, 1.0))

		head_pivot.rotation.x = lerpf(head_pivot.rotation.x, clampf(_cur_pitch * 0.90, -0.9, 0.9), clampf(delta * 12.0, 0.0, 1.0))
		head_pivot.rotation.z = lerpf(head_pivot.rotation.z, 0.0, clampf(delta * 8.0, 0.0, 1.0))

		var swing := sin(_swim_time) * (0.60 if sprinting else 0.44) * move_factor
		if not on_floor:
			_leg_l.rotation.x = lerpf(_leg_l.rotation.x, 0.24, clampf(delta * 7.0, 0.0, 1.0))
			_leg_r.rotation.x = lerpf(_leg_r.rotation.x, -0.22, clampf(delta * 7.0, 0.0, 1.0))
		else:
			_leg_l.rotation.x = lerpf(_leg_l.rotation.x, swing, clampf(delta * 11.0, 0.0, 1.0))
			_leg_r.rotation.x = lerpf(_leg_r.rotation.x, -swing, clampf(delta * 11.0, 0.0, 1.0))
		_arm_l.rotation.x = lerpf(_arm_l.rotation.x, -swing * 0.85, clampf(delta * 11.0, 0.0, 1.0))
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, swing * 0.85, clampf(delta * 11.0, 0.0, 1.0))
		_arm_l.rotation.z = lerpf(_arm_l.rotation.z, -0.10 - move_factor * 0.05, clampf(delta * 7.0, 0.0, 1.0))
		_arm_r.rotation.z = lerpf(_arm_r.rotation.z, 0.10 + move_factor * 0.05, clampf(delta * 7.0, 0.0, 1.0))
