class_name PropMeshes
extends RefCounted
## Procedural 3D mesh builders for cave dressing, glowing corals, and diving gear.


static func make_stalactite(height: float = 2.4, base_radius: float = 0.34, sides: int = 8, rings: int = 6, seed_val: int = 0) -> ArrayMesh:
	"""Tapered fluted dripstone pointing along +Y (flip vertically for stalactites)."""
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var ring_verts: Array = []
	for r in range(rings + 1):
		var t := float(r) / float(rings)
		var y := t * height
		var taper := pow(1.0 - t, 1.32)
		var ridge := 1.0 + 0.14 * sin(t * PI * 5.0 + float(seed_val) * 0.7)
		var rad := maxf(base_radius * taper * ridge, 0.015)
		var row: Array[Vector3] = []
		var wobble := Vector2(rng.randf_range(-0.04, 0.04), rng.randf_range(-0.04, 0.04)) * t
		for s in range(sides):
			var ang := (float(s) / float(sides)) * TAU
			var flute := 1.0 + 0.12 * sin(ang * 3.0 + float(seed_val))
			row.append(Vector3(cos(ang) * rad * flute + wobble.x, y, sin(ang) * rad * flute + wobble.y))
		ring_verts.append(row)

	for r in range(rings):
		var row0: Array = ring_verts[r]
		var row1: Array = ring_verts[r + 1]
		for s in range(sides):
			var sn := (s + 1) % sides
			var a: Vector3 = row0[s]
			var b: Vector3 = row0[sn]
			var c: Vector3 = row1[sn]
			var d: Vector3 = row1[s]
			st.add_vertex(a); st.add_vertex(d); st.add_vertex(c)
			st.add_vertex(a); st.add_vertex(c); st.add_vertex(b)

	st.generate_normals()
	return st.commit()


static func make_crystal_cluster(count: int = 5, scale_mul: float = 1.0, seed_val: int = 1) -> ArrayMesh:
	"""Cluster of angled hexagonal faceted crystal spires with flat-shaded crisp facets."""
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for i in range(count):
		var main := i == 0
		var h := (rng.randf_range(2.2, 3.6) if main else rng.randf_range(0.85, 2.35)) * scale_mul
		var rad := (rng.randf_range(0.28, 0.44) if main else rng.randf_range(0.14, 0.30)) * scale_mul
		var tilt_x := rng.randf_range(-0.18, 0.18) if main else rng.randf_range(-0.78, 0.78)
		var tilt_z := rng.randf_range(-0.18, 0.18) if main else rng.randf_range(-0.78, 0.78)
		var yaw := rng.randf_range(0.0, TAU)
		var offset := Vector3.ZERO if main else Vector3(cos(yaw), -0.1, sin(yaw)) * rng.randf_range(0.12, 0.45) * scale_mul

		var basis := Basis.from_euler(Vector3(tilt_x, yaw, tilt_z))
		var xform := Transform3D(basis, offset)
		var sides := 6
		var body_h := h * 0.76

		var base_ring: Array[Vector3] = []
		var shoulder_ring: Array[Vector3] = []
		for s in range(sides):
			var ang := (float(s) / float(sides)) * TAU
			var sx := cos(ang) * rad
			var sz := sin(ang) * rad
			base_ring.append(xform * Vector3(sx * 1.08, -0.25 * scale_mul, sz * 1.08))
			shoulder_ring.append(xform * Vector3(sx * 0.88, body_h, sz * 0.88))
		var tip := xform * Vector3(0.0, h, 0.0)

		for s in range(sides):
			var sn := (s + 1) % sides
			var b0 := base_ring[s]
			var b1 := base_ring[sn]
			var sh0 := shoulder_ring[s]
			var sh1 := shoulder_ring[sn]

			var fn_side := (b1 - b0).cross(sh0 - b0).normalized()
			st.set_normal(fn_side)
			st.set_uv(Vector2(float(s) / sides, 0.0)); st.add_vertex(b0)
			st.set_uv(Vector2(float(s) / sides, 0.75)); st.add_vertex(sh0)
			st.set_uv(Vector2(float(s + 1) / sides, 0.75)); st.add_vertex(sh1)

			st.set_uv(Vector2(float(s) / sides, 0.0)); st.add_vertex(b0)
			st.set_uv(Vector2(float(s + 1) / sides, 0.75)); st.add_vertex(sh1)
			st.set_uv(Vector2(float(s + 1) / sides, 0.0)); st.add_vertex(b1)

			var fn_tip := (sh1 - sh0).cross(tip - sh0).normalized()
			st.set_normal(fn_tip)
			st.set_uv(Vector2(0.0, 0.75)); st.add_vertex(sh0)
			st.set_uv(Vector2(0.5, 1.0)); st.add_vertex(tip)
			st.set_uv(Vector2(1.0, 0.75)); st.add_vertex(sh1)

	return st.commit()


