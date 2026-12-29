class_name Tomb
extends RefCounted
## Quête « La tombe » : des pilleurs foncent sur la tombe sans tirer. Chacun qui la touche l'abîme ; au
## troisième, la mission est perdue. Composition : « raider » ; en jeu, un bandit marqué `raider`.

const TYPE := &"raider"
const BODY := &"bandit"
const SORT := &"grave"
const PACE := 3.2
const TOUCH := 1.1       # mètres


static func body(type: StringName) -> StringName:
	return BODY if type == TYPE else type


static func grave(world: World) -> Body:
	for c in world.cover:
		if c.sort == SORT and c.hp > 0.0:
			return c
	return null


static func update(world: World, foe: Body.Foe, dt: float) -> void:
	var stone := grave(world)
	if not stone:
		return
	foe.halted = false
	foe.sheltered = false
	var me := Footing.metres(foe.pos)
	var at := Footing.metres(stone.pos)
	if me.distance_to(at) <= TOUCH + Footing.half(BODY).x:
		foe.hp = 0.0
		stone.hp = maxf(0.0, stone.hp - 1.0)
		stone.impact_at = world.time
		world.events.append({type = &"grave_hit", pos = stone.pos.copy(), fallen = stone.hp <= 0.0})
		if stone.hp <= 0.0:
			world.civil_lost = true
		return
	Skirmish._walk(world, foe, at + (me - at).normalized() * TOUCH, PACE, dt)
