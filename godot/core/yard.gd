class_name Yard
extends RefCounted
## Géométrie de la gare, à l'échelle du décor peint.
##
## Sert à dessiner, à lire le doigt et, avec World.fitted, aux tirs. Une balle
## avance tout droit à l'écran et porte sa ligne au sol, qui va régulièrement du
## tireur à la profondeur visée. Elle touche une silhouette si, à la même
## profondeur, son centre est sur la partie pleine du corps. `v` désigne la
## ligne des pieds, en unités de scène. Un mètre vaut METRE * (v - HORIZON).
## La distance à l'œil vaut SIGHT / (v - HORIZON) mètres et varie régulièrement
## avec la profondeur de la simulation : un marcheur garde sa vitesse au sol.

const HORIZON := 262.0
const METRE := .171
const SIGHT := 4270.5    # hauteur de l'œil, 5,85 m, par la focale, 730
const BACK := 375.0      # pieds d'un ennemi qui apparaît
const FRONT := 670.0     # pieds au bord avant de la zone de jeu
const RUN := SIGHT / (BACK - HORIZON) - SIGHT / (FRONT - HORIZON)   # profondeur, en mètres
const ACROSS := 400.0 / (METRE * (FRONT - HORIZON))                  # largeur, en mètres
const TALL := {&"hero": 1.8, &"bandit": 1.8, &"robot": 2.2, &"cover": 1.2}
## Hauteur dessinée dans la case de la planche, en part de sa largeur.
const DRAWN := {&"hero": .884, &"bandit": .941, &"robot": .944, &"cover": .883}
## Bout du canon depuis les pieds, en part de la largeur de la case.
const TIPS := {&"hero": Vector2(.204, -.922), &"bandit": Vector2(-.195, -.785), &"robot": Vector2(-.313, -.774)}
## Demi-largeur pleine, en mètres, un peu plus étroite que le dessin : robot bras
## compris, bandit sans cape, Vesper sans écharpe ni revolver, à son avantage.
const SOLID := {&"hero": .38, &"bandit": .55, &"robot": .95, &"cover": .53}
const THICK := .45       # demi-épaisseur au sol, en mètres
const CHEST := .95       # hauteur des balles, en mètres


static func _axis(v: float) -> float:
	return 205.0 - 5.0 * (v - HORIZON) / (FRONT - HORIZON)


static func _half(v: float) -> float:
	return 200.0 * (v - HORIZON) / (FRONT - HORIZON)


## Ligne des pieds pour une profondeur de la simulation.
static func line(y: float) -> float:
	return HORIZON + SIGHT / (away(BACK) - RUN * maxf(0.0, y / 700.0))


## Distance à l'œil, en mètres.
static func away(v: float) -> float:
	return SIGHT / (v - HORIZON)


## Chemin parcouru au sol entre deux points de la simulation, en mètres.
static func stroll(from: Vec, to: Vec) -> float:
	return Vec.span((to.x - from.x) * ACROSS / 400.0, (to.y - from.y) * RUN / 700.0)


static func project(p: Vec) -> Vec:
	var v := line(p.y)
	return Vec.new(_axis(v) + (p.x - 200.0) * _half(v) / 200.0, v)


static func inverse(p: Vec) -> Vec:
	var v := maxf(BACK, p.y)
	return Vec.new(200.0 + (p.x - _axis(v)) * 200.0 / _half(v),
		700.0 * (away(BACK) - away(v)) / RUN)


static func constrain(point: Vec, radius: float) -> Vec:
	var p := inverse(point)
	return project(Vec.new(clampf(p.x, radius, 400.0 - radius), clampf(p.y, radius, 700.0 - radius)))


## Hauteur à l'écran d'un objet de `metres` posé sur la ligne v.
static func height(v: float, metres: float) -> float:
	return metres * METRE * (v - HORIZON)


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


## Premier contact, en fraction du pas. `start` et `end` donnent l'abscisse à
## l'écran et la ligne au sol de la balle.
static func impact_time(start: Vec, end: Vec, feet: Vec, type: StringName) -> float:
	var wide := height(feet.y, SOLID[type])
	var stretch := wide / THICK
	return Ballistics.impact_time(Vec.new(start.x, away(start.y) * stretch), Vec.new(end.x, away(end.y) * stretch), wide,
		Vec.new(feet.x, away(feet.y) * stretch))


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
