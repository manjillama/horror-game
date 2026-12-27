extends "res://level/test_level.gd"
## The palace layout (working title: Nalini Mahal). Grey-box, still generated from code.
## North is -Z. Two wings mirror each other, so there are loops to run, and to be hunted around:
##
##                 [ main hall ]--HE--+
##    +--HW--[         ]            |
##    |        |   |   |         [ E2 ]
##  [ W2 ]    WN   CN   EN    +- [ E1 ]
##  [ W1 ]     |   |   |      |
##    +--------+--[COURTYARD]--+   (CW / CE corridors join the wings to the courtyard)
##                    gate
##                   (forest)
##
## Loop 1: courtyard > CN > hall > courtyard.   Loop 2/3: courtyard > CW > WN > HW > hall > CN (and east).

const GATE_Z := 10.15

var _lockers: Array = []


func _init() -> void:
	free_roam = true                           # the plain palace is for exploring; the challenge turns her back on
	player_start = Vector3(0, 0.05, 19)       # in the forest, outside the gate
	ghost_start = Vector3(0, 0.0, -28)        # the hall
	patrol_points.assign([
		Vector3(-6, 0, -6), Vector3(6, 0, -6), Vector3(-6, 0, 6), Vector3(6, 0, 6),   # courtyard
		Vector3(0, 0, -15),                                                            # corridor CN
		Vector3(-5, 0, -27), Vector3(5, 0, -27), Vector3(0, 0, -24), Vector3(0, 0, -31),  # hall
		Vector3(-12, 0, -27), Vector3(12, 0, -27),                                     # HW / HE
		Vector3(-16, 0, -20), Vector3(-16, 0, -8), Vector3(-16, 0, 1),                 # WN
		Vector3(16, 0, -20), Vector3(16, 0, -8), Vector3(16, 0, 1),                    # EN
		Vector3(-12, 0, 0), Vector3(12, 0, 0),                                         # CW / CE
		Vector3(-23, 0, -7), Vector3(-22, 0, -19),                                     # W1, W2
		Vector3(23, 0, -7), Vector3(22, 0, -19),                                       # E1, E2
	])


## The forecourt and the forest outside the gate are foggy; every room inside is not.
func _in_courtyard(pos: Vector3) -> bool:
	return pos.z > GATE_Z or (pos.z > -10.3 and absf(pos.x) < 10.3)


func _build_rooms() -> void:
	# Courtyard (open to the sky) with the gate in the south wall.
	_room(Rect2(-10, -10, 20, 20), {"n": [[0, 3]], "s": [[0, 3]], "w": [[0, 3]], "e": [[0, 3]]}, [], false)
	# Corridor CN: courtyard to hall (the hall owns its south wall).
	_room(Rect2(-1.5, -20, 3, 9.7), {}, ["n", "s"], true)
	# Main hall (durbar).
	_room(Rect2(-9, -34, 18, 13.7), {"s": [[0, 3]], "w": [[-27, 3]], "e": [[-27, 3]],
		"n": [[-7, 1.4, 0.9, 3.0], [-2.5, 1.4, 0.9, 3.0], [2.5, 1.4, 0.9, 3.0], [7, 1.4, 0.9, 3.0]]}, [], true)
	_wing(1.0)
	_wing(-1.0)


## One wing, written for the east side; `s = -1` mirrors it to the west.
func _wing(s: float) -> void:
	_rm(s, 10.3, -1.5, 14.2, 1.5, {}, ["w", "e"])                                    # CE: courtyard to the long corridor
	_rm(s, 14.5, -28.5, 17.5, 3.0, {"w": [[0, 3], [-27, 3]], "e": [[-7, 3], [-20, 3]]}, [])  # EN: runs north
	_rm(s, 9.3, -28.5, 14.2, -25.5, {}, ["w", "e"])                                  # HE: long corridor to the hall
	_rm(s, 17.8, -12, 27, -2, {"e": [[-7, 1.4, 0.9, 3.0]], "s": [[22.5, 1.4, 0.9, 3.0]]}, ["w"])                                             # E1: the shrine room
	_rm(s, 17.8, -26, 27, -12.3, {"e": [[-19, 1.4, 0.9, 3.0]], "n": [[20.5, 1.4, 0.9, 3.0]]}, ["w", "s"])                                     # E2: storeroom


## Builds a room from east-wing coordinates, mirroring when s < 0 (sides swap too).
func _rm(s: float, x0: float, z0: float, x1: float, z1: float, gaps: Dictionary, skip: Array) -> void:
	var a := minf(s * x0, s * x1)
	var b := maxf(s * x0, s * x1)
	var g := gaps
	var sk := skip
	if s < 0.0:
		g = {}
		for k in gaps:
			g[{"w": "e", "e": "w"}.get(k, k)] = gaps[k]
		sk = []
		for k in skip:
			sk.append({"w": "e", "e": "w"}.get(k, k))
	# Gaps on north/south walls are along X, so they mirror too.
	if s < 0.0:
		for side in ["n", "s"]:
			if g.has(side):
				var m := []
				for gp in g[side]:
					var ng: Array = gp.duplicate()
					ng[0] = -gp[0]
					m.append(ng)
				g[side] = m
	_room(Rect2(a, z0, b - a, z1 - z0), g, sk, true)


const KIT := "res://assets/kit/%s.gltf"
const TEX := "res://assets/kit/tex/%s.png"

var _wall_shader: ShaderMaterial
var _floor_shader: ShaderMaterial
var _wood_shader: ShaderMaterial
var _white_shader: ShaderMaterial
var _ceiling_shader: ShaderMaterial


