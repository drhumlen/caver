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

## Features

- **Procedural Seeded Caves** — Every seed reshapes the entire 3D cavern layout: spiral direction, yaw, width, depth scaling (down past `-100 m`), side tunnels, dry entrance chamber chains (`2–4` rooms), and massive flooded cathedrals (*The Great Hollow* and *The Abyssal Vault*).
- **6 Distinct Biomes** — *Glacial Fracture*, *Lush Cenote*, *Silt Labyrinth*, *Obsidian Mirror*, *Slate Cavern*, and *Amber Caldera*, each with unique rock dressing, ice/snow/moss, water clarity, fog, and aurora sky palettes.
- **Pitch-Dark Lighting & Resource Management** —
  - **Headlamp (`0–5`):** Off, `L1 RED` night-vision/stealth, dim-to-high white beams, and `L5 FLOOD`, all drawing from a rechargeable battery.
  - **Tiered Glowsticks / Flares:** Cycle 4 distinct sizes and light powers with `L1/R1` (or Mouse Wheel / `C`):
    - **Blue (`XL`, 3 max):** Huge cavern-flooding flare (`36 m` range, refills only on rescue).
    - **Cyan (`L`, 8 max):** Bright turquoise area marker (`22 m` range).
    - **Amber (`M`, 14 max):** Balanced warm cave light (`13.5 m` range).
    - **Pink (`S`, 28 max):** Tiny fast-replenishing trail breadcrumb (`6.2 m` range).
  - **Environmental Storytelling:** Flickering realistic wooden torches with rising sparks, weathered expedition signs, closed mountain/pine horizons, and light-reactive horror chalk warnings & doodles across cave walls.
- **Atmospheric Diving Simulation** —
  - Hydrostatic O2 pressure gauge that depletes faster with depth (blue → green → amber → red).
  - Drift currents, slow negative buoyancy, provoked silt-outs near limestone floors, shimmering mid-water haloclines, and swirling seabed sand/pebbles.
  - Ambient cave life: sculpted cave fish (*Silver Cave Tetra*, *Pale Amber Blindfish*, *Jade Reef Darter*, *Cobalt Glidefish*), skittish cave crabs, ferns, swaying kelp, fireflies, and gliding cave birds.
- **Depth-Reactive Audio** — Subtle rhythmic minor-Dorian ambient score that deepens with pressure, clean scuba bubble audio, and gentle cavern echo.
- **Camera Flexibility** — Smooth `SpringArm3D` third-person camera that zooms all the way into **1st-person**.
- **Minimalist Dive HUD** — Flat editorial O2 pressure bar, right-edge hairline Depth-O-Meter, sonar distance readout, headlamp battery strip, and corner key legend.

## Running the Game

Requires **Godot 4.8+** with Forward+ Vulkan support.

```bash
# Default seed (1337)
godot --path .

# Specific numeric seed
godot --path . -- --seed=4242

# Random seed each run
godot --path . -- --seed=random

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
