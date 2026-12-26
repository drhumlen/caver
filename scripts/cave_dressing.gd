class_name CaveDressing
extends Node3D
## Entrance staging, closed dark horizon backdrop, weathered warning signs,
## flickering standing torches, and eerie hand-scratched chalk drawings/text
## placed on real raycasted cave rock walls (strictly reactive to real lights!).

var _torches: Array[Dictionary] = []
var _time: float = 0.0
var _sdf: CaveSDF
var _theme: CaveTheme
var _rng: RandomNumberGenerator

# Interactive world-space anchors queried by DiverPlayer
var survey_post_pos: Vector3 = Vector3.ZERO
var _survey_face_mat: StandardMaterial3D
var site_posts: Array[Dictionary] = [] # [{name, archetype, is_random, col, pos}]
var gear_stations: Array[Dictionary] = [] # [{id, name, desc, pos}]
var flare_crate_pos: Vector3 = Vector3.ZERO

# Hand-scratched stroke font for eerie chalk graffiti & weathered wooden signs.
# Each glyph is an array of polylines in normalized [0..1] x [0..1] (y=0 top, y=1 bottom).
const GLYPHS := {
	"A": [[[0.1, 1.0], [0.48, 0.04], [0.9, 1.0]], [[0.24, 0.62], [0.76, 0.62]]],
	"B": [[[0.15, 0.04], [0.15, 1.0]], [[0.15, 0.06], [0.68, 0.08], [0.78, 0.28], [0.64, 0.48], [0.15, 0.50]], [[0.15, 0.50], [0.72, 0.52], [0.84, 0.76], [0.68, 0.96], [0.15, 0.98]]],
	"C": [[[0.84, 0.20], [0.58, 0.05], [0.24, 0.14], [0.10, 0.50], [0.24, 0.86], [0.58, 0.96], [0.86, 0.80]]],
	"D": [[[0.15, 0.04], [0.15, 0.98]], [[0.15, 0.06], [0.62, 0.12], [0.84, 0.48], [0.66, 0.88], [0.15, 0.96]]],
	"E": [[[0.78, 0.06], [0.16, 0.08], [0.16, 0.96], [0.82, 0.94]], [[0.18, 0.50], [0.66, 0.48]]],
	"F": [[[0.80, 0.06], [0.16, 0.08], [0.16, 0.98]], [[0.18, 0.50], [0.66, 0.48]]],
	"G": [[[0.82, 0.20], [0.56, 0.05], [0.20, 0.16], [0.10, 0.52], [0.24, 0.88], [0.60, 0.96], [0.84, 0.78], [0.84, 0.52], [0.52, 0.52]]],
	"H": [[[0.16, 0.04], [0.16, 0.98]], [[0.82, 0.04], [0.82, 0.98]], [[0.16, 0.50], [0.82, 0.48]]],
	"I": [[[0.26, 0.06], [0.74, 0.06]], [[0.50, 0.06], [0.50, 0.96]], [[0.26, 0.96], [0.74, 0.96]]],
	"J": [[[0.30, 0.06], [0.82, 0.06]], [[0.64, 0.06], [0.64, 0.76], [0.46, 0.96], [0.22, 0.90], [0.14, 0.72]]],
	"K": [[[0.16, 0.04], [0.16, 0.98]], [[0.82, 0.06], [0.18, 0.52], [0.84, 0.96]]],
	"L": [[[0.18, 0.04], [0.18, 0.96], [0.84, 0.94]]],
	"M": [[[0.10, 0.98], [0.14, 0.06], [0.50, 0.58], [0.86, 0.06], [0.90, 0.98]]],
	"N": [[[0.14, 0.98], [0.16, 0.06], [0.84, 0.96], [0.84, 0.04]]],
	"O": [[[0.50, 0.05], [0.18, 0.22], [0.12, 0.54], [0.24, 0.86], [0.52, 0.96], [0.82, 0.82], [0.88, 0.48], [0.76, 0.16], [0.50, 0.05]]],
	"P": [[[0.16, 0.98], [0.16, 0.06], [0.68, 0.06], [0.84, 0.26], [0.68, 0.48], [0.16, 0.50]]],
	"Q": [[[0.50, 0.05], [0.18, 0.22], [0.12, 0.54], [0.24, 0.86], [0.52, 0.96], [0.82, 0.82], [0.88, 0.48], [0.76, 0.16], [0.50, 0.05]], [[0.56, 0.66], [0.90, 0.98]]],
	"R": [[[0.16, 0.98], [0.16, 0.06], [0.68, 0.06], [0.84, 0.26], [0.68, 0.48], [0.16, 0.50]], [[0.48, 0.48], [0.86, 0.98]]],
	"S": [[[0.82, 0.16], [0.54, 0.05], [0.20, 0.16], [0.18, 0.38], [0.52, 0.50], [0.82, 0.62], [0.80, 0.86], [0.46, 0.96], [0.14, 0.82]]],
	"T": [[[0.08, 0.06], [0.92, 0.06]], [[0.50, 0.06], [0.48, 0.98]]],
	"U": [[[0.14, 0.06], [0.16, 0.72], [0.34, 0.96], [0.66, 0.96], [0.84, 0.72], [0.86, 0.06]]],
	"V": [[[0.10, 0.06], [0.50, 0.96], [0.90, 0.06]]],
	"W": [[[0.06, 0.06], [0.26, 0.96], [0.50, 0.44], [0.74, 0.96], [0.94, 0.06]]],
	"X": [[[0.12, 0.06], [0.88, 0.96]], [[0.88, 0.06], [0.12, 0.96]]],
	"Y": [[[0.10, 0.06], [0.50, 0.50], [0.90, 0.06]], [[0.50, 0.50], [0.48, 0.98]]],
	"Z": [[[0.14, 0.08], [0.86, 0.06], [0.14, 0.96], [0.88, 0.94]]],
	"!": [[[0.50, 0.04], [0.48, 0.68]], [[0.48, 0.86], [0.50, 0.96]]],
	"?": [[[0.18, 0.22], [0.48, 0.04], [0.80, 0.16], [0.82, 0.36], [0.50, 0.54], [0.48, 0.68]], [[0.48, 0.86], [0.50, 0.96]]],
	"'": [[[0.52, 0.06], [0.42, 0.32]]],
	"-": [[[0.22, 0.52], [0.78, 0.50]]],
	"/": [[[0.78, 0.08], [0.22, 0.94]]],
	"&": [[[0.78, 0.94], [0.22, 0.24], [0.46, 0.06], [0.70, 0.22], [0.22, 0.62], [0.28, 0.90], [0.60, 0.92], [0.86, 0.56]]],
	":": [[[0.48, 0.28], [0.50, 0.36]], [[0.48, 0.72], [0.50, 0.80]]],
	".": [[[0.48, 0.88], [0.52, 0.94]]],
	"0": [[[0.50, 0.06], [0.18, 0.24], [0.16, 0.76], [0.50, 0.96], [0.82, 0.78], [0.84, 0.26], [0.50, 0.06]], [[0.24, 0.82], [0.76, 0.18]]],
	"1": [[[0.30, 0.24], [0.52, 0.06], [0.52, 0.96]], [[0.28, 0.96], [0.76, 0.96]]],
	"2": [[[0.18, 0.24], [0.48, 0.06], [0.80, 0.18], [0.80, 0.42], [0.16, 0.96], [0.84, 0.96]]],
	"3": [[[0.18, 0.14], [0.54, 0.06], [0.82, 0.24], [0.54, 0.48], [0.84, 0.68], [0.64, 0.94], [0.16, 0.86]]],
	"4": [[[0.70, 0.96], [0.70, 0.06], [0.14, 0.64], [0.88, 0.62]]],
	"5": [[[0.80, 0.06], [0.22, 0.08], [0.18, 0.48], [0.68, 0.48], [0.84, 0.70], [0.64, 0.94], [0.16, 0.88]]],
	"6": [[[0.76, 0.10], [0.36, 0.12], [0.16, 0.48], [0.24, 0.88], [0.62, 0.96], [0.84, 0.74], [0.64, 0.48], [0.18, 0.50]]],
	"7": [[[0.14, 0.08], [0.86, 0.06], [0.36, 0.96]]],
	"8": [[[0.50, 0.48], [0.20, 0.30], [0.26, 0.08], [0.74, 0.08], [0.80, 0.30], [0.50, 0.48], [0.16, 0.72], [0.30, 0.96], [0.70, 0.96], [0.84, 0.72], [0.50, 0.48]]],
	"9": [[[0.82, 0.48], [0.36, 0.52], [0.16, 0.30], [0.34, 0.08], [0.74, 0.10], [0.82, 0.48], [0.70, 0.88], [0.26, 0.96]]],
}