## Dress the level with the real Blender kit and textures (falls back to grey if they are missing).
func _build_environment() -> void:
	super()
	_wall_shader = _surface("plaster_brick", 0.3, 1.5, 0.8, "worn_mossy_plasterwall")
	_floor_shader = _surface("stone_old", 0.3, 0.0, 0.0, "mossy_brick_floor")
	_floor_shader.set_shader_parameter("dirt_tex", load(PHOTO % "forest_floor_diff"))
	_floor_shader.set_shader_parameter("dirt_amount", 0.7)
	_wood_shader = _surface("wood_old", 0.5, 0.0, 0.0, "dark_wooden_planks")
	_ceiling_shader = _surface("wood_old", 0.5, 0.0, 0.0, "dark_wooden_planks")
	_ceiling_shader.set_shader_parameter("age_tint", Vector3(0.5, 0.45, 0.42))
	_ceiling_shader.set_shader_parameter("soot_amount", 1.0)
	_ceiling_shader.set_shader_parameter("roughness_value", 0.95)
	_white_shader = _surface("plaster_white", 0.3, 0.9, 1.0, "worn_plaster_wall")
	# NIGHT: the only light is the moon. It floods the open courtyard and pours through the windows
	# and doors; anywhere it cannot reach is black, and that is where the torch earns its keep.
	env.ambient_light_energy = 0.09
	_build_sky()
	env.ambient_light_color = Color(0.30, 0.35, 0.50)
	env.background_color = Color(0.015, 0.02, 0.035)
	# FOG: a thin distance haze, plus real volumetric mist that the moon and the torch light up.
	env.fog_light_color = Color(0.20, 0.25, 0.33)
	env.fog_light_energy = 1.0
	env.fog_sky_affect = 0.12
	outdoor_fog = 0.035
	env.fog_density = outdoor_fog
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.010
	env.volumetric_fog_albedo = Color(0.78, 0.84, 0.95)
	env.volumetric_fog_emission = Color(0.012, 0.016, 0.026)
	env.volumetric_fog_anisotropy = 0.45
	env.volumetric_fog_length = 64.0
	env.volumetric_fog_detail_spread = 1.5
	env.volumetric_fog_ambient_inject = 1.0
	env.volumetric_fog_temporal_reprojection_enabled = true
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 6.0
	env.tonemap_exposure = 1.7
	env.ssao_enabled = true
	env.ssao_radius = 1.4
	env.ssao_intensity = 1.5
	env.ssil_enabled = true
	env.ssil_intensity = 1.0
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.2
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 0.9
	env.ssr_enabled = true
	env.ssr_max_steps = 32
	env.ssr_fade_in = 0.1
	env.ssr_fade_out = 2.0
	env.ssao_detail = 0.6
	env.ssao_horizon = 0.08
	env.ssil_radius = 4.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.glow_normalized = true
	var post := CanvasLayer.new()
	post.layer = -1
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pm := ShaderMaterial.new()
	pm.shader = preload("res://shaders/post_cinematic.gdshader")
	rect.material = pm
	post.add_child(rect)
	add_child(post)
	# Render at 2/3 resolution and rebuild the image with FSR 2 (its temporal pass also does the anti-aliasing).
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED
	get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
	get_viewport().scaling_3d_scale = 0.67
	_add_mist()
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-52, 28, 0)
	moon.light_color = Color(0.55, 0.66, 0.95)
	moon.light_energy = 0.32
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 80.0
	moon.light_volumetric_fog_energy = 1.5
	add_child(moon)


## Rolling ground mist (a fog volume with moving noise), thickest low down.
func _add_mist() -> void:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.08
	var tex := NoiseTexture3D.new()
	tex.noise = noise
	tex.width = 64
	tex.height = 64
	tex.depth = 64
	tex.seamless = true
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/ground_mist.gdshader")
	sm.set_shader_parameter("noise_tex", tex)
	var fv := FogVolume.new()
	fv.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
	fv.size = Vector3(150, 9, 150)
	fv.position = Vector3(0, 4.5, -5)
	fv.material = sm
	add_child(fv)


## Moonlight through a window: a cool, shadowed beam from outside the wall, angled down into the room.
func _room(r: Rect2, gaps: Dictionary, skip: Array, ceiling: bool) -> void:
	super(r, gaps, skip, ceiling)
	for side in gaps:
		for g in gaps[side]:
			if g.size() >= 4:
				_moonbeam(r, side, g)
				_curtain(r, side, g)
	if ceiling:
		_room_lights(r)
		_cobwebs(r, skip)
		_ceiling(r)
		_upper_storey(r)
	elif r.size.x > 15.0:
		_courtyard_ring(r)


## Rooms (not the narrow corridors) get soft natural fill: cool moonlight bleeding in from the windows and
## doorways, plus a faint warm cast from old lamps and embers, so the torch is only essential in corridors.
func _room_lights(r: Rect2) -> void:
	if minf(r.size.x, r.size.y) < 4.5:
		return                                          # corridors stay dark: that is where the torch matters
	var nx := maxi(1, int(round(r.size.x / 7.0)))
	var nz := maxi(1, int(round(r.size.y / 7.0)))
	for i in nx:
		for j in nz:
			var p := Vector3(r.position.x + r.size.x * (i + 0.5) / nx, WALL_H - 0.6, r.position.y + r.size.y * (j + 0.5) / nz)
			var l := OmniLight3D.new()
			l.position = p
			l.light_color = Color(0.55, 0.68, 1.0)
			l.light_energy = 1.1
			l.omni_range = maxf(r.size.x / nx, r.size.y / nz) * 0.95
			l.omni_attenuation = 1.3
			l.shadow_enabled = false
			l.light_volumetric_fog_energy = 0.4
			_fade(l, 16.0, 0.0, 6.0)
			add_child(l)
			var w := OmniLight3D.new()
			w.position = Vector3(p.x, 1.2, p.z)
			w.light_color = Color(1.0, 0.7, 0.4)
			w.light_energy = 0.35
			w.omni_range = 4.5
			w.shadow_enabled = false
			w.light_volumetric_fog_energy = 0.3
			_fade(w, 9.0, 0.0, 4.0)
			add_child(w)


## Light budget: a light fades out (and loses its shadow first) once it is far from the camera,
## so only the handful of lights near the player are ever shaded.
func _fade(l: Light3D, begin: float, shadow_dist: float, length: float) -> void:
	l.distance_fade_enabled = true
	l.distance_fade_begin = begin
	l.distance_fade_length = length
	if shadow_dist > 0.0:
		l.distance_fade_shadow = shadow_dist


func _moonbeam(r: Rect2, side: String, g: Array) -> void:
	var c := Vector3.ZERO
	var out := Vector3.ZERO
	match side:
		"n": c = Vector3(g[0], 0, r.position.y); out = Vector3(0, 0, -1)
		"s": c = Vector3(g[0], 0, r.end.y); out = Vector3(0, 0, 1)
		"w": c = Vector3(r.position.x, 0, g[0]); out = Vector3(-1, 0, 0)
		"e": c = Vector3(r.end.x, 0, g[0]); out = Vector3(1, 0, 0)
	var mid_y: float = (g[2] + g[3]) / 2.0
	var l := SpotLight3D.new()
	l.position = c + out * 3.2 + Vector3(0, mid_y + 2.2, 0)
	add_child(l)
	l.look_at(c - out * 4.0 + Vector3(0, 0, 0), Vector3.UP)
	l.light_color = Color(0.58, 0.70, 1.0)
	l.light_energy = 4.5
	l.spot_range = 20.0
	l.spot_angle = 24.0
	l.spot_attenuation = 0.6
	l.shadow_enabled = true
	l.light_volumetric_fog_energy = 3.0
	_fade(l, 30.0, 18.0, 8.0)


const PHOTO := "res://assets/photo/%s.jpg"

## Real photo-scanned PBR set (Poly Haven, CC0) in place of the procedural texture, when given.
func _photo(m: ShaderMaterial, id: String) -> void:
	m.set_shader_parameter("albedo_tex", load(PHOTO % (id + "_diff")))
	m.set_shader_parameter("normal_tex", load(PHOTO % (id + "_nor")))
	m.set_shader_parameter("rough_tex", load(PHOTO % (id + "_rough")))
	m.set_shader_parameter("use_rough", 1.0)


