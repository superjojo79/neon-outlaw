class_name Drone
extends RefCounted
## Drone chercheur de chaleur. Il plane au loin et promène un cercle de lumière qui suit Vesper. Tant que
## Vesper reste dedans, la visée se charge ; pleine, il tire. Sortir du cercle la vide. On l'abat comme un
## autre ennemi. Dans la mine, la chaleur des armes accélère la charge et la vapeur l'empêche (voir Heat).
## Distances en mètres, durées en secondes.

const TYPE := &"drone"
const HEALTH := 1.0
const PACE := 2.4            # vol
const TRACK := 1.5           # vitesse du cercle au sol, plus lente que Vesper
const RADIUS := 1.1
const CHARGE := 2.1          # temps dans le cercle avant le tir
const COOL := 3.0            # après un tir
const HARM := 1.3            # en multiple des dégâts ennemis du niveau
const AWAY := Vector2(7.0, 11.0)   # recul devant Vesper : au plus près, au plus loin


class Mind extends Skirmish.Mind:
	var mark := Vector2.INF   # centre du cercle au sol
	var lock := 0.0           # charge, de 0 à 1
	var cool := 1.2
	var drift := 1.0


static func enter(world: World, foe: Body.Foe) -> void:
	var mind := mind_of(foe)
	var me := Footing.metres(foe.pos)
	mind.mark = Vector2(me.x, maxf(me.y, Footing.metres(world.hero.pos).y - 4.0))   # le cercle tombe près de lui, sans le prendre
	mind.goal = me


static func mind_of(foe: Body.Foe) -> Mind:
	if not foe.mind is Mind:
		var mind := Mind.new()
		foe.mind = mind
		foe.fire_in = INF
	return foe.mind


static func update(world: World, foe: Body.Foe, dt: float) -> void:
	var mind := mind_of(foe)
	var me := Footing.metres(foe.pos)
	var hero := Footing.metres(world.hero.pos)
	var middle := Skirmish._middle(world)
	if not mind.mark.is_finite():
		enter(world, foe)
	mind.left -= dt
	if mind.left <= 0.0:
		mind.left = world._rng.between(1.6, 3.0)
		mind.goal = Vector2(middle + world._rng.between(-2.0, 2.0), hero.y - world._rng.between(AWAY.x, AWAY.y))
	var to := Vector2(mind.goal.x, clampf(mind.goal.y, 1.0, maxf(1.0, hero.y - AWAY.x)))
	var next := me.move_toward(to, PACE * dt)
	foe.vel.x = (next.x - me.x) / maxf(dt, .001) / Footing.X
	foe.vel.y = (next.y - me.y) / maxf(dt, .001) / Footing.Y
	foe.pos = Skirmish.spot(next)
	foe.halted = false
	mind.peek = next
	if mind.cool > 0.0:
		mind.cool -= dt
		mind.lock = 0.0
		mind.mark = mind.mark.move_toward(hero, TRACK * dt)
		return
	mind.mark = mind.mark.move_toward(world.dark_mark if Power.dark(world) else hero, TRACK * dt)
	var hidden := Heat.steamed(world) or Power.dark(world)
	if not hidden and hero.distance_to(mind.mark) < RADIUS:
		mind.lock = minf(1.0, mind.lock + dt / (CHARGE * world.foe_haste) * (1.0 + world.heat))
	else:
		mind.lock = maxf(0.0, mind.lock - dt / CHARGE * (3.0 if hidden else 1.5))
	if mind.lock >= 1.0:
		mind.lock = 0.0
		mind.cool = COOL
		foe.fired_at = world.time
		world.events.append({type = &"drone_strike", foe = foe, pos = Skirmish.spot(mind.mark)})
		if hero.distance_to(mind.mark) < RADIUS:
			world._damage_hero(world.config.enemy_damage * HARM)
