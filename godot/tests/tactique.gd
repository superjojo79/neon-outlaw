extends SceneTree
## Prototype du combat tactique : cible choisie, abris, barils, munitions, ennemis.
##   godot --headless --path . -s tests/tactique.gd

var _checks := 0
var _failures := 0


func _initialize() -> void:
	_target()
	_barrels()
	_covers()
	_arms()
	_dodges()
	_foes()
	_elsewhere()
	print("TACTIQUE %d vérifications, %d échecs" % [_checks, _failures])
	quit(1 if _failures else 0)


func _ok(good: bool, label: String) -> void:
	_checks += 1
	if not good:
		_failures += 1
		print("ÉCHEC ", label)


func _world(source := 5, alone := false) -> World:
	var blueprint := Blueprint.open("res://niveaux/essai-tactique.json")
	_ok(blueprint.errors.is_empty(), "arène lisible : %s" % "\n".join(blueprint.errors))
	var world := World.new(blueprint.level, source)
	world.fitted = true
	world.equip(&"revolver")
	world.carried.assign(Level.WEAPONS.keys())
	if alone:
		world.to_spawn = 1
		world._spawn_timer = -INF      # personne n'arrive
	return world


func _put(world: World, type: StringName, at: Vector2, hp := 40.0) -> Body.Foe:
	var foe := Body.Foe.new()
	world._enlist(foe, &"enemy", Skirmish.spot(at), World.FOES[type].radius, hp)
	foe.type = type
	foe.speed = 1.0
	foe.origin_x = foe.pos.x
	world.foes.append(foe)
	return foe


func _still(foe: Body.Foe) -> void:
	foe.mind = Skirmish.Mind.new()
	(foe.mind as Skirmish.Mind).state = &"rest"
	(foe.mind as Skirmish.Mind).left = INF


func _run(world: World, seconds: float) -> void:
	for i in int(seconds * 60.0):
		world.step()


func _target() -> void:
	var kept := [Skirmish.on_fall, Skirmish.on_swap]
	for fall: StringName in [&"stop", &"next"]:
		for change: StringName in [&"stop", &"keep"]:
			Skirmish.on_fall = fall
			Skirmish.on_swap = change
			var world := _world(5, true)
			world.cover.clear()
			var hero := Footing.metres(world.hero.pos)
			var one := _put(world, &"bandit", hero + Vector2(-1.0, -8.0))
			var two := _put(world, &"bandit", hero + Vector2(1.0, -11.0), 4000.0)
			_still(one)
			_still(two)
			_run(world, 1.0)
			_ok(world._shots_fired == 0, "sans cible il ne tire pas")
			world.select_target(one.id)
			_run(world, 2.5)
			_ok(one.hp <= 0.0, "la cible choisie tombe")
			_ok(world.aimed_foe() == (two if fall == &"next" else null), "à la chute : %s" % fall)
			world.select_target(two.id)
			world.swap()
			_ok(world.aimed_foe() == (two if change == &"keep" else null), "au changement d'arme : %s" % change)
	Skirmish.on_fall = kept[0]
	Skirmish.on_swap = kept[1]


func _barrels() -> void:
	var world := _world(5, true)
	var barrels := world.cover.filter(func(c: Body) -> bool: return c.sort == &"barrel")
	_ok(barrels.size() == 3, "trois barils")
	var barrel: Body = barrels[2]
	for c: Body in world.cover.duplicate():
		if c != barrel:
			world.cover.erase(c)
	var at := Footing.metres(barrel.pos)
	var near := _put(world, &"bandit", at + Vector2(-1.2, -.6))
	var far := _put(world, &"bandit", at + Vector2(-4.5, -4.0))
	_still(near)
	_still(far)
	world.designate(Vec.new(Yard.project(barrel.pos).x, Yard.project(barrel.pos).y - 10.0))
	_ok(world.aimed_barrel() == barrel, "un baril se désigne au doigt")
	var hero := world.hero.hp
	_run(world, 2.0)
	_ok(not world.cover.has(barrel) and near.hp <= 0.0, "le baril saute et tue à côté")
	_ok(far.hp == 40.0, "pas au loin")
	_ok(world.hero.hp == hero, "Vesper à distance est indemne")
	_ok(world.aimed_foe() == null, "baril sauté : plus de cible")
	world = _world(5, true)
	Skirmish.burst(world, Vec.new(world.hero.pos.x + 30.0, world.hero.pos.y))
	_ok(world.hero.hp < 80.0, "le baril blesse Vesper tout près")
	world = _world(5, true)
	var one: Body = world.cover.filter(func(c: Body) -> bool: return c.sort == &"barrel")[0]
	var other := Body.new()
	other.sort = &"barrel"
	other.base = one.base
	other.boxes = one.boxes
	world._enlist(other, &"cover", Vec.new(one.pos.x + 80.0, one.pos.y), 23.0, 20.0)
	world.cover.append(other)
	world._damage_cover(one, 99.0)
	world.step()
	_ok(world.cover.has(other) or world._fuses.size() == 1, "réaction en chaîne retardée")
	_run(world, .4)
	_ok(not world.cover.has(other), "réaction en chaîne")