func _surface(tex: String, scale: float, damp: float, damp_h: float, photo := "") -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/worn_surface.gdshader")
	if ResourceLoader.exists(TEX % (tex + "_albedo")):
		m.set_shader_parameter("albedo_tex", load(TEX % (tex + "_albedo")))
		m.set_shader_parameter("normal_tex", load(TEX % (tex + "_normal")))
	m.set_shader_parameter("uv_scale", scale)
	m.set_shader_parameter("damp_amount", damp)
	m.set_shader_parameter("damp_height", 1.3 if damp_h == 0.0 else damp_h)
	if photo != "":
		_photo(m, photo)
	return m


## Walls, floors and props get the shader materials (they hide the texture tiling).
func _box(pos: Vector3, size: Vector3, mat: Material) -> void:
	# Solid walls hide what is behind them: tell the renderer so rooms she cannot see are not drawn.
	if (mat == _wall_mat and size.y >= 2.0 and minf(size.x, size.z) >= 0.15) or (mat == _floor_mat and minf(size.x, size.z) >= 2.0):
		var occ := OccluderInstance3D.new()
		var bo := BoxOccluder3D.new()
		bo.size = size
		occ.occluder = bo
		occ.position = pos
		add_child(occ)
	if mat == _wall_mat and _wall_shader != null:
		mat = _wall_shader
	elif mat == _floor_mat and _floor_shader != null:
		mat = _floor_shader
	elif mat == _prop_mat and _wood_shader != null:
		mat = _wood_shader
	super(pos, size, mat)


## A kit model as scenery. `collider` (size) makes it solid with a simple box; zero = walk-through.
func _model(piece: String, pos: Vector3, yaw: float, collider := Vector3.ZERO, coff := Vector3.ZERO) -> void:
	piece = _variant(piece)
	var path := KIT % piece
	if not ResourceLoader.exists(path):
		return
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation.y = yaw
	nav_region.add_child(body)
	var vis: Node = load(path).instantiate()
	_fix_materials(vis)
	body.add_child(vis)
	if collider != Vector3.ZERO:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = collider
		cs.shape = bs
		cs.position = coff + Vector3(0, collider.y / 2.0, 0)
		body.add_child(cs)


## Pick one of several differently-damaged versions of a model so nothing repeats.
func _variant(piece: String) -> String:
	match piece:
		"pillar": return ["pillar", "pillar_b", "pillar_c"].pick_random()
		"rubble": return ["rubble", "rubble_b", "rubble_c"].pick_random()
		"chest": return ["chest", "chest_b"].pick_random()
	return piece


func _build_props() -> void:
	# Courtyard: pillars, the well-head, fallen masonry, the well.
	for p in [Vector2(-5, -4), Vector2(5, -4), Vector2(-5, 4), Vector2(5, 4)]:
		_model("pillar", Vector3(p.x, 0, p.y), randf() * TAU, Vector3(1.0, 3.5, 1.0))
	_box(Vector3(0, 0.45, 0), Vector3(1.6, 0.9, 1.6), _wall_mat)
	for p in [Vector3(-7.5, 0, -7.5), Vector3(6.5, 0, 7.0), Vector3(-7.5, 0, 5.5), Vector3(7.5, 0, -3.5)]:
		_model("rubble", p, randf() * TAU)
	# Hall: pillars, a long table, a dais.
	for p in [Vector2(-5, -24), Vector2(5, -24), Vector2(-5, -30), Vector2(5, -30)]:
		_model("pillar", Vector3(p.x, 0, p.y), randf() * TAU, Vector3(1.0, 3.5, 1.0))
	for tx in [-0.9, 0.9]:
		_model("table", Vector3(tx, 0, -27), 0.0, Vector3(1.6, 0.85, 0.8))
	_model("stool", Vector3(-1.4, 0, -25.9), 0.4, Vector3(0.45, 0.45, 0.45))
	_model("stool", Vector3(0.6, 0, -28.2), 2.0, Vector3(0.45, 0.45, 0.45))
	_model("stool", Vector3(1.9, 0, -25.8), 1.0, Vector3(0.45, 0.45, 0.45))
	_box(Vector3(0, 0.2, -32.6), Vector3(7, 0.4, 2.0), _prop_mat)
	_model("rubble", Vector3(6.5, 0, -29), 1.0)
	# East shrine (E1): an altar with a chest. West shrine (W1): a rotted bed.
	_box(Vector3(22.5, 0.6, -7), Vector3(2.4, 1.2, 1.0), _wall_mat)
	_model("chest", Vector3(19.5, 0, -4), 0.4, Vector3(1.0, 0.8, 0.6))
	_model("chest", Vector3(-19.5, 0, -4), -0.3, Vector3(1.0, 0.8, 0.6))
	# Storeroom (E2): chests and rubble. Library (W2): two rows of shelves.
	_model("chest", Vector3(23, 0, -22), 0.6, Vector3(1.0, 0.8, 0.6))
	_model("chest", Vector3(24.8, 0, -16), -1.2, Vector3(1.0, 0.8, 0.6))
	_model("rubble", Vector3(21.5, 0, -14.5), 0.5)
	for z in [-22.0, -17.0]:
		for x in [-23.7, -21.2]:
			_model("shelf", Vector3(x, 0, z), 0.0, Vector3(2.3, 2.2, 0.45))
	# Fallen masonry in the corridors (walk-through, so she never gets stuck on it).
	for p in [Vector3(0.9, 0, -14.5), Vector3(-16.5, 0, -12), Vector3(16.5, 0, -3), Vector3(-12, 0, 0.8)]:
		_model("rubble", p, randf() * TAU)
	_dress_interior()
	_dress_more()
	_porticos()
	_build_forest()
	_flush_architecture()


func _build_lockers() -> void:
	# [position, direction the opening faces]. Backs against walls.
	var spots := [
		[Vector3(26.55, 0, -9), Vector3(-1, 0, 0)],     # E1
		[Vector3(-26.55, 0, -4), Vector3(1, 0, 0)],     # W1
		[Vector3(23, 0, -25.55), Vector3(0, 0, 1)],     # E2
		[Vector3(-23, 0, -25.55), Vector3(0, 0, 1)],    # W2
		[Vector3(-5, 0, -33.55), Vector3(0, 0, 1)],     # hall
		[Vector3(-6, 0, 9.55), Vector3(0, 0, -1)],      # courtyard
	]
	var beds := [
		[Vector3(-24.6, 0, -7.0), Vector3(1, 0, 0)],      # W1: head to the west wall
		[Vector3(19.6, 0, -10.8), Vector3(0, 0, 1)],      # E1: head to the north wall
		[Vector3(-19.6, 0, -24.5), Vector3(0, 0, 1)],     # W2 (library): a servant's cot
		[Vector3(7.3, 0, -22.9), Vector3(0, 0, -1)],      # hall: a daybed by the dais steps
	]
	for sp in beds:
		var b := Locker.new()
		b.kind = "bed"
		b.position = sp[0]
		b.rotation.y = atan2(sp[1].x, sp[1].z)
		nav_region.add_child(b)
		_lockers.append(b)
	for sp in spots:
		var l := Locker.new()
		l.position = sp[0]
		l.rotation.y = atan2(sp[1].x, sp[1].z)
		nav_region.add_child(l)
		_lockers.append(l)


