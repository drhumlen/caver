class_name GuidelineSystem
extends Node3D
## Cave-diving safety guideline reel ("Ariadne's Thread").
## Drops reflective neon pitons connected by taut glowing guide ropes.

var _pitons: Array[Node3D] = []
var _segments: Array[MeshInstance3D] = []
var _positions: Array[Vector3] = []
var _rope_mat: StandardMaterial3D
var _piton_mat: StandardMaterial3D
var _metal_mat: StandardMaterial3D

const MAX_PITONS: int = 40


func _ready() -> void:
	_rope_mat = StandardMaterial3D.new()
	_rope_mat.albedo_color = Color(0.98, 0.92, 0.22)
	_rope_mat.emission_enabled = true
	_rope_mat.emission = Color(0.96, 0.85, 0.18)
	_rope_mat.emission_energy_multiplier = 1.8
	_rope_mat.roughness = 0.4

	_piton_mat = StandardMaterial3D.new()
	_piton_mat.albedo_color = Color(1.0, 0.72, 0.15)
	_piton_mat.emission_enabled = true
	_piton_mat.emission = Color(1.0, 0.65, 0.12)
	_piton_mat.emission_energy_multiplier = 3.2

	_metal_mat = StandardMaterial3D.new()
	_metal_mat.albedo_color = Color(0.32, 0.35, 0.38)
	_metal_mat.metallic = 0.8
	_metal_mat.roughness = 0.35


func get_count() -> int:
	return _positions.size()


func place_piton(pos: Vector3) -> int:
	if _positions.size() >= MAX_PITONS:
		return _positions.size()
	if not _positions.is_empty() and _positions.back().distance_to(pos) < 1.2:
		return _positions.size()

	var node := Node3D.new()
	node.position = pos

	var stem := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.035
	sm.bottom_radius = 0.055
	sm.height = 0.38
	stem.mesh = sm
	stem.material_override = _metal_mat
	node.add_child(stem)

	# Glowing directional cone/marker on top
	var beacon := MeshInstance3D.new()
	var bm := SphereMesh.new()
	bm.radius = 0.085
	bm.height = 0.17
	beacon.mesh = bm
	beacon.material_override = _piton_mat
	beacon.position = Vector3(0.0, 0.18, 0.0)
	node.add_child(beacon)

	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.82, 0.25)
	l.light_energy = 0.9
	l.omni_range = 4.8
	l.position = Vector3(0.0, 0.2, 0.0)
	node.add_child(l)

	add_child(node)
	_pitons.append(node)

	if not _positions.is_empty():
		var prev_pos: Vector3 = _positions.back() + Vector3(0.0, 0.18, 0.0)
		var cur_pos := pos + Vector3(0.0, 0.18, 0.0)
		_segments.append(_make_rope_segment(prev_pos, cur_pos))

	_positions.append(pos)
	return _positions.size()


func remove_last() -> int:
	if _positions.is_empty():
		return 0
	_positions.pop_back()
	var p: Node3D = _pitons.pop_back()
	if is_instance_valid(p):
		p.queue_free()
	if not _segments.is_empty():
		var s: MeshInstance3D = _segments.pop_back()
		if is_instance_valid(s):
			s.queue_free()
	return _positions.size()


func clear_all() -> void:
	for p in _pitons:
		if is_instance_valid(p):
			p.queue_free()
	for s in _segments:
		if is_instance_valid(s):
			s.queue_free()
	_pitons.clear()
	_segments.clear()
	_positions.clear()


func _make_rope_segment(a: Vector3, b: Vector3) -> MeshInstance3D:
	var length := a.distance_to(b)
	var mid := (a + b) * 0.5
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.018
	cyl.bottom_radius = 0.018
	cyl.height = length
	cyl.radial_segments = 6
	mi.mesh = cyl
	mi.material_override = _rope_mat
	mi.position = mid
	var dir := (b - a).normalized()
	if absf(dir.dot(Vector3.UP)) > 0.99:
		mi.rotation_degrees = Vector3.ZERO
	else:
		mi.quaternion = Quaternion(Vector3.UP, dir)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi
