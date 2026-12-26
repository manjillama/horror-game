extends Node3D
## Grey-box test level, generated from code so layout tweaks are one-line edits.
## Layout (top view, north = -Z):
##
##          [ hall ]--[G]--+
##             |           |
##          [ B corr ]    [H corr]
##             |           |
##  [west]--[courtyard]--[east room]   (loop: courtyard > B > hall > G > H > east room)
##
## Rooms are described by their INTERIOR rectangle. Walls are built just outside it.

const WALL_T := 0.3
const WALL_H := 3.5
const DOOR_H := 2.4

## Where the ghost patrols (all on open floor, spread across the palace).
const PATROL_POINTS: Array[Vector3] = [
	Vector3(-6, 0, -6), Vector3(6, 0, -6), Vector3(-6, 0, 6), Vector3(6, 0, 6),   # courtyard
	Vector3(0, 0, -15),                                                            # corridor B
	Vector3(-5, 0, -27), Vector3(5, 0, -27), Vector3(0, 0, -24),                   # hall
	Vector3(10, 0, -27),                                                           # corridor G
	Vector3(12, 0, -15),                                                           # corridor H
	Vector3(12, 0, -1),                                                            # east room
	Vector3(-12, 0, 1),                                                            # west room
]

## Overridable by scenes that extend this one (see locker_test.gd).
var patrol_points: Array[Vector3] = PATROL_POINTS.duplicate()
var player_start := Vector3(0, 0.05, 6)
var ghost_start := Vector3(0, 0.0, -30)
var overlay: DebugOverlay
## Free roam: no ghost at all (she is parked out of the world and never activated).
var free_roam := false

var player: Player
var ghost: Ghost
var director: Director
var env: Environment
## Fog: thick outside in the courtyard, nearly clear (but dark) inside the rooms.
## Revisit if indoor fog turns out to feel better. The ghost's sight shrinks with fog too.
const INDOOR_FOG := 0.012
var outdoor_fog := 0.07
var nav_region: NavigationRegion3D

var _wall_mat := StandardMaterial3D.new()
var _floor_mat := StandardMaterial3D.new()
var _prop_mat := StandardMaterial3D.new()


func _ready() -> void:
	nav_region = NavigationRegion3D.new()
	add_child(nav_region)

	_wall_mat.albedo_color = Color(0.32, 0.30, 0.28)
	_wall_mat.roughness = 1.0
	_floor_mat.albedo_color = Color(0.16, 0.15, 0.14)
	_floor_mat.roughness = 1.0
	_prop_mat.albedo_color = Color(0.22, 0.18, 0.14)
	_prop_mat.roughness = 1.0

	_build_environment()
	_build_floor()
	_build_rooms()
	_build_props()
	_build_lockers()
	_spawn_actors()
	_start_ai()


# --- Environment ---------------------------------------------------------

func _process(delta: float) -> void:
	if player == null:
		return
	var target := fog_density_at(player.global_position)
	env.fog_density = lerpf(env.fog_density, target, 2.0 * delta)


func fog_density_at(pos: Vector3) -> float:
	return outdoor_fog if _in_courtyard(pos) else INDOOR_FOG


func _in_courtyard(pos: Vector3) -> bool:
	return absf(pos.x) < 8.5 and absf(pos.z) < 8.5


func _build_environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.06, 0.07)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.25, 0.28, 0.32)
	env.ambient_light_energy = 0.12
	env.fog_enabled = true
	env.fog_light_color = Color(0.45, 0.5, 0.55)
	env.fog_density = outdoor_fog
	env.fog_sky_affect = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _build_floor() -> void:
	_box(Vector3(0, -0.25, -12), Vector3(80, 0.5, 80), _floor_mat)


# --- Rooms ----------------------------------------------------------------

