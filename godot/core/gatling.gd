class_name Gatling
extends RefCounted
## Prototype : une gatling sur un chariot traverse le fond du terrain, dans le combat tactique seulement.
## Un seul passage : `VOLLEYS` rafales, puis le chariot sort. Les abris en bois balayés cèdent, l'acier tient.
## Les canons tournent et la bande visée s'affiche au sol, puis la rafale la balaie d'un bout à l'autre :
## s'abriter derrière une caisse ou esquiver. Ensuite le servant se lève pour recharger, à découvert.
## Distances en mètres, durées en secondes.

const ROLL := {time = .6, pace = 1.5}               # il roule, sans tirer ; court, pour recharger en vue
const SPIN := {time = 1.5, pace = .8, lock = .5}    # annonce ; la bande suit Vesper, puis se fige `lock` s avant le tir
const BURST := {time = 1.5, pace = .4, every = .09, part = .5}   # `part` : dégâts d'une balle, en part de ceux d'un ennemi
const OPEN := {time = 1.9}                          # le servant recharge, à découvert, chariot arrêté
const BAND := 2.4                                   # demi-largeur balayée
const LINE := 1.0                                   # profondeur où il roule, depuis le fond
const GUARD := 4.5                                  # seuls les abris à moins de cette distance devant Vesper arrêtent ses balles
const VOLLEYS := 2                                  # rafales sur tout le passage
const LEAVE := 2.6                                  # il file vers la sortie
const SPEED := 330.0                                # ses balles, en unités d'écran par seconde
## Montage de l'arme, en mètres : hauteur du pivot, bout des canons depuis le pivot, raccourci quand elle plonge.
const PIVOT := 1.75
const REACH := Vector2(1.04, -.10)
const DIP := .35
const DOOR := 6.0                                   # il entre à côté des wagons
## Dégâts selon l'arme : blindé quand il roule ou tire, puis servant à découvert.
const SHUT := {&"revolver": .6, &"dual": .75, &"shotgun": 1.2, &"carbine": .5}
const BARE := {&"revolver": .8, &"dual": 1.0, &"shotgun": 1.2, &"carbine": 2.4}


## Réglage du Terrain d'essai, éteint par défaut.
static var on := false


## Le niveau avec la gatling : elle prend la place des enforcers de la dernière vague, pour ne pas durcir le combat.
static func added(level: Dictionary) -> Dictionary:
	var with := level.duplicate(true)
	var order: Array = with.waves[-1].order
	# Elle prend la place des deux enforcers : un de moins à affronter en même temps qu'elle.
	var i := order.find(&"enforcer")
	if i >= 0:
		order[i] = &"gatling"
		order.erase(&"enforcer")
		with.total = int(with.total) - 1
	return with


class Crew extends Skirmish.Mind:
	var way := 1.0           # sens de la marche
	var sweep := 1.0         # sens du balayage
	var middle := 0.0        # milieu de la bande visée
	var next := 0.0
	var volleys := 0
	var doomed: Array = []   # abris balayés : [numéro, instant où ils cèdent]
	var spun := 0.0          # angle des canons
	var speed := 0.0         # leur vitesse


static func announce(world: World) -> bool:
	if world.foes.any(func(f: Body.Foe) -> bool: return f.type == &"gatling") or world.arrivals.any(func(a: Dictionary) -> bool: return a.type == &"gatling"):
		return false
	var way := -1.0 if world._rng.between(0.0, 1.0) < .5 else 1.0
	world.arrivals.append({entry = {}, kind = &"door", type = &"gatling", at = Vector2(Skirmish._middle(world) - way * DOOR, LINE),
		cover = -1, close = false, left = 1.0, span = 1.0})
	return true


static func enter(world: World, foe: Body.Foe) -> void:
	var crew := Crew.new()
	foe.mind = crew
	crew.way = 1.0 if Footing.metres(foe.pos).x < Skirmish._middle(world) else -1.0
	crew.state = &"roll"
	crew.left = 2.2
	crew.goal = Footing.metres(foe.pos)
	crew.peek = crew.goal


static func bare(foe: Body.Foe) -> bool:
	return foe.type == &"gatling" and foe.mind.state == &"open"


static func armour(foe: Body.Foe, weapon: StringName) -> float:
	if foe.type != &"gatling":
		return 1.0
	return (BARE if bare(foe) else SHUT).get(weapon, 1.0)


## Bande visée, en mètres : début, fin, puis la part déjà balayée. Vide hors annonce et rafale.
static func band(foe: Body.Foe) -> Array:
	var crew: Crew = foe.mind
	if crew.state not in [&"spin", &"burst"]:
		return []
	return [crew.middle - crew.sweep * BAND, crew.middle + crew.sweep * BAND, 1.0 - crew.left / BURST.time if crew.state == &"burst" else 0.0]


