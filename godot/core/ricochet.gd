class_name Ricochet
extends RefCounted
## Parois de verre de l'arc 3. Toucher une paroi y fait passer les tirs : la balle part vers elle, puis
## repart vers l'ennemi, même caché derrière son abri. La paroi est un relais (pas un calcul d'angle réel) :
## le trajet brisé se lit et se prévoit. Elle s'use à chaque passage ; le fusil à pompe la pulvérise et ses
## éclats blessent ce qui est derrière. La Veuve s'en sert aussi contre Vesper. Distances en mètres.

const SORT := &"glass"
const HOLD := 90.0                 # résistance d'une paroi
## Usure par balle, en multiple de ses dégâts : les jumeaux la rongent, le fusil à pompe la brise.
const WEAR := {&"revolver": 1.0, &"carbine": 1.0, &"dual": 1.5, &"shotgun": 3.0}
const PELLETS := [&"shotgun"]      # armes dont les balles ne rebondissent pas
const PAYOFF := 1.6                # prise à revers : la balle qui rebondit frappe plus fort
const KEEN := 2.0                  # avec la Lunette de la Veuve
const AIM := 1.1                   # hauteur du point de rebond
const SHARDS := {radius = 2.8, foe = 45.0, hero = 14.0, near = 1.6}


## Point de l'écran où les balles touchent la paroi.
static func point(pane: Body) -> Vector2:
	var feet := Yard.project(pane.pos)
	return Vector2(feet.x, feet.y - Yard.height(feet.y, AIM))


static func line(pane: Body) -> float:
	return Yard.project(pane.pos).y


static func find(world: World, id: int) -> Body:
	for c in world.cover:
		if c.id == id and c.sort == SORT and c.hp > 0.0:
			return c
	return null


static func panes(world: World) -> Array[Body]:
	return world.cover.filter(func(c: Body) -> bool: return c.sort == SORT and c.hp > 0.0)


## Le doigt est-il sur une paroi ? La plus proche à l'écran.
static func tapped(world: World, at: Vec) -> Body:
	var best: Body = null
	var nearest := INF
	for c in panes(world):
		var feet := Yard.project(c.pos)
		var half := Yard.height(feet.y, .75) + 10.0
		var top := feet.y - Yard.height(feet.y, 2.3) - 8.0
		var gap := absf(at.x - feet.x)
		if gap <= half and at.y >= top and at.y <= feet.y + 8.0 and gap < nearest:
			best = c
			nearest = gap
	return best


## La balle qui passe par `pane` atteindrait-elle `foe` ? Les deux segments doivent être libres.
static func reaches(world: World, pane: Body, foe: Body.Foe) -> bool:
	if absf(Footing.metres(foe.pos).x - Footing.metres(pane.pos).x) < .35:
		return false
	var via := point(pane)
	var rest := world.cover.filter(func(c: Body) -> bool: return c.id != pane.id)
	var feet := Yard.project(world.hero.pos).to_vector()
	var own := Skirmish.shelter(world)
	var first := rest.filter(func(c: Body) -> bool: return not own or c.id != own.id)
	if world._blocked(&"bullet", world.hero_tip(via), feet.y, Vec.new(via.x, via.y), line(pane), first):
		return false
	var spot := Yard.project(foe.pos)
	# Le verre débusque la Veuve : par lui, ses rochers ne la couvrent plus.
	if foe.type == Veuve.TYPE:
		rest = rest.filter(func(c: Body) -> bool: return c.sort != &"steel")
	return not world._blocked(&"bullet", via, line(pane), Vec.new(spot.x, spot.y - Yard.height(spot.y, world._chest(foe))), spot.y, rest)


## Le meilleur ennemi par cette paroi : celui déjà visé, sinon un caché d'abord, puis le plus proche de la paroi.
static func pick(world: World, pane: Body, keep := -1) -> int:
	var best := -1
	var least := INF
	for foe in world.foes:
		if not world._selectable(foe) or not reaches(world, pane, foe):
			continue
		if foe.id == keep:
			return keep
		var cost := Footing.metres(foe.pos).distance_to(Footing.metres(pane.pos)) - (100.0 if world._masked(foe) else 0.0)
		if cost < least:
			least = cost
			best = foe.id
	return best


## Vaut-il la peine de la signaler : un ennemi caché en direct et atteignable par elle.
static func useful(world: World, pane: Body) -> bool:
	return world.foes.any(func(f: Body.Foe) -> bool: return world._selectable(f) and world._masked(f) and reaches(world, pane, f))


## La balle est arrivée à sa paroi : elle repart, ou s'y écrase. Vrai si elle continue.
static func bounce(world: World, shot: Body.Shot) -> bool:
	var pane := find(world, shot.relay)
	var hero_shot := shot.kind == &"bullet"
	var id := shot.relay
	shot.relay = -1
	if not pane:
		return true
	var via := shot.relay_at
	var goal := shot.then_goal
	var ground := shot.then_line
	if hero_shot:
		var foe: Body.Foe = null
		for f in world.foes:
			if f.id == shot.then_foe and f.hp > 0.0:
				foe = f
		if foe:
			shot.over_rock = foe.type == Veuve.TYPE
			var spot := Yard.project(foe.pos)
			goal = Vector2(spot.x, spot.y - Yard.height(spot.y, world._chest(foe)))
			ground = spot.y
	var wear := shot.damage * float(WEAR.get(shot.weapon, 1.0))
	var shatter := hero_shot and shot.weapon in PELLETS
	world.events.append({type = &"glass_hit", pos = pane.pos.copy(), point = Vec.new(via.x, via.y)})
	damage(world, pane, wear, shatter)
	if shatter or hero_shot and shot.then_foe < 0:
		return false
	var way := goal - via
	var speed := shot.flight.velocity
	var pace := Vec.span(speed.x, speed.y)
	var far := maxf(1.0, way.length())
	shot.flight.point = Vec.new(via.x, via.y)
	shot.flight.velocity = Vec.new(way.x / far * pace, way.y / far * pace)
	shot.line = line(pane)
	shot.sink = (ground - shot.line) * pace / far
	shot.origin_line = shot.line
	shot.goal_line = ground
	shot.pos = Yard.inverse(Vec.new(via.x, shot.line))
	shot.ttl = far / pace + .15
	shot.over = id
	shot.free = true
	shot.bounced = true
	if hero_shot:
		shot.damage *= KEEN if world.hero_bounce else PAYOFF
	return true


static func damage(world: World, pane: Body, amount: float, shards := false) -> void:
	if pane.hp <= 0.0:
		return
	world._damage_cover(pane, amount)
	if pane.hp > 0.0 or not shards:
		return
	var core := Footing.metres(pane.pos)
	world.events.append({type = &"shards", pos = pane.pos.copy(), radius = float(SHARDS.radius) / Footing.X})
	for foe: Body.Foe in world.foes.duplicate():
		if foe.hp > 0.0 and Footing.metres(foe.pos).distance_to(core) < SHARDS.radius:
			world._damage_foe(foe, SHARDS.foe)
	if world.hero.hp > 0.0 and Footing.metres(world.hero.pos).distance_to(core) < SHARDS.near:
		world._damage_hero(SHARDS.hero)
