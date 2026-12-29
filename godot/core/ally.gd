class_name Ally
extends RefCounted
## Arc 5 : Jonas, perché au fond quand Vesper lui a pardonné. Toutes les `EVERY` secondes il marque un
## ennemi, puis l'abat. Jamais un chef. Secondes.

const EVERY := 12.0
const FIRST := 6.0
const LEAD := 1.0
const POWER := 2.0       # en multiple de la vie d'un garde du lieu


class State:
	var wait := FIRST
	var mark := -1


static func update(world: World, dt: float) -> void:
	if not world.config.get("ally", false):
		return
	var state: State = world.ally
	state.wait -= dt
	var foe: Body.Foe = null
	for other in world.foes:
		if other.id == state.mark and other.hp > 0.0:
			foe = other
	if state.mark >= 0 and not foe:
		state.mark = -1
		state.wait = EVERY * .5
		return
	if state.wait > 0.0:
		return
	if foe:
		state.mark = -1
		state.wait = EVERY
		world.events.append({type = &"jonas_shot", foe = foe, pos = foe.pos.copy()})
		world._damage_foe(foe, world.config.enemy_hp * POWER)
		return
	# Le plus proche de Vesper parmi ceux qu'on peut toucher.
	var near := INF
	for other in world.foes:
		var gap := Footing.metres(other.pos).distance_to(Footing.metres(world.hero.pos))
		if world._selectable(other) and other.type not in Skirmish.BOSSES and gap < near:
			near = gap
			foe = other
	if foe:
		state.mark = foe.id
		state.wait = LEAD
		world.events.append({type = &"jonas_aim", foe = foe})