func build_all(sdf: CaveSDF, theme: CaveTheme, seed_val: int) -> void:
	_sdf = sdf
	_theme = theme
	_rng = RandomNumberGenerator.new()
	_rng.seed = seed_val + 44771

	_build_outside_backdrop()
	_build_entrance_staging()
	_build_survey_post(seed_val)
	_build_dive_gear_camp()
	_build_wall_chalk()


func _process(delta: float) -> void:
	_time += delta
	for t in _torches:
		var ph: float = t["phase"]
		var base: float = t["base"]
		var flk := 0.80 + 0.20 * sin(_time * 8.4 + ph) * cos(_time * 14.3 + ph * 0.7) + 0.08 * sin(_time * 21.0 + ph)
		(t["light"] as OmniLight3D).light_energy = base * flk
		var flm: Node3D = t["flame"]
		flm.scale = Vector3(0.92 + 0.14 * flk, 0.88 + 0.26 * flk, 0.92 + 0.14 * flk)


# ==============================================================================
# 1. CLOSED DARK KARST HORIZON & DISTANT MOUNTAIN/PINE SILHOUETTE
# ==============================================================================
func _build_outside_backdrop() -> void:
	"""Closes the empty south/side horizon behind spawn with layered mountain ridges, jagged crags, and pine silhouettes."""
	var root := Node3D.new()
	root.name = "OutsideHorizonBackdrop"
	add_child(root)

	# Ground plane extending far south behind the clearing so there is NEVER a floating abyss void!
	var ground_mat := StandardMaterial3D.new()
	var rock_tint: Color = _theme.rock_tint
	var snow_mix := clampf(_theme.snow_amount * 0.45, 0.0, 0.55)
	ground_mat.albedo_color = Color(0.055, 0.072, 0.078).lerp(Color(0.24, 0.30, 0.36), snow_mix) * Color(
		lerpf(0.82, 1.12, rock_tint.r), lerpf(0.82, 1.12, rock_tint.g), lerpf(0.82, 1.12, rock_tint.b)
	)
	ground_mat.roughness = 0.96
	ground_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED

	var ground := MeshInstance3D.new()
	var gp := PlaneMesh.new()
	gp.size = Vector2(280.0, 180.0)
	ground.mesh = gp
	ground.material_override = ground_mat
	# Start north edge at Z=42.0 so it NEVER slices through the descending cave mouth floor!
	ground.position = Vector3(0.0, 9.2, 132.0)
	root.add_child(ground)

	# 3 layered curved mountain/cliff ridge arcs framing the clearing from behind (+Z) and sides
	var ridge_configs := [
		{"dist": 43.0, "base_y": 8.0, "h_min": 14.0, "h_max": 26.0, "ang_span": 2.35, "col": Color(0.032, 0.046, 0.056), "segs": 52, "pines": true},
		{"dist": 68.0, "base_y": 7.5, "h_min": 22.0, "h_max": 42.0, "ang_span": 2.65, "col": Color(0.020, 0.032, 0.044), "segs": 64, "pines": true},
		{"dist": 108.0, "base_y": 6.0, "h_min": 32.0, "h_max": 64.0, "ang_span": 2.95, "col": Color(0.012, 0.022, 0.036), "segs": 72, "pines": false},
	]
	for ri in range(ridge_configs.size()):
		var cfg: Dictionary = ridge_configs[ri]
		var mat := StandardMaterial3D.new()
		var base_c: Color = cfg["col"]
		mat.albedo_color = base_c.lerp(Color(0.08, 0.12, 0.16), snow_mix * (0.35 + 0.18 * ri))
		mat.roughness = 0.98
		mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED

		var mesh := _make_ridge_arc(
			float(cfg["dist"]),
			float(cfg["base_y"]),
			float(cfg["h_min"]),
			float(cfg["h_max"]),
			float(cfg["ang_span"]),
			int(cfg["segs"]),
			_rng.randi()
		)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.position = Vector3(0.0, 0.0, 26.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)

		# Silhouetted conifer pines along the nearer ridges for unmistakable outdoor scale!
		if cfg["pines"]:
			var pine_mat := StandardMaterial3D.new()
			pine_mat.albedo_color = Color(0.018, 0.036, 0.030).lerp(Color(0.09, 0.14, 0.17), snow_mix * 0.5)
			pine_mat.roughness = 0.96
			pine_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
			var pine_mesh := _make_pine_silhouette()
			var p_cnt := 28 if ri == 0 else 36
			var mmi := MultiMeshInstance3D.new()
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = pine_mesh
			mm.instance_count = p_cnt
			for pi in range(p_cnt):
				var frac := float(pi) / float(p_cnt - 1)
				var ang := lerpf(-float(cfg["ang_span"]) * 0.48, float(cfg["ang_span"]) * 0.48, frac) + _rng.randf_range(-0.04, 0.04)
				var rad := float(cfg["dist"]) - _rng.randf_range(2.5, 8.5)
				var px := sin(ang) * rad
				var pz := 26.0 + cos(ang) * rad
				var py := float(cfg["base_y"]) + (0.0 if ri == 0 else 4.0) + _rng.randf_range(0.0, 3.8)
				var sc := _rng.randf_range(0.75, 1.75) * (0.95 if ri == 0 else 1.25)
				var xf := Transform3D(Basis().rotated(Vector3.UP, _rng.randf_range(0.0, TAU)).scaled(Vector3(sc, sc * _rng.randf_range(0.95, 1.35), sc)), Vector3(px, py, pz))
				mm.set_instance_transform(pi, xf)
			mmi.multimesh = mm
			mmi.material_override = pine_mat
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mmi)

	# Nearby silhouette cliff boulders flanking the southern clearing rim so it feels tucked into a mountain basin
	var boulder_mat := StandardMaterial3D.new()
	boulder_mat.albedo_color = Color(0.045, 0.056, 0.062).lerp(Color(0.20, 0.25, 0.30), snow_mix * 0.5)
	boulder_mat.roughness = 0.94
	var b_mesh := SphereMesh.new()
	b_mesh.radial_segments = 10
	b_mesh.rings = 6
	for bi in range(18):
		var ang := lerpf(-1.28, 1.28, float(bi) / 17.0) + _rng.randf_range(-0.06, 0.06)
		var rad := _rng.randf_range(15.8, 22.0)
		var bx := sin(ang) * rad
		var bz := 26.0 + cos(ang) * rad
		var b := MeshInstance3D.new()
		b.mesh = b_mesh
		b.material_override = boulder_mat
		b.position = Vector3(bx, _rng.randf_range(9.8, 12.2), bz)
		b.scale = Vector3(_rng.randf_range(2.6, 5.2), _rng.randf_range(2.2, 5.8), _rng.randf_range(2.2, 4.6))
		b.rotation = Vector3(_rng.randf_range(-0.2, 0.2), _rng.randf_range(0.0, TAU), _rng.randf_range(-0.2, 0.2))
		root.add_child(b)

	# Foreground pines framing the left & right edges of the clearing (kept safely away from SPAWN_POS & cave mouth)
	var fg_pine_mat := StandardMaterial3D.new()
	fg_pine_mat.albedo_color = Color(0.025, 0.058, 0.044).lerp(Color(0.14, 0.20, 0.24), snow_mix * 0.6)
	fg_pine_mat.roughness = 0.92
	var fg_spots := [
		Vector3(-12.0, 9.6, 33.8), Vector3(-9.2, 9.6, 35.6), Vector3(-14.2, 9.9, 29.8),
		Vector3(11.6, 9.6, 34.0), Vector3(8.8, 9.6, 36.2), Vector3(14.0, 9.8, 30.2),
		Vector3(-5.2, 9.6, 37.8), Vector3(5.6, 9.6, 37.6),
	]
	var fg_mesh := _make_pine_silhouette()
	for sp in fg_spots:
		var t := MeshInstance3D.new()
		t.mesh = fg_mesh
		t.material_override = fg_pine_mat
		t.position = sp
		var sc := _rng.randf_range(0.95, 1.55)
		t.scale = Vector3(sc, sc * _rng.randf_range(1.0, 1.35), sc)
		t.rotation.y = _rng.randf_range(0.0, TAU)
		root.add_child(t)


