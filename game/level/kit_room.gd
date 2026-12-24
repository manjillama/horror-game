extends "res://level/test_level.gd"
## One small room built from the Blender kit (assets/kit/*.glb), to judge the look and scale.

const KIT := "res://assets/kit/%s.gltf"


func _init() -> void:
	player_start = Vector3(0, 0.05, 1.5)
	ghost_start = Vector3(2, 0, -2)
	patrol_points.assign([Vector3(-2, 0, -2), Vector3(2, 0, -2), Vector3(2, 0, 2), Vector3(-2, 0, 2)])


func _in_courtyard(_pos: Vector3) -> bool:
	return false


func _build_rooms() -> void:
	# 8 x 8 m interior; each wall is two 4 m kit pieces. South wall has the doorway.
	_place("wall_window", Vector3(-2, 0, -4.15), 0.0)
	_place("wall_4m", Vector3(2, 0, -4.15), 0.0)
	_place("wall_door", Vector3(-2, 0, 4.15), 0.0)
	_place("wall_4m", Vector3(2, 0, 4.15), 0.0)
	for z in [-2.0, 2.0]:
		_place("wall_4m", Vector3(-4.15, 0, z), PI / 2.0)
		_place("wall_4m", Vector3(4.15, 0, z), PI / 2.0)


func _build_props() -> void:
	_place("pillar", Vector3(-2.5, 0, 0.5), 0.0)
	_place("bed", Vector3(2.5, 0, -2.8), 0.0)
	_place("chest", Vector3(3.4, 0, 1.0), -PI / 2.0)
	_place("diya_stand", Vector3(-1.0, 0, -3.5), 0.0)


func _build_lockers() -> void:
	var l := Locker.new()
	l.position = Vector3(-3.55, 0, -2.5)
	l.rotation.y = atan2(1.0, 0.0)  # opening faces east, into the room
	nav_region.add_child(l)


## Drops a kit piece in the world, with collision so the player and the ghost treat it as solid.
func _place(piece: String, pos: Vector3, yaw: float) -> void:
	var path := KIT % piece
	if not ResourceLoader.exists(path):
		push_warning("kit piece missing: " + path)
		return
	var node: Node3D = load(path).instantiate()
	node.position = pos
	node.rotation.y = yaw
	nav_region.add_child(node)
	for m in node.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).create_trimesh_collision()