static func make_mushroom_cluster(seed_val: int = 3) -> ArrayMesh:
	"""Cluster of curved glowing cave mushrooms (stalk + flared cap)."""
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var count := rng.randi_range(3, 5)
	for i in range(count):
		var h := rng.randf_range(0.32, 0.85)
		var cap_r := h * rng.randf_range(0.45, 0.68)
		var ang_o := rng.randf_range(0.0, TAU)
		var dist_o := 0.0 if i == 0 else rng.randf_range(0.16, 0.42)
		var base_p := Vector3(cos(ang_o) * dist_o, -0.05, sin(ang_o) * dist_o)
		var lean := Vector3(rng.randf_range(-0.18, 0.18), 0.0, rng.randf_range(-0.18, 0.18))
		var top_p := base_p + Vector3(lean.x, h, lean.z)

		var segs := 8
		var stalk_r0 := cap_r * 0.16
		var stalk_r1 := cap_r * 0.11
		for s in range(segs):
			var a0 := float(s) / segs * TAU
			var a1 := float(s + 1) / segs * TAU
			var d0 := Vector3(cos(a0), 0.0, sin(a0))
			var d1 := Vector3(cos(a1), 0.0, sin(a1))

			var sb0 := base_p + d0 * stalk_r0
			var sb1 := base_p + d1 * stalk_r0
			var st0 := top_p + d0 * stalk_r1
			var st1 := top_p + d1 * stalk_r1
			st.add_vertex(sb0); st.add_vertex(st0); st.add_vertex(st1)
			st.add_vertex(sb0); st.add_vertex(st1); st.add_vertex(sb1)

			var rim0 := top_p + d0 * cap_r + Vector3(0, -cap_r * 0.12, 0)
			var rim1 := top_p + d1 * cap_r + Vector3(0, -cap_r * 0.12, 0)
			var mid0 := top_p + d0 * (cap_r * 0.56) + Vector3(0, cap_r * 0.24, 0)
			var mid1 := top_p + d1 * (cap_r * 0.56) + Vector3(0, cap_r * 0.24, 0)
			var apex := top_p + Vector3(0, cap_r * 0.40, 0)

			st.add_vertex(rim0); st.add_vertex(mid0); st.add_vertex(mid1)
			st.add_vertex(rim0); st.add_vertex(mid1); st.add_vertex(rim1)
			st.add_vertex(mid0); st.add_vertex(apex); st.add_vertex(mid1)
			st.add_vertex(top_p); st.add_vertex(rim0); st.add_vertex(rim1)

	st.generate_normals()
	return st.commit()