func _make_ridge_arc(dist: float, base_y: float, h_min: float, h_max: float, ang_span: float, segs: int, seed_v: int) -> ArrayMesh:
	var n := FastNoiseLite.new()
	n.seed = seed_v
	n.frequency = 0.14
	n.fractal_octaves = 3
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(segs):
		var f0 := float(i) / float(segs)
		var f1 := float(i + 1) / float(segs)
		var a0 := lerpf(-ang_span * 0.5, ang_span * 0.5, f0)
		var a1 := lerpf(-ang_span * 0.5, ang_span * 0.5, f1)
		var env0 := 1.0 - pow(absf(f0 * 2.0 - 1.0), 2.4) * 0.35
		var env1 := 1.0 - pow(absf(f1 * 2.0 - 1.0), 2.4) * 0.35
		# Dramatic V-saddle notch near center so the aurora sky glows gloriously between two dark peaks!
		var dip0 := 1.0 - exp(-pow((f0 - 0.5) * 4.8, 2.0)) * 0.42
		var dip1 := 1.0 - exp(-pow((f1 - 0.5) * 4.8, 2.0)) * 0.42
		var h0 := lerpf(h_min, h_max, 0.5 + 0.5 * n.get_noise_2d(f0 * 18.0, float(seed_v % 17))) * env0 * dip0
		var h1 := lerpf(h_min, h_max, 0.5 + 0.5 * n.get_noise_2d(f1 * 18.0, float(seed_v % 17))) * env1 * dip1
		var p0b := Vector3(sin(a0) * dist, base_y - 6.0, cos(a0) * dist)
		var p1b := Vector3(sin(a1) * dist, base_y - 6.0, cos(a1) * dist)
		var p0t := Vector3(sin(a0) * dist, base_y + h0, cos(a0) * dist)
		var p1t := Vector3(sin(a1) * dist, base_y + h1, cos(a1) * dist)
		st.add_vertex(p0b); st.add_vertex(p0t); st.add_vertex(p1t)
		st.add_vertex(p0b); st.add_vertex(p1t); st.add_vertex(p1b)
	st.generate_normals()
	return st.commit()


func _make_pine_silhouette() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 7
	var tiers := [
		{"y0": 1.2, "y1": 4.2, "r": 1.75},
		{"y0": 2.9, "y1": 6.0, "r": 1.40},
		{"y0": 4.7, "y1": 7.6, "r": 0.98},
		{"y0": 6.3, "y1": 8.9, "r": 0.55},
	]
	for t in tiers:
		var y0: float = t["y0"]
		var y1: float = t["y1"]
		var r: float = t["r"]
		var tip := Vector3(0.0, y1, 0.0)
		for i in range(sides):
			var a0 := float(i) / float(sides) * TAU
			var a1 := float(i + 1) / float(sides) * TAU
			var v0 := Vector3(cos(a0) * r, y0, sin(a0) * r)
			var v1 := Vector3(cos(a1) * r, y0, sin(a1) * r)
			st.add_vertex(v0); st.add_vertex(tip); st.add_vertex(v1)
	# Trunk
	var tr := 0.22
	for i in range(sides):
		var a0 := float(i) / float(sides) * TAU
		var a1 := float(i + 1) / float(sides) * TAU
		var b0 := Vector3(cos(a0) * tr, 0.0, sin(a0) * tr)
		var b1 := Vector3(cos(a1) * tr, 0.0, sin(a1) * tr)
		var t0 := Vector3(cos(a0) * tr, 1.5, sin(a0) * tr)
		var t1 := Vector3(cos(a1) * tr, 1.5, sin(a1) * tr)
		st.add_vertex(b0); st.add_vertex(t0); st.add_vertex(t1)
		st.add_vertex(b0); st.add_vertex(t1); st.add_vertex(b1)
	st.generate_normals()
	return st.commit()


# ==============================================================================
# 2. EXCITING CAVE ENTRANCE STAGING (torches, rope line, wooden warning signs!)
# ==============================================================================
func _build_entrance_staging() -> void:
	var root := Node3D.new()
	root.name = "CaveEntranceStaging"
	add_child(root)

	var s := _sdf.spiral_sign
	var mat_wood := StandardMaterial3D.new()
	mat_wood.albedo_color = Color(0.24, 0.16, 0.10)
	mat_wood.roughness = 0.92
	var mat_rope := StandardMaterial3D.new()
	mat_rope.albedo_color = Color(0.42, 0.34, 0.22)
	mat_rope.roughness = 0.96
	var mat_iron := StandardMaterial3D.new()
	mat_iron.albedo_color = Color(0.16, 0.18, 0.20)
	mat_iron.metallic = 0.72
	mat_iron.roughness = 0.45
	var mat_ember := StandardMaterial3D.new()
	mat_ember.albedo_color = Color(0.18, 0.09, 0.05)
	mat_ember.emission_enabled = true
	mat_ember.emission = Color(1.0, 0.24, 0.03)
	mat_ember.emission_energy_multiplier = 2.6

	var flame_shader := load("res://shaders/torch_flame.gdshader") as Shader
	var spark_tex := PropMeshes.make_soft_dot_texture(16, 0.18)

	# Standing torches guiding the player from the clearing straight into the dark spiral mouth!
	var torch_spots := [
		Vector3(-2.9 * s, 10.6, 26.2),
		Vector3(3.1 * s, 10.6, 25.8),
		Vector3(-1.4 * s, 10.7, 23.4),
		Vector3(3.3 * s, 10.7, 23.0),
		# Deeper sentinel torch just inside the spiral curve beckoning downward!
		Vector3(_sdf.entrance_pts[2].x - 1.1 * s, _sdf.entrance_pts[2].y - 1.6, _sdf.entrance_pts[2].z + 0.6),
	]
	var stake_mesh := CylinderMesh.new()
	stake_mesh.top_radius = 0.052
	stake_mesh.bottom_radius = 0.072
	stake_mesh.height = 1.95
	var basket_mesh := CylinderMesh.new()
	basket_mesh.top_radius = 0.12
	basket_mesh.bottom_radius = 0.075
	basket_mesh.height = 0.22
	var ember_mesh := CylinderMesh.new()
	ember_mesh.top_radius = 0.082
	ember_mesh.bottom_radius = 0.072
	ember_mesh.height = 0.12

	for tp in torch_spots:
		var floor_p := _snap_to_floor(tp)
		var tn := Node3D.new()
		tn.position = floor_p
		tn.rotation = Vector3(_rng.randf_range(-0.07, 0.07), _rng.randf_range(0.0, TAU), _rng.randf_range(-0.07, 0.07))
		root.add_child(tn)

		var pole := MeshInstance3D.new()
		pole.mesh = stake_mesh
		pole.material_override = mat_wood
		pole.position.y = 0.90
		tn.add_child(pole)

		var basket := MeshInstance3D.new()
		basket.mesh = basket_mesh
		basket.material_override = mat_iron
		basket.position.y = 1.88
		tn.add_child(basket)

		var coal := MeshInstance3D.new()
		coal.mesh = ember_mesh
		coal.material_override = mat_ember
		coal.position.y = 1.96
		tn.add_child(coal)

		var flame := make_realistic_flame(flame_shader, spark_tex, Vector2(0.36, 0.62), _rng.randf_range(0.0, 50.0), 2.8, true)
		flame.position = Vector3(0.0, 2.00, 0.0)
		tn.add_child(flame)

		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.56, 0.18)
		l.light_energy = 3.2
		l.omni_range = 15.0
		l.omni_attenuation = 1.32
		l.position.y = 2.34
		l.shadow_enabled = false
		tn.add_child(l)
		_torches.append({"light": l, "flame": flame, "base": 3.2, "phase": _rng.randf_range(0.0, TAU)})

	# Subtle rope guide stakes leading from spawn side toward the mouth
	var rope_pts: Array[Vector3] = [
		_snap_to_floor(Vector3(-3.3 * s, 10.6, 28.4)),
		_snap_to_floor(Vector3(-2.6 * s, 10.6, 25.8)),
		_snap_to_floor(Vector3(-1.3 * s, 10.7, 23.2)),
	]
	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.045
	post_mesh.bottom_radius = 0.055
	post_mesh.height = 1.15
	for i in range(rope_pts.size()):
		var rp := rope_pts[i]
		var post := MeshInstance3D.new()
		post.mesh = post_mesh
		post.material_override = mat_wood
		post.position = rp + Vector3(0.0, 0.50, 0.0)
		post.rotation.z = _rng.randf_range(-0.08, 0.08)
		root.add_child(post)
		if i < rope_pts.size() - 1:
			_add_sag_rope(root, rp + Vector3(0.0, 0.92, 0.0), rope_pts[i + 1] + Vector3(0.0, 0.92, 0.0), 0.22, mat_rope)

	# Weathered wooden expedition signs framing the approach & cave mouth!
	# 1) Main trailhead sign facing the player right ahead of spawn
	var s1_pos := _snap_to_floor(Vector3(-2.1 * s, 10.8, 25.0))
	_build_wood_sign(
		root, s1_pos, Vector3(0.0, 0.22 * s, 0.0), 1.62, 0.86,
		["CENOTE OBSCURA", "NO RETURN PAST", "THE DARK SUMP"],
		Color(0.95, 0.78, 0.42), true, mat_wood
	)
	# 2) Creepy crooked warning sign right beside the spiral cave entrance!
	var s2_pos := _snap_to_floor(Vector3(2.4 * s, 10.8, 23.8))
	_build_wood_sign(
		root, s2_pos, Vector3(0.05, -0.35 * s, -0.09 * s), 1.38, 0.76,
		["! DANGER !", "TURN BACK", "DIVERS LOST"],
		Color(1.0, 0.34, 0.26), true, mat_wood
	)
	# 3) Low wooden arrow marker pointing right into the mouth opening
	var s3_pos := _snap_to_floor(Vector3(0.6 * s, 10.8, 23.0))
	_build_wood_sign(
		root, s3_pos, Vector3(0.0, -0.15 * s, 0.07 * s), 1.05, 0.44,
		["RESCUE LINE IN"],
		Color(0.88, 0.92, 0.86), false, mat_wood
	)


