extends Node
## Difficulty presets. Everything tunable per difficulty lives here.
##   peek_grace   seconds of peeking (lean / over cover) she cannot see, but ONLY spent
##                while she is actually watching (facing you, in range, clear line)
##   peek_cooldown seconds after using it before it starts to refill
##   notice_time  (unused now)
##   spot_grace   seconds she stares before rushing you, at ~12 m (shorter close up, longer far away)
##   sight_mult   multiplies how far she can see
##   locker_chance chance she opens a given hiding spot while searching near it
##   breath_time  seconds you can hold your breath in a hiding spot

signal changed(level_name: String)

const PRESETS := {
	"Easy":   {"peek_grace": 1.0,  "peek_cooldown": 2.0, "notice_time": 0.50, "spot_grace": 3.0, "sight_mult": 0.8, "locker_chance": 0.15, "breath_time": 20.0},
	"Normal": {"peek_grace": 0.6,  "peek_cooldown": 3.0, "notice_time": 0.30, "spot_grace": 2.0, "sight_mult": 1.0, "locker_chance": 0.25, "breath_time": 15.0},
	"Hard":   {"peek_grace": 0.25, "peek_cooldown": 4.0, "notice_time": 0.15, "spot_grace": 1.2, "sight_mult": 1.2, "locker_chance": 0.40, "breath_time": 11.0},
}

var current := "Normal"


func value(key: String) -> float:
	return PRESETS[current][key]


func set_level(level_name: String) -> void:
	if PRESETS.has(level_name):
		current = level_name
		changed.emit(level_name)
