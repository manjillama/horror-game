class_name Locker
extends StaticBody3D
## A hiding spot (wardrobe / cupboard). A closed door with thin cracks at eye height to peek through.
## Its local +Z axis points OUT of the opening. Rotate the node to face it any way.

const WIDTH := 1.0
const DEPTH := 0.9
const HEIGHT := 2.0
const WALL := 0.08

var occupied := false

var _mat := StandardMaterial3D.new()
var _has_model := false


func _ready() -> void:
	add_to_group("locker")
	# The carved Blender model is the visual when it exists; the boxes below then only collide.
	var model_path := "res://assets/kit/locker.gltf"
	if ResourceLoader.exists(model_path):
		add_child(load(model_path).instantiate())
		_has_model = true
	_mat.albedo_color = Color(0.2, 0.14, 0.1)
	_mat.roughness = 1.0
	# back, left, right, top
	_part(Vector3(0, HEIGHT / 2.0, -DEPTH / 2.0 + WALL / 2.0), Vector3(WIDTH, HEIGHT, WALL), true)
	_part(Vector3(-WIDTH / 2.0 + WALL / 2.0, HEIGHT / 2.0, 0), Vector3(WALL, HEIGHT, DEPTH), true)
	_part(Vector3(WIDTH / 2.0 - WALL / 2.0, HEIGHT / 2.0, 0), Vector3(WALL, HEIGHT, DEPTH), true)
	_part(Vector3(0, HEIGHT - WALL / 2.0, 0), Vector3(WIDTH, WALL, DEPTH), true)
	# The front is a closed door with only a narrow band of thin cracks at eye height.
	# Solid parts block you (and her sight); the crack bars are visual only so a line of sight
	# can pass between them. Cracks are 3 cm wide: you can just make out a shape, not a room.
	var fz := DEPTH / 2.0 - 0.03
	_part(Vector3(0, 0.675, fz), Vector3(WIDTH, 1.35, 0.04), true)            # lower door
	_part(Vector3(0, 1.9, fz), Vector3(WIDTH, 0.2, 0.04), true)               # upper door
	for x in [-0.455, 0.455]:
		_part(Vector3(x, 1.575, fz), Vector3(0.09, 0.45, 0.04), true)          # side stiles
	for x in [-0.34, -0.17, 0.0, 0.17, 0.34]:
		_part(Vector3(x, 1.575, fz), Vector3(0.14, 0.45, 0.04), false)         # bars between the cracks


## Where the ghost stands to open it.
func front_point() -> Vector3:
	return global_position + global_transform.basis.z * 1.3


## Where the player stands inside.
func interior_position() -> Vector3:
	return global_position - global_transform.basis.z * 0.05


func _part(pos: Vector3, size: Vector3, solid: bool) -> void:
	if not _has_model:
		var mesh := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		bm.material = _mat
		mesh.mesh = bm
		mesh.position = pos
		add_child(mesh)
	if solid:
		var col := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		col.shape = bs
		col.position = pos
		add_child(col)
