class_name Stance
extends RefCounted
## Vesper se tourne vers sa cible avec une arme épaulée. La crosse reste à l'épaule,
## l'arme pivote autour d'elle et raccourcit quand il vise vers le fond ; à gauche, tout
## le buste passe en miroir. Le bout du canon bouge donc, et avec lui le départ des balles.
## Places et longueurs en part de la largeur de la case, depuis les pieds.

const TURNED := true                   # réglage du jeu ; faux : le canon fixe d'avant
## Crosse visant de côté, crosse visant au fond, longueur jusqu'au bout du canon, part de
## cette longueur vue quand l'arme pointe vers le fond. Revolver : la main, bras plié.
const BRACED := {
	&"carbine": [Vector2(.095, -.740), Vector2(.150, -.715), .240, .62],
	&"shotgun": [Vector2(.090, -.712), Vector2(.145, -.690), .210, .66],
	&"revolver": [Vector2(.255, -.715), Vector2(.165, -.785), .150, 1.0],
}
const TWIN_REACH := .19                # distance de la main au bout du canon, en part de la case
const FULL := deg_to_rad(62.0)         # cap où l'arme a toute sa longueur : celui du dessin
const AXIS := .023                     # milieu du dos
const HUB := Vector2(AXIS, -.72)       # d'où se mesure le cap
## Il ne change de côté qu'au-delà de ces caps, pour ne pas hésiter.
const LEFT := deg_to_rad(-14.0)
const RIGHT := deg_to_rad(-4.0)

static var used := TURNED
## Tout le corps tourne et les deux mains tiennent l'arme, voir Turned ; faux : le buste en miroir d'avant.
static var whole := true


static func braced(weapon: StringName) -> bool:
	return used and BRACED.has(weapon)


static func turned(weapon: StringName) -> bool:
	return whole and used and (weapon == &"carbine" or weapon == &"shotgun")


## Cap du but, `goal` compté depuis les pieds, pour une case large de `size`.
static func cap(goal: Vector2, size: float, bearing: float) -> float:
	if not goal.is_finite():
		return bearing
	var way := goal - HUB * size
	return atan2(way.x, -way.y)


static func side(turn: float, before: float) -> float:
	return -1.0 if turn < LEFT else 1.0 if turn > RIGHT else before


## De 0, vers le fond, à 1, de côté.
static func open(turn: float, flank: float) -> float:
	return smoothstep(0.0, FULL, turn * flank)


static func length(weapon: StringName, turn: float, flank: float) -> float:
	return lerpf(BRACED[weapon][3], 1.0, open(turn, flank))


static func stock(weapon: StringName, turn: float, flank: float) -> Vector2:
	var made: Array = BRACED[weapon]
	var at := (made[1] as Vector2).lerp(made[0], open(turn, flank))
	return Vector2(at.x if flank > 0.0 else 2.0 * AXIS - at.x, at.y)


static func reach(weapon: StringName) -> float:
	return BRACED[weapon][2]


## Les deux poings avancent du côté visé et se rapprochent en perspective.
static func twin_stock(turn: float, barrel: StringName) -> Vector2:
	var cap_ := clampf(turn, -FULL, FULL)
	var neutral: Vector2 = Yard.TIPS[barrel]
	var middle := .0355
	var lateral := neutral.x - middle
	var across := sin(cap_)
	return Vector2(middle + lateral * cos(cap_) + .10 * across, neutral.y + TWIN_REACH - lateral * .20 * across)


## A bout portant, le bras se replie pour garder le canon devant la cible.
static func twin_reach(from: Vector2, goal: Vector2, size: float) -> float:
	var reach_ := TWIN_REACH * size
	return minf(reach_, from.distance_to(goal) * .8) if goal.is_finite() else reach_


static func twin_muzzle(feet: Vector2, barrel: StringName, goal: Vector2, bearing: float) -> Vector2:
	var size := Yard.width(feet.y, &"hero")
	var from := feet + twin_stock(cap(goal - feet, size, bearing), barrel) * size
	var direction := (goal - from).normalized() if goal.is_finite() else Vector2(sin(bearing), -cos(bearing))
	return from + direction * twin_reach(from, goal, size)


## Bout du canon à l'écran.
static func muzzle(feet: Vector2, weapon: StringName, goal: Vector2, bearing: float, before: float) -> Vector2:
	var size := Yard.width(feet.y, &"hero")
	var turn := cap(goal - feet, size, bearing)
	var flank := side(turn, before)
	var from := feet + stock(weapon, turn, flank) * size
	var way := (goal - from).normalized() if goal.is_finite() else Vector2(sin(bearing), -cos(bearing))
	return from + way * reach(weapon) * length(weapon, turn, flank) * size
