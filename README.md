# Kuhiro

A first-person horror prototype (Godot 4) in the spirit of *Alien: Isolation*: an unscripted ghost hunts you through an abandoned, fog-bound palace. No weapons. Hide, listen, hold your breath.

> Names and story are working titles and are not final. See [`docs/concept.md`](docs/concept.md). Working with an AI coding agent on this repo? Read [`AGENTS.md`](AGENTS.md) and [`docs/HANDOFF.md`](docs/HANDOFF.md) first.

## Requirements
- **Godot 4.8** (standard build, not .NET): https://godotengine.org/download
- A GPU with Vulkan, Metal or D3D12 support. The look is heavy (volumetric fog, SSR, SSAO/SSIL, FSR2), so a recent dedicated GPU or Apple Silicon is recommended. Developed on an M3 Pro at roughly 50-68 fps, 1080p.
- **Blender 5.x** is only needed if you want to regenerate the assets in `tools/blender/` (the generated glTFs are already in the repo).
- Git. The repo is about 200 MB because it includes CC0 photo textures and the ghost model.

## Setup
```bash
git clone https://github.com/manjillama/horror-game.git
cd horror-game
```

The first time you open the project Godot imports every asset, which takes a few minutes. You can do it ahead of time from a terminal:
```bash
/Applications/Godot.app/Contents/MacOS/Godot --headless --path game --import
```
(On Windows or Linux use the path to your Godot executable.)

## Run
**From the editor:** open Godot, choose *Import*, select `game/project.godot`, then press **F5**.

**From the terminal:**
```bash
/Applications/Godot.app/Contents/MacOS/Godot --path game
```
The game opens a **scenario menu**; pick a scenario with the mouse or the number keys. **F9 returns to the menu** from anywhere.

### Scenarios in the repo
- **Closet: she comes to listen:** you start hidden in a locker; she visits, listens, leaves. Good for testing hiding.
- **Asset gallery:** walk past every kit piece under different lighting. No ghost.
- **Kit room:** one room built from the Blender kit.
- **Challenge: find the relics, free her:** the full detailed palace. Find 4 hidden relics without being caught, then perform the rite at the well.
- **Palace (free roam, no ghost):** the same palace with nothing hunting you, for exploring and judging the look.

The palace is the challenge-mode map. Story mode will get a different palace and layout later.

## Controls
| Action | Key |
|---|---|
| Move | W A S D |
| Run | Shift |
| Crouch | C |
| Flashlight | F |
| Lean | Q / E |
| Interact (hide, open) | Left mouse button |
| Hold breath (while hidden, when she is near) | Space |
| Peek from a locker | Q |
| Back to menu | F9 |
| Release the mouse | Esc |

## Tests
Headless scripts live in `tools/tests/`. Example (closet test, expects `survived 40 s`):
```bash
/Applications/Godot.app/Contents/MacOS/Godot --path game --script ../tools/tests/closet_hold_test.gd
```
The other scripts use the challenge/palace level. See `AGENTS.md` for details.

## Regenerating assets (optional)
```bash
/Applications/Blender.app/Contents/MacOS/Blender -b -P tools/blender/make_kit7.py -- --only=shelf,fireplace
```
`make_kit.py` to `make_kit7.py` build the kit into `game/assets/kit/`; later files override earlier pieces with the same name. After adding a script that declares a `class_name`, run the headless import command above once.

## Licences
Photo textures in `game/assets/photo/` are CC0 from [Poly Haven](https://polyhaven.com). Everything else was generated in this repo. Do not add assets without checking their licence.

## Troubleshooting
- **"Could not resolve class …":** run the headless `--import` command once.
- **Low frame rate:** lower the render scale in the level's environment setup, or turn off volumetric fog and SSR.
- **Black or missing textures on first launch:** let the import finish, then restart the editor.
