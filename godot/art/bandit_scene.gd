extends "res://art/figure_scene.gd"
## Écrit personnages/bandit/Bandit.tscn : le bandit, vu de face.
##   godot --headless --path . -s art/bandit_scene.gd

const K := 1.252      # les places sont en millièmes de case, comme dans bandit.py
const PLACES := {
	"bassin": ["", 505, 500], "torse": ["bassin", 505, 455], "tete": ["torse", 500, 190],
	"bras_g": ["torse", 345, 250], "avant_bras_g": ["bras_g", 300, 402], "main_g": ["avant_bras_g", 262, 545],
	"avant_bras_d": ["torse", 665, 390],
	"vise_1": ["torse", 400, 250], "vise_2": ["vise_1", 385, 335], "vise_3": ["vise_2", 325, 290],
	"echarpe": ["torse", 615, 195], "echarpe_h1": ["echarpe", 690, 200], "echarpe_h2": ["echarpe_h1", 780, 212],
	"echarpe_b1": ["echarpe", 690, 230], "echarpe_b2": ["echarpe_b1", 775, 310],
	"cape": ["torse", 505, 430], "cape_g1": ["cape", 400, 560], "cape_g2": ["cape_g1", 330, 700], "cape_d1": ["cape", 640, 560], "cape_d2": ["cape_d1", 740, 700],
	"cuisse_g": ["bassin", 445, 510], "tibia_g": ["cuisse_g", 402, 700], "pied_g": ["tibia_g", 362, 885],
	"cuisse_d": ["bassin", 565, 510], "tibia_d": ["cuisse_d", 598, 700], "pied_d": ["tibia_d", 612, 885],
	"pointe_g": ["tibia_g", 580, 835], "pointe_d": ["tibia_d", 580, 835],
}
const PIECES: Array[Array] = [["cape", ""], ["scarf", ""], ["fore_r", "avant_bras_d"],
	["thigh_l", "cuisse_g"], ["shin_l", "tibia_g"], ["foot_l", "pied_g"], ["up_l", "pointe_g", "up", Vector2(.66, .66)],
	["thigh_r", "cuisse_d"], ["shin_r", "tibia_d"], ["foot_r", "pied_d"], ["up_r", "pointe_d", "up", Vector2(-.66, .66)],
	["torso", "torse"], ["fire_body", "torse"], ["upper_l", "bras_g"], ["head", "tete"], ["fore_l", "avant_bras_g"], ["aim_gun", "vise_3"],
	["gun", "avant_bras_g"]]


func _plan() -> void:
	title = "Bandit"
	kind = &"bandit"
	folder = "res://personnages/bandit/"
	metre = 523.0 * K
	centre = Vector2(500, 962) * K
	gain = 1.35
	for bone: String in PLACES:
		bones[bone] = [PLACES[bone][0], PLACES[bone][1] * K, PLACES[bone][2] * K]
	toes = {"pointe_g": Vector2(580, 924) * K, "pointe_d": Vector2(580, 924) * K}
	grips = {
		"Repos": [&"revolver", &"bandit", false, ["bras_g", "avant_bras_g", "main_g"], Vector2(262, 540) * K, ["torso", "upper_l", "fore_l"], 0.0, 0.0, 0.0, Vector2.ZERO],
		"Visee": [&"revolver", &"bandit", true, ["vise_1", "vise_2", "vise_3"], Vector2(289, 132) * K, ["fire_body", "aim_gun"], 0.0, 0.0, -.10, Vector2(4, -34)],
	}
	order = PIECES
	grids = {"cape": Vector2i(8, 5), "scarf": Vector2i(8, 5)}
	for side: String in ["l", "r"]:
		for piece: String in ["thigh_", "shin_", "foot_", "up_"]:
			groups[piece + side] = "jambe_" + side


func _finish(motion: ProceduralMotion, pieces: Node) -> void:
	motion.facing = 1.0
	motion.near = .42
	for arm: Array in [["bras_g", Vector2(-.30, .05)], ["avant_bras_g", Vector2(-1.0, .0)], ["avant_bras_d", Vector2(.05, 1.1)]]:
		_bones[arm[0]].set_meta(&"lay", arm[1])
		motion.droop.append(_bones[arm[0]])
	(pieces.get_node(^"gun") as Sprite2D).visible = false      # sorti par Stage quand il tombe
	motion.limbs = [pieces.get_node(^"jambe_l"), pieces.get_node(^"jambe_r")] as Array[Node2D]


