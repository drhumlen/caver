class_name CaveSDF
extends RefCounted
## Parametric 3D Signed Distance Field for the "Cenote Obscura" cave system.
## Sign convention:
##   d < 0.0 -> OPEN SPACE (air or water)
##   d > 0.0 -> SOLID ROCK
##   d == 0.0 -> rock wall surface

const WATER_LEVEL: float = 0.0

# World bounding box (meters) — includes outside clearing (+Z, +Y) & -52m deep abyss!
const BOUNDS_MIN := Vector3(-46.0, -64.0, -70.0)
const BOUNDS_MAX := Vector3(52.0, 28.0, 38.0)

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


func _init(seed_value: int = 1337) -> void:
	_noise_macro = FastNoiseLite.new()
	_noise_macro.seed = seed_value
	_noise_macro.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise_macro.frequency = 0.075
	_noise_macro.fractal_octaves = 3
	_noise_macro.fractal_lacunarity = 2.05
	_noise_macro.fractal_gain = 0.48

	_noise_med = FastNoiseLite.new()
	_noise_med.seed = seed_value + 79
	_noise_med.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise_med.frequency = 0.19
	_noise_med.fractal_octaves = 2
	_noise_med.fractal_gain = 0.5

	_noise_warp = FastNoiseLite.new()
	_noise_warp.seed = seed_value + 313
	_noise_warp.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise_warp.frequency = 0.055
	_noise_warp.fractal_octaves = 2

	_build_layout()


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
	# Solid gentle outside ground shelf around Y=10.2 meeting the tunnel lip seamlessly (zero drop!)
	_add_solid_ellipsoid(Vector3(0.0, 7.6, 29.8), Vector3(18.5, 2.8, 10.5), 1.4)
	# Tight, claustrophobic, steepish spiraling slope descending continuously to the Cenote ledge!
	_add_chain(
		[
			Vector3(0.0, 12.6, 23.0),
			Vector3(-2.6, 11.5, 21.4),
			Vector3(-6.2, 10.3, 20.6),
			Vector3(-9.6, 8.9, 19.0),
			Vector3(-11.2, 7.4, 16.0),
			Vector3(-9.8, 5.9, 12.8),
			Vector3(-6.8, 4.7, 10.6),
			Vector3(-3.6, 3.8, 10.4),
		],
		[2.55, 2.25, 2.15, 2.15, 2.15, 2.20, 2.30, 2.45],
		1.35
	)

	# === 1. CENOTE ENTRANCE BASIN & OPEN SKYLIGHT ===
	# Open turquoise lagoon + dramatic sunlit chimney straight up to sky
	_add_chamber(Vector3(0.0, -1.0, 0.0), Vector3(11.5, 6.8, 11.0), 3.6)
	# Vertical skylight opening breaking out through the roof at Y=22
	_add_tunnel(Vector3(0.0, 1.5, -1.0), Vector3(0.0, 26.0, -2.5), 8.2, 6.2, 3.0)
	# Dry sunlit entry cavern alcove on the south side (kept compact so spiral stays rock-walled!)
	_add_chamber(Vector3(0.0, 4.2, 10.2), Vector3(7.4, 4.2, 5.6), 2.0)
	# Solid limestone landing shelf so spawn is reliably dry above Y=1.0
	_add_solid_ellipsoid(Vector3(0.0, -0.35, 10.8), Vector3(7.4, 1.85, 4.9), 1.6)
	# Wide, gentle sloping dive ramp from the pool straight up onto the cenote ledge
	_add_solid_ellipsoid(Vector3(-3.8, -1.25, 7.0), Vector3(4.6, 1.55, 4.4), 2.2)
	_add_solid_ellipsoid(Vector3(0.0, -1.55, 6.6), Vector3(4.8, 1.35, 3.6), 2.0)

	# === 2. DRY UPPER GALLERY ("The Echoing Arch") ===
	# Loops east from cenote ledge over to Crystal Cathedral balcony
	_add_chain(
		[
			Vector3(6.2, 3.2, 7.4),
			Vector3(12.2, 4.0, 4.2),
			Vector3(19.5, 5.2, 0.5),
			Vector3(26.2, 5.8, -6.5),
			Vector3(28.5, 5.2, -15.5),
			Vector3(26.5, 4.4, -24.5),
		],
		[3.1, 2.8, 3.4, 3.6, 3.0, 3.8],
		2.3
	)
	# Little vaulted midpoint room with natural echo & stalactites
	_add_chamber(Vector3(24.0, 6.5, -4.5), Vector3(6.2, 4.6, 5.8), 2.6)
	# Connecting ledge drop down into Crystal Cathedral east rim
	_add_tunnel(Vector3(26.5, 4.4, -24.5), Vector3(25.2, 1.8, -28.0), 3.6, 4.4, 2.5)

	# === 3. AIR POCKET BELL ("The Breathing Dome") ===
	# Mid-cave dry dome at Y=0..+6.5, crucial refuge inside the maze!
	_add_chamber(Vector3(-8.0, 2.0, -22.0), Vector3(6.6, 5.6, 6.2), 2.8)
	# Tight claustrophobic upper squeeze tunnel connecting back to the Cenote rim
	_add_chain(
		[
			Vector3(-5.8, 1.4, -8.5),
			Vector3(-6.4, 1.5, -12.8),
			Vector3(-5.4, 1.6, -15.6),
			Vector3(-7.4, 1.7, -18.0),
		],
		[2.7, 1.82, 1.76, 2.5],
		1.45
	)

	# === 4. WEST SIPHON ("The Halocline Tunnel") ===
	# Winding underwater entry plunging west-northwest from cenote floor
	_add_chain(
		[
			Vector3(-4.5, -3.2, -4.5),
			Vector3(-10.5, -5.8, -9.8),
			Vector3(-17.8, -9.0, -15.8),
			Vector3(-23.5, -11.6, -24.2),
			Vector3(-27.0, -13.2, -31.5),
		],
		[3.3, 2.35, 2.55, 2.7, 3.8],
		1.9
	)
	# Tight vertical-ish squeeze bypass connecting West Siphon up into the Breathing Dome!
	_add_chain(
		[
			Vector3(-17.8, -9.0, -15.8),
			Vector3(-14.6, -5.8, -18.8),
			Vector3(-12.0, -3.2, -20.6),
			Vector3(-9.8, -1.8, -21.8),
		],
		[2.3, 1.78, 1.75, 2.8],
		1.5
	)

	# === MAZE BRANCHES & TIGHT SQUEEZES ===
	# Branch A: "The Serpent Squeeze" — winding low-ceiling crawl looping under the Cenote
	# from the West Siphon south side straight over to the East Amber Siphon!
	_add_chain(
		[
			Vector3(-10.5, -5.8, -9.8),
			Vector3(-9.2, -7.8, -4.2),
			Vector3(-2.5, -8.8, 0.8),
			Vector3(5.8, -8.2, -1.2),
			Vector3(14.0, -7.5, -4.2),
		],
		[2.3, 1.78, 1.72, 1.85, 2.3],
		1.45
	)
	# Branch B: "The Blind Fracture" — tense tight dead-end off the West Siphon (disorienting!)
	_add_chain(
		[
			Vector3(-23.5, -11.6, -24.2),
			Vector3(-31.2, -11.2, -21.8),
			Vector3(-35.8, -9.8, -17.5),
		],
		[2.1, 1.76, 2.3],
		1.45
	)
	# Branch C: "Upper Fault Loop" — tight winding tunnel linking Breathing Dome directly
	# to the mid-tunnel between Column Hall & Crystal Cathedral!
	_add_chain(
		[
			Vector3(-6.2, -1.5, -26.5),
			Vector3(-4.5, -5.8, -31.2),
			Vector3(-1.5, -9.2, -35.8),
		],
		[2.1, 1.76, 2.4],
		1.45
	)
	# Branch D: "Silt Corkscrew" — sneaky maze loop linking Deep Rise back toward Amber Vault
	_add_chain(
		[
			Vector3(22.8, -13.5, -37.2),
			Vector3(31.5, -15.5, -33.8),
			Vector3(37.8, -16.8, -26.5),
			Vector3(38.2, -15.8, -18.2),
		],
		[2.4, 1.82, 1.78, 2.4],
		1.5
	)
	# Branch E: "Echoing Dead-End Pocket" off the dry upper Arch (silent false lead!)
	_add_chain(
		[
			Vector3(19.5, 5.2, 0.5),
			Vector3(21.2, 5.8, 7.2),
			Vector3(24.8, 6.2, 11.4),
		],
		[2.2, 1.80, 2.6],
		1.5
	)
	# Branch F: "Low Cathedral Crawl" — narrow flooded squeeze slipping beneath the dry Crystal Island
	_add_chain(
		[
			Vector3(14.2, -6.8, -33.6),
			Vector3(18.8, -9.6, -29.2),
			Vector3(24.2, -9.8, -27.5),
			Vector3(29.8, -7.2, -25.2),
		],
		[2.3, 1.76, 1.74, 2.3],
		1.45
	)
	# Branch G: "Deep Abyssal Pocket" — deepest chamber (-52m!) housing the trapped diver
	_add_chain(
		[
			Vector3(-18.2, -50.2, -52.5),
			Vector3(-23.0, -51.2, -58.5),
			Vector3(-27.8, -51.6, -60.2),
		],
		[2.3, 1.86, 3.1],
		1.5
	)

	# === 5. SUNKEN COLUMN HALL ===
	# Grand submerged limestone hall with towering fluted columns
	_add_chamber(COLUMN_HALL_CENTER, Vector3(11.8, 8.6, 12.2), 3.4)
	# Four dramatic floor-to-ceiling karst columns
	_add_pillar(Vector3(-33.2, -23.0, -39.5), Vector3(-32.2, -3.5, -38.8), 1.85, 1.5)
	_add_pillar(Vector3(-23.5, -23.0, -39.2), Vector3(-24.2, -3.5, -39.8), 1.65, 1.4)
	_add_pillar(Vector3(-32.5, -23.0, -30.2), Vector3(-31.5, -3.5, -31.2), 1.55, 1.4)
	_add_pillar(Vector3(-22.8, -23.0, -29.8), Vector3(-23.6, -3.5, -30.5), 1.45, 1.4)
	# Side alcove housing Beacon #1
	_add_chamber(Vector3(-36.5, -12.5, -35.0), Vector3(5.2, 4.4, 5.2), 2.2)

	# === 6. ABYSSAL CHIMNEY (deep vertical plunge down to -49m!) ===
	_add_chain(
		[
			Vector3(-28.0, -16.5, -41.5),
			Vector3(-28.4, -27.5, -45.2),
			Vector3(-26.8, -39.0, -47.8),
			Vector3(-25.8, -48.5, -48.5),
		],
		[4.0, 3.3, 3.4, 4.2],
		2.5
	)

	# === 7. BIOLUMINESCENT GROTTO (-49m deep abyssal sanctuary!) ===
	_add_chain(
		[
			Vector3(-25.8, -49.0, -48.5),
			Vector3(-18.2, -50.2, -52.5),
			Vector3(-8.0, -49.8, -53.2),
			Vector3(3.8, -49.2, -51.8),
			Vector3(14.5, -46.5, -45.8),
		],
		[4.4, 4.2, 6.2, 5.4, 4.2],
		2.8
	)
	_add_chamber(Vector3(-8.0, -48.6, -51.5), Vector3(11.0, 6.8, 9.2), 3.4)
	_add_chamber(Vector3(5.0, -48.4, -50.8), Vector3(7.4, 5.8, 6.8), 2.8)
	# Central dark rock pillar in bio grotto for dramatic depth silhouette
	_add_pillar(Vector3(-6.5, -56.5, -52.0), Vector3(-5.8, -40.5, -51.2), 1.5, 1.5)

	# === 8. DEEP RISE -> CRYSTAL CATHEDRAL (-46.5m -> -6.5m!) ===
	_add_chain(
		[
			Vector3(14.5, -46.5, -45.8),
			Vector3(18.5, -36.0, -43.0),
			Vector3(21.2, -24.5, -39.8),
			Vector3(22.8, -14.0, -37.2),
			Vector3(24.0, -6.5, -34.2),
		],
		[3.9, 3.3, 3.4, 3.6, 4.8],
		2.4
	)

	# === 9. CRYSTAL CATHEDRAL ===
	# Half-flooded colossal dome with central dry crystal island
	_add_chamber(Vector3(24.0, 1.5, -32.0), Vector3(12.2, 12.2, 11.4), 3.6)
	# Lower flooded basin under the crystal island
	_add_chamber(Vector3(24.0, -7.2, -32.0), Vector3(10.5, 5.8, 9.8), 3.0)
	# Central dry rock island breaking the water surface at Y=+1.1
	_add_solid_ellipsoid(Vector3(24.0, -0.5, -31.8), Vector3(4.3, 1.85, 3.8), 1.5)

	# === 10. CRYSTAL <-> COLUMN HALL TUNNEL ===
	# Narrower, eerie winding underwater passage linking east & west wings
	_add_chain(
		[
			Vector3(-18.5, -11.8, -35.5),
			Vector3(-10.5, -11.2, -39.2),
			Vector3(-3.2, -9.8, -34.4),
			Vector3(4.5, -9.4, -38.0),
			Vector3(14.2, -6.8, -33.6),
		],
		[3.1, 2.1, 1.88, 2.15, 3.2],
		1.7
	)
	# Subtle underwater window pillar framing the east end
	_add_pillar(Vector3(12.5, -13.0, -33.8), Vector3(12.8, -1.0, -33.4), 1.05, 1.1)

	# === 11. FLOODED VAULT ("Amber Vault") ===
	# Warm mineral chamber accessible from both the Cenote and the Crystal Cathedral
	_add_chamber(VAULT_CENTER, Vector3(9.4, 6.8, 9.0), 3.2)
	# East siphon from Cenote lagoon
	_add_chain(
		[
			Vector3(8.5, -3.5, -2.5),
			Vector3(16.8, -7.2, -4.2),
			Vector3(25.2, -11.5, -7.6),
			Vector3(31.8, -14.2, -10.0),
		],
		[3.2, 2.7, 2.8, 3.5],
		2.1
	)
	# Secret passage between Crystal Cathedral and Amber Vault
	_add_chain(
		[
			Vector3(29.8, -7.2, -25.2),
			Vector3(33.4, -10.8, -20.5),
			Vector3(35.8, -13.8, -15.8),
		],
		[3.0, 2.55, 3.2],
		2.0
	)
	# One dramatic stalagmite-like pillar in the vault
	_add_pillar(Vector3(41.0, -23.0, -14.0), Vector3(40.2, -7.5, -13.2), 1.5, 1.4)

	# === SURVEY BEACONS (3 Ancient Exploration Objectives) ===
	beacon_positions = [
		{
			"name": "Column Hall Relay",
			"pos": Vector3(-35.6, -13.4, -35.0),
			"color": Color(0.22, 0.92, 1.0),
		},
		{
			"name": "Abyssal Bio-Node",
			"pos": Vector3(-1.5, -50.2, -51.8),
			"color": Color(0.18, 1.0, 0.72),
		},
		{
			"name": "Amber Vault Core",
			"pos": Vector3(38.2, -17.5, -9.2),
			"color": Color(1.0, 0.68, 0.22),
		},
	]

	# === NAMED ZONES (for HUD dive computer display) ===
	zones = [
		{"name": "OUTSIDE CLEARING", "pos": Vector3(0.0, 12.0, 28.0), "radius": 14.0},
		{"name": "CAVE ENTRANCE", "pos": Vector3(0.0, 8.0, 16.0), "radius": 9.0},
		{"name": "CENOTE ENTRANCE", "pos": Vector3(0.0, 2.0, 0.0), "radius": 14.5},
		{"name": "ECHOING ARCH", "pos": Vector3(22.0, 5.2, -6.0), "radius": 13.0},
		{"name": "BREATHING DOME", "pos": AIR_BELL_CENTER, "radius": 9.5},
		{"name": "WEST SIPHON", "pos": Vector3(-16.0, -8.5, -15.0), "radius": 10.5},
		{"name": "SUNKEN COLUMN HALL", "pos": COLUMN_HALL_CENTER, "radius": 15.5},
		{"name": "ABYSSAL CHIMNEY", "pos": Vector3(-27.0, -32.0, -46.0), "radius": 16.0},
		{"name": "BIOLUMINESCENT GROTTO", "pos": Vector3(-4.0, -49.5, -51.0), "radius": 22.0},
		{"name": "CRYSTAL CATHEDRAL", "pos": Vector3(24.0, 0.0, -32.0), "radius": 15.5},
		{"name": "AMBER VAULT", "pos": VAULT_CENTER, "radius": 12.5},
	]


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

	# Keep the outside spawn clearing, cenote ledge & crystal island tops gently flatter
	var outside_flat := clampf(1.0 - Vector2(p.x, p.z - 28.0).length() / 11.0, 0.0, 1.0)
	var spawn_flat := clampf(1.0 - Vector2(p.x, p.z - 10.2).length() / 5.5, 0.0, 1.0)
	var island_flat := clampf(1.0 - Vector2(p.x - 24.0, p.z + 31.8).length() / 4.2, 0.0, 1.0)
	var flatten := maxf(outside_flat, maxf(spawn_flat, island_flat)) * 0.72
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
