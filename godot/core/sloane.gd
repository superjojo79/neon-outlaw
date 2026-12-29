class_name Sloane
extends RefCounted
## Le docteur Sloane, maître de l'arc 4. Il se bat avec le courant.
## Phase 1, derrière sa vitre : il ne tire pas et rien ne l'atteint. Des bras chirurgicaux frappent un point
## marqué au sol, et sa console coupe une capacité de Vesper à la fois (une arme, la roulade ou le spécial),
## annoncée avant. Sans courant, la vitre tombe, les bras s'arrêtent et tout est rendu.
## Phase 2, sous la moitié de sa vie : la vitre cède, il enfile son bras mécanique et vient au contact. Dans
## le noir il frappe là où était Vesper et reste à découvert.
## Le groupe de secours réarme les transformateurs : le duel ne peut pas se bloquer. Mètres et secondes.

const TYPE := &"sloane"
const HEALTH := 6.0          # en multiple d'un Sloane de base (World.FOES)
const HALF := .5             # part de vie de la seconde phase
const PACE := 3.4
const REARM := 6.0           # phase 1 : tous grillés, le secours les réarme
const REARM_LATE := 9.0      # phase 2 : un transformateur revient à ce rythme
const LOCK := {first = 4.0, warn = 2.0, hold = 8.0, rest = 3.0}
const ARM := {first = 2.5, every = 2.4, lead = 1.4, radius = 1.2, harm = 2.4}
const PUNCH := {reach = 2.2, lead = .9, radius = 1.6, harm = 3.2, rest = 1.6, dazed = 2.0}
const OPEN := 1.5            # dégâts reçus quand son coup dans le noir a manqué
const ROLL := &"dodge"
const SPECIAL := &"special"


class Mind extends Skirmish.Mind:
	var broken := false              # la vitre a cédé
	var lock_left := 0.0
	var lock_state := &"rest"        # &"rest", &"warn", &"hold"
	var choice := &""                # capacité annoncée ou coupée
	var turn := 0
	var strike_wait := 0.0
	var strikes: Array[Dictionary] = []   # {at (m), left}
	var rearm := 0.0
	var punch_at := Vector2.INF


static func mind_of(_world: World, foe: Body.Foe) -> Mind:
	if not foe.mind is Mind:
		var mind := Mind.new()
		foe.mind = mind
		foe.fire_in = INF
		mind.state = &"rest"
		mind.lock_left = LOCK.first
		mind.strike_wait = ARM.first
		mind.rearm = REARM
	return foe.mind


static func enter(world: World, foe: Body.Foe) -> void:
	foe.hp = ceilf(foe.hp * HEALTH)
	foe.max_hp = foe.hp
	mind_of(world, foe)


static func shielded(world: World, foe: Body.Foe) -> bool:
	return foe.type == TYPE and world.tactic and not (foe.mind is Mind and (foe.mind as Mind).broken) and not Power.dark(world)


static func factor(world: World, foe: Body.Foe) -> float:
	if foe.type != TYPE:
		return 1.0
	if shielded(world, foe):
		return 0.0
	return OPEN if foe.mind is Mind and foe.mind.state == &"dazed" else 1.0


## La capacité que sa console tient coupée, ou rien.
static func locked(world: World) -> StringName:
	if not world.tactic or Power.dark(world):
		return &""
	for foe in world.foes:
		if foe.type == TYPE and foe.hp > 0.0 and foe.mind is Mind:
			var mind: Mind = foe.mind
			if not mind.broken and mind.lock_state == &"hold":
				return mind.choice
	return &""


static func _rearm(world: World, many: bool) -> void:
	var dead := world._covers.filter(func(c: Body) -> bool: return c.sort == Power.SORT and c.hp <= 0.0)
	if dead.is_empty():
		return
	for box: Body in (dead if many else [dead[0]]):
		box.hp = box.max_hp
		if box not in world.cover:
			world.cover.append(box)
		world.events.append({type = &"rearm", pos = box.pos.copy()})


static func _live_fuse(world: World) -> bool:
	return world.cover.any(func(c: Body) -> bool: return c.sort == Power.SORT and c.hp > 0.0)


