class_name CaveSDF
extends RefCounted
## Parametric 3D Signed Distance Field for the "Cenote Obscura" cave system.
## Sign convention:
##   d < 0.0 -> OPEN SPACE (air or water)
##   d > 0.0 -> SOLID ROCK
##   d == 0.0 -> rock wall surface

const WATER_LEVEL: float = 0.0

# World bounding box (meters) — expanded deep to -112m for ultra-deep hadal trenches & tight passages!
const BOUNDS_MIN := Vector3(-88.0, -112.0, -96.0)
const BOUNDS_MAX := Vector3(88.0, 28.0, 44.0)

# Biome center points (shared with shaders/cave_rock.gdshader)
const CENOTE_CENTER := Vector3(0.0, 2.0, 0.0)
const BIO_CENTER := Vector3(-8.0, -49.5, -50.0)
const CRYSTAL_CENTER := Vector3(24.0, -2.0, -32.0)
const VAULT_CENTER := Vector3(37.0, -15.0, -11.0)
const COLUMN_HALL_CENTER := Vector3(-28.0, -13.0, -35.0)
const AIR_BELL_CENTER := Vector3(-8.0, 2.5, -22.0)

# Spawn point OUTSIDE in the night-twilight karst clearing facing the cave entrance!
const SPAWN_POS := Vector3(0.0, 11.4, 28.0)
const EXIT_POS := Vector3(0.0, 11.2, 27.5)

# Per-seed layout variation parameters
var seed_value: int = 1337
var flip_x: float = 1.0
var spiral_sign: float = -1.0
var maze_yaw: float = 0.0
var xz_scale: float = 1.0
var depth_scale: float = 1.0
var _layout_rng: RandomNumberGenerator
var _cos_yaw: float = 1.0
var _sin_yaw: float = 0.0

# Transformed world-space biome centers & mission anchors for this seed
var bio_world: Vector3 = BIO_CENTER
var crystal_world: Vector3 = CRYSTAL_CENTER
var vault_world: Vector3 = VAULT_CENTER
var column_world: Vector3 = COLUMN_HALL_CENTER
var air_bell_world: Vector3 = AIR_BELL_CENTER
var entrance_mid: Vector3 = Vector3(-9.8, 7.2, 16.0)
var entrance_mouth: Vector3 = Vector3(0.0, 13.0, 22.8)
var entrance_flare: Vector3 = Vector3(-0.6, 11.4, 21.8)
var entrance_pts: Array[Vector3] = []
var survivor_pos: Vector3 = Vector3(-26.8, -51.4, -59.2)
var flare_positions: Array[Vector3] = []
var vast_caverns: Array[Dictionary] = [] # [{name, center, radii}] colossal flooded deep cathedrals!
var dry_caverns: Array[Dictionary] = []  # [{name, center, radii, has_crystals, has_birds, has_torches}]
var crystal_rooms: Array[Dictionary] = [] # [{center, r, is_hero}] varied per seed!
var extra_branch_count: int = 0

# Primitive carving records (negative space)
# Each Dict: {type, a, b, ra, rb, radii, k, min, max}
var _carves: Array[Dictionary] = []
# Solid additive features (columns, islands, spawn shelf)
var _solids: Array[Dictionary] = []

var _noise_macro: FastNoiseLite
var _noise_med: FastNoiseLite
var _noise_warp: FastNoiseLite

# Beacon world positions (placed inside chambers, guaranteed open)
var beacon_positions: Array[Dictionary] = []
# Surface / air-pocket respawn/zone descriptors
var zones: Array[Dictionary] = []


func _init(sv: int = 1337) -> void:
	seed_value = sv
	_layout_rng = RandomNumberGenerator.new()
	_layout_rng.seed = ((sv * 1664525 + 1013904223) ^ (sv << 3)) & 0x7fffffff
	flip_x = -1.0 if (_layout_rng.randi() % 2 == 0) else 1.0
	spiral_sign = -1.0 if (_layout_rng.randi() % 2 == 0) else 1.0
	maze_yaw = _layout_rng.randf_range(-0.62, 0.62)
	xz_scale = _layout_rng.randf_range(0.86, 1.14)
	depth_scale = _layout_rng.randf_range(0.82, 1.32)
	_cos_yaw = cos(maze_yaw)
	_sin_yaw = sin(maze_yaw)

	_noise_macro = FastNoiseLite.new()
	_noise_macro.seed = sv
	_noise_macro.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise_macro.frequency = 0.075
	_noise_macro.fractal_octaves = 3
	_noise_macro.fractal_lacunarity = 2.05
	_noise_macro.fractal_gain = 0.48

	_noise_med = FastNoiseLite.new()
	_noise_med.seed = sv + 79
	_noise_med.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise_med.frequency = 0.19
	_noise_med.fractal_octaves = 2
	_noise_med.fractal_gain = 0.5

	_noise_warp = FastNoiseLite.new()
	_noise_warp.seed = sv + 313
	_noise_warp.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise_warp.frequency = 0.055
	_noise_warp.fractal_octaves = 2

	_build_layout()


func to_world(p: Vector3) -> Vector3:
	"""Transform a canonical underground cave coordinate by this seed's flip, yaw, XZ scale, and depth scale."""
	var px := p.x * flip_x * xz_scale
	var pz := p.z * xz_scale
	var rx := px * _cos_yaw - pz * _sin_yaw
	var rz := px * _sin_yaw + pz * _cos_yaw
	var ry := p.y
	if p.y < -1.0:
		ry = -1.0 + (p.y + 1.0) * depth_scale
	return Vector3(rx, ry, rz)


func to_world_dry(p: Vector3) -> Vector3:
	"""Mirror dry upper cave points opposite the spiral entrance so dry passages never collide."""
	return Vector3(p.x * (-spiral_sign), p.y, p.z)


func _jitter_pt(p: Vector3, amp_xz: float = 0.9, amp_y: float = 0.35) -> Vector3:
	return p + Vector3(
		_layout_rng.randf_range(-amp_xz, amp_xz),
		_layout_rng.randf_range(-amp_y, amp_y),
		_layout_rng.randf_range(-amp_xz, amp_xz)
	)


