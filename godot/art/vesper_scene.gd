extends "res://art/figure_scene.gd"
## Écrit personnages/vesper/Vesper.tscn : pièces, os, maillages et animations.
##   godot --headless --path . -s art/vesper_scene.gd

## Os : parent, place au repos dans le dessin (1252 unités par case).
const BONES := {
	"bassin": ["", 655, 610], "torse": ["bassin", 655, 590], "tete": ["torse", 660, 285], "chapeau": ["tete", 655, 215],
	"bras_d": ["torse", 800, 350], "avant_bras_d": ["bras_d", 893, 452], "main_d": ["avant_bras_d", 884, 305],
	"bras_g": ["torse", 487, 420], "avant_bras_g": ["bras_g", 452, 555],
	"echarpe": ["torse", 540, 325], "echarpe_h1": ["echarpe", 450, 285], "echarpe_h2": ["echarpe_h1", 330, 275],
	"echarpe_b1": ["echarpe", 450, 355], "echarpe_b2": ["echarpe_b1", 345, 395],
	"manteau_g1": ["bassin", 585, 625], "manteau_g2": ["manteau_g1", 530, 760], "manteau_g3": ["manteau_g2", 480, 870],
	"manteau_d1": ["bassin", 745, 625], "manteau_d2": ["manteau_d1", 785, 760], "manteau_d3": ["manteau_d2", 825, 870],
	"cuisse_g": ["bassin", 560, 640], "tibia_g": ["cuisse_g", 510, 890], "pied_g": ["tibia_g", 490, 1095],
	"cuisse_d": ["bassin", 735, 640], "tibia_d": ["cuisse_d", 775, 890], "pied_d": ["tibia_d", 805, 1095],
	"pointe_g": ["tibia_g", 590, 1048], "pointe_d": ["tibia_d", 657, 1048],
	"vise_bras": ["torse", 748, 350], "vise_avant": ["vise_bras", 808, 262], "vise_main": ["vise_avant", 826, 178],
	"double_d1": ["torse", 797, 361], "double_d2": ["double_d1", 882, 436], "double_d3": ["double_d2", 874, 301],
	"double_g1": ["torse", 497, 361], "double_g2": ["double_g1", 427, 436], "double_g3": ["double_g2", 432, 301],
	"fusil_1": ["torse", 814, 378], "fusil_2": ["fusil_1", 904, 418], "fusil_3": ["fusil_2", 866, 296],
	"carabine_1": ["torse", 794, 355], "carabine_2": ["carabine_1", 884, 385], "carabine_3": ["carabine_2", 846, 262],
}
## Bout de la pointe quand le talon est levé.
const TOES := {"pointe_g": Vector2(600, 1194), "pointe_d": Vector2(640, 1190)}
## Bras et armes : arme, canon de Yard.TIPS, visée, os, bout du canon, pièces, cap du canon dessiné en degrés,
## bras tendu, relèvement et recul.
const GRIPS := {
	"Repos": [&"revolver", &"hero", false, ["bras_d", "avant_bras_d", "main_d"], Vector2(871, 81), ["torso", "arm_l", "fore_l", "arm_r", "fore_r", "gun"], 0.0, 0.0, .3, Vector2(-8, -42)],
	"Visee": [&"revolver", &"hero", true, ["vise_bras", "vise_avant", "vise_main"], Vector2(858, -7), ["torso", "arm_l", "fore_l", "aim_arm", "aim_fore", "aim_gun"], 25.0, 0.0, .3, Vector2(-8, -42)],
	"DoubleDroit": [&"dual", &"dual", true, ["double_d1", "double_d2", "double_d3"], Vector2(852, 88), ["dual_body", "dual_arm_r", "dual_fore_r", "dual_gun_r"], 0.0, 0.0, .25, Vector2(-6, -38)],
	"DoubleGauche": [&"dual", &"left", true, ["double_g1", "double_g2", "double_g3"], Vector2(468, 87), ["dual_arm_l", "dual_fore_l", "dual_gun_l"], 8.0, 0.0, -.25, Vector2(6, -38)],
	"Fusil": [&"shotgun", &"shotgun", true, ["fusil_1", "fusil_2", "fusil_3"], Vector2(996, 170), ["shot_body", "shot_arm", "shot_fore", "shot_gun"], 62.0, 0.0, -.16, Vector2(34, -20)],
	"Carabine": [&"carbine", &"carbine", true, ["carabine_1", "carabine_2", "carabine_3"], Vector2(1016, 107), ["carb_body", "carb_arm", "carb_fore", "carb_gun"], 62.0, 0.0, -.10, Vector2(24, -14)],
}
## De l'arrière vers l'avant : pièce de pieces.json et os qui la porte. Sans os : maillage.
const ORDER: Array[Array] = [["thigh_l", "cuisse_g"], ["thigh_r", "cuisse_d"], ["shin_l", "tibia_g"], ["shin_r", "tibia_d"], ["foot_l", "pied_g"], ["foot_r", "pied_d"], ["up_l", "pointe_g"], ["up_r", "pointe_d"],
	["lining", "bassin"], ["arm_r", "bras_d"], ["arm_l", "bras_g"],
	["dual_arm_r", "double_d1"], ["dual_arm_l", "double_g1"], ["dual_fore_l", "double_g2"], ["shot_arm", "fusil_1"], ["carb_arm", "carabine_1"], ["coat_l", ""], ["coat_r", ""], ["torso", "torse"], ["dual_body", "torse"], ["shot_body", "torse"], ["carb_body", "torse"], ["fore_l", "avant_bras_g"],
	["aim_arm", "vise_bras"], ["head", "tete"], ["hat", "chapeau"], ["scarf", ""], ["fore_r", "avant_bras_d"], ["gun", "main_d"], ["aim_fore", "vise_avant"], ["aim_gun", "vise_main"],
	["dual_gun_l", "double_g3"], ["dual_fore_r", "double_d2"], ["dual_gun_r", "double_d3"], ["shot_fore", "fusil_2"], ["shot_gun", "fusil_3"], ["carb_fore", "carabine_2"], ["carb_gun", "carabine_3"]]


