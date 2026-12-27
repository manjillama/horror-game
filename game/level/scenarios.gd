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
		"name": "Challenge: find the relics, free her",
		"desc": "Palace layout. Find 4 hidden relics without being caught, then perform the rite at the well.",
		"path": "res://level/challenge_level.tscn",
	},
	{
		"name": "Palace (free roam, no ghost)",
		"desc": "Courtyard, hall, two wings, six closets and four beds. Nothing hunts you: explore the palace.",
		"path": "res://level/palace_level.tscn",
	},
]
