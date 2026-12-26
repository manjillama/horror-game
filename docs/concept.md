# Kuhiro — Concept Sheet (draft)

> **All names below are working titles.** They are defined only in `game/autoload/names.gd`
> (plus `config/name` in `game/project.godot`). Code and scene files use neutral terms
> (palace, ghost, player), so renaming never touches gameplay.

## Setting
- **Nalini Mahal**: original name of the royal palace (Palpa region, Nepal).
- **Kuhiro Kot** ("fog fort"): the name nearby villagers use for the palace now. The game itself is titled **Kuhiro**.
- Abandoned, deep in forest, wrapped in eerie fog 24/7. Rana-era / Newar-style architecture:
  courtyards, carved timber windows, narrow stairwells, storerooms, kitchens, shrine room, cellar.

## Threat
- **Kichkandi**: vengeful spirit of Nepali folklore (feet turned backward).
- Her true name/identity is intentionally undecided (possibly Nalini, a former queen). Do NOT lock this in.
- **Look (working design)**: very tall, thin, hunched; long black hair hides the face
  (a narrow parting shows the nose); feet turned backward; tattered faded-red sari with a trailing hem; overlong arms,
  long fingers, dark claw nails; pale grey-blue skin. Traditional jewellery, tarnished by centuries: septum ring (nath)
  and nostril studs, maang tikka, jhumka earrings, hasuli collar plus green-bead tilhari necklaces and a pendant,
  armlets, stacked red/gold wrist bangles, silver anklets (payal) with bells, toe rings.
  **Realistic version (current)**: `tools/blender/make_ghost_real.py` builds her on the MPFB/MakeHuman human
  (Blender extension MPFB 2.0.18 + makehuman_system_assets_cc0, both free/CC0 output, installed in Blender's own
  folders, not the repo). It reshapes, tints the skin corpse-grey, poses the `game_engine` rig (hunch, backward feet),
  grows ~1500 gravity-fallen hair strands, cloth-simulates the sari, and fits the jewellery. The older primitive Blender-box version was a toy-like dead end and has been removed.
  **Floating shawl (pallu)**: fitted across the chest from the right hip over the left shoulder, then the long end
  hangs in mid-air behind her as if in a wind nobody else feels. It is its own mesh with a per-vertex `float`
  attribute (0 = fitted, 1 = free) so the game can flutter only the free end (vertex shader or bone chain).
  Movement ideas: jerky, uneven gait; head twitches when listening; bangles and anklets can jingle (audio cue).

## Player goal
- Reach the exit / recover an item. Undecided; just needs to give the hunt a direction.

## Design pillars (inspired by Alien: Isolation)
1. **Unscripted hunting.** Kichkandi reacts to sight and sound; no scripted chase sequences.
2. **Director + hunter.** An invisible Director tracks a menace gauge and decides when she closes in and when she backs off, leaving breathing room for progress.
3. **Isolation.** No weapons. Hide, listen, sneak. Fog limits visibility.
4. **Sound first.** Her uneven gait is the early warning; voice mimicry is a lure.

## Folklore -> mechanics
| Folklore | Mechanic |
|---|---|
| Backward feet | Footprints/dust trails mislead: tracks point away from where she's heading |
| Uneven gait | Distinctive footstep audio cue |
| Lures with familiar voice | Voice mimicry pulls player toward her or into dead ends |
| Haunts abandoned places | Zone-based patrol territory; bolder as menace rises |

## Plan
1. Grey-box prototype: player (flashlight, noise levels), Kichkandi (sight/hearing, patrol/search/hunt), Director (menace gauge), hiding spots, one palace wing.
2. Playtest and tune the hunt rhythm.
3. Then story, real environment art, sound.
4. Vertical slice.

## Parked ideas
- **Backward-foot footprints.** Parked: no good in-world reason yet for why she leaves prints, or what reading them gives the player. Wanted: a clear rough idea of where she has been. Revisit once the story/objective loop exists. Rejected for now: "wet trail" (no reason her feet are wet), "lantern reveal" (needs a resource system first).
