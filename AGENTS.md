# Kuhiro: 3D horror game (Godot 4.8)

_Instructions for any AI coding agent (Claude Code, Codex, Cursor, Copilot, Gemini, ...) and for humans. This is the single source of truth; tool-specific files such as `CLAUDE.md` only point here._

Read this first, then `docs/HANDOFF.md` (current state, decisions, what to do next) and `docs/concept.md` (setting, folklore, pillars).

## What this is
A first-person horror game in the spirit of Alien: Isolation: an unscripted hunting ghost, hiding in lockers and under beds, no weapons.
Setting: an abandoned royal palace in a fog-bound forest in Nepal. Target look: **photoreal, PS4/PS5 class**.

**All names and story are working titles and are NOT locked** (palace "Nalini Mahal", game title "Kuhiro", villagers' name for the palace "Kuhiro Kot", ghost "Kichkandi").
Do not hard-code story into gameplay. Names live in `game/autoload/names.gd`. Prototype mechanics first, then story, then art.

## Rules the owner has set (keep following them)
- **Commit and push only when the owner asks.** Never handle, ask for, or echo credentials; git auth is each person's own (keychain).
- **Do not commit the palace layout.** `game/level/palace_level.gd`, `.gd.uid` and `palace_level.tscn` are kept out of git (add them to your own `.git/info/exclude`)
  because the layout depends on level design and objectives that are not decided. The challenge level (`challenge_level.*`) builds on it and is also uncommitted.
  The palace menu entries in `game/level/scenarios.gd` are therefore not committed either. Ask the owner before changing this.
- **Downloads need explicit permission.** Only CC0 sources so far (Poly Haven textures, `dl.polyhaven.org`). No licensed/unlicensed assets without asking.
- Never ask the owner to hand over secrets; use your own tools and accounts.

## Layout
- `game/` Godot project. `autoload/` (names, difficulty), `player/`, `ghost/` (AI + visual design system), `director/` (menace gauge), `hiding/` (lockers, beds), `level/` (levels, scenario menu), `shaders/`, `assets/` (`kit/` Blender glTFs, `ghost/`, `photo/` CC0 PBR sets).
- `tools/blender/` Blender scripts that generate every asset (`make_kit*.py`, `textures*.py`, `make_ghost_real.py`, `export_ghost.py`). Previews are written next to them.
- `tools/tests/` headless harness scripts (see below).
- `docs/` concept, plus rendered references: `ghost_looks/` (current hair), `realism/` (before/after renders).

## Running
- Godot: `/Applications/Godot.app/Contents/MacOS/Godot` (4.8). Blender 5.x: `/Applications/Blender.app/Contents/MacOS/Blender`. Adjust paths on your machine.
- Open `game/` in Godot; the start scene is the scenario menu (`level/scenario_menu.tscn`). **F9 returns to the menu.**
- After adding a script with `class_name`: `Godot --headless --path game --import` first, or it will not resolve.
- Kit: `Blender -b -P tools/blender/make_kit7.py -- --only=shelf,fireplace`. `make_kit5/6/7` import `make_kit` as `K`; later files override earlier pieces with the same name.
- Dev viewer: `res://level/ghost_gallery.tscn` with `-- only=wraith2 cam=full|front|three|bust|hands|claw|nails key=1.3`. Keep the default light (key 1.3, ambient 0.5); raising ambient makes colours look faded.
- Screenshots headless: `Godot --path game <scene> --write-movie out.png --fixed-fps 10 --quit-after 70 --resolution 1920x1080 -- at=x,z,yaw`, take frame `…00000065.png`.

## Tests (`tools/tests/`, run with `Godot --path game --script tools/tests/<file>.gd` after copying/pointing to it)
- `closet_hold_test.gd`: hide in a locker holding breath; expect `[closet:hold] survived 40 s`. Works on committed content.
- `bed_hide_test.gd`, `challenge_win_test.gd` (expect `WON at rite time ~6 s`), `ghost_stuck_test.gd`, `fps_probe.gd` need the **uncommitted** challenge/palace level.
- Measure fps with one process per spot (`fps_probe.gd -- at=x,z,yaw`); teleporting inside one process gives misleading numbers.
- Do not claim a test passed before you have seen its output.

## Key systems and gotchas
- Ghost states: PATROL, INVESTIGATE, SEARCH, HUNT, RETREAT. Seeing the player is game over; the relic (planned) is the only escape once seen (`break_lock()` hook exists).
- Hiding: the player must hold Space (`hold_breath`) while she inspects a locker. If she witnessed the hide she is certain and breath-holding does not help. `crack_sight_range` per locker (bed = 1.6) limits how far she can notice an eye in the dark.
- Ghost visual = `ghost/ghost_design.gd` (`DESIGNS`, current default `wraith2`) applying skin shader, physique (`SkeletonModifier3D`), claws, rags, jewellery, uncanny head motion and floating hair (`hair_float.gdshader`). Model faces +Z; the game rotates it by PI. The owner rejected stick-thin, over-long-limbed, glowing-ember and feral/whipping-hair looks: keep her gaunt, dark, uncanny; hair floats slowly and naturally, hiding the face.
- Levels are built in code from boxes under a runtime-baked NavigationRegion3D. North is -Z, `WALL_H` 3.5. Never place a test point inside a wall (no navmesh there).
- Props use kit glTFs plus Poly Haven photo layers (`PROP_PHOTO` in the palace level). glTF export drops Mix-node tints, so Godot re-applies them (e.g. `brick_exposed`).
- Performance on the dev Mac (M3 Pro, 1080p): about 50-68 fps at most spots with FSR2 at 0.67, TAA off, SSAO/SSIL quality 1, light distance fades. Not the triangles, wall shader or hair; likely screen-space effects, volumetric fog and per-pixel lighting. Untested on PS5-class hardware.
- zsh/macOS: `sed -i ''`, no `timeout`, no PIL; run long jobs in the background.

## Not done yet
See `docs/HANDOFF.md`. Short version: realistic licensed ghost character (waiting on a file + licence from the owner), remaining props still on the old look (bed models except `bed_high`, urns, candles, frames, chandelier, locker model, trees), the relic/escape loop, story, sound.
