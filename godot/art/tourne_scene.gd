extends "res://art/bandit_tourne_scene.gd"
## Écrit les scènes du sniper, de l'enforcer, du robot, du bandit au masque et du marshal Cole d'après les pièces de tourne.py :
##   godot --headless --path . -s art/tourne_scene.gd -- sniper|enforcer|robot|masked|marshal face|dos|profil
## La vue de face est la scène principale du personnage (le robot garde la sienne, robot_scene.gd).

const TITLES := {"sniper": "Sniper", "enforcer": "Enforcer", "robot": "Robot", "masked": "Masked", "marshal": "Marshal", "vane": "Vane", "veuve": "Veuve"}
## Tirent à la carabine, à deux mains.
const RIFLED := ["sniper", "marshal", "veuve"]
## Écart des pieds, en part du dessin : de face, de dos et de profil.
const NEAR := {"sniper": [1.1, .7, .6], "enforcer": [.85, .7, .5], "robot": [.85, .7, .5], "masked": [.8, .5, .45], "marshal": [.95, .7, .6], "vane": [.95, .7, .6], "veuve": [.95, .7, .6]}

var _data := {}
var _who := ""
var _view := ""


func _p(name_: String) -> Vector2:
	var at: Array = _data.joints[name_] if _data.joints.has(name_) else _data[name_]
	return Vector2(at[0], at[1])


func _plan() -> void:
	var args := OS.get_cmdline_user_args()
	_who = args[0]
	_view = args[1]
	_back = _view != "profil"      # les gestes de face sont ceux de dos ; seul le profil a les siens
	title = TITLES[_who] + {"face": "", "dos": "Dos", "profil": "Profil"}[_view]
	kind = StringName(_who)
	folder = "res://personnages/%s/%s/" % [_who, _view]
	_data = JSON.parse_string(FileAccess.get_file_as_string(folder + "scene.json"))
	metre = _data.metre
	centre = Vector2(_data.centre[0], _data.centre[1])
	gain = 1.35

	var parts := {"bassin": ["", _p("bassin")], "torse": ["bassin", _p("torse")], "tete": ["torse", _p("tete")]}
	for s: String in ["g", "d"]:
		parts["bras_" + s] = ["torse", _p("epaule_" + s)]
		parts["avant_bras_" + s] = ["bras_" + s, _p("coude_" + s)]
		parts["main_" + s] = ["avant_bras_" + s, _p("main_" + s)]
		parts["cuisse_" + s] = ["bassin", _p("hanche_" + s)]
		parts["tibia_" + s] = ["cuisse_" + s, _p("genou_" + s)]
		parts["pied_" + s] = ["tibia_" + s, _p("cheville_" + s)]
		parts["pointe_" + s] = ["tibia_" + s, _p("cheville_" + s) - Vector2(0, 6)]
	# Cape : du col vers le bas ; des os même sans cape, les gestes les animent.
	var top := _p("torse") - Vector2(0, 150)
	var box: Array = _data.get("cape", [centre.x - 140.0, top.y, centre.x + 140.0, top.y + 320.0])
	var tall: float = box[3] - box[1]
	parts["cape"] = ["torse", Vector2((box[0] + box[2]) / 2.0, box[1] + tall * .08)]
	if _view == "profil":
		parts["cape_1"] = ["cape", Vector2(lerpf(box[0], box[2], .55), box[1] + tall * .4)]
		parts["cape_2"] = ["cape_1", Vector2(lerpf(box[0], box[2], .35), box[1] + tall * .7)]
	else:
		for s: String in ["g", "d"]:
			var x := lerpf(box[0], box[2], .25 if s == "g" else .75)
			parts["cape_%s1" % s] = ["cape", Vector2(x, box[1] + tall * .4)]
			parts["cape_%s2" % s] = ["cape_%s1" % s, Vector2(x, box[1] + tall * .72)]
	if _who in RIFLED:
		parts["porte"] = ["torse", _p("epaule_g") + Vector2(0, 90)]
		parts["fusil"] = ["porte", _p("grip")]
		parts["canon"] = ["fusil", _p("grip").lerp(_p("muzzle"), .5)]
	for bone: String in parts:
		bones[bone] = [parts[bone][0], parts[bone][1].x, parts[bone][1].y]
	for s: String in ["g", "d"]:
		toes["pointe_" + s] = Vector2(_p("cheville_" + s).x, _data.sole)

	_arms()
	_order()


func _arms() -> void:
	var muzzle := _p("muzzle")
	if _who in RIFLED:
		var arm := ["porte", "fusil", "canon"]
		var axis: float = _data.axis
		grips = {
			"Repos": [&"revolver", StringName(_who), false, arm, muzzle, ["gun"], 0.0, 0.0, 0.0, Vector2.ZERO],
			"Visee": [&"revolver", StringName(_who), true, arm, muzzle, ["gun"], axis, .95 if _view == "profil" else .7, .06, Vector2(-34, -21)],
		}
		return
	# Cap du canon dessiné, depuis la verticale.
	var way := muzzle - _p("main_g")
	var axis := rad_to_deg(atan2(way.x, -way.y))
	var side := _view == "profil"
	if side:
		axis = 90.0
	var arm := ["bras_g", "avant_bras_g", "main_g"]
	var sleeves := ["upper_l", "fore_l"]
	var kick := Vector2(-34, 0) if side else Vector2(0, -32)
	grips = {
		"Repos": [&"revolver", StringName(_who), false, arm, muzzle, sleeves, 0.0, 0.0, 0.0, Vector2.ZERO],
		"Visee": [&"revolver", StringName(_who), true, arm, muzzle, sleeves, axis, .92 if side else .62, .10 if _who != "robot" else .06, kick],
	}


