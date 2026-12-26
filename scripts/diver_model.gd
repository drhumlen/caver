class_name DiverModel
extends Node3D
## High-detail articulated 3rd-person technical cave diver character:
## - Twinset cave-diving scuba tanks, chrome manifold bridge & braided hoses
## - Sculpted BCD harness, backplate, shoulder pads, D-rings, belt pockets & hip reel
## - Detailed neoprene hood, wide glass visor mask, exhaust hose, wrist dive computer
## - CNC forehead headlamp housing with cooling fins, strap, battery cable & SpotLight3D
## - Fully 2-segment articulated arms (shoulder/elbow/glove) & legs (hip/knee/ankle/flipper)
## - Fluid procedural animations: undulating swim with bending knees & whipping flippers,
##   relaxed hover sculling, turn banking, dry-land knee-bending walk/sprint & jump tuck

var head_pivot: Node3D
var lamp_anchor: Node3D
var headlamp: SpotLight3D
var beam_cone: MeshInstance3D
var fill_light: OmniLight3D
var bubble_anchor: Node3D

var _body_pivot: Node3D
var _chest_pivot: Node3D
var _upper_arm_l: Node3D
var _upper_arm_r: Node3D
var _forearm_l: Node3D
var _forearm_r: Node3D
var _thigh_l: Node3D
var _thigh_r: Node3D
var _shin_l: Node3D
var _shin_r: Node3D
var _fin_l: Node3D
var _fin_r: Node3D

var _o2_bar_mesh: MeshInstance3D
var _o2_bar_mat: StandardMaterial3D
var _wrist_mat: StandardMaterial3D
var _lamp_lens_mat: StandardMaterial3D

var _swim_time: float = 0.0
var _cur_swim_blend: float = 0.0
var _cur_pitch: float = -0.2
var _cur_bank: float = 0.0
var _cur_move: float = 0.0
var _breath_time: float = 0.0
var _was_on_floor: bool = true
var _land_dip: float = 0.0
var _prev_strafe: float = 0.0
var _turn_roll: float = 0.0
var _lamp_base_energy: float = 15.0
var _lamp_base_cone: float = 0.14
var _lamp_base_lens: float = 7.0
var _lamp_base_color: Color = Color(0.92, 0.97, 1.0)
var _lamp_mode_cur: int = 3
var _is_fp: bool = false
var _twin_tanks_node: Node3D
var _single_tank_node: Node3D
var _tank_mat: StandardMaterial3D
var _flicker_t: float = 0.0
var _flicker_dip: float = 1.0
var _next_flicker_in: float = 4.5
var _brownout_left: float = 0.0
var _lamp_just_cut: bool = false


func _ready() -> void:
	_build_character()


func _mat(col: Color, rough: float = 0.65, metal: float = 0.0, emit: Color = Color.BLACK, emit_mul: float = 0.0, clearcoat: float = 0.0, tex: Texture2D = null, uv_scale: Vector3 = Vector3.ONE, bump_tex: Texture2D = null, bump_scale: float = 0.6) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	if tex != null:
		m.albedo_texture = tex
		m.uv1_scale = uv_scale
	if bump_tex != null:
		m.normal_enabled = true
		m.normal_texture = bump_tex
		m.normal_scale = bump_scale
	if clearcoat > 0.0:
		m.clearcoat_enabled = true
		m.clearcoat = clearcoat
		m.clearcoat_roughness = 0.12
	if emit_mul > 0.0:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = emit_mul
	return m


func _make_neoprene_textures() -> Dictionary:
	"""Fine micro-dimpled neoprene fabric albedo + normal texture so wetsuit reads as soft textured rubber."""
	var sz := 64
	var alb := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var nrm := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9012
	for y in range(sz):
		for x in range(sz):
			var weave := 0.5 + 0.5 * sin(float(x) * 1.57 + (float(y) * 0.78)) * cos(float(y) * 1.57)
			var grit := rng.randf_range(-0.07, 0.07)
			# Subtle vertical seam stitch lines every 32px
			var seam := 0.72 if (x % 32 == 0 and y % 4 < 2) else 1.0
			var v := clampf((0.86 + weave * 0.18 + grit) * seam, 0.55, 1.08)
			alb.set_pixel(x, y, Color(v, v, v, 1.0))
			var nx := clampf(0.5 + cos(float(x) * 1.57) * 0.18 + grit * 0.5, 0.0, 1.0)
			var ny := clampf(0.5 + sin(float(y) * 1.57) * 0.18 + grit * 0.5, 0.0, 1.0)
			nrm.set_pixel(x, y, Color(nx, ny, 0.94, 1.0))
	return {
		"alb": ImageTexture.create_from_image(alb),
		"nrm": ImageTexture.create_from_image(nrm),
	}


func _make_webbing_textures() -> Dictionary:
	"""Cross-hatched woven nylon webbing for BCD harness, straps, and utility pockets."""
	var sz := 64
	var alb := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var nrm := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y in range(sz):
		for x in range(sz):
			var warp := ((x / 3) + (y / 3)) % 2
			var rib := 0.5 + 0.5 * sin(float(y if warp == 0 else x) * 1.57)
			var v := clampf(0.76 + rib * 0.28, 0.65, 1.05)
			alb.set_pixel(x, y, Color(v, v, v, 1.0))
			var nx := 0.5 + (0.20 * cos(float(x) * 1.57) if warp == 1 else 0.0)
			var ny := 0.5 + (0.20 * cos(float(y) * 1.57) if warp == 0 else 0.0)
			nrm.set_pixel(x, y, Color(nx, ny, 0.92, 1.0))
	return {
		"alb": ImageTexture.create_from_image(alb),
		"nrm": ImageTexture.create_from_image(nrm),
	}