# --- Dressing: upper floor, roofs, wall decor, forest -------------------------------------

var _deco_root: Node3D
var _roof_mat := StandardMaterial3D.new()
var _dark_win := StandardMaterial3D.new()
var _win_mesh := BoxMesh.new()


func _deco_node() -> Node3D:
	if _deco_root == null:
		_deco_root = Node3D.new()
		_deco_root.name = "Deco"
		add_child(_deco_root)       # outside the nav region: decoration never carves the navmesh
		_roof_mat.albedo_color = Color(0.15, 0.085, 0.07)
		_roof_mat.roughness = 1.0
		_dark_win.albedo_color = Color(0.005, 0.005, 0.008)
		_dark_win.roughness = 1.0
		_win_mesh.size = Vector3(1.0, 1.7, 0.12)
		_win_mesh.material = _dark_win
	return _deco_root


## A kit model with no collision and no navmesh effect.
func _deco(piece: String, pos: Vector3, yaw := 0.0, scl := 1.0, flip := false, roll := 0.0) -> Node3D:
	var path := KIT % piece
	if not ResourceLoader.exists(path):
		return null
	var n: Node3D = load(path).instantiate()
	n.position = pos
	n.rotation.y = yaw
	n.rotation.x = roll
	n.scale = Vector3(-scl if flip else scl, scl, scl)
	_fix_materials(n)
	_deco_node().add_child(n)
	return n


## Photo-scanned detail layered over each prop's baked, aged texture: the photo's albedo multiplies in
## (grain, pitting, weave), its normal map adds real relief, its roughness map breaks up the sheen.
const PROP_PHOTO := {
	"wood": "dark_wooden_planks", "stone": "mossy_brick_floor", "wall": "worn_mossy_plasterwall",
	"plaster_white": "worn_plaster_wall", "brass_t": "rusty_metal_02", "iron_t": "rusty_metal_02", "iron": "rusty_metal_02",
	"clay_old": "clay_floor_001", "cloth": "rough_linen", "mattress_t": "rough_linen",
	"book_t0": "brown_leather", "book_t1": "brown_leather", "book_t2": "brown_leather", "book_t3": "brown_leather", "book_t4": "brown_leather",
}

func _photo_prop(m: BaseMaterial3D) -> void:
	if m.has_meta("photo_done"):
		return
	if m.resource_name == "brick_exposed":     # soot and damp: the glTF cannot carry the tint
		m.set_meta("photo_done", true)
		m.albedo_color = Color(0.5, 0.46, 0.44)
		return
	var id: String = PROP_PHOTO.get(m.resource_name, "")
	if id == "":
		return
	m.set_meta("photo_done", true)
	m.detail_enabled = true
	m.detail_albedo = load(PHOTO % (id + "_diff"))
	m.detail_normal = load(PHOTO % (id + "_nor"))
	m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	m.detail_uv_layer = BaseMaterial3D.DETAIL_UV_1
	m.albedo_color = m.albedo_color * 1.8
	if m.roughness_texture == null:
		m.roughness_texture = load(PHOTO % (id + "_rough"))
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.roughness = clampf(m.roughness * 1.2, 0.0, 1.0)


## Alpha-cut sprite materials (named card_*) become scissor-tested, double-sided and anti-aliased.
func _fix_materials(n: Node) -> void:
	if n is MeshInstance3D and n.mesh != null:
		for i in n.mesh.get_surface_count():
			var m: Material = n.mesh.surface_get_material(i)
			if m is BaseMaterial3D:
				_photo_prop(m)
			if m is BaseMaterial3D and m.resource_name.begins_with("card_"):
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				m.alpha_scissor_threshold = 0.5
				m.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
				m.cull_mode = BaseMaterial3D.CULL_DISABLED
				m.metallic_specular = 0.2
				m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				m.backlight_enabled = false
	for c in n.get_children():
		_fix_materials(c)