func _order() -> void:
	var legs: Array = []
	for s: Array in [["r", "d"], ["l", "g"]]:
		legs.append_array([["foot_" + s[0], "pied_" + s[1], "foot_" + s[1]], ["up_" + s[0], "pointe_" + s[1], "foot_" + s[1]],
			["shin_" + s[0], "tibia_" + s[1], "shin_" + s[1]], ["thigh_" + s[0], "cuisse_" + s[1], "thigh_" + s[1]]])
	var torso := [["torso", "torse"]]
	var head := [["head", "tete"]]
	var cape := [["cape", ""]] if _data.has("cape") else []
	var free_up := [["upper_r", "bras_d", "upper_d"]]
	var free_fore := [["fore_r", "avant_bras_d", "fore_d"]]
	var up := [["upper_l", "bras_g", "upper_g"]]
	var fore := [["fore_l", "avant_bras_g", "fore_g"]]
	var gun := [["gun", "fusil"]] if _who in RIFLED else []
	var shield := [["shield", "avant_bras_d"]] if _who == "enforcer" else []
	var made: Array = []
	var rows: Array
	if _who == "marshal":
		# Le bras mécanique sort du manteau : il passe toujours par-dessus, l'autre reste dessous de face et de dos.
		match _view:
			"dos": rows = [gun, fore, free_fore, legs, torso, free_up, cape, up, head]
			"profil": rows = [free_up, free_fore, legs, torso, cape, head, gun, up, fore]
			_: rows = [legs, torso, free_up, cape, up, head, gun, free_fore, fore]
	elif _who == "vane" and _view == "profil":
		# Le bras tendu est celui du fond ; le bras qui pend passe devant le buste.
		rows = [up, fore, legs, torso, head, free_up, free_fore]
	elif _view == "dos":
		# Ce qui est devant lui passe derrière son dos.
		rows = [shield, gun, fore, free_fore] if _who in ["sniper", "veuve"] else [shield, fore, up]
		rows.append_array([legs, torso])
		rows.append_array([up, free_up, cape, head] if _who in ["sniper", "veuve"] else [free_fore, free_up, cape, head])
	elif _view == "profil":
		var free: Array = [] if _who == "enforcer" else [free_up, free_fore]
		rows = free + [legs, torso, cape, head, shield, gun, up, fore]
	elif _who in ["sniper", "veuve"]:
		rows = [legs, torso, cape, free_up, up, head, gun, free_fore, fore]
	else:
		rows = [legs, torso, free_fore, free_up, cape, head, shield, up, fore]
	for row: Array in rows:
		made.append_array(row)
	order.assign(made)
	if _data.has("cape"):
		grids = {"cape": Vector2i(8, 7)}
	for s: String in ["l", "r"]:
		for piece: String in ["thigh_", "shin_", "foot_", "up_"]:
			groups[piece + s] = "jambe_" + s


func _finish(motion: ProceduralMotion, pieces: Node) -> void:
	motion.facing = -1.0 if _view == "dos" else 1.0
	motion.profile = _view == "profil"
	motion.near = NEAR[_who][["face", "dos", "profil"].find(_view)]
	motion.shuffle = .5
	for bone: String in ["bras_g", "bras_d"]:
		_bones[bone].set_meta(&"lay", Vector2(-.3, .3))
		motion.droop.append(_bones[bone])
	if _view != "profil":
		motion.limbs = [pieces.get_node(^"jambe_l"), pieces.get_node(^"jambe_r")] as Array[Node2D]
	if _who not in RIFLED:
		return
	motion.rolls = _view == "face"
	motion.support = [_bones.bras_g, _bones.avant_bras_g, _bones.main_g, _bones.bras_d, _bones.avant_bras_d, _bones.main_d] as Array[Bone2D]
	# Main gauche à la poignée, main droite sous le fût.
	motion.support_at = PackedVector2Array([Vector2.ZERO, _p("fore") - _p("grip")])
	motion.support_slide = PackedVector2Array([Vector2.ZERO, (_p("grip") - _p("fore")).normalized() * 150.0])
	motion.carried = _bones.fusil


func _hold(_piece: String, at: Vector2) -> Dictionary:
	var box: Array = _data.cape
	var top := _place("cape").y
	if _view == "profil":
		return _along(at.y, [["cape", top], ["cape_1", _place("cape_1").y], ["cape_2", _place("cape_2").y]])
	var right := smoothstep(lerpf(box[0], box[2], .3), lerpf(box[0], box[2], .7), at.x)
	var held := {}
	for side: Array in [["g", 1.0 - right], ["d", right]]:
		var down := _along(at.y, [["cape", top], ["cape_%s1" % side[0], _place("cape_%s1" % side[0]).y], ["cape_%s2" % side[0], _place("cape_%s2" % side[0]).y]])
		for bone: String in down:
			held[bone] = held.get(bone, 0.0) + down[bone] * side[1]
	return held


## La cape traîne peu : ces personnages portent un manteau court.
func _cloth(anim: Animation, trail: float, swing: float, turns: int) -> void:
	for bone: String in (["cape_1", "cape_2"] if _view == "profil" else ["cape_g1", "cape_g2", "cape_d1", "cape_d2"]):
		_wave(anim, bone, "rotation", trail * .25, swing * .6, turns, .1 if bone.ends_with("2") else 0.0)