static func make_realistic_flame(flame_shader: Shader, spark_tex: Texture2D, card_size: Vector2, time_off: float, intensity: float = 2.6, with_sparks: bool = true) -> Node3D:
	"""Crossed 3-card procedural flickering fire flame with optional rising orange ember sparks."""
	var holder := Node3D.new()
	var mat := ShaderMaterial.new()
	mat.shader = flame_shader
	mat.set_shader_parameter("time_offset", time_off)
	mat.set_shader_parameter("intensity", intensity)

	var qm := QuadMesh.new()
	qm.size = card_size
	for ang_deg in [0.0, 60.0, 120.0]:
		var card := MeshInstance3D.new()
		card.mesh = qm
		card.material_override = mat
		card.position = Vector3(0.0, card_size.y * 0.42, 0.0)
		card.rotation_degrees = Vector3(0.0, ang_deg, 0.0)
		card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(card)

	if with_sparks:
		var sparks := GPUParticles3D.new()
		sparks.amount = 14
		sparks.lifetime = 1.45
		sparks.preprocess = 0.6
		sparks.position = Vector3(0.0, card_size.y * 0.48, 0.0)
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		pm.emission_sphere_radius = card_size.x * 0.22
		pm.direction = Vector3(0.0, 1.0, 0.0)
		pm.spread = 22.0
		pm.gravity = Vector3(0.0, 0.42, 0.0)
		pm.initial_velocity_min = 0.35
		pm.initial_velocity_max = 0.85
		pm.scale_min = 0.55
		pm.scale_max = 1.25
		pm.color = Color(1.0, 0.56, 0.14, 0.92)
		sparks.process_material = pm

		var sm := StandardMaterial3D.new()
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		sm.albedo_texture = spark_tex
		sm.albedo_color = Color(1.0, 0.62, 0.18, 0.95)
		var sqm := QuadMesh.new()
		sqm.size = Vector2(0.036, 0.036)
		sqm.material = sm
		sparks.draw_pass_1 = sqm
		holder.add_child(sparks)
	return holder


func _snap_to_floor(approx: Vector3) -> Vector3:
	var hit := _sdf.ray_to_surface(approx + Vector3(0.0, 3.0, 0.0), Vector3.DOWN, 8.0, 0.25)
	if hit["hit"]:
		return hit["pos"]
	return approx


func _add_sag_rope(parent: Node3D, a: Vector3, b: Vector3, sag: float, mat: Material) -> void:
	var segs := 6
	for i in range(segs):
		var t0 := float(i) / float(segs)
		var t1 := float(i + 1) / float(segs)
		var p0 := a.lerp(b, t0) - Vector3(0.0, sin(t0 * PI) * sag, 0.0)
		var p1 := a.lerp(b, t1) - Vector3(0.0, sin(t1 * PI) * sag, 0.0)
		var mid := (p0 + p1) * 0.5
		var seg := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.022
		cm.bottom_radius = 0.022
		cm.height = p0.distance_to(p1) + 0.02
		seg.mesh = cm
		seg.material_override = mat
		seg.position = mid
		var dir := (p1 - p0).normalized()
		var up := Vector3.UP if absf(dir.y) < 0.92 else Vector3.RIGHT
		seg.look_at_from_position(mid, p1, up)
		seg.rotate_object_local(Vector3.RIGHT, PI * 0.5)
		parent.add_child(seg)


func _build_wood_sign(parent: Node3D, ground_pos: Vector3, rot_rad: Vector3, board_w: float, board_h: float, lines: Array, ink_col: Color, warn_icon: bool, mat_wood: Material) -> void:
	var sign_root := Node3D.new()
	sign_root.position = ground_pos
	sign_root.rotation = rot_rad
	parent.add_child(sign_root)

	var post_h := 1.55 if board_h > 0.6 else 1.05
	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.048
	post_mesh.bottom_radius = 0.056
	post_mesh.height = post_h
	var post := MeshInstance3D.new()
	post.mesh = post_mesh
	post.material_override = mat_wood
	post.position.y = post_h * 0.48
	sign_root.add_child(post)

	# Slightly organic crooked plank built via SurfaceTool (no BoxMesh!)
	var plank := _make_plank_mesh(board_w, board_h, 0.055)
	var plank_tex := _make_sign_texture(512, int(round(512.0 * (board_h / board_w))), lines, ink_col, warn_icon)
	var plank_mat := StandardMaterial3D.new()
	plank_mat.albedo_texture = plank_tex
	plank_mat.roughness = 0.92
	plank_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED

	var board := MeshInstance3D.new()
	board.mesh = plank
	board.material_override = mat_wood
	board.position = Vector3(0.0, post_h * 0.88, 0.03)
	sign_root.add_child(board)

	# Painted sign face facing +Z (toward spawning player!)
	var face := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(board_w * 0.96, board_h * 0.92)
	face.mesh = qm
	face.material_override = plank_mat
	face.position = Vector3(0.0, post_h * 0.88, 0.062)
	sign_root.add_child(face)


func _make_plank_mesh(w: float, h: float, d: float) -> ArrayMesh:
	var hw := w * 0.5
	var hh := h * 0.5
	var hd := d * 0.5
	var corners := [
		Vector3(-hw, -hh, hd), Vector3(hw, -hh, hd), Vector3(hw, hh, hd), Vector3(-hw, hh, hd),
		Vector3(-hw, -hh, -hd), Vector3(hw, -hh, -hd), Vector3(hw, hh, -hd), Vector3(-hw, hh, -hd),
	]
	var quads := [
		[0, 1, 2, 3], [5, 4, 7, 6], [4, 0, 3, 7], [1, 5, 6, 2], [3, 2, 6, 7], [4, 5, 1, 0],
	]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q in quads:
		var v0: Vector3 = corners[q[0]]
		var v1: Vector3 = corners[q[1]]
		var v2: Vector3 = corners[q[2]]
		var v3: Vector3 = corners[q[3]]
		st.add_vertex(v0); st.add_vertex(v1); st.add_vertex(v2)
		st.add_vertex(v0); st.add_vertex(v2); st.add_vertex(v3)
	st.generate_normals()
	return st.commit()