func _build_rooms() -> void:
	# name: [x0, z0, x1, z1, gaps, skip sides, ceiling]
	# gap = [center, width]. Sides: n (z0), s (z1), w (x0), e (x1).
	# "skip" = a neighbouring room already provides that wall.
	_room(Rect2(-8, -8, 16, 16), {"n": [[0, 3]], "e": [[0, 2]], "w": [[0, 2]]}, [], false)  # courtyard
	_room(Rect2(-1.5, -21.7, 3, 13.4), {}, ["n", "s"], true)                                  # corridor B
	_room(Rect2(-7, -32, 14, 10), {"s": [[0, 3]], "e": [[-27, 2]]}, [], true)               # hall
	_room(Rect2(7.3, -28, 5.7, 2), {"s": [[12, 2]]}, ["w"], true)                           # corridor G
	_room(Rect2(11, -25.7, 2, 21.4), {}, ["n", "s"], true)                                   # corridor H
	_room(Rect2(8.3, -4, 7.7, 8), {"n": [[12, 2]]}, ["w"], true)                             # east room
	_room(Rect2(-16, -4, 7.7, 8), {}, ["e"], true)                                           # west room


func _room(r: Rect2, gaps: Dictionary, skip: Array, ceiling: bool) -> void:
	var x0 := r.position.x
	var z0 := r.position.y
	var x1 := r.end.x
	var z1 := r.end.y
	var t := WALL_T
	if not skip.has("n"):
		_wall_run(Vector3(x0 - t, 0, z0 - t), Vector3(x1 + t, 0, z0), true, gaps.get("n", []))
	if not skip.has("s"):
		_wall_run(Vector3(x0 - t, 0, z1), Vector3(x1 + t, 0, z1 + t), true, gaps.get("s", []))
	if not skip.has("w"):
		_wall_run(Vector3(x0 - t, 0, z0), Vector3(x0, 0, z1), false, gaps.get("w", []))
	if not skip.has("e"):
		_wall_run(Vector3(x1, 0, z0), Vector3(x1 + t, 0, z1), false, gaps.get("e", []))
	if ceiling:
		_box(Vector3((x0 + x1) / 2.0, WALL_H + 0.1, (z0 + z1) / 2.0),
			Vector3(r.size.x + 2 * t, 0.2, r.size.y + 2 * t), _wall_mat)


## Builds a wall between two corners. `along_x` = wall runs along X (else along Z).
## Gaps are doorways: [center, width] along the run axis, in world coordinates.
func _wall_run(a: Vector3, b: Vector3, along_x: bool, gaps: Array) -> void:
	var start := a.x if along_x else a.z
	var end := b.x if along_x else b.z
	var thick_a := (b.z - a.z) if along_x else (b.x - a.x)
	var cross_c := (a.z + b.z) / 2.0 if along_x else (a.x + b.x) / 2.0

	var sorted := gaps.duplicate()
	sorted.sort_custom(func(p, q): return p[0] < q[0])
	var cursor := start
	for g in sorted:
		var g0: float = g[0] - g[1] / 2.0
		var g1: float = g[0] + g[1] / 2.0
		_wall_seg(cursor, g0, cross_c, thick_a, along_x, 0.0, WALL_H)
		if g.size() >= 4:   # a window: [centre, width, sill height, top height]
			_register_window(along_x, g[0], cross_c, g[1], g[2], g[3])
			_wall_seg(g0, g1, cross_c, thick_a, along_x, 0.0, g[2])
			_wall_seg(g0, g1, cross_c, thick_a, along_x, g[3], WALL_H)
		else:
			_wall_seg(g0, g1, cross_c, thick_a, along_x, DOOR_H, WALL_H)  # lintel over doorway
		cursor = g1
	_wall_seg(cursor, end, cross_c, thick_a, along_x, 0.0, WALL_H)


## A window big enough to climb through becomes a vault point the player can use (see Player).
func _register_window(along_x: bool, centre: float, cross_c: float, width: float, sill: float, top: float) -> void:
	if width < 1.0 or top - sill < 1.2:
		return
	var n := Node3D.new()
	n.position = Vector3(centre, 0, cross_c) if along_x else Vector3(cross_c, 0, centre)
	n.set_meta("axis", Vector3(0, 0, 1) if along_x else Vector3(1, 0, 0))
	n.set_meta("width", width)
	n.add_to_group("vault_window")
	add_child(n)


func _wall_seg(s0: float, s1: float, cross_c: float, thick: float, along_x: bool, y0: float, y1: float) -> void:
	if s1 - s0 < 0.01:
		return
	var mid := (s0 + s1) / 2.0
	var len := s1 - s0
	var h := y1 - y0
	var pos := Vector3(mid, y0 + h / 2.0, cross_c) if along_x else Vector3(cross_c, y0 + h / 2.0, mid)
	var size := Vector3(len, h, thick) if along_x else Vector3(thick, h, len)
	_box(pos, size, _wall_mat)


