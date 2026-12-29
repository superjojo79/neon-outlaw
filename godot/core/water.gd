class_name Water
extends RefCounted
## Arc 5 : l'eau. Une citerne sur pieds, qu'on touche comme un transformateur, crève et laisse une nappe.
## On y patauge : tout le monde ralentit. Si un transformateur voisin éclate, il décharge dans la nappe
## avant que le secteur ne s'éteigne : tout ce qui a les pieds dans l'eau est électrocuté, Vesper compris.
## La nappe est alors consommée. Elle éteint aussi les feux du Baron. Mètres et secondes.

const SORT := &"tank"
const RADIUS := 2.6
const LIFE := 14.0
const REACH := 5.0            # du transformateur au bord de la nappe
const HERO_SLOW := .75
const FOE_SLOW := .55
const SHOCK_FOE := 2.0        # en multiple de la vie d'un garde du lieu
const SHOCK_BOSS := .07       # part de la vie d'un chef
const SHOCK_HERO := 1.5       # en multiple des dégâts d'un garde
const STUN := 1.5


class Puddle:
	var at: Vector2
	var left := LIFE
	var born := 0.0


static func burst(world: World, pos: Vec) -> void:
	var puddle := Puddle.new()
	var at := Footing.metres(pos)
	# La citerne est sur un bord : l'eau coule vers le milieu de la rue.
	puddle.at = at + Vector2(clampf(Skirmish._middle(world) - at.x, -1.4, 1.4), .4)
	puddle.born = world.time
	world.puddles.append(puddle)
	world.events.append({type = &"flood", at = puddle.at, pos = pos.copy()})
	Baron.douse(world, puddle)


static func wet(world: World, at: Vector2) -> bool:
	return world.puddles.any(func(p: Puddle) -> bool: return at.distance_to(p.at) < RADIUS)


static func drag(world: World, pos: Vec, slow: float) -> float:
	return slow if not world.puddles.is_empty() and wet(world, Footing.metres(pos)) else 1.0


## Le transformateur en `pos` éclate : il décharge dans les nappes à portée.
static func shock(world: World, pos: Vec) -> void:
	var from := Footing.metres(pos)
	for puddle: Puddle in world.puddles.duplicate():
		if from.distance_to(puddle.at) > RADIUS + REACH:
			continue
		world.puddles.erase(puddle)
		world.events.append({type = &"shock", at = puddle.at, from = pos.copy()})
		for foe: Body.Foe in world.foes.duplicate():
			if foe.hp <= 0.0 or Footing.metres(foe.pos).distance_to(puddle.at) >= RADIUS:
				continue
			var boss := foe.type in Skirmish.BOSSES
			world._damage_foe(foe, foe.max_hp * SHOCK_BOSS if boss else world.config.enemy_hp * SHOCK_FOE)
			if foe.hp > 0.0 and foe.mind is Skirmish.Mind and not boss:
				var mind := foe.mind as Skirmish.Mind
				mind.state = &"rest"
				mind.left = STUN
				foe.telegraph = 0.0
				foe.fire_in = INF
		if Footing.metres(world.hero.pos).distance_to(puddle.at) < RADIUS:
			world._damage_hero(world.config.enemy_damage * SHOCK_HERO)


static func update(world: World, dt: float) -> void:
	for puddle: Puddle in world.puddles.duplicate():
		puddle.left -= dt
		if puddle.left <= 0.0:
			world.puddles.erase(puddle)
