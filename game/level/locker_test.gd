extends "res://level/test_level.gd"
## Closet test: ONE locker room, a long corridor, and the ghost's room. You start hidden.
##
##   [ locker room ]  (locker on the north wall)
##        |
##   [   corridor  ]  12 m: the ghost's approach (your warning time)
##        |
##   [ ghost room  ]  she starts here
##
## Keys:  1 she comes to listen (did NOT see you enter)   2 she SAW you enter
##        3 send her back to her room    A auto-visits on/off    R restart
##        Hold Q while hidden: peek through the cracks (she can see your eye if close)

var _locker: Locker
var auto := true          # she keeps coming back on her own (A toggles)
var _wait := 5.0
var _help: Label


func _init() -> void:
	player_start = Vector3(0, 0.05, -4.5)
	ghost_start = Vector3(0, 0.0, 17.0)
	patrol_points.assign([Vector3(-3, 0, 15.5), Vector3(3, 0, 18.5), Vector3(0, 0, 16.5)])


func _build_rooms() -> void:
	_room(Rect2(-5, -8, 10, 8), {"s": [[0, 2]]}, [], true)        # locker room
	_room(Rect2(-1, 0.3, 2, 12.0), {}, ["n", "s"], true)           # corridor (shares the walls)
	_room(Rect2(-5, 12.6, 10, 8), {"n": [[0, 2]]}, [], true)       # ghost room


func _build_props() -> void:
	_box(Vector3(-3.2, 0.65, -4.5), Vector3(1.6, 1.3, 1.0), _prop_mat)   # a crate for atmosphere
	_box(Vector3(3.5, 0.65, 15.0), Vector3(1.6, 1.3, 1.0), _prop_mat)


func _build_lockers() -> void:
	_locker = Locker.new()
	_locker.position = Vector3(0, 0, -7.5)
	_locker.rotation.y = atan2(0.0, 1.0)  # opening faces south, into the room
	nav_region.add_child(_locker)


func _in_courtyard(_pos: Vector3) -> bool:
	return false  # everything here is indoors


func _after_spawn() -> void:
	director.set_process(false)  # the test controls the ghost, not the pacing system
	var help := Label.new()
	_help = help
	_refresh_help()
	help.position = Vector2(12, 8)
	help.add_theme_color_override("font_color", Color(1, 0.9, 0.6))
	help.add_theme_color_override("font_outline_color", Color.BLACK)
	help.add_theme_constant_override("outline_size", 4)
	var layer := CanvasLayer.new()
	layer.layer = 20
	layer.add_child(help)
	add_child(layer)
	overlay.add_button("1: She comes to listen", func(): _send_ghost(false))
	overlay.add_button("2: She saw you enter", func(): _send_ghost(true))
	overlay.add_button("3: Send her away", _ghost_away)
	# Start already inside the locker (the ghost wakes up a moment later).
	await get_tree().physics_frame
	player.global_position = player_start
	player.rotation.y = 0.0
	player._enter_locker(_locker)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.keycode:
		KEY_1: _send_ghost(false)
		KEY_2: _send_ghost(true)
		KEY_3: _ghost_away()
		KEY_A:
			auto = not auto
			_wait = 3.0
			_refresh_help()
		KEY_R: get_tree().reload_current_scene()


func _send_ghost(saw_you_enter: bool) -> void:
	if not player.is_hidden:
		return  # get back in the locker first (click on it)
	# Test shortcut: start her partway down the corridor so repeats are quick.
	if ghost.global_position.z > 10.0:
		ghost.global_position = Vector3(0, 0, 10.0)
	ghost.debug_check_locker(_locker, saw_you_enter)


func _ghost_away() -> void:
	ghost.global_position = ghost_start
	ghost._enter(Ghost.State.PATROL)


func _refresh_help() -> void:
	_help.text = "CLOSET TEST   AUTO visits: %s (A)\n1 she comes to listen   2 she saw you enter   3 send her away   R restart   F9 menu\nHold Q in the locker: peek through the cracks. Close up, she can see your eye." % ("ON" if auto else "off")


## Auto mode: while you are hidden and she is off wandering, she returns to listen every so often.
func _process(delta: float) -> void:
	super(delta)  # keep the base level's fog update
	if not auto or ghost == null or not ghost.active or not player.is_hidden:
		return
	var far: bool = ghost.global_position.distance_to(_locker.global_position) > 12.0
	if ghost.state == Ghost.State.PATROL and far:
		_wait -= delta
		if _wait <= 0.0:
			_wait = 6.0
			_send_ghost(false)