## Many copies of one kit model in a single draw call. Returns nothing; `xf` are world transforms.
func _scatter(piece: String, xf: Array, vis_end := 90.0) -> void:
	if xf.is_empty() or not ResourceLoader.exists(KIT % piece):
		return
	var inst: Node = load(KIT % piece).instantiate()
	_fix_materials(inst)
	var mi := _first_mesh(inst)
	if mi == null:
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mi.mesh
	mm.instance_count = xf.size()
	for i in xf.size():
		mm.set_instance_transform(i, xf[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.visibility_range_end = vis_end
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_deco_node().add_child(mmi)
	inst.free()


func _first_mesh(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		return n
	for c in n.get_children():
		var r := _first_mesh(c)
		if r != null:
			return r
	return null


## Wall-mounted piece: `p` is on the wall surface, `dir` points out into the room.
func _on_wall(piece: String, p: Vector3, dir: Vector3, y := 0.0) -> void:
	_deco(piece, p + dir * 0.02 + Vector3(0, y, 0), atan2(dir.x, dir.z))


func _vis_box(pos: Vector3, size: Vector3, mat: Material) -> void:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	bm.material = mat
	m.mesh = bm
	m.position = pos
	_deco_node().add_child(m)


## Classic corner webs, anchored where the ceiling meets two walls. Sparse on purpose: a web is only ever
## attached to something, never hanging in mid air.
func _cobwebs(r: Rect2, skip: Array) -> void:
	var x0 := r.position.x
	var x1 := r.end.x
	var z0 := r.position.y
	var z1 := r.end.y
	var top := WALL_H - 0.02
	var pieces := ["cobweb", "cobweb_b", "cobweb_orb"]
	# each corner has a web on one wall or both; local +x runs along the wall away from the corner
	var spec := [
		["n", Vector3(x0, top, z0 + 0.04), 0.0, false], ["w", Vector3(x0 + 0.04, top, z0), -PI / 2.0, false],
		["n", Vector3(x1, top, z0 + 0.04), 0.0, true], ["e", Vector3(x1 - 0.04, top, z0), -PI / 2.0, false],
		["s", Vector3(x0, top, z1 - 0.04), PI, true], ["w", Vector3(x0 + 0.04, top, z1), -PI / 2.0, true],
		["s", Vector3(x1, top, z1 - 0.04), PI, false], ["e", Vector3(x1 - 0.04, top, z1), -PI / 2.0, true]]
	for sp in spec:
		if skip.has(sp[0]) or randf() > 0.6:
			continue
		_deco(pieces[randi() % 3], sp[1], sp[2], randf_range(0.9, 1.7), sp[3])


func _curtain(r: Rect2, side: String, g: Array) -> void:
	var p := Vector3.ZERO
	var d := Vector3.ZERO
	match side:
		"n": p = Vector3(g[0], 0, r.position.y); d = Vector3(0, 0, 1)
		"s": p = Vector3(g[0], 0, r.end.y); d = Vector3(0, 0, -1)
		"w": p = Vector3(r.position.x, 0, g[0]); d = Vector3(1, 0, 0)
		"e": p = Vector3(r.end.x, 0, g[0]); d = Vector3(-1, 0, 0)
	if randf() < 0.8:
		_on_wall("curtain", p, d)


## The floor above: a white-plastered upper storey, with moulded windows, string courses, a cornice and a hip roof.
var _xf := {"window_classic": [], "balustrade": [], "jharokha": []}


func _upper_storey(r: Rect2) -> void:
	_deco_node()
	var t := WALL_T
	var x0 := r.position.x - t
	var x1 := r.end.x + t
	var z0 := r.position.y - t
	var z1 := r.end.y + t
	var y0 := WALL_H + 0.2
	var h := 3.4
	var mat: Material = _white_shader if _white_shader != null else _wall_mat
	var cx := (x0 + x1) / 2.0
	var cz := (z0 + z1) / 2.0
	_vis_box(Vector3(cx, y0 + h / 2.0, cz), Vector3(x1 - x0, h, z1 - z0), mat)
	_vis_box(Vector3(cx, y0 + 0.1, cz), Vector3(x1 - x0 + 0.3, 0.25, z1 - z0 + 0.3), mat)            # string course
	_vis_box(Vector3(cx, y0 + h - 0.12, cz), Vector3(x1 - x0 + 0.5, 0.3, z1 - z0 + 0.5), mat)        # cornice
	_vis_box(Vector3(cx, y0 + h - 0.32, cz), Vector3(x1 - x0 + 0.25, 0.14, z1 - z0 + 0.25), mat)
	# Moulded windows, one per bay (about every 3.6 m).
	var n := int((x1 - x0) / 3.6)
	for i in n:
		var x := x0 + (x1 - x0) * (i + 0.5) / n
		_upper_window(Vector3(x, y0 + 0.35, z0), Vector3(0, 0, -1))
		_upper_window(Vector3(x, y0 + 0.35, z1), Vector3(0, 0, 1))
	n = int((z1 - z0) / 3.6)
	for i in n:
		var z := z0 + (z1 - z0) * (i + 0.5) / n
		_upper_window(Vector3(x0, y0 + 0.35, z), Vector3(-1, 0, 0))
		_upper_window(Vector3(x1, y0 + 0.35, z), Vector3(1, 0, 0))
	# Corner pilasters.
	for cxz in [Vector2(x0, z0), Vector2(x1, z0), Vector2(x0, z1), Vector2(x1, z1)]:
		_vis_box(Vector3(cxz.x, y0 + h / 2.0, cxz.y), Vector3(0.55, h, 0.55), mat)
	_hip_roof(x0 - 0.9, x1 + 0.9, z0 - 0.9, z1 + 0.9, y0 + h)
	if (x1 - x0) > 6.0 and (z1 - z0) > 6.0 and (x1 - x0) * (z1 - z0) < 200.0:
		_deco("finial", Vector3(cx, y0 + h + 1.1, cz), 0.0, 1.6)


func _upper_window(p: Vector3, d: Vector3) -> void:
	if randf() < 0.1:
		return                      # a bay that has been bricked up
	(_xf["window_classic"] as Array).append(Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)).scaled(Vector3.ONE * 0.85), p + d * 0.01))


## Hand the collected windows, balustrades and so on to the GPU as single draw calls.
func _flush_architecture() -> void:
	for k in _xf:
		_scatter(k, _xf[k], 140.0)


func _hip_roof(x0: float, x1: float, z0: float, z1: float, y: float) -> void:
	var w := x1 - x0
	var dpt := z1 - z0
	var ridge := minf(w, dpt) * 0.35
	var rh := clampf(minf(w, dpt) * 0.35, 0.9, 2.4)
	var cx := (x0 + x1) / 2.0
	var cz := (z0 + z1) / 2.0
	var a: Vector3
	var b: Vector3
	if w >= dpt:
		a = Vector3(x0 + dpt / 2.0, y + rh, cz)
		b = Vector3(x1 - dpt / 2.0, y + rh, cz)
	else:
		a = Vector3(cx, y + rh, z0 + w / 2.0)
		b = Vector3(cx, y + rh, z1 - w / 2.0)
	var c00 := Vector3(x0, y, z0)
	var c10 := Vector3(x1, y, z0)
	var c11 := Vector3(x1, y, z1)
	var c01 := Vector3(x0, y, z1)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tris: Array
	if w >= dpt:
		tris = [[c00, a, c01], [c10, c11, b], [c00, c10, b, a], [c01, a, b, c11]]
	else:
		tris = [[c00, c10, a], [c01, b, c11], [c00, a, b, c01], [c10, c11, b, a]]
	for f in tris:
		if f.size() == 3:
			st.add_vertex(f[0]); st.add_vertex(f[2]); st.add_vertex(f[1])
		else:
			st.add_vertex(f[0]); st.add_vertex(f[3]); st.add_vertex(f[1])
			st.add_vertex(f[1]); st.add_vertex(f[3]); st.add_vertex(f[2])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _roof_mat
	_deco_node().add_child(mi)
	# the fascia under the eaves
	_vis_box(Vector3(cx, y + 0.1, cz), Vector3(w, 0.2, dpt), _roof_mat)


