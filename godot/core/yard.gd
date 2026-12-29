class_name Yard
extends RefCounted
## Géométrie de la gare, à l'échelle du décor peint.
##
## Sert à dessiner, à lire le doigt et, avec World.fitted, aux tirs. Une balle
## avance tout droit à l'écran et porte sa ligne au sol, qui va régulièrement du
## tireur à la profondeur visée. Elle touche un ennemi si, à la même profondeur,
## son centre est sur la partie pleine du corps. Contre Vesper, et contre une caisse
## placée entre le tireur et son but, le dessin seul compte : voir FLESH et CRATE. `v` désigne la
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
## Taille réelle, chapeau, casque ou cornes compris, en mètres.
const TALL := {
	&"hero": 1.8, &"bandit": 1.8, &"masked": 1.8, &"robot": 2.2, &"cover": 1.2, &"sniper": 1.85, &"enforcer": 2.15, &"charger": 1.7,
	&"drone": .75, &"explosive": 1.0, &"rider": 2.5, &"marshal": 2.1, &"boss": 2.4,
	&"gatling": 2.4, &"cavalier": 2.9, &"vane": 1.9, &"veuve": 2.4, &"sloane": 2.5, &"baron": 3.0,
}
## Hauteur de vol, sous le corps, en mètres.
const LIFT := {&"cavalier": .2, &"drone": 1.4, &"explosive": .9}
## Hauteur dessinée dans la case de la planche, en part de sa largeur.
const DRAWN := {
	&"hero": .884, &"bandit": .941, &"masked": .941, &"robot": .944, &"cover": .883, &"sniper": .952, &"enforcer": .943, &"charger": .920,
	&"drone": .521, &"explosive": .747, &"rider": .962, &"marshal": .952, &"boss": .977,
	&"gatling": .95, &"cavalier": .902, &"vane": .952, &"veuve": .952, &"sloane": .97, &"baron": .97,
}
## Bout du canon depuis les pieds, en part de la largeur de la case.
const TIPS := {
	&"hero": Vector2(.204, -.922), &"dual": Vector2(.198, -.877), &"left": Vector2(-.127, -.877),
	&"shotgun": Vector2(.275, -.811), &"carbine": Vector2(.307, -.852),
	&"bandit": Vector2(-.195, -.785), &"masked": Vector2(-.195, -.785), &"robot": Vector2(-.313, -.774), &"sniper": Vector2(.447, -.417),
	&"enforcer": Vector2(-.165, -.749), &"drone": Vector2(0, -.06), &"rider": Vector2(0, -.76), &"marshal": Vector2(.46, -.298),
	&"boss": Vector2(.002, -.621), &"port": Vector2(-.336, -.843), &"starboard": Vector2(.344, -.852),
	# Phase 3 du Baron : ses canons sont arrachés, il tire des poings.
	&"port_fist": Vector2(-.385, -.341), &"starboard_fist": Vector2(.365, -.341),
	&"charger": Vector2(0, -.4), &"explosive": Vector2(0, -.4), &"gatling": Vector2(0, -.653),
	&"cavalier": Vector2(-.067, -.54), &"vane": Vector2(.46, -.298), &"veuve": Vector2(.447, -.417), &"sloane": Vector2(-.17, -.45), &"baron": Vector2(.3, -.6),
}
## Bras qui pivote à l'épaule : place de l'épaule, puis longueur jusqu'au bout du canon,
## en part de la case. Le canon, l'épaule et le but sont alignés.
const SWING := {&"bandit": [Vector2(-.150, -.690), .31], &"masked": [Vector2(-.150, -.690), .31], &"sniper": [Vector2(0, -.697), .358],
	&"marshal": [Vector2(-.110, -.650), .44], &"enforcer": [Vector2(-.290, -.605), .30],
	&"robot": [Vector2(-.272, -.555), .287], &"vane": [Vector2(-.110, -.650), .44], &"veuve": [Vector2(0, -.697), .358]}
## Demi-largeur pleine, en mètres, un peu plus étroite que le dessin : robot bras
## compris, bandit sans cape, Vesper sans écharpe ni revolver, à son avantage.
const SOLID := {
	&"hero": .38, &"bandit": .55, &"masked": .55, &"robot": .95, &"cover": .53, &"sniper": .5, &"enforcer": .8, &"charger": .65,
	&"drone": .55, &"explosive": .42, &"rider": .5, &"marshal": .85, &"boss": .9,
	&"gatling": 1.0, &"cavalier": 1.0, &"vane": .48, &"veuve": .5, &"sloane": .5, &"baron": .8,
}
## Hauteur visée sur chaque ennemi, en mètres. CHEST pour les autres.
const AIMED := {&"enforcer": 1.2, &"charger": .9, &"drone": 1.75, &"explosive": 1.35, &"rider": 1.5, &"marshal": 1.2, &"boss": 1.3, &"gatling": 1.75, &"barrel": .5, &"cavalier": 1.5}
## Corps plein de Vesper dans sa case, pieds à l'origine, en part de la largeur :
## tête, buste et bras, manteau, jambes. Ni écharpe, ni bord du chapeau, ni revolver.
const FLESH: Array[Rect2] = [
	Rect2(-.025, -.855, .10, .15), Rect2(-.11, -.713, .25, .25), Rect2(-.18, -.60, .08, .22), Rect2(.13, -.69, .08, .14),
	Rect2(-.15, -.47, .31, .13), Rect2(-.16, -.34, .33, .06), Rect2(-.19, -.28, .39, .05), Rect2(-.14, -.23, .10, .22), Rect2(.07, -.23, .11, .22),
]
## Bois plein de la caisse dans sa case, pieds à l'origine : couvercle, puis flancs.
const CRATE: Array[Rect2] = [Rect2(-.37, -.86, .74, .08), Rect2(-.385, -.78, .77, .76)]
## L'axe du jeu glisse de 5 unités entre l'horizon et l'avant : 7 cm vers la gauche.
const DRIFT := 5.0 / (METRE * (FRONT - HORIZON))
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