func _add_chamber_w(center: Vector3, radii: Vector3, smooth_k: float = 3.2) -> void:
	var c := to_world(center)
	var rs := Vector3(radii.x * xz_scale, radii.y * (depth_scale if center.y < -4.0 else 1.0), radii.z * xz_scale)
	_add_chamber(c, rs, smooth_k)


func _add_tunnel_w(a: Vector3, b: Vector3, ra: float, rb: float, smooth_k: float = 2.4) -> void:
	_add_tunnel(to_world(a), to_world(b), ra, rb, smooth_k)


func _add_chain_w(points: Array, radii: Array, smooth_k: float = 2.2, jitter_interior: float = 0.85) -> void:
	var wpts: Array = []
	var wrads: Array = []
	for i in range(points.size()):
		var p: Vector3 = points[i]
		if jitter_interior > 0.0 and i > 0 and i < points.size() - 1:
			p = _jitter_pt(p, jitter_interior, jitter_interior * 0.35)
		wpts.append(to_world(p))
		var r: float = float(radii[i])
		if i > 0 and i < radii.size() - 1:
			r *= _layout_rng.randf_range(0.90, 1.14)
		wrads.append(maxf(r, 2.35))
	_add_chain(wpts, wrads, smooth_k)


func _add_pillar_w(a: Vector3, b: Vector3, radius: float, smooth_k: float = 1.6) -> void:
	_add_pillar(to_world(a), to_world(b), radius * _layout_rng.randf_range(0.85, 1.18), smooth_k)


func _add_chamber(center: Vector3, radii: Vector3, smooth_k: float = 3.2) -> void:
	var pad := 3.8 + smooth_k
	_carves.append({
		"type": 0,
		"a": center,
		"radii": radii,
		"inv_r": Vector3(1.0 / radii.x, 1.0 / radii.y, 1.0 / radii.z),
		"min_r": minf(radii.x, minf(radii.y, radii.z)),
		"k": smooth_k,
		"min": center - radii - Vector3(pad, pad, pad),
		"max": center + radii + Vector3(pad, pad, pad),
	})


func _add_tunnel(a: Vector3, b: Vector3, ra: float, rb: float, smooth_k: float = 2.4) -> void:
	var max_r := maxf(ra, rb)
	var pad := max_r + 3.4 + smooth_k
	var mn := Vector3(minf(a.x, b.x), minf(a.y, b.y), minf(a.z, b.z)) - Vector3(pad, pad, pad)
	var mx := Vector3(maxf(a.x, b.x), maxf(a.y, b.y), maxf(a.z, b.z)) + Vector3(pad, pad, pad)
	var ab := b - a
	var ab_len_sq := maxf(ab.length_squared(), 0.0001)
	_carves.append({
		"type": 1,
		"a": a,
		"b": b,
		"ab": ab,
		"ab_len_sq": ab_len_sq,
		"ra": ra,
		"rb": rb,
		"k": smooth_k,
		"min": mn,
		"max": mx,
	})


func _add_chain(points: Array, radii: Array, smooth_k: float = 2.2) -> void:
	for i in range(points.size() - 1):
		_add_tunnel(points[i], points[i + 1], radii[i], radii[i + 1], smooth_k)


func _add_pillar(a: Vector3, b: Vector3, radius: float, smooth_k: float = 1.6) -> void:
	var ab := b - a
	var pad := radius + 3.0 + smooth_k
	_solids.append({
		"type": 0,
		"a": a,
		"b": b,
		"ab": ab,
		"ab_len_sq": maxf(ab.length_squared(), 0.0001),
		"r": radius,
		"k": smooth_k,
		"min": Vector3(minf(a.x, b.x), minf(a.y, b.y), minf(a.z, b.z)) - Vector3(pad, pad, pad),
		"max": Vector3(maxf(a.x, b.x), maxf(a.y, b.y), maxf(a.z, b.z)) + Vector3(pad, pad, pad),
	})


func _add_solid_ellipsoid(center: Vector3, radii: Vector3, smooth_k: float = 1.6) -> void:
	var pad := 3.0 + smooth_k
	_solids.append({
		"type": 1,
		"a": center,
		"radii": radii,
		"inv_r": Vector3(1.0 / radii.x, 1.0 / radii.y, 1.0 / radii.z),
		"min_r": minf(radii.x, minf(radii.y, radii.z)),
		"k": smooth_k,
		"min": center - radii - Vector3(pad, pad, pad),
		"max": center + radii + Vector3(pad, pad, pad),
	})