static func make_vine_ribbon(length: float = 11.0, width: float = 0.22, seed_val: int = 5) -> ArrayMesh:
	"""Hanging organic twisting vine ribbon for the sunlit cenote opening."""
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var segs := 12
	var twist_freq := rng.randf_range(0.5, 1.3)
	var sway_x := rng.randf_range(-0.45, 0.45)
	var sway_z := rng.randf_range(-0.45, 0.45)

	for i in range(segs):
		var t0 := float(i) / segs
		var t1 := float(i + 1) / segs
		var y0 := -t0 * length
		var y1 := -t1 * length
		var w0 := width * (1.0 - t0 * 0.48) * (0.7 + 0.6 * absf(sin(t0 * 14.0 + seed_val)))
		var w1 := width * (1.0 - t1 * 0.48) * (0.7 + 0.6 * absf(sin(t1 * 14.0 + seed_val)))
		var c0 := Vector3(sin(t0 * 3.0 + seed_val) * sway_x * t0, y0, cos(t0 * 2.5 + seed_val) * sway_z * t0)
		var c1 := Vector3(sin(t1 * 3.0 + seed_val) * sway_x * t1, y1, cos(t1 * 2.5 + seed_val) * sway_z * t1)
		var side0 := Vector3(cos(t0 * PI * twist_freq), 0.0, sin(t0 * PI * twist_freq)) * w0
		var side1 := Vector3(cos(t1 * PI * twist_freq), 0.0, sin(t1 * PI * twist_freq)) * w1
		st.add_vertex(c0 - side0); st.add_vertex(c0 + side0); st.add_vertex(c1 + side1)
		st.add_vertex(c0 - side0); st.add_vertex(c1 + side1); st.add_vertex(c1 - side1)

	st.generate_normals()
	return st.commit()


static func _add_branch_tube(st: SurfaceTool, a: Vector3, b: Vector3, ra: float, rb: float, sides: int = 6) -> void:
	var dir := (b - a).normalized()
	var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT
	var side := dir.cross(up).normalized()
	var fwd := side.cross(dir).normalized()
	for s in range(sides):
		var a0 := float(s) / sides * TAU
		var a1 := float(s + 1) / sides * TAU
		var d0 := side * cos(a0) + fwd * sin(a0)
		var d1 := side * cos(a1) + fwd * sin(a1)
		var p0 := a + d0 * ra
		var p1 := a + d1 * ra
		var p2 := b + d1 * rb
		var p3 := b + d0 * rb
		st.add_vertex(p0); st.add_vertex(p3); st.add_vertex(p2)
		st.add_vertex(p0); st.add_vertex(p2); st.add_vertex(p1)


static func _recurse_staghorn(st: SurfaceTool, rng: RandomNumberGenerator, pos: Vector3, dir: Vector3, length: float, rad: float, depth: int) -> void:
	var tip := pos + dir * length
	var end_r := rad * (0.62 if depth > 0 else 0.28)
	_add_branch_tube(st, pos, tip, rad, end_r, 5)
	if depth <= 0:
		return
	var kids := 2 if depth == 1 else rng.randi_range(2, 3)
	for i in range(kids):
		var yaw := (float(i) / kids) * TAU + rng.randf_range(-0.45, 0.45)
		var spread := rng.randf_range(0.32, 0.65)
		var rot := Basis.from_euler(Vector3(cos(yaw) * spread, rng.randf_range(-0.3, 0.3), sin(yaw) * spread))
		var ndir := (rot * dir + Vector3(0.0, 0.22, 0.0)).normalized()
		_recurse_staghorn(st, rng, tip - dir * 0.02, ndir, length * rng.randf_range(0.66, 0.84), end_r * 0.96, depth - 1)


static func make_staghorn_coral(seed_val: int = 11) -> ArrayMesh:
	"""Delicate recursive branching glowing underwater staghorn coral."""
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stems := rng.randi_range(2, 3)
	for i in range(stems):
		var ang := (float(i) / stems) * TAU + rng.randf_range(-0.3, 0.3)
		var start := Vector3(cos(ang) * 0.08, -0.04, sin(ang) * 0.08)
		var dir := Vector3(cos(ang) * 0.28, 1.0, sin(ang) * 0.28).normalized()
		_recurse_staghorn(st, rng, start, dir, rng.randf_range(0.45, 0.68), rng.randf_range(0.08, 0.11), 2)
	st.generate_normals()
	return st.commit()


