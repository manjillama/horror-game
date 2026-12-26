extends Node3D
## Dev viewer for the ghost model. Args: anim=walk t=1.0 cam=front|side|back|face
func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv.size() == 2: args[kv[0]] = kv[1]
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.025, 0.04)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.35, 0.4, 0.5)
	env.ambient_light_energy = 0.5
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-35, 150, 0); sun.light_energy = 1.2; add_child(sun)
	var fill := DirectionalLight3D.new(); fill.rotation_degrees = Vector3(-20, -30, 0); fill.light_energy = 0.6; fill.light_color = Color(1.0, 0.85, 0.7); add_child(fill)
	var scn := load("res://assets/ghost/kichkandi.glb") as PackedScene
	var m := scn.instantiate()
	add_child(m)
	var ap := m.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if ap:
		print("ANIMS ", ap.get_animation_list())
		var an: String = args.get("anim", "idle")
		if ap.has_animation(an):
			ap.get_animation(an).loop_mode = Animation.LOOP_LINEAR
			ap.play(an)
			ap.seek(float(args.get("t", "0.0")), true)
	var cam := Camera3D.new(); add_child(cam)
	var p := {"front": Vector3(0, 1.0, 5.6), "side": Vector3(5.6, 1.0, 0), "back": Vector3(0, 1.0, -5.6), "face": Vector3(0.6, 1.6, 1.8)}
	var c: String = args.get("cam", "front")
	cam.position = p.get(c, p["front"])
	cam.look_at(Vector3(0, 1.0 if c != "face" else 1.5, 0))
	cam.fov = 50
