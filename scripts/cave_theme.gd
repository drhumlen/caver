class_name CaveTheme
extends RefCounted
## Seed-driven biome/theme profile giving every cave seed a distinct look,
## atmosphere, water clarity, surface dressing, aurora palette, and light-reactive
## underwater shimmer pattern.

enum Archetype {
	GLACIAL_FRACTURE,
	LUSH_CENOTE,
	SILT_LABYRINTH,
	OBSIDIAN_MIRROR,
	SLATE_CAVERN,
	AMBER_CALDERA,
	CRIMSON_IRONSTONE,
	JADE_THERMAL,
	VIOLET_GEODE,
	OPAL_TRENCH,
}

var archetype: int = Archetype.LUSH_CENOTE
var display_name: String = "LUSH CENOTE"
var seed_value: int = 1337

# Rock & surface dressing
var rock_tint: Color = Color(1.0, 1.0, 1.0)
var moss_amount: float = 0.85
var snow_amount: float = 0.0
var ice_amount: float = 0.0
var silt_tint: Color = Color(0.42, 0.40, 0.33)

# Props & ambient life
var vine_mult: float = 1.0
var firefly_mult: float = 1.0
var firefly_color_a: Color = Color(0.92, 0.98, 0.42)
var firefly_color_b: Color = Color(1.0, 0.78, 0.32)

# Water optical clarity & fog
var water_clarity: float = 0.68 # 0.0 = thick murky, 1.0 = crystal clear
var water_shallow: Color = Color(0.015, 0.08, 0.11)
var water_deep: Color = Color(0.002, 0.012, 0.024)
var water_absorb: float = 0.24
var fog_shallow: Color = Color(0.001, 0.008, 0.014)
var fog_deep: Color = Color(0.0, 0.001, 0.004)
var mud_fog_color: Color = Color(0.028, 0.024, 0.014)
var fog_density_mult: float = 1.0
var vol_fog_mult: float = 1.0
var fog_bank_mult: float = 1.0
var fog_bank_color: Color = Color(0.24, 0.23, 0.17)

# Underwater post-FX absorption tints
var fx_shallow: Color = Color(0.58, 0.96, 1.0)
var fx_mid: Color = Color(0.28, 0.68, 0.94)
var fx_deep: Color = Color(0.16, 0.34, 0.64)
var fx_silt: Color = Color(0.08, 0.08, 0.06)

# Outside atmosphere & aurora palette
var sun_color: Color = Color(0.56, 0.88, 0.84)
var sun_energy: float = 0.64
var ambient_color: Color = Color(0.16, 0.36, 0.42)
var ambient_energy: float = 0.22
var zenith_color: Color = Color(0.008, 0.018, 0.048)
var horizon_color: Color = Color(0.026, 0.068, 0.112)
var aurora_a: Color = Color(0.08, 0.78, 0.50)
var aurora_b: Color = Color(0.10, 0.48, 0.86)
var aurora_c: Color = Color(0.42, 0.20, 0.78)
var outside_fog_color: Color = Color(0.018, 0.052, 0.068)

# Light-reactive mysterious underwater shimmer (ZERO self-glow — only visible under real light!)
var shimmer_strength: float = 0.0
var shimmer_pattern: int = 0
var shimmer_color_a: Color = Color(0.12, 0.95, 0.88)
var shimmer_color_b: Color = Color(0.58, 0.36, 1.0)
var shimmer_scale: float = 0.68
var shimmer_seed: float = 0.0


