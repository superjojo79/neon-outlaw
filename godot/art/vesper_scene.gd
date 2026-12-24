extends SceneTree
## Écrit personnages/vesper/Vesper.tscn : pièces, os, maillages et animations.
##   godot --headless --path . -s art/vesper_scene.gd

const FOLDER := "res://personnages/vesper/"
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
## Bras et armes : arme, canon de Yard.TIPS, visée, os, bout du canon, pièces, inclinaison dessinée,
## part de la visée suivie, relèvement et recul.
const GRIPS := {
	"Repos": [&"revolver", &"hero", false, ["bras_d", "avant_bras_d", "main_d"], Vector2(871, 81), ["torso", "arm_l", "fore_l", "arm_r", "fore_r", "gun"], 0.0, 1.0, .3, Vector2(-8, -42)],
	"Visee": [&"revolver", &"hero", true, ["vise_bras", "vise_avant", "vise_main"], Vector2(858, -7), ["torso", "arm_l", "fore_l", "aim_arm", "aim_fore", "aim_gun"], .26, 1.0, .3, Vector2(-8, -42)],
	"DoubleDroit": [&"dual", &"dual", true, ["double_d1", "double_d2", "double_d3"], Vector2(852, 88), ["dual_body", "dual_arm_r", "dual_fore_r", "dual_gun_r"], 0.0, 1.0, .25, Vector2(-6, -38)],
	"DoubleGauche": [&"dual", &"left", true, ["double_g1", "double_g2", "double_g3"], Vector2(468, 87), ["dual_arm_l", "dual_fore_l", "dual_gun_l"], .08, 1.0, -.25, Vector2(6, -38)],
	"Fusil": [&"shotgun", &"shotgun", true, ["fusil_1", "fusil_2", "fusil_3"], Vector2(996, 170), ["shot_body", "shot_arm", "shot_fore", "shot_gun"], 0.0, .2, -.16, Vector2(34, -20)],
	"Carabine": [&"carbine", &"carbine", true, ["carabine_1", "carabine_2", "carabine_3"], Vector2(1016, 107), ["carb_body", "carb_arm", "carb_fore", "carb_gun"], 0.0, .2, -.10, Vector2(24, -14)],
}
## De l'arrière vers l'avant : pièce de pieces.json et os qui la porte. Sans os : maillage.
const ORDER := [["thigh_l", "cuisse_g"], ["thigh_r", "cuisse_d"], ["shin_l", "tibia_g"], ["shin_r", "tibia_d"], ["foot_l", "pied_g"], ["foot_r", "pied_d"], ["up_l", "pointe_g"], ["up_r", "pointe_d"],
	["lining", "bassin"], ["arm_r", "bras_d"], ["arm_l", "bras_g"],
	["dual_arm_r", "double_d1"], ["dual_arm_l", "double_g1"], ["dual_fore_l", "double_g2"], ["shot_arm", "fusil_1"], ["carb_arm", "carabine_1"], ["coat_l", ""], ["coat_r", ""], ["torso", "torse"], ["dual_body", "torse"], ["shot_body", "torse"], ["carb_body", "torse"], ["fore_l", "avant_bras_g"],
	["aim_arm", "vise_bras"], ["head", "tete"], ["hat", "chapeau"], ["scarf", ""], ["fore_r", "avant_bras_d"], ["gun", "main_d"], ["aim_fore", "vise_avant"], ["aim_gun", "vise_main"],
	["dual_gun_l", "double_g3"], ["dual_fore_r", "double_d2"], ["dual_gun_r", "double_d3"], ["shot_fore", "fusil_2"], ["shot_gun", "fusil_3"], ["carb_fore", "carabine_2"], ["carb_gun", "carabine_3"]]

var _bones := {}
var _root: Node2D
var _skeleton: Skeleton2D


