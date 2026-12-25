class_name Squared
extends Turned
## Le marshal, vu de face : buste, tête, jambes, bottes et cape tournent vers le but, la crosse
## reste à l'épaule et les deux bras rejoignent l'arme. Vues peintes : art/marshal_tourne.py.
## Places en millièmes de sa case, comme dans marshal_scene.gd ; `unit` les met à l'échelle.

const WIDE := deg_to_rad(48.0)         # corps tourné à fond
const HALF := 238.0                    # demi-largeur des épaules
const ASIDE := .30                     # au-delà, un côté passe devant l'autre
const FLIP := .14                      # l'arme roule sur son axe, en secondes
const CARRY := .35                     # corps tourné quand il porte l'arme en marchant
## Arme portée, comme sur le dessin : crosse, bout du canon.
const STOCK := Vector2(322, 348)
const END := Vector2(955, 640)
## De l'arrière vers l'avant, selon le côté visé ; torso et head restent entre eux.
const LAYERS := {
	-1: ["arm_l", "fore_l", "pad_l", "torso", "head", "gun", "arm_r", "across", "hand_r", "pad_r"],
	0: ["torso", "head", "arm_l", "fore_l", "gun", "arm_r", "across", "hand_r", "pad_r", "pad_l"],
	1: ["arm_r", "fore_r", "pad_r", "torso", "head", "arm_l", "fore_l", "gun", "hand_r", "pad_l"],
}

@export var sheet: Texture2D
@export var unit := 1.252
@export var loose: Array[Sprite2D]           # pièces sans os : bras, arme, épaulières
## Pièces portées par leurs os, dont seule l'image change.
@export var skins: Array[Sprite2D]
@export var skin_at: Array[PackedVector2Array]
@export var skin_size: PackedVector2Array
@export var skin_offset: PackedVector2Array
@export var cape: Bone2D

var way := 0.0                               # de -1, à gauche de l'image, à 1
var roll := 1.0
var _roll_to := 1.0
var _layer := 9
var parts := {}                              # les mêmes, par nom
var _plain := []                             # images de face


func show(value: bool) -> void:
	if value == on:
		return
	on = value
	muzzle = END * unit
	if not _plain:
		for item in loose:
			parts[item.name.trim_suffix("_t")] = item
		for skin in skins:
			_plain.append([skin.texture, skin.region_rect])
	for i in skins.size():
		skins[i].texture = sheet if on else _plain[i][0]
		skins[i].offset = skin_offset[i] if on else Vector2.ZERO
		if not on:
			skins[i].region_rect = _plain[i][1]
	for part: Sprite2D in parts.values():
		part.visible = on
	# L'arme et les bras de face suivent Grip ; les bras n'ont personne pour les remontrer.
	for item in hidden:
		item.visible = not on
	if not on:
		cape.transform = cape.rest
		_order(1)
	else:
		way = CARRY
	_layer = 9


func settle(elapsed: float) -> bool:
	way = move_toward(way, 0.0, elapsed * 9.0)
	yaw = way * WIDE
	return way == 0.0


## `cap` : depuis le bas de l'image. `aim` : de 0, arme portée, à 1.
func follow(cap: float, aim: float, elapsed: float, snap: bool) -> void:
	way = lerpf(way, lerpf(CARRY, clampf(sin(cap) / .72, -1.0, 1.0), aim), 1.0 if snap else 1.0 - exp(-elapsed / EASE))
	yaw = way * WIDE