func _hold(piece: String, at: Vector2) -> Dictionary:
	at /= K
	if piece == "scarf":
		var tail := "h" if at.y < 205.0 + (at.x - 620.0) * .28 else "b"
		return _along(at.x, [["echarpe", 620.0], ["echarpe_%s1" % tail, 690.0], ["echarpe_%s2" % tail, 790.0]])
	var right := smoothstep(430.0, 600.0, at.x)
	var held := {}
	for side: Array in [["g", 1.0 - right], ["d", right]]:
		var down := _along(at.y, [["cape", 440.0], ["cape_%s1" % side[0], 610.0], ["cape_%s2" % side[0], 780.0]])
		for bone: String in down:
			held[bone] = held.get(bone, 0.0) + down[bone] * side[1]
	return held


# ------------------------------------------------------------------ animations

func _clips() -> Dictionary:
	return {
		&"repos": _idle(), &"tir": _shoot(), &"touche": _hurt(), &"chute": _fall(),
		&"marche_avant": _walk(0.0, 1.0), &"marche_arriere": _walk(0.0, -1.0), &"marche_gauche": _walk(-1.0, 0.0), &"marche_droite": _walk(1.0, 0.0),
	}


## Vent dans la cape et l'écharpe : `trail` les couche d'un côté.
func _cloth(anim: Animation, trail: float, cape: float, scarf: float, turns: int) -> void:
	for side: String in ["g", "d"]:
		var late := 0.0 if side == "g" else .2
		_wave(anim, "cape_%s1" % side, "rotation", trail * .5, cape, turns, late)
		_wave(anim, "cape_%s2" % side, "rotation", trail * .5, cape * 1.8, turns, late + .18)
	for tail: String in ["h", "b"]:
		var late := 0.0 if tail == "h" else .3
		_wave(anim, "echarpe_%s1" % tail, "rotation", trail * .6, scarf, turns, late)
		_wave(anim, "echarpe_%s2" % tail, "rotation", trail * .6, scarf * 1.7, turns, late + .22)


func _idle() -> Animation:
	var anim := Animation.new()
	anim.length = 3.2
	anim.loop_mode = Animation.LOOP_LINEAR
	_wave(anim, "bassin", "position", Vector2(0, 34), Vector2(3, 3), 1, .1)
	_wave(anim, "torse", "rotation", 0.0, .010, 1, .2)
	_wave(anim, "torse", "scale", Vector2(1, 1.004), Vector2(.004, .009), 1, .0)
	_wave(anim, "tete", "rotation", 0.0, .02, 1, .4)
	_wave(anim, "bras_g", "rotation", .0, .02, 1, .3)
	_wave(anim, "avant_bras_g", "rotation", .0, .03, 1, .45)
	_wave(anim, "avant_bras_d", "rotation", .0, .03, 1, .35)
	_cloth(anim, 0.0, .03, .10, 2)
	return anim


func _walk(x: float, y: float) -> Animation:
	var anim := Animation.new()
	anim.length = 1.0
	anim.loop_mode = Animation.LOOP_LINEAR
	var side := absf(x)
	_wave(anim, "bassin", "position", Vector2(x * 8.0, 58), Vector2(0, 20), 2, .02)
	_wave(anim, "bassin", "rotation", x * .03, .03, 1, .10)
	_wave(anim, "torse", "rotation", x * .07, -.055 * (1.0 - .4 * side), 1, .16)
	_wave(anim, "torse", "scale", Vector2(1, .985 if y > 0.0 else 1.0), Vector2(0, .008), 2, .2)
	_wave(anim, "tete", "rotation", -x * .05, .03, 1, .22)
	# De face, un bras qui avance raccourcit et grossit ; il s'oppose à la jambe du même côté.
	_wave(anim, "bras_g", "rotation", .02, .045, 1, .02)
	_wave(anim, "avant_bras_g", "rotation", -.04, .07, 1, .08)
	_wave(anim, "avant_bras_g", "scale", Vector2(1.02, .90), Vector2(.05, -.13), 1, .02)
	_wave(anim, "avant_bras_d", "rotation", .02, .07, 1, .55)
	_wave(anim, "avant_bras_d", "scale", Vector2(1.02, .88), Vector2(.05, -.16), 1, .52)
	_cloth(anim, -x * .16, .06, .14, 1)
	_wave(anim, "cape", "scale", Vector2(1, 1), Vector2(.0, .05), 2, .3)
	return anim