func _initialize() -> void:
	_root = Node2D.new()
	_root.name = "Vesper"
	var sheet := CanvasTexture.new()
	sheet.diffuse_texture = load(FOLDER + "pieces.webp")
	sheet.normal_texture = load(FOLDER + "pieces_n.webp")
	var paint := ShaderMaterial.new()
	paint.shader = load("res://view/actor.gdshader")
	paint.set_shader_parameter(&"gain", 1.5)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FOLDER + "pieces.json"))

	_add(_root, _shadow())
	# Le dessin a ses semelles à l'origine de la scène.
	var figure := Node2D.new()
	figure.name = "Dessin"
	figure.position = -ProceduralMotion.CENTRE
	_add(_root, figure)
	_skeleton = Skeleton2D.new()
	_skeleton.name = "Squelette"
	_add(figure, _skeleton)
	for bone: String in BONES:
		_bone(bone)
	var pieces := Node2D.new()
	pieces.name = "Pieces"
	_add(figure, pieces)
	for item: Array in ORDER:
		var piece: Dictionary = data.pieces[item[0]]
		if item[1]:
			_rigid(pieces, item[0], item[1], piece, sheet, paint)
		else:
			_soft(pieces, item[0], piece, sheet, paint)

	var motion := ProceduralMotion.new()
	motion.name = "Appuis"
	_add(_root, motion)
	var player := AnimationPlayer.new()
	player.name = "Animations"
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_add(_root, player)
	player.add_animation_library(&"", _library())
	var tree := AnimationTree.new()
	tree.name = "Melange"
	_add(_root, tree)
	tree.anim_player = tree.get_path_to(player)
	tree.root_node = NodePath("..")
	tree.tree_root = _blend_tree()
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	tree.deterministic = true
	tree.active = true
	motion.tree = tree
	motion.skeleton = _skeleton
	motion.pelvis = _bones.bassin
	motion.thighs = [_bones.cuisse_g, _bones.cuisse_d] as Array[Bone2D]
	motion.shins = [_bones.tibia_g, _bones.tibia_d] as Array[Bone2D]
	motion.feet = [_bones.pied_g, _bones.pied_d] as Array[Bone2D]
	motion.head = _bones.tete
	motion.hat = _bones.chapeau
	motion.toes = [_bones.pointe_g, _bones.pointe_d] as Array[Bone2D]
	motion.flat = [pieces.get_node(^"foot_l"), pieces.get_node(^"foot_r")] as Array[CanvasItem]
	motion.raised = [pieces.get_node(^"up_l"), pieces.get_node(^"up_r")] as Array[CanvasItem]
	for toe: String in TOES:
		_bones[toe].set_meta(&"end", TOES[toe] - _place(toe))
	for title: String in GRIPS:
		motion.grips.append(_grip(motion, title, GRIPS[title], pieces))
	motion.shade = _root.get_node(^"Ombre")

	var scene := PackedScene.new()
	var error := scene.pack(_root)
	if not error:
		error = ResourceSaver.save(scene, FOLDER + "Vesper.tscn")
	print("VESPER ", error_string(error), " : ", _bones.size(), " os, ", ORDER.size(), " pièces")
	_root.free()
	quit(error)


func _grip(motion: Node, title: String, made: Array, pieces: Node) -> Grip:
	var grip := Grip.new()
	grip.name = title
	_add(motion, grip)
	grip.weapon = made[0]
	grip.tip = made[1]
	grip.aimed = made[2]
	grip.upper = _bones[made[3][0]]
	grip.fore = _bones[made[3][1]]
	grip.hand = _bones[made[3][2]]
	grip.tilt = made[6]
	grip.sway = made[7]
	grip.climb = made[8]
	grip.kick = made[9]
	grip.barrel = Marker2D.new()
	grip.barrel.name = "Canon"
	grip.barrel.position = made[4] - _place(made[3][2])
	_add(grip.hand, grip.barrel)
	for piece: String in made[5]:
		grip.pieces.append(pieces.get_node(piece))
	return grip


func _add(parent: Node, child: Node) -> void:
	parent.add_child(child)
	child.owner = _root


static func _place(bone: String) -> Vector2:
	return Vector2(BONES[bone][1], BONES[bone][2])


func _shadow() -> Sprite2D:
	var fade := Gradient.new()
	fade.offsets = [0.0, .35, 1.0]
	fade.colors = [Color.WHITE, Color(1, 1, 1, .6), Color(1, 1, 1, 0)]
	var spot := GradientTexture2D.new()
	spot.gradient = fade
	spot.fill = GradientTexture2D.FILL_RADIAL
	spot.fill_from = Vector2(.5, .5)
	spot.fill_to = Vector2(1, .5)
	spot.width = 128
	spot.height = 128
	var sprite := Sprite2D.new()
	sprite.name = "Ombre"
	sprite.texture = spot
	sprite.modulate = Color(.02, .01, .04, .8)
	sprite.light_mask = 0
	sprite.scale = Vector2(434.0, 139.0) / 64.0
	return sprite