const LEGS := {"thigh_l": "Jambe_g", "shin_l": "Jambe_g", "foot_l": "Jambe_g", "up_l": "Jambe_g", "thigh_r": "Jambe_d", "shin_r": "Jambe_d", "foot_r": "Jambe_d", "up_r": "Jambe_d"}


func _plan() -> void:
	# « -- vesper2 » : la scène du nouveau dessin, mêmes os et mêmes animations.
	var drawing := "vesper2" if "vesper2" in OS.get_cmdline_user_args() else "vesper"
	title = drawing.capitalize().replace(" ", "")
	kind = &"hero"
	folder = "res://personnages/%s/" % drawing
	# Le nouveau dessin est plus clair que l'ancien : moins d'appoint.
	gain = 1.28 if drawing == "vesper2" else gain
	centre = Vector2(626.0, 1180.6)
	bones = BONES
	toes = TOES
	grips = GRIPS
	order = ORDER
	groups = LEGS
	grids = {"scarf": Vector2i(10, 6)}


func _hold(piece: String, at: Vector2) -> Dictionary:
	if piece == "scarf":
		var tail := "h" if at.y < 322.0 else "b"
		return _along(520.0 - at.x, [["echarpe", 0.0], ["echarpe_%s1" % tail, 110.0], ["echarpe_%s2" % tail, 240.0]])
	var side := "g" if piece == "coat_l" else "d"
	return _along(at.y, [["bassin", 610.0], ["manteau_%s1" % side, 690.0], ["manteau_%s2" % side, 810.0], ["manteau_%s3" % side, 920.0]])


