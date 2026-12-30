class_name Veuve
extends RefCounted
## La Veuve, tireuse et maîtresse de l'arc 3. Cole se lisait, Vane faisait courir : elle se débusque.
## Elle vit derrière des rochers que rien ne perce et change de poste après chaque tir. Quand Vesper est à
## découvert, elle sort du rocher pour tirer : c'est le moment en direct (ou à la lunette). Quand il se
## cache, elle tire par une paroi de verre : son abri ne le protège plus de côté, et seul un ricochet
## l'atteint, elle. Sous la moitié de sa vie, elle brise les parois une à une et appelle deux drones.
## Elle ne vient jamais au contact. Aussi ses tirs de loin dans la mine (`distant`). Mètres et secondes.

const TYPE := &"veuve"
const HEALTH := 3.4          # en multiple d'un tireur d'élite ordinaire
const LEAD := 1.25           # annonce du tir
const RELAY_LEAD := 1.5      # annonce d'un tir par ricochet, plus longue : le trait brisé doit se lire
const HARM := 2.6            # en multiple des dégâts ennemis du niveau
const PACE := 4.6
const REST := .7             # après son tir, avant de changer de poste
const RELOAD := 2.6          # après `CLIP` tirs : découverte à côté du rocher
const CLIP := 3
const OPEN := 1.5            # dégâts reçus pendant qu'elle recharge
const SHAKEN := 1.4          # touchée par le verre pendant qu’elle vise : son tir est perdu, elle reste là
const HALF := .5             # part de vie de la seconde phase
## « Aguerri » : elle recharge plus vite et se remet plus vite d'un tir coupé, avec ou sans équipement.
const HARD := {reload = 1.6, shaken = .7, half = .65, again = .75, harm = 1.35}   # `again` : second tir, à découvert
const STEP := 1.45           # écart au centre du rocher quand elle en sort
const FAR := {lead = 1.6, first = 2.5}   # tirs de loin : annonce, attente en début de vague


class Mind extends Skirmish.Mind:
	var perch := -1            # rocher occupé, rang dans la liste des couverts
	var fired := 0             # tirs depuis la dernière recharge
	var relay := -1            # paroi du tir en préparation
	var aim := Vector2.INF     # point de l'écran visé, figé à l'annonce
	var aim_ground := 0.0
	var wreck := false         # le tir en préparation vise une paroi
	var doubled := false       # le tir en préparation est déjà le second
	var count := 0
	var called := false


static func mind_of(world: World, foe: Body.Foe) -> Mind:
	if not foe.mind is Mind:
		var mind := Mind.new()
		foe.mind = mind
		foe.fire_in = INF
		mind.state = &"move"
		mind.left = 6.0
		_next_perch(world, foe, mind)
	return foe.mind


static func enter(world: World, foe: Body.Foe) -> void:
	foe.hp = ceilf(foe.hp * HEALTH)
	foe.max_hp = foe.hp
	mind_of(world, foe)


static func factor(foe: Body.Foe) -> float:
	return OPEN if foe.type == TYPE and foe.mind is Mind and foe.mind.state == &"reload" else 1.0


static func shaken(world: World, foe: Body.Foe) -> void:
	if not foe.mind is Mind or foe.mind.state != &"aim":
		return
	var mind: Mind = foe.mind
	foe.telegraph = 0.0
	mind.state = &"rest"
	mind.left = HARD.shaken if world.grit else SHAKEN
	world.events.append({type = &"veuve_shaken", foe = foe})


static func _behind(_world: World, foe: Body.Foe, rock: Body) -> Vector2:
	var at := Footing.metres(rock.pos)
	var base := rock.base if rock.base else Footing.CRATE
	return Vector2(at.x + (base.x + base.y) / 2.0, at.y - base.z - Footing.half(foe.type).y - .2)