func _make_sign_texture(tw: int, th: int, lines: Array, ink_col: Color, warn_icon: bool) -> ImageTexture:
	var img := Image.create(tw, th, false, Image.FORMAT_RGBA8)
	# Dark weathered cedar plank background with horizontal wood grain
	for y in range(th):
		var grain := 0.84 + 0.16 * sin(float(y) * 0.28 + sin(float(y) * 0.05) * 3.0)
		var border := 1.0 - 0.35 * (1.0 if (y < 6 or y > th - 7) else 0.0)
		for x in range(tw):
			var vx := 0.90 + 0.10 * sin(float(x) * 0.03 + float(y) * 0.08)
			var b := border * (0.72 if (x < 6 or x > tw - 7) else 1.0)
			var shade := grain * vx * b
			img.set_pixel(x, y, Color(0.17 * shade, 0.115 * shade, 0.072 * shade, 1.0))

	# Hand-painted warning border rule
	var rule_col := Color(ink_col.r, ink_col.g, ink_col.b, 0.55)
	for x in range(18, tw - 18):
		_blend_px(img, x, 16, rule_col)
		_blend_px(img, x, th - 17, rule_col)

	var line_count := lines.size()
	var top_pad := int(th * (0.20 if line_count >= 3 else 0.32))
	var usable_h := th - top_pad * 2
	var step_y := float(usable_h) / maxf(float(line_count), 1.0)
	var ch_h := minf(step_y * 0.72, th * 0.42)
	var ch_w := ch_h * 0.62
	# Clamp glyph width to the longest line so no sign text ever clips past the plank border!
	var max_len := 1
	for lt in lines:
		max_len = maxi(max_len, (lt as String).length())
	var max_cw := float(tw - 60) / (float(max_len) * 1.18)
	if ch_w > max_cw:
		ch_w = max_cw
		ch_h = ch_w / 0.62

	for i in range(line_count):
		var txt: String = lines[i]
		var total_w := float(txt.length()) * ch_w * 1.18
		var sx := (float(tw) - total_w) * 0.5
		var sy := float(top_pad) + float(i) * step_y + (step_y - ch_h) * 0.5
		_draw_chalk_text(img, txt, sx, sy, ch_w, ch_h, Color(ink_col.r, ink_col.g, ink_col.b, 0.94), 3.6, 0.65)

	if warn_icon:
		# Small rustic nails in the corners
		for nx in [26, tw - 26]:
			for ny in [26, th - 26]:
				_draw_dot(img, nx, ny, 4.0, Color(0.08, 0.08, 0.09, 0.95))

	return ImageTexture.create_from_image(img)


# ==============================================================================
# 2B. OUTSIDE DESTINATION SIGNPOST ROW (DIRECT BIOME / RANDOM TELEPORT)
# ==============================================================================
func _build_survey_post(_seed_val: int) -> void:
	"""Fanned cluster of weathered destination signposts in the clearing leading to fresh unique biome seeds."""
	site_posts.clear()
	survey_post_pos = Vector3.ZERO
	var s := _sdf.spiral_sign

	var root := Node3D.new()
	root.name = "DestinationSignposts"
	add_child(root)

	var mat_wood := StandardMaterial3D.new()
	mat_wood.albedo_color = Color(0.24, 0.16, 0.10)
	mat_wood.roughness = 0.92
	var mat_brass := StandardMaterial3D.new()
	mat_brass.albedo_color = Color(0.62, 0.50, 0.28)
	mat_brass.metallic = 0.72
	mat_brass.roughness = 0.42

	# 6 distinct destination posts fanned cleanly along the open side of the clearing (zero overlap with cave mouth!)
	var destinations := [
		{"name": "GLACIAL RIFT", "arch": CaveTheme.Archetype.GLACIAL_FRACTURE, "rand": false, "col": Color(0.46, 0.88, 1.0), "pos": Vector3(4.3 * s, 11.2, 26.2), "yaw": -0.58 * s},
		{"name": "CRIMSON VEIN", "arch": CaveTheme.Archetype.CRIMSON_IRONSTONE, "rand": false, "col": Color(1.0, 0.42, 0.28), "pos": Vector3(5.6 * s, 11.2, 27.6), "yaw": -0.82 * s},
		{"name": "JADE GROTTO", "arch": CaveTheme.Archetype.JADE_THERMAL, "rand": false, "col": Color(0.22, 0.96, 0.64), "pos": Vector3(5.8 * s, 11.2, 29.5), "yaw": -1.10 * s},
		{"name": "VIOLET GEODE", "arch": CaveTheme.Archetype.VIOLET_GEODE, "rand": false, "col": Color(0.76, 0.46, 1.0), "pos": Vector3(-4.5 * s, 11.2, 26.8), "yaw": 0.60 * s},
		{"name": "OPAL TRENCH", "arch": CaveTheme.Archetype.OPAL_TRENCH, "rand": false, "col": Color(0.64, 0.98, 0.92), "pos": Vector3(-5.6 * s, 11.2, 28.5), "yaw": 0.92 * s},
		{"name": "UNKNOWN ABYSS", "arch": -1, "rand": true, "col": Color(0.95, 0.88, 0.64), "pos": Vector3(-5.2 * s, 11.2, 30.6), "yaw": 1.24 * s},
	]

	var post_m := CylinderMesh.new()
	post_m.top_radius = 0.056
	post_m.bottom_radius = 0.072
	post_m.height = 1.44
	var rim_m := CylinderMesh.new()
	rim_m.top_radius = 0.105
	rim_m.bottom_radius = 0.090
	rim_m.height = 0.06
	var dial_m := CylinderMesh.new()
	dial_m.top_radius = 0.078
	dial_m.bottom_radius = 0.078
	dial_m.height = 0.025

	for d in destinations:
		var p := _snap_to_floor(d["pos"])
		var col: Color = d["col"]
		site_posts.append({
			"name": d["name"],
			"archetype": int(d["arch"]),
			"is_random": bool(d["rand"]),
			"col": col,
			"pos": p,
		})

		var node := Node3D.new()
		node.position = p
		node.rotation.y = float(d["yaw"])
		root.add_child(node)

		var post := MeshInstance3D.new()
		post.mesh = post_m
		post.material_override = mat_wood
		post.position.y = 0.70
		node.add_child(post)

		var rim := MeshInstance3D.new()
		rim.mesh = rim_m
		rim.material_override = mat_brass
		rim.position.y = 1.42
		node.add_child(rim)

		# Subtle biome-colored top marker gem/dial
		var dmat := StandardMaterial3D.new()
		dmat.albedo_color = col
		dmat.emission_enabled = true
		dmat.emission = col
		dmat.emission_energy_multiplier = 1.5
		var dial := MeshInstance3D.new()
		dial.mesh = dial_m
		dial.material_override = dmat
		dial.position.y = 1.46
		node.add_child(dial)

		var plank := _make_plank_mesh(1.26, 0.48, 0.05)
		var board := MeshInstance3D.new()
		board.mesh = plank
		board.material_override = mat_wood
		board.position = Vector3(0.0, 1.08, 0.065)
		node.add_child(board)

		var sub_lbl := "RANDOM SEED" if bool(d["rand"]) else "NEW SEED"
		var tex := _make_sign_texture(512, 196, [d["name"], sub_lbl], col, false)
		var fmat := StandardMaterial3D.new()
		fmat.albedo_texture = tex
		fmat.roughness = 0.90
		fmat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		var face := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(1.20, 0.42)
		face.mesh = qm
		face.material_override = fmat
		face.position = Vector3(0.0, 1.08, 0.095)
		node.add_child(face)


func update_survey_plate(_seed_val: int, _biome_name: String) -> void:
	pass