## The courtyard is open to the sky, but the palace rises around it: white walls, windows, balustrades.
func _courtyard_ring(r: Rect2) -> void:
	_deco_node()
	var mat: Material = _white_shader if _white_shader != null else _wall_mat
	var y0 := WALL_H
	var h := 3.5
	var x0 := r.position.x - WALL_T
	var x1 := r.end.x + WALL_T
	var z0 := r.position.y - WALL_T
	var z1 := r.end.y + WALL_T
	var cx := r.get_center().x
	var cz := r.get_center().y
	_vis_box(Vector3(cx, y0 + h / 2.0, z0 + WALL_T / 2.0), Vector3(x1 - x0, h, WALL_T), mat)
	_vis_box(Vector3(cx, y0 + h / 2.0, z1 - WALL_T / 2.0), Vector3(x1 - x0, h, WALL_T), mat)
	_vis_box(Vector3(x0 + WALL_T / 2.0, y0 + h / 2.0, cz), Vector3(WALL_T, h, z1 - z0), mat)
	_vis_box(Vector3(x1 - WALL_T / 2.0, y0 + h / 2.0, cz), Vector3(WALL_T, h, z1 - z0), mat)
	# string course and cornice all the way round, inside and out
	for side in [Vector3(cx, 0, z0 + 0.15), Vector3(cx, 0, z1 - 0.15)]:
		_vis_box(Vector3(side.x, y0 + 0.1, side.z), Vector3(x1 - x0 + 0.1, 0.22, 0.7), mat)
		_vis_box(Vector3(side.x, y0 + h - 0.15, side.z), Vector3(x1 - x0 + 0.1, 0.3, 0.95), mat)
	for side in [Vector3(x0 + 0.15, 0, cz), Vector3(x1 - 0.15, 0, cz)]:
		_vis_box(Vector3(side.x, y0 + 0.1, side.z), Vector3(0.7, 0.22, z1 - z0 + 0.1), mat)
		_vis_box(Vector3(side.x, y0 + h - 0.15, side.z), Vector3(0.95, 0.3, z1 - z0 + 0.1), mat)
	# classic windows on both faces; a carved wooden balcony centred on each wing side
	for i in 4:
		var t := -7.5 + i * 5.0
		_upper_window(Vector3(t, y0 + 0.4, r.position.y), Vector3(0, 0, 1))
		_upper_window(Vector3(t, y0 + 0.4, r.end.y), Vector3(0, 0, -1))
		_upper_window(Vector3(r.position.x, y0 + 0.4, t), Vector3(1, 0, 0))
		_upper_window(Vector3(r.end.x, y0 + 0.4, t), Vector3(-1, 0, 0))
		_upper_window(Vector3(t, y0 + 0.4, z0), Vector3(0, 0, -1))
		_upper_window(Vector3(t, y0 + 0.4, z1), Vector3(0, 0, 1))
		_upper_window(Vector3(x0, y0 + 0.4, t), Vector3(-1, 0, 0))
		_upper_window(Vector3(x1, y0 + 0.4, t), Vector3(1, 0, 0))
	# balustrade parapet round the top, with a few gaps where it has fallen
	var bal: Array = _xf["balustrade"]
	var yb := y0 + h
	var k := x0 + 0.6
	while k < x1 - 0.5:
		for zz in [z0 + 0.15, z1 - 0.15]:
			if randf() > 0.12:
				bal.append(Transform3D(Basis(Vector3.UP, 0.0 if zz == z0 + 0.15 else PI), Vector3(k, yb, zz)))
		k += 1.2
	k = z0 + 0.6
	while k < z1 - 0.5:
		for xx in [x0 + 0.15, x1 - 0.15]:
			if randf() > 0.12:
				bal.append(Transform3D(Basis(Vector3.UP, PI / 2.0 if xx == x1 - 0.15 else -PI / 2.0), Vector3(xx, yb, k)))
		k += 1.2


## Beamed and panelled ceilings so the roof never looks like bare slab.
func _ceiling(r: Rect2) -> void:
	_deco_node()
	var x0 := r.position.x
	var x1 := r.end.x
	var z0 := r.position.y
	var z1 := r.end.y
	var w := x1 - x0
	var d := z1 - z0
	var wood: Material = _ceiling_shader if _ceiling_shader != null else _prop_mat
	_vis_box(Vector3((x0 + x1) / 2.0, WALL_H - 0.04, (z0 + z1) / 2.0), Vector3(w, 0.06, d), wood)      # planking
	var xs: Array = []
	var nz := maxi(1, int(d / 2.4))
	for i in nz + 1:
		_vis_box(Vector3((x0 + x1) / 2.0, WALL_H - 0.16, z0 + d * i / nz), Vector3(w, 0.2, 0.2), wood)   # main beams
	var nx := maxi(1, int(w / 3.0))
	for i in nx + 1:
		_vis_box(Vector3(x0 + w * i / nx, WALL_H - 0.12, (z0 + z1) / 2.0), Vector3(0.14, 0.14, d), wood)  # cross beams
	# a painted border: dark cove all round
	_vis_box(Vector3((x0 + x1) / 2.0, WALL_H - 0.1, z0 + 0.1), Vector3(w, 0.2, 0.2), _roof_mat)
	_vis_box(Vector3((x0 + x1) / 2.0, WALL_H - 0.1, z1 - 0.1), Vector3(w, 0.2, 0.2), _roof_mat)
	_vis_box(Vector3(x0 + 0.1, WALL_H - 0.1, (z0 + z1) / 2.0), Vector3(0.2, 0.2, d), _roof_mat)
	_vis_box(Vector3(x1 - 0.1, WALL_H - 0.1, (z0 + z1) / 2.0), Vector3(0.2, 0.2, d), _roof_mat)


## A night sky: a big pale moon with a halo, drifting torn cloud, a few stars, haze at the horizon.
func _build_sky() -> void:
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/sky_night.gdshader")
	var moon_dir := Basis.from_euler(Vector3(deg_to_rad(-52), deg_to_rad(28), 0)).z
	sm.set_shader_parameter("moon_dir", moon_dir)
	var sky := Sky.new()
	sky.sky_material = sm
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR


## The great porticos: tall columns and a pediment on the gate front and on the hall's north side.
func _porticos() -> void:
	var mat: Material = _white_shader if _white_shader != null else _wall_mat
	# Gate front (south)
	for x in [-6.4, -3.8, 3.8, 6.4]:
		_model("column_ext", Vector3(x, 0, 12.4), 0.0, Vector3(1.1, 7.0, 1.1))
	_vis_box(Vector3(0, 7.45, 11.4), Vector3(14.4, 0.9, 3.9), mat)
	_vis_box(Vector3(0, 6.95, 11.4), Vector3(14.9, 0.2, 4.2), mat)
	_deco("pediment", Vector3(0, 7.9, 13.35), 0.0, 1.0)
	_vis_box(Vector3(0, 8.5, 10.6), Vector3(13.0, 1.1, 1.8), _roof_mat)    # roof behind the pediment
	_deco("finial", Vector3(0, 10.4, 13.2), 0.0, 1.5)
	# Hall, north face
	for x in [-6.6, -3.3, 0.0, 3.3, 6.6]:
		_model("column_ext", Vector3(x, 0, -37.0), PI, Vector3(1.1, 7.0, 1.1))
	_vis_box(Vector3(0, 7.45, -35.9), Vector3(14.4, 0.9, 3.7), mat)
	_vis_box(Vector3(0, 6.95, -35.9), Vector3(14.9, 0.2, 4.0), mat)
	_deco("pediment", Vector3(0, 7.9, -37.95), PI, 1.0)
	# The hall's dome, and gilded finials on the courtyard corners
	_deco("cupola", Vector3(0, 7.0, -27.0), 0.0, 1.35)
	for c in [Vector3(-10.3, 7.4, -10.3), Vector3(10.3, 7.4, -10.3), Vector3(-10.3, 7.4, 10.3), Vector3(10.3, 7.4, 10.3)]:
		_deco("finial", c, 0.0, 1.4)