func _shoot() -> Animation:
	var anim := Animation.new()
	anim.length = .24
	_track(anim, "Appuis", "recoil", [[0.0, 0.0], [.035, 1.0], [.10, .45], [.24, 0.0]])
	_track(anim, "tete", "rotation", [[0.0, 0.0], [.04, -.035], [.24, 0.0]])
	return anim


func _hurt() -> Animation:
	var anim := Animation.new()
	anim.length = .34
	_track(anim, "bassin", "position", [[0.0, Vector2(0, 34)], [.06, Vector2(8, 66)], [.18, Vector2(4, 48)], [.34, Vector2(0, 34)]])
	_track(anim, "bassin", "rotation", [[0.0, 0.0], [.06, .05], [.18, .02], [.34, 0.0]])
	_track(anim, "torse", "rotation", [[0.0, 0.0], [.05, .16], [.16, .06], [.34, 0.0]])
	_track(anim, "torse", "scale", [[0.0, Vector2.ONE], [.06, Vector2(1.02, .94)], [.18, Vector2(1, .98)], [.34, Vector2.ONE]])
	_track(anim, "tete", "rotation", [[0.0, 0.0], [.07, -.2], [.18, .05], [.34, 0.0]])
	_track(anim, "bras_g", "rotation", [[0.0, 0.0], [.08, .35], [.2, .15], [.34, 0.0]])
	_track(anim, "avant_bras_g", "rotation", [[0.0, 0.0], [.08, .4], [.2, .2], [.34, 0.0]])
	_track(anim, "avant_bras_d", "rotation", [[0.0, 0.0], [.08, -.5], [.2, -.25], [.34, 0.0]])
	return anim


## Le coup l'arrête, ses genoux lâchent, il bascule sur le flanc et ne bouge plus.
func _fall() -> Animation:
	var anim := Animation.new()
	anim.length = .85
	_track(anim, "Appuis", "kneel", [[0.0, 0.0], [.08, .05], [.30, 1.0], [.85, 1.0]])
	_track(anim, "Appuis", "topple", [[0.0, 0.0], [.20, 0.0], [.32, .16], [.54, 1.0], [.60, .965], [.67, 1.0], [.85, 1.0]])
	_track(anim, "bassin", "position", [[0.0, Vector2(0, 34)], [.08, Vector2(0, 10)], [.30, Vector2.ZERO], [.85, Vector2.ZERO]])
	_track(anim, "bassin", "rotation", [[0.0, 0.0], [.08, -.05], [.30, .04], [.85, 0.0]])
	_track(anim, "torse", "rotation", [[0.0, 0.0], [.08, -.12], [.28, .12], [.54, -.06], [.64, .04], [.85, .02]])
	_track(anim, "torse", "scale", [[0.0, Vector2.ONE], [.08, Vector2(1, 1.03)], [.28, Vector2(1.03, .94)], [.54, Vector2.ONE], [.85, Vector2.ONE]])
	_track(anim, "tete", "rotation", [[0.0, 0.0], [.08, .22], [.28, -.20], [.54, .20], [.66, -.06], [.85, 0.0]])
	_track(anim, "bras_g", "rotation", [[0.0, 0.0], [.10, .55], [.30, .30], [.56, .15], [.85, .10]])
	_track(anim, "avant_bras_g", "rotation", [[0.0, 0.0], [.10, .5], [.30, .2], [.56, .45], [.85, .35]])
	_track(anim, "avant_bras_d", "rotation", [[0.0, 0.0], [.10, -.9], [.30, -.4], [.56, -.15], [.85, -.10]])
	_track(anim, "cape", "scale", [[0.0, Vector2.ONE], [.22, Vector2(1.05, .92)], [.40, Vector2(.9, 1.0)], [.60, Vector2(.62, .95)], [.85, Vector2(.62, .95)]])
	for side: String in ["g", "d"]:
		var out := 1.0 if side == "g" else -1.0
		_track(anim, "cape_%s1" % side, "rotation", [[0.0, 0.0], [.25, .18 * out], [.50, -.10 * out], [.70, .06 * out], [.85, .04 * out]])
	return anim