## Rend la place de l'arme. `from` : crosse, `long` : de la crosse au bout du canon.
func level(chest: Transform2D, from: Vector2, cap: float, long: float, recoil: float, aim: float) -> Transform2D:
	var cs := cos(yaw)
	var sn := sin(yaw)
	var state := 1 if way > ASIDE else -1 if way < -ASIDE else 0
	if state != _layer:
		_layer = state
		_order(state)
	for i in skins.size():
		var view := clampi(roundi((way + 1.0) / step), 0, skin_at[i].size() - 1)
		skins[i].region_rect = Rect2(skin_at[i][view], skin_size[i])
	cape.transform = Transform2D(0.0, Vector2(1.0 - .26 * absf(way), 1.0), 0.0, cape.rest.origin - Vector2(38.0 * sn * unit, 0.0))
	# L'arme : portée, elle suit le buste ; en joue, elle est sur la ligne de tir.
	var drawn := chest * (END * unit) - chest * (STOCK * unit)
	var turn := lerpf(atan2(drawn.x, drawn.y), cap, aim)
	# Presque de face, le poing droit reste du côté de son bras.
	if turn < -.25 or turn > -.12:
		_roll_to = -1.0 if turn < -.25 else 1.0
	roll = move_toward(roll, _roll_to, get_process_delta_time() * 2.0 / FLIP)
	var wide := signf(roll + .001) * maxf(.3, absf(roll))
	var d := Vector2(sin(turn), cos(turn))
	var size := lerpf(drawn.length(), long, aim)
	var stock := (chest * (STOCK * unit)).lerp(from, aim) - d * 34.0 * recoil
	var tip := stock + d * size
	var gun := limb(STOCK * unit, muzzle, stock, tip, absf(wide), wide < 0.0)
	_put("gun", gun)
	# Le poing droit est peint avec l'arme ; la main gauche tient le fût.
	var hilt := gun * (Vector2(365, 445) * unit)
	var hold := stock + d * size * (lerpf(.50, .60, clampf(way / .6, 0.0, 1.0)) if way > 0.0 else lerpf(.50, .46, -way)) + Vector2(0, 16) * unit
	var along := d.rotated(-.2) * 38.0 * unit
	_put("hand_r", limb(Vector2(650, 528) * unit, Vector2(722, 566) * unit, hold - along, hold + along, 1.0, wide < 0.0))
	var at := {}
	for s: int in [-1, 1]:
		at[s] = Vector2(505.0 + s * HALF * cs + 60.0 * sn, 250.0 - s * way * 10.0)
		if s * way > 0.0:
			# L'épaule du côté visé reste collée au buste, qui se resserre tout de suite.
			at[s].x = 505.0 + s * (HALF - 36.0 * minf(1.0, 2.2 * absf(way)))
		var big := 1.0 - s * way * .07
		var pad := Transform2D(0.0, Vector2(big, big), 0.0, (at[s] - Vector2(505.0 + s * HALF, 250.0) * big) * unit)
		_put("pad_l" if s < 0 else "pad_r", chest * pad)
	var elbow: Vector2 = chest * ((at[-1] + Vector2(lerpf(-50.0, -62.0, maxf(way, 0.0)), 150.0 + 20.0 * minf(way, 0.0))) * unit)
	_bone("arm_l", Vector2(265, 245), Vector2(200, 395), chest * (at[-1] * unit), elbow, 1.0, false)
	_bone("fore_l", Vector2(200, 395), Vector2(365, 445), elbow, hilt, 1.0, false)
	parts.fore_r.visible = state > 0
	parts.across.visible = state <= 0
	if state > 0:
		elbow = chest * ((at[1] + Vector2(40, 150)) * unit)
		_bone("arm_r", Vector2(740, 262), Vector2(762, 385), chest * ((at[1] + Vector2(0, 12)) * unit), elbow, 1.0, false)
		_bone("fore_r", Vector2(762, 385), Vector2(688, 548), elbow, hold + Vector2(10, -6) * unit, 1.0, false)
	else:
		# Bras ramené devant le ventre : l'avant-bras de l'autre côté, retourné.
		elbow = chest * (Vector2(668, 478).lerp(Vector2(520, 500), -way if way < 0.0 else 0.0) * unit)
		elbow = hold + (elbow - hold).normalized() * clampf(elbow.distance_to(hold), 150.0 * unit, 230.0 * unit)
		_bone("arm_r", Vector2(740, 262), Vector2(762, 385), chest * ((at[1] + Vector2(-10, 45)) * unit), elbow, 1.05, false)
		_bone("across", Vector2(200, 395), Vector2(365, 445), elbow, hold + Vector2(18, 2) * unit, 1.0, true)
	return gun


func _bone(part: String, a: Vector2, b: Vector2, to_a: Vector2, to_b: Vector2, wide: float, flip: bool) -> void:
	_put(part, limb(a * unit, b * unit, to_a, to_b, wide, flip))


func _put(part: String, made: Transform2D) -> void:
	var sprite: Sprite2D = parts[part]
	sprite.transform = made * Transform2D(0.0, Vector2(2, 2), 0.0, sprite.get_meta(&"corner"))


func _order(state: int) -> void:
	var shelf := skins[0].get_parent()
	for part: String in LAYERS[state]:
		var item: Node = skins[0] if part == "torso" else skins[1] if part == "head" else parts[part]
		shelf.move_child(item, -1)