func _build_floor() -> void:
	# stone under the palace and its path, deep forest earth beyond
	_box(Vector3(0, -0.25, -12), Vector3(64, 0.5, 52), _floor_mat)
	_box(Vector3(0, -0.25, 24), Vector3(3.6, 0.5, 24), _floor_mat)
	var body := StaticBody3D.new()
	add_child(body)
	var sz := Vector3(400, 0.5, 400)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	bm.material = _surface("ground_forest", 0.2, 0.0, 0.0, "forest_floor")
	mi.mesh = bm
	mi.position = Vector3(0, -0.28, -12)
	body.add_child(mi)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	cs.position = mi.position
	body.add_child(cs)


## Weeds, tufts and fern breaking up the straight edges of the old paved path and the palace apron.
func _break_edges() -> void:
	for i in 70:
		var z := randf_range(10.5, 35.5)
		var side := -1.0 if randf() < 0.5 else 1.0
		var x := side * (1.8 + randf_range(-0.5, 0.5))
		_deco("grass_tuft" if randf() < 0.7 else "fern", Vector3(x, 0, z), randf() * TAU, randf_range(0.7, 1.5))
	for i in 24:
		var z := randf_range(10.5, 35.0)
		_deco("rubble", Vector3(randf_range(-1.8, 1.8), 0, z), randf() * TAU, randf_range(0.3, 0.7))


func _dress_interior() -> void:
	_break_edges()
	# Hall: fireplace, portraits, dead lamps, a collapsed stair.
	_model("fireplace", Vector3(-8.98, 0, -23.0), PI / 2.0, Vector3(2.4, 2.0, 0.6), Vector3(0, 0, 0.3))
	_on_wall("painting_c", Vector3(-9.0, 0, -31.0), Vector3(1, 0, 0), 0.6)
	_on_wall("painting_b", Vector3(9.0, 0, -31.0), Vector3(-1, 0, 0), 0.6)
	_on_wall("painting_a", Vector3(9.0, 0, -23.5), Vector3(-1, 0, 0), 0.6)
	_on_wall("painting_c", Vector3(0, 0, -34.0), Vector3(0, 0, 1), 0.6)
	_on_wall("painting_a", Vector3(5, 0, -34.0), Vector3(0, 0, 1), 0.6)
	for p in [Vector3(-9.0, 0, -29.8), Vector3(9.0, 0, -29.8), Vector3(-9.0, 0, -21.6)]:
		_on_wall("wall_lamp", p, Vector3(1 if p.x < 0 else -1, 0, 0))
	_model("stairs_broken", Vector3(-3.6, 0, -21.3), PI, Vector3(3.2, 2.3, 1.7), Vector3(1.6, 0, 0))
	_on_wall("vines", Vector3(7.0, 0, -34.0), Vector3(0, 0, 1))
	# Corridor CN lamps and a portrait.
	_on_wall("wall_lamp", Vector3(-1.5, 0, -15.0), Vector3(1, 0, 0))
	_on_wall("wall_lamp", Vector3(1.5, 0, -13.0), Vector3(-1, 0, 0))
	_on_wall("painting_b", Vector3(1.5, 0, -17.0), Vector3(-1, 0, 0), 0.6)
	# Courtyard: lamps by the gate, vines and ferns climbing the walls.
	_on_wall("wall_lamp", Vector3(-3.5, 0, 10.0), Vector3(0, 0, -1))
	_on_wall("wall_lamp", Vector3(3.5, 0, 10.0), Vector3(0, 0, -1))
	for v in [Vector3(-6, 0, -10.0), Vector3(4, 0, -10.0), Vector3(-10.0, 0, 3), Vector3(10.0, 0, -2), Vector3(7, 0, 10.0)]:
		var d := Vector3.ZERO
		if absf(v.z) > 9.0:
			d = Vector3(0, 0, -signf(v.z))
		else:
			d = Vector3(-signf(v.x), 0, 0)
		_on_wall("vines", v, d)
	for v in [Vector3(-8.6, 0, -8.6), Vector3(8.6, 0, -8.5), Vector3(-8.7, 0, 8.6), Vector3(8.6, 0, 8.6), Vector3(-2, 0, 8.8),
			Vector3(2.5, 0, -8.9), Vector3(-8.9, 0, 0), Vector3(8.9, 0, 2)]:
		_deco("fern", v, randf() * TAU, randf_range(0.9, 1.5))
		_deco("bush_a", v + Vector3(-signf(v.x) * 0.4, 0, -signf(v.z) * 0.3), randf() * TAU, 0.5)
	# Wings: shrine bed-room fireplace, library and shrine portraits, hallway ferns.
	_model("fireplace", Vector3(-24.0, 0, -11.99), 0.0, Vector3(2.4, 2.0, 0.6), Vector3(0, 0, 0.3))
	_on_wall("painting_b", Vector3(-19.5, 0, -2.0), Vector3(0, 0, -1), 0.6)
	_on_wall("painting_a", Vector3(-27.0, 0, -14.0), Vector3(1, 0, 0), 0.6)
	_on_wall("painting_c", Vector3(19.5, 0, -12.0), Vector3(0, 0, 1), 0.6)
	_on_wall("wall_lamp", Vector3(-17.8, 0, -4.5), Vector3(-1, 0, 0))
	for v in [Vector3(-25.8, 0, -3), Vector3(25.9, 0, -3), Vector3(25.5, 0, -24.8), Vector3(-25.8, 0, -24.8),
			Vector3(-8.3, 0, -33.2), Vector3(8.3, 0, -33.2), Vector3(8.2, 0, -21.2), Vector3(-15.4, 0, -5), Vector3(15.4, 0, -14)]:
		_deco("fern", v, randf() * TAU, randf_range(0.8, 1.4))