func _covers() -> void:
	# Vesper colle à une caisse : elle encaisse, il tire par-dessus, elle finit par céder.
	var world := _world(5, true)
	var crate: Body = world.cover[8]
	for c: Body in world.cover.duplicate():
		if c != crate:
			world.cover.erase(c)
	world.hero.pos = Skirmish.spot(Footing.metres(crate.pos) + Vector2(0.0, .4))
	_ok(Skirmish.shelter(world) == crate, "Vesper à l'abri")
	var foe := _put(world, &"bandit", Footing.metres(world.hero.pos) + Vector2(0.0, -11.0), 90.0)
	_still(foe)
	world.select_target(foe.id)
	_run(world, 1.5)
	_ok(foe.hp < 90.0 and crate.hp == crate.max_hp, "il tire par-dessus son abri")
	foe.max_hp = 1e6
	foe.hp = 1e6
	foe.mind = null
	world.target_id = -1
	var seconds := 0
	while world.cover.has(crate) and seconds < 120:
		_run(world, 1.0)
		seconds += 1
		if seconds == 6:
			_ok(world.hero.hp >= 60.0, "l'abri protège d'abord : %.0f PV" % world.hero.hp)
	_ok(seconds < 120, "l'abri de Vesper finit par céder")
	print("  abri de Vesper seul face à un bandit : cède en %d s, Vesper %.0f PV" % [seconds, world.hero.hp])


func _arms() -> void:
	var world := _world(5, true)
	world.cover.clear()
	var foe := _put(world, &"bandit", Footing.metres(world.hero.pos) + Vector2(0.0, -8.0), 1e6)
	_still(foe)
	world.select_target(foe.id)
	_run(world, 60.0)
	_ok(world.weapon == &"revolver" and not world.ammo.dry(&"revolver") and world._shots_fired > 100, "le revolver n'est jamais à sec")
	Skirmish.on_swap = &"keep"
	world.swap()
	var arm := world.weapon
	_run(world, 90.0)
	_ok(world.ammo.dry(arm) and world.weapon == &"revolver", "à sec, il reprend le revolver")
	_ok(world.aimed_foe() == foe, "sans perdre sa cible")
	Skirmish.on_swap = &"stop"
	var best := {}
	for type: StringName in Skirmish.MINDS:
		for id: StringName in Skirmish.AMMO:
			_ok(Skirmish.wound(type, id) >= .5, "aucun ennemi invulnérable")


