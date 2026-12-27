extends "res://art/figure_scene.gd"
## Écrit les vues tournées du bandit, voir bandit_tourne.py :
##   godot --headless --path . -s art/bandit_tourne_scene.gd -- dos | profil
## Les places sont en pixels de la planche.

const BACK := {
	"bassin": ["", 190, 385], "torse": ["bassin", 190, 360], "tete": ["torse", 190, 168],
	"bras_g": ["torse", 268, 222], "avant_bras_g": ["bras_g", 306, 318], "main_g": ["avant_bras_g", 325, 415],
	"bras_d": ["torse", 112, 222], "avant_bras_d": ["bras_d", 76, 322],
	"cape": ["torse", 190, 180], "cape_g1": ["cape", 240, 330], "cape_g2": ["cape_g1", 260, 480], "cape_d1": ["cape", 140, 330], "cape_d2": ["cape_d1", 120, 480],
	"cuisse_g": ["bassin", 225, 392], "tibia_g": ["cuisse_g", 254, 533], "pied_g": ["tibia_g", 270, 640],
	"cuisse_d": ["bassin", 155, 392], "tibia_d": ["cuisse_d", 124, 533], "pied_d": ["tibia_d", 112, 640],
	"pointe_g": ["tibia_g", 0, 0], "pointe_d": ["tibia_d", 0, 0],
}
const SIDE := {
	"bassin": ["", 826, 385], "torse": ["bassin", 824, 360], "tete": ["torse", 812, 178],
	"bras_g": ["torse", 806, 230], "avant_bras_g": ["bras_g", 893, 241], "main_g": ["avant_bras_g", 985, 222],
	"bras_d": ["torse", 768, 230], "avant_bras_d": ["bras_d", 728, 312],
	"cape": ["torse", 795, 190], "cape_1": ["cape", 740, 330], "cape_2": ["cape_1", 660, 450],
	"cuisse_g": ["bassin", 806, 392], "tibia_g": ["cuisse_g", 768, 532], "pied_g": ["tibia_g", 730, 642],
	"cuisse_d": ["bassin", 838, 392], "tibia_d": ["cuisse_d", 907, 532], "pied_d": ["tibia_d", 914, 642],
	"pointe_g": ["tibia_g", 0, 0], "pointe_d": ["tibia_d", 0, 0],
}
var _back := true


func _at(x: float, y: float) -> Vector2:
	return Vector2(2.0 * (502.0 - x), 2.0 * (y - 78.0)) if _back else Vector2(2.0 * (x - 525.0), 2.0 * (y - 78.0))


func _plan() -> void:
	_back = "profil" not in OS.get_cmdline_user_args()
	title = "BanditDos" if _back else "BanditProfil"
	kind = &"bandit"
	folder = "res://personnages/bandit/%s/" % ("dos" if _back else "profil")
	metre = 655.0
	centre = _at(190, 684) if _back else _at(826, 684)
	gain = 1.35
	var places: Dictionary = BACK if _back else SIDE
	for bone: String in places:
		var at := _at(places[bone][1], places[bone][2])
		if bone.begins_with("pointe"):
			at = Vector2(580, 835) * 1.252
		bones[bone] = [places[bone][0], at.x, at.y]
	toes = {"pointe_g": Vector2(580, 924) * 1.252, "pointe_d": Vector2(580, 924) * 1.252}
	var arm := ["bras_g", "avant_bras_g", "main_g"]
	var muzzle := _at(372, 538) if _back else _at(1132, 173)
	var sleeves := ["upper_l", "fore_l"]
	grips = {
		"Repos": [&"revolver", &"bandit", false, arm, muzzle, sleeves, 0.0, 0.0, 0.0, Vector2.ZERO],
		"Visee": [&"revolver", &"bandit", true, arm, muzzle, sleeves, 197.0 if _back else 85.0, .62 if _back else .92, .10, Vector2(0, -30) if _back else Vector2(-34, 0)],
	}
	var legs: Array[Array] = [["thigh_r", "cuisse_d"], ["shin_r", "tibia_d"], ["foot_r", "pied_d"], ["up_r", "pointe_d", "up", Vector2(-.66, .66)],
		["thigh_l", "cuisse_g"], ["shin_l", "tibia_g"], ["foot_l", "pied_g"], ["up_l", "pointe_g", "up", Vector2(.66, .66)]]
	if _back:
		# Il tourne le dos à l'œil : le bras tendu vers le fond passe derrière lui.
		order = [["fore_l", "avant_bras_g"], ["upper_l", "bras_g"]] as Array[Array]
		order.append_array(legs)
		order.append_array([["torso", "torse"], ["fore_r", "avant_bras_d"], ["upper_r", "bras_d"], ["cape", ""], ["head", "tete"]])
	else:
		order = [["cape", ""], ["fore_r", "avant_bras_d"], ["upper_r", "bras_d"]] as Array[Array]
		order.append_array(legs)
		order.append_array([["torso", "torse"], ["fore_l", "avant_bras_g"], ["upper_l", "bras_g"], ["head", "tete"]])
	grids = {"cape": Vector2i(8, 7)}
	for side: String in ["l", "r"]:
		for piece: String in ["thigh_", "shin_", "foot_", "up_"]:
			groups[piece + side] = "jambe_" + side


