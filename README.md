# Cenote Obscura

A serene, eerie third-person **cave exploration and cave-diving search & rescue** game built in **Godot 4.8** (GDScript, Forward+ Vulkan).

Start beneath a starlit aurora sky, descend a claustrophobic spiral tunnel through crystal-filled dry caverns and flooded sumps, and navigate pitch-dark subterranean mazes deep underwater to find and rescue a missing diver — then make it back out alive.

![Cenote Obscura underwater gameplay in The Great Hollow](docs/screenshot.png)

## Screenshots

| Cave Entrance & Wall Chalk | Aurora Sky & Clearing |
|---|---|
| ![Cave entrance with roaring torches, warning signs, and chalk graffiti](docs/entrance.png) | ![Outside karst clearing framed by pine silhouettes and aurora sky](docs/aurora_horizon.png) |

| Crystal Chamber | Deep Flooded Cathedral |
|---|---|
| ![Echoing Arch crystal chamber illuminated by headlamp and flares](docs/crystal_chamber.png) | ![Deep underwater exploration inside The Great Hollow](docs/screenshot.png) |

| Crimson Ironstone (`--seed=6`) | Jade Thermal (`--seed=7`) |
|---|---|
| ![Crimson Ironstone cave biome with copper and gold mineral veins](docs/biome_crimson_ironstone.png) | ![Jade Thermal cave biome with malachite ripple bands](docs/biome_jade_thermal.png) |

| Violet Geode (`--seed=8`) | Abyssal Lanternfish & Deep Waters |
|---|---|
| ![Violet Geode cave biome with sparkling amethyst prism facets](docs/biome_violet_geode.png) | ![Pulsing bioluminescent lanternfish in pitch-dark Great Hollow](docs/deep_glow_fish.png) |

## Features

- **Procedural Seeded Caves** — Every seed reshapes the entire 3D cavern layout: spiral direction, yaw, width, depth scaling (down past `-100 m`), side tunnels, dry entrance chamber chains (`2–4` rooms), and massive flooded cathedrals (*The Great Hollow* and *The Abyssal Vault*).
- **10 Distinct Biomes** — *Glacial Fracture*, *Lush Cenote*, *Silt Labyrinth*, *Obsidian Mirror*, *Slate Cavern*, *Amber Caldera*, *Crimson Ironstone*, *Jade Thermal*, *Violet Geode*, and *Opal Trench*, each with unique rock dressing, light-reactive shimmering mineral patterns, water clarity, fog, and aurora sky palettes. Switch sites live at the outside **Survey Post**!
- **Pitch-Dark Lighting & Resource Management** —
  - **Headlamp (`0–5`):** Off, `L1 RED` night-vision/stealth, dim-to-high white beams, and `L5 FLOOD`, all drawing from a rechargeable battery.
  - **Tiered Glowsticks / Flares:** Cycle 4 distinct sizes and light powers with `L1/R1` (or Mouse Wheel / `C`):
    - **Blue (`XL`, 3 max):** Ultra-bright shimmering blue-white cavern-flooding flare (`44 m` range, refills only on rescue).
    - **Cyan (`L`, 8 max):** Bright turquoise area marker (`22 m` range).
    - **Amber (`M`, 14 max):** Balanced warm cave light (`13.5 m` range).
    - **Pink (`S`, 28 max):** Tiny near-hovering slow-sinking trail breadcrumb (`6.5 m` range).
  - **Diegetic Expedition Camp:** Choose your scuba rig difficulty (*Explorer*, *Diver*, or *Abyssal*) and refill all flares on the dry Cenote Ledge right before your first dive.
  - **Environmental Storytelling:** Flickering realistic wooden torches with rising sparks, weathered expedition signs, closed mountain/pine horizons, and light-reactive horror chalk warnings & doodles across cave walls.
- **Atmospheric Diving Simulation** —
  - Hydrostatic O2 pressure gauge that depletes faster with depth (blue → green → amber → red), paired with a headlamp energy meter directly underneath.
  - Drift currents, slow negative buoyancy, provoked silt-outs near limestone floors, shimmering mid-water haloclines, and swirling seabed sand/pebbles.
  - Ambient cave life: sculpted cave fish (*Silver Cave Tetra*, *Pale Amber Blindfish*, *Jade Reef Darter*, *Cobalt Glidefish*, and pulsing bioluminescent *Abyssal Lanternfish*), skittish cave crabs, ferns, swaying kelp, fireflies, and gliding cave birds.
- **Depth-Reactive Audio & Deep-Water Horror** — Rhythmic minor-Dorian ambient score that drops deep into sub-bass with depth and **accelerates tempo as oxygen runs low**, clean dry scuba bubbles, and rare muffled deep-water monster calls.
- **Camera Flexibility** — Smooth `SpringArm3D` third-person camera that zooms all the way into **1st-person**.
- **Minimalist Dive HUD** — Flat editorial O2 pressure bar, right-edge hairline Depth-O-Meter, sonar distance readout, headlamp battery strip, and corner key legend.

## Running the Game

Requires **Godot 4.8+** with Forward+ Vulkan support.

```bash
# Random seed each run (default)
godot --path .

# Specific numeric seed
godot --path . -- --seed=4242

# Arbitrary string seed (hashed deterministically)
godot --path . -- --seed=my-cave
```

## Controller Mapping (PS5 / PS4)

Full native support for **PlayStation DualSense / DualShock** controllers (with **right-stick Y-axis inverted** by default; press `I` to toggle).

![Cenote Obscura PS5/PS4 controller mapping infographic](docs/controller_mapping.png)

## Keyboard & Mouse Controls

| Key | Action |
|---|---|
| `WASD` | Move & swim |
| `Mouse` | Look (`I` toggles controller Y-axis invert) |
| `Space` / `C` (`Ctrl`) | Ascend / Dive |
| `Shift` | Sprint / Fast swim |
| `F` | Headlamp On / Off |
| `←` / `→` | Headlamp intensity (`0–5`) |
| `G` | Drop / throw glowstick |
| `Scroll` / `C` | Cycle glowstick tier (`Blue XL · Cyan L · Amber M · Pink S`) |
| `↑` / `↓` or `+` / `-` | Zoom camera (`1st-Person` ↔ `6.2 m`) |
| `V` / `Tab` | Sonar ping |
| `E` *(or swim close)* | Rescue / Interact |
| `H` | Toggle controls overlay |
| `Esc` | Pause / Resume |

## Project Layout

```text
scenes/     Main scene entry point (main.tscn)
scripts/    Procedural SDF cave generator, biomes, diver rig, fauna, audio, HUD
shaders/    Aurora sky, wet cave rock, halocline, and underwater post-FX shaders
docs/       README showcase screenshot and controller mapping infographic
```