# ==============================================================================
# 2C. INSIDE CENOTE LEDGE: GEAR RACK (DIFFICULTY) & FLARE REFILL CRATE
# ==============================================================================
func _build_dive_gear_camp() -> void:
	"""Base-camp staging on the dry cenote ledge right before your first dive: 3 scuba rigs + flare refill crate."""
	gear_stations.clear()
	var s := _sdf.spiral_sign
	var camp := Node3D.new()
	camp.name = "CenoteGearCamp"
	add_child(camp)

	var mat_wood := StandardMaterial3D.new()
	mat_wood.albedo_color = Color(0.24, 0.16, 0.10)
	mat_wood.roughness = 0.92
	var mat_iron := StandardMaterial3D.new()
	mat_iron.albedo_color = Color(0.18, 0.20, 0.22)
	mat_iron.metallic = 0.72
	mat_iron.roughness = 0.46

	# Subtle warm campfire torch neatly between the rig rack and the open flare crate!
	var camp_torch_p := _snap_to_floor(Vector3(0.55 * s, 3.8, 10.9))
	var ct_node := Node3D.new()
	ct_node.position = camp_torch_p
	camp.add_child(ct_node)
	var ct_pole := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.045; cm.bottom_radius = 0.062; cm.height = 1.65
	ct_pole.mesh = cm
	ct_pole.material_override = mat_wood
	ct_pole.position.y = 0.78
	ct_node.add_child(ct_pole)
	var flame_sh := load("res://shaders/torch_flame.gdshader") as Shader
	var spark_tx := PropMeshes.make_soft_dot_texture(16, 0.18)
	var ct_fl := make_realistic_flame(flame_sh, spark_tx, Vector2(0.30, 0.50), _rng.randf_range(0.0, 50.0), 2.5, true)
	ct_fl.position.y = 1.64
	ct_node.add_child(ct_fl)
	var ct_l := OmniLight3D.new()
	ct_l.light_color = Color(1.0, 0.58, 0.20)
	ct_l.light_energy = 2.8
	ct_l.omni_range = 12.5
	ct_l.position.y = 1.92
	ct_node.add_child(ct_l)
	_torches.append({"light": ct_l, "flame": ct_fl, "base": 2.8, "phase": _rng.randf_range(0.0, TAU)})

	# 3 Physical Scuba Rig Stands (difficulty selector!) arranged along the dry rock shelf overlooking the water
	var rigs := [
		{"id": 0, "name": "EXPLORER", "desc": "Twin Cyan · Extra O2 & Flares", "col": Color(0.22, 0.72, 0.78), "twin": true, "ox": -3.1 * s, "oz": 10.6},
		{"id": 1, "name": "DIVER", "desc": "Standard Yellow · Balanced", "col": Color(0.86, 0.62, 0.14), "twin": true, "ox": -1.7 * s, "oz": 10.1},
		{"id": 2, "name": "ABYSSAL", "desc": "Single Slim · Less O2 & Scarce Flares", "col": Color(0.20, 0.22, 0.26), "twin": false, "ox": -0.3 * s, "oz": 9.8},
	]
	for rc in rigs:
		var rp := _snap_to_floor(Vector3(float(rc["ox"]), 4.0, float(rc["oz"])))
		gear_stations.append({
			"id": int(rc["id"]),
			"name": rc["name"],
			"desc": rc["desc"],
			"pos": rp,
		})
		var rn := Node3D.new()
		rn.position = rp
		rn.rotation.y = 0.35 * s
		camp.add_child(rn)

		# Wooden stand cradle (two posts + crossbar, zero BoxMesh)
		for sx: float in [-0.24, 0.24]:
			var st_m := CylinderMesh.new()
			st_m.top_radius = 0.028; st_m.bottom_radius = 0.036; st_m.height = 0.88
			var st := MeshInstance3D.new()
			st.mesh = st_m
			st.material_override = mat_wood
			st.position = Vector3(sx, 0.42, 0.0)
			rn.add_child(st)
		var bar := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.024; bm.bottom_radius = 0.024; bm.height = 0.56
		bar.mesh = bm
		bar.material_override = mat_wood
		bar.position = Vector3(0.0, 0.72, 0.0)
		bar.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		rn.add_child(bar)

		# Physical scuba tank(s) matching the diver model!
		var tmat := StandardMaterial3D.new()
		tmat.albedo_color = rc["col"]
		tmat.roughness = 0.46
		tmat.metallic = 0.16
		var txs: Array = [-0.105, 0.105] if bool(rc["twin"]) else [0.0]
		for tx in txs:
			var tm := CapsuleMesh.new()
			tm.radius = 0.088 if bool(rc["twin"]) else 0.076
			tm.height = 0.54 if bool(rc["twin"]) else 0.48
			var t := MeshInstance3D.new()
			t.mesh = tm
			t.material_override = tmat
			t.position = Vector3(float(tx), 0.56, 0.08)
			rn.add_child(t)
			var vm := CylinderMesh.new()
			vm.top_radius = 0.024; vm.bottom_radius = 0.030; vm.height = 0.09
			var v := MeshInstance3D.new()
			v.mesh = vm
			v.material_override = mat_iron
			v.position = Vector3(float(tx), 0.86, 0.08)
			rn.add_child(v)

		# Compact label plaque in front of the rig stand
		var pl := _make_plank_mesh(0.76, 0.28, 0.03)
		var pb := MeshInstance3D.new()
		pb.mesh = pl
		pb.material_override = mat_wood
		pb.position = Vector3(0.0, 0.22, 0.22)
		pb.rotation_degrees = Vector3(-18.0, 0.0, 0.0)
		rn.add_child(pb)
		var ptex := _make_sign_texture(384, 140, [rc["name"]], Color(0.95, 0.90, 0.78) if int(rc["id"]) != 2 else Color(1.0, 0.40, 0.34), false)
		var pmat := StandardMaterial3D.new()
		pmat.albedo_texture = ptex
		pmat.roughness = 0.92
		var pface := MeshInstance3D.new()
		var pq := QuadMesh.new()
		pq.size = Vector2(0.72, 0.24)
		pface.mesh = pq
		pface.material_override = pmat
		pface.position = Vector3(0.0, 0.228, 0.242)
		pface.rotation_degrees = Vector3(-18.0, 0.0, 0.0)
		rn.add_child(pface)

	# Open Flare Supply Crate right beside the rig rack (press E / Touchpad to refill ALL tiers incl. Blue XL!)
	var cp := _snap_to_floor(Vector3(1.15 * s, 4.0, 9.6))
	flare_crate_pos = cp
	var crate := Node3D.new()
	crate.position = cp
	crate.rotation.y = -0.22 * s
	camp.add_child(crate)

	# Crafted open wooden supply tray using _make_plank_mesh (zero BoxMesh)
	var floor_p := MeshInstance3D.new()
	floor_p.mesh = _make_plank_mesh(0.92, 0.06, 0.56)
	floor_p.material_override = mat_wood
	floor_p.position.y = 0.08
	crate.add_child(floor_p)
	for sz: float in [-0.26, 0.26]:
		var wall := MeshInstance3D.new()
		wall.mesh = _make_plank_mesh(0.92, 0.26, 0.05)
		wall.material_override = mat_wood
		wall.position = Vector3(0.0, 0.20, sz)
		crate.add_child(wall)
	for sx: float in [-0.44, 0.44]:
		var end_w := MeshInstance3D.new()
		end_w.mesh = _make_plank_mesh(0.05, 0.26, 0.56)
		end_w.material_override = mat_wood
		end_w.position = Vector3(sx, 0.20, 0.0)
		crate.add_child(end_w)

	# Real glowing miniature flare bundle resting inside the crate (all 4 tiers visible!)
	var sample_defs := [
		{"col": Color(0.62, 0.82, 1.0), "r": 0.050, "h": 0.40, "x": -0.28, "e": 5.5},
		{"col": Color(0.14, 1.0, 0.80), "r": 0.042, "h": 0.34, "x": -0.10, "e": 4.5},
		{"col": Color(1.0, 0.62, 0.16), "r": 0.034, "h": 0.26, "x": 0.08, "e": 3.5},
		{"col": Color(1.0, 0.34, 0.72), "r": 0.025, "h": 0.18, "x": 0.24, "e": 3.0},
	]
	for sd in sample_defs:
		var gm := CylinderMesh.new()
		gm.top_radius = float(sd["r"]); gm.bottom_radius = float(sd["r"]); gm.height = float(sd["h"])
		var gmat := StandardMaterial3D.new()
		gmat.albedo_color = sd["col"]
		gmat.emission_enabled = true
		gmat.emission = sd["col"]
		gmat.emission_energy_multiplier = float(sd["e"])
		var gmi := MeshInstance3D.new()
		gmi.mesh = gm
		gmi.material_override = gmat
		gmi.position = Vector3(float(sd["x"]), 0.26, 0.0)
		gmi.rotation_degrees = Vector3(16.0, 0.0, _rng.randf_range(-12.0, 12.0))
		crate.add_child(gmi)
	var cl := OmniLight3D.new()
	cl.light_color = Color(0.55, 0.88, 1.0)
	cl.light_energy = 1.6
	cl.omni_range = 4.6
	cl.position.y = 0.52
	crate.add_child(cl)