static func from_seed(sv: int) -> CaveTheme:
	var t := CaveTheme.new()
	t.seed_value = sv

	var rng := RandomNumberGenerator.new()
	# Mix seed cleanly so sequential seeds (1, 2, 3...) feel maximally diverse
	var mixed := ((sv * 1103515245 + 12345) ^ (sv >> 7)) & 0x7fffffff
	rng.seed = mixed
	t.shimmer_seed = rng.randf_range(0.0, 100.0)

	# Sequential seeds rotate through all 10 distinct archetypes evenly!
	var idx := absi(sv + (sv / 10)) % 10
	if sv == 1337:
		idx = Archetype.SLATE_CAVERN
	t.archetype = idx

	match idx:
		Archetype.GLACIAL_FRACTURE:
			t.display_name = "GLACIAL FRACTURE"
			t.rock_tint = Color(0.84, 0.93, 1.08)
			t.moss_amount = 0.0
			t.snow_amount = rng.randf_range(0.76, 0.96)
			t.ice_amount = rng.randf_range(0.68, 0.92)
			t.silt_tint = Color(0.48, 0.56, 0.64)
			t.vine_mult = 0.0
			t.firefly_mult = rng.randf_range(0.25, 0.55)
			t.firefly_color_a = Color(0.68, 0.94, 1.0)
			t.firefly_color_b = Color(0.82, 0.78, 1.0)

			t.water_clarity = rng.randf_range(0.86, 0.98)
			t.water_shallow = Color(0.03, 0.12, 0.22)
			t.water_deep = Color(0.002, 0.015, 0.042)
			t.water_absorb = 0.14
			t.fog_shallow = Color(0.002, 0.012, 0.026)
			t.fog_deep = Color(0.0, 0.002, 0.008)
			t.mud_fog_color = Color(0.020, 0.032, 0.044)
			t.fog_density_mult = rng.randf_range(0.55, 0.72)
			t.vol_fog_mult = 0.68
			t.fog_bank_mult = rng.randf_range(0.25, 0.48)
			t.fog_bank_color = Color(0.28, 0.36, 0.44)

			t.fx_shallow = Color(0.62, 0.92, 1.0)
			t.fx_mid = Color(0.32, 0.64, 0.98)
			t.fx_deep = Color(0.16, 0.32, 0.72)
			t.fx_silt = Color(0.08, 0.11, 0.14)

			t.sun_color = Color(0.68, 0.88, 1.0)
			t.sun_energy = 0.76
			t.ambient_color = Color(0.22, 0.38, 0.54)
			t.ambient_energy = 0.28
			t.zenith_color = Color(0.008, 0.020, 0.056)
			t.horizon_color = Color(0.034, 0.084, 0.145)
			t.aurora_a = Color(0.18, 0.84, 1.0)
			t.aurora_b = Color(0.36, 0.48, 0.98)
			t.aurora_c = Color(0.70, 0.34, 0.96)
			t.outside_fog_color = Color(0.026, 0.056, 0.092)

			t.shimmer_pattern = 2 # Crystalline prism facets
			t.shimmer_strength = rng.randf_range(0.55, 0.95)
			t.shimmer_color_a = Color(0.42, 0.92, 1.0)
			t.shimmer_color_b = Color(0.76, 0.56, 1.0)
			t.shimmer_scale = rng.randf_range(0.72, 1.15)

		Archetype.LUSH_CENOTE:
			t.display_name = "LUSH CENOTE"
			t.rock_tint = Color(1.06, 1.00, 0.88)
			t.moss_amount = rng.randf_range(0.85, 1.0)
			t.snow_amount = 0.0
			t.ice_amount = 0.0
			t.silt_tint = Color(0.40, 0.41, 0.30)
			t.vine_mult = rng.randf_range(1.45, 1.95)
			t.firefly_mult = rng.randf_range(1.55, 2.2)
			t.firefly_color_a = Color(0.88, 1.0, 0.38)
			t.firefly_color_b = Color(1.0, 0.80, 0.28)

			t.water_clarity = rng.randf_range(0.68, 0.84)
			t.water_shallow = Color(0.015, 0.11, 0.09)
			t.water_deep = Color(0.002, 0.018, 0.020)
			t.water_absorb = 0.21
			t.fog_shallow = Color(0.002, 0.012, 0.011)
			t.fog_deep = Color(0.0, 0.003, 0.003)
			t.mud_fog_color = Color(0.022, 0.032, 0.016)
			t.fog_density_mult = rng.randf_range(0.78, 0.96)
			t.vol_fog_mult = 0.88
			t.fog_bank_mult = rng.randf_range(0.65, 0.95)
			t.fog_bank_color = Color(0.20, 0.26, 0.16)

			t.fx_shallow = Color(0.56, 1.0, 0.88)
			t.fx_mid = Color(0.22, 0.72, 0.68)
			t.fx_deep = Color(0.10, 0.34, 0.42)
			t.fx_silt = Color(0.06, 0.09, 0.05)

			t.sun_color = Color(0.64, 0.94, 0.78)
			t.sun_energy = 0.78
			t.ambient_color = Color(0.18, 0.42, 0.32)
			t.ambient_energy = 0.30
			t.zenith_color = Color(0.008, 0.022, 0.044)
			t.horizon_color = Color(0.026, 0.074, 0.092)
			t.aurora_a = Color(0.12, 0.86, 0.46)
			t.aurora_b = Color(0.14, 0.64, 0.74)
			t.aurora_c = Color(0.66, 0.74, 0.24)
			t.outside_fog_color = Color(0.016, 0.056, 0.048)

			t.shimmer_pattern = rng.randi_range(0, 1)
			t.shimmer_strength = rng.randf_range(0.28, 0.62)
			t.shimmer_color_a = Color(0.18, 0.96, 0.72)
			t.shimmer_color_b = Color(0.92, 0.84, 0.28)
			t.shimmer_scale = rng.randf_range(0.55, 0.85)

		Archetype.SILT_LABYRINTH:
			t.display_name = "SILT LABYRINTH"
			t.rock_tint = Color(0.86, 0.80, 0.64)
			t.moss_amount = rng.randf_range(0.22, 0.48)
			t.snow_amount = 0.0
			t.ice_amount = 0.0
			t.silt_tint = Color(0.46, 0.39, 0.26)
			t.vine_mult = rng.randf_range(0.45, 0.75)
			t.firefly_mult = rng.randf_range(0.55, 0.95)
			t.firefly_color_a = Color(0.86, 0.84, 0.36)
			t.firefly_color_b = Color(0.98, 0.64, 0.24)

			t.water_clarity = rng.randf_range(0.20, 0.36)
			t.water_shallow = Color(0.045, 0.058, 0.035)
			t.water_deep = Color(0.010, 0.012, 0.006)
			t.water_absorb = 0.42
			t.fog_shallow = Color(0.014, 0.016, 0.008)
			t.fog_deep = Color(0.003, 0.004, 0.002)
			t.mud_fog_color = Color(0.046, 0.038, 0.018)
			t.fog_density_mult = rng.randf_range(1.42, 1.72)
			t.vol_fog_mult = 1.48
			t.fog_bank_mult = rng.randf_range(1.65, 2.2)
			t.fog_bank_color = Color(0.32, 0.28, 0.16)

			t.fx_shallow = Color(0.76, 0.82, 0.62)
			t.fx_mid = Color(0.44, 0.50, 0.32)
			t.fx_deep = Color(0.20, 0.22, 0.14)
			t.fx_silt = Color(0.14, 0.12, 0.06)

			t.sun_color = Color(0.74, 0.78, 0.60)
			t.sun_energy = 0.54
			t.ambient_color = Color(0.22, 0.26, 0.18)
			t.ambient_energy = 0.20
			t.zenith_color = Color(0.010, 0.018, 0.034)
			t.horizon_color = Color(0.034, 0.058, 0.056)
			t.aurora_a = Color(0.22, 0.68, 0.46)
			t.aurora_b = Color(0.16, 0.44, 0.54)
			t.aurora_c = Color(0.56, 0.48, 0.22)
			t.outside_fog_color = Color(0.028, 0.042, 0.032)

			t.shimmer_pattern = 3 # Subtle buried mineral veins
			t.shimmer_strength = rng.randf_range(0.18, 0.42)
			t.shimmer_color_a = Color(0.86, 0.74, 0.32)
			t.shimmer_color_b = Color(0.30, 0.84, 0.66)
			t.shimmer_scale = rng.randf_range(0.48, 0.74)

		Archetype.OBSIDIAN_MIRROR:
			t.display_name = "OBSIDIAN MIRROR"
			t.rock_tint = Color(0.56, 0.58, 0.66)
			t.moss_amount = 0.08
			t.snow_amount = 0.0
			t.ice_amount = rng.randf_range(0.0, 0.18)
			t.silt_tint = Color(0.22, 0.24, 0.28)
			t.vine_mult = 0.25
			t.firefly_mult = rng.randf_range(0.6, 1.0)
			t.firefly_color_a = Color(0.76, 0.84, 1.0)
			t.firefly_color_b = Color(0.92, 0.64, 1.0)

			t.water_clarity = rng.randf_range(0.94, 1.0)
			t.water_shallow = Color(0.008, 0.045, 0.11)
			t.water_deep = Color(0.001, 0.006, 0.020)
			t.water_absorb = 0.10
			t.fog_shallow = Color(0.0, 0.004, 0.012)
			t.fog_deep = Color(0.0, 0.001, 0.003)
			t.mud_fog_color = Color(0.016, 0.018, 0.026)
			t.fog_density_mult = rng.randf_range(0.40, 0.54)
			t.vol_fog_mult = 0.48
			t.fog_bank_mult = rng.randf_range(0.12, 0.28)
			t.fog_bank_color = Color(0.14, 0.18, 0.26)

			t.fx_shallow = Color(0.64, 0.82, 1.0)
			t.fx_mid = Color(0.32, 0.48, 0.92)
			t.fx_deep = Color(0.16, 0.20, 0.56)
			t.fx_silt = Color(0.05, 0.06, 0.09)

			t.sun_color = Color(0.58, 0.72, 1.0)
			t.sun_energy = 0.60
			t.ambient_color = Color(0.16, 0.22, 0.38)
			t.ambient_energy = 0.21
			t.zenith_color = Color(0.006, 0.010, 0.036)
			t.horizon_color = Color(0.024, 0.042, 0.098)
			t.aurora_a = Color(0.24, 0.58, 0.96)
			t.aurora_b = Color(0.52, 0.28, 0.94)
			t.aurora_c = Color(0.16, 0.88, 0.84)
			t.outside_fog_color = Color(0.016, 0.028, 0.062)

			t.shimmer_pattern = rng.randi_range(0, 3)
			t.shimmer_strength = rng.randf_range(0.42, 0.78)
			t.shimmer_color_a = Color(0.42, 0.78, 1.0)
			t.shimmer_color_b = Color(0.92, 0.46, 0.98)
			t.shimmer_scale = rng.randf_range(0.65, 1.05)

		Archetype.SLATE_CAVERN:
			t.display_name = "SLATE CAVERN"
			t.rock_tint = Color(0.76, 0.82, 0.96)
			t.moss_amount = 0.35
			t.snow_amount = 0.0
			t.ice_amount = 0.14
			t.silt_tint = Color(0.30, 0.34, 0.42)
			t.vine_mult = 0.85
			t.firefly_mult = rng.randf_range(1.1, 1.55)
			t.firefly_color_a = Color(0.48, 1.0, 0.86)
			t.firefly_color_b = Color(1.0, 0.76, 0.42)

			t.water_clarity = rng.randf_range(0.80, 0.94)
			t.water_shallow = Color(0.012, 0.08, 0.13)
			t.water_deep = Color(0.002, 0.012, 0.028)
			t.water_absorb = 0.16
			t.fog_shallow = Color(0.001, 0.008, 0.016)
			t.fog_deep = Color(0.0, 0.002, 0.005)
			t.mud_fog_color = Color(0.020, 0.026, 0.030)
			t.fog_density_mult = rng.randf_range(0.68, 0.84)
			t.vol_fog_mult = 0.76
			t.fog_bank_mult = rng.randf_range(0.48, 0.78)
			t.fog_bank_color = Color(0.18, 0.24, 0.28)

			t.fx_shallow = Color(0.54, 0.98, 1.0)
			t.fx_mid = Color(0.28, 0.66, 0.98)
			t.fx_deep = Color(0.18, 0.30, 0.68)
			t.fx_silt = Color(0.07, 0.09, 0.10)

			t.sun_color = Color(0.54, 0.88, 0.84)
			t.sun_energy = 0.64
			t.ambient_color = Color(0.16, 0.36, 0.42)
			t.ambient_energy = 0.22
			t.zenith_color = Color(0.008, 0.018, 0.048)
			t.horizon_color = Color(0.026, 0.068, 0.112)
			t.aurora_a = Color(0.08, 0.78, 0.50)
			t.aurora_b = Color(0.10, 0.48, 0.86)
			t.aurora_c = Color(0.48, 0.22, 0.84)
			t.outside_fog_color = Color(0.018, 0.052, 0.068)

			# No artificial glowing underwater grid — keep caves dark, serene, and natural!
			t.shimmer_strength = 0.0
			var palettes := [
				[Color(0.08, 1.0, 0.86), Color(0.86, 0.28, 1.0)],  # Electric Cyan / Magenta
				[Color(1.0, 0.76, 0.18), Color(0.14, 0.92, 0.96)], # Gold / Turquoise
				[Color(0.28, 1.0, 0.52), Color(0.32, 0.56, 1.0)],  # Emerald / Sapphire
				[Color(1.0, 0.34, 0.62), Color(0.38, 0.94, 1.0)],  # Coral / Opal
			]
			var pick: Array = palettes[rng.randi() % palettes.size()]
			t.shimmer_color_a = pick[0]
			t.shimmer_color_b = pick[1]
			t.shimmer_scale = rng.randf_range(0.62, 0.96)

		Archetype.AMBER_CALDERA:
			t.display_name = "AMBER CALDERA"
			t.rock_tint = Color(1.18, 0.88, 0.68)
			t.moss_amount = rng.randf_range(0.10, 0.30)
			t.snow_amount = 0.0
			t.ice_amount = 0.0
			t.silt_tint = Color(0.54, 0.38, 0.24)
			t.vine_mult = 0.45
			t.firefly_mult = rng.randf_range(1.3, 1.9)
			t.firefly_color_a = Color(1.0, 0.72, 0.22)
			t.firefly_color_b = Color(1.0, 0.44, 0.18)

			t.water_clarity = rng.randf_range(0.50, 0.68)
			t.water_shallow = Color(0.06, 0.06, 0.04)
			t.water_deep = Color(0.012, 0.008, 0.006)
			t.water_absorb = 0.28
			t.fog_shallow = Color(0.016, 0.010, 0.005)
			t.fog_deep = Color(0.004, 0.002, 0.001)
			t.mud_fog_color = Color(0.048, 0.028, 0.012)
			t.fog_density_mult = rng.randf_range(0.95, 1.22)
			t.vol_fog_mult = 1.15
			t.fog_bank_mult = rng.randf_range(0.90, 1.35)
			t.fog_bank_color = Color(0.36, 0.24, 0.14)

			t.fx_shallow = Color(0.98, 0.82, 0.62)
			t.fx_mid = Color(0.76, 0.52, 0.32)
			t.fx_deep = Color(0.38, 0.22, 0.14)
			t.fx_silt = Color(0.16, 0.10, 0.05)

			t.sun_color = Color(0.98, 0.78, 0.56)
			t.sun_energy = 0.62
			t.ambient_color = Color(0.32, 0.24, 0.20)
			t.ambient_energy = 0.22
			t.zenith_color = Color(0.016, 0.014, 0.042)
			t.horizon_color = Color(0.062, 0.054, 0.088)
			t.aurora_a = Color(0.94, 0.48, 0.26)
			t.aurora_b = Color(0.76, 0.28, 0.74)
			t.aurora_c = Color(0.16, 0.78, 0.76)
			t.outside_fog_color = Color(0.048, 0.036, 0.042)

			t.shimmer_pattern = rng.randi_range(1, 3)
			t.shimmer_strength = rng.randf_range(0.50, 0.90)
			t.shimmer_color_a = Color(1.0, 0.68, 0.18)
			t.shimmer_color_b = Color(1.0, 0.30, 0.38)
			t.shimmer_scale = rng.randf_range(0.58, 0.88)

		Archetype.CRIMSON_IRONSTONE:
			t.display_name = "CRIMSON IRONSTONE"
			t.rock_tint = Color(1.16, 0.62, 0.56)
			t.moss_amount = rng.randf_range(0.05, 0.18)
			t.snow_amount = 0.0
			t.ice_amount = 0.0
			t.silt_tint = Color(0.52, 0.24, 0.20)
			t.vine_mult = 0.35
			t.firefly_mult = rng.randf_range(0.85, 1.4)
			t.firefly_color_a = Color(1.0, 0.52, 0.28)
			t.firefly_color_b = Color(1.0, 0.82, 0.36)

			t.water_clarity = rng.randf_range(0.58, 0.78)
			t.water_shallow = Color(0.08, 0.03, 0.03)
			t.water_deep = Color(0.015, 0.004, 0.006)
			t.water_absorb = 0.24
			t.fog_shallow = Color(0.018, 0.006, 0.006)
			t.fog_deep = Color(0.005, 0.001, 0.002)
			t.mud_fog_color = Color(0.052, 0.020, 0.016)
			t.fog_density_mult = rng.randf_range(0.88, 1.12)
			t.vol_fog_mult = 1.05
			t.fog_bank_mult = rng.randf_range(0.75, 1.15)
			t.fog_bank_color = Color(0.36, 0.16, 0.14)

			t.fx_shallow = Color(1.0, 0.76, 0.68)
			t.fx_mid = Color(0.78, 0.38, 0.34)
			t.fx_deep = Color(0.42, 0.14, 0.18)
			t.fx_silt = Color(0.18, 0.07, 0.06)

			t.sun_color = Color(1.0, 0.68, 0.58)
			t.sun_energy = 0.62
			t.ambient_color = Color(0.34, 0.18, 0.18)
			t.ambient_energy = 0.21
			t.zenith_color = Color(0.020, 0.008, 0.026)
			t.horizon_color = Color(0.088, 0.036, 0.044)
			t.aurora_a = Color(0.96, 0.32, 0.28)
			t.aurora_b = Color(0.92, 0.64, 0.22)
			t.aurora_c = Color(0.62, 0.16, 0.54)
			t.outside_fog_color = Color(0.058, 0.024, 0.026)

			t.shimmer_pattern = 1 # Branching copper/crimson ore veins
			t.shimmer_strength = rng.randf_range(0.65, 0.96)
			t.shimmer_color_a = Color(1.0, 0.42, 0.22)
			t.shimmer_color_b = Color(0.98, 0.78, 0.34)
			t.shimmer_scale = rng.randf_range(0.68, 1.05)

		Archetype.JADE_THERMAL:
			t.display_name = "JADE THERMAL"
			t.rock_tint = Color(0.66, 1.04, 0.88)
			t.moss_amount = rng.randf_range(0.65, 0.95)
			t.snow_amount = 0.0
			t.ice_amount = 0.0
			t.silt_tint = Color(0.22, 0.44, 0.36)
			t.vine_mult = rng.randf_range(1.2, 1.7)
			t.firefly_mult = rng.randf_range(1.4, 2.0)
			t.firefly_color_a = Color(0.24, 1.0, 0.72)
			t.firefly_color_b = Color(0.76, 1.0, 0.42)

			t.water_clarity = rng.randf_range(0.72, 0.88)
			t.water_shallow = Color(0.015, 0.12, 0.10)
			t.water_deep = Color(0.002, 0.024, 0.022)
			t.water_absorb = 0.19
			t.fog_shallow = Color(0.002, 0.016, 0.014)
			t.fog_deep = Color(0.0, 0.004, 0.004)
			t.mud_fog_color = Color(0.016, 0.042, 0.032)
			t.fog_density_mult = rng.randf_range(0.82, 1.04)
			t.vol_fog_mult = 1.08
			t.fog_bank_mult = rng.randf_range(0.95, 1.45)
			t.fog_bank_color = Color(0.16, 0.34, 0.26)

			t.fx_shallow = Color(0.52, 1.0, 0.84)
			t.fx_mid = Color(0.18, 0.78, 0.62)
			t.fx_deep = Color(0.08, 0.36, 0.34)
			t.fx_silt = Color(0.05, 0.11, 0.08)

			t.sun_color = Color(0.54, 0.98, 0.84)
			t.sun_energy = 0.72
			t.ambient_color = Color(0.14, 0.44, 0.36)
			t.ambient_energy = 0.26
			t.zenith_color = Color(0.006, 0.024, 0.034)
			t.horizon_color = Color(0.022, 0.092, 0.082)
			t.aurora_a = Color(0.10, 0.98, 0.62)
			t.aurora_b = Color(0.16, 0.82, 0.92)
			t.aurora_c = Color(0.46, 0.94, 0.36)
			t.outside_fog_color = Color(0.014, 0.064, 0.052)

			t.shimmer_pattern = 0 # Swirling malachite ripple bands
			t.shimmer_strength = rng.randf_range(0.62, 0.94)
			t.shimmer_color_a = Color(0.14, 0.96, 0.66)
			t.shimmer_color_b = Color(0.28, 0.86, 1.0)
			t.shimmer_scale = rng.randf_range(0.62, 0.98)

		Archetype.VIOLET_GEODE:
			t.display_name = "VIOLET GEODE"
			t.rock_tint = Color(0.84, 0.68, 1.04)
			t.moss_amount = 0.06
			t.snow_amount = 0.0
			t.ice_amount = rng.randf_range(0.10, 0.28)
			t.silt_tint = Color(0.32, 0.24, 0.42)
			t.vine_mult = 0.30
			t.firefly_mult = rng.randf_range(0.95, 1.45)
			t.firefly_color_a = Color(0.84, 0.48, 1.0)
			t.firefly_color_b = Color(0.48, 0.86, 1.0)

			t.water_clarity = rng.randf_range(0.84, 0.96)
			t.water_shallow = Color(0.04, 0.03, 0.12)
			t.water_deep = Color(0.008, 0.004, 0.026)
			t.water_absorb = 0.15
			t.fog_shallow = Color(0.008, 0.004, 0.018)
			t.fog_deep = Color(0.002, 0.001, 0.006)
			t.mud_fog_color = Color(0.028, 0.018, 0.040)
			t.fog_density_mult = rng.randf_range(0.62, 0.80)
			t.vol_fog_mult = 0.72
			t.fog_bank_mult = rng.randf_range(0.30, 0.58)
			t.fog_bank_color = Color(0.24, 0.18, 0.34)

			t.fx_shallow = Color(0.84, 0.72, 1.0)
			t.fx_mid = Color(0.56, 0.36, 0.94)
			t.fx_deep = Color(0.26, 0.14, 0.54)
			t.fx_silt = Color(0.09, 0.06, 0.14)

			t.sun_color = Color(0.82, 0.72, 1.0)
			t.sun_energy = 0.64
			t.ambient_color = Color(0.24, 0.18, 0.42)
			t.ambient_energy = 0.24
			t.zenith_color = Color(0.012, 0.008, 0.044)
			t.horizon_color = Color(0.048, 0.032, 0.112)
			t.aurora_a = Color(0.68, 0.28, 0.98)
			t.aurora_b = Color(0.96, 0.34, 0.74)
			t.aurora_c = Color(0.28, 0.76, 1.0)
			t.outside_fog_color = Color(0.034, 0.022, 0.068)

			t.shimmer_pattern = 2 # Sparkling amethyst prism facets
			t.shimmer_strength = rng.randf_range(0.68, 1.0)
			t.shimmer_color_a = Color(0.78, 0.40, 1.0)
			t.shimmer_color_b = Color(0.42, 0.90, 1.0)
			t.shimmer_scale = rng.randf_range(0.78, 1.25)

		Archetype.OPAL_TRENCH:
			t.display_name = "OPAL TRENCH"
			t.rock_tint = Color(0.92, 0.98, 1.04)
			t.moss_amount = 0.18
			t.snow_amount = rng.randf_range(0.18, 0.42)
			t.ice_amount = rng.randf_range(0.24, 0.48)
			t.silt_tint = Color(0.50, 0.56, 0.58)
			t.vine_mult = 0.55
			t.firefly_mult = rng.randf_range(1.1, 1.65)
			t.firefly_color_a = Color(0.66, 1.0, 0.94)
			t.firefly_color_b = Color(1.0, 0.74, 0.88)

			t.water_clarity = rng.randf_range(0.88, 0.98)
			t.water_shallow = Color(0.025, 0.11, 0.14)
			t.water_deep = Color(0.004, 0.016, 0.032)
			t.water_absorb = 0.13
			t.fog_shallow = Color(0.004, 0.012, 0.018)
			t.fog_deep = Color(0.001, 0.003, 0.007)
			t.mud_fog_color = Color(0.024, 0.034, 0.038)
			t.fog_density_mult = rng.randf_range(0.52, 0.70)
			t.vol_fog_mult = 0.65
			t.fog_bank_mult = rng.randf_range(0.28, 0.52)
			t.fog_bank_color = Color(0.32, 0.38, 0.42)

			t.fx_shallow = Color(0.76, 1.0, 0.98)
			t.fx_mid = Color(0.46, 0.76, 0.92)
			t.fx_deep = Color(0.22, 0.38, 0.64)
			t.fx_silt = Color(0.10, 0.12, 0.14)

			t.sun_color = Color(0.86, 0.96, 1.0)
			t.sun_energy = 0.74
			t.ambient_color = Color(0.26, 0.36, 0.42)
			t.ambient_energy = 0.27
			t.zenith_color = Color(0.010, 0.022, 0.048)
			t.horizon_color = Color(0.042, 0.088, 0.118)
			t.aurora_a = Color(0.48, 0.98, 0.88)
			t.aurora_b = Color(0.98, 0.58, 0.82)
			t.aurora_c = Color(0.42, 0.72, 1.0)
			t.outside_fog_color = Color(0.030, 0.058, 0.072)

			t.shimmer_pattern = 3 # Iridescent opal sheen strata
			t.shimmer_strength = rng.randf_range(0.70, 1.0)
			t.shimmer_color_a = Color(0.46, 0.96, 0.92)
			t.shimmer_color_b = Color(1.0, 0.62, 0.84)
			t.shimmer_scale = rng.randf_range(0.60, 0.98)

	# Gentle per-seed tint micro-variation so two caves of the same archetype still differ!
	t.rock_tint = Color(
		clampf(t.rock_tint.r * rng.randf_range(0.92, 1.08), 0.35, 1.35),
		clampf(t.rock_tint.g * rng.randf_range(0.92, 1.08), 0.35, 1.35),
		clampf(t.rock_tint.b * rng.randf_range(0.92, 1.08), 0.35, 1.35)
	)
	return t
