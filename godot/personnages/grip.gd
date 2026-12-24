class_name Grip
extends Node
## Un bras et son arme. Le bout du canon va exactement où les balles partent ;
## le poignet, puis le coude s'en déduisent.

@export var weapon := &"revolver"
@export var tip := &"hero"          # entrée de Yard.TIPS
@export var aimed := true           # bras de visée ; faux : bras au repos
@export var kick := Vector2(-8, -42)
@export var climb := .3             # l'arme se relève au recul, en radians
@export var sway := 1.0             # part de la visée suivie par l'arme
@export var tilt := 0.0             # inclinaison de l'arme sur le dessin
@export var upper: Bone2D
@export var fore: Bone2D
@export var hand: Bone2D
@export var barrel: Marker2D
@export var pieces: Array[CanvasItem]

var _angle := 0.0


func show(on: bool) -> void:
	for piece in pieces:
		piece.visible = on


## `chest` : épaule dans le squelette. `muzzle` : bout du canon. `aim` : de 0, pose animée, à 1.
func hold(chest: Transform2D, muzzle: Vector2, wanted: float, blend: float, recoil: float, aim: float) -> void:
	_angle = lerp_angle(_angle, wanted, blend)
	# Les animations ne tournent que les os : leur place revient d'abord au repos.
	for bone: Bone2D in [upper, fore, hand]:
		bone.position = bone.rest.origin
	if aim <= 0.0:
		return
	var drawn := chest * upper.transform * fore.transform * hand.transform
	var turned := (_angle - tilt) * sway + climb * recoil
	var held := muzzle - (barrel.position + kick * recoil).rotated(turned)
	var wrist := drawn.origin.lerp(held, aim)
	var out := fore.rest.origin
	var up := hand.rest.origin
	# L'épaule accompagne l'arme : le bras tourne moins et sa coupe reste cachée.
	var shoulder := chest * upper.position
	shoulder += (wrist - (shoulder + out + up)).limit_length(70.0) * .7 * aim
	var way := wrist - shoulder
	var one := out.length()
	var two := up.length()
	var far := clampf(way.length(), absf(one - two) + 1.0, one + two - 1.0)
	var bend := acos(clampf((one * one + far * far - two * two) / (2.0 * one * far), -1.0, 1.0))
	var elbow := shoulder + Vector2.from_angle(way.angle() - signf(out.cross(up)) * bend) * one
	var to_upper := Transform2D((elbow - shoulder).angle() - out.angle(), shoulder)
	var to_fore := Transform2D((wrist - elbow).angle() - up.angle(), elbow)
	upper.transform = chest.affine_inverse() * to_upper
	fore.transform = to_upper.affine_inverse() * to_fore
	hand.transform = to_fore.affine_inverse() * Transform2D(lerp_angle(drawn.get_rotation(), turned, aim), wrist)
