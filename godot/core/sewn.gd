class_name Sewn
extends RefCounted
## Arc 4 : les Recousus. Un garde piloté par un boîtier dans le dos. Abattu en pleine lumière, il tombe comme
## un autre. Touché dans le noir, c'est le boîtier qui casse : libéré, il se retourne contre les gardes pendant
## `TIME` secondes, puis s'en va. Libérer rapporte plus que tuer. Composition : « sewn » ; en jeu, un bandit
## marqué `sewn`. Durées en secondes.

const TYPE := &"sewn"
const BODY := &"bandit"     # corps, tailles et règles de déplacement
const TIME := 7.0
const EVERY := 1.1          # un tir toutes les…
const HARM := .35           # part de la vie d'un garde par tir
const BOUNTY := 2           # crédits, en multiple d'un bandit


static func body(type: StringName) -> StringName:
	return BODY if type == TYPE else type


## Le coup qui aurait dû le blesser le libère. Faux s'il n'y a pas lieu.
static func release(world: World, foe: Body.Foe) -> bool:
	if not foe.sewn or foe.freed > 0.0 or not Power.dark(world):
		return false
	foe.freed = TIME
	foe.fire_in = .6
	foe.telegraph = 0.0
	foe.vel = Vec.new()
	world.kills += 1
	world.score += foe.score
	world.xp += foe.xp
	world.credits += int(World.FOES[BODY].credits) * BOUNTY
	world.ammo.gain()
	world.finish.killed(world, foe)
	if world.target_id == foe.id:
		world.target_id = -1
	world.events.append({type = &"freed", foe = foe})
	return true


static func update(world: World, foe: Body.Foe, dt: float) -> void:
	foe.freed -= dt
	foe.halted = true
	foe.fire_in -= dt
	if foe.freed <= 0.0:
		foe.freed = 0.0
		foe.hp = 0.0      # il s'en va : ni butin ni prime de plus
		world.events.append({type = &"freed_gone", foe = foe, pos = foe.pos.copy()})
		return
	if foe.fire_in > 0.0:
		return
	var me := Footing.metres(foe.pos)
	var near: Body.Foe = null
	for other in world.foes:
		if other.freed <= 0.0 and world._selectable(other) and (not near or me.distance_to(Footing.metres(other.pos)) < me.distance_to(Footing.metres(near.pos))):
			near = other
	if not near:
		return
	foe.fire_in = EVERY
	foe.fired_at = world.time
	world.events.append({type = &"ally_shot", foe = foe, target = near})
	world._damage_foe(near, near.max_hp * HARM)
