class_name Footing
extends RefCounted
## Emprises au sol, en mètres : `x` en travers, `y` vers l'avant de la scène. Un
## couvert occupe un rectangle dont la face avant est sa ligne des pieds. Un corps
## en marche est un rectangle aussi : on élargit les couverts d'autant et on déplace
## un point, balayé, qui glisse le long de ce qu'il touche.

const X := Yard.ACROSS / 400.0      # mètres par unité de simulation, en travers
const Y := Yard.RUN / 700.0         # et en profondeur
const GAP := .002
## Demi-largeur et demi-profondeur des pieds. Manteau compris pour Vesper.
const HERO := Vector2(.38, .20)
## Caisse peinte, dont le dessin ne montre que la face : gauche, droite, profondeur.
const CRATE := Vector3(-.523, .523, 1.05)


static func metres(p: Vec) -> Vector2:
	return Vector2(p.x * X, p.y * Y)


static func half(type: StringName) -> Vector2:
	return HERO if type == &"hero" else Vector2(Yard.SOLID[type] * .5, .2)


## Couverts debout, élargis des pieds du marcheur.
static func walls(cover: Array[Body], feet: Vector2) -> Array[Rect2]:
	var list: Array[Rect2] = []
	for c in cover:
		if c.hp > 0.0:
			var base := c.base if c.base else CRATE
			var at := metres(c.pos)
			list.append(Rect2(at.x + base.x - feet.x, at.y - base.z - feet.y, base.y - base.x + 2.0 * feet.x, base.z + 2.0 * feet.y))
	return list


static func _inside(p: Vector2, wall: Rect2) -> bool:
	return p.x > wall.position.x and p.x < wall.end.x and p.y > wall.position.y and p.y < wall.end.y


static func blocked(p: Vector2, list: Array[Rect2]) -> bool:
	return list.any(func(w: Rect2) -> bool: return _inside(p, w))


## Va de `from` vers `to`, en mètres, sans entrer dans un couvert.
static func slide(from: Vector2, to: Vector2, list: Array[Rect2]) -> Vector2:
	var at := from
	var way := to - from
	for turn in 4:
		if way.length_squared() < 1e-12:
			break
		var first := 1.0
		var axis := -1
		for wall in list:
			var enter := -INF
			var leave := INF
			var side := -1
			for a in 2:
				var low := wall.position[a] - at[a]
				var high := wall.end[a] - at[a]
				if absf(way[a]) < 1e-9:
					if low >= 0.0 or high <= 0.0:
						enter = INF
					continue
				var one := minf(low / way[a], high / way[a])
				if one > enter:
					enter = one
					side = a
				leave = minf(leave, maxf(low / way[a], high / way[a]))
			if side >= 0 and enter < leave and enter > -1e-6 and enter < first:
				first = maxf(0.0, enter)
				axis = side
		if axis < 0:
			return at + way
		var before := signf(way[axis]) * GAP
		at += way * first
		at[axis] -= before
		way *= 1.0 - first
		way[axis] = 0.0
	return at


## Sortie la plus proche si `p` est dans un couvert, sans quitter `zone`.
static func release(p: Vector2, list: Array[Rect2], zone: Rect2) -> Vector2:
	if not blocked(p, list):
		return p
	var xs := [p.x]
	var ys := [p.y]
	for wall in list:
		xs.append_array([wall.position.x - GAP, wall.end.x + GAP])
		ys.append_array([wall.position.y - GAP, wall.end.y + GAP])
	var best := p
	var near := INF
	for x: float in xs:
		for y: float in ys:
			var q := Vector2(x, y)
			if p.distance_to(q) < near and q.clamp(zone.position, zone.end) == q and not blocked(q, list):
				near = p.distance_to(q)
				best = q
	return best