func _finish(motion: ProceduralMotion, pieces: Node) -> void:
	motion.facing = -1.0 if _back else 1.0
	motion.profile = not _back
	motion.near = .42
	motion.shuffle = .5
	for bone: String in ["bras_g", "bras_d"]:
		_bones[bone].set_meta(&"lay", Vector2(-.2, .2))
		motion.droop.append(_bones[bone])
	if _back:
		motion.limbs = [pieces.get_node(^"jambe_l"), pieces.get_node(^"jambe_r")] as Array[Node2D]


func _hold(_piece: String, at: Vector2) -> Dictionary:
	if not _back:
		# Le long de la traîne, du cou vers le bas à gauche.
		var from := _at(795, 190)
		var along := (at - from).dot((_at(660, 450) - from).normalized())
		return _along(along, [["cape", 90.0], ["cape_1", 330.0], ["cape_2", 620.0]])
	var right := smoothstep(centre.x - 90.0, centre.x + 90.0, at.x)
	var held := {}
	for side: Array in [["g", 1.0 - right], ["d", right]]:
		var down := _along(at.y, [["cape", _at(0, 230).y], ["cape_%s1" % side[0], _at(0, 390).y], ["cape_%s2" % side[0], _at(0, 560).y]])
		for bone: String in down:
			held[bone] = held.get(bone, 0.0) + down[bone] * side[1]
	return held


# ------------------------------------------------------------------ animations

func _clips() -> Dictionary:
	var made := {&"repos": _idle(), &"tir": _shoot(), &"touche": _hurt(), &"chute": _fall()}
	for way: Array in [["avant", 0.0, 1.0], ["arriere", 0.0, -1.0], ["gauche", -1.0, 0.0], ["droite", 1.0, 0.0]]:
		made[StringName("marche_" + way[0])] = _walk(way[1], way[2]) if _back else _pace()
	return made


## Bras armé de profil : dessiné tendu, il pend le long du corps au repos.
const HANG := 1.22


func _cloth(anim: Animation, trail: float, swing: float, turns: int) -> void:
	if not _back:
		_wave(anim, "cape_1", "rotation", trail, swing, turns, .0)
		_wave(anim, "cape_2", "rotation", trail * .7, swing * 1.9, turns, .2)
		return
	for side: String in ["g", "d"]:
		var late := 0.0 if side == "g" else .2
		_wave(anim, "cape_%s1" % side, "rotation", trail * .5, swing, turns, late)
		_wave(anim, "cape_%s2" % side, "rotation", trail * .5, swing * 1.8, turns, late + .18)