static func muzzle(feet: Vector2, type: StringName, barrel := &"") -> Vector2:
	return feet - Vector2(0, height(feet.y, lift(type))) + TIPS.get(barrel, TIPS[type]) * width(feet.y, type)


## Prototype : Vesper tire derrière lui, au revolver, bras tendu en arrière du côté droit.
## `goal` est relatif à ses pieds, `size` la largeur de sa case.
static func rear(goal: Vector2, size: float) -> bool:
	return goal.is_finite() and goal.y > -.3 * size


static func rear_tip(goal: Vector2, size: float) -> Vector2:
	var pivot := Vector2(.12, -.64) * size
	var way := goal - pivot
	var angle := clampf(wrapf(atan2(way.x, -way.y), 0.0, TAU), 1.8, 3.2)
	return pivot + Vector2(sin(angle), -cos(angle)) * .38 * size


## Bout du canon quand l'arme vise `goal`, à l'écran.
static func aimed_muzzle(feet: Vector2, type: StringName, goal: Vector2, barrel := &"") -> Vector2:
	if barrel or not SWING.has(type) or not goal.is_finite():
		return muzzle(feet, type, barrel)
	var arm: Array = SWING[type]
	var size := width(feet.y, type)
	var pivot := feet + (arm[0] as Vector2) * size
	return pivot + (goal - pivot).normalized() * float(arm[1]) * size


static func chest_of(type: StringName) -> float:
	return AIMED.get(type, CHEST)


static func lift(type: StringName) -> float:
	return LIFT.get(type, 0.0)


## Milieu du corps, en mètres au-dessus du sol.
static func middle(type: StringName) -> float:
	return lift(type) + TALL[type] * .5


static func chest(feet: Vector2) -> Vector2:
	return feet - Vector2(0, height(feet.y, CHEST))


## Premier contact, en fraction du pas. `start` et `end` donnent l'abscisse à
## l'écran et la ligne au sol de la balle.
static func impact_time(start: Vec, end: Vec, feet: Vec, type: StringName) -> float:
	var wide := height(feet.y, SOLID[type])
	var stretch := wide / THICK
	return Ballistics.impact_time(Vec.new(start.x, away(start.y) * stretch), Vec.new(end.x, away(end.y) * stretch), wide,
		Vec.new(feet.x, away(feet.y) * stretch))


## Rayon dessiné d'une balle dont la ligne au sol est `v`.
static func drawn_radius(radius: float, v: float) -> float:
	return radius * maxf(.45, depth(v))


## Première entrée de la balle dessinée dans `parts`, à l'échelle `size`, en fraction
## du pas. `start` et `end` sont relatifs aux pieds, à l'écran.
static func drawn_time(start: Vector2, end: Vector2, size: float, radius: float, parts: Array[Rect2]) -> float:
	var best := INF
	for part in parts:
		var box := Rect2(part.position * size, part.size * size).grow(radius)
		var enter := 0.0
		var leave := 1.0
		for axis in 2:
			var way := end[axis] - start[axis]
			var low: float = box.position[axis] - start[axis]
			var high: float = box.end[axis] - start[axis]
			if absf(way) < 1e-9:
				if low > 0.0 or high < 0.0:
					leave = -1.0
				continue
			enter = maxf(enter, minf(low / way, high / way))
			leave = minf(leave, maxf(low / way, high / way))
		if enter <= leave:
			best = minf(best, enter)
	return best


## Le doigt vise la silhouette, avec une marge constante pour les plus petites.
static func foe_at(point: Vec, foes: Array[Body.Foe]) -> Body.Foe:
	var best: Body.Foe = null
	var nearest := INF
	for foe in foes:
		if foe.hp <= 0.0 or foe.pos.y < 0.0 or foe.pos.y > 700.0:
			continue
		var feet := project(foe.pos)
		var tall := height(feet.y, TALL[foe.type])
		var gap := Vec.span(feet.x - point.x, feet.y - height(feet.y, middle(foe.type)) - point.y)
		if gap <= 22.0 + tall * .4 and gap < nearest:
			best = foe
			nearest = gap
	return best