static func make_tube_coral(seed_val: int = 21) -> ArrayMesh:
	"""Cluster of flared hollow glowing sponge/tube corals."""
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := rng.randi_range(4, 7)
	for i in range(count):
		var h := rng.randf_range(0.38, 1.05)
		var rad := rng.randf_range(0.085, 0.16)
		var ang_o := rng.randf_range(0.0, TAU)
		var dist_o := 0.0 if i == 0 else rng.randf_range(0.12, 0.34)
		var bp := Vector3(cos(ang_o) * dist_o, -0.05, sin(ang_o) * dist_o)
		var lean := Vector3(rng.randf_range(-0.22, 0.22), 0.0, rng.randf_range(-0.22, 0.22))
		var mp := bp + Vector3(lean.x * 0.4, h * 0.52, lean.z * 0.4)
		var tp := bp + Vector3(lean.x, h, lean.z)
		_add_branch_tube(st, bp, mp, rad * 0.85, rad * 1.15, 7)
		_add_branch_tube(st, mp, tp, rad * 1.15, rad * 0.92, 7)
		_add_branch_tube(st, tp, tp + Vector3(0.0, 0.08, 0.0), rad * 0.92, rad * 1.18, 7)
	st.generate_normals()
	return st.commit()


static func make_fan_coral(seed_val: int = 31) -> ArrayMesh:
	"""Graceful scalloped sea-fan coral frond."""
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fronds := 3
	for f in range(fronds):
		var yaw := (float(f) - 1.0) * 0.52 + rng.randf_range(-0.15, 0.15)
		var basis := Basis.from_euler(Vector3(rng.randf_range(-0.18, 0.18), yaw, rng.randf_range(-0.22, 0.22)))
		var w := rng.randf_range(0.45, 0.72)
		var h := rng.randf_range(0.85, 1.45)
		var segs := 6
		for i in range(segs):
			var t0 := float(i) / segs
			var t1 := float(i + 1) / segs
			var hw0 := w * sin(t0 * PI * 0.82 + 0.18)
			var hw1 := w * sin(t1 * PI * 0.82 + 0.18)
			var curve0 := sin(t0 * 2.4 + f) * 0.09
			var curve1 := sin(t1 * 2.4 + f) * 0.09
			var p0 := basis * Vector3(-hw0, t0 * h, curve0)
			var p1 := basis * Vector3(hw0, t0 * h, curve0)
			var p2 := basis * Vector3(hw1, t1 * h, curve1)
			var p3 := basis * Vector3(-hw1, t1 * h, curve1)
			st.add_vertex(p0); st.add_vertex(p3); st.add_vertex(p2)
			st.add_vertex(p0); st.add_vertex(p2); st.add_vertex(p1)
	st.generate_normals()
	return st.commit()


