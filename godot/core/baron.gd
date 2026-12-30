class_name Baron
extends RefCounted
## Le Baron Neon, fin de la campagne. Trois phases. Mètres et secondes.
## 1. L'armure : rien ne l'atteint tant qu'une batterie tient. Salves en éventail et frappes au sol,
##    qui laissent un feu (une nappe d'eau l'éteint).
## 2. La main tendue : il tire Vesper à lui pour reprendre son cœur. La roulade rompt le lien. Sa poitrine
##    n'est ouverte que pendant qu'il tire : hors de là, les balles mordent à peine.
## 3. La vanne : armure tombée, il vient au contact et a fermé l'eau. Il ne tombe pas tant que la vanne
##    reste fermée ; rouverte, l'eau envahit le toit et ses câbles le laissent à découvert.

const TYPE := &"baron"
const CELL := &"cell"
const VALVE := &"valve"
const HEALTH := 6.0          # en multiple d'un Baron de base (World.FOES)
const THIRD := .4            # part de vie où l'armure tombe
const FLOOR := .08           # il ne descend pas plus bas tant que la vanne est fermée
const CLOSED := .35          # dégâts reçus en phase 2, poitrine fermée
const OPEN := 2.0            # et ouverte
const SOAKED := 1.6          # vanne rouverte
const DRIFT := 1.2
const PACE := 3.0
const REST := 1.6
const SALVO := {lead = .8, fan = [-.22, 0.0, .22], speed = 330.0, harm = .5}
const SLAM := {lead = 1.2, radius = 1.7, harm = 1.6}
const FIRE := {life = 4.0, radius = 1.2, tick = .5, harm = .2}
const PULL := {lead = .9, time = 2.6, speed = 2.4, grab = 2.2, harm = 2.2}
const PUNCH := {reach = 2.3, lead = 1.2, radius = 1.3, harm = 1.5}
const DAZED := 6.0
## « Aguerri », Vesper équipé : il souffle moins, ses frappes au sol tombent plus tôt et ses coups font plus mal.
## Sans équipement rien ne change : mesuré, il n'était plus battable (1 partie sur 60).
const HARD := {rest = .9, slam = .9, harm = 1.4}


class Mind extends Skirmish.Mind:
	var phase := 1
	var action := &"rest"    # &"rest", &"salvo", &"slam", &"reach", &"pull", &"walk", &"aim", &"dazed"
	var wait := 2.0
	var turn := 0
	var strikes: Array[Dictionary] = []   # {at (m), left}
	var punch_at := Vector2.INF


class Fire:
	var at: Vector2
	var left: float
	var next: float


static func mind_of(foe: Body.Foe) -> Mind:
	if not foe.mind is Mind:
		foe.mind = Mind.new()
		foe.fire_in = INF
	return foe.mind


static func find(world: World) -> Body.Foe:
	for foe in world.foes:
		if foe.type == TYPE and foe.hp > 0.0:
			return foe
	return null


static func enter(world: World, foe: Body.Foe) -> void:
	foe.hp = ceilf(foe.hp * HEALTH)
	foe.max_hp = foe.hp
	var mind := mind_of(foe)
	# Reprise à la phase atteinte.
	var from: int = world.config.get("resume", 1)
	if from >= 2:
		for c: Body in world.cover.duplicate():
			if c.sort == CELL:
				c.hp = 0.0
				world.cover.erase(c)
		mind.phase = 2
	if from >= 3:
		foe.hp = ceilf(foe.max_hp * THIRD)
		_third(world, foe, mind)


static func _standing(world: World, sort: StringName) -> Body:
	for c in world.cover:
		if c.sort == sort and c.hp > 0.0:
			return c
	return null


static func shielded(world: World, foe: Body.Foe) -> bool:
	return foe.type == TYPE and world.tactic and (not foe.mind is Mind or (foe.mind as Mind).phase == 1) \
		and _standing(world, CELL) != null


static func factor(world: World, foe: Body.Foe) -> float:
	if foe.type != TYPE or not foe.mind is Mind:
		return 1.0
	var mind: Mind = foe.mind
	if mind.phase == 1:
		return 0.0 if shielded(world, foe) else 1.0
	if mind.phase == 2:
		return OPEN if mind.action in [&"reach", &"pull"] else CLOSED
	return SOAKED if world.flooded else 1.0


## La vie sous laquelle un coup ne le fait pas descendre.
static func floor_of(world: World, foe: Body.Foe) -> float:
	if foe.type != TYPE or not world.tactic or world.flooded:
		return 0.0
	return ceilf(foe.max_hp * FLOOR) if _standing(world, VALVE) else 0.0


## La vanne ne se manœuvre qu'en phase 3.
static func valve_live(world: World) -> bool:
	var foe := find(world)
	return foe != null and foe.mind is Mind and (foe.mind as Mind).phase == 3