func _dodges() -> void:
	# Balayage et toucher ne se confondent jamais : 12 au plus pour l'un, 30 au moins pour l'autre.
	for x in range(-60, 61, 3):
		for y in range(-60, 61, 3):
			var way := Vector2(x, y)
			var side := Skirmish.swipe(way, 120)
			_ok(not (side and way.length() <= 12.0), "toucher pris pour un balayage %s" % way)
			_ok(side == 0 or side == signi(x) and absi(x) > absi(y), "sens du balayage %s" % way)
	_ok(Skirmish.swipe(Vector2(35, 5), 120) == 1 and Skirmish.swipe(Vector2(-35, 5), 120) == -1, "balayages francs")
	_ok(Skirmish.swipe(Vector2(35, 5), 900) == 0 and Skirmish.swipe(Vector2(20, 60), 120) == 0, "ni lent, ni vertical")

	# À découvert : roulade, sans tir, cible gardée, protégée une fois sur deux.
	var world := _world(5, true)
	world.cover.clear()
	var foe := _put(world, &"bandit", Footing.metres(world.hero.pos) + Vector2(0.0, -9.0), 1e6)
	_still(foe)
	world.select_target(foe.id)
	_run(world, .5)
	for guarded: bool in [true, false]:
		var from := world.hero.pos.x
		var fired := world._shots_fired
		var hp := world.hero.hp
		_ok(world.dodge(1 if guarded else -1) and world.dodge_kind == &"roll", "roulade à découvert")
		_ok((world.guard_left > 0.0) == guarded, "protection : %s" % guarded)
		_ok(not world.dodge(1), "pas deux à la fois")
		world._damage_hero(10.0)
		_ok((world.hero.hp == hp) == guarded, "coup reçu, protégé : %s" % guarded)
		while world.dodge_left > World.STEP * 1.5:
			world.step()
		var held := world._shots_fired
		world.step()
		world.step()
		_ok(held == fired, "la roulade interdit le tir")
		_ok(absf(absf(world.hero.pos.x - from) * Footing.X - 2.1) < .05, "distance de la roulade")
		_ok(world.aimed_foe() == foe, "cible gardée")
		_run(world, .3)
	_run(world, 3.0)
	_ok(world.guard_wait == 0.0 and world.dodge(1) and world.guard_left > 0.0, "la protection revient")

	# Un abri de ce côté : glissade jusqu'à lui, tir permis, silhouette basse.
	world = _world(5, true)
	var crate: Body = world.cover[8]
	for c: Body in world.cover.duplicate():
		if c != crate:
			world.cover.erase(c)
	world.hero.pos = Skirmish.spot(Footing.metres(crate.pos) + Vector2(2.4, 1.0))
	foe = _put(world, &"bandit", Footing.metres(world.hero.pos) + Vector2(0.0, -10.0), 1e6)
	_still(foe)
	world.select_target(foe.id)
	_run(world, .5)
	var fired := world._shots_fired
	_ok(world.dodge(-1) and world.dodge_kind == &"slide", "glissade vers l'abri")
	_ok(world.guard_left == 0.0, "la glissade ne protège pas")
	while world.dodge_left > 0.0:
		world.step()
	_ok(world._shots_fired > fired, "la glissade permet le tir")
	_ok(Skirmish.shelter(world) == crate, "il finit à couvert")
	var hits := {}
	for kind: StringName in [&"", &"slide"]:
		hits[kind] = 0
		for i in 60:
			world = _world(5, true)
			world.cover.clear()
			var shooter := _put(world, &"bandit", Footing.metres(world.hero.pos) + Vector2(-1.5 + i * .05, -10.0))
			_still(shooter)
			world._fire_foe(shooter)
			# Une glissade de 1,5 m en .25 s, commencée à tout moment du vol de la balle.
			for turn in 150:
				if turn == i and kind:
					world.dodge_kind = kind
					world.dodge_left = .25
					world.dodge_time = .25
					world._dodge_road = Vector2(1.5, 0.0)
				world.step()
			hits[kind] += int(world.hero.hp < 100.0)
	_ok(hits[&"slide"] < hits[&""], "bas, il est plus dur à toucher : %s" % hits)
	print("  balles reçues sur 60 : debout %d, en glissade %d" % [hits[&""], hits[&"slide"]])
	_ok(not World.new(Level.STATION).dodge(1), "pas d'esquive hors du prototype")


## Des parties entières, Vesper immobile ou mobile : règles tenues du début à la fin.
func _foes() -> void:
	var longest := 0.0
	var shelters := 0
	var fired := 0
	for source in 12:
		var world := _world(source)
		var stay := {}
		var most := 0
		var inside := 0
		for i in 60 * 60:
			world.hero.hp = 100.0
			if source % 2:
				world.follow_target(Vec.new(200.0 + 150.0 * sin(world.time * .8), world.hero.pos.y))
			world.step()
			var walls := Footing.walls(world.cover, Vector2(.1, .1))
			most = maxi(most, world.foes.filter(func(f: Body.Foe) -> bool: return f.telegraph > 0.0).size())
			for foe in world.foes:
				if foe.fired_at == world.time:
					fired += 1
				if Footing.blocked(Footing.metres(foe.pos), walls):
					inside += 1
				if foe.sheltered:
					shelters += 1
					stay[foe.id] = stay.get(foe.id, 0.0) + World.STEP
					longest = maxf(longest, stay[foe.id])
				else:
					stay[foe.id] = 0.0
		_ok(most <= Skirmish.SHOOTERS, "jamais plus de %d tireurs : %d" % [Skirmish.SHOOTERS, most])
		_ok(inside == 0, "personne dans un couvert, partie %d : %d" % [source, inside])
		_ok(world.foes.size() >= 1, "ils restent en jeu")
	_ok(shelters > 0, "ils se mettent à l'abri")
	_ok(fired > 100, "ils tirent : %d" % fired)
	_ok(longest < 3.0, "personne ne reste terré : %.1f s" % longest)
	print("  12 minutes : %d tirs ennemis, abri le plus long %.1f s, %.0f s à l'abri" % [fired, longest, shelters / 60.0])


func _elsewhere() -> void:
	for path: String in ["gare-neons", "gare-triage", "gare-depot", "saloon-couvre-feu"]:
		_ok(not World.new(Blueprint.open("res://niveaux/%s.json" % path).level).tactic, "campagne inchangée : " + path)