func _build_layout() -> void:
	# === 0. OUTSIDE KARST CLEARING & SPIRALING CAVE ENTRANCE ===
	# Wide open-sky rocky basin centered south of Z=22.5 so rock roof stays solid over the spiral!
	_add_chamber(Vector3(0.0, 22.0, 32.0), Vector3(19.5, 14.5, 10.5), 3.2)
	# Break clearing cleanly out through the sky roof (north edge squarely behind Z=21.5)
	_add_tunnel(Vector3(0.0, 15.0, 33.5), Vector3(0.0, 36.0, 34.5), 12.2, 16.0, 3.0)
	# Solid gentle outside ground shelf meeting the tunnel mouth at Z=22.2 without choking the spiral behind it!
	_add_solid_ellipsoid(Vector3(0.0, 7.6, 30.8), Vector3(18.5, 2.8, 8.6), 1.4)

	# Long, claustrophobic, descending spiraling horseshoe (~46m vs ~22m) — direction varies per seed, GUARANTEED passable!
	var s := spiral_sign
	var sw := _layout_rng.randf_range(0.92, 1.12)
	var sr := _layout_rng.randf_range(1.00, 1.12)
	entrance_pts = [
		Vector3(0.0, 12.6, 23.0),
		Vector3(3.2 * s * sw, 11.7, 21.3),
		Vector3(7.8 * s * sw, 10.8, 20.2),
		Vector3(12.6 * s * sw, 9.9, 18.6),
		Vector3(16.8 * s * sw, 9.1, 15.4),
		Vector3(18.2 * s * sw, 8.2, 10.8),
		Vector3(16.2 * s * sw, 7.3, 6.2),
		Vector3(12.2 * s * sw, 6.4, 3.6),
		Vector3(8.6 * s * sw, 5.5, 5.4),
		Vector3(6.6 * s * sw, 4.6, 8.6),
		Vector3(3.6 * s * sw, 3.9, 10.4),
	]
	_add_chain(
		entrance_pts,
		[3.15 * sr, 2.85 * sr, 2.68 * sr, 2.62 * sr, 2.58 * sr, 2.55 * sr, 2.55 * sr, 2.58 * sr, 2.62 * sr, 2.70 * sr, 3.05 * sr],
		1.55
	)
	entrance_mouth = Vector3(0.0, 13.0, 22.8)
	entrance_mid = Vector3(16.8 * s * sw, 8.2, 12.0)
	entrance_flare = Vector3(0.8 * s, 11.4, 21.8)

	# === 1. CENOTE ENTRANCE BASIN & OPEN SKYLIGHT ===
	_add_chamber(Vector3(0.0, -1.0, 0.0), Vector3(11.5, 6.8, 11.0), 3.6)
	_add_tunnel(Vector3(0.0, 1.5, -1.0), Vector3(0.0, 26.0, -2.5), 8.2, 6.2, 3.0)
	_add_chamber(Vector3(0.0, 4.2, 10.2), Vector3(7.4, 4.2, 5.6), 2.0)
	_add_solid_ellipsoid(Vector3(0.0, -0.35, 10.8), Vector3(7.4, 1.85, 4.9), 1.6)
	_add_solid_ellipsoid(Vector3(-3.8 * s, -1.25, 7.0), Vector3(4.6, 1.55, 4.4), 2.2)
	_add_solid_ellipsoid(Vector3(0.0, -1.55, 6.6), Vector3(4.8, 1.35, 3.6), 2.0)

	# Compute transformed world biome centers for this seed
	bio_world = to_world(BIO_CENTER)
	crystal_world = to_world(CRYSTAL_CENTER)
	vault_world = to_world(VAULT_CENTER)
	column_world = to_world(COLUMN_HALL_CENTER)
	air_bell_world = to_world(AIR_BELL_CENTER)

	# === 2. PROCEDURAL DRY ENTRANCE CHAIN (unique count, layout, crystals, birds, torches per seed!) ===
	dry_caverns.clear()
	crystal_rooms.clear()
	var echo_side := -spiral_sign
	var room_names := ["ECHOING ARCH", "SHARD GALLERY", "MOSSY TERRACE", "SWIFTLET VAULT", "THE OVERLOOK", "DRIPSTONE HALL"]
	# Shuffle names deterministically so consecutive rooms never repeat the same name!
	for ni in range(room_names.size() - 1, 0, -1):
		var j := _layout_rng.randi_range(0, ni)
		var tmp: String = room_names[ni]
		room_names[ni] = room_names[j]
		room_names[j] = tmp
	var num_dry := _layout_rng.randi_range(2, 4)
	var cur_pos := Vector3(echo_side * 6.5, 3.2, 7.2)
	var last_room_c := cur_pos
	var prev_was_sump := false

	for ri in range(num_dry):
		var step_dist := _layout_rng.randf_range(16.0, 22.0)
		var base_ang := (0.0 if echo_side > 0.0 else PI) + _layout_rng.randf_range(-0.65, 0.55)
		if ri == 0:
			base_ang = (-0.52 if echo_side > 0.0 else PI + 0.52) + _layout_rng.randf_range(-0.28, 0.28)
		else:
			base_ang = (-1.15 if echo_side > 0.0 else PI + 1.15) + _layout_rng.randf_range(-0.55, 0.55)
		var rx := _layout_rng.randf_range(7.2, 11.4)
		var ry := _layout_rng.randf_range(5.6, 9.2)
		var rz := _layout_rng.randf_range(6.8, 10.6)
		var room_y := _layout_rng.randf_range(4.6, 7.2)
		var next_c := Vector3(
			clampf(cur_pos.x + cos(base_ang) * step_dist, -58.0, 58.0),
			room_y,
			clampf(cur_pos.z + sin(base_ang) * step_dist, -38.0, 12.0)
		)
		# Keep safely away from outside clearing & spiral entrance
		if next_c.z > 6.5 and absf(next_c.x) < 18.0:
			next_c.x = echo_side * 22.0

		# Randomly link rooms via a short flooded sump OR a curving dry rock bridge!
		var use_sump := (ri > 0 and _layout_rng.randf() < 0.62 and not prev_was_sump)
		prev_was_sump = use_sump
		var mid := (cur_pos + next_c) * 0.5
		if use_sump:
			var sump_y := _layout_rng.randf_range(-3.6, -2.5)
			var q1 := cur_pos.lerp(next_c, 0.25)
			var q2 := cur_pos.lerp(next_c, 0.75)
			_add_chain(
				[cur_pos, Vector3(q1.x, 1.4, q1.z), Vector3(mid.x, sump_y, mid.z), Vector3(q2.x, 1.6, q2.z), next_c],
				[3.0, 2.75, 2.70, 2.75, 3.1],
				1.8
			)
		else:
			mid += Vector3(_layout_rng.randf_range(-2.6, 2.6), _layout_rng.randf_range(0.0, 1.8), _layout_rng.randf_range(-2.6, 2.6))
			_add_chain(
				[cur_pos, mid, next_c],
				[3.0, _layout_rng.randf_range(2.6, 3.4), 3.3],
				2.0
			)

		# Carve chamber + flat walkable dry floor shelf above water (+1.2..+2.2m)
		_add_chamber(next_c, Vector3(rx, ry, rz), 3.0)
		_add_solid_ellipsoid(Vector3(next_c.x, -0.5, next_c.z), Vector3(rx * 0.86, _layout_rng.randf_range(1.9, 2.5), rz * 0.86), 1.6)
		if _layout_rng.randf() < 0.6:
			var px := next_c.x + _layout_rng.randf_range(-rx * 0.35, rx * 0.35)
			var pz := next_c.z + _layout_rng.randf_range(-rz * 0.35, rz * 0.35)
			_add_pillar(Vector3(px, -2.0, pz), Vector3(px + _layout_rng.randf_range(-0.6, 0.6), next_c.y + ry * 0.95, pz), _layout_rng.randf_range(1.0, 1.6), 1.4)

		var has_crys := _layout_rng.randf() < 0.58
		var has_birds := _layout_rng.randf() < 0.62
		var has_torches := _layout_rng.randf() < 0.55
		dry_caverns.append({
			"name": room_names[ri % room_names.size()],
			"center": next_c,
			"radii": Vector3(rx, ry, rz),
			"has_crystals": has_crys,
			"has_birds": has_birds,
			"has_torches": has_torches,
		})
		if has_crys:
			crystal_rooms.append({"center": next_c, "r": maxf(rx, rz), "is_hero": (ri == num_dry - 1 and _layout_rng.randf() < 0.6)})

		cur_pos = Vector3(next_c.x, 3.2, next_c.z)
		last_room_c = next_c

	# Guarantee Crystal Cathedral also varies (sometimes huge hero spire, sometimes sparse mineral shards)
	crystal_rooms.append({"center": crystal_world + Vector3(0.0, 2.5, 0.0), "r": 12.2, "is_hero": _layout_rng.randf() < 0.55})

	# Connect the final dry room smoothly down into Crystal Cathedral OR deep vault!
	var plunge_target := crystal_world + Vector3(0.0, 1.5, 0.0) if (_layout_rng.randf() < 0.55) else vault_world
	var drop_mid := last_room_c.lerp(plunge_target, 0.5)
	_add_chain(
		[Vector3(last_room_c.x, 1.4, last_room_c.z), Vector3(drop_mid.x, -4.5, drop_mid.z), plunge_target],
		[3.6, 3.1, 4.0],
		2.2
	)

	# === 3. AIR POCKET BELL ("The Breathing Dome") ===
	_add_chamber_w(Vector3(-8.0, 2.0, -22.0), Vector3(6.6, 5.6, 6.2), 2.8)
	_add_chain(
		[
			Vector3(-5.8 * flip_x, 1.4, -8.5),
			to_world(Vector3(-6.4, 1.5, -12.8)),
			to_world(Vector3(-5.4, 1.6, -15.6)),
			to_world(Vector3(-7.4, 1.7, -18.0)),
		],
		[2.8, 2.35, 2.32, 2.65],
		1.6
	)

	# === 4. WEST SIPHON ("The Halocline Tunnel") ===
	_add_chain_w(
		[
			Vector3(-4.5, -3.2, -4.5),
			Vector3(-10.5, -5.8, -9.8),
			Vector3(-17.8, -9.0, -15.8),
			Vector3(-23.5, -11.6, -24.2),
			Vector3(-27.0, -13.2, -31.5),
		],
		[3.3, 2.35, 2.55, 2.7, 3.8],
		1.9,
		1.15
	)
	# Tight squeeze bypass connecting West Siphon up into the Breathing Dome!
	_add_chain_w(
		[
			Vector3(-17.8, -9.0, -15.8),
			Vector3(-14.6, -5.8, -18.8),
			Vector3(-12.0, -3.2, -20.6),
			Vector3(-9.8, -1.8, -21.8),
		],
		[2.3, 1.78, 1.75, 2.8],
		1.5,
		0.7
	)

	# === PROCEDURAL OPTIONAL MAZE BRANCHES & TIGHT SQUEEZES ===
	# Each seed toggles different loops so the navigable labyrinth topology genuinely changes!
	if _layout_rng.randf() < 0.72:
		_add_chain_w(
			[
				Vector3(-10.5, -5.8, -9.8),
				Vector3(-9.2, -7.8, -4.2),
				Vector3(-2.5, -8.8, 0.8),
				Vector3(5.8, -8.2, -1.2),
				Vector3(14.0, -7.5, -4.2),
			],
			[2.5, 2.35, 2.35, 2.35, 2.5],
			1.6,
			0.9
		)
	if _layout_rng.randf() < 0.65:
		_add_chain_w(
			[
				Vector3(-23.5, -11.6, -24.2),
				Vector3(-31.2, -11.2, -21.8),
				Vector3(-35.8, -9.8, -17.5),
			],
			[2.4, 2.32, 2.5],
			1.6,
			0.9
		)
	if _layout_rng.randf() < 0.68:
		_add_chain_w(
			[
				Vector3(-6.2, -1.5, -26.5),
				Vector3(-4.5, -5.8, -31.2),
				Vector3(-1.5, -9.2, -35.8),
			],
			[2.4, 2.32, 2.6],
			1.6,
			0.8
		)
	if _layout_rng.randf() < 0.62:
		_add_chain_w(
			[
				Vector3(22.8, -13.5, -37.2),
				Vector3(31.5, -15.5, -33.8),
				Vector3(37.8, -16.8, -26.5),
				Vector3(38.2, -15.8, -18.2),
			],
			[2.6, 2.35, 2.35, 2.6],
			1.65,
			0.9
		)
	if _layout_rng.randf() < 0.58:
		_add_chain(
			[
				to_world_dry(Vector3(19.5, 5.2, 0.5)),
				to_world_dry(Vector3(21.2, 5.8, 7.2)),
				to_world_dry(Vector3(24.8, 6.2, 11.4)),
			],
			[2.5, 2.35, 2.7],
			1.6
		)
	if _layout_rng.randf() < 0.66:
		_add_chain_w(
			[
				Vector3(14.2, -6.8, -33.6),
				Vector3(18.8, -9.6, -29.2),
				Vector3(24.2, -9.8, -27.5),
				Vector3(29.8, -7.2, -25.2),
			],
			[2.5, 2.35, 2.35, 2.35, 2.5],
			1.6,
			0.85
		)

	# Generate 4-6 brand-new random wandering dead-end tunnels & pockets per seed!
	var hubs := [
		Vector3(-27.0, -13.2, -31.5),
		Vector3(-10.5, -5.8, -9.8),
		Vector3(16.8, -7.2, -4.2),
		Vector3(36.0, -15.0, -11.0),
		Vector3(-8.0, -49.0, -51.5),
		Vector3(18.5, -36.0, -43.0),
		Vector3(24.0, -7.2, -32.0),
	]
	extra_branch_count = _layout_rng.randi_range(4, 6)
	for _b in range(extra_branch_count):
		var start_local: Vector3 = hubs[_layout_rng.randi() % hubs.size()]
		var dir_ang := _layout_rng.randf_range(0.0, TAU)
		var step1 := start_local + Vector3(cos(dir_ang) * 7.0, _layout_rng.randf_range(-3.0, 2.0), sin(dir_ang) * 7.0)
		var dir_ang2 := dir_ang + _layout_rng.randf_range(-0.9, 0.9)
		var step2 := step1 + Vector3(cos(dir_ang2) * 8.0, _layout_rng.randf_range(-3.5, 2.2), sin(dir_ang2) * 8.0)
		step2.y = clampf(step2.y, -53.0, -3.5)
		step1.y = clampf(step1.y, -53.0, -3.0)
		var end_rad := _layout_rng.randf_range(2.8, 4.6)
		_add_chain_w([start_local, step1, step2], [2.6, _layout_rng.randf_range(2.35, 2.75), end_rad], 1.7, 0.6)
		if _layout_rng.randf() < 0.65:
			_add_chamber_w(step2, Vector3(end_rad + 1.2, _layout_rng.randf_range(2.6, 4.4), end_rad + 1.0), 2.1)

	# Deep Abyssal Pocket — deepest chamber housing the trapped diver
	var pocket_end := Vector3(-27.8, -51.6, -60.2)
	_add_chain_w(
		[
			Vector3(-18.2, -50.2, -52.5),
			Vector3(-23.0, -51.2, -58.5),
			pocket_end,
		],
		[2.5, 2.35, 3.2],
		1.5,
		0.5
	)
	survivor_pos = to_world(Vector3(-26.8, -51.4, -59.2))

	# === 5. SUNKEN COLUMN HALL ===
	_add_chamber_w(COLUMN_HALL_CENTER, Vector3(11.8, 8.6, 12.2), 3.4)
	_add_pillar_w(Vector3(-33.2, -23.0, -39.5), Vector3(-32.2, -3.5, -38.8), 1.85, 1.5)
	_add_pillar_w(Vector3(-23.5, -23.0, -39.2), Vector3(-24.2, -3.5, -39.8), 1.65, 1.4)
	_add_pillar_w(Vector3(-32.5, -23.0, -30.2), Vector3(-31.5, -3.5, -31.2), 1.55, 1.4)
	_add_pillar_w(Vector3(-22.8, -23.0, -29.8), Vector3(-23.6, -3.5, -30.5), 1.45, 1.4)
	_add_chamber_w(Vector3(-36.5, -12.5, -35.0), Vector3(5.2, 4.4, 5.2), 2.2)

	# === 6. ABYSSAL CHIMNEY ===
	_add_chain_w(
		[
			Vector3(-28.0, -16.5, -41.5),
			Vector3(-28.4, -27.5, -45.2),
			Vector3(-26.8, -39.0, -47.8),
			Vector3(-25.8, -48.5, -48.5),
		],
		[4.0, 3.3, 3.4, 4.2],
		2.5,
		0.85
	)

	# === 7. BIOLUMINESCENT GROTTO ===
	_add_chain_w(
		[
			Vector3(-25.8, -49.0, -48.5),
			Vector3(-18.2, -50.2, -52.5),
			Vector3(-8.0, -49.8, -53.2),
			Vector3(3.8, -49.2, -51.8),
			Vector3(14.5, -46.5, -45.8),
		],
		[4.4, 4.2, 6.2, 5.4, 4.2],
		2.8,
		0.9
	)
	_add_chamber_w(Vector3(-8.0, -48.6, -51.5), Vector3(11.0, 6.8, 9.2), 3.4)
	_add_chamber_w(Vector3(5.0, -48.4, -50.8), Vector3(7.4, 5.8, 6.8), 2.8)
	_add_pillar_w(Vector3(-6.5, -56.5, -52.0), Vector3(-5.8, -40.5, -51.2), 1.5, 1.5)

	# === 8. DEEP RISE -> CRYSTAL CATHEDRAL ===
	_add_chain_w(
		[
			Vector3(14.5, -46.5, -45.8),
			Vector3(18.5, -36.0, -43.0),
			Vector3(21.2, -24.5, -39.8),
			Vector3(22.8, -14.0, -37.2),
			Vector3(24.0, -6.5, -34.2),
		],
		[3.9, 3.3, 3.4, 3.6, 4.8],
		2.4,
		0.8
	)

	# === 9. CRYSTAL CATHEDRAL ===
	_add_chamber_w(Vector3(24.0, 1.5, -32.0), Vector3(12.2, 12.2, 11.4), 3.6)
	_add_chamber_w(Vector3(24.0, -7.2, -32.0), Vector3(10.5, 5.8, 9.8), 3.0)
	_add_solid_ellipsoid(to_world(Vector3(24.0, -0.5, -31.8)), Vector3(4.3 * xz_scale, 1.85, 3.8 * xz_scale), 1.5)

	# === 10. CRYSTAL <-> COLUMN HALL TUNNEL ===
	_add_chain_w(
		[
			Vector3(-18.5, -11.8, -35.5),
			Vector3(-10.5, -11.2, -39.2),
			Vector3(-3.2, -9.8, -34.4),
			Vector3(4.5, -9.4, -38.0),
			Vector3(14.2, -6.8, -33.6),
		],
		[3.1, 2.35, 2.35, 2.45, 3.2],
		1.7,
		0.85
	)
	_add_pillar_w(Vector3(12.5, -13.0, -33.8), Vector3(12.8, -1.0, -33.4), 1.05, 1.1)

	# === 11. FLOODED VAULT ("Amber Vault") ===
	_add_chamber_w(VAULT_CENTER, Vector3(9.4, 6.8, 9.0), 3.2)
	_add_chain_w(
		[
			Vector3(8.5, -3.5, -2.5),
			Vector3(16.8, -7.2, -4.2),
			Vector3(25.2, -11.5, -7.6),
			Vector3(31.8, -14.2, -10.0),
		],
		[3.2, 2.7, 2.8, 3.5],
		2.1,
		0.85
	)
	_add_chain_w(
		[
			Vector3(29.8, -7.2, -25.2),
			Vector3(33.4, -10.8, -20.5),
			Vector3(35.8, -13.8, -15.8),
		],
		[3.0, 2.55, 3.2],
		2.0,
		0.7
	)
	_add_pillar_w(Vector3(41.0, -23.0, -14.0), Vector3(40.2, -7.5, -13.2), 1.5, 1.4)

	# === 12. COLOSSAL FLOODED DEEP CATHEDRALS (massive open underwater voids!) ===
	vast_caverns.clear()
	# Cavern A: "THE GREAT HOLLOW" — vast flooded cathedral off Sunken Column Hall (~40m wide x 28m tall)
	var hollow_local := Vector3(-50.0, -20.0, -34.0)
	var hollow_r_local := Vector3(
		_layout_rng.randf_range(18.0, 22.0),
		_layout_rng.randf_range(13.0, 16.0),
		_layout_rng.randf_range(16.0, 20.0)
	)
	var hollow_world := to_world(hollow_local)
	var hollow_radii := Vector3(hollow_r_local.x * xz_scale, hollow_r_local.y, hollow_r_local.z * xz_scale)
	_add_chamber(hollow_world, hollow_radii, 4.2)
	_add_solid_ellipsoid(hollow_world - Vector3(0.0, hollow_radii.y * 0.72, 0.0), Vector3(hollow_radii.x * 0.92, 3.8, hollow_radii.z * 0.92), 2.0)
	for pi in range(3):
		var pa := float(pi) * (TAU / 3.0) + _layout_rng.randf_range(-0.35, 0.35)
		var pr := hollow_radii.x * _layout_rng.randf_range(0.32, 0.56)
		var px := hollow_world.x + cos(pa) * pr
		var pz := hollow_world.z + sin(pa) * pr
		_add_pillar(
			Vector3(px, hollow_world.y - hollow_radii.y * 0.95, pz),
			Vector3(px + _layout_rng.randf_range(-1.2, 1.2), hollow_world.y + hollow_radii.y * 0.95, pz + _layout_rng.randf_range(-1.2, 1.2)),
			_layout_rng.randf_range(1.6, 2.5),
			1.8
		)
	_add_chain_w(
		[
			Vector3(-36.5, -12.5, -35.0),
			Vector3(-39.5, -17.5, -34.6),
			Vector3(-42.0, -23.5, -34.2),
		],
		[2.8, 2.4, 3.8],
		1.8,
		0.5
	)
	vast_caverns.append({"name": "THE GREAT HOLLOW", "center": hollow_world, "radii": hollow_radii})

	# Cavern B: "THE ABYSSAL VAULT" — colossal flooded deep cathedral off Bio Grotto (~46m wide x 31m tall)
	var vault_deep_local := Vector3(28.0, -43.5, -56.0)
	var vault_r_local := Vector3(
		_layout_rng.randf_range(21.0, 25.0),
		_layout_rng.randf_range(14.5, 17.5),
		_layout_rng.randf_range(17.0, 21.5)
	)
	var vault_deep_world := to_world(vault_deep_local)
	var vault_deep_radii := Vector3(vault_r_local.x * xz_scale, vault_r_local.y, vault_r_local.z * xz_scale)
	_add_chamber(vault_deep_world, vault_deep_radii, 4.4)
	_add_solid_ellipsoid(vault_deep_world - Vector3(0.0, vault_deep_radii.y * 0.72, 0.0), Vector3(vault_deep_radii.x * 0.92, 4.0, vault_deep_radii.z * 0.92), 2.0)
	for pi in range(3):
		var pa := float(pi) * (TAU / 3.0) + 0.8 + _layout_rng.randf_range(-0.35, 0.35)
		var pr := vault_deep_radii.x * _layout_rng.randf_range(0.30, 0.58)
		var px := vault_deep_world.x + cos(pa) * pr
		var pz := vault_deep_world.z + sin(pa) * pr
		_add_pillar(
			Vector3(px, vault_deep_world.y - vault_deep_radii.y * 0.95, pz),
			Vector3(px + _layout_rng.randf_range(-1.4, 1.4), vault_deep_world.y + vault_deep_radii.y * 0.95, pz + _layout_rng.randf_range(-1.4, 1.4)),
			_layout_rng.randf_range(1.8, 2.8),
			1.9
		)
	_add_chain_w(
		[
			Vector3(5.0, -48.4, -50.8),
			Vector3(11.5, -49.2, -53.2),
			Vector3(17.2, -49.6, -55.0),
		],
		[3.2, 2.5, 4.2],
		1.9,
		0.5
	)
	vast_caverns.append({"name": "THE ABYSSAL VAULT", "center": vault_deep_world, "radii": vault_deep_radii})

	# === 13. ULTRA-DEEP HADAL TRENCH (-72m to -96m!) ===
	# Tight, winding, claustrophobic descending shaft dropping from THE ABYSSAL VAULT floor!
	var trench_start := vault_deep_world - Vector3(0.0, vault_deep_radii.y * 0.45, 0.0)
	var trench_mid1 := trench_start + Vector3(_layout_rng.randf_range(-6.0, 6.0), -11.0 * depth_scale, _layout_rng.randf_range(-6.0, 6.0))
	var trench_mid2 := trench_mid1 + Vector3(_layout_rng.randf_range(-8.0, 8.0), -10.5 * depth_scale, _layout_rng.randf_range(-7.0, 7.0))
	var trench_end := trench_mid2 + Vector3(_layout_rng.randf_range(-7.0, 7.0), -6.5 * depth_scale, _layout_rng.randf_range(-7.0, 7.0))
	trench_mid1.y = maxf(trench_mid1.y, BOUNDS_MIN.y + 18.0)
	trench_mid2.y = maxf(trench_mid2.y, BOUNDS_MIN.y + 12.0)
	trench_end.y = maxf(trench_end.y, BOUNDS_MIN.y + 8.0)
	_add_chain([trench_start, trench_mid1, trench_mid2, trench_end], [2.95, 2.40, 2.38, 3.8], 1.65)
	_add_chamber(trench_end, Vector3(6.8, 5.2, 6.2), 2.4)
	# Second tight winding crevice branching off THE GREAT HOLLOW down deep!
	var h_drop_start := hollow_world - Vector3(0.0, hollow_radii.y * 0.42, 0.0)
	var h_drop_mid := h_drop_start + Vector3(_layout_rng.randf_range(-7.0, 7.0), -14.0 * depth_scale, _layout_rng.randf_range(-7.0, 7.0))
	var h_drop_end := h_drop_mid + Vector3(_layout_rng.randf_range(-9.0, 9.0), -10.0 * depth_scale, _layout_rng.randf_range(-8.0, 8.0))
	h_drop_mid.y = maxf(h_drop_mid.y, BOUNDS_MIN.y + 18.0)
	h_drop_end.y = maxf(h_drop_end.y, BOUNDS_MIN.y + 10.0)
	_add_chain([h_drop_start, h_drop_mid, h_drop_end], [2.85, 2.38, 3.6], 1.65)
	_add_chamber(h_drop_end, Vector3(5.8, 4.4, 5.4), 2.2)

	# === 5 RARE RED RESCUE FLARES (world-space transformed!) ===
	flare_positions = [
		entrance_flare,
		to_world(Vector3(-4.2, -2.5, -4.0)),
		to_world(Vector3(-26.8, -14.2, -31.8)),
		to_world(Vector3(-26.8, -39.0, -47.8)),
		to_world(Vector3(-22.2, -50.8, -57.2)),
	]

	# === SURVEY BEACONS (3 Ancient Exploration Objectives) ===
	beacon_positions = [
		{
			"name": "Column Hall Relay",
			"pos": to_world(Vector3(-35.6, -13.4, -35.0)),
			"color": Color(0.22, 0.92, 1.0),
		},
		{
			"name": "Abyssal Bio-Node",
			"pos": to_world(Vector3(-1.5, -50.2, -51.8)),
			"color": Color(0.18, 1.0, 0.72),
		},
		{
			"name": "Amber Vault Core",
			"pos": to_world(Vector3(38.2, -17.5, -9.2)),
			"color": Color(1.0, 0.68, 0.22),
		},
	]

	# === NAMED ZONES (for HUD dive computer display) ===
	zones = [
		{"name": "OUTSIDE CLEARING", "pos": Vector3(0.0, 12.0, 28.0), "radius": 14.0},
		{"name": "SPIRAL ENTRANCE", "pos": entrance_mid, "radius": 10.0},
		{"name": "CENOTE ENTRANCE", "pos": Vector3(0.0, 2.0, 0.0), "radius": 14.5},
		{"name": "ECHOING ARCH", "pos": to_world_dry(Vector3(22.0, 5.2, -6.0)), "radius": 13.0},
		{"name": "BREATHING DOME", "pos": air_bell_world, "radius": 9.5},
		{"name": "WEST SIPHON", "pos": to_world(Vector3(-16.0, -8.5, -15.0)), "radius": 10.5},
		{"name": "SUNKEN COLUMN HALL", "pos": column_world, "radius": 15.5},
		{"name": "ABYSSAL CHIMNEY", "pos": to_world(Vector3(-27.0, -32.0, -46.0)), "radius": 16.0},
		{"name": "BIOLUMINESCENT GROTTO", "pos": to_world(Vector3(-4.0, -49.5, -51.0)), "radius": 22.0},
		{"name": "CRYSTAL CATHEDRAL", "pos": crystal_world, "radius": 15.5},
		{"name": "AMBER VAULT", "pos": vault_world, "radius": 12.5},
	]
	for vc in vast_caverns:
		zones.append({"name": vc["name"], "pos": vc["center"], "radius": maxf(vc["radii"].x, vc["radii"].z) * 1.05})
	for dc in dry_caverns:
		zones.append({"name": dc["name"], "pos": dc["center"], "radius": maxf(dc["radii"].x, dc["radii"].z) * 1.05})


