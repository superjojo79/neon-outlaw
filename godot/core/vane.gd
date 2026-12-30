class_name Vane
extends RefCounted
## Vane, cheffe de convoi et maîtresse de l'arc 2. Cole se battait à l'arrêt ; elle oblige à bouger.
## En selle (`cavalier`), elle longe le fond du terrain et balaie de son pistolet : les caisses arrêtent
## les balles, le temps qu'elles tiennent. Sa monture abattue, elle est à pied (`vane`) : elle court d'un
## flanc à l'autre sans jamais s'abriter, et lance son fouet électrique. Le fouet passe par-dessus les
## caisses et arrache Vesper à son abri ; il se quitte d'un pas ou d'une roulade. Manqué, elle reste
## à découvert : c'est la fenêtre du fusil à pompe. Distances en mètres, durées en secondes.

const HEALTH := 2.1                # vie, en multiple de celle d'un cavalier ordinaire
const FOOT := .55                  # part de sa vie sous laquelle la monture tombe
## En selle : profondeur de sa course, écart au milieu, vitesse, annonce, balles de la salve et leur cadence.
const RIDE := {line = 11.0, side = 1.5, pace = 2.6, lead = .9, shots = 5, every = .16, sweep = 1.7, pause = 1.1, harm = .8}
## À pied : profondeurs et écart de ses deux flancs, course, annonce du tir, pause.
const RUN := {near = 14.0, far = 18.0, side = 2.2, pace = 5.6, lead = .55, after = .35, harm = 1.0, spread = .08}
## Fouet : attente entre deux, annonce, demi-largeur, dégâts, traction, temps à découvert après un coup manqué.
const WHIP := {every = 4.5, lead = .95, half = .7, harm = 1.5, pull = 2.6, open = 1.9, reach = 18.0}
## Part des dégâts reçus à découvert.
const OPEN := 1.8
const FALL := .9                   # temps entre la chute de la monture et sa course


class Mind extends Skirmish.Mind:
	var way := 1.0           # sens de la course ; le dessin de la monture se retourne avec lui
	var next := 0.0
	var left_shots := 0
	var aim := 0.0           # abscisse visée par la balle en préparation
	var from := 0.0          # début du balayage
	var whip_at := 3.0
	var lash := Vector2.INF  # bout du fouet, figé à l'annonce

	func sweep_from(world: World) -> void:
		var side := -1.0 if world._rng.between(0.0, 1.0) < .5 else 1.0
		from = Footing.metres(world.hero.pos).x + side * float(Vane.RIDE.sweep)
		aim = from


static func is_vane(type: StringName) -> bool:
	return type == &"cavalier" or type == &"vane"


static func enter(world: World, foe: Body.Foe) -> void:
	var mind := Mind.new()
	foe.mind = mind
	foe.hp = ceilf(foe.hp * HEALTH)
	foe.max_hp = foe.hp
	foe.pos = Skirmish.spot(Vector2(Skirmish._middle(world) - RIDE.side, RIDE.line))
	mind.goal = Vector2(Skirmish._middle(world) + RIDE.side, RIDE.line)
	mind.state = &"ride"
	mind.left = 6.0


static func open(foe: Body.Foe) -> bool:
	return foe.type == &"vane" and foe.mind is Mind and foe.mind.state == &"spent"


## Ses réglages en cours ; posée là sans entrée (tests, essais), elle les reçoit ici.
static func mind_of(world: World, foe: Body.Foe) -> Mind:
	if not foe.mind is Mind:
		var mind := Mind.new()
		foe.mind = mind
		mind.goal = Footing.metres(foe.pos)
		mind.state = &"ride" if foe.type == &"cavalier" else &"land"
		mind.left = 1.0
		mind.whip_at = world.time + 2.0
	return foe.mind


static func factor(foe: Body.Foe) -> float:
	return OPEN if open(foe) else 1.0


## Ses dégâts ne l'abattent jamais en selle : sous `FOOT`, c'est la monture qui tombe.
static func dismount(world: World, foe: Body.Foe) -> void:
	var mind := mind_of(world, foe)
	foe.type = &"vane"
	foe.radius = World.FOES[&"vane"].radius
	mind.state = &"land"
	mind.left = FALL
	foe.telegraph = 0.0
	mind.whip_at = world.time + 2.0
	world.events.append({type = &"vane", what = &"fall", foe = foe})


static func update(world: World, foe: Body.Foe, dt: float) -> void:
	var mind := mind_of(world, foe)
	mind.left -= dt
	foe.halted = false
	foe.sheltered = false
	foe.crouch = 0.0
	if foe.type == &"cavalier":
		_ride(world, foe, mind, dt)
	else:
		_foot(world, foe, mind, dt)


static func _move(foe: Body.Foe, target: Vector2, pace: float, dt: float) -> bool:
	var me := Footing.metres(foe.pos)
	var at := me.move_toward(target, pace * dt)
	foe.pos = Skirmish.spot(at)
	return at.distance_to(target) < .05


