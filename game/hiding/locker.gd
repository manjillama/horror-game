class_name Locker
extends StaticBody3D
## A hiding spot (wardrobe / cupboard). Open at the front, with slats you look out through.
## Its local +Z axis points OUT of the opening. Rotate the node to face it any way.

const WIDTH := 1.0
const DEPTH := 0.9
const HEIGHT := 2.0
const WALL := 0.08

var occupied := false

var _mat := StandardMaterial3D.new()


func _ready() -> void:
	add_to_group("locker")
	_mat.albedo_color = Color(0.2, 0.14, 0.1)
	_mat.roughness = 1.0
	# back, left, right, top (the front stays open so you can see out)
	_part(Vector3(0, HEIGHT / 2.0, -DEPTH / 2.0 + WALL / 2.0), Vector3(WIDTH, HEIGHT, WALL), true)
	_part(Vector3(-WIDTH / 2.0 + WALL / 2.0, HEIGHT / 2.0, 0), Vector3(WALL, HEIGHT, DEPTH), true)
	_part(Vector3(WIDTH / 2.0 - WALL / 2.0, HEIGHT / 2.0, 0), Vector3(WALL, HEIGHT, DEPTH), true)
	_part(Vector3(0, HEIGHT - WALL / 2.0, 0), Vector3(WIDTH, WALL, DEPTH), true)
	# slats across the front: look-through gaps between them (visual only)
	for x in [-0.32, 0.0, 0.32]:
		_part(Vector3(x, HEIGHT / 2.0, DEPTH / 2.0 - 0.03), Vector3(0.12, HEIGHT - 0.2, 0.04), false)


## Where the ghost stands to open it.
func front_point() -> Vector3:
	return global_position + global_transform.basis.z * 1.3


## Where the player stands inside.
func interior_position() -> Vector3:
	return global_position - global_transform.basis.z * 0.05


func _part(pos: Vector3, size: Vector3, solid: bool) -> void:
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
