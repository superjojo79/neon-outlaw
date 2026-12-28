class_name Tension
extends RefCounted
## Pression du combat en trois paliers musicaux, d'après src/audio/tension.ts.

const RISE := [3, 5]
# Un seuil différent pour redescendre évite les allers-retours entre deux tirs.
const MARGIN := 2
const CALM := 4.0

var level := 0
var _calm := -1.0


func reset() -> void:
	level = 0
	_calm = -1.0


func update(pressure: int, now: float) -> int:
	var wanted := 2 if pressure >= RISE[1] else 1 if pressure >= RISE[0] else 0
	if wanted > level:
		level = wanted
		_calm = -1.0
	elif level == 0 or pressure > RISE[level - 1] - MARGIN:
		_calm = -1.0
	elif _calm < 0.0:
		_calm = now
	elif now - _calm >= CALM:
		level -= 1
		_calm = -1.0
	return level


## Danger autour de Vesper, comme la boucle de src/main.ts.
static func pressure(world: World) -> int:
	var hero := world.hero
	var sum := 2 if hero.hp <= hero.max_hp * .35 else 0
	var seen := 0
	for foe in world.foes:
		if foe.pos.y > 0.0:
			seen += 1
			if foe.kind == &"boss":
				sum += 3
	for shot in world.foe_shots:
		if absf(shot.pos.x - hero.pos.x) < 100.0 and absf(shot.pos.y - hero.pos.y) < 160.0:
			sum += 1
	sum += 2 if seen >= 6 else 0
	return maxi(sum, RISE[1]) if Skirmish.danger(world) else sum
