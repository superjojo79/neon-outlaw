class_name Gas
extends RefCounted
## Grenade à gaz du bandit au masque, dans le combat tactique seulement. Il ne la lance que sur un Vesper
## à l'abri ; le point de chute est marqué dès le geste. Dans le nuage, Vesper tousse : il ne peut plus se
## baisser et perd des PV jusqu'à ce qu'il en sorte. Distances en mètres, durées en secondes.

const TYPE := &"masked"
const LEAD := .9          # bras levé, point de chute marqué
const FLIGHT := .9        # en l'air
const LIFE := 3.5         # le nuage reste
const RADIUS := 1.7
const GRACE := .6         # le temps de sortir avant la première quinte
const TICK := .5
const HARM := 3.0         # PV par quinte, soit 6 par seconde
const WAIT := 10.0        # entre deux grenades, tous lanceurs confondus
const SEEN := 1.0         # Vesper doit être resté à l'abri ce temps-là
const REACH := Vector2(4.0, 22.0)


class Can:
	var from: Vector2
	var at: Vector2
	var cloud := false
	var left := 0.0
	var next := 0.0


class State:
	var cans: Array[Can] = []
	var ready_at := 0.0
	var hidden := 0.0     # depuis combien de temps Vesper est à l'abri


## Vaut-il mieux lancer que tirer ?
static func wants(world: World, foe: Body.Foe) -> bool:
	var gas: State = world.gas
	if foe.type != TYPE or world.time < gas.ready_at or gas.hidden < SEEN or not gas.cans.is_empty():
		return false
	var far := Footing.metres(foe.pos).distance_to(Footing.metres(world.hero.pos))
	return far > REACH.x and far < REACH.y


static func begin(world: World) -> void:
	world.gas.ready_at = world.time + WAIT


static func throw(world: World, foe: Body.Foe, at: Vector2) -> void:
	var can := Can.new()
	can.from = Footing.metres(foe.pos)
	can.at = at
	can.left = FLIGHT
	world.gas.cans.append(can)
	world.events.append({type = &"gas_throw", foe = foe})


static func inside(world: World) -> bool:
	var me := Footing.metres(world.hero.pos)
	return world.gas.cans.any(func(c: Can) -> bool: return c.cloud and me.distance_to(c.at) < RADIUS)


static func update(world: World, dt: float) -> void:
	var gas: State = world.gas
	gas.hidden = gas.hidden + dt if Skirmish.shelter(world) else 0.0
	for can: Can in gas.cans.duplicate():
		can.left -= dt
		if not can.cloud:
			if can.left <= 0.0:
				can.cloud = true
				can.left = LIFE
				can.next = world.time + GRACE
				world.events.append({type = &"gas_burst", pos = Skirmish.spot(can.at)})
			continue
		if can.left <= 0.0:
			gas.cans.erase(can)
		elif world.time >= can.next and world.hero.hp > 0.0 and Footing.metres(world.hero.pos).distance_to(can.at) < RADIUS:
			can.next = world.time + TICK
			world._damage_hero(HARM + world.hero_armor)
