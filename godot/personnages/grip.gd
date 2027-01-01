class_name Grip
extends Node
## Un bras et son arme. Le bout du canon va exactement où les balles partent ;
## le poignet, puis le coude s'en déduisent.

@export var weapon := &"revolver"
@export var tip := &"hero"          # entrée de Yard.TIPS
@export var aimed := true           # bras de visée ; faux : bras au repos
@export var kick := Vector2(-8, -42)
@export var climb := .3             # l'arme se relève au recul, en radians
@export var axis := 0.0             # cap du canon sur le dessin, depuis la verticale
## Bras tendu : l'avant-bras et l'arme sont d'un seul tenant et pivotent à l'épaule,
## raccourcis de `short` parce qu'ils viennent vers l'œil. 0 : poignet articulé.
@export var short := 0.0
@export var upper: Bone2D
@export var fore: Bone2D
@export var hand: Bone2D
@export var barrel: Marker2D
@export var pieces: Array[CanvasItem]

const SQUASH := .6
const LEAN := 70.0
## Bras tendu, de l'épaule au poignet, à l'échelle du dessin : il ne s'allonge pas plus.
const ARM := 390.0


func show(on: bool) -> void:
	for piece in pieces:
		piece.visible = on


## Arme épaulée, voir Stance : longueur vue de l'arme ; 0 si elle ne l'est pas.
var braced := 0.0
## Angle de chaque os : celui que l'animation a donné, et celui que la visée a écrit par-dessus.
var _played := {}
var _written := {}
## Roulis d'un bras tendu : 1 comme sur le dessin, -1 retourné autour du canon.
var roll := 1.0


## Une animation arrêtée ne réécrit plus l'os : l'angle de visée ne doit pas passer pour le sien.
func hold(chest: Transform2D, muzzle: Vector2, wanted: float, recoil: float, aim: float, shoulder_span := 1.0) -> void:
	for bone: Bone2D in [upper, fore, hand]:
		if not _written.has(bone) or not is_equal_approx(bone.rotation, _written[bone]):
			_played[bone] = bone.rotation
		bone.transform = Transform2D(_played[bone], bone.rest.origin)
	if shoulder_span < 1.0 and aim > 0.0:
		# La manche suit le buste tant qu'il reste assez de longueur pour garder le canon sur son axe.
		var way: Vector2 = _place(chest, muzzle, wanted, recoil, aim)[1]
		var reserve := maxf(0.0, ARM - way.length()) * .8 / maxf(.01, chest.x.length())
		upper.position.x = move_toward(upper.position.x, upper.position.x * shoulder_span, reserve)
	if aim > 0.0:
		_aim_at(chest, muzzle, wanted, recoil, aim)
	for bone: Bone2D in [upper, fore, hand]:
		_written[bone] = bone.rotation


## `chest` : épaule dans le squelette. `muzzle` : bout du canon. `wanted` : cap de la
## balle, depuis la verticale. `aim` : de 0, pose animée, à 1.
func _aim_at(chest: Transform2D, muzzle: Vector2, wanted: float, recoil: float, aim: float) -> void:
	if short > 0.0:
		_point(chest, muzzle, wanted - axis + climb * recoil, recoil, aim)
		return
	# Trop loin pour le bras, l'arme garde sa place et cède un peu de son angle.
	if braced == 0.0 and _place(chest, muzzle, wanted, recoil, aim)[1].length() > ARM:
		var good := 0.0
		var bad := wanted
		for i in 9:
			var middle := (good + bad) / 2.0
			if _place(chest, muzzle, middle, recoil, aim)[1].length() > ARM:
				bad = middle
			else:
				good = middle
		wanted = good
	var placed := _place(chest, muzzle, wanted, recoil, aim)
	var shoulder: Vector2 = placed[0]
	var way: Vector2 = placed[1]
	var squash: Transform2D = placed[2]
	var wrist := shoulder + way
	var turned := wanted - axis + climb * recoil
	var drawn := chest * upper.transform * fore.transform * hand.transform
	var to_fore := bend(chest, shoulder, wrist, upper, fore, hand)
	hand.transform = to_fore.affine_inverse() * Transform2D(lerp_angle(drawn.get_rotation(), turned, aim), wrist) * squash