static func update(world: World, foe: Body.Foe, dt: float) -> void:
	var crew: Crew = foe.mind
	var at := Footing.metres(foe.pos)
	var me := Footing.metres(world.hero.pos)
	crew.left -= dt
	var pace := 0.0
	var turn := 0.0
	_wreck(world, crew)
	match crew.state:
		&"roll":
			pace = ROLL.pace
			if crew.left <= 0.0:
				crew.state = &"spin"
				crew.left = SPIN.time
				crew.sweep = -crew.sweep
				crew.middle = me.x
		&"spin":
			pace = SPIN.pace
			turn = 26.0
			if crew.left > SPIN.lock:
				crew.middle = me.x
			if crew.left <= 0.0:
				crew.state = &"burst"
				crew.left = BURST.time
				crew.next = 0.0
		&"burst":
			pace = BURST.pace
			turn = 26.0
			crew.next -= dt
			if crew.next <= 0.0 and crew.left > 0.0:
				crew.next += BURST.every
				_shoot(world, foe, crew)
			_doom(world, foe, crew)
			if crew.left <= 0.0:
				crew.volleys += 1
				crew.state = &"open"
				crew.left = OPEN.time
		&"open":
			if crew.left <= 0.0:
				crew.state = &"roll" if crew.volleys < VOLLEYS else &"leave"
				crew.left = ROLL.time
		&"leave":
			pace = LEAVE
	var spread := band(foe)
	if spread:
		var at_hero := Yard.project(Skirmish.spot(Vector2(lerpf(spread[0], spread[1], spread[2]), me.y)))
		foe.goal = Vector2(at_hero.x, world.hero_chest().y)
	crew.speed = move_toward(crew.speed, turn, dt * 30.0)
	crew.spun = fposmod(crew.spun + crew.speed * dt, TAU)
	if crew.state == &"leave" and (at.x - Skirmish._middle(world)) * crew.way >= DOOR:
		_wreck(world, crew, true)
		foe.hp = 0.0      # sorti du terrain : ni prime ni éclats
		return
	foe.pos = Skirmish.spot(Vector2(at.x + crew.way * pace * dt, LINE))
	foe.halted = pace == 0.0


## Une balle vers le point balayé, à la profondeur de Vesper. Elle passe au-dessus
## des abris lointains ; une caisse proche l'arrête toujours : il suffit d'être derrière.
static func _shoot(world: World, foe: Body.Foe, _crew: Crew) -> void:
	var spread := band(foe)
	var x := lerpf(spread[0], spread[1], spread[2])
	var goal := Yard.project(Skirmish.spot(Vector2(x, Footing.metres(world.hero.pos).y)))
	var chest := Vector2(goal.x, world.hero_chest().y)
	var tip := muzzle(Yard.project(foe.pos).to_vector(), chest)
	foe.goal = chest
	foe.fired_at = world.time
	world.events.append({type = &"foe_fire", foe = foe})
	var old := world.road.project(world.hero.pos)
	world._shoot_drawn(world.foe_shots, &"enemyBullet", foe, Vec.new(tip.x, tip.y), Vec.new(chest.x, chest.y), goal.y,
		world.foe_muzzle(foe), old, SPEED, 5.0, world._round(world.config.enemy_damage * BURST.part), 4.0)
	world.foe_shots[-1].above = Yard.project(Skirmish.spot(Footing.metres(world.hero.pos) - Vector2(0.0, GUARD))).y


## Un abri en bois dépassé par le balayage cède une fois la rafale finie et ses balles arrivées :
## il protège d'une rafale, pas de deux.
static func _doom(world: World, foe: Body.Foe, crew: Crew) -> void:
	var spread := band(foe)
	if not spread:
		return
	var swept := lerpf(spread[0], spread[1], spread[2])
	var deep := Footing.metres(world.hero.pos).y
	var from := Yard.project(foe.pos).to_vector()
	for c in world.cover:
		var at := Footing.metres(c.pos)
		if c.hp <= 0.0 or c.sort in [&"steel", &"barrel"] or at.y > deep or absf(at.x - crew.middle) > BAND \
				or (swept - at.x) * crew.sweep < 0.0 or crew.doomed.any(func(d: Array) -> bool: return d[0] == c.id):
			continue
		var flight := from.distance_to(Yard.project(Skirmish.spot(Vector2(at.x, deep))).to_vector()) / SPEED
		crew.doomed.append([c.id, world.time + crew.left + flight + .15])


static func _wreck(world: World, crew: Crew, now := false) -> void:
	for d: Array in crew.doomed.duplicate():
		if now or world.time >= d[1]:
			crew.doomed.erase(d)
			for c in world.cover:
				if c.id == d[0] and c.hp > 0.0:
					world._damage_cover(c, c.hp)


## Orientation de l'arme vers `goal`, à l'écran : [pivot, angle, raccourci, vrai si elle vise à gauche].
## La même pour la balle et pour le dessin : elle part du bout des canons.
static func aim(feet: Vector2, goal: Vector2) -> Array:
	var pivot := feet - Vector2(0.0, Yard.height(feet.y, PIVOT))
	var way := goal - pivot
	var angle := atan2(way.y, absf(way.x))
	return [pivot, angle, 1.0 - DIP * absf(sin(angle)), way.x < 0.0]


static func muzzle(feet: Vector2, goal: Vector2) -> Vector2:
	var a := aim(feet, goal)
	var reach: Vector2 = Vector2(REACH.x * float(a[2]), REACH.y).rotated(a[1]) * Yard.height(feet.y, 1.0)
	return a[0] + Vector2(-reach.x if a[3] else reach.x, reach.y)