func _bone(bone: String) -> void:
	var node := Bone2D.new()
	node.name = bone
	var parent: String = BONES[bone][0]
	node.position = _place(bone) - (_place(parent) if parent else Vector2.ZERO)
	node.rest = node.transform
	node.set_autocalculate_length_and_angle(false)
	node.set_length(60.0)
	_add(_bones[parent] if parent else _skeleton, node)
	_bones[bone] = node


## Pièce rigide : l'os la déplace, l'ordre de dessin reste celui de la liste.
func _rigid(parent: Node2D, piece: String, bone: String, data: Dictionary, sheet: Texture2D, paint: Material) -> void:
	var sprite := Sprite2D.new()
	sprite.name = piece
	sprite.texture = sheet
	sprite.centered = false
	sprite.region_enabled = true
	sprite.region_rect = Rect2(data.region[0], data.region[1], data.region[2], data.region[3])
	sprite.material = paint
	sprite.position = Vector2(data.corner[0], data.corner[1])
	sprite.scale = Vector2(2, 2)
	_add(parent, sprite)
	var link := RemoteTransform2D.new()
	link.name = "vers_" + piece
	link.position = sprite.position - _place(bone)
	link.scale = sprite.scale
	_add(_bones[bone], link)
	link.remote_path = link.get_path_to(sprite)


## Pièce souple : une grille dont chaque point suit un ou deux os.
func _soft(parent: Node2D, piece: String, data: Dictionary, sheet: Texture2D, paint: Material) -> void:
	var size := Vector2(data.region[2], data.region[3])
	var corner := Vector2(data.corner[0], data.corner[1])
	var cells := Vector2i(10, 6) if piece == "scarf" else Vector2i(5, 9)
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	var weights := {}
	for j in cells.y + 1:
		for i in cells.x + 1:
			var at := Vector2(i, j) / Vector2(cells) * size
			uvs.append(at + Vector2(data.region[0], data.region[1]))
			points.append(corner + at * 2.0)
			var held := _hold(piece, corner + at * 2.0)
			for bone: String in held:
				if not weights.has(bone):
					weights[bone] = PackedFloat32Array()
					weights[bone].resize((cells.x + 1) * (cells.y + 1))
				weights[bone][points.size() - 1] = held[bone]
	var faces := []
	for j in cells.y:
		for i in cells.x:
			var a := j * (cells.x + 1) + i
			faces.append(PackedInt32Array([a, a + 1, a + cells.x + 2]))
			faces.append(PackedInt32Array([a, a + cells.x + 2, a + cells.x + 1]))
	var mesh := Polygon2D.new()
	mesh.name = piece
	mesh.texture = sheet
	mesh.material = paint
	mesh.polygon = points
	mesh.uv = uvs
	mesh.polygons = faces
	_add(parent, mesh)
	mesh.skeleton = mesh.get_path_to(_skeleton)
	for bone: String in weights:
		mesh.add_bone(_skeleton.get_path_to(_bones[bone]), weights[bone])


static func _hold(piece: String, at: Vector2) -> Dictionary:
	if piece == "scarf":
		var tail := "h" if at.y < 322.0 else "b"
		return _along(520.0 - at.x, [["echarpe", 0.0], ["echarpe_%s1" % tail, 110.0], ["echarpe_%s2" % tail, 240.0]])
	var side := "g" if piece == "coat_l" else "d"
	return _along(at.y, [["bassin", 610.0], ["manteau_%s1" % side, 690.0], ["manteau_%s2" % side, 810.0], ["manteau_%s3" % side, 920.0]])


static func _along(where: float, stops: Array) -> Dictionary:
	for i in stops.size() - 1:
		if where < stops[i + 1][1]:
			var t := smoothstep(0.0, 1.0, clampf((where - stops[i][1]) / (stops[i + 1][1] - stops[i][1]), 0.0, 1.0))
			return {stops[i][0]: 1.0 - t, stops[i + 1][0]: t}
	return {stops[-1][0]: 1.0}