## Plie un bras de l'épaule au poignet, du côté où il est dessiné. Rend la place de l'avant-bras.
static func bend(chest: Transform2D, shoulder: Vector2, wrist: Vector2, upper_bone: Bone2D, fore_bone: Bone2D, hand_bone: Bone2D) -> Transform2D:
	var way := wrist - shoulder
	var out := fore_bone.rest.origin
	var up := hand_bone.rest.origin
	# Vu de dos, le bras dessiné fuit vers le fond, donc raccourci. Tendu sur le côté,
	# il reprend sa vraie longueur.
	var grow := maxf(1.0, way.length() / (out.length() + up.length() - 2.0))
	var one := out.length() * grow
	var two := up.length() * grow
	var gap := clampf(way.length(), absf(one - two) + 1.0, one + two - 1.0)
	var open := acos(clampf((one * one + gap * gap - two * two) / (2.0 * one * gap), -1.0, 1.0))
	var elbow := shoulder + Vector2.from_angle(way.angle() - signf(out.cross(up)) * open) * one
	var to_upper := Transform2D((elbow - shoulder).angle() - out.angle(), shoulder) * _along(out.angle() + PI / 2.0, grow)
	var to_fore := Transform2D((wrist - elbow).angle() - up.angle(), elbow) * _along(up.angle() + PI / 2.0, grow)
	upper_bone.transform = chest.affine_inverse() * to_upper
	fore_bone.transform = to_upper.affine_inverse() * to_fore
	return to_fore


## Épaule, trajet jusqu'au poignet et raccourci de l'arme pour un cap donné.
func _place(chest: Transform2D, muzzle: Vector2, wanted: float, recoil: float, aim: float) -> Array:
	var turned := wanted - axis + climb * recoil
	var shoulder := chest * upper.position
	var out := fore.rest.origin
	var up := hand.rest.origin
	var held := muzzle - (barrel.position + kick * recoil).rotated(turned)
	# Loin de l'épaule, l'arme fuit un peu vers le fond : elle raccourcit dans son axe.
	var far := (held - shoulder).length() / (out.length() + up.length())
	var squash := _along(axis, lerpf(1.0, SQUASH, smoothstep(1.0, 2.0, far)) if braced == 0.0 else braced)
	held = muzzle - (squash * (barrel.position + kick * recoil)).rotated(turned)
	var wrist := (chest * upper.transform * fore.transform * hand.transform).origin.lerp(held, aim)
	# L'épaule accompagne l'arme : le bras tourne moins et sa coupe reste cachée.
	# Bras tendu au loin, elle reste en place : c'est la manche qui s'allonge.
	shoulder += (wrist - (shoulder + out + up)).limit_length(LEAN) * .7 * aim * (1.0 - smoothstep(1.05, 1.5, far))
	return [shoulder, wrist - shoulder, squash]


func _point(chest: Transform2D, muzzle: Vector2, turned: float, recoil: float, aim: float) -> void:
	hand.rotation = 0.0
	var drawn := chest * upper.transform * fore.transform
	var size := lerpf(1.0, short, aim)
	var turn := lerp_angle(drawn.get_rotation(), turned, aim)
	var tip_pos := hand.position + barrel.position + kick * recoil
	var spin := _along(axis + PI / 2.0, lerpf(1.0, roll, aim))
	var elbow := drawn.origin.lerp(muzzle - (_along(axis, short) * _along(axis + PI / 2.0, roll) * tip_pos).rotated(turned), aim)
	var shoulder := chest * upper.position
	var out := fore.rest.origin
	var way := elbow - shoulder
	var to_upper := Transform2D(way.angle() - out.angle(), shoulder) * _along(out.angle() + PI / 2.0, maxf(.35, way.length() / out.length()))
	upper.transform = chest.affine_inverse() * to_upper
	fore.transform = to_upper.affine_inverse() * Transform2D(turn, elbow) * _along(axis, size) * spin


## Étirement de `k` suivant le cap `way`, compté depuis la verticale.
static func _along(way: float, k: float) -> Transform2D:
	var d := Vector2.from_angle(way - PI / 2.0)
	return Transform2D(Vector2(1.0 + (k - 1.0) * d.x * d.x, (k - 1.0) * d.x * d.y), Vector2((k - 1.0) * d.x * d.y, 1.0 + (k - 1.0) * d.y * d.y), Vector2.ZERO)
