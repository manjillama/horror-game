class_name Locker
extends StaticBody3D
## A hiding spot (wardrobe / cupboard). A closed door with thin cracks at eye height to peek through.
## Its local +Z axis points OUT of the opening. Rotate the node to face it any way.

const WIDTH := 1.0
const DEPTH := 0.9
const HEIGHT := 2.0
const WALL := 0.08

var occupied := false
## "closet" (a cupboard with door cracks) or "bed" (you lie under it and see the room at floor level).
var kind := "closet"
## An eye in the dark of this hiding spot is only noticed from this close (the bed is deep in shadow).
var crack_sight_range := 5.0
var eye_y := 1.5               # how high your eye is while hidden here
var exit_dist := 1.1           # where you step out, along the opening
var hide_prompt := "Click to hide"

var _mat := StandardMaterial3D.new()
var _has_model := false
var _glow_mat: StandardMaterial3D
var _glow_light: OmniLight3D
var _glow_bar: MeshInstance3D
var _outline: ShaderMaterial
var _aimed := false
var _hide_light: OmniLight3D
var _beacon: MeshInstance3D
var _beacon_mat: StandardMaterial3D
var _t := randf() * TAU


func _ready() -> void:
	add_to_group("locker")
	if kind == "bed":
		crack_sight_range = 1.6
		_build_bed()
		return
	# The carved Blender model is the visual when it exists; the boxes below then only collide.
	var model_path := "res://assets/kit/locker.gltf"
	if ResourceLoader.exists(model_path):
		var lm: Node = load(model_path).instantiate()
		_upgrade_materials(lm)
		add_child(lm)
		_has_model = true
	_build_handle_glow()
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


## The brass handle glows faintly (it breathes), so a hiding place is recognisable in the dark.
## Looking right at it adds an amber outline.
func _build_handle_glow() -> void:
	_glow_mat = StandardMaterial3D.new()
	_glow_mat.albedo_color = Color(0.9, 0.6, 0.2)
	_glow_mat.emission_enabled = true
	_glow_mat.emission = Color(1.0, 0.62, 0.22)
	_glow_mat.emission_energy_multiplier = 1.0
	var bar := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.04, 0.3, 0.04)
	bm.material = _glow_mat
	bar.mesh = bm
	bar.position = Vector3(0, 0.9, 0.475)
	bar.name = "HandleGlow"
	_glow_bar = bar
	add_child(bar)
	_glow_light = OmniLight3D.new()
	_glow_light.light_color = Color(1.0, 0.65, 0.3)
	_glow_light.omni_range = 3.2
	_glow_light.light_energy = 0.35
	_glow_light.position = Vector3(0, 1.0, 0.9)
	add_child(_glow_light)
	_outline = ShaderMaterial.new()
	_outline.shader = load("res://shaders/outline.gdshader")


func _process(delta: float) -> void:
	_t += delta
	var pulse := 0.65 + 0.35 * sin(_t * 1.6)
	var boost := 1.25 if _aimed else 1.0
	if _beacon != null:
		_beacon.visible = not occupied
	if occupied:
		set_aimed(false)
		boost = 0.0
	if _glow_bar == null:
		if _hide_light != null:
			_hide_light.light_energy = 1.4 if occupied else 0.0
		_glow_light.light_energy = (0.2 + 0.12 * pulse) * boost
		_glow_light.visible = not occupied
		return          # the player is inside: no halo, so the cracks show the room, not a glow
	_glow_light.light_energy = (0.22 + 0.14 * pulse) * boost
	_glow_light.visible = not occupied
	_glow_bar.visible = false             # no lit handle: only the soft light around the piece
	_glow_mat.emission_enabled = not occupied


## A soft, small amber glimmer that can be seen from across a room (and through the fog): a safe place.
func _build_beacon(pos: Vector3) -> void:
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.set_color(1, Color(1, 1, 1, 0))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	gt.width = 128
	gt.height = 128
	_beacon_mat = StandardMaterial3D.new()
	_beacon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beacon_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beacon_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_beacon_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_beacon_mat.disable_fog = true
	_beacon_mat.albedo_texture = gt
	_beacon_mat.albedo_color = Color(1.0, 0.62, 0.25, 0.22)
	_beacon_mat.no_depth_test = false
	var qm := QuadMesh.new()
	qm.size = Vector2(0.42, 0.42)
	qm.material = _beacon_mat
	_beacon = MeshInstance3D.new()
	_beacon.mesh = qm
	_beacon.position = pos
	_beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beacon)


## Called by the player while this locker is what they are looking at (and can use).
func set_aimed(on: bool) -> void:
	if occupied:
		on = false           # never outline the cupboard you are standing inside
	if on == _aimed:
		return
	_aimed = on
	# no outline any more: the faint glow plus the on-screen prompt are the whole hint


## A rotted four-poster you can crawl under. Its skirts hang down to the floor on three sides, so she
## only sees you from the open foot end. The mattress is solid above you.
func _build_bed() -> void:
	eye_y = 0.26
	exit_dist = 1.9
	hide_prompt = "Click to crawl under the bed"
	_has_model = true
	var model_path := "res://assets/kit/bed_high.gltf"
	if ResourceLoader.exists(model_path):
		var m: Node3D = load(model_path).instantiate()
		_upgrade_materials(m)
		m.rotation.y = -PI / 2.0       # foot of the bed toward +Z (the opening)
		add_child(m)
	# collision: mattress slab + the three skirts
	_part(Vector3(0, 0.64, 0), Vector3(1.45, 0.30, 2.45), true)
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color(0.09, 0.05, 0.05)
	cloth.roughness = 1.0
	for spec in [[Vector3(-0.72, 0.3, 0), Vector3(0.04, 0.4, 2.4)], [Vector3(0.72, 0.3, 0), Vector3(0.04, 0.4, 2.4)],
			[Vector3(0, 0.3, -1.2), Vector3(1.44, 0.4, 0.04)]]:
		var col := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = spec[1]
		col.shape = bs
		col.position = spec[0]
		add_child(col)
	# a faint warm glimmer by the foot: the "you can use this" hint
	_glow_mat = StandardMaterial3D.new()
	_glow_light = OmniLight3D.new()
	_glow_light.light_color = Color(1.0, 0.65, 0.3)
	_glow_light.omni_range = 3.2
	_glow_light.light_energy = 0.3
	_glow_light.position = Vector3(0, 0.9, 1.5)
	add_child(_glow_light)
	# moonlight leaking in under the bed while you hide, so you can see the floor and her feet
	_hide_light = OmniLight3D.new()
	_hide_light.light_color = Color(0.55, 0.65, 1.0)
	_hide_light.omni_range = 4.5
	_hide_light.light_energy = 0.0
	_hide_light.position = Vector3(0, 0.55, 2.3)
	add_child(_hide_light)


## Where the ghost stands to open it.
func front_point() -> Vector3:
	return global_position + global_transform.basis.z * (1.3 if kind == "closet" else 1.9)


## Where the player stands inside.
func interior_position() -> Vector3:
	return global_position + global_transform.basis.z * (-0.05 if kind == "closet" else 0.4)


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


## Let the level layer its photo-scanned detail over this model's materials, if it knows how.
func _upgrade_materials(n: Node) -> void:
	var lv := get_tree().current_scene
	if lv != null and lv.has_method("_fix_materials"):
		lv._fix_materials(n)
