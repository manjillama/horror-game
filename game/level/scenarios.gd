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
		"name": "Full palace",
		"desc": "The whole level: patrols, director pacing, four lockers, cover and fog.",
		"path": "res://level/test_level.tscn",
	},
]
