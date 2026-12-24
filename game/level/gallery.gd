extends Node3D
## Asset gallery: no ghost, no director. Walk around (WASD, mouse) and look at every kit piece.
## L cycles the lighting: bright gallery / moody candlelight / dark (flashlight only, F).
## F9 returns to the scenario menu.

const KIT := "res://assets/kit/%s.gltf"
const PIECES := [
	["wall_4m", "Plain wall"], ["wall_door", "Doorway wall"], ["wall_window", "Lattice window wall"],
	["pillar", "Pillar"], ["bed", "Bed"], ["chest", "Chest"], ["diya_stand", "Lamp stand"], ["rubble", "Fallen masonry"], ["locker", "Closet (game locker)"],
]

var player: Player
var env: Environment
var _lights: Array[OmniLight3D] = []
var _sun: DirectionalLight3D
var _mode := 0
var _help: Label


func _ready() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.03, 0.04)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.fog_enabled = true
	env.fog_light_color = Color(0.1, 0.11, 0.12)
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-50, 30, 0)
	add_child(_sun)

	var floor_body := StaticBody3D.new()
	var fm := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(80, 0.5, 30)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.13, 0.12, 0.11)
	mat.roughness = 1.0
	bm.material = mat
	fm.mesh = bm
	floor_body.add_child(fm)
	var fc := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = bm.size
	fc.shape = bs
	floor_body.add_child(fc)
	floor_body.position = Vector3(18, -0.25, 0)
	add_child(floor_body)

	var x := 0.0
	for p in PIECES:
		var node: Node3D
		if p[0] == "locker":
			var l := Locker.new()
			l.rotation.y = 0.0
			node = l
		else:
			var path: String = KIT % p[0]
			if not ResourceLoader.exists(path):
				continue
			node = load(path).instantiate()
			for m in node.find_children("*", "MeshInstance3D", true, false):
				(m as MeshInstance3D).create_trimesh_collision()
		node.position = Vector3(x, 0, 0)
		add_child(node)
		var label := Label3D.new()
		label.text = p[1]
		label.font_size = 48
		label.pixel_size = 0.004
		label.position = Vector3(x, 4.1, 0)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		add_child(label)
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(x + 0.8, 2.8, 2.4)
		lamp.omni_range = 7.0
		add_child(lamp)
		_lights.append(lamp)
		x += 5.0

	player = Player.new()
	player.position = Vector3(2, 0.05, 6)   # in front of the row, looking down -Z
	add_child(player)

	var layer := CanvasLayer.new()
	_help = Label.new()
	_help.position = Vector2(12, 8)
	_help.add_theme_color_override("font_color", Color(1, 0.9, 0.6))
	_help.add_theme_color_override("font_outline_color", Color.BLACK)
	_help.add_theme_constant_override("outline_size", 4)
	layer.add_child(_help)
	add_child(layer)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("mode="):
			_mode = int(a.substr(5))
	_apply_mode()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_L:
		_mode = (_mode + 1) % 3
		_apply_mode()


func _apply_mode() -> void:
	var names := ["Bright gallery", "Moody candlelight", "Dark: flashlight only (F)"]
	match _mode:
		0:
			_sun.light_energy = 1.0
			env.ambient_light_color = Color(0.5, 0.5, 0.55)
			env.ambient_light_energy = 0.8
			env.fog_density = 0.0
			for l in _lights:
				l.light_energy = 2.0
				l.light_color = Color(1.0, 0.95, 0.9)
		1:
			_sun.light_energy = 0.0
			env.ambient_light_color = Color(0.2, 0.22, 0.28)
			env.ambient_light_energy = 0.25
			env.fog_density = 0.02
			for l in _lights:
				l.light_energy = 1.6
				l.light_color = Color(1.0, 0.6, 0.3)
		2:
			_sun.light_energy = 0.0
			env.ambient_light_color = Color(0.1, 0.1, 0.12)
			env.ambient_light_energy = 0.05
			env.fog_density = 0.03
			for l in _lights:
				l.light_energy = 0.0
	_help.text = "ASSET GALLERY (no ghost)   Lighting: %s   L = change   F = flashlight   WASD / mouse   Shift sprint   Esc frees mouse   F9 menu" % names[_mode]