func is_underwater(p: Vector3) -> bool:
	"""Everything below WATER_LEVEL is flooded underwater for continuous, seamless cave diving."""
	return p.y < WATER_LEVEL


func get_zone_name(pos: Vector3) -> String:
	var best_name := "KARST PASSAGE"
	var best_score := 99999.0
	for z in zones:
		var d: float = pos.distance_to(z["pos"])
		var r: float = z["radius"]
		if d < r:
			var score := d / r
			if score < best_score:
				best_score = score
				best_name = z["name"]
	return best_name


func is_chunk_potentially_open(bmin: Vector3, bmax: Vector3) -> bool:
	"""Conservative AABB check: skips pure solid-rock chunks for huge meshing speedup."""
	for c in _carves:
		var cmn: Vector3 = c["min"]
		var cmx: Vector3 = c["max"]
		if bmax.x >= cmn.x and bmin.x <= cmx.x and bmax.y >= cmn.y and bmin.y <= cmx.y and bmax.z >= cmn.z and bmin.z <= cmx.z:
			return true
	return false


static func _smin(a: float, b: float, k: float) -> float:
	var h := maxf(k - absf(a - b), 0.0) / k
	return minf(a, b) - h * h * k * 0.25


func _eval_carve_sdf(p: Vector3) -> float:
	var d := 100.0
	for c in _carves:
		var mn: Vector3 = c["min"]
		var mx: Vector3 = c["max"]
		if p.x < mn.x or p.x > mx.x or p.y < mn.y or p.y > mx.y or p.z < mn.z or p.z > mx.z:
			continue
		var cd: float
		if c["type"] == 0:
			var rel: Vector3 = p - c["a"]
			var q: Vector3 = rel * c["inv_r"]
			cd = (q.length() - 1.0) * c["min_r"]
		else:
			var ap: Vector3 = p - c["a"]
			var t := clampf(ap.dot(c["ab"]) / c["ab_len_sq"], 0.0, 1.0)
			var closest: Vector3 = c["a"] + c["ab"] * t
			var r := lerpf(c["ra"], c["rb"], t)
			cd = p.distance_to(closest) - r
		d = _smin(d, cd, c["k"])
	return d


