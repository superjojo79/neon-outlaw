class_name Touch
extends RefCounted
## Le doigt sur les objets à détruire : barils, transformateurs, citernes, batteries, vanne. La cible est
## ce qu'on voit sous le doigt, pas un rond au pied. Dans l'ordre : le repère (pointe ou anneau), puis le
## dessin le plus en avant, objet ou corps d'ennemi, puis la marge autour d'un ennemi, et enfin celle d'un objet.

## Sorte à pointe plutôt qu'à anneau : hauteur de la pointe, en mètres. La vue la dessine là.
const MARKED := {Water.SORT: 3.5, Baron.CELL: 2.5}
const MARK := 20.0      # rayon touchable autour du repère, en pixels
const REACH := 24.0     # demi-largeur touchable minimale d'un objet (cible de 48 px)
const EDGE := 12.0      # marge autour d'un objet déjà assez large
const BODY := .4        # demi-largeur du corps d'un ennemi, en mètres
const PLAIN: Array[Rect2] = [Rect2(-.4, -1.0, .8, 1.0)]   # objet sans dessin détaillé


## L'objet que désigne le doigt. Nul si rien, ou si `foe` (l'ennemi à portée, Yard.foe_at) l'emporte.
static func object(world: World, at: Vec, foe: Body.Foe) -> Body:
	var point := at.to_vector()
	var things: Array[Body] = []
	for c in world.cover:
		if c.hp > 0.0 and (c.sort == &"barrel" or c.sort in Power.PERCHED) and (c.sort != Baron.VALVE or Baron.valve_live(world)):
			things.append(c)
	var bodies: Array = world.foes.filter(func(f: Body.Foe) -> bool: return _on_body(f, point))

	var best: Body = null
	var least := MARK
	for c in things:
		if c.sort not in Power.PERCHED:
			continue
		var gap := point.distance_to(mark(c))
		if gap <= least:
			best = c
			least = gap
	if best and not bodies.any(func(f: Body.Foe) -> bool: return point.distance_to(_middle(f)) < least):
		return best

	# Sous le doigt : ce qui est dessiné par-dessus, donc le plus en avant.
	best = null
	var front := -INF
	for c in things:
		var line := Yard.project(c.pos).y
		if line > front and _gap(c, point) == 0.0:
			best = c
			front = line
	for f: Body.Foe in bodies:
		if Yard.project(f.pos).y > front:
			return null
	if best or foe:
		return best

	least = INF
	for c in things:
		var gap := _gap(c, point)
		if gap <= maxf(EDGE, REACH - _half(c)) and gap < least:
			best = c
			least = gap
	return best


## Point de l'écran où la vue pose le repère d'un objet perché.
static func mark(thing: Body) -> Vector2:
	var feet := Yard.project(thing.pos).to_vector()
	return feet - Vector2(0.0, Yard.height(feet.y, MARKED.get(thing.sort, Power.HEIGHT)))


## Les tranches du dessin à l'écran.
static func ink(thing: Body) -> Array[Rect2]:
	var feet := Yard.project(thing.pos).to_vector()
	var metre := Yard.height(feet.y, 1.0)
	var out: Array[Rect2] = []
	for box in PLAIN if thing.boxes.is_empty() else thing.boxes:
		out.append(Rect2(feet + box.position * metre, box.size * metre))
	return out


static func _gap(thing: Body, point: Vector2) -> float:
	var least := INF
	for box in ink(thing):
		least = minf(least, point.distance_to(point.clamp(box.position, box.end)))
	return least


static func _half(thing: Body) -> float:
	var wide := 0.0
	for box in ink(thing):
		wide = maxf(wide, box.size.x)
	return wide / 2.0


static func _middle(foe: Body.Foe) -> Vector2:
	var feet := Yard.project(foe.pos).to_vector()
	return feet - Vector2(0.0, Yard.height(feet.y, Yard.middle(foe.type)))


static func _on_body(foe: Body.Foe, point: Vector2) -> bool:
	if foe.hp <= 0.0 or foe.pos.y < 0.0 or foe.pos.y > 700.0:
		return false
	var feet := Yard.project(foe.pos)
	var off := point - _middle(foe)
	return absf(off.x) <= maxf(10.0, Yard.height(feet.y, BODY)) and absf(off.y) <= Yard.height(feet.y, Yard.TALL[foe.type]) / 2.0