static func make_fish_mesh(length: float = 0.28, height: float = 0.085, width: float = 0.036, tail_len: float = 0.085, dorsal_h: float = 0.055) -> ArrayMesh:
	"""Sculpted streamlined cave-fish mesh facing -Z with swept forked tail, dorsal, and pectoral fins."""
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 7 cross-section rings from nose (-Z) to tail peduncle (+Z)
	var rings_z := [-0.50, -0.34, -0.14, 0.06, 0.24, 0.40, 0.50]
	var rings_rx := [0.06, 0.48, 0.88, 1.00, 0.72, 0.34, 0.14]
	var rings_ry := [0.08, 0.56, 0.96, 1.00, 0.76, 0.36, 0.18]
	var segs := 8

	var ring_pts: Array = []
	for ri in range(rings_z.size()):
		var pts: Array[Vector3] = []
		var z: float = rings_z[ri] * length
		var rx: float = rings_rx[ri] * width
		var ry: float = rings_ry[ri] * height
		for si in range(segs):
			var a := (float(si) / float(segs)) * TAU
			pts.append(Vector3(cos(a) * rx, sin(a) * ry, z))
		ring_pts.append(pts)

	var nose := Vector3(0.0, 0.0, -0.54 * length)
	var tail_root := Vector3(0.0, 0.0, 0.52 * length)
	for si in range(segs):
		var ns := (si + 1) % segs
		# Nose cap
		st.add_vertex(nose)
		st.add_vertex(ring_pts[0][ns])
		st.add_vertex(ring_pts[0][si])
		# Body loft
		for ri in range(rings_z.size() - 1):
			var p00: Vector3 = ring_pts[ri][si]
			var p01: Vector3 = ring_pts[ri][ns]
			var p10: Vector3 = ring_pts[ri + 1][si]
			var p11: Vector3 = ring_pts[ri + 1][ns]
			st.add_vertex(p00)
			st.add_vertex(p01)
			st.add_vertex(p11)
			st.add_vertex(p00)
			st.add_vertex(p11)
			st.add_vertex(p10)
		# Tail cap
		var last := rings_z.size() - 1
		st.add_vertex(tail_root)
		st.add_vertex(ring_pts[last][si])
		st.add_vertex(ring_pts[last][ns])

	# Swept forked caudal tail fin
	var t_base := 0.46 * length
	var t_mid := t_base + tail_len * 0.52
	var t_tip := t_base + tail_len
	var t_h := height * 1.15
	# Upper lobe
	st.add_vertex(Vector3(0.0, 0.0, t_base))
	st.add_vertex(Vector3(0.0, t_h, t_tip))
	st.add_vertex(Vector3(0.0, 0.0, t_mid))
	# Lower lobe
	st.add_vertex(Vector3(0.0, 0.0, t_base))
	st.add_vertex(Vector3(0.0, 0.0, t_mid))
	st.add_vertex(Vector3(0.0, -t_h * 0.92, t_tip))

	# Swept dorsal fin
	st.add_vertex(Vector3(0.0, height * 0.86, -0.10 * length))
	st.add_vertex(Vector3(0.0, height * 0.95 + dorsal_h, 0.16 * length))
	st.add_vertex(Vector3(0.0, height * 0.62, 0.24 * length))

	# Tiny side pectoral fins
	for sx in [-1.0, 1.0]:
		var px: float = sx * width * 0.86
		st.add_vertex(Vector3(px, -height * 0.16, -0.14 * length))
		st.add_vertex(Vector3(px + sx * width * 1.25, -height * 0.34, 0.08 * length))
		st.add_vertex(Vector3(px, -height * 0.26, 0.06 * length))

	st.generate_normals()
	return st.commit()


static func make_crab_mesh(size: float = 0.24) -> ArrayMesh:
	"""Sculpted little organic cave crab: rounded shell carapace, 6 splayed legs, 2 curved pincers."""
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Helper closure via simple local inline logic using Sphere/Box-free lofted carapace:
	var rx := size * 0.52
	var ry := size * 0.22
	var rz := size * 0.42
	var rings := 4
	var segs := 10
	for ri in range(rings):
		var t0 := float(ri) / float(rings)
		var t1 := float(ri + 1) / float(rings)
		var e0 := lerpf(-0.35, 1.0, t0) * PI * 0.5
		var e1 := lerpf(-0.35, 1.0, t1) * PI * 0.5
		for si in range(segs):
			var a0 := (float(si) / float(segs)) * TAU
			var a1 := (float(si + 1) / float(segs)) * TAU
			var p00 := Vector3(cos(a0) * cos(e0) * rx, sin(e0) * ry + ry * 0.65, sin(a0) * cos(e0) * rz)
			var p01 := Vector3(cos(a1) * cos(e0) * rx, sin(e0) * ry + ry * 0.65, sin(a1) * cos(e0) * rz)
			var p10 := Vector3(cos(a0) * cos(e1) * rx, sin(e1) * ry + ry * 0.65, sin(a0) * cos(e1) * rz)
			var p11 := Vector3(cos(a1) * cos(e1) * rx, sin(e1) * ry + ry * 0.65, sin(a1) * cos(e1) * rz)
			st.add_vertex(p00); st.add_vertex(p10); st.add_vertex(p11)
			st.add_vertex(p00); st.add_vertex(p11); st.add_vertex(p01)

	# 6 splayed walking legs (3 per side, angled downward onto rock floor)
	for side in [-1.0, 1.0]:
		for li in range(3):
			var z_off := (float(li) - 1.0) * size * 0.24
			var root := Vector3(side * rx * 0.85, ry * 0.55, z_off)
			var knee := Vector3(side * (rx + size * 0.34), ry * 0.82, z_off * 1.15)
			var tip := Vector3(side * (rx + size * 0.56), -size * 0.04, z_off * 1.38)
			var w := size * 0.045
			# Upper leg segment ribbon
			st.add_vertex(root + Vector3(0.0, 0.0, -w)); st.add_vertex(knee + Vector3(0.0, 0.0, -w)); st.add_vertex(knee + Vector3(0.0, 0.0, w))
			st.add_vertex(root + Vector3(0.0, 0.0, -w)); st.add_vertex(knee + Vector3(0.0, 0.0, w)); st.add_vertex(root + Vector3(0.0, 0.0, w))
			# Lower leg segment ribbon
			st.add_vertex(knee + Vector3(0.0, 0.0, -w * 0.8)); st.add_vertex(tip); st.add_vertex(knee + Vector3(0.0, 0.0, w * 0.8))

		# Forward curved pincer claw
		var pr := Vector3(side * rx * 0.62, ry * 0.55, -rz * 0.82)
		var pm := Vector3(side * rx * 0.92, ry * 0.62, -rz * 1.48)
		var pt := Vector3(side * rx * 0.45, ry * 0.52, -rz * 1.88)
		var cw := size * 0.075
		st.add_vertex(pr + Vector3(0.0, cw, 0.0)); st.add_vertex(pm + Vector3(0.0, cw * 0.9, 0.0)); st.add_vertex(pm - Vector3(0.0, cw * 0.9, 0.0))
		st.add_vertex(pr + Vector3(0.0, cw, 0.0)); st.add_vertex(pm - Vector3(0.0, cw * 0.9, 0.0)); st.add_vertex(pr - Vector3(0.0, cw, 0.0))
		st.add_vertex(pm + Vector3(0.0, cw * 1.15, 0.0)); st.add_vertex(pt); st.add_vertex(pm - Vector3(0.0, cw * 0.95, 0.0))

	st.generate_normals()
	return st.commit()


