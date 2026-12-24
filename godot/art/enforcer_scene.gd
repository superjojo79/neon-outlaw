extends "res://art/bandit_scene.gd"
## Écrit personnages/enforcer/Enforcer.tscn : l'enforcer, vu de face, avec les gestes du bandit.
##   godot --headless --path . -s art/enforcer_scene.gd

const SITES := {
	"bassin": ["", 512, 490], "torse": ["bassin", 512, 440], "tete": ["torse", 510, 170],
	"bras_g": ["torse", 262, 225], "avant_bras_g": ["bras_g", 212, 345], "main_g": ["avant_bras_g", 170, 575],
	"avant_bras_d": ["torse", 700, 330], "cape": ["bassin", 512, 480],
	"cuisse_g": ["bassin", 400, 500], "tibia_g": ["cuisse_g", 368, 640], "pied_g": ["tibia_g", 328, 855],
	"cuisse_d": ["bassin", 625, 500], "tibia_d": ["cuisse_d", 657, 640], "pied_d": ["tibia_d", 697, 855],
	"pointe_g": ["tibia_g", 328, 850], "pointe_d": ["tibia_d", 697, 850],
}
## Le bouclier, sur l'os de l'avant-bras droit, est lourd : il bouge peu.
const HEAVY := .35


func _plan() -> void:
	title = "Enforcer"
	kind = &"enforcer"
	folder = "res://personnages/enforcer/"
	metre = 438.6 * K
	centre = Vector2(512, 963) * K
	gain = 1.35
	for bone: String in SITES:
		bones[bone] = [SITES[bone][0], SITES[bone][1] * K, SITES[bone][2] * K]
	toes = {"pointe_g": Vector2(315, 960) * K, "pointe_d": Vector2(710, 960) * K}
	var arm := ["bras_g", "avant_bras_g", "main_g"]
	grips = {
		"Repos": [&"revolver", &"enforcer", false, arm, Vector2(127, 822) * K, ["gun", "upper_l", "fore_l"], 0.0, 0.0, 0.0, Vector2.ZERO],
		"Visee": [&"revolver", &"enforcer", true, arm, Vector2(127, 822) * K, ["gun", "upper_l", "fore_l"], 190.0, .62, .10, Vector2(0, -30)],
	}
	order = [["cape", "cape"],
		["foot_l", "pied_g"], ["up_l", "pointe_g", "foot_l"], ["shin_l", "tibia_g"], ["thigh_l", "cuisse_g"],
		["foot_r", "pied_d"], ["up_r", "pointe_d", "foot_r"], ["shin_r", "tibia_d"], ["thigh_r", "cuisse_d"],
		["upper_l", "bras_g"], ["torso", "torse"], ["head", "tete"], ["shield", "avant_bras_d"], ["gun", "avant_bras_g"], ["fore_l", "avant_bras_g"]] as Array[Array]
	for side: String in ["l", "r"]:
		for piece: String in ["thigh_", "shin_", "foot_", "up_"]:
			groups[piece + side] = "jambe_" + side


func _finish(motion: ProceduralMotion, pieces: Node) -> void:
	motion.facing = 1.0
	motion.near = .85
	motion.shuffle = .5
	motion.limbs = [pieces.get_node(^"jambe_l"), pieces.get_node(^"jambe_r")] as Array[Node2D]


func _cloth(_anim: Animation, _trail: float, _cape: float, _scarf: float, _turns: int) -> void:
	pass


func _track(anim: Animation, bone: String, what: String, keys: Array) -> void:
	if bone.begins_with("cape"):
		return
	if bone == "avant_bras_d" and what == "rotation":
		keys = keys.map(func(key: Array) -> Array: return [key[0], key[1] * HEAVY])
	super(anim, bone, what, keys)


func _wave(anim: Animation, bone: String, what: String, middle: Variant, swing: Variant, turns: int, late: float) -> void:
	if bone == "cape":
		return
	if bone == "avant_bras_d" and what == "scale":
		middle = Vector2(1, .98)
		swing *= HEAVY * .5
	super(anim, bone, what, middle, swing, turns, late)