static func update(world: World, foe: Body.Foe, dt: float) -> void:
	var mind := mind_of(world, foe)
	foe.halted = true
	foe.sheltered = false
	if not mind.broken and foe.hp <= foe.max_hp * HALF:
		mind.broken = true
		mind.strikes.clear()
		mind.state = &"walk"
		mind.rearm = REARM_LATE
		if world.target_id < 0:
			world.target_id = foe.id
		world.events.append({type = &"glass_break", foe = foe, pos = foe.pos.copy()})
	if mind.broken:
		_fight(world, foe, mind, dt)
	else:
		_console(world, foe, mind, dt)
		_arms(world, mind, dt)
		# Vitre levée, inutile de le viser.
		if world.target_id == foe.id and not Power.dark(world):
			world.target_id = -1
	if Power.dark(world):
		return
	if mind.broken or not _live_fuse(world):
		mind.rearm -= dt
		if mind.rearm <= 0.0:
			_rearm(world, not mind.broken)
			mind.rearm = REARM_LATE if mind.broken else REARM


static func _console(world: World, foe: Body.Foe, mind: Mind, dt: float) -> void:
	if Power.dark(world):
		# La coupure rend tout : la console repart de zéro au retour du courant.
		mind.lock_state = &"rest"
		mind.lock_left = LOCK.rest
		mind.choice = &""
		return
	mind.lock_left -= dt
	if mind.lock_left > 0.0:
		return
	match mind.lock_state:
		&"rest":
			var options: Array[StringName] = [ROLL, SPECIAL]
			if world.carried.size() > 1:
				options.insert(0, world.weapon)
			mind.choice = options[mind.turn % options.size()]
			mind.turn += 1
			mind.lock_state = &"warn"
			mind.lock_left = LOCK.warn
			world.events.append({type = &"lock_warn", what = mind.choice, foe = foe})
		&"warn":
			mind.lock_state = &"hold"
			mind.lock_left = LOCK.hold
			world.events.append({type = &"locked", what = mind.choice, foe = foe})
			if world.weapon == mind.choice:
				world.swap()
		_:
			mind.lock_state = &"rest"
			mind.lock_left = LOCK.rest
			mind.choice = &""


## Les bras sur rails : un cercle au sol, puis la frappe. Sortir du cercle ou rouler.
static func _arms(world: World, mind: Mind, dt: float) -> void:
	if Power.dark(world):
		mind.strikes.clear()
		mind.strike_wait = ARM.first
		return
	for strike: Dictionary in mind.strikes.duplicate():
		strike.left -= dt
		if strike.left > 0.0:
			continue
		mind.strikes.erase(strike)
		var hit := Footing.metres(world.hero.pos).distance_to(strike.at) <= float(ARM.radius)
		world.events.append({type = &"arm_hit", at = strike.at, hit = hit})
		if hit:
			world._damage_hero(world.config.enemy_damage * ARM.harm)
	mind.strike_wait -= dt
	if mind.strike_wait <= 0.0:
		mind.strike_wait = ARM.every
		mind.strikes.append({at = Footing.metres(world.hero.pos), left = float(ARM.lead)})
		world.events.append({type = &"arm_aim", at = mind.strikes[-1].at})


static func _fight(world: World, foe: Body.Foe, mind: Mind, dt: float) -> void:
	var me := Footing.metres(foe.pos)
	var hero := world.dark_mark if Power.dark(world) else Footing.metres(world.hero.pos)
	mind.left -= dt
	foe.halted = false
	match mind.state:
		&"walk":
			if me.distance_to(hero) <= float(PUNCH.reach):
				mind.state = &"aim"
				mind.punch_at = hero
				foe.telegraph = Skirmish.lead(world, PUNCH.lead)
			else:
				Skirmish._walk(world, foe, hero + (me - hero).normalized() * float(PUNCH.reach) * .7, PACE, dt)
		&"aim":
			foe.halted = true
			Skirmish._stop(foe)
			foe.telegraph = maxf(0.0, foe.telegraph - dt)
			if foe.telegraph <= 0.0:
				var hit := Footing.metres(world.hero.pos).distance_to(mind.punch_at) <= float(PUNCH.radius)
				foe.fired_at = world.time
				world.events.append({type = &"punch", foe = foe, at = mind.punch_at, hit = hit})
				if hit:
					world._damage_hero(world.config.enemy_damage * PUNCH.harm)
				var blind := Power.dark(world) and not hit
				mind.state = &"dazed" if blind else &"rest"
				mind.left = PUNCH.dazed if blind else PUNCH.rest
		_:
			foe.halted = true
			Skirmish._stop(foe)
			if mind.left <= 0.0:
				mind.state = &"walk"
