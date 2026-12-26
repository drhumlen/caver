# Cenote Obscura

A serene, eerie third-person **cave exploration and cave-diving search & rescue** game built in **Godot 4.8** (GDScript, Forward+ Vulkan).

Start beneath a starlit aurora sky, descend a claustrophobic spiral tunnel through crystal-filled dry caverns and flooded sumps, and navigate pitch-dark subterranean mazes deep underwater to find and rescue a missing diver — then make it back out alive.

![Cenote Obscura underwater gameplay in The Great Hollow](docs/screenshot.png)

## Features

- **Procedural Seeded Caves** — Every seed reshapes the entire 3D cavern layout: spiral direction, yaw, width, depth scaling (down past `-100 m`), side tunnels, dry entrance chamber chains (`2–4` rooms), and massive flooded cathedrals (*The Great Hollow* and *The Abyssal Vault*).
- **6 Distinct Biomes** — *Glacial Fracture*, *Lush Cenote*, *Silt Labyrinth*, *Obsidian Mirror*, *Slate Cavern*, and *Amber Caldera*, each with unique rock dressing, ice/snow/moss, water clarity, fog, and aurora sky palettes.
- **Pitch-Dark Lighting & Resource Management** —
  - **Headlamp (`0–5`):** Off, `L1 RED` night-vision/stealth, dim-to-high white beams, and `L5 FLOOD`, all drawing from a rechargeable battery.
  - **Glowsticks (`20` active):** Drop cyan, amber, or rose flares underwater or on land to mark routes; gently brush aside when you swim past.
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
| `Scroll` / `C` | Cycle glowstick color (`Cyan · Amber · Rose`) |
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