func evaluate(p: Vector3) -> float:
	"""Evaluate exact cave SDF at world position p (<0 open, >0 solid)."""
	# Keep outer shell solidly sealed except the cenote skylight & wide outside clearing!
	var skylight_dist := Vector2(p.x, p.z + 2.2).length()
	var outside_dist := Vector2(p.x, p.z - 29.0).length()
	if p.y > BOUNDS_MAX.y - 2.0 and skylight_dist > 8.5 and outside_dist > 22.0:
		return 4.0

	# Domain warp for organic meandering karst walls
	var wx := _noise_warp.get_noise_3d(p.x, p.y, p.z) * 1.45
	var wy := _noise_warp.get_noise_3d(p.x + 19.3, p.y + 7.1, p.z + 11.9) * 0.9
	var wz := _noise_warp.get_noise_3d(p.x - 13.7, p.y + 23.4, p.z - 5.3) * 1.45
	var wp := Vector3(p.x + wx, p.y + wy, p.z + wz)

	var d := _eval_carve_sdf(wp)

	# Quick early-out far inside solid rock
	if d > 6.5:
		return d

	# Subtract solid pillars / islands (union of solid = max(solid_sdf, -island_sdf)?
	# Wait: since d<0 is air and solid rock is d>0, adding solid rock means:
	# rock_d = -solid_primitive_sdf; union(rock_d, d) -> smooth_max? No!
	# Adding solid where solid_sdf < 0 -> d = max(d, -solid_sdf) smoothly!
	for s in _solids:
		var mn: Vector3 = s["min"]
		var mx: Vector3 = s["max"]
		if p.x < mn.x or p.x > mx.x or p.y < mn.y or p.y > mx.y or p.z < mn.z or p.z > mx.z:
			continue
		var sd: float
		if s["type"] == 0:
			var ap: Vector3 = wp - s["a"]
			var t := clampf(ap.dot(s["ab"]) / s["ab_len_sq"], 0.0, 1.0)
			var closest: Vector3 = s["a"] + s["ab"] * t
			# Subtle karst fluting pinch in the middle of columns
			var bulge := 1.0 + 0.35 * pow(absf(t - 0.5) * 2.0, 2.0)
			sd = wp.distance_to(closest) - (s["r"] * bulge)
		else:
			var rel: Vector3 = p - s["a"]
			var q: Vector3 = rel * s["inv_r"]
			sd = (q.length() - 1.0) * s["min_r"]
		# Smooth subtraction of air (i.e. smooth max of d and -sd)
		d = -_smin(-d, sd, s["k"])

	# Sedimentary rock roughness + subtle horizontal ledges
	var n1 := _noise_macro.get_noise_3d(p.x, p.y * 1.45, p.z)
	var n2 := _noise_med.get_noise_3d(p.x, p.y, p.z)
	var strata := sin(p.y * 1.25 + n1 * 1.8) * 0.14
	var rock_disp := n1 * 0.95 + n2 * 0.36 + strata

	# Keep the outside spawn clearing, cenote ledge, crystal island & spiral entrance reliably open!
	var outside_flat := clampf(1.0 - Vector2(p.x, p.z - 28.0).length() / 11.0, 0.0, 1.0)
	var spawn_flat := clampf(1.0 - Vector2(p.x, p.z - 10.2).length() / 5.5, 0.0, 1.0)
	var island_flat := clampf(1.0 - Vector2(p.x - crystal_world.x, p.z - crystal_world.z).length() / 4.2, 0.0, 1.0)
	var spiral_smooth := 0.0
	if p.y > 1.0 and p.y < 16.5 and p.z > 7.5 and p.z < 26.5:
		for ep in entrance_pts:
			var ed := p.distance_to(ep)
			if ed < 4.5:
				spiral_smooth = maxf(spiral_smooth, clampf(1.0 - ed / 4.5, 0.0, 1.0))
	var flatten := maxf(maxf(outside_flat, maxf(spawn_flat, island_flat)) * 0.72, spiral_smooth * 0.62)
	d += rock_disp * (1.0 - flatten)

	return d