## Vues tournées de la carabine, voir Turned : leur propre planche, rangée entre les pièces.
func _finish(motion: ProceduralMotion, pieces: Node) -> void:
	# Le nouveau dessin, plus fin que l'écran, a des réductions (mipmaps) contre le grain.
	if folder.ends_with("vesper2/"):
		_root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	motion.limbs = [pieces.get_node(^"Jambe_g"), pieces.get_node(^"Jambe_d")] as Array[Node2D]
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder + "tourne.json"))
	var sheet := CanvasTexture.new()
	sheet.diffuse_texture = load(folder + "tourne.webp")
	sheet.normal_texture = load(folder + "tourne_n.webp")
	var model := pieces.get_node(^"carb_gun") as Sprite2D
	var turned := Turned.new()
	turned.name = "Tourne"
	_add(motion, turned)
	motion.turned = turned
	turned.step = data.step
	turned.last = data.last
	var other := pieces.get_node(^"shot_gun") as Sprite2D
	turned.guns = {&"carbine": [model.region_rect, model.position, GRIPS.Carabine[4], 340.0], &"shotgun": [other.region_rect, other.position, GRIPS.Fusil[4], 298.0]}
	for spot: Array in data.views.coat.at:
		turned.coat_at.append(Vector2(spot[0], spot[1]))
	for spot: Array in data.views.torso.at:
		turned.chest_at.append(Vector2(spot[0], spot[1]))
	var place := func(node: Node2D, name_: String, before: String) -> void:
		node.name = name_
		node.visible = false
		_add(pieces, node)
		pieces.move_child(node, pieces.get_node(before).get_index())
	var limb := func(name_: String, piece: String, before: String) -> Sprite2D:
		var made: Dictionary = data.pieces[piece]
		var sprite := _cut(sheet, Rect2(made.region[0], made.region[1], made.region[2], made.region[3]), model.material)
		sprite.set_meta(&"corner", Vector2(made.corner[0], made.corner[1]))
		place.call(sprite, name_, before)
		return sprite
	turned.sleeves.append(limb.call("manche_fond", "sleeve_far", "lining"))
	var under: Sprite2D = limb.call("avant_dessous", "fore_far", "lining")
	turned.gun_back = _cut(model.texture, model.region_rect, model.material)
	place.call(turned.gun_back, "carabine_fond", "lining")
	turned.fores.append(limb.call("avant_fond", "fore_far", "lining"))
	for i in 2:
		var coat := _coat(data.views.coat, sheet, model.material)
		place.call(coat, "manteau_%d" % i, "torso")
		coat.skeleton = coat.get_path_to(_skeleton)
		turned.coats.append(coat)
	for i in 2:
		var made: Dictionary = data.views.torso
		var chest := _cut(sheet, Rect2(Vector2.ZERO, Vector2(made.size[0], made.size[1])), model.material)
		place.call(chest, "buste_%d" % i, "torso")
		var link := RemoteTransform2D.new()
		link.name = "vers_buste_%d" % i
		link.position = Vector2(made.corner[0], made.corner[1]) - _place("torse")
		link.scale = Vector2(2, 2)
		_add(_bones.torse, link)
		link.remote_path = link.get_path_to(chest)
		turned.chests.append(chest)
	turned.sleeves.append(limb.call("manche_milieu", "sleeve", "head"))
	turned.gun_front = _cut(model.texture, model.region_rect, model.material)
	place.call(turned.gun_front, "carabine_devant", "fore_r")
	turned.sleeves.append(limb.call("manche_devant", "sleeve", "fore_r"))
	turned.fores.append(limb.call("avant_devant", "fore", "fore_r"))
	turned.fores.append(under)
	# Deux bras différents : la planche des vues tournées donne alors aussi ceux de droite.
	if data.pieces.has("sleeve_r"):
		for limb_name: String in ["sleeve", "sleeve_far", "fore", "fore_far"]:
			for ending: String in ["", "_r"]:
				var art: Dictionary = data.pieces[limb_name + ending]
				turned.arts[StringName(limb_name + ending)] = [Rect2(art.region[0], art.region[1], art.region[2], art.region[3]), Vector2(art.corner[0], art.corner[1])]
	for leg: Array in [["foot_r", "pied_d", "pied_g", "Jambe_g"], ["foot_l", "pied_g", "pied_d", "Jambe_d"]]:
		var from := pieces.find_child(leg[0]) as Sprite2D
		var sole := _cut(from.texture, from.region_rect, from.material)
		sole.name = leg[0] + "_autre"
		sole.visible = false
		_add(pieces.get_node(leg[3]), sole)
		var link := RemoteTransform2D.new()
		link.name = "vers_" + sole.name
		link.position = from.position - _place(leg[1])
		link.scale = from.scale
		_add(_bones[leg[2]], link)
		link.remote_path = link.get_path_to(sole)
		turned.soles.append(sole)
	for name_: String in ["lining", "coat_l", "coat_r", "carb_body", "carb_arm", "carb_fore", "carb_gun", "shot_body", "shot_arm", "shot_fore", "shot_gun"]:
		turned.hidden.append(pieces.get_node(name_))