func _make_tank_textures() -> Dictionary:
	"""Brushed painted aluminum tank texture with subtle scuffs, grain & faint shoulder stripe."""
	var sz := 64
	var alb := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var nrm := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4421
	for y in range(sz):
		var fy := float(y) / float(sz)
		# Subtle dark scuffwear toward bottom & bright shoulder safety ring near top
		var grad := lerpf(1.04, 0.80, pow(fy, 1.6))
		var band := 1.0
		if fy > 0.16 and fy < 0.23:
			band = 1.24
		for x in range(sz):
			var brush := rng.randf_range(-0.04, 0.04) + 0.03 * sin(float(y) * 2.4 + float(x) * 0.1)
			var speck := 0.72 if (rng.randf() < 0.012) else 1.0
			var v := clampf((grad + brush) * band * speck, 0.55, 1.15)
			alb.set_pixel(x, y, Color(v, v, v, 1.0))
			nrm.set_pixel(x, y, Color(0.5 + rng.randf_range(-0.06, 0.06), 0.5 + brush * 1.8, 0.96, 1.0))
	return {
		"alb": ImageTexture.create_from_image(alb),
		"nrm": ImageTexture.create_from_image(nrm),
	}


func _mesh(parent: Node3D, m: Mesh, mat: Material, pos: Vector3 = Vector3.ZERO, rot_deg: Vector3 = Vector3.ZERO, sc: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = sc
	parent.add_child(mi)
	return mi


func _capsule(r: float, h: float, segs: int = 12) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = r
	m.height = h
	m.radial_segments = segs
	m.rings = 6
	return m


func _cyl(rt: float, rb: float, h: float, segs: int = 12) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = rt
	m.bottom_radius = rb
	m.height = h
	m.radial_segments = segs
	return m


func _box(sx: float, sy: float, sz: float) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = Vector3(sx, sy, sz)
	return m


func _build_character() -> void:
	# Tactile procedural PBR gear textures: dimpled neoprene, cross-hatched nylon webbing & scuffed brushed metal tanks!
	var neo_tex := _make_neoprene_textures()
	var web_tex := _make_webbing_textures()
	var tnk_tex := _make_tank_textures()

	var mat_suit := _mat(Color(0.11, 0.13, 0.17), 0.80, 0.0, Color.BLACK, 0.0, 0.0, neo_tex["alb"], Vector3(4.5, 4.5, 4.5), neo_tex["nrm"], 0.42)
	var mat_suit_pad := _mat(Color(0.16, 0.19, 0.24), 0.88, 0.0, Color.BLACK, 0.0, 0.0, web_tex["alb"], Vector3(3.5, 3.5, 3.5), web_tex["nrm"], 0.55)
	var mat_bcd := _mat(Color(0.08, 0.10, 0.13), 0.90, 0.0, Color.BLACK, 0.0, 0.0, web_tex["alb"], Vector3(5.0, 5.0, 5.0), web_tex["nrm"], 0.60)
	var mat_trim := _mat(Color(0.18, 0.62, 0.72), 0.60, 0.0)
	var mat_patch := _mat(Color(0.88, 0.36, 0.16), 0.78, 0.0)
	var mat_refl := _mat(Color(0.82, 0.88, 0.92), 0.44, 0.10)
	var mat_tank := _mat(Color(0.88, 0.64, 0.14), 0.42, 0.18, Color.BLACK, 0.0, 0.12, tnk_tex["alb"], Vector3(1.5, 1.0, 1.5), tnk_tex["nrm"], 0.55)
	var mat_tank_band := _mat(Color(0.10, 0.11, 0.13), 0.68, 0.12)
	var mat_steel := _mat(Color(0.52, 0.55, 0.58), 0.36, 0.76)
	var mat_dark_metal := _mat(Color(0.18, 0.20, 0.23), 0.52, 0.42)
	var mat_hose := _mat(Color(0.06, 0.07, 0.08), 0.74, 0.0)
	var mat_glove := _mat(Color(0.11, 0.13, 0.16), 0.78, 0.0, Color.BLACK, 0.0, 0.0, neo_tex["alb"], Vector3(2.0, 2.0, 2.0), neo_tex["nrm"], 0.60)
	var mat_fin := _mat(Color(0.07, 0.17, 0.24), 0.66, 0.0)
	var mat_fin_rail := _mat(Color(0.20, 0.76, 0.76), 0.52, 0.0)
	var mat_reel := _mat(Color(0.86, 0.36, 0.12), 0.58, 0.0)
	var mat_skin_shadow := _mat(Color(0.32, 0.24, 0.20), 0.82, 0.0)
	var mat_visor := _mat(Color(0.12, 0.36, 0.50), 0.08, 0.12, Color.BLACK, 0.0, 0.52)
	_lamp_lens_mat = _mat(Color(0.96, 0.99, 1.0), 0.06, 0.0, Color(0.92, 0.97, 1.0), 8.5)
	_o2_bar_mat = _mat(Color(0.20, 0.62, 1.0), 0.28, 0.0, Color(0.20, 0.62, 1.0), 2.2)
	_wrist_mat = _mat(Color(0.18, 0.88, 0.92), 0.24, 0.0, Color(0.18, 0.88, 0.92), 1.4)

	_body_pivot = Node3D.new()
	_body_pivot.name = "BodyPivot"
	add_child(_body_pivot)

	# === PELVIS / LOWER TORSO ===
	_mesh(_body_pivot, _capsule(0.175, 0.34, 14), mat_suit, Vector3(0.0, -0.10, 0.0), Vector3.ZERO, Vector3(1.12, 1.0, 0.80))
	# Weight belt + stainless buckle + twin side pockets
	_mesh(_body_pivot, _cyl(0.195, 0.202, 0.075, 14), mat_bcd, Vector3(0.0, -0.13, 0.0), Vector3.ZERO, Vector3(1.08, 1.0, 0.82))
	_mesh(_body_pivot, _box(0.095, 0.068, 0.03), mat_steel, Vector3(0.0, -0.13, -0.168))
	for sx in [-1.0, 1.0]:
		_mesh(_body_pivot, _box(0.075, 0.095, 0.11), mat_suit_pad, Vector3(sx * 0.205, -0.14, 0.0))
	# Bright orange cave-diving hip reel on right side & analog brass pressure gauge puck on left hip
	_mesh(_body_pivot, _cyl(0.075, 0.075, 0.055, 14), mat_reel, Vector3(0.24, -0.17, 0.08), Vector3(0.0, 0.0, 90.0))
	_mesh(_body_pivot, _cyl(0.025, 0.025, 0.068, 10), mat_steel, Vector3(0.24, -0.17, 0.08), Vector3(0.0, 0.0, 90.0))
	_mesh(_body_pivot, _cyl(0.042, 0.042, 0.026, 12), mat_steel, Vector3(-0.23, -0.19, -0.04), Vector3(0.0, 0.0, 90.0))
	_mesh(_body_pivot, _cyl(0.032, 0.032, 0.028, 12), _wrist_mat, Vector3(-0.235, -0.19, -0.04), Vector3(0.0, 0.0, 90.0))

	# === CHEST / UPPER TORSO PIVOT (subtle breathing rise!) ===
	_chest_pivot = Node3D.new()
	_chest_pivot.name = "ChestPivot"
	_chest_pivot.position = Vector3(0.0, 0.02, 0.0)
	_body_pivot.add_child(_chest_pivot)

	# Contoured upper wetsuit torso + broad sculpted shoulders
	_mesh(_chest_pivot, _capsule(0.20, 0.46, 16), mat_suit, Vector3(0.0, 0.12, 0.0), Vector3.ZERO, Vector3(1.16, 1.0, 0.78))
	# Technical BCD wing & front padded chest harness
	_mesh(_chest_pivot, _box(0.36, 0.34, 0.12), mat_bcd, Vector3(0.0, 0.12, 0.12))
	_mesh(_chest_pivot, _box(0.26, 0.28, 0.05), mat_steel, Vector3(0.0, 0.12, 0.175)) # Backplate
	for sx in [-1.0, 1.0]:
		# Padded shoulder straps curving over clavicles
		_mesh(_chest_pivot, _box(0.068, 0.34, 0.045), mat_bcd, Vector3(sx * 0.135, 0.14, -0.145), Vector3(12.0, 0.0, sx * -10.0))
		_mesh(_chest_pivot, _box(0.068, 0.14, 0.22), mat_suit_pad, Vector3(sx * 0.145, 0.30, -0.02), Vector3(0.0, 0.0, sx * -14.0))
		# Reflective safety piping along chest straps
		_mesh(_chest_pivot, _box(0.018, 0.24, 0.012), mat_refl, Vector3(sx * 0.135, 0.14, -0.172), Vector3(12.0, 0.0, sx * -10.0))
		# Stainless D-rings
		_mesh(_chest_pivot, _make_torus(0.022, 0.029), mat_steel, Vector3(sx * 0.14, 0.21, -0.176), Vector3(90.0, 0.0, 0.0))
	# Sternum chest strap & cyan clip buckle
	_mesh(_chest_pivot, _box(0.28, 0.036, 0.032), mat_bcd, Vector3(0.0, 0.16, -0.175))
	_mesh(_chest_pivot, _box(0.055, 0.048, 0.038), mat_trim, Vector3(0.0, 0.16, -0.184))
	# Small backup canister torch clipped under left shoulder D-ring
	_mesh(_chest_pivot, _cyl(0.024, 0.022, 0.16, 10), mat_dark_metal, Vector3(-0.18, 0.12, -0.155), Vector3(72.0, -10.0, 0.0))

	# === TWINSET / SINGLE CAVE-DIVING SCUBA TANKS (swappable by equipped rig!) ===
	_tank_mat = mat_tank
	_twin_tanks_node = Node3D.new()
	_twin_tanks_node.name = "TwinTanks"
	_chest_pivot.add_child(_twin_tanks_node)
	for sx: float in [-1.0, 1.0]:
		var tx: float = sx * 0.098
		_mesh(_twin_tanks_node, _capsule(0.088, 0.50, 14), mat_tank, Vector3(tx, 0.12, 0.27))
		# Tank clamping steel bands
		_mesh(_twin_tanks_node, _cyl(0.093, 0.093, 0.038, 14), mat_tank_band, Vector3(tx, 0.24, 0.27))
		_mesh(_twin_tanks_node, _cyl(0.093, 0.093, 0.038, 14), mat_tank_band, Vector3(tx, -0.02, 0.27))
		# Valve post & rubber knob
		_mesh(_twin_tanks_node, _cyl(0.024, 0.032, 0.11, 10), mat_steel, Vector3(tx, 0.39, 0.27))
		_mesh(_twin_tanks_node, _cyl(0.022, 0.022, 0.03, 10), mat_hose, Vector3(tx + sx * 0.04, 0.42, 0.27), Vector3(0.0, 0.0, 90.0))
	# Chrome isolation manifold bridging twin tanks
	_mesh(_twin_tanks_node, _cyl(0.020, 0.020, 0.22, 10), mat_steel, Vector3(0.0, 0.40, 0.27), Vector3(0.0, 0.0, 90.0))
	_mesh(_twin_tanks_node, _cyl(0.026, 0.026, 0.032, 10), mat_hose, Vector3(0.0, 0.44, 0.27))

	# Sleek slim charcoal single center tank (used for ABYSSAL difficulty rig!)
	_single_tank_node = Node3D.new()
	_single_tank_node.name = "SingleTank"
	_single_tank_node.visible = false
	_chest_pivot.add_child(_single_tank_node)
	var mat_abyss := _mat(Color(0.18, 0.20, 0.23), 0.56, 0.18)
	_mesh(_single_tank_node, _capsule(0.076, 0.44, 14), mat_abyss, Vector3(0.0, 0.13, 0.25))
	_mesh(_single_tank_node, _cyl(0.081, 0.081, 0.036, 14), mat_tank_band, Vector3(0.0, 0.23, 0.25))
	_mesh(_single_tank_node, _cyl(0.081, 0.081, 0.036, 14), mat_tank_band, Vector3(0.0, 0.01, 0.25))
	_mesh(_single_tank_node, _cyl(0.022, 0.030, 0.10, 10), mat_steel, Vector3(0.0, 0.37, 0.25))

	# Subtle curved air hose from right manifold over shoulder to regulator
	_mesh(_chest_pivot, _cyl(0.014, 0.014, 0.42, 8), mat_hose, Vector3(0.15, 0.38, 0.08), Vector3(84.0, 22.0, 0.0))
	_mesh(_chest_pivot, _cyl(0.014, 0.014, 0.36, 8), mat_hose, Vector3(-0.14, 0.32, 0.06), Vector3(72.0, -18.0, 0.0))

	# Diegetic O2 pressure strip neatly nestled between the twin tanks
	_mesh(_chest_pivot, _box(0.056, 0.25, 0.028), mat_dark_metal, Vector3(0.0, 0.11, 0.345))
	_o2_bar_mesh = _mesh(_chest_pivot, _box(0.032, 0.21, 0.024), _o2_bar_mat, Vector3(0.0, 0.11, 0.356))

	# === NECK, NEOPRENE HOOD & DIVING HELMET ===
	_mesh(_chest_pivot, _cyl(0.095, 0.115, 0.11, 12), mat_suit, Vector3(0.0, 0.35, -0.01))

	head_pivot = Node3D.new()
	head_pivot.name = "HeadPivot"
	head_pivot.position = Vector3(0.0, 0.43, -0.02)
	_chest_pivot.add_child(head_pivot)

	# Contoured neoprene hood skull
	var h_m := SphereMesh.new()
	h_m.radius = 0.185
	h_m.height = 0.36
	h_m.radial_segments = 18
	h_m.rings = 10
	_mesh(head_pivot, h_m, mat_suit, Vector3.ZERO, Vector3.ZERO, Vector3(0.96, 1.04, 1.06))
	# Side hood seam stripes
	for sx in [-1.0, 1.0]:
		_mesh(head_pivot, _box(0.016, 0.18, 0.12), mat_trim, Vector3(sx * 0.172, 0.01, -0.02))

	# Dark inner face & wide framed glass diving mask facing -Z
	_mesh(head_pivot, _box(0.22, 0.12, 0.06), mat_skin_shadow, Vector3(0.0, 0.01, -0.155))
	_mesh(head_pivot, _box(0.285, 0.145, 0.095), mat_dark_metal, Vector3(0.0, 0.01, -0.158))
	# Glossy beveled mask rim & wide tempered glass visor
	_mesh(head_pivot, _box(0.258, 0.118, 0.026), mat_trim, Vector3(0.0, 0.01, -0.202))
	_mesh(head_pivot, _box(0.232, 0.094, 0.022), mat_visor, Vector3(0.0, 0.01, -0.214))

	# Detailed 2nd-stage regulator + exhaust tee whiskers + bubble anchor
	_mesh(head_pivot, _cyl(0.044, 0.044, 0.065, 12), mat_dark_metal, Vector3(0.0, -0.095, -0.18), Vector3(90.0, 0.0, 0.0))
	_mesh(head_pivot, _cyl(0.022, 0.022, 0.024, 10), mat_trim, Vector3(0.0, -0.095, -0.215), Vector3(90.0, 0.0, 0.0))
	_mesh(head_pivot, _box(0.115, 0.028, 0.032), mat_hose, Vector3(0.0, -0.105, -0.168))

	bubble_anchor = Node3D.new()
	bubble_anchor.position = Vector3(0.0, -0.095, -0.24)
	head_pivot.add_child(bubble_anchor)

	# === CNC FOREHEAD HEADLAMP HOUSING + SPOTLIGHT + VOLUMETRIC CONE ===
	lamp_anchor = Node3D.new()
	lamp_anchor.name = "HeadlampAnchor"
	lamp_anchor.position = Vector3(0.0, 0.19, -0.115)
	head_pivot.add_child(lamp_anchor)

	# Elastic headlamp strap wrapping cleanly around hood + back battery pack
	_mesh(lamp_anchor, _make_torus(0.168, 0.188), mat_trim, Vector3(0.0, -0.04, 0.105), Vector3.ZERO, Vector3(0.98, 0.72, 1.06))
	_mesh(lamp_anchor, _box(0.095, 0.062, 0.042), mat_dark_metal, Vector3(0.0, -0.04, 0.29))
	# Machined aluminum torch body + cooling fins + beveled shroud + glowing glass lens
	_mesh(lamp_anchor, _cyl(0.056, 0.046, 0.14, 14), mat_dark_metal, Vector3.ZERO, Vector3(-90.0, 0.0, 0.0))
	_mesh(lamp_anchor, _cyl(0.062, 0.062, 0.016, 14), mat_steel, Vector3(0.0, 0.0, -0.03), Vector3(-90.0, 0.0, 0.0))
	_mesh(lamp_anchor, _cyl(0.064, 0.058, 0.028, 14), mat_steel, Vector3(0.0, 0.0, -0.062), Vector3(-90.0, 0.0, 0.0))
	_mesh(lamp_anchor, _cyl(0.048, 0.048, 0.014, 14), _lamp_lens_mat, Vector3(0.0, 0.0, -0.076), Vector3(-90.0, 0.0, 0.0))

	# Dynamic shadow-casting SpotLight3D shining straight out of the diver's forehead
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

	# === 2-SEGMENT ARTICULATED ARMS (Shoulder -> Upper Arm -> Elbow -> Forearm -> Glove) ===
	var arm_l := _build_arm(-1.0, mat_suit, mat_suit_pad, mat_trim, mat_glove, true)
	_upper_arm_l = arm_l["upper"]
	_forearm_l = arm_l["forearm"]
	_chest_pivot.add_child(_upper_arm_l)

	var arm_r := _build_arm(1.0, mat_suit, mat_suit_pad, mat_trim, mat_glove, false)
	_upper_arm_r = arm_r["upper"]
	_forearm_r = arm_r["forearm"]
	_chest_pivot.add_child(_upper_arm_r)

	# === 2-SEGMENT ARTICULATED LEGS (Hip -> Thigh -> Knee -> Shin -> Ankle -> Curved Flipper) ===
	var leg_l := _build_leg(-1.0, mat_suit, mat_suit_pad, mat_fin, mat_fin_rail, mat_dark_metal, mat_reel)
	_thigh_l = leg_l["thigh"]
	_shin_l = leg_l["shin"]
	_fin_l = leg_l["fin"]
	_body_pivot.add_child(_thigh_l)

	var leg_r := _build_leg(1.0, mat_suit, mat_suit_pad, mat_fin, mat_fin_rail, mat_dark_metal, mat_reel)
	_thigh_r = leg_r["thigh"]
	_shin_r = leg_r["shin"]
	_fin_r = leg_r["fin"]
	_body_pivot.add_child(_thigh_r)


func _make_torus(ir: float, orad: float) -> TorusMesh:
	var tm := TorusMesh.new()
	tm.inner_radius = ir
	tm.outer_radius = orad
	tm.rings = 16
	tm.ring_segments = 8
	return tm


func _build_arm(side: float, mat_suit: Material, mat_pad: Material, mat_trim: Material, mat_glove: Material, has_computer: bool) -> Dictionary:
	var upper := Node3D.new()
	upper.position = Vector3(side * 0.285, 0.24, 0.0)
	# Deltoid shoulder cap + high-vis expedition team patch
	var cap_m := SphereMesh.new()
	cap_m.radius = 0.076
	cap_m.height = 0.15
	_mesh(upper, cap_m, mat_suit)
	_mesh(upper, _box(0.018, 0.048, 0.052), mat_trim, Vector3(side * 0.062, -0.065, 0.0), Vector3(0.0, 0.0, side * 12.0))
	# Upper arm segment
	_mesh(upper, _capsule(0.062, 0.28, 10), mat_suit, Vector3(0.0, -0.14, 0.0))

	# Elbow joint pivot
	var forearm := Node3D.new()
	forearm.position = Vector3(0.0, -0.28, 0.0)
	upper.add_child(forearm)
	var elb_m := SphereMesh.new()
	elb_m.radius = 0.056
	elb_m.height = 0.11
	_mesh(forearm, elb_m, mat_pad)
	_mesh(forearm, _capsule(0.054, 0.26, 10), mat_suit, Vector3(0.0, -0.13, 0.0))
	# Reflective wrist seal ring
	_mesh(forearm, _cyl(0.056, 0.052, 0.048, 10), mat_trim, Vector3(0.0, -0.23, 0.0))
	# Sculpted neoprene diving glove + thumb silhouette
	_mesh(forearm, _box(0.072, 0.105, 0.046), mat_glove, Vector3(0.0, -0.30, -0.008))
	_mesh(forearm, _box(0.026, 0.052, 0.028), mat_glove, Vector3(-side * 0.042, -0.28, -0.015), Vector3(0.0, 0.0, side * 24.0))

	# Glowing wrist dive-computer screen on left forearm!
	if has_computer:
		_mesh(forearm, _box(0.056, 0.068, 0.024), mat_pad, Vector3(-0.044, -0.18, -0.012), Vector3(0.0, 0.0, 90.0))
		_mesh(forearm, _box(0.038, 0.048, 0.012), _wrist_mat, Vector3(-0.054, -0.18, -0.012), Vector3(0.0, 0.0, 90.0))

	return {"upper": upper, "forearm": forearm}


func _build_leg(side: float, mat_suit: Material, mat_pad: Material, mat_fin: Material, mat_rail: Material, mat_dark: Material, mat_reel: Material) -> Dictionary:
	var thigh := Node3D.new()
	thigh.position = Vector3(side * 0.12, -0.24, 0.0)
	_mesh(thigh, _capsule(0.088, 0.36, 12), mat_suit, Vector3(0.0, -0.17, 0.0))
	# Technical thigh bellows pocket
	_mesh(thigh, _box(0.045, 0.15, 0.115), mat_pad, Vector3(side * 0.082, -0.16, 0.0))

	# Knee joint pivot
	var shin := Node3D.new()
	shin.position = Vector3(0.0, -0.34, 0.0)
	thigh.add_child(shin)
	# Molded Kevlar knee pad
	_mesh(shin, _box(0.095, 0.125, 0.052), mat_pad, Vector3(0.0, 0.0, -0.068))
	_mesh(shin, _capsule(0.072, 0.35, 12), mat_suit, Vector3(0.0, -0.17, 0.0))
	# Neoprene dive boot ankle cuff + dive knife sheath strapped on right shin!
	_mesh(shin, _cyl(0.074, 0.078, 0.10, 12), mat_dark, Vector3(0.0, -0.32, 0.0))
	if side > 0.0:
		_mesh(shin, _box(0.036, 0.17, 0.052), mat_dark, Vector3(0.076, -0.15, 0.0))
		_mesh(shin, _cyl(0.016, 0.016, 0.07, 8), mat_reel, Vector3(0.076, -0.04, 0.0))

	# Articulated ankle + curved split-blade diving flipper!
	var fin := Node3D.new()
	fin.position = Vector3(0.0, -0.36, 0.0)
	shin.add_child(fin)
	# Foot pocket
	_mesh(fin, _box(0.115, 0.085, 0.19), mat_dark, Vector3(0.0, -0.025, -0.06))
	# Twin flared blade halves with stiffening rails & molded flex ribs
	for bs in [-1.0, 1.0]:
		_mesh(fin, _box(0.072, 0.022, 0.38), mat_fin, Vector3(bs * 0.046, -0.055, -0.29), Vector3(-14.0, bs * 6.0, 0.0))
		_mesh(fin, _box(0.018, 0.028, 0.39), mat_rail, Vector3(bs * 0.086, -0.052, -0.29), Vector3(-14.0, bs * 6.0, 0.0))
	for rz: float in [-0.20, -0.32, -0.42]:
		_mesh(fin, _box(0.165, 0.024, 0.014), mat_dark, Vector3(0.0, -0.042 + (rz + 0.20) * 0.24, rz), Vector3(-14.0, 0.0, 0.0))
	# Curved flipper tip edge
	_mesh(fin, _box(0.195, 0.016, 0.075), mat_rail, Vector3(0.0, -0.102, -0.49), Vector3(-16.0, 0.0, 0.0))

	return {"thigh": thigh, "shin": shin, "fin": fin}


func set_first_person(enabled: bool) -> void:
	"""Hide diver body/head meshes in 1st-person while keeping headlamp SpotLight3D & bubbles active!"""
	if _is_fp == enabled:
		return
	_is_fp = enabled
	_set_meshes_visible(_body_pivot, not enabled)
	if enabled:
		beam_cone.visible = false
	elif _lamp_mode_cur > 0:
		beam_cone.visible = true


func _set_meshes_visible(node: Node, vis: bool) -> void:
	for ch in node.get_children():
		if ch is MeshInstance3D:
			if ch == beam_cone:
				continue
			ch.visible = vis
		_set_meshes_visible(ch, vis)


func set_beam_mode(mode: int, submerged: bool) -> void:
	# Back-compat mapping: 0=Off, 1=Mid white (L3), 2=Flood (L5)
	var lvl := 0 if mode <= 0 else (3 if mode == 1 else 5)
	set_beam_level(lvl, submerged)


func set_beam_level(level: int, submerged: bool) -> void:
	"""5-level headlamp: 0=Off, 1=Red only, 2=Dim white, 3=Medium, 4=High, 5=Floodlight."""
	var lvl := clampi(level, 0, 5)
	_lamp_mode_cur = lvl
	var cone_mul := 1.0 if submerged else 0.55
	match lvl:
		0: # Off / depleted
			headlamp.visible = false
			beam_cone.visible = false
			fill_light.light_energy = 0.08
			fill_light.omni_range = 2.0
			_lamp_base_energy = 0.0
			_lamp_base_lens = 0.1
			_lamp_base_cone = 0.0
			_lamp_base_color = Color(0.92, 0.97, 1.0)
		1: # Level 1: Stealth red night-vision light only (bright enough to read crimson clearly underwater)
			headlamp.visible = true
			headlamp.spot_angle = 48.0
			headlamp.spot_range = 36.0
			_lamp_base_color = Color(1.0, 0.14, 0.08)
			_lamp_base_energy = 16.0
			_lamp_base_lens = 5.0
			_lamp_base_cone = 0.085 * cone_mul
			beam_cone.scale = Vector3(1.22, 0.72, 1.22)
			fill_light.light_color = Color(1.0, 0.18, 0.10)
			fill_light.light_energy = 0.72
			fill_light.omni_range = 5.2
		2: # Level 2: Gentle dim white light
			headlamp.visible = true
			headlamp.spot_angle = 40.0
			headlamp.spot_range = 44.0
			_lamp_base_color = Color(0.86, 0.94, 1.0)
			_lamp_base_energy = 14.0
			_lamp_base_lens = 5.5
			_lamp_base_cone = 0.095 * cone_mul
			beam_cone.scale = Vector3(1.0, 0.86, 1.0)
			fill_light.light_color = Color(0.86, 0.94, 1.0)
			fill_light.light_energy = 0.52
			fill_light.omni_range = 5.0
		3: # Level 3: Generous balanced white spot
			headlamp.visible = true
			headlamp.spot_angle = 38.0
			headlamp.spot_range = 62.0
			_lamp_base_color = Color(0.94, 0.98, 1.0)
			_lamp_base_energy = 26.0
			_lamp_base_lens = 8.5
			_lamp_base_cone = 0.14 * cone_mul
			beam_cone.scale = Vector3(1.08, 1.0, 1.08)
			fill_light.light_color = Color(0.92, 0.97, 1.0)
			fill_light.light_energy = 0.78
			fill_light.omni_range = 6.0
		4: # Level 4: Strong high-power exploration beam
			headlamp.visible = true
			headlamp.spot_angle = 46.0
			headlamp.spot_range = 78.0
			_lamp_base_color = Color(0.97, 0.99, 1.0)
			_lamp_base_energy = 38.0
			_lamp_base_lens = 10.5
			_lamp_base_cone = 0.18 * cone_mul
			beam_cone.scale = Vector3(1.28, 1.08, 1.28)
			fill_light.light_color = Color(0.95, 0.99, 1.0)
			fill_light.light_energy = 1.05
			fill_light.omni_range = 7.4
		5: # Level 5: Massive blazing floodlight
			headlamp.visible = true
			headlamp.spot_angle = 74.0
			headlamp.spot_range = 74.0
			_lamp_base_color = Color(1.0, 0.99, 0.95)
			_lamp_base_energy = 52.0
			_lamp_base_lens = 13.0
			_lamp_base_cone = 0.22 * cone_mul
			beam_cone.scale = Vector3(1.95, 1.0, 1.95)
			fill_light.light_color = Color(1.0, 0.98, 0.94)
			fill_light.light_energy = 1.55
			fill_light.omni_range = 9.5
	headlamp.light_color = _lamp_base_color
	headlamp.light_energy = _lamp_base_energy
	_lamp_lens_mat.albedo_color = _lamp_base_color
	_lamp_lens_mat.emission = _lamp_base_color
	_lamp_lens_mat.emission_energy_multiplier = _lamp_base_lens
	beam_cone.visible = (lvl > 0) and not _is_fp
	if beam_cone.visible:
		var cm := beam_cone.material_override as ShaderMaterial
		cm.set_shader_parameter("cone_color", _lamp_base_color)
		cm.set_shader_parameter("intensity", _lamp_base_cone)


func update_headlamp_stress(delta: float, depth_m: float, submerged: bool) -> bool:
	"""Simulate pressure/battery stress: headlamp flickers and briefly browns out deeper down.
	Returns true on the exact frame a sharp flicker cutout triggers (for faint audio click)."""
	_lamp_just_cut = false
	if _lamp_mode_cur == 0 or not headlamp.visible:
		return false

	_flicker_t += delta
	# Steady above -16m; ramps smoothly up to dramatic failing flickers at -48m+
	var stress := clampf((depth_m - 16.0) / 32.0, 0.0, 1.0) if submerged else 0.0
	var base_cone := _lamp_base_cone

	if stress <= 0.01:
		_flicker_dip = lerpf(_flicker_dip, 1.0, clampf(delta * 10.0, 0.0, 1.0))
		_brownout_left = 0.0
	else:
		# Gradual gentle dimming under deep pressure
		var max_steady := lerpf(1.0, 0.76, stress)
		var hum := 1.0 - stress * 0.08 * (0.5 + 0.5 * sin(_flicker_t * 23.0) * sin(_flicker_t * 11.7))

		if _brownout_left > 0.0:
			_brownout_left -= delta
			# Rapid dirty stutter between faint amber glow and near-black
			_flicker_dip = 0.06 if sin(_flicker_t * 68.0) > -0.15 else 0.28
		else:
			_flicker_dip = lerpf(_flicker_dip, max_steady * hum, clampf(delta * 12.0, 0.0, 1.0))
			_next_flicker_in -= delta
			if _next_flicker_in <= 0.0:
				_brownout_left = randf_range(0.10, lerpf(0.20, 0.52, stress))
				_next_flicker_in = randf_range(lerpf(4.5, 1.8, stress), lerpf(9.5, 4.4, stress))
				_lamp_just_cut = true

	headlamp.light_energy = _lamp_base_energy * _flicker_dip
	# Slight warm shift during voltage dips (like a dying halogen/LED driver)
	var dip_amt := clampf(1.0 - _flicker_dip, 0.0, 1.0)
	headlamp.light_color = _lamp_base_color.lerp(Color(1.0, 0.80, 0.58), dip_amt * 0.45)
	_lamp_lens_mat.emission_energy_multiplier = maxf(_lamp_base_lens * _flicker_dip, 0.2)
	if beam_cone.visible:
		var cm := beam_cone.material_override as ShaderMaterial
		cm.set_shader_parameter("intensity", base_cone * _flicker_dip)
	return _lamp_just_cut


func set_rig_visual(rig_id: int) -> void:
	"""Visually swaps tank rig on diver's back: 0=Explorer (teal twin), 1=Diver (yellow twin), 2=Abyssal (slim single)."""
	if not _twin_tanks_node or not _single_tank_node:
		return
	if rig_id == 2:
		_twin_tanks_node.visible = false
		_single_tank_node.visible = true
	else:
		_twin_tanks_node.visible = true
		_single_tank_node.visible = false
		if rig_id == 0:
			_tank_mat.albedo_color = Color(0.22, 0.72, 0.78)
			_twin_tanks_node.scale = Vector3(1.10, 1.05, 1.08)
		else:
			_tank_mat.albedo_color = Color(0.86, 0.62, 0.14)
			_twin_tanks_node.scale = Vector3.ONE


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
	_o2_bar_mesh.position.y = 0.11 - (1.0 - maxf(c, 0.04)) * 0.105
	_wrist_mat.albedo_color = col
	_wrist_mat.emission = col


func update_animation(delta: float, submerged: bool, speed: float, sprinting: bool, aim_pitch: float, on_floor: bool, strafe: float = 0.0) -> void:
	var dt := minf(delta, 0.05)
	var target_blend := 1.0 if submerged else 0.0
	_cur_swim_blend = lerpf(_cur_swim_blend, target_blend, clampf(dt * 4.5, 0.0, 1.0))
	_cur_pitch = lerpf(_cur_pitch, aim_pitch, clampf(dt * 7.5, 0.0, 1.0))
	var move_tgt := clampf(speed / 5.2, 0.0, 1.4)
	_cur_move = lerpf(_cur_move, move_tgt, clampf(dt * 5.2, 0.0, 1.0))

	# Landing compression anticipation when touching down from a jump or rocky ledge
	if not submerged and on_floor and not _was_on_floor:
		_land_dip = 0.14
	_was_on_floor = on_floor
	_land_dip = lerpf(_land_dip, 0.0, clampf(dt * 7.5, 0.0, 1.0))

	# Dynamic breathing rhythm speeds up gently while sprinting
	var br_rate := (2.4 if sprinting else 1.65) if submerged else (2.1 if sprinting else 1.35)
	_breath_time += dt * br_rate
	var kick_rate := (9.0 if sprinting else 5.0) if submerged else (11.2 if sprinting else 7.6)
	_swim_time += dt * lerpf(1.45, kick_rate, clampf(_cur_move, 0.0, 1.0))

	# Smooth banking roll into lateral movement + acceleration sway
	var d_strafe := (strafe - _prev_strafe) / maxf(dt, 0.016)
	_prev_strafe = strafe
	_turn_roll = lerpf(_turn_roll, clampf(-d_strafe * 0.025, -0.14, 0.14), clampf(dt * 5.0, 0.0, 1.0))
	var target_bank := -strafe * (0.36 if submerged else 0.09) + _turn_roll
	_cur_bank = lerpf(_cur_bank, target_bank, clampf(dt * 5.8, 0.0, 1.0))

	# Subtle breathing chest expansion & idle head micro-scan
	var breath := sin(_breath_time)
	var idle_amt := 1.0 - clampf(_cur_move, 0.0, 1.0)
	var idle_scan_y := sin(_breath_time * 0.42) * 0.08 * idle_amt
	var idle_scan_x := sin(_breath_time * 0.27) * 0.035 * idle_amt
	_chest_pivot.scale = Vector3(1.0 + breath * 0.018, 1.0 + breath * 0.014, 1.0 + breath * 0.028)

	var b := _cur_swim_blend
	# === Compute graceful underwater pose ===
	var sw_pitch := lerpf(-0.90, -1.36, clampf(_cur_move, 0.0, 1.0)) + clampf(_cur_pitch * 0.52, -0.52, 0.52)
	var sw_roll := _cur_bank + sin(_swim_time * 0.5) * 0.055 * _cur_move
	var sw_hip_y := sin(_swim_time * 0.5) * 0.07 * _cur_move
	var sw_body_y := sin(_swim_time * 0.36) * 0.075 + breath * 0.028

	var kick_amp := lerpf(0.14, 0.46 if sprinting else 0.33, clampf(_cur_move, 0.0, 1.0))
	var sl := sin(_swim_time)
	var sr := sin(_swim_time + PI)
	var sl_lag := sin(_swim_time - 0.85)
	var sr_lag := sin(_swim_time + PI - 0.85)
	var sl_vel := cos(_swim_time - 0.55)
	var sr_vel := cos(_swim_time + PI - 0.55)
	var sw_thigh_l := sl * kick_amp + 0.06
	var sw_thigh_r := sr * kick_amp + 0.06
	var sw_shin_l := -clampf(0.16 + maxf(sl_lag, 0.0) * (0.48 if sprinting else 0.36), 0.06, 0.80)
	var sw_shin_r := -clampf(0.16 + maxf(sr_lag, 0.0) * (0.48 if sprinting else 0.36), 0.06, 0.80)
	var sw_fin_l := -0.34 + sl_vel * kick_amp * 0.96
	var sw_fin_r := -0.34 + sr_vel * kick_amp * 0.96

	var arm_out := lerpf(-0.44, -0.17, clampf(_cur_move, 0.0, 1.0))
	var scull := sin(_swim_time * 0.55) * lerpf(0.20, 0.06, clampf(_cur_move, 0.0, 1.0))
	var scull_roll := cos(_swim_time * 0.55) * lerpf(0.26, 0.05, clampf(_cur_move, 0.0, 1.0))
	var sw_uarm_l_x := lerpf(0.32, 0.60, clampf(_cur_move, 0.0, 1.0)) + scull
	var sw_uarm_r_x := lerpf(0.32, 0.60, clampf(_cur_move, 0.0, 1.0)) - scull
	var sw_uarm_l_z := arm_out + scull * 0.35
	var sw_uarm_r_z := -arm_out - scull * 0.35
	var sw_farm_l_x := 0.66 + scull * 0.25
	var sw_farm_r_x := 0.66 - scull * 0.25

	# === Compute weighted dry-land pose with counter-twisted shoulders & landing dip ===
	var dr_pitch := -0.09 * _cur_move - _land_dip * 0.65
	var dr_hip_y := sin(_swim_time) * 0.075 * _cur_move
	var dr_body_y := (absf(sin(_swim_time)) * 0.062 * _cur_move if on_floor else 0.04) + breath * 0.014 - _land_dip
	var stride := sin(_swim_time) * (0.64 if sprinting else 0.48) * _cur_move
	var dr_thigh_l := (0.42 if not on_floor else stride) + _land_dip * 1.4
	var dr_thigh_r := (-0.18 if not on_floor else -stride) + _land_dip * 1.4
	var dr_shin_l := (-0.58 if not on_floor else -maxf(stride * 0.90, 0.06)) - _land_dip * 2.2
	var dr_shin_r := (-0.42 if not on_floor else -maxf(-stride * 0.90, 0.06)) - _land_dip * 2.2
	var dr_fin_l := -0.12 if not on_floor else (-0.02 + stride * 0.18)
	var dr_fin_r := -0.12 if not on_floor else (-0.02 - stride * 0.18)
	var dr_uarm_l_x := -stride * 0.85
	var dr_uarm_r_x := stride * 0.85
	var dr_uarm_l_z := -0.11 - _cur_move * 0.05
	var dr_uarm_r_z := 0.11 + _cur_move * 0.05
	var dr_farm_l_x := 0.26 + maxf(-stride, 0.0) * 0.68
	var dr_farm_r_x := 0.26 + maxf(stride, 0.0) * 0.68

	# === Smooth cross-blend between dry & underwater (zero snap entering/exiting water!) ===
	var body_rot_x := lerpf(dr_pitch, sw_pitch, b)
	var body_rot_y := lerpf(dr_hip_y, sw_hip_y, b)
	_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, body_rot_x, clampf(dt * 6.5, 0.0, 1.0))
	_body_pivot.rotation.z = lerpf(_body_pivot.rotation.z, lerpf(_cur_bank, sw_roll, b), clampf(dt * 6.5, 0.0, 1.0))
	_body_pivot.rotation.y = lerpf(_body_pivot.rotation.y, body_rot_y, clampf(dt * 7.5, 0.0, 1.0))
	_body_pivot.position.y = lerpf(_body_pivot.position.y, lerpf(dr_body_y, sw_body_y, b), clampf(dt * 8.0, 0.0, 1.0))

	# Natural anatomical counter-rotation: upper chest twists opposite pelvis swing!
	_chest_pivot.rotation.y = lerpf(_chest_pivot.rotation.y, -body_rot_y * 1.45, clampf(dt * 7.5, 0.0, 1.0))

	# Head smoothly counter-pitches to keep headlamp aimed cleanly along gaze + subtle idle scan
	var head_sw_x := -_body_pivot.rotation.x + _cur_pitch * 0.85
	var head_target_x := lerpf(clampf(_cur_pitch * 0.88, -0.9, 0.9), clampf(head_sw_x, -0.85, 1.65), b) + idle_scan_x
	head_pivot.rotation.x = lerpf(head_pivot.rotation.x, head_target_x, clampf(dt * 10.5, 0.0, 1.0))
	head_pivot.rotation.y = lerpf(head_pivot.rotation.y, idle_scan_y + strafe * -0.14, clampf(dt * 6.0, 0.0, 1.0))
	head_pivot.rotation.z = lerpf(head_pivot.rotation.z, -_cur_bank * lerpf(0.22, 0.50, b), clampf(dt * 7.0, 0.0, 1.0))

	_thigh_l.rotation.x = lerpf(_thigh_l.rotation.x, lerpf(dr_thigh_l, sw_thigh_l, b), clampf(dt * 10.0, 0.0, 1.0))
	_thigh_r.rotation.x = lerpf(_thigh_r.rotation.x, lerpf(dr_thigh_r, sw_thigh_r, b), clampf(dt * 10.0, 0.0, 1.0))
	_shin_l.rotation.x = lerpf(_shin_l.rotation.x, lerpf(dr_shin_l, sw_shin_l, b), clampf(dt * 10.0, 0.0, 1.0))
	_shin_r.rotation.x = lerpf(_shin_r.rotation.x, lerpf(dr_shin_r, sw_shin_r, b), clampf(dt * 10.0, 0.0, 1.0))
	_fin_l.rotation.x = lerpf(_fin_l.rotation.x, lerpf(dr_fin_l, sw_fin_l, b), clampf(dt * 11.0, 0.0, 1.0))
	_fin_r.rotation.x = lerpf(_fin_r.rotation.x, lerpf(dr_fin_r, sw_fin_r, b), clampf(dt * 11.0, 0.0, 1.0))

	_upper_arm_l.rotation.x = lerpf(_upper_arm_l.rotation.x, lerpf(dr_uarm_l_x, sw_uarm_l_x, b), clampf(dt * 7.5, 0.0, 1.0))
	_upper_arm_r.rotation.x = lerpf(_upper_arm_r.rotation.x, lerpf(dr_uarm_r_x, sw_uarm_r_x, b), clampf(dt * 7.5, 0.0, 1.0))
	_upper_arm_l.rotation.z = lerpf(_upper_arm_l.rotation.z, lerpf(dr_uarm_l_z, sw_uarm_l_z, b), clampf(dt * 7.0, 0.0, 1.0))
	_upper_arm_r.rotation.z = lerpf(_upper_arm_r.rotation.z, lerpf(dr_uarm_r_z, sw_uarm_r_z, b), clampf(dt * 7.0, 0.0, 1.0))
	_forearm_l.rotation.x = lerpf(_forearm_l.rotation.x, lerpf(dr_farm_l_x, sw_farm_l_x, b), clampf(dt * 7.5, 0.0, 1.0))
	_forearm_r.rotation.x = lerpf(_forearm_r.rotation.x, lerpf(dr_farm_r_x, sw_farm_r_x, b), clampf(dt * 7.5, 0.0, 1.0))
	_forearm_l.rotation.z = lerpf(_forearm_l.rotation.z, scull_roll * b, clampf(dt * 6.0, 0.0, 1.0))
	_forearm_r.rotation.z = lerpf(_forearm_r.rotation.z, -scull_roll * b, clampf(dt * 6.0, 0.0, 1.0))
