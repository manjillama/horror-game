class_name GhostDesign
extends RefCounted
## One call to dress Kichkandi: skin look + physique + claws.

const DESIGNS := {
	# the original model, untouched
	"original": {"skin": "original", "physique": "none", "claws": "none"},
	# charred, lanky, black talons
	"wraith": {"skin": "charred", "physique": "lanky", "claws": "talon"},
	# starved husk: wasted torso, dried leathery skin, needle claws
	"famine": {"skin": "famine", "physique": "emaciated", "claws": "needle"},
	# arms past the knees, swan neck, bone hooks
	"crawler": {"skin": "charred", "physique": "stretched", "claws": "bone"},
	# the original body made gaunt: charred skin, long hooked claws, grave rags, dirty cloth
	"wraith2": {"skin": "charred", "physique": "gaunt", "claws": "wraith", "rags": true},
	# soot-black with livid veins, emaciated, long needles
	"hag": {"skin": "ashen", "physique": "emaciated", "claws": "needle"},
}


static func apply(model: Node, design: String) -> void:
	if not DESIGNS.has(design):
		return
	var d: Dictionary = DESIGNS[design]
	GhostSkin.apply(model, d["skin"])
	var sk := model.find_child("Skeleton3D", true, false) as Skeleton3D
	if sk and d["physique"] != "none":
		var ph := GhostPhysique.new()
		ph.preset = d["physique"]
		sk.add_child(ph)
		sk.move_child(ph, 0)
	GhostClaws.apply(model, d["claws"], d["physique"])
	if d.get("rags", false):
		GhostRags.apply(model)
		GhostJewelry.apply(model)
		GhostJewelry.eyes(model)
		for h in model.find_children("*", "MeshInstance3D", true, false):
			if "hair" in String(h.name).to_lower():
				var hm := ShaderMaterial.new()
				hm.shader = preload("res://ghost/hair_float.gdshader")
				(h as MeshInstance3D).material_override = hm
				(h as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if sk:
			var un := GhostUncanny.new()
			sk.add_child(un)
		for m in model.find_children("*", "MeshInstance3D", true, false):
			if "shawl" in String(m.name).to_lower():
				var src := (m as MeshInstance3D).get_active_material(0) as BaseMaterial3D
				var sm := ShaderMaterial.new()
				sm.shader = preload("res://ghost/shawl.gdshader")
				if src and src.albedo_texture:
					sm.set_shader_parameter("albedo_tex", src.albedo_texture)
				sm.set_shader_parameter("tint", Color(0.5, 0.4, 0.4))
				(m as MeshInstance3D).material_override = sm
