class_name Director
extends Node
## Invisible pacing system. Never moves the ghost directly: it only
##  - keeps her away from the player during RELIEF (breathing room), and
##  - nudges her toward the player's general area during PRESSURE.
##
##   RELIEF: menace builds (faster when the player is loud). Ghost avoids the player.
##   PRESSURE: menace is full. Director sends hints until the ghost has engaged
##             and given up (state RETREAT), which starts the next RELIEF.

enum Phase { RELIEF, PRESSURE }

const MENACE_MAX := 100.0
const HINT_AREAS := 3                # hint = one of the N patrol areas nearest the player
## Menace gained per second by player stance.
const MENACE_RATE := {
	Player.Stance.IDLE: 0.8, Player.Stance.CROUCH: 1.2,
	Player.Stance.WALK: 2.0, Player.Stance.RUN: 3.5,
}

var player: Player
var ghost: Ghost
var phase: Phase = Phase.RELIEF
var menace := 0.0
var phase_time := 0.0

## Pacing profile. The defaults are the relaxed "explore" feel; a challenge mode tunes them
## for a ghost that is around much more (see tune_aggressive).
var relief_min_time := 30.0      # guaranteed quiet time, seconds
var relief_avoid_radius := 22.0  # during relief she keeps this far from you
var hint_cooldown := 25.0
var menace_mult := 1.0           # how fast menace builds
var stalk_bias := 0.0            # during pressure: chance she patrols near you, not just anywhere
var absence_limit := 0.0         # >0: if she has not come near you for this long, she is sent your way

var _hint_cooldown := 0.0
var _absent := 0.0


func _ready() -> void:
	ghost.state_changed.connect(_on_ghost_state)
	ghost.avoid_radius = relief_avoid_radius


func _process(delta: float) -> void:
	if not ghost.active:
		return
	phase_time += delta
	if ghost.global_position.distance_to(player.global_position) < 15.0:
		_absent = 0.0
	else:
		_absent += delta
		if absence_limit > 0.0 and _absent >= absence_limit and ghost.state == Ghost.State.PATROL:
			_send_hint()                       # she has been away too long: even in relief she drifts your way
			_absent = absence_limit * 0.4
	match phase:
		Phase.RELIEF:
			var rate: float = MENACE_RATE[player.stance]
			if player.flashlight.visible:
				rate += 0.5
			menace = minf(MENACE_MAX, menace + rate * menace_mult * delta)
			if menace >= MENACE_MAX and phase_time >= relief_min_time:
				_begin_pressure()
		Phase.PRESSURE:
			_hint_cooldown -= delta
			if ghost.state == Ghost.State.PATROL and _hint_cooldown <= 0.0:
				_send_hint()


## Debug: skip the wait.
func force_pressure() -> void:
	menace = MENACE_MAX
	phase_time = relief_min_time
	_begin_pressure()


func _begin_pressure() -> void:
	phase = Phase.PRESSURE
	phase_time = 0.0
	ghost.avoid_radius = 0.0
	ghost.stalk_bias = stalk_bias
	_hint_cooldown = 0.0


func _begin_relief() -> void:
	phase = Phase.RELIEF
	phase_time = 0.0
	menace = 0.0
	ghost.avoid_radius = relief_avoid_radius
	ghost.stalk_bias = 0.0


func _send_hint() -> void:
	# Hints name a general AREA (a patrol waypoint near the player), never the
	# player's exact spot, so she arrives in the right neighbourhood and has to search.
	var points: Array[Vector3] = ghost.patrol_points.duplicate()
	points.sort_custom(func(a: Vector3, b: Vector3): return a.distance_to(player.global_position) < b.distance_to(player.global_position))
	ghost.hint(points[randi() % mini(HINT_AREAS, points.size())])
	_hint_cooldown = hint_cooldown


## Challenge pacing: she is a presence in the whole palace, not a rumour on the far side of it.
func tune_aggressive() -> void:
	relief_min_time = 8.0
	relief_avoid_radius = 9.0
	hint_cooldown = 10.0
	menace_mult = 3.0
	absence_limit = 40.0
	stalk_bias = 0.65
	if phase == Phase.RELIEF:
		ghost.avoid_radius = relief_avoid_radius


## The player did something that draws her: taking a relic. Adds menace and, in pressure, an
## immediate hint toward where it happened.
func on_loot(amount: float = 35.0) -> void:
	menace = minf(MENACE_MAX, menace + amount)
	if phase == Phase.PRESSURE:
		_hint_cooldown = 0.0


func _on_ghost_state(new_state: int) -> void:
	# She gave up (searched/hunted and found nothing more): grant breathing room.
	if new_state == Ghost.State.RETREAT:
		_begin_relief()
