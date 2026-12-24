class_name Scenarios
## Registry of isolated test scenarios. To add one, append an entry and make its scene.
## F9 returns to the menu from anywhere.

const MENU := "res://level/scenario_menu.tscn"

const LIST := [
	{
		"name": "Closet: she comes to listen",
		"desc": "You start hidden in a locker. She visits on a timer, listens outside, then leaves.",
		"path": "res://level/locker_test.tscn",
	},
	{
		"name": "Asset gallery (no ghost)",
		"desc": "Walk along a row of every kit piece with lighting presets. Nothing hunts you.",
		"path": "res://level/gallery.tscn",
	},
	{
		"name": "Kit room (Blender assets)",
		"desc": "One room built from the Blender kit: walls, doorway, pillar, bed, locker. Judge the look and scale.",
		"path": "res://level/kit_room.tscn",
	},
	{
		"name": "Palace (old grey-box)",
		"desc": "The first test level: small, four lockers.",
		"path": "res://level/test_level.tscn",
	},
]