static func make_fern_cluster(seed_val: int = 1, blades: int = 7, height: float = 0.65) -> ArrayMesh:
	"""Natural arching dry-cave fern/moss tuft made of curved tapering frond blades."""
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for i in range(blades):
		var ang := (float(i) / float(blades)) * TAU + rng.randf_range(-0.28, 0.28)
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var side := Vector3(-sin(ang), 0.0, cos(ang))
		var h := height * rng.randf_range(0.68, 1.25)
		var reach := h * rng.randf_range(0.65, 1.05)
		var w_base := rng.randf_range(0.055, 0.095)
		var segs := 4
		for s in range(segs):
			var t0 := float(s) / float(segs)
			var t1 := float(s + 1) / float(segs)
			var p0 := dir * (reach * t0) + Vector3.UP * (h * sin(t0 * PI * 0.68))
			var p1 := dir * (reach * t1) + Vector3.UP * (h * sin(t1 * PI * 0.68))
			var w0 := w_base * sin((1.0 - t0 * 0.92) * PI * 0.5)
			var w1 := w_base * (1.0 - t1)
			st.add_vertex(p0 - side * w0); st.add_vertex(p0 + side * w0); st.add_vertex(p1 + side * w1)
			st.add_vertex(p0 - side * w0); st.add_vertex(p1 + side * w1); st.add_vertex(p1 - side * w1)

	st.generate_normals()
	return st.commit()