func _cut(sheet: Texture2D, region: Rect2, paint: Material) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = sheet
	sprite.centered = false
	sprite.region_enabled = true
	sprite.region_rect = region
	sprite.material = paint
	sprite.scale = Vector2(2, 2)
	return sprite


## Manteau souple : ses deux pans gardent les os de celui de dos.
func _coat(made: Dictionary, sheet: Texture2D, paint: Material) -> Polygon2D:
	const CELLS := Vector2i(8, 9)
	var mesh := Polygon2D.new()
	mesh.texture = sheet
	mesh.material = paint
	var size := Vector2(made.size[0], made.size[1])
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	var weights := {}
	for j in CELLS.y + 1:
		for i in CELLS.x + 1:
			var at := Vector2(i, j) / Vector2(CELLS) * size
			uvs.append(at)
			points.append(Vector2(made.corner[0], made.corner[1]) + at * 2.0)
			var right := smoothstep(560.0, 750.0, points[-1].x)
			for side: String in ["coat_l", "coat_r"]:
				var held := _hold(side, points[-1])
				for bone: String in held:
					if not weights.has(bone):
						weights[bone] = PackedFloat32Array()
						weights[bone].resize((CELLS.x + 1) * (CELLS.y + 1))
					weights[bone][points.size() - 1] += held[bone] * (right if side == "coat_r" else 1.0 - right)
	var faces := []
	for j in CELLS.y:
		for i in CELLS.x:
			var a := j * (CELLS.x + 1) + i
			faces.append(PackedInt32Array([a, a + 1, a + CELLS.x + 2]))
			faces.append(PackedInt32Array([a, a + CELLS.x + 2, a + CELLS.x + 1]))
	mesh.polygon = points
	mesh.uv = uvs
	mesh.polygons = faces
	for bone: String in weights:
		mesh.add_bone(_skeleton.get_path_to(_bones[bone]), weights[bone])
	return mesh


func _clips() -> Dictionary:
	return {
		&"repos": _idle(), &"tir": _shoot(), &"touche": _hurt(), &"chute": _fall(),
		&"marche_avant": _walk(0.0, 1.0), &"marche_arriere": _walk(0.0, -1.0), &"marche_gauche": _walk(-1.0, 0.0), &"marche_droite": _walk(1.0, 0.0),
	}


func _idle() -> Animation:
	var anim := Animation.new()
	anim.length = 3.2
	anim.loop_mode = Animation.LOOP_LINEAR
	_wave(anim, "bassin", "position", Vector2(0, 5), Vector2(3, 3), 1, .1)
	_wave(anim, "bassin", "rotation", 0.0, 0.0, 1, 0.0)
	_wave(anim, "torse", "rotation", 0.0, .008, 1, .2)
	_wave(anim, "torse", "scale", Vector2(1, 1.004), Vector2(.004, .009), 1, .0)
	_wave(anim, "tete", "rotation", 0.0, .018, 1, .4)
	_wave(anim, "bras_g", "rotation", .0, .03, 1, .3)
	_wave(anim, "avant_bras_g", "rotation", .0, .03, 1, .45)
	_cloth(anim, 0.0, .035, .10, 0.0, 2)
	return anim