static func open_valve(world: World, pos: Vec) -> void:
	world.flooded = true
	world.fires.clear()
	world.events.append({type = &"roof_flood", pos = pos.copy()})
	var foe := find(world)
	if foe and foe.mind is Mind:
		var mind: Mind = foe.mind
		mind.action = &"dazed"
		mind.wait = DAZED
		mind.strikes.clear()
		foe.telegraph = 0.0
		if world.target_id < 0:
			world.target_id = foe.id


static func _third(world: World, foe: Body.Foe, mind: Mind) -> void:
	mind.phase = 3
	mind.action = &"walk"
	mind.strikes.clear()
	foe.telegraph = 0.0
	world.events.append({type = &"valve_closed", foe = foe})


static func update(world: World, foe: Body.Foe, dt: float) -> void:
	var mind := mind_of(foe)
	foe.halted = true
	foe.sheltered = false
	if mind.phase == 1 and not _standing(world, CELL):
		mind.phase = 2
		mind.action = &"rest"
		mind.wait = lerpf(REST, HARD.rest, world.grit_gear)
		mind.turn = 1
		world.events.append({type = &"armor_open", foe = foe, pos = foe.pos.copy()})
	elif mind.phase == 2 and foe.hp <= foe.max_hp * THIRD:
		_third(world, foe, mind)
	_strikes(world, mind, dt)
	if mind.phase == 3:
		_close(world, foe, mind, dt)
	else:
		_stand(world, foe, mind, dt)
	_assist(world, foe, mind)


## Vesper n'a plus rien à viser : il prend la batterie ou la vanne, pour que le duel ne se bloque pas.
static func _assist(world: World, foe: Body.Foe, mind: Mind) -> void:
	# Au plancher, tirer sur lui ne sert plus à rien : la vanne passe devant la cible.
	var held := mind.phase == 3 and not world.flooded and foe.hp <= floor_of(world, foe)
	if world.aimed_barrel() or world.aimed_foe() and not held:
		return
	var box: Body = null
	if mind.phase == 1:
		box = _standing(world, CELL)
	elif held:
		box = _standing(world, VALVE)
	if box:
		world.aim_barrel(box)


static func _stand(world: World, foe: Body.Foe, mind: Mind, dt: float) -> void:
	var me := Footing.metres(foe.pos)
	mind.wait -= dt
	match mind.action:
		&"rest":
			foe.halted = false
			var middle := Skirmish._middle(world)
			Skirmish._walk(world, foe, Vector2(middle + sin(world.time * .6) * 2.0, me.y), DRIFT, dt)
			if mind.wait <= 0.0:
				_next(world, foe, mind)
		&"salvo":
			Skirmish._stop(foe)
			foe.telegraph = maxf(0.0, mind.wait)
			if mind.wait <= 0.0:
				_salvo(world, foe)
				_rest(world, foe, mind)
		&"slam":
			Skirmish._stop(foe)
			foe.telegraph = maxf(0.0, mind.wait)
			if mind.wait <= 0.0:
				_rest(world, foe, mind)
		&"reach":
			Skirmish._stop(foe)
			foe.telegraph = maxf(0.0, mind.wait)
			if mind.wait <= 0.0:
				mind.action = &"pull"
				mind.wait = PULL.time
				world.events.append({type = &"pull", foe = foe})
		&"pull":
			Skirmish._stop(foe)
			_drag(world, foe, mind, dt)
		_:
			_rest(world, foe, mind)


static func _rest(world: World, foe: Body.Foe, mind: Mind) -> void:
	mind.action = &"rest"
	mind.wait = lerpf(REST, HARD.rest, world.grit_gear)
	foe.telegraph = 0.0


## Phase 1 : salve, frappe. Phase 2 : salve, main tendue, frappe, main tendue.
static func _next(world: World, foe: Body.Foe, mind: Mind) -> void:
	var cycle: Array = [&"salvo", &"slam"] if mind.phase == 1 else [&"salvo", &"reach", &"slam", &"reach"]
	mind.action = cycle[mind.turn % cycle.size()]
	mind.turn += 1
	match mind.action:
		&"salvo":
			mind.wait = Skirmish.lead(world, SALVO.lead)
		&"slam":
			mind.wait = lerpf(SLAM.lead, HARD.slam, world.grit_gear)
			mind.strikes.append({at = Footing.metres(world.hero.pos), left = float(lerpf(SLAM.lead, HARD.slam, world.grit_gear))})
			world.events.append({type = &"slam_aim", foe = foe, at = mind.strikes[-1].at})
		&"reach":
			mind.wait = Skirmish.lead(world, PULL.lead)
			world.events.append({type = &"reach", foe = foe})


static func _salvo(world: World, foe: Body.Foe) -> void:
	foe.fired_at = world.time
	world.events.append({type = &"foe_fire", foe = foe})
	var feet := Yard.project(foe.pos)
	var tip := Vec.new(feet.x, feet.y - Yard.height(feet.y, 1.7))
	var ground := Yard.project(world.hero.pos)
	var goal := Vector2(ground.x, world.hero_chest().y)
	foe.goal = goal
	var way := goal - tip.to_vector()
	for spread: float in SALVO.fan:
		var to := tip.to_vector() + way.rotated(spread)
		world._shoot_drawn(world.foe_shots, &"enemyBullet", foe, tip, Vec.new(to.x, to.y), ground.y + (to.y - goal.y),
			tip, Vec.new(to.x, to.y), SALVO.speed, 6.0, roundf(world.config.enemy_damage * SALVO.harm * lerpf(1.0, HARD.harm, world.grit_gear)), 4.0)


