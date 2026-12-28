class_name Heat
extends RefCounted
## La mine : tirer sans pause chauffe l'arme (elle rougeoie, sans jauge de plus). Chaud, Vesper attire les
## drones : leur visée charge jusqu'à deux fois plus vite, et au rouge un drone de renfort descend. La
## vapeur le refroidit et le cache : visées de drone perdues, tirs ennemis plus longs à préparer.

const PER_SHOT := {&"revolver": .11, &"dual": .07, &"shotgun": .18, &"carbine": .2}
const COOL := .22            # par seconde
const STEAMED := 3.0         # refroidissement dans la vapeur, en multiple
const BLIND := 1.4           # visées ennemies plus longues quand Vesper est dans la vapeur
const CALL := {at = .99, every = 12.0, most = 1}   # renfort


static func on(world: World) -> bool:
	return world.tactic and world.config.get("heat", false)


static func steamed(world: World) -> bool:
	var me := Footing.metres(world.hero.pos)
	return world.config.get("steam", []).any(func(s: Vector3) -> bool: return me.distance_to(Vector2(s.x, s.y)) < s.z)


static func fired(world: World, weapon: StringName) -> void:
	if on(world):
		world.heat = minf(1.0, world.heat + float(PER_SHOT.get(weapon, .1)))


static func update(world: World, dt: float) -> void:
	if not on(world):
		return
	var cool := COOL * (STEAMED if steamed(world) else 1.0)
	world.heat = maxf(0.0, world.heat - cool * dt)
	if world.heat >= CALL.at and world.time >= world.heat_call and world.foes.filter(func(f: Body.Foe) -> bool: return f.hp > 0.0 and f.type == Drone.TYPE).size() <= int(CALL.most):
		if Skirmish.announce(world, Drone.TYPE):
			world.heat_call = world.time + float(CALL.every)
			world.events.append({type = &"heat_call"})
