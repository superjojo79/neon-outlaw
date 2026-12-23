class_name Yard
extends RefCounted
## Projection d'affichage de la gare, à l'échelle du décor peint.
##
## La simulation garde Perspective : tirs et contacts s'y calculent à l'écran
## d'origine. Yard ne sert qu'à dessiner et à lire le doigt. `v` désigne la
## ligne des pieds, en unités de scène. Un mètre au sol vaut METRE * (v - HORIZON).

const HORIZON := 262.0
const METRE := .171
const BACK := 328.0      # pieds d'un ennemi qui apparaît
const FRONT := 670.0     # pieds au bord avant de la zone de jeu
const TALL := {&"hero": 1.8, &"bandit": 1.8, &"robot": 2.2, &"cover": 1.2}
## Hauteur dessinée dans la case de la planche, en part de sa largeur.
const DRAWN := {&"hero": .884, &"bandit": .941, &"robot": .944, &"cover": .883}
## Bout du canon depuis les pieds, en part de la largeur de la case.
const TIPS := {&"hero": Vector2(.204, -.922), &"bandit": Vector2(-.188, -.88), &"robot": Vector2(-.25, -.83)}
const CHEST := .95       # hauteur des balles, en mètres


static func _axis(v: float) -> float:
	return 205.0 - 5.0 * (v - HORIZON) / (FRONT - HORIZON)


static func _half(v: float) -> float:
	return 200.0 * (v - HORIZON) / (FRONT - HORIZON)


## Ligne des pieds pour une profondeur de la simulation.
static func line(y: float) -> float:
	var d := maxf(0.0, y / 700.0)
	return BACK + (FRONT - BACK) * d * (.69 + .31 * d)


static func project(p: Vec) -> Vec:
	var v := line(p.y)
	return Vec.new(_axis(v) + (p.x - 200.0) * _half(v) / 200.0, v)


static func inverse(p: Vec) -> Vec:
	var v := maxf(BACK, p.y)
	return Vec.new(200.0 + (p.x - _axis(v)) * 200.0 / _half(v),
		700.0 * (sqrt(.69 * .69 + 1.24 * (v - BACK) / (FRONT - BACK)) - .69) / .62)


static func constrain(point: Vec, radius: float) -> Vec:
	var p := inverse(point)
	return project(Vec.new(clampf(p.x, radius, 400.0 - radius), clampf(p.y, radius, 700.0 - radius)))


## Point de l'écran de simulation, reporté au sol. Au-delà du fond, la ligne
## tend vers l'horizon sans l'atteindre.
static func from_sim(point: Vec, road: Perspective) -> Vector2:
	var far := road.project(Vec.new(200.0, 0.0)).y
	var v := BACK + (FRONT - BACK) * (point.y - far) / (Perspective.NEAR - far)
	if v < BACK:
		v = HORIZON + (BACK - HORIZON) * exp((v - BACK) / (BACK - HORIZON))
	return Vector2(_axis(v) + (road.inverse(point).x - 200.0) * _half(v) / 200.0, v)


## Exagération de lisibilité : 1,4 au fond, 1 à partir de la ligne 462.
static func boost(v: float) -> float:
	return 1.0 + .4 * clampf((462.0 - v) / (462.0 - BACK), 0.0, 1.0)


## Hauteur à l'écran d'un objet de `metres` posé sur la ligne v.
static func height(v: float, metres: float) -> float:
	return metres * METRE * (v - HORIZON) * boost(v)


## Largeur de la case à dessiner pour que la silhouette ait sa taille réelle.
static func width(v: float, type: StringName) -> float:
	return height(v, TALL[type]) / DRAWN[type]


## Taille relative des effets, 1 au premier plan.
static func depth(v: float) -> float:
	return height(v, 1.0) / height(FRONT, 1.0)


static func muzzle(feet: Vector2, type: StringName) -> Vector2:
	return feet + TIPS[type] * width(feet.y, type)


static func chest(feet: Vector2) -> Vector2:
	return feet - Vector2(0, height(feet.y, CHEST))


## Le doigt vise la silhouette, avec une marge constante pour les plus petites.
static func foe_at(point: Vec, foes: Array[Body.Foe]) -> Body.Foe:
	var best: Body.Foe = null
	var nearest := INF
	for foe in foes:
		if foe.hp <= 0.0 or foe.pos.y < 0.0 or foe.pos.y > 700.0:
			continue
		var feet := project(foe.pos)
		var tall := height(feet.y, TALL[foe.type])
		var gap := Vec.span(feet.x - point.x, feet.y - tall * .5 - point.y)
		if gap <= 22.0 + tall * .4 and gap < nearest:
			best = foe
			nearest = gap
	return best