## Vent dans l'écharpe et le manteau : `trail` les couche d'un côté.
func _cloth(anim: Animation, trail: float, coat: float, scarf: float, beat: float, turns: int) -> void:
	for side: String in ["g", "d"]:
		var late := 0.0 if side == "g" else .12 + beat
		_wave(anim, "manteau_%s1" % side, "rotation", trail * .4, coat * .5, turns, late)
		_wave(anim, "manteau_%s2" % side, "rotation", trail * .5, coat, turns, late + .14)
		_wave(anim, "manteau_%s3" % side, "rotation", trail * .4, coat * 1.6, turns, late + .28)
	for tail: String in ["h", "b"]:
		var late := 0.0 if tail == "h" else .3
		_wave(anim, "echarpe_%s1" % tail, "rotation", -trail * .5, scarf, turns, late)
		_wave(anim, "echarpe_%s2" % tail, "rotation", -trail * .6, scarf * 1.7, turns, late + .22)


## Une boucle vaut deux pas. `x` : vers la droite, `y` : vers le fond. Les pieds
## viennent de ProceduralMotion, calés sur la même phase.
func _walk(x: float, y: float) -> Animation:
	var anim := Animation.new()
	anim.length = 1.0
	anim.loop_mode = Animation.LOOP_LINEAR
	var side := absf(x)
	_wave(anim, "bassin", "position", Vector2(x * 10.0, 44), Vector2(0, 20), 2, .02)
	_wave(anim, "bassin", "rotation", x * .03, .035, 1, .10)
	_wave(anim, "torse", "rotation", x * .07, -.05 * (1.0 - .4 * side), 1, .16)
	_wave(anim, "torse", "scale", Vector2(1, .975 if y > 0.0 else 1.0), Vector2(0, .008), 2, .2)
	_wave(anim, "tete", "rotation", -x * .05, .03, 1, .22)
	# De dos, un bras qui balance monte et raccourcit.
	_wave(anim, "bras_g", "rotation", .05, .16, 1, .52)
	_wave(anim, "bras_g", "scale", Vector2(1, .95), Vector2(0, .07), 1, .50)
	_wave(anim, "avant_bras_g", "rotation", -.10, .20, 1, .60)
	_cloth(anim, x * .20, .085, .16, .25, 1)
	return anim


func _shoot() -> Animation:
	var anim := Animation.new()
	anim.length = .2
	_track(anim, "Appuis", "recoil", [[0.0, 0.0], [.035, 1.0], [.09, .45], [.2, 0.0]])
	_track(anim, "tete", "rotation", [[0.0, 0.0], [.04, .035], [.2, 0.0]])
	return anim


func _hurt() -> Animation:
	var anim := Animation.new()
	anim.length = .34
	_track(anim, "bassin", "position", [[0.0, Vector2.ZERO], [.06, Vector2(-8, 52)], [.18, Vector2(-4, 34)], [.34, Vector2(0, 8)]])
	_track(anim, "bassin", "rotation", [[0.0, 0.0], [.06, -.05], [.18, -.02], [.34, 0.0]])
	_track(anim, "torse", "rotation", [[0.0, 0.0], [.05, .15], [.16, .06], [.34, 0.0]])
	_track(anim, "torse", "scale", [[0.0, Vector2.ONE], [.06, Vector2(1.02, .94)], [.18, Vector2(1, .98)], [.34, Vector2.ONE]])
	_track(anim, "tete", "rotation", [[0.0, 0.0], [.07, -.2], [.18, .05], [.34, 0.0]])
	_track(anim, "bras_g", "rotation", [[0.0, 0.0], [.08, .5], [.2, .25], [.34, 0.0]])
	_track(anim, "avant_bras_g", "rotation", [[0.0, 0.0], [.08, .3], [.2, .2], [.34, 0.0]])
	return anim


