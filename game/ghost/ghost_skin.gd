class_name GhostSkin
extends RefCounted
## Skin looks for Kichkandi. Pass a name to apply(); "original" leaves the plain texture.

const SHADER := preload("res://ghost/ghost_skin.gdshader")

const LOOKS := {
	# livid corpse: grey-blue, purple pooled blood, black veins, dry cracked patches, grave dirt
	"corpse": {"tint": Color(0.78, 0.84, 0.92), "desat": 0.55, "mottle_col": Color(0.26, 0.14, 0.26), "mottle_amt": 0.75,
		"vein_col": Color(0.07, 0.06, 0.14), "vein_amt": 0.9, "crack_amt": 0.7, "grime_amt": 0.55, "sore_amt": 0.35, "wet": 0.0, "ember": 0.0},
	# drowned: bloated green-white, waterlogged, glossy and wet, slime and algae stains
	"drowned": {"tint": Color(0.80, 0.95, 0.88), "desat": 0.6, "mottle_col": Color(0.10, 0.22, 0.16), "mottle_amt": 0.7,
		"vein_col": Color(0.08, 0.18, 0.22), "vein_amt": 0.55, "crack_amt": 0.1, "grime_col": Color(0.04, 0.10, 0.06), "grime_amt": 0.6,
		"sore_col": Color(0.16, 0.12, 0.08), "sore_amt": 0.2, "wet": 1.0, "ember": 0.0},
	# charred: soot black, ash-grey, split skin with embers still glowing in the cracks
	"burnt": {"tint": Color(0.55, 0.52, 0.52), "desat": 0.8, "mottle_col": Color(0.02, 0.015, 0.015), "mottle_amt": 0.95,
		"vein_col": Color(0.02, 0.01, 0.01), "vein_amt": 0.4, "crack_amt": 1.0, "crack_col": Color(0.01, 0.005, 0.005),
		"grime_col": Color(0.03, 0.025, 0.02), "grime_amt": 0.75, "sore_col": Color(0.4, 0.07, 0.02), "sore_amt": 0.4, "wet": 0.0, "ember": 1.0},
	# charred, no glow: the burnt skin colour with dead cracks and a few dark, dried sores
	"charred": {"tint": Color(0.55, 0.52, 0.52), "desat": 0.8, "mottle_col": Color(0.02, 0.015, 0.015), "mottle_amt": 0.95,
		"vein_col": Color(0.02, 0.01, 0.01), "vein_amt": 0.4, "crack_amt": 1.0, "crack_col": Color(0.008, 0.005, 0.005),
		"grime_col": Color(0.03, 0.025, 0.02), "grime_amt": 0.75, "sore_col": Color(0.10, 0.03, 0.02), "sore_amt": 0.3, "wet": 0.0, "ember": 0.0},
	# famine: dark leathery brown, dried tight, dense cracking
	"famine": {"tint": Color(0.62, 0.52, 0.42), "desat": 0.7, "mottle_col": Color(0.04, 0.03, 0.025), "mottle_amt": 0.9,
		"vein_col": Color(0.04, 0.03, 0.03), "vein_amt": 0.7, "crack_amt": 1.0, "crack_col": Color(0.015, 0.01, 0.008),
		"grime_col": Color(0.05, 0.04, 0.03), "grime_amt": 0.7, "sore_col": Color(0.12, 0.04, 0.03), "sore_amt": 0.4, "wet": 0.0, "ember": 0.0},
	# ashen: soot-black with livid blue-purple veins showing through
	"ashen": {"tint": Color(0.5, 0.52, 0.58), "desat": 0.85, "mottle_col": Color(0.03, 0.02, 0.04), "mottle_amt": 0.9,
		"vein_col": Color(0.10, 0.06, 0.16), "vein_amt": 1.0, "crack_amt": 0.8, "crack_col": Color(0.01, 0.008, 0.012),
		"grime_col": Color(0.03, 0.03, 0.035), "grime_amt": 0.7, "sore_col": Color(0.10, 0.03, 0.05), "sore_amt": 0.3, "wet": 0.2, "ember": 0.0},
	# mummified: yellow-brown parchment pulled tight, dense cracking, dark dried sores
	"mummy": {"tint": Color(1.05, 0.92, 0.70), "desat": 0.65, "mottle_col": Color(0.22, 0.14, 0.07), "mottle_amt": 0.8,
		"vein_col": Color(0.12, 0.07, 0.04), "vein_amt": 0.6, "crack_amt": 1.0, "crack_col": Color(0.05, 0.03, 0.02),
		"grime_col": Color(0.10, 0.07, 0.04), "grime_amt": 0.6, "sore_amt": 0.5, "wet": 0.0, "ember": 0.0},
}


static func apply(model: Node, look: String) -> void:
	if not LOOKS.has(look):
		return
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		if String(mi.name).to_lower().begins_with("kichkandi_body"):
			var src := (mi as MeshInstance3D).get_active_material(0) as BaseMaterial3D
			var sm := ShaderMaterial.new()
			sm.shader = SHADER
			if src and src.albedo_texture:
				sm.set_shader_parameter("albedo_tex", src.albedo_texture)
			for k in LOOKS[look]:
				sm.set_shader_parameter(k, LOOKS[look][k])
			(mi as MeshInstance3D).material_override = sm
