extends Node3D
## Dev: the four skin looks side by side. Args: cam=body|arms|legs
func _ready() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv.size() == 2: args[kv[0]] = kv[1]
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.025, 0.04)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.3, 0.35, 0.5)
	env.ambient_light_energy = 0.5
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	var key := DirectionalLight3D.new(); key.rotation_degrees = Vector3(-25, 20, 0); key.light_energy = float(args.get("key", "1.3")); key.light_color = Color(0.75, 0.82, 1.0); add_child(key)
	var warm := OmniLight3D.new(); warm.position = Vector3(0, 1.2, 2.0); warm.light_color = Color(1.0, 0.7, 0.45); warm.light_energy = 1.2; warm.omni_range = 9.0; add_child(warm)
	var looks := ["original", "wraith2"]
	if args.has("only"):
		looks = [args["only"]]
	for i in looks.size():
		var m := (load("res://assets/ghost/kichkandi.glb") as PackedScene).instantiate()
		m.position.x = (i - 2) * 1.3 if looks.size() > 1 else 0.0
		add_child(m)
		GhostDesign.apply(m, looks[i])
		var ap := m.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if ap and ap.has_animation("idle"):
			ap.play("idle")
	var cam := Camera3D.new(); add_child(cam)
	var c: String = args.get("cam", "body")
	var spec := {"body": [Vector3(0, 1.0, 5.5), Vector3(0, 0.95, 0)], "arms": [Vector3(0, 1.1, 2.6), Vector3(0, 1.05, 0)], "legs": [Vector3(0, 0.4, 2.6), Vector3(0, 0.4, 0)], "face": [Vector3(0.25, 1.55, -1.1), Vector3(0, 1.5, 0)], "front": [Vector3(0.0, 1.0, 3.2), Vector3(0, 0.95, 0)], "three": [Vector3(4.6, 1.4, 5.0), Vector3(0, 0.95, 0)], "bust": [Vector3(1.6, 1.55, 1.9), Vector3(0, 1.4, 0)], "full": [Vector3(2.6, 1.15, 3.6), Vector3(0, 0.95, 0)], "hands": [Vector3(1.1, 0.95, 1.4), Vector3(0.22, 0.75, 0.4)], "waist": [Vector3(1.5, 1.3, 1.7), Vector3(0, 1.15, 0)], "nails": [Vector3(0.75, 0.55, 0.95), Vector3(0.2, 0.55, 0.42)], "claw": [Vector3(0.9, 0.65, 1.2), Vector3(0.22, 0.4, 0.4)], "hand": [Vector3(0.9, 0.95, 1.3), Vector3(0.25, 0.95, 0)]}
	cam.fov = 50
	cam.position = spec[c][0]
	cam.look_at(spec[c][1])
