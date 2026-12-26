extends SceneTree
## Atelier commun des scènes articulées : os, pièces, maillages, bras armés,
## AnimationPlayer et AnimationTree. Chaque personnage ne décrit que ses os, ses
## pièces et ses animations : voir vesper_scene.gd et bandit_scene.gd.

var title: String
var kind: StringName           # entrée de Yard.TALL
var folder: String
var metre := 615.0             # unités de dessin par mètre
var centre: Vector2            # contact au sol, dans le dessin
var gain := 1.5
var bones := {}                # os : parent, place au repos (1252 unités par case)
var toes := {}                 # bout de la botte à la semelle visible
var grips := {}                # voir _grip
var order: Array[Array] = []   # de l'arrière vers l'avant : pièce, os ou "", dessin, échelle
var grids := {}                # mailles des pièces souples
var groups := {}               # pièces rangées ensemble, pour changer leur ordre
var _bones := {}
var _root: Node2D
var _skeleton: Skeleton2D


## Remplit la description ci-dessus.
func _plan() -> void:
	pass


## Réglages propres au personnage, une fois la scène montée.
func _finish(_motion: ProceduralMotion, _pieces: Node) -> void:
	pass


## Os qui tiennent un point d'une pièce souple, et leurs parts.
func _hold(_piece: String, _at: Vector2) -> Dictionary:
	return {}


## Animations par nom. Il faut repos, les quatre marche_*, tir, touche et chute.
func _clips() -> Dictionary:
	return {}


func _initialize() -> void:
	_plan()
	_root = Node2D.new()
	_root.name = title
	var sheet := CanvasTexture.new()
	sheet.diffuse_texture = load(folder + "pieces.webp")
	sheet.normal_texture = load(folder + "pieces_n.webp")
	var paint := ShaderMaterial.new()
	paint.shader = load("res://view/actor.gdshader")
	paint.set_shader_parameter(&"gain", gain)
	# Chacun a son éclat d'impact.
	paint.resource_local_to_scene = true
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder + "pieces.json"))

	_add(_root, _shadow())
	# Le dessin a ses semelles à l'origine de la scène.
	var figure := Node2D.new()
	figure.name = "Dessin"
	figure.position = -centre
	_add(_root, figure)
	_skeleton = Skeleton2D.new()
	_skeleton.name = "Squelette"
	_add(figure, _skeleton)
	for bone: String in bones:
		_bone(bone)
	var pieces := Node2D.new()
	pieces.name = "Pieces"
	_add(figure, pieces)
	for item: Array in order:
		var piece: Dictionary = data.pieces[item[2] if item.size() > 2 else item[0]]
		if item[1]:
			var shelf := pieces
			if groups.has(item[0]):
				shelf = pieces.get_node_or_null(NodePath(groups[item[0]]))
				if not shelf:
					shelf = Node2D.new()
					shelf.name = groups[item[0]]
					_add(pieces, shelf)
			_rigid(shelf, item[0], item[1], piece, sheet, paint, item[3] if item.size() > 3 else Vector2.ONE)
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
	motion.kind = kind
	motion.metre = metre
	motion.centre = centre
	motion.tree = tree
	motion.skeleton = _skeleton
	motion.pelvis = _bones.bassin
	motion.thighs = [_bones.cuisse_g, _bones.cuisse_d] as Array[Bone2D]
	motion.shins = [_bones.tibia_g, _bones.tibia_d] as Array[Bone2D]
	motion.feet = [_bones.pied_g, _bones.pied_d] as Array[Bone2D]
	motion.head = _bones.tete
	motion.hat = _bones.get("chapeau")
	motion.scarf = _bones.get("echarpe")
	motion.toes = [_bones.pointe_g, _bones.pointe_d] as Array[Bone2D]
	motion.flat = [pieces.find_child("foot_l"), pieces.find_child("foot_r")] as Array[CanvasItem]
	motion.raised = [pieces.find_child("up_l"), pieces.find_child("up_r")] as Array[CanvasItem]
	for toe: String in toes:
		_bones[toe].set_meta(&"end", toes[toe] - _place(toe))
	for name_: String in grips:
		motion.grips.append(_grip(motion, name_, grips[name_], pieces))
	motion.shade = _root.get_node(^"Ombre")
	_finish(motion, pieces)

	var scene := PackedScene.new()
	var error := scene.pack(_root)
	if not error:
		error = ResourceSaver.save(scene, folder + title + ".tscn")
	print(title.to_upper(), " ", error_string(error), " : ", _bones.size(), " os, ", order.size(), " pièces")
	_root.free()
	quit(error)


func _grip(motion: Node, name_: String, made: Array, pieces: Node) -> Grip:
	var grip := Grip.new()
	grip.name = name_
	_add(motion, grip)
	grip.weapon = made[0]
	grip.tip = made[1]
	grip.aimed = made[2]
	grip.upper = _bones[made[3][0]]
	grip.fore = _bones[made[3][1]]
	grip.hand = _bones[made[3][2]]
	grip.axis = deg_to_rad(made[6])
	grip.short = made[7]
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


func _place(bone: String) -> Vector2:
	return Vector2(bones[bone][1], bones[bone][2])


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
	var parent: String = bones[bone][0]
	node.position = _place(bone) - (_place(parent) if parent else Vector2.ZERO)
	node.rest = node.transform
	node.set_autocalculate_length_and_angle(false)
	node.set_length(60.0)
	_add(_bones[parent] if parent else _skeleton, node)
	_bones[bone] = node


## Pièce rigide : l'os la déplace, l'ordre de dessin reste celui de la liste.
func _rigid(parent: Node2D, piece: String, bone: String, data: Dictionary, sheet: Texture2D, paint: Material, size: Vector2) -> void:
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
	link.position = (sprite.position - _place(bone)) * size
	link.scale = sprite.scale * size
	_add(_bones[bone], link)
	link.remote_path = link.get_path_to(sprite)


## Pièce souple : une grille dont chaque point suit un ou deux os.
func _soft(parent: Node2D, piece: String, data: Dictionary, sheet: Texture2D, paint: Material) -> void:
	var size := Vector2(data.region[2], data.region[3])
	var corner := Vector2(data.corner[0], data.corner[1])
	var cells: Vector2i = grids.get(piece, Vector2i(5, 9))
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


static func _along(where: float, stops: Array) -> Dictionary:
	for i in stops.size() - 1:
		if where < stops[i + 1][1]:
			var t := smoothstep(0.0, 1.0, clampf((where - stops[i][1]) / (stops[i + 1][1] - stops[i][1]), 0.0, 1.0))
			return {stops[i][0]: 1.0 - t, stops[i + 1][0]: t}
	return {stops[-1][0]: 1.0}


# ------------------------------------------------------------------ animations

func _library() -> AnimationLibrary:
	var library := AnimationLibrary.new()
	var made := _clips()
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
