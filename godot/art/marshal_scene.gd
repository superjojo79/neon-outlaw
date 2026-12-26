extends "res://art/sniper_scene.gd"
## Écrit personnages/marshal/Marshal.tscn : le marshal, vu de face, avec les gestes du tireur d'élite.
##   godot --headless --path . -s art/marshal_scene.gd

const SITES := {
	"bassin": ["", 505, 570], "torse": ["bassin", 505, 545], "tete": ["torse", 515, 175],
	"porte": ["torse", 200, 395], "fusil": ["porte", 365, 445], "canon": ["fusil", 470, 440],
	"bras_g": ["torse", 265, 245], "avant_bras_g": ["bras_g", 200, 395], "main_g": ["avant_bras_g", 365, 445],
	"bras_d": ["torse", 740, 262], "avant_bras_d": ["bras_d", 762, 385], "main_d": ["avant_bras_d", 688, 548],
	"cape": ["torse", 505, 500], "cape_g1": ["cape", 230, 620], "cape_g2": ["cape_g1", 170, 770], "cape_d1": ["cape", 790, 640], "cape_d2": ["cape_d1", 850, 790],
	"cuisse_g": ["bassin", 400, 560], "tibia_g": ["cuisse_g", 378, 745], "pied_g": ["tibia_g", 366, 908],
	"cuisse_d": ["bassin", 608, 555], "tibia_d": ["cuisse_d", 604, 735], "pied_d": ["tibia_d", 600, 915],
	"pointe_g": ["tibia_g", 366, 905], "pointe_d": ["tibia_d", 600, 912],
}
const PARTS: Array[Array] = [["cape", ""],
	["foot_l", "pied_g"], ["up_l", "pointe_g", "foot_l"], ["shin_l", "tibia_g"], ["thigh_l", "cuisse_g"],
	["foot_r", "pied_d"], ["up_r", "pointe_d", "foot_r"], ["shin_r", "tibia_d"], ["thigh_r", "cuisse_d"],
	["arm_l", "bras_g"], ["arm_r", "bras_d"], ["torso", "torse"], ["head", "tete"], ["fore_r", "avant_bras_d"], ["fore_l", "avant_bras_g"], ["gun", "fusil"], ["hand_r", "main_d"]]


func _plan() -> void:
	title = "Marshal"
	_carrier = "porte"
	kind = &"marshal"
	folder = "res://personnages/marshal/"
	metre = 463.8 * K
	centre = Vector2(500, 980) * K
	gain = 1.35
	for bone: String in SITES:
		bones[bone] = [SITES[bone][0], SITES[bone][1] * K, SITES[bone][2] * K]
	toes = {"pointe_g": Vector2(366, 976) * K, "pointe_d": Vector2(600, 982) * K}
	var arm := ["porte", "fusil", "canon"]
	grips = {
		"Repos": [&"revolver", &"marshal", false, arm, Vector2(955, 640) * K, ["gun"], 0.0, 0.0, 0.0, Vector2.ZERO],
		"Visee": [&"revolver", &"marshal", true, arm, Vector2(955, 640) * K, ["gun"], 118.4, .66, .06, Vector2(-44, -24)],
	}
	order = PARTS
	grids = {"cape": Vector2i(8, 5)}
	for side: String in ["l", "r"]:
		for piece: String in ["thigh_", "shin_", "foot_", "up_"]:
			groups[piece + side] = "jambe_" + side


func _finish(motion: ProceduralMotion, pieces: Node) -> void:
	super(motion, pieces)
	motion.near = .95
	# Ses deux bras partent de l'épaule et suivent l'arme ; la main gauche glisse sur le fût.
	motion.support = [_bones.bras_g, _bones.avant_bras_g, _bones.main_g, _bones.bras_d, _bones.avant_bras_d, _bones.main_d] as Array[Bone2D]
	motion.support_at = PackedVector2Array([Vector2.ZERO, (Vector2(688, 548) - Vector2(365, 445)) * K])
	motion.support_slide = PackedVector2Array([Vector2.ZERO, Vector2(-.88, -.476) * 170.0 * K])
	motion.carried = _bones.fusil
	_turn(motion, pieces)


## Le corps tourné, voir Squared : vues de art/marshal_tourne.py, bras et arme sans os.
func _turn(motion: ProceduralMotion, pieces: Node) -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder + "tourne.json"))
	var sheet := CanvasTexture.new()
	sheet.diffuse_texture = load(folder + "tourne.webp")
	sheet.normal_texture = load(folder + "tourne_n.webp")
	var turned := Squared.new()
	turned.name = "Tourne"
	_add(motion, turned)
	motion.turned = turned
	turned.sheet = sheet
	turned.step = data.step
	turned.unit = K
	turned.cape = _bones.cape
	for name_: String in ["torso", "head", "thigh_l", "thigh_r", "shin_l", "shin_r", "foot_l", "foot_r"]:
		var made: Dictionary = data.views[name_]
		var sprite := pieces.find_child(name_) as Sprite2D
		var at := PackedVector2Array()
		for spot: Array in made.at:
			at.append(Vector2(spot[0], spot[1]))
		turned.skins.append(sprite)
		turned.skin_at.append(at)
		turned.skin_size.append(Vector2(made.size[0], made.size[1]))
		turned.skin_offset.append((Vector2(made.corner[0], made.corner[1]) - sprite.position) / 2.0)
	for name_: String in ["arm_l", "fore_l", "arm_r", "fore_r", "gun", "hand_r"]:
		var from := pieces.get_node(name_) as Sprite2D
		turned.hidden.append(from)
		_copy(turned, pieces, name_, from.texture, from.region_rect, from.position, from.material)
		if name_ == "fore_l":
			_copy(turned, pieces, "across", from.texture, from.region_rect, from.position, from.material)
	for name_: String in ["pad_l", "pad_r"]:
		var made: Dictionary = data.views[name_]
		_copy(turned, pieces, name_, sheet, Rect2(made.at[0][0], made.at[0][1], made.size[0], made.size[1]), Vector2(made.corner[0], made.corner[1]), (pieces.get_node(^"torso") as Sprite2D).material)


func _copy(turned: Squared, pieces: Node, name_: String, sheet: Texture2D, region: Rect2, corner: Vector2, paint: Material) -> void:
	var sprite := Sprite2D.new()
	sprite.name = name_ + "_t"
	sprite.texture = sheet
	sprite.centered = false
	sprite.region_enabled = true
	sprite.region_rect = region
	sprite.material = paint
	sprite.visible = false
	sprite.set_meta(&"corner", corner)
	_add(pieces, sprite)
	turned.loose.append(sprite)


func _hold(_piece: String, at: Vector2) -> Dictionary:
	at /= K
	var right := smoothstep(380.0, 640.0, at.x)
	var held := {}
	for side: Array in [["g", 1.0 - right], ["d", right]]:
		var down := _along(at.y, [["cape", 510.0], ["cape_%s1" % side[0], 660.0], ["cape_%s2" % side[0], 810.0]])
		for bone: String in down:
			held[bone] = held.get(bone, 0.0) + down[bone] * side[1]
	return held