# ------------------------------------------------------------------ animations

func _library() -> AnimationLibrary:
	var library := AnimationLibrary.new()
	var made := {
		&"repos": _idle(), &"tir": _shoot(), &"touche": _hurt(), &"chute": _fall(),
		&"marche_avant": _walk(0.0, 1.0), &"marche_arriere": _walk(0.0, -1.0), &"marche_gauche": _walk(-1.0, 0.0), &"marche_droite": _walk(1.0, 0.0),
	}
	# Valeurs de repos de tout ce qui est animé, base des mélanges.
	var reset := Animation.new()
	reset.length = .001
	for anim: Animation in made.values():
		for track in anim.get_track_count():
			var path := anim.track_get_path(track)
			if reset.find_track(path, Animation.TYPE_VALUE) < 0:
				var at := reset.add_track(Animation.TYPE_VALUE)
				reset.track_set_path(at, path)
				var node := _root.get_node(NodePath(path.get_concatenated_names()))
				reset.track_insert_key(at, 0.0, node.get(path.get_concatenated_subnames()))
	library.add_animation(&"RESET", reset)
	for title: StringName in made:
		library.add_animation(title, made[title])
	return library


func _track(anim: Animation, bone: String, what: String, keys: Array) -> void:
	var node: Node = _bones[bone] if _bones.has(bone) else _root.get_node(bone)
	var track := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(track, NodePath("%s:%s" % [_root.get_path_to(node), what]))
	anim.track_set_interpolation_type(track, Animation.INTERPOLATION_CUBIC if keys.size() > 3 else Animation.INTERPOLATION_LINEAR)
	anim.track_set_interpolation_loop_wrap(track, true)
	for key: Array in keys:
		var value: Variant = key[1]
		if value is Vector2 and what == "position":
			value += (node as Node2D).position
		anim.track_insert_key(track, key[0], value)


## Sinusoïde échantillonnée : `swing` autour de `middle`, `turns` fois par boucle, en retard de `late`.
func _wave(anim: Animation, bone: String, what: String, middle: Variant, swing: Variant, turns: int, late: float) -> void:
	var keys := []
	for i in 13:
		var t := i / 12.0
		keys.append([t * anim.length, middle + swing * sin(TAU * (t * turns - late))])
	_track(anim, bone, what, keys)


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


func _blend_tree() -> AnimationNodeBlendTree:
	var tree := AnimationNodeBlendTree.new()
	var ways := AnimationNodeBlendSpace2D.new()
	ways.sync = true
	for spot: Array in [["marche_avant", Vector2(0, 1)], ["marche_arriere", Vector2(0, -1)], ["marche_gauche", Vector2(-1, 0)], ["marche_droite", Vector2(1, 0)]]:
		ways.add_blend_point(_clip(spot[0]), spot[1])
	var shot := AnimationNodeOneShot.new()
	shot.filter_enabled = true
	shot.set_filter_path(NodePath("Appuis:recoil"), true)
	shot.set_filter_path(NodePath("%s:rotation" % _root.get_path_to(_bones.tete)), true)
	var hit := AnimationNodeOneShot.new()
	hit.fadein_time = .03
	hit.fadeout_time = .14
	var state := AnimationNodeTransition.new()
	state.xfade_time = .10
	state.add_input("debout")
	state.add_input("a_terre")
	for node: Array in [["repos", _clip("repos")], ["cap", ways], ["phase", AnimationNodeTimeSeek.new()], ["allure", AnimationNodeBlend2.new()],
			["clip_tir", _clip("tir")], ["tir", shot], ["clip_touche", _clip("touche")], ["touche", hit], ["chute", _clip("chute")], ["etat", state]]:
		tree.add_node(node[0], node[1])
	for link: Array in [["phase", 0, "cap"], ["allure", 0, "repos"], ["allure", 1, "phase"], ["touche", 0, "allure"], ["touche", 1, "clip_touche"],
			["tir", 0, "touche"], ["tir", 1, "clip_tir"], ["etat", 0, "tir"], ["etat", 1, "chute"], ["output", 0, "etat"]]:
		tree.connect_node(link[0], link[1], link[2])
	return tree


func _clip(title: String) -> AnimationNodeAnimation:
	var node := AnimationNodeAnimation.new()
	node.animation = title
	return node