static func make_kelp_blade(seed_val: int = 1, height: float = 1.6) -> ArrayMesh:
	"""Slender wavy underwater kelp / seagrass cluster rooted cleanly to submerged rock."""
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var strands := rng.randi_range(3, 5)
	for b in range(strands):
		var ox := rng.randf_range(-0.14, 0.14)
		var oz := rng.randf_range(-0.14, 0.14)
		var ang := rng.randf_range(0.0, TAU)
		var side := Vector3(-sin(ang), 0.0, cos(ang))
		var h := height * rng.randf_range(0.62, 1.32)
		var wb := rng.randf_range(0.032, 0.058)
		var ph := rng.randf_range(0.0, TAU)
		var segs := 6
		for s in range(segs):
			var t0 := float(s) / float(segs)
			var t1 := float(s + 1) / float(segs)
			var sway0 := Vector3(sin(t0 * 4.2 + ph) * 0.14 * t0, 0.0, cos(t0 * 3.6 + ph) * 0.10 * t0)
			var sway1 := Vector3(sin(t1 * 4.2 + ph) * 0.14 * t1, 0.0, cos(t1 * 3.6 + ph) * 0.10 * t1)
			var p0 := Vector3(ox, t0 * h, oz) + sway0
			var p1 := Vector3(ox, t1 * h, oz) + sway1
			var w0 := wb * (1.0 - t0 * 0.65)
			var w1 := wb * (1.0 - t1 * 0.85)
			st.add_vertex(p0 - side * w0); st.add_vertex(p0 + side * w0); st.add_vertex(p1 + side * w1)
			st.add_vertex(p0 - side * w0); st.add_vertex(p1 + side * w1); st.add_vertex(p1 - side * w1)

	st.generate_normals()
	return st.commit()


static func make_bird_body_mesh(length: float = 0.26) -> ArrayMesh:
	"""Sleek curved cave-bird / swiftlet body facing -Z with forked tail."""
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := length * 0.16
	var w := length * 0.14
	var nose := Vector3(0.0, 0.0, -length * 0.55)
	var tail_l := Vector3(-w * 1.25, h * 0.1, length * 0.62)
	var tail_r := Vector3(w * 1.25, h * 0.1, length * 0.62)
	var mid_t := Vector3(0.0, h, 0.0)
	var mid_b := Vector3(0.0, -h * 0.7, 0.0)
	var mid_l := Vector3(-w, 0.0, 0.0)
	var mid_r := Vector3(w, 0.0, 0.0)
	# Front diamond
	st.add_vertex(nose); st.add_vertex(mid_t); st.add_vertex(mid_r)
	st.add_vertex(nose); st.add_vertex(mid_r); st.add_vertex(mid_b)
	st.add_vertex(nose); st.add_vertex(mid_b); st.add_vertex(mid_l)
	st.add_vertex(nose); st.add_vertex(mid_l); st.add_vertex(mid_t)
	# Swept forked tail
	var tail_c := Vector3(0.0, 0.0, length * 0.35)
	st.add_vertex(mid_t); st.add_vertex(tail_c); st.add_vertex(mid_r)
	st.add_vertex(mid_t); st.add_vertex(mid_l); st.add_vertex(tail_c)
	st.add_vertex(mid_l); st.add_vertex(tail_l); st.add_vertex(tail_c)
	st.add_vertex(tail_c); st.add_vertex(tail_r); st.add_vertex(mid_r)
	st.generate_normals()
	return st.commit()


static func make_bird_wing_mesh(span: float = 0.30) -> ArrayMesh:
	"""Single curved swept swiftlet wing extending along -X (mirror scale.x = -1 for right wing)."""
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var root_f := Vector3(0.0, 0.0, -0.06)
	var root_b := Vector3(0.0, 0.0, 0.05)
	var elbow_f := Vector3(-span * 0.48, 0.03, -0.05)
	var elbow_b := Vector3(-span * 0.48, 0.015, 0.04)
	var tip := Vector3(-span, -0.01, 0.09)
	st.add_vertex(root_f); st.add_vertex(elbow_f); st.add_vertex(elbow_b)
	st.add_vertex(root_f); st.add_vertex(elbow_b); st.add_vertex(root_b)
	st.add_vertex(elbow_f); st.add_vertex(tip); st.add_vertex(elbow_b)
	st.generate_normals()
	return st.commit()


static func make_soft_dot_texture(size: int = 64, hardness: float = 0.25) -> GradientTexture2D:
	"""Smooth circular radial-falloff sprite texture so particles look round & silky, never square."""
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, clampf(hardness, 0.05, 0.6), 0.72, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(1.0, 1.0, 1.0, 0.75),
		Color(1.0, 1.0, 1.0, 0.16),
		Color(1.0, 1.0, 1.0, 0.0),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = size
	tex.height = size
	return tex