static func _next_perch(world: World, foe: Body.Foe, mind: Mind) -> void:
	var list: Array = world.config.get("perches", [])
	var choices: Array = list.filter(func(i: int) -> bool: return i != mind.perch and world.cover_at(i) != null)
	if choices.is_empty():
		mind.goal = Vector2(Skirmish._middle(world) + world._rng.between(-1.8, 1.8), maxf(1.0, Footing.metres(world.hero.pos).y - 18.0))
		return
	mind.perch = choices[int(world._rng.between(0.0, choices.size() - .001))]
	mind.goal = _behind(world, foe, world.cover_at(mind.perch))


static func update(world: World, foe: Body.Foe, dt: float) -> void:
	var mind := mind_of(world, foe)
	var _me := Footing.metres(foe.pos)
	mind.left -= dt
	var rock: Body = world.cover_at(mind.perch) if mind.perch >= 0 else null
	var home := _behind(world, foe, rock) if rock else mind.goal
	var out := home
	if rock:
		var side := signf(Skirmish._middle(world) - home.x)
		out = home + Vector2((side if side != 0.0 else 1.0) * STEP, 0.0)
	var low := 0.0
	foe.halted = false
	foe.sheltered = false
	if not mind.called and foe.hp < foe.max_hp * (float(HARD.half) if world.grit else HALF):
		mind.called = true
		for i in 2:
			Skirmish.announce(world, Drone.TYPE)
		world.events.append({type = &"veuve_rage", foe = foe})
	match mind.state:
		&"move":
			if Skirmish._walk(world, foe, mind.goal, PACE, dt) or mind.left <= 0.0:
				mind.state = &"hide"
				mind.left = world._rng.between(.7, 1.3)
		&"hide":
			low = 1.0
			foe.sheltered = true
			Skirmish._stop(foe)
			if mind.left <= 0.0:
				_prepare(world, foe, mind)
		&"peek":
			if Skirmish._walk(world, foe, out, PACE * .6, dt) or mind.left <= 0.0:
				_aim(world, foe, mind, LEAD)
		&"aim":
			foe.halted = true
			Skirmish._stop(foe)
			low = .8 if mind.relay >= 0 else 0.0
			if foe.telegraph <= 0.0:
				_fire(world, foe, mind)
		&"rest":
			Skirmish._stop(foe)
			foe.halted = true
			if mind.left <= 0.0:
				if mind.fired >= CLIP:
					mind.state = &"reload"
					mind.left = HARD.reload if world.grit else RELOAD
					mind.fired = 0
					mind.goal = out
				else:
					_go(world, foe, mind)
		&"reload":
			foe.halted = Skirmish._walk(world, foe, mind.goal, PACE * .6, dt)
			if mind.left <= 0.0:
				_go(world, foe, mind)
	if mind.state == &"aim":
		foe.telegraph = maxf(0.0, foe.telegraph - dt)
	foe.crouch = move_toward(foe.crouch, low, dt * 5.0)
	foe.cover_id = world.cover_at(mind.perch).id if mind.perch >= 0 and world.cover_at(mind.perch) else -1


static func _go(world: World, foe: Body.Foe, mind: Mind) -> void:
	mind.state = &"move"
	mind.left = 6.0
	_next_perch(world, foe, mind)


## Une paroi d'où atteindre Vesper à couvert, la plus proche de lui.
static func _relay(world: World, foe: Body.Foe) -> Body:
	var best: Body = null
	var near := INF
	var chest := world.hero_chest()
	var from := Yard.project(foe.pos)
	var tip := Vector2(from.x, from.y - Yard.height(from.y, 1.4))
	for pane in Ricochet.panes(world):
		var via := Ricochet.point(pane)
		var rest := world.cover.filter(func(c: Body) -> bool: return c.id != pane.id)
		if world._blocked(&"bullet", tip, from.y, Vec.new(via.x, via.y), Ricochet.line(pane), rest):
			continue
		if world._blocked(&"bullet", via, Ricochet.line(pane), Vec.new(chest.x, chest.y), Yard.project(world.hero.pos).y, rest):
			continue
		var gap := Footing.metres(pane.pos).distance_to(Footing.metres(world.hero.pos))
		if gap < near:
			near = gap
			best = pane
	return best


