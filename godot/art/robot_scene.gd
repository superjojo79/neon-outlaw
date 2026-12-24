extends "res://art/bandit_scene.gd"
## Écrit personnages/robot/Robot.tscn : le robot, vu de face, avec les gestes du bandit.
##   godot --headless --path . -s art/robot_scene.gd

const SITES := {
	"bassin": ["", 505, 510], "torse": ["bassin", 505, 455], "tete": ["torse", 508, 200],
	"bras_g": ["torse", 255, 240], "avant_bras_g": ["bras_g", 222, 405], "main_g": ["avant_bras_g", 180, 640],
	"bras_d": ["torse", 757, 240], "avant_bras_d": ["bras_d", 790, 405],
	"cuisse_g": ["bassin", 392, 525], "tibia_g": ["cuisse_g", 355, 660], "pied_g": ["tibia_g", 322, 862],
	"cuisse_d": ["bassin", 618, 525], "tibia_d": ["cuisse_d", 652, 670], "pied_d": ["tibia_d", 688, 862],
	"pointe_g": ["tibia_g", 322, 858], "pointe_d": ["tibia_d", 688, 858],
}


func _plan() -> void:
	title = "Robot"
	kind = &"robot"
	folder = "res://personnages/robot/"
	metre = 429.0 * K
	centre = Vector2(500, 965) * K
	gain = 1.35
	for bone: String in SITES:
		bones[bone] = [SITES[bone][0], SITES[bone][1] * K, SITES[bone][2] * K]
	toes = {"pointe_g": Vector2(310, 962) * K, "pointe_d": Vector2(682, 962) * K}
	var arm := ["bras_g", "avant_bras_g", "main_g"]
	grips = {
		"Repos": [&"revolver", &"robot", false, arm, Vector2(180, 866) * K, ["gun", "upper_l", "fore_l"], 0.0, 0.0, 0.0, Vector2.ZERO],
		"Visee": [&"revolver", &"robot", true, arm, Vector2(180, 866) * K, ["gun", "upper_l", "fore_l"], 183.0, .62, .06, Vector2(0, -36)],
	}
	order = [["foot_l", "pied_g"], ["up_l", "pointe_g", "foot_l"], ["shin_l", "tibia_g"], ["thigh_l", "cuisse_g"],
		["foot_r", "pied_d"], ["up_r", "pointe_d", "foot_r"], ["shin_r", "tibia_d"], ["thigh_r", "cuisse_d"],
		["upper_r", "bras_d"], ["upper_l", "bras_g"], ["torso", "torse"], ["head", "tete"], ["fore_r", "avant_bras_d"], ["gun", "avant_bras_g"], ["fore_l", "avant_bras_g"]] as Array[Array]
	for side: String in ["l", "r"]:
		for piece: String in ["thigh_", "shin_", "foot_", "up_"]:
			groups[piece + side] = "jambe_" + side


func _finish(motion: ProceduralMotion, pieces: Node) -> void:
	motion.facing = 1.0
	motion.near = .85
	motion.shuffle = .5
	for arm: Array in [["bras_g", Vector2(-.35, .10)], ["avant_bras_g", Vector2(-.25, .15)], ["bras_d", Vector2(-.10, .35)], ["avant_bras_d", Vector2(-.15, .25)]]:
		_bones[arm[0]].set_meta(&"lay", arm[1])
		motion.droop.append(_bones[arm[0]])
	motion.limbs = [pieces.get_node(^"jambe_l"), pieces.get_node(^"jambe_r")] as Array[Node2D]


func _cloth(_anim: Animation, _trail: float, _cape: float, _scarf: float, _turns: int) -> void:
	pass


func _track(anim: Animation, bone: String, what: String, keys: Array) -> void:
	if not bone.begins_with("cape"):
		super(anim, bone, what, keys)