func _dress_more() -> void:
	# Hall: rugs, a chandelier, a fallen one, tapestries, a divan on the dais, urns and candles.
	_deco("rug", Vector3(0, 0, -27), 0.0, 1.6)
	_deco("rug", Vector3(-6.5, 0, -22.5), 0.4, 0.9)
	_deco("chandelier", Vector3(0, 2.0, -24.0))
	_deco("chandelier", Vector3(0, 2.0, -30.5))
	_deco("chandelier", Vector3(4.2, 0.35, -23.0), 0.6, 1.0, false, 1.35)       # one has come down
	_deco("pots_broken", Vector3(4.0, 0, -22.5), 1.0)
	_model("divan", Vector3(0, 0.4, -33.0), 0.0, Vector3(2.0, 0.8, 0.9))
	for u in [Vector3(-3.0, 0.4, -33.3), Vector3(3.0, 0.4, -33.3)]:
		_deco(["urn_a", "urn_b"].pick_random(), u, randf() * TAU)
	for u in [Vector3(-8.3, 0, -25.0), Vector3(8.3, 0, -25.0), Vector3(-8.3, 0, -32.8), Vector3(8.3, 0, -20.9)]:
		_model(["urn_a", "urn_b"].pick_random(), u, randf() * TAU, Vector3(0.7, 1.1, 0.7))
	for c in [Vector3(-1.2, 0.8, -27.1), Vector3(0.6, 0.8, -26.7), Vector3(1.2, 0.8, -27.2), Vector3(-2.0, 0.4, -33.2)]:
		_deco("candle", c, randf() * TAU)
	_on_wall("tapestry", Vector3(6.5, 0, -20.3), Vector3(0, 0, -1))
	_on_wall("tapestry", Vector3(-9.0, 0, -27.0), Vector3(1, 0, 0))
	# Courtyard: barrels, an urn by the well, weeds in the paving.
	_model("barrel", Vector3(-8.7, 0, 7.5), 0.3, Vector3(0.7, 1.0, 0.7))
	_model("barrel", Vector3(-8.0, 0, 8.4), 1.3, Vector3(0.7, 1.0, 0.7))
	_model("urn_b", Vector3(1.6, 0, 1.6), 0.0, Vector3(0.7, 0.95, 0.7))
	_deco("pots_broken", Vector3(-3.4, 0, 3.0), 2.0)
	_deco("pots_broken", Vector3(6.5, 0, -6.0), 0.4)
	var w: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	for i in 90:
		var p := Vector3(rng.randf_range(-9.5, 9.5), 0, rng.randf_range(-9.5, 9.5))
		if p.length() < 1.6:
			continue
		w.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.5, 1.1)), p))
	_scatter("grass_tuft", w, 40.0)
	# Wings: shrine, bed-room, storeroom, library.
	_deco("rug", Vector3(-20.8, 0, -7.0), PI / 2.0, 0.9)
	_deco("rug", Vector3(21.0, 0, -9.0), 0.0, 0.9)
	_deco("rug", Vector3(-20.5, 0, -19.0), 0.5, 0.9)
	_model("divan", Vector3(23.5, 0, -11.35), 0.0, Vector3(2.0, 0.75, 0.9))
	_model("table", Vector3(-24.8, 0, -3.0), 0.0, Vector3(1.6, 0.85, 0.8))
	_model("stool", Vector3(-24.0, 0, -2.0), 0.3, Vector3(0.45, 0.45, 0.45))
	for c in [Vector3(21.9, 1.2, -7.0), Vector3(23.1, 1.2, -7.2), Vector3(22.5, 1.2, -6.6)]:
		_deco("candle", c, randf() * TAU)
	_model("urn_a", Vector3(21.2, 0, -3.2), 0.0, Vector3(0.7, 1.1, 0.7))
	_model("urn_a", Vector3(25.6, 0, -3.2), 0.0, Vector3(0.7, 1.1, 0.7))
	for b in [Vector3(25.8, 0, -25.0), Vector3(25.0, 0, -24.4), Vector3(26.0, 0, -23.7), Vector3(18.8, 0, -25.0), Vector3(25.6, 0, -12.9)]:
		_model("barrel", b, randf() * TAU, Vector3(0.7, 1.0, 0.7))
	_model("table", Vector3(21.5, 0, -19.5), 0.8, Vector3(1.6, 0.85, 0.8))
	_deco("pots_broken", Vector3(19.5, 0, -22.0), 1.0)
	_deco("pots_broken", Vector3(-19.0, 0, -14.0), 2.0)
	_deco("tapestry", Vector3(-27.0, 0, -9.5) + Vector3(0.02, 0, 0), PI / 2.0)
	# Cobwebs in the ceiling corners of the roofed rooms are added by _room.


func _in_palace(p: Vector3, margin: float) -> bool:
	return absf(p.x) < 28.5 + margin and p.z > -35.5 - margin and p.z < 11.5 + margin


func _build_forest() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var root := Node3D.new()
	root.name = "Forest"
	add_child(root)
	var body := StaticBody3D.new()
	root.add_child(body)
	var xf := {"tree_a": [], "tree_b": [], "tree_c": [], "tree_dead": []}
	var placed := 0
	var tries := 0
	while placed < 130 and tries < 5000:
		tries += 1
		var p := Vector3(rng.randf_range(-75, 75), 0, rng.randf_range(-85, 55))
		if _in_palace(p, 4.0) or (absf(p.x) < 5.0 and p.z > 8.0):
			continue
		var kind: String = ["tree_a", "tree_a", "tree_b", "tree_c", "tree_c", "tree_dead"][rng.randi() % 6]
		var sc := rng.randf_range(0.85, 1.4)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc)
		xf[kind].append(Transform3D(b, p))
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.5 * sc
		cyl.height = 4.0
		cs.shape = cyl
		cs.position = p + Vector3(0, 2.0, 0)
		body.add_child(cs)
		placed += 1
	for k in xf:
		_scatter(k, xf[k], 110.0)
	# understorey: bushes, ferns and grass, thick around the palace walls and thinning out into the forest
	var groups := {"bush_a": [], "bush_b": [], "fern": [], "grass_tuft": []}
	tries = 0
	var count := 0
	while count < 1100 and tries < 20000:
		tries += 1
		var p := Vector3(rng.randf_range(-50, 50), 0, rng.randf_range(-55, 38))
		if _in_palace(p, -0.5) or (absf(p.x) < 3.0 and p.z > 8.0):
			continue
		var near := _in_palace(p, 10.0)
		if not near and rng.randf() < 0.55:
			continue
		var kind: String = ["bush_a", "bush_b", "fern", "fern", "grass_tuft", "grass_tuft", "grass_tuft", "grass_tuft"][rng.randi() % 8]
		var sc := rng.randf_range(0.8, 1.5) * (0.8 if kind == "grass_tuft" else 1.0)
		if kind.begins_with("bush") and not near and rng.randf() < 0.5:
			continue
		groups[kind].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc), p))
		count += 1
	for k in groups:
		_scatter(k, groups[k], 55.0 if k == "grass_tuft" else 75.0)
	# climbing growth on the outer walls
	for v in [Vector3(-7, 0, -34.32), Vector3(2.5, 0, -34.32), Vector3(28.32, 0, -7), Vector3(-28.32, 0, -19), Vector3(-26, 0, -1.72), Vector3(-5, 0, 10.32)]:
		var d := Vector3.ZERO
		if absf(v.x) > 28.0:
			d = Vector3(signf(v.x), 0, 0)
		else:
			d = Vector3(0, 0, signf(v.z + 12.0))
		_on_wall("vines", v, d)
	# an invisible boundary keeps the player in the woods
	for s in [[Vector3(-80, 3, -15), Vector3(1, 6, 160)], [Vector3(80, 3, -15), Vector3(1, 6, 160)],
			[Vector3(0, 3, -92), Vector3(160, 6, 1)], [Vector3(0, 3, 62), Vector3(160, 6, 1)]]:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = s[1]
		cs.shape = bs
		cs.position = s[0]
		body.add_child(cs)


func _far_cull(n: Node, dist: float) -> void:
	for c in n.get_children():
		_far_cull(c, dist)
	if n is GeometryInstance3D:
		n.visibility_range_end = dist
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