# ==============================================================================
# 3. EERIE CHALK DRAWINGS & HORROR TEXT ON CAVE WALLS (ZERO SELF-EMISSION!)
# ==============================================================================
func _build_wall_chalk() -> void:
	"""Scratches ghostly chalk warnings, arrows, tallies, skulls & frantic handprints onto real SDF cave walls."""
	var root := Node3D.new()
	root.name = "WallChalkGraffiti"
	add_child(root)

	var messages := [
		{"txt": "DANGER AHEAD", "sub": "", "draw": "arrow_right", "col": Color(0.92, 0.90, 0.84)},
		{"txt": "DEATH ABYSS BELOW", "sub": "", "draw": "skull", "col": Color(0.94, 0.92, 0.88)},
		{"txt": "HELP!", "sub": "PLEASE", "draw": "scratch", "col": Color(0.96, 0.94, 0.90)},
		{"txt": "I'M LOST!", "sub": "NO WAY OUT", "draw": "tally", "col": Color(0.92, 0.90, 0.84)},
		{"txt": "I WAS HERE", "sub": "", "draw": "tally", "col": Color(0.88, 0.88, 0.82)},
		{"txt": "TURN BACK", "sub": "", "draw": "x", "col": Color(0.92, 0.36, 0.30)},
		{"txt": "TOO DEEP", "sub": "NO AIR", "draw": "spiral", "col": Color(0.90, 0.88, 0.82)},
		{"txt": "WHO TAPPED?", "sub": "", "draw": "scratch", "col": Color(0.94, 0.92, 0.88)},
		{"txt": "DON'T LOOK UP", "sub": "", "draw": "eye", "col": Color(0.92, 0.90, 0.84)},
		{"txt": "STAY ON LINE", "sub": "", "draw": "arrow_down", "col": Color(0.88, 0.86, 0.80)},
		{"txt": "NOT ALONE", "sub": "", "draw": "skull", "col": Color(0.94, 0.38, 0.32)},
	]

	# A. Guaranteed dramatic chalk graffiti right on the entrance cliff wall & inside the spiral tunnel!
	var s := _sdf.spiral_sign
	_place_chalk_ray(root, Vector3(0.0, 13.0, 25.4), Vector3(0.08 * s, 0.05, -1.0).normalized(), 8.5, "DANGER AHEAD", "", "arrow_right", Color(0.95, 0.92, 0.86), 1.85, 0.86)
	_place_chalk_ray(root, Vector3(0.0, 12.1, 24.4), Vector3(0.55 * s, -0.02, -1.0).normalized(), 8.0, "TURN BACK", "", "skull", Color(0.94, 0.36, 0.30), 1.72, 0.84)
	# Inside long spiral mouth walls (extra warnings along the deeper descent!)
	for ei in [1, 3, 5, 7, 9]:
		if ei >= _sdf.entrance_pts.size():
			break
		var ep: Vector3 = _sdf.entrance_pts[ei]
		var side_dir := Vector3(-s if ei % 2 == 0 else s, 0.08, -0.35).normalized()
		var pick: Dictionary = messages[(ei * 2 + _rng.randi_range(0, 1)) % messages.size()]
		_place_chalk_ray(root, ep + Vector3(0.0, 0.25, 0.0), side_dir, 6.0, pick["txt"], pick["sub"], pick["draw"], pick["col"], 1.95, 0.92)

	# B. Dry entrance chambers (richly eerie — shines dramatically under torches & headlamp!)
	for di in range(_sdf.dry_caverns.size()):
		var dc: Dictionary = _sdf.dry_caverns[di]
		var c: Vector3 = dc["center"]
		var rr: float = maxf(dc["radii"].x, dc["radii"].z)
		var count := _rng.randi_range(2, 3)
		for ci in range(count):
			var ang := _rng.randf_range(0.0, TAU)
			var dir := Vector3(cos(ang), _rng.randf_range(-0.14, 0.12), sin(ang)).normalized()
			var msg: Dictionary = messages[(di * 3 + ci + _rng.randi_range(0, 3)) % messages.size()]
			_place_chalk_ray(root, Vector3(c.x, maxf(c.y - 0.8, 3.0), c.z), dir, rr + 5.0, msg["txt"], msg["sub"], msg["draw"], msg["col"], _rng.randf_range(1.75, 2.45), _rng.randf_range(0.88, 1.15))

	# C. A few eerie chalk drawings & faded white grease-pencil messages deep underwater in the cenote, column hall & great caverns!
	var deep_anchors: Array[Vector3] = [
		Vector3(0.0, -4.5, 0.0),
		_sdf.column_world,
		_sdf.bio_world,
	]
	for vc in _sdf.vast_caverns:
		deep_anchors.append(vc["center"])
	for ai in range(deep_anchors.size()):
		var ac: Vector3 = deep_anchors[ai]
		var count := 2 if ai < 3 else 3
		for ci in range(count):
			var ang := _rng.randf_range(0.0, TAU)
			var dir := Vector3(cos(ang), _rng.randf_range(-0.18, 0.12), sin(ang)).normalized()
			var msg: Dictionary = messages[_rng.randi_range(0, messages.size() - 1)]
			# Faded ghostly white/pale-blue chalk underwater so it looks aged beneath the surface
			var col := Color(0.82, 0.88, 0.90) if _rng.randf() < 0.78 else Color(0.88, 0.38, 0.34)
			_place_chalk_ray(root, ac, dir, 22.0, msg["txt"], msg["sub"], msg["draw"], col, _rng.randf_range(2.2, 3.1), _rng.randf_range(1.05, 1.4))


func _place_chalk_ray(parent: Node3D, origin: Vector3, dir: Vector3, max_d: float, txt: String, sub: String, draw_kind: String, col: Color, w_m: float, h_m: float) -> void:
	if _sdf.evaluate(origin) >= -0.25:
		return
	var hit := _sdf.ray_to_surface(origin, dir, max_d, 0.28)
	if not hit["hit"]:
		return
	var hp: Vector3 = hit["pos"]
	var hn: Vector3 = hit["normal"]
	# Mount strictly on readable walls (not flat floors or ceilings)
	if absf(hn.y) > 0.65:
		return

	var tex := _make_chalk_texture(512, 240, txt, sub, draw_kind, col)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.98
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	# Zero emission — completely invisible in pitch darkness until your headlamp/torch/glowstick hits it!

	var qm := QuadMesh.new()
	qm.size = Vector2(w_m, h_m)
	var mi := MeshInstance3D.new()
	mi.mesh = qm
	mi.material_override = mat
	mi.position = hp + hn * 0.32
	# Orient front face (+Z) outward along the wall normal toward the cave interior
	var flat_n := Vector3(hn.x, hn.y * 0.25, hn.z).normalized()
	if flat_n.length_squared() < 0.01:
		flat_n = Vector3.BACK
	mi.look_at_from_position(mi.position, mi.position - flat_n, Vector3.UP)
	mi.rotate_object_local(Vector3.FORWARD, _rng.randf_range(-0.11, 0.11))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _make_chalk_texture(tw: int, th: int, txt: String, sub: String, draw_kind: String, col: Color) -> ImageTexture:
	var img := Image.create(tw, th, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))

	# Draw optional chalk doodle on the left or right side
	match draw_kind:
		"skull":
			_draw_chalk_skull(img, 76.0, 118.0, 42.0, col)
		"tally":
			_draw_chalk_tallies(img, 36.0, 152.0, col)
		"scratch":
			_draw_chalk_scratches(img, 46.0, 56.0, col)
		"arrow_right":
			_draw_chalk_arrow(img, 392.0, 120.0, 488.0, 120.0, col)
		"arrow_down":
			_draw_chalk_arrow(img, 444.0, 58.0, 444.0, 190.0, col)
		"spiral":
			_draw_chalk_spiral(img, 78.0, 120.0, 44.0, col)
		"eye":
			_draw_chalk_eye(img, 78.0, 120.0, col)
		"x":
			_draw_chalk_line(img, 36.0, 62.0, 112.0, 174.0, col, 5.5, 2.2)
			_draw_chalk_line(img, 112.0, 62.0, 36.0, 174.0, col, 5.5, 2.2)

	var text_left := 132.0 if draw_kind in ["skull", "tally", "scratch", "spiral", "eye", "x"] else 24.0
	var text_right := 378.0 if draw_kind in ["arrow_right", "arrow_down"] else float(tw - 24)
	var avail_w := text_right - text_left

	var ch_h := 66.0 if sub == "" else 54.0
	var ch_w := minf(ch_h * 0.54, avail_w / maxf(float(txt.length()) * 1.18, 1.0))
	ch_h = maxf(ch_w / 0.54, 34.0)
	var start_x := text_left + (avail_w - float(txt.length()) * ch_w * 1.18) * 0.5
	var start_y := (float(th) - ch_h) * (0.48 if sub == "" else 0.30)
	_draw_chalk_text(img, txt, start_x, start_y, ch_w, ch_h, col, 4.4, 2.1)

	if sub != "":
		var sw := minf(22.0, avail_w / maxf(float(sub.length()) * 1.18, 1.0))
		var sh := sw / 0.54
		var sx2 := text_left + (avail_w - float(sub.length()) * sw * 1.18) * 0.5
		_draw_chalk_text(img, sub, sx2, start_y + ch_h + 20.0, sw, sh, Color(col.r, col.g, col.b, col.a * 0.80), 3.0, 1.6)

	return ImageTexture.create_from_image(img)