static func _drag(world: World, foe: Body.Foe, mind: Mind, dt: float) -> void:
	var me := Footing.metres(foe.pos)
	var hero := Footing.metres(world.hero.pos)
	if world.dodge_left > 0.0:
		world.events.append({type = &"released", foe = foe})
		_rest(world, foe, mind)
		return
	if hero.distance_to(me) <= float(PULL.grab):
		world.events.append({type = &"grab", foe = foe})
		world._damage_hero(world.config.enemy_damage * PULL.harm * lerpf(1.0, HARD.harm, world.grit_gear))
		_rest(world, foe, mind)
		return
	var step := (me - hero).normalized() * float(PULL.speed) * dt
	world.move_hero(step.x / Footing.X, step.y / Footing.Y)
	if mind.wait <= 0.0:
		_rest(world, foe, mind)


## Les frappes au sol, et le feu qu'elles laissent.
static func _strikes(world: World, mind: Mind, dt: float) -> void:
	for strike: Dictionary in mind.strikes.duplicate():
		strike.left -= dt
		if strike.left > 0.0:
			continue
		mind.strikes.erase(strike)
		var hit := Footing.metres(world.hero.pos).distance_to(strike.at) <= float(SLAM.radius)
		world.events.append({type = &"slam", at = strike.at, hit = hit})
		if hit:
			world._damage_hero(world.config.enemy_damage * SLAM.harm * lerpf(1.0, HARD.harm, world.grit_gear))
		if not Water.wet(world, strike.at) and not world.flooded:
			var fire := Fire.new()
			fire.at = strike.at
			fire.left = FIRE.life
			fire.next = world.time + .6
			world.fires.append(fire)


static func burn(world: World, dt: float) -> void:
	for fire: Fire in world.fires.duplicate():
		fire.left -= dt
		if fire.left <= 0.0:
			world.fires.erase(fire)
		elif world.time >= fire.next and Footing.metres(world.hero.pos).distance_to(fire.at) < FIRE.radius:
			fire.next = world.time + FIRE.tick
			world._damage_hero(world.config.enemy_damage * FIRE.harm + world.hero_armor)


static func douse(world: World, puddle: Water.Puddle) -> void:
	for fire: Fire in world.fires.duplicate():
		if fire.at.distance_to(puddle.at) < Water.RADIUS + FIRE.radius:
			world.fires.erase(fire)
			world.events.append({type = &"doused", at = fire.at})


static func _close(world: World, foe: Body.Foe, mind: Mind, dt: float) -> void:
	var me := Footing.metres(foe.pos)
	var hero := Footing.metres(world.hero.pos)
	mind.wait -= dt
	match mind.action:
		&"walk":
			foe.halted = false
			if me.distance_to(hero) <= float(PUNCH.reach):
				mind.action = &"aim"
				mind.punch_at = hero
				mind.wait = Skirmish.lead(world, PUNCH.lead)
				foe.telegraph = mind.wait
			else:
				_charge(world, foe, me, hero, dt)
		&"aim":
			Skirmish._stop(foe)
			foe.telegraph = maxf(0.0, mind.wait)
			if mind.wait <= 0.0:
				var hit := hero.distance_to(mind.punch_at) <= float(PUNCH.radius)
				foe.fired_at = world.time
				world.events.append({type = &"punch", foe = foe, at = mind.punch_at, hit = hit})
				if hit:
					world._damage_hero(world.config.enemy_damage * PUNCH.harm * lerpf(1.0, HARD.harm, world.grit_gear))
				_rest(world, foe, mind)
		&"rest", &"dazed":
			Skirmish._stop(foe)
			if mind.wait <= 0.0:
				mind.action = &"walk"
		_:
			mind.action = &"walk"


## Vers Vesper, par le premier côté libre ; un abri qui l'arrête vole en éclats.
static func _charge(world: World, foe: Body.Foe, me: Vector2, hero: Vector2, dt: float) -> void:
	var walls := Footing.walls(world.cover, Footing.half(TYPE))
	var back := (me - hero).normalized() * float(PUNCH.reach) * .7
	var goal := hero + back
	for turn: int in [0, 1, -1, 2, -2, 3, -3, 4]:
		goal = hero + back.rotated(turn * PI / 4.0)
		if not Footing.blocked(goal, walls):
			break
	Skirmish._walk(world, foe, goal, PACE, dt)
	if Footing.metres(foe.pos).distance_to(me) > PACE * dt * .2:
		return
	for box: Body in world.cover.duplicate():
		if box.sort in [&"crate", &"barrier"] and box.hp > 0.0 and Footing.metres(box.pos).distance_to(me) < 2.4:
			world._damage_cover(box, box.hp)