# --- Props ----------------------------------------------------------------

func _build_props() -> void:
	# Pillars break sightlines in the courtyard and hall.
	for p in [Vector2(-4, -3), Vector2(4, -3), Vector2(-4, 3), Vector2(4, 3)]:
		_box(Vector3(p.x, 1.75, p.y), Vector3(0.9, 3.5, 0.9), _wall_mat)
	for p in [Vector2(-4, -24), Vector2(4, -24), Vector2(-4, -30), Vector2(4, -30)]:
		_box(Vector3(p.x, 1.75, p.y), Vector3(0.9, 3.5, 0.9), _wall_mat)
	# Crates / furniture to crouch behind.
	_box(Vector3(12, 0.65, 2.5), Vector3(1.6, 1.3, 1.0), _prop_mat)
	_box(Vector3(-12, 0.65, -2.5), Vector3(2.0, 1.3, 1.0), _prop_mat)
	_box(Vector3(0, 0.65, -27), Vector3(3.0, 1.3, 1.0), _prop_mat)


## [position, direction the opening faces]. Backs against walls.
func _build_lockers() -> void:
	var spots := [
		[Vector3(-15.5, 0, 0), Vector3(1, 0, 0)],     # west room
		[Vector3(15.5, 0, -2), Vector3(-1, 0, 0)],    # east room
		[Vector3(-6, 0, -31.5), Vector3(0, 0, 1)],    # hall, north wall
		[Vector3(-6, 0, 7.5), Vector3(0, 0, -1)],     # courtyard, south wall
	]
	for sp in spots:
		var l := Locker.new()
		l.position = sp[0]
		l.rotation.y = atan2(sp[1].x, sp[1].z)
		nav_region.add_child(l)


func _spawn_actors() -> void:
	player = Player.new()
	player.position = player_start
	add_child(player)

	ghost = Ghost.new()
	ghost.position = ghost_start
	ghost.player = player
	ghost.fog_at = fog_density_at
	ghost.patrol_points.assign(patrol_points)
	add_child(ghost)
	player.noise_emitted.connect(ghost.hear)

	director = Director.new()
	director.player = player
	director.ghost = ghost
	add_child(director)

	var hud := PeekHud.new()
	hud.player = player
	hud.ghost = ghost
	add_child(hud)

	var sc := Soundscape.new()
	sc.player = player
	sc.ghost = ghost
	add_child(sc)

	overlay = DebugOverlay.new()
	overlay.hud = hud
	overlay.player = player
	overlay.ghost = ghost
	overlay.director = director
	overlay.env = env
	overlay.fog_value = outdoor_fog
	overlay.fog_set = func(v: float): outdoor_fog = v
	add_child(overlay)

	ghost.caught_player.connect(func():
		overlay.show_message("CAUGHT")
		await get_tree().create_timer(2.0).timeout
		get_tree().reload_current_scene())
	_after_spawn()


## Hook for scenes that extend this one: runs once player, ghost and HUD exist.
func _after_spawn() -> void:
	pass


## Bake the navigation mesh from the level colliders, then release the ghost.
func _start_ai() -> void:
	var nm := NavigationMesh.new()
	nm.agent_radius = 0.6
	nm.agent_height = 2.0
	nm.cell_height = 0.1
	nm.agent_max_climb = 0.1         # she cannot step over stools, low walls or the dais: do not route her over them
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN
	nav_region.navigation_mesh = nm
	nav_region.bake_navigation_mesh(false)
	# Wait until the navigation map has actually received the baked mesh:
	# a path from the ghost's spawn to the player's spawn must exist.
	var map := nav_region.get_navigation_map()
	for i in 600:
		await get_tree().physics_frame
		if not NavigationServer3D.map_get_path(map, ghost.global_position, player.global_position, true).is_empty():
			break
	if free_roam:
		ghost.visible = false
		ghost.global_position = Vector3(0, -80, 0)
		director.set_process(false)
		return
	ghost.activate()


# --- Helpers --------------------------------------------------------------

func _box(pos: Vector3, size: Vector3, mat: Material) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat
	mesh.mesh = bm
	body.add_child(mesh)
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	col.shape = bs
	body.add_child(col)
	nav_region.add_child(body)