func _idle() -> Animation:
	var anim := Animation.new()
	anim.length = 3.2
	anim.loop_mode = Animation.LOOP_LINEAR
	_wave(anim, "bassin", "position", Vector2(0, 34 if _back else 14), Vector2(3, 3), 1, .1)
	_wave(anim, "torse", "rotation", 0.0, .010, 1, .2)
	_wave(anim, "torse", "scale", Vector2(1, 1.004), Vector2(.004, .009), 1, .0)
	_wave(anim, "tete", "rotation", 0.0, .02, 1, .4)
	_wave(anim, "bras_g", "rotation", 0.0 if _back else HANG, .02, 1, .3)
	_wave(anim, "avant_bras_g", "rotation", 0.0 if _back else .10, .03, 1, .45)
	_wave(anim, "bras_d", "rotation", 0.0 if _back else -.20, .02, 1, .35)
	_wave(anim, "avant_bras_d", "rotation", .0, .03, 1, .4)
	_cloth(anim, 0.0 if _back else -.42, .03, 2)
	return anim


func _walk(x: float, y: float) -> Animation:
	var anim := Animation.new()
	anim.length = 1.0
	anim.loop_mode = Animation.LOOP_LINEAR
	_wave(anim, "bassin", "position", Vector2(x * 8.0, 52), Vector2(0, 18), 2, .02)
	_wave(anim, "bassin", "rotation", x * .03, .025, 1, .10)
	_wave(anim, "torse", "rotation", x * .06, -.045, 1, .16)
	_wave(anim, "torse", "scale", Vector2(1, .985 if y > 0.0 else 1.0), Vector2(0, .008), 2, .2)
	_wave(anim, "tete", "rotation", -x * .05, .025, 1, .22)
	_wave(anim, "bras_g", "rotation", .02, .05, 1, .02)
	_wave(anim, "avant_bras_g", "rotation", -.04, .06, 1, .08)
	_wave(anim, "avant_bras_g", "scale", Vector2(1.0, .92), Vector2(.03, -.10), 1, .02)
	_wave(anim, "bras_d", "rotation", .0, .05, 1, .52)
	_wave(anim, "avant_bras_d", "rotation", .02, .06, 1, .55)
	_wave(anim, "avant_bras_d", "scale", Vector2(1.0, .92), Vector2(.03, -.10), 1, .52)
	_cloth(anim, -x * .14, .06, 1)
	return anim


## Marche de profil : penché en avant, les bras balancent à l'opposé des jambes, la cape traîne.
func _pace() -> Animation:
	var anim := Animation.new()
	anim.length = 1.0
	anim.loop_mode = Animation.LOOP_LINEAR
	_wave(anim, "bassin", "position", Vector2(0, 40), Vector2(0, 14), 2, .02)
	_wave(anim, "bassin", "rotation", .02, .015, 2, .10)
	_wave(anim, "torse", "rotation", .08, .02, 2, .16)
	_wave(anim, "tete", "rotation", -.06, .02, 2, .22)
	_wave(anim, "bras_g", "rotation", HANG - .05, .28, 1, .75)
	_wave(anim, "avant_bras_g", "rotation", -.12, .10, 1, .80)
	_wave(anim, "bras_d", "rotation", -.30, .38, 1, .25)
	_wave(anim, "avant_bras_d", "rotation", -.25, .15, 1, .30)
	_cloth(anim, -.10, .07, 1)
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
	_track(anim, "torse", "rotation", [[0.0, 0.0], [.05, .16], [.16, .06], [.34, 0.0]])
	_track(anim, "tete", "rotation", [[0.0, 0.0], [.07, -.2], [.18, .05], [.34, 0.0]])
	return anim


## Le demi-tour vers la vue de face prend la suite : ce n'est que le début de la chute.
func _fall() -> Animation:
	var anim := Animation.new()
	anim.length = .85
	_track(anim, "Appuis", "kneel", [[0.0, 0.0], [.08, .05], [.30, 1.0], [.85, 1.0]])
	_track(anim, "Appuis", "topple", [[0.0, 0.0], [.20, 0.0], [.54, 1.0], [.85, 1.0]])
	_track(anim, "bassin", "position", [[0.0, Vector2(0, 34)], [.08, Vector2(0, 10)], [.30, Vector2.ZERO], [.85, Vector2.ZERO]])
	_track(anim, "torse", "rotation", [[0.0, 0.0], [.08, -.12], [.28, .12], [.85, .02]])
	return anim