func gradient(p: Vector3, eps: float = 0.25) -> Vector3:
	"""Central-difference SDF gradient (points INTO solid rock)."""
	var dx := evaluate(Vector3(p.x + eps, p.y, p.z)) - evaluate(Vector3(p.x - eps, p.y, p.z))
	var dy := evaluate(Vector3(p.x, p.y + eps, p.z)) - evaluate(Vector3(p.x, p.y - eps, p.z))
	var dz := evaluate(Vector3(p.x, p.y, p.z + eps)) - evaluate(Vector3(p.x, p.y, p.z - eps))
	var g := Vector3(dx, dy, dz)
	var l := g.length()
	return g / l if l > 0.0001 else Vector3.UP


func outward_normal(p: Vector3, eps: float = 0.25) -> Vector3:
	"""Unit normal pointing from rock wall INTO open cave space."""
	return -gradient(p, eps)


func ray_to_surface(origin: Vector3, dir: Vector3, max_dist: float = 24.0, step: float = 0.35) -> Dictionary:
	"""Simple sphere/linear raymarch from open space to find rock ceiling/floor attachment points."""
	var n_dir := dir.normalized()
	var t := 0.25
	var prev_d := evaluate(origin + n_dir * t)
	if prev_d >= 0.0:
		return {"hit": false}
	while t < max_dist:
		t += step
		var p := origin + n_dir * t
		var d := evaluate(p)
		if d >= 0.0:
			# Binary refine
			var lo := t - step
			var hi := t
			for _i in range(5):
				var mid := (lo + hi) * 0.5
				if evaluate(origin + n_dir * mid) >= 0.0:
					hi = mid
				else:
					lo = mid
			var hit_p := origin + n_dir * ((lo + hi) * 0.5)
			return {"hit": true, "pos": hit_p, "normal": outward_normal(hit_p), "dist": hi}
		prev_d = d
	return {"hit": false}