## Le coup le redresse, ses genoux lâchent, il reste un instant à genoux, puis tombe
## en avant. Son chapeau roule. La perspective est dans ProceduralMotion.
func _fall() -> Animation:
	var anim := Animation.new()
	anim.length = 1.25
	_track(anim, "Appuis", "kneel", [[0.0, 0.0], [.10, .04], [.40, 1.0], [.45, .95], [.52, 1.0], [1.25, 1.0]])
	_track(anim, "Appuis", "prone", [[0.0, 0.0], [.50, 0.0], [.62, .07], [.88, 1.0], [.95, .95], [1.02, 1.0], [1.25, 1.0]])
	_track(anim, "Appuis", "loose", [[0.0, 0.0], [.72, 0.0], [.86, .45], [1.02, .85], [1.15, 1.0], [1.25, 1.0]])
	_track(anim, "bassin", "position", [[0.0, Vector2.ZERO], [.12, Vector2(-12, 0)], [.45, Vector2(10, 0)], [1.25, Vector2(16, 0)]])
	_track(anim, "bassin", "rotation", [[0.0, 0.0], [.12, -.07], [.45, .05], [.62, .02], [.88, .10], [1.25, .08]])
	_track(anim, "torse", "rotation", [[0.0, 0.0], [.10, .14], [.42, -.10], [.62, .08], [.88, .05], [1.25, .05]])
	_track(anim, "torse", "scale", [[0.0, Vector2.ONE], [.10, Vector2(1, 1.03)], [.42, Vector2(1.02, .93)], [.62, Vector2.ONE], [1.25, Vector2.ONE]])
	_track(anim, "tete", "rotation", [[0.0, 0.0], [.10, -.24], [.42, .22], [.62, .12], [.88, -.25], [1.25, -.32]])
	_track(anim, "bras_g", "rotation", [[0.0, 0.0], [.12, .55], [.42, .12], [.62, .35], [.88, 1.75], [1.25, 1.65]])
	_track(anim, "avant_bras_g", "rotation", [[0.0, 0.0], [.12, .35], [.42, .05], [.88, .55], [1.25, .65]])
	_track(anim, "bras_d", "rotation", [[0.0, 0.0], [.12, -.15], [.42, .55], [.62, .40], [.88, -.55], [1.25, -.50]])
	_track(anim, "avant_bras_d", "rotation", [[0.0, 0.0], [.42, 1.15], [.62, 1.0], [.88, .35], [1.25, .40]])
	_track(anim, "main_d", "rotation", [[0.0, 0.0], [.42, .55], [.88, .25], [1.25, .35]])
	# Les autres armes : les bras lâchent, l'arme touche terre avec les mains.
	_track(anim, "double_d1", "rotation", [[0.0, 0.0], [.12, -.15], [.42, .55], [.62, .40], [.88, -.45], [1.25, -.40]])
	_track(anim, "double_d2", "rotation", [[0.0, 0.0], [.42, 1.15], [.62, 1.0], [.88, .45], [1.25, .50]])
	_track(anim, "double_g1", "rotation", [[0.0, 0.0], [.12, .15], [.42, -.55], [.62, -.40], [.88, .45], [1.25, .40]])
	_track(anim, "double_g2", "rotation", [[0.0, 0.0], [.42, -1.15], [.62, -1.0], [.88, -.45], [1.25, -.50]])
	for arm: String in ["fusil", "carabine"]:
		_track(anim, arm + "_1", "rotation", [[0.0, 0.0], [.12, -.10], [.42, .45], [.62, .35], [.88, -.20], [1.25, -.15]])
		_track(anim, arm + "_2", "rotation", [[0.0, 0.0], [.42, .50], [.62, .45], [.88, .35], [1.25, .40]])
		_track(anim, arm + "_3", "rotation", [[0.0, 0.0], [.42, .25], [.88, .10], [1.25, .15]])
	for side: String in ["g", "d"]:
		var out := 1.0 if side == "g" else -1.0
		_track(anim, "manteau_%s1" % side, "rotation", [[0.0, 0.0], [.42, .10 * out], [.75, -.05 * out], [.95, .22 * out], [1.25, .16 * out]])
		_track(anim, "manteau_%s2" % side, "rotation", [[0.0, 0.0], [.42, .16 * out], [.75, -.10 * out], [.98, .20 * out], [1.25, .12 * out]])
		_track(anim, "manteau_%s3" % side, "rotation", [[0.0, 0.0], [.42, .22 * out], [.78, -.15 * out], [1.02, .25 * out], [1.25, .10 * out]])
	return anim
