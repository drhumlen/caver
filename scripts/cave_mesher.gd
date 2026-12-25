class_name CaveMesher
extends RefCounted
## Fast sparse Smooth Surface Nets mesher for CaveSDF.
## Generates smooth organic cave walls with analytical SDF normals and
## guaranteed outward-facing triangle winding (verified against -grad(SDF)).

const CUBE_CORNERS := [
	Vector3i(0, 0, 0),
	Vector3i(1, 0, 0),
	Vector3i(0, 1, 0),
	Vector3i(1, 1, 0),
	Vector3i(0, 0, 1),
	Vector3i(1, 0, 1),
	Vector3i(0, 1, 1),
	Vector3i(1, 1, 1),
]

const CUBE_EDGES := [
	[0, 1], [2, 3], [4, 5], [6, 7], # X
	[0, 2], [1, 3], [4, 6], [5, 7], # Y
	[0, 4], [1, 5], [2, 6], [3, 7], # Z
]


static func build_cave_mesh(sdf: CaveSDF, voxel_size: float = 1.5, chunk_cells: int = 8) -> ArrayMesh:
	var bmin := CaveSDF.BOUNDS_MIN
	var bmax := CaveSDF.BOUNDS_MAX
	var nx := int(ceil((bmax.x - bmin.x) / voxel_size))
	var ny := int(ceil((bmax.y - bmin.y) / voxel_size))
	var nz := int(ceil((bmax.z - bmin.z) / voxel_size))

	var stride_y := nx + 1
	var stride_z := (nx + 1) * (ny + 1)
	var total_pts := (nx + 1) * (ny + 1) * (nz + 1)

	# Pre-fill with solid (+10.0) so unvisited chunks stay safely solid
	var field := PackedFloat32Array()
	field.resize(total_pts)
	field.fill(10.0)

	# Only evaluate SDF inside chunks overlapping carved AABBs
	var c_nx := int(ceil(float(nx) / chunk_cells))
	var c_ny := int(ceil(float(ny) / chunk_cells))
	var c_nz := int(ceil(float(nz) / chunk_cells))
	var pad := voxel_size * 1.5

	var active_chunks: Array[Vector3i] = []
	for cz in range(c_nz):
		for cy in range(c_ny):
			for cx in range(c_nx):
				var x0 := cx * chunk_cells
				var y0 := cy * chunk_cells
				var z0 := cz * chunk_cells
				var x1 := mini(x0 + chunk_cells, nx)
				var y1 := mini(y0 + chunk_cells, ny)
				var z1 := mini(z0 + chunk_cells, nz)
				var cmin := bmin + Vector3(x0, y0, z0) * voxel_size - Vector3(pad, pad, pad)
				var cmax := bmin + Vector3(x1, y1, z1) * voxel_size + Vector3(pad, pad, pad)
				if sdf.is_chunk_potentially_open(cmin, cmax):
					active_chunks.append(Vector3i(cx, cy, cz))

	# Track evaluated sample points to avoid duplicate work across chunk boundaries
	var evaluated := PackedByteArray()
	evaluated.resize(total_pts)

	for cc in active_chunks:
		var x0 := cc.x * chunk_cells
		var y0 := cc.y * chunk_cells
		var z0 := cc.z * chunk_cells
		var x1 := mini(x0 + chunk_cells + 1, nx + 1)
		var y1 := mini(y0 + chunk_cells + 1, ny + 1)
		var z1 := mini(z0 + chunk_cells + 1, nz + 1)
		for z in range(z0, z1):
			var wz := bmin.z + z * voxel_size
			var z_off := z * stride_z
			for y in range(y0, y1):
				var wy := bmin.y + y * voxel_size
				var yz_off := z_off + y * stride_y
				for x in range(x0, x1):
					var idx := yz_off + x
					if evaluated[idx] == 1:
						continue
					evaluated[idx] = 1
					var wx := bmin.x + x * voxel_size
					field[idx] = sdf.evaluate(Vector3(wx, wy, wz))

	# Pass 1: Place 1 vertex per active cell containing a sign change
	var cell_to_vert := PackedInt32Array()
	cell_to_vert.resize(nx * ny * nz)
	cell_to_vert.fill(-1)

	var verts := PackedVector3Array()
	var norms := PackedVector3Array()

	var cell_stride_z := nx * ny

	for cc in active_chunks:
		var x0 := cc.x * chunk_cells
		var y0 := cc.y * chunk_cells
		var z0 := cc.z * chunk_cells
		var x1 := mini(x0 + chunk_cells, nx)
		var y1 := mini(y0 + chunk_cells, ny)
		var z1 := mini(z0 + chunk_cells, nz)
		for z in range(z0, z1):
			for y in range(y0, y1):
				for x in range(x0, x1):
					var base := z * stride_z + y * stride_y + x
					var d0 := field[base]
					var d1 := field[base + 1]
					var d2 := field[base + stride_y]
					var d3 := field[base + stride_y + 1]
					var d4 := field[base + stride_z]
					var d5 := field[base + stride_z + 1]
					var d6 := field[base + stride_z + stride_y]
					var d7 := field[base + stride_z + stride_y + 1]

					var mask := 0
					if d0 < 0.0: mask |= 1
					if d1 < 0.0: mask |= 2
					if d2 < 0.0: mask |= 4
					if d3 < 0.0: mask |= 8
					if d4 < 0.0: mask |= 16
					if d5 < 0.0: mask |= 32
					if d6 < 0.0: mask |= 64
					if d7 < 0.0: mask |= 128

					if mask == 0 or mask == 255:
						continue

					var vals := [d0, d1, d2, d3, d4, d5, d6, d7]
					var sum_pos := Vector3.ZERO
					var count := 0
					for e in CUBE_EDGES:
						var i0: int = e[0]
						var i1: int = e[1]
						var v0: float = vals[i0]
						var v1: float = vals[i1]
						if (v0 < 0.0) == (v1 < 0.0):
							continue
						var denom := v1 - v0
						var t := clampf(-v0 / denom, 0.0, 1.0) if absf(denom) > 1e-6 else 0.5
						var c0: Vector3i = CUBE_CORNERS[i0]
						var c1: Vector3i = CUBE_CORNERS[i1]
						sum_pos += Vector3(c0).lerp(Vector3(c1), t)
						count += 1

					var avg := sum_pos / float(count)
					var wp := bmin + Vector3(x + avg.x, y + avg.y, z + avg.z) * voxel_size
					# Smooth outward normal via SDF gradient
					var n := sdf.outward_normal(wp, voxel_size * 0.28)
					var v_idx := verts.size()
					verts.append(wp)
					norms.append(n)
					cell_to_vert[z * cell_stride_z + y * nx + x] = v_idx

	# Pass 2: Emit quads for every sign-changing interior edge
	var indices := PackedInt32Array()

	for cc in active_chunks:
		var x0 := maxi(cc.x * chunk_cells, 1)
		var y0 := maxi(cc.y * chunk_cells, 1)
		var z0 := maxi(cc.z * chunk_cells, 1)
		var x1 := mini(cc.x * chunk_cells + chunk_cells, nx - 1)
		var y1 := mini(cc.y * chunk_cells + chunk_cells, ny - 1)
		var z1 := mini(cc.z * chunk_cells + chunk_cells, nz - 1)
		for z in range(z0, z1):
			for y in range(y0, y1):
				for x in range(x0, x1):
					var base := z * stride_z + y * stride_y + x
					var d0 := field[base]
					var open0 := d0 < 0.0

					# Edge along +X: shared by cells (y-1,z-1), (y,z-1), (y,z), (y-1,z)
					if open0 != (field[base + 1] < 0.0):
						var a := cell_to_vert[(z - 1) * cell_stride_z + (y - 1) * nx + x]
						var b := cell_to_vert[(z - 1) * cell_stride_z + y * nx + x]
						var c := cell_to_vert[z * cell_stride_z + y * nx + x]
						var d := cell_to_vert[z * cell_stride_z + (y - 1) * nx + x]
						if a >= 0 and b >= 0 and c >= 0 and d >= 0:
							_emit_quad(indices, verts, norms, a, b, c, d)

					# Edge along +Y: shared by cells (x-1,z-1), (x,z-1), (x,z), (x-1,z)
					if open0 != (field[base + stride_y] < 0.0):
						var a := cell_to_vert[(z - 1) * cell_stride_z + y * nx + (x - 1)]
						var b := cell_to_vert[(z - 1) * cell_stride_z + y * nx + x]
						var c := cell_to_vert[z * cell_stride_z + y * nx + x]
						var d := cell_to_vert[z * cell_stride_z + y * nx + (x - 1)]
						if a >= 0 and b >= 0 and c >= 0 and d >= 0:
							_emit_quad(indices, verts, norms, a, b, c, d)

					# Edge along +Z: shared by cells (x-1,y-1), (x,y-1), (x,y), (x-1,y)
					if open0 != (field[base + stride_z] < 0.0):
						var a := cell_to_vert[z * cell_stride_z + (y - 1) * nx + (x - 1)]
						var b := cell_to_vert[z * cell_stride_z + (y - 1) * nx + x]
						var c := cell_to_vert[z * cell_stride_z + y * nx + x]
						var d := cell_to_vert[z * cell_stride_z + y * nx + (x - 1)]
						if a >= 0 and b >= 0 and c >= 0 and d >= 0:
							_emit_quad(indices, verts, norms, a, b, c, d)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _emit_quad(
	indices: PackedInt32Array,
	verts: PackedVector3Array,
	norms: PackedVector3Array,
	a: int, b: int, c: int, d: int
) -> void:
	# Verify winding against average SDF outward normal so faces NEVER invert.
	var pa := verts[a]
	var pb := verts[b]
	var pc := verts[c]
	var pd := verts[d]
	# Godot front-face winding is CLOCKWISE when viewed from the front (normal side)
	# (b - a).cross(c - a) in Godot points OPPOSITE to the clockwise front-face normal!
	# Let's check using (c - a).cross(b - a) which points along Godot's front-face normal.
	var avg_n := norms[a] + norms[b] + norms[c] + norms[d]
	var face_n := (pc - pa).cross(pb - pa)
	if face_n.dot(avg_n) >= 0.0:
		indices.append(a); indices.append(b); indices.append(c)
		indices.append(a); indices.append(c); indices.append(d)
	else:
		indices.append(a); indices.append(c); indices.append(b)
		indices.append(a); indices.append(d); indices.append(c)