func _draw_chalk_text(img: Image, txt: String, sx: float, sy: float, cw: float, ch: float, col: Color, thickness: float, jitter: float) -> void:
	var x := sx
	var upper := txt.to_upper()
	for i in range(upper.length()):
		var ch_str := upper.substr(i, 1)
		if ch_str != " " and GLYPHS.has(ch_str):
			var dy := _rng.randf_range(-jitter * 2.5, jitter * 2.5)
			var strokes: Array = GLYPHS[ch_str]
			for poly in strokes:
				for pi in range(poly.size() - 1):
					var p0: Array = poly[pi]
					var p1: Array = poly[pi + 1]
					_draw_chalk_line(
						img,
						x + float(p0[0]) * cw, sy + float(p0[1]) * ch + dy,
						x + float(p1[0]) * cw, sy + float(p1[1]) * ch + dy,
						col, thickness, jitter
					)
		x += cw * 1.18


func _draw_chalk_line(img: Image, x0: float, y0: float, x1: float, y1: float, col: Color, thickness: float, jitter: float) -> void:
	var dx := x1 - x0
	var dy := y1 - y0
	var dist := sqrt(dx * dx + dy * dy)
	var steps := maxi(int(dist * 1.6), 2)
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var px := x0 + dx * t + _rng.randf_range(-jitter, jitter)
		var py := y0 + dy * t + _rng.randf_range(-jitter, jitter)
		# Chalk skip / grainy rock dropout effect
		if _rng.randf() < 0.14:
			continue
		var r := thickness * _rng.randf_range(0.50, 0.95)
		var a := col.a * _rng.randf_range(0.55, 1.0)
		_draw_dot(img, int(round(px)), int(round(py)), r, Color(col.r, col.g, col.b, a))
		if _rng.randf() < 0.25:
			# Subtle chalk dust halo speck
			_draw_dot(img, int(round(px + _rng.randf_range(-4.0, 4.0))), int(round(py + _rng.randf_range(-4.0, 4.0))), 1.2, Color(col.r, col.g, col.b, a * 0.45))


func _draw_chalk_skull(img: Image, cx: float, cy: float, r: float, col: Color) -> void:
	var segs := 16
	for i in range(segs):
		var a0 := float(i) / float(segs) * TAU
		var a1 := float(i + 1) / float(segs) * TAU
		_draw_chalk_line(img, cx + cos(a0) * r * 0.85, cy - 8.0 + sin(a0) * r, cx + cos(a1) * r * 0.85, cy - 8.0 + sin(a1) * r, col, 4.0, 1.6)
	# Hollow eyes & teeth
	_draw_dot(img, int(cx - r * 0.34), int(cy - 10.0), 8.5, col)
	_draw_dot(img, int(cx + r * 0.34), int(cy - 10.0), 8.5, col)
	_draw_chalk_line(img, cx - 14.0, cy + 22.0, cx + 14.0, cy + 22.0, col, 3.2, 1.2)
	for tx in [-10.0, 0.0, 10.0]:
		_draw_chalk_line(img, cx + tx, cy + 16.0, cx + tx, cy + 32.0, col, 2.6, 1.0)


func _draw_chalk_tallies(img: Image, sx: float, sy: float, col: Color) -> void:
	for i in range(4):
		var xx := sx + float(i) * 16.0
		_draw_chalk_line(img, xx, sy - 62.0, xx + _rng.randf_range(-4.0, 4.0), sy + 6.0, col, 4.2, 1.5)
	_draw_chalk_line(img, sx - 8.0, sy - 14.0, sx + 58.0, sy - 50.0, col, 4.2, 1.8)


func _draw_chalk_scratches(img: Image, sx: float, sy: float, col: Color) -> void:
	for i in range(4):
		var xx := sx + float(i) * 14.0
		_draw_chalk_line(img, xx, sy + float(i % 2) * 10.0, xx + _rng.randf_range(8.0, 18.0), sy + 112.0 + float(i) * 4.0, col, 3.6, 2.0)


func _draw_chalk_arrow(img: Image, x0: float, y0: float, x1: float, y1: float, col: Color) -> void:
	_draw_chalk_line(img, x0, y0, x1, y1, col, 5.2, 1.8)
	var ang := atan2(y1 - y0, x1 - x0)
	_draw_chalk_line(img, x1, y1, x1 - cos(ang + 0.65) * 28.0, y1 - sin(ang + 0.65) * 28.0, col, 5.0, 1.6)
	_draw_chalk_line(img, x1, y1, x1 - cos(ang - 0.65) * 28.0, y1 - sin(ang - 0.65) * 28.0, col, 5.0, 1.6)


func _draw_chalk_spiral(img: Image, cx: float, cy: float, max_r: float, col: Color) -> void:
	var prev := Vector2(cx, cy)
	for i in range(1, 34):
		var t := float(i) / 33.0
		var a := t * TAU * 2.4
		var r := t * max_r
		var cur := Vector2(cx + cos(a) * r, cy + sin(a) * r)
		_draw_chalk_line(img, prev.x, prev.y, cur.x, cur.y, col, 3.4, 1.2)
		prev = cur


func _draw_chalk_eye(img: Image, cx: float, cy: float, col: Color) -> void:
	for s_sign in [-1.0, 1.0]:
		var prev := Vector2(cx - 40.0, cy)
		for i in range(1, 13):
			var t := float(i) / 12.0
			var xx := lerpf(cx - 40.0, cx + 40.0, t)
			var yy: float = cy + float(s_sign) * sin(t * PI) * 24.0
			_draw_chalk_line(img, prev.x, prev.y, xx, yy, col, 3.6, 1.4)
			prev = Vector2(xx, yy)
	_draw_dot(img, int(cx), int(cy), 9.0, col)


func _draw_dot(img: Image, cx: int, cy: int, r: float, col: Color) -> void:
	var ir := int(ceil(r))
	var iw := img.get_width()
	var ih := img.get_height()
	for dy in range(-ir, ir + 1):
		var py := cy + dy
		if py < 0 or py >= ih:
			continue
		for dx in range(-ir, ir + 1):
			var px := cx + dx
			if px < 0 or px >= iw:
				continue
			var d := sqrt(float(dx * dx + dy * dy))
			if d <= r:
				var edge := clampf(1.0 - maxf(d - r + 1.0, 0.0), 0.0, 1.0)
				_blend_px(img, px, py, Color(col.r, col.g, col.b, col.a * edge))


func _blend_px(img: Image, x: int, y: int, src: Color) -> void:
	if x < 0 or x >= img.get_width() or y < 0 or y >= img.get_height():
		return
	var dst := img.get_pixel(x, y)
	var a := src.a + dst.a * (1.0 - src.a)
	if a <= 0.001:
		return
	var rr := (src.r * src.a + dst.r * dst.a * (1.0 - src.a)) / a
	var gg := (src.g * src.a + dst.g * dst.a * (1.0 - src.a)) / a
	var bb := (src.b * src.a + dst.b * dst.a * (1.0 - src.a)) / a
	img.set_pixel(x, y, Color(rr, gg, bb, a))