static func _ride(world: World, foe: Body.Foe, mind: Mind, dt: float) -> void:
	var middle := Skirmish._middle(world)
	match mind.state:
		&"ride":
			mind.way = signf(mind.goal.x - Footing.metres(foe.pos).x) if absf(mind.goal.x - Footing.metres(foe.pos).x) > .1 else mind.way
			if _move(foe, mind.goal, RIDE.pace, dt) or mind.left <= 0.0:
				mind.state = &"aim"
				foe.telegraph = Skirmish.lead(world, RIDE.lead)
				# Le balayage part d'un côté de Vesper et finit de l'autre.
				mind.sweep_from(world)
		&"aim":
			foe.halted = true
			foe.telegraph -= dt
			if foe.telegraph <= 1e-6:
				foe.telegraph = 0.0
				mind.state = &"sweep"
				mind.left_shots = RIDE.shots
				mind.next = 0.0
		&"sweep":
			foe.halted = true
			mind.next -= dt
			if mind.next <= 0.0:
				mind.next = RIDE.every
				var done := float(RIDE.shots - mind.left_shots) / float(RIDE.shots - 1)
				mind.aim = mind.from - 2.0 * (mind.from - Footing.metres(world.hero.pos).x) * done
				world._fire_foe(foe)
				mind.left_shots -= 1
				if mind.left_shots <= 0:
					mind.state = &"pause"
					mind.left = RIDE.pause
		&"pause":
			foe.halted = true
			if mind.left <= 0.0:
				var side := -1.0 if Footing.metres(foe.pos).x > middle else 1.0
				mind.goal = Vector2(middle + side * RIDE.side, RIDE.line)
				mind.state = &"ride"
				mind.left = 6.0


static func _foot(world: World, foe: Body.Foe, mind: Mind, dt: float) -> void:
	var middle := Skirmish._middle(world)
	var me := Footing.metres(foe.pos)
	var hero := Footing.metres(world.hero.pos)
	# Visée trop longtemps pour rien derrière les caisses, elle est débusquée comme les autres.
	Skirmish._hunt(world, foe, mind, dt)
	match mind.state:
		&"land", &"rest", &"spent":
			foe.halted = true
			if mind.left <= 0.0:
				var side := -1.0 if me.x > middle else 1.0
				mind.goal = Vector2(middle + side * RUN.side, world._rng.between(RUN.near, RUN.far))
				mind.state = &"go"
				mind.left = 4.0
		&"go":
			# Débusquée, elle contourne les caisses au lieu de buter dessus.
			var there := Skirmish._walk(world, foe, mind.goal, RUN.pace, dt) if mind.flushed else _move(foe, mind.goal, RUN.pace, dt)
			if there or mind.left <= 0.0:
				if world.time >= mind.whip_at and me.distance_to(hero) <= WHIP.reach:
					mind.state = &"whip"
					foe.telegraph = Skirmish.lead(world, WHIP.lead)
					# La lanière dépasse Vesper d'un mètre : reculer ne suffit pas.
					mind.lash = hero + (hero - me).normalized()
					world.events.append({type = &"vane", what = &"whip", foe = foe})
				else:
					mind.state = &"aim"
					mind.left_shots = 2
					foe.telegraph = Skirmish.lead(world, RUN.lead)
		&"aim":
			foe.halted = true
			foe.telegraph -= dt
			if foe.telegraph <= 1e-6:
				world._fire_foe(foe)
				mind.left_shots -= 1
				mind.flushed = false
				if mind.left_shots > 0:
					foe.telegraph = .25
				else:
					foe.telegraph = 0.0
					mind.state = &"rest"
					mind.left = RUN.after
		&"whip":
			foe.halted = true
			foe.telegraph -= dt
			if foe.telegraph <= 1e-6:
				foe.telegraph = 0.0
				_lash(world, foe, mind)


static func caught(world: World, foe: Body.Foe) -> bool:
	var mind: Mind = foe.mind
	var hero := Footing.metres(world.hero.pos)
	return hero.distance_to(Geometry2D.get_closest_point_to_segment(hero, Footing.metres(foe.pos), mind.lash)) <= WHIP.half


static func _lash(world: World, foe: Body.Foe, mind: Mind) -> void:
	mind.whip_at = world.time + WHIP.every
	var hit := world.guard_left <= 0.0 and caught(world, foe)
	world.events.append({type = &"vane", what = &"lash", foe = foe, hit = hit})
	if not hit:
		mind.state = &"spent"
		mind.left = WHIP.open
		return
	world._damage_hero(roundf(float(world.config.enemy_damage) * WHIP.harm))
	var hero := Footing.metres(world.hero.pos)
	var pulled := hero + (Footing.metres(foe.pos) - hero).normalized() * float(WHIP.pull)
	world.hero.pos = Skirmish.spot(pulled)
	world._release_hero()
	mind.state = &"rest"
	mind.left = RUN.after


## Point visé à l'écran pour la balle en préparation : le balayage en selle, Vesper à pied.
static func goal(world: World, foe: Body.Foe) -> Vector2:
	var spot := Yard.project(world.hero.pos)
	var chest := world.hero_chest()
	if foe.type == &"cavalier":
		var away := mind_of(world, foe).aim - Footing.metres(world.hero.pos).x
		return Vector2(chest.x + away * Yard.METRE * (spot.y - Yard.HORIZON), chest.y)
	return Vector2(chest.x, chest.y)


static func shot(world: World, foe: Body.Foe) -> Array:
	var harm: float = RIDE.harm if foe.type == &"cavalier" else RUN.harm
	return [265.0, 6.0, roundf(float(world.config.enemy_damage) * harm)]


static func angles(foe: Body.Foe) -> Array:
	return [0.0] if foe.type == &"cavalier" else [-RUN.spread, RUN.spread]


## Bouche du pistolet, à l'écran. En selle, le dessin se retourne avec la course.
static func muzzle(foe: Body.Foe, feet: Vector2, target: Vector2) -> Vector2:
	if foe.type != &"cavalier":
		return Yard.aimed_muzzle(feet, foe.type, target)
	var tip := Yard.muzzle(feet, &"cavalier")
	return Vector2(feet.x + (tip.x - feet.x) * ((foe.mind as Mind).way if foe.mind is Mind else 1.0), tip.y)