static func _prepare(world: World, foe: Body.Foe, mind: Mind) -> void:
	mind.count += 1
	mind.doubled = false
	mind.relay = -1
	mind.wreck = false
	var panes := Ricochet.panes(world)
	if mind.called and mind.count % 2 == 0 and not panes.is_empty():
		# Elle brise d'abord la paroi dont Vesper se sert.
		var pane := Ricochet.find(world, world.relay)
		mind.wreck = true
		mind.relay = -1
		mind.aim = Ricochet.point(pane if pane else panes[int(world._rng.between(0.0, panes.size() - .001))])
		mind.aim_ground = Ricochet.line(pane if pane else panes[0])
		for p in panes:
			if Ricochet.point(p) == mind.aim:
				mind.relay = p.id
		mind.state = &"aim"
		foe.telegraph = LEAD
		return
	if Skirmish.shelter(world) and world.ducked >= .5:
		var pane := _relay(world, foe)
		if pane:
			mind.relay = pane.id
			_aim(world, foe, mind, RELAY_LEAD)
			return
	mind.state = &"peek"
	mind.left = 2.0


static func _aim(world: World, foe: Body.Foe, mind: Mind, lead: float) -> void:
	var at := Yard.project(world.hero.pos)
	mind.aim = Vector2(at.x, world.hero_chest().y)
	mind.aim_ground = at.y
	mind.state = &"aim"
	foe.telegraph = Skirmish.lead(world, lead)


static func _fire(world: World, foe: Body.Foe, mind: Mind) -> void:
	foe.fired_at = world.time
	world.events.append({type = &"foe_fire", foe = foe})
	var feet := Yard.project(foe.pos)
	var tip := Vector2(feet.x, feet.y - Yard.height(feet.y, 1.4))
	var pane := Ricochet.find(world, mind.relay) if mind.relay >= 0 else null
	var first := Ricochet.point(pane) if pane else mind.aim
	var ground := Ricochet.line(pane) if pane else mind.aim_ground
	foe.goal = first
	var at := Vec.new(tip.x, tip.y)
	world._shoot_drawn(world.foe_shots, &"enemyBullet", foe, at, Vec.new(first.x, first.y), ground,
		at, Vec.new(first.x, first.y), 520.0, 6.0, roundf(world.config.enemy_damage * HARM * (float(HARD.harm) if world.grit else 1.0)), 4.0)
	var shot := world.foe_shots[-1]
	if pane:
		shot.relay = pane.id
		shot.relay_at = first
		shot.then_goal = mind.aim
		shot.then_line = mind.aim_ground
		if mind.wreck:
			shot.damage = Ricochet.HOLD * 2.0
			shot.then_foe = -2      # elle s'arrête sur la paroi
	mind.fired += 1
	if world.grit and not pane and not mind.doubled:
		mind.doubled = true
		_aim(world, foe, mind, HARD.again)
		return
	mind.doubled = false
	mind.state = &"rest"
	mind.left = REST


# ------------------------------------------------------------ tirs de loin

## La mine : à chaque vague après la première, elle vise un abri de Vesper et le détruit, en le manquant.
static func distant(world: World, dt: float) -> void:
	if not world.config.get("distant", false) or not world.tactic:
		return
	if world.wave != world.far_wave:
		world.far_wave = world.wave
		world.far_wait = FAR.first if world.wave > 1 else INF
		world.far_mark = -1
	if world.far_mark >= 0:
		world.far_left -= dt
		if world.far_left <= 0.0:
			for c in world.cover:
				if c.id == world.far_mark and c.hp > 0.0:
					world.events.append({type = &"distant_hit", pos = c.pos.copy()})
					world._damage_cover(c, c.hp)
			world.far_mark = -1
		return
	world.far_wait -= dt
	if world.far_wait > 0.0:
		return
	world.far_wait = INF
	var best: Body = null
	var near := INF
	for c in world.cover:
		if c.hp > 0.0 and c.sort == &"crate":
			var gap := Footing.metres(c.pos).distance_to(Footing.metres(world.hero.pos))
			if gap < near:
				near = gap
				best = c
	if best:
		world.far_mark = best.id
		world.far_left = FAR.lead
		world.events.append({type = &"distant_aim", pos = best.pos.copy()})
