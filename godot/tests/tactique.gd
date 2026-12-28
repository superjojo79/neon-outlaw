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
	_rears()
	_specials()
	_foes()
	_cart()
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
	_run(world, .9)
	_ok(foe.hp < 90.0 and crate.hp == crate.max_hp and world.ducked == 0.0, "il se découvre pour tirer par-dessus son abri")
	foe.hp = 1e6
	world.ammo.clip[&"revolver"] = 6
	world._fire_foe(foe)
	_run(world, 1.2)
	_ok(world.hero.hp < 100.0, "découvert, il peut être touché")
	world.hero.hp = 100.0
	world.ammo.clip[&"revolver"] = 3
	world.ammo.left = 0.0
	world.target_id = -1
	_run(world, .5)
	_ok(world.ducked == 1.0, "sans cible, il se baisse")
	for i in 3:
		world._fire_foe(foe)
		_run(world, 1.2)
	_ok(world.hero.hp == 100.0 and crate.hp < crate.max_hp, "baissé, l'abri encaisse à sa place")
	_ok(world.ammo.clip[&"revolver"] < 6, "être à l'abri ne recharge pas")
	_ok(world.reload() and is_equal_approx(world.ammo.left, Skirmish.AMMO[&"revolver"].reload * Skirmish.COVERED), "au bouton, recharge rapide, plus courte à l'abri")
	_run(world, 1.0)
	_ok(world.ammo.clip[&"revolver"] == 6, "chargeur plein")
	_ok(not world.reload(), "rien à recharger")
	for at: Vector2 in [Vector2(2.6, .2), Vector2(-1.2, 2.2)]:
		var side := _put(world, &"bandit", Footing.metres(world.hero.pos) + at)
		_still(side)
		world.hero.hp = 100.0
		world._fire_foe(side)
		_run(world, .9)
		_ok(world.hero.hp < 100.0, "l'abri ne protège ni du flanc ni du dos : %s" % at)
		world.foes.erase(side)
	world.hero.hp = 100.0
	var here := world.hero.pos.copy()
	for i in 60:
		world.follow_target(Vec.new(here.x + 300.0, here.y))
		world.step()
	_ok(world.ducked == 0.0, "s'éloigner suffit à quitter l'abri")
	world.hero.pos = here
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
	# Recharger sans cesse enraye : à la deuxième recharge précoce, et cette arme seule.
	world = _world(5, true)
	world.cover.clear()
	var ammo := world.ammo
	ammo.clip[&"revolver"] = 5
	_ok(world.reload(), "première recharge précoce permise")
	_run(world, 1.0)
	ammo.clip[&"revolver"] = 5
	_ok(ammo.risky(&"revolver"), "la deuxième est annoncée")
	_ok(not world.reload() and ammo.jam(&"revolver") and not ammo.ready(&"revolver"), "elle enraye")
	world.swap()
	_run(world, .5)
	_ok(ammo.ready(world.weapon), "changer d'arme reste une sortie")
	_run(world, 2.2)
	_ok(not ammo.jam(&"revolver"), "l'enrayage passe, même rangée")
	ammo.clip[world.weapon] = 7
	ammo.hasty.clear()
	_ok(world.reload() and not ammo.hasty.has(world.weapon), "à la moitié, aucun reproche")
	for type: StringName in Skirmish.MINDS:
		for id: StringName in Skirmish.AMMO:
			_ok(Skirmish.wound(type, id) >= .5, "aucun ennemi invulnérable")
	for id: StringName in Skirmish.AMMO:
		ammo = Skirmish.Ammo.new()
		_ok(Skirmish.AMMO[id].reload < Skirmish.AMMO[id].dry and World.SWAP < Skirmish.AMMO[id].dry, "à vide, plus lent ; changer d'arme reste plus rapide")
		while ammo.clip[id] > 0:
			ammo.take(id)
		_ok(ammo.left == Skirmish.AMMO[id].dry, "à vide, recharge automatique lente : %s" % id)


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


## Derrière Vesper : le revolver seul, et les deux camps se touchent vraiment.
func _rears() -> void:
	for x: float in [-1.7, -.9, .9, 1.7]:
		for id: StringName in Skirmish.AMMO:
			var world := _world(5, true)
			world.cover.clear()
			world.weapon = id
			var foe := _put(world, &"bandit", Footing.metres(world.hero.pos) + Vector2(x, 2.0), 1000.0)
			_still(foe)
			world.select_target(foe.id)
			_run(world, 1.5)
			_ok(Skirmish.behind(world, foe), "il est derrière")
			_ok((foe.hp < 1000.0) == (id == &"revolver"), "derrière, au %s, x=%.1f : %.0f PV" % [id, x, foe.hp])
			_ok(world.turned_away() == (id != &"revolver"), "arme incapable signalée")
			world._fire_foe(foe)
			_run(world, 1.5)
			_ok(world.hero.hp < 100.0, "sa balle touche Vesper dans le dos, x=%.1f" % x)


## Des parties entières, Vesper immobile ou mobile : règles tenues du début à la fin.
## Attaque spéciale : jauge commune, un bouton, un effet par arme.
func _specials() -> void:
	var world := _world(5, true)
	world.cover.clear()
	_ok(not world.special(), "jauge vide : rien")
	_run(world, 6.0)
	_ok(absf(world.finish.gauge - 6.0 / Finisher.GAUGE.time) < .01, "elle se remplit lentement avec le temps")
	var at := Footing.metres(world.hero.pos)
	for case: Array in [[&"dual", &"bandit", 9.0, true], [&"carbine", &"bandit", 9.0, false], [&"dual", &"bandit", 4.0, true], [&"shotgun", &"enforcer", 5.0, true], [&"carbine", &"robot", 12.0, true], [&"carbine", &"sniper", 18.0, true], [&"revolver", &"bandit", -1.6, true]]:
		var prey := _put(world, case[1], at - Vector2(0, case[2]))
		_ok(Finisher.suited(world, prey, case[0]) == case[3], "bonne arme : %s" % [case])
		world.weapon = case[0]
		world.finish.gauge = 0.0
		world._damage_foe(prey, 999.0)
		_ok(is_equal_approx(world.finish.gauge, Finisher.GAUGE.kill + (Finisher.GAUGE.suited if case[3] else 0.0)), "la bonne arme remplit plus : %s" % [case])
	# Verdict : trois cibles au plus, ralenti, puis trois coups qui se suivent.
	world = _world(5, true)
	world.cover.clear()
	var foes: Array[Body.Foe] = []
	for i in 5:
		foes.append(_put(world, &"bandit", at + Vector2(-2.0 + i, -8.0 - i)))
		_still(foes[-1])
	var boss := _put(world, &"marshal", at + Vector2(0, -6.0), 1000.0)
	_still(boss)
	world.finish.gauge = 1.0
	world.target_id = foes[4].id
	_ok(world.special() and world.duel_left > 0.0 and world.finish.gauge == 0.0, "le Verdict vide la jauge")
	_ok(not world.swap() and not world.dodge(1), "ni changement d'arme ni esquive pendant le ralenti")
	_ok(world.mark(foes[0]) and world.mark(boss) and world.mark(foes[2]) and not world.mark(foes[1]) or world.marked.size() == 3, "trois cibles au plus")
	var hits := []
	for i in 120:
		world.step()
		for event: Dictionary in world.events:
			if event.type == &"critical":
				hits.append([event.foe.id, i])
	_ok(hits.map(func(h: Array) -> int: return h[0]) == [foes[0].id, boss.id, foes[2].id], "dans l'ordre désigné")
	_ok(hits.size() == 3 and hits[1][1] - hits[0][1] >= 11 and hits[2][1] - hits[0][1] <= 30, "coups séparés mais rapides")
	_ok(foes[0].hp == 0.0 and foes[2].hp == 0.0 and foes[1].hp == 40.0, "seules les cibles tombent")
	_ok(boss.hp >= 1000.0 * (1.0 - Finisher.TOUGH_SHARE) and boss.hp < 1000.0, "un chef n'est jamais tué d'un coup")
	_ok(world.target_id == foes[4].id and not world.finish.busy(), "il reprend sa cible")
	# Souffle : charge visible, puis tout ce qui est proche recule.
	world = _world(5, true)
	world.equip(&"shotgun")
	world.carried.assign(Level.WEAPONS.keys())
	var crates := world.cover.filter(func(c: Body) -> bool: return Footing.metres(c.pos).distance_to(at) < Finisher.BREATH.cover).size()
	var near := _put(world, &"bandit", at + Vector2(.5, -3.0), 1000.0)
	var rear := _put(world, &"bandit", at + Vector2(-.5, 1.2), 1000.0)
	var far := _put(world, &"bandit", at + Vector2(0, -10.0), 1000.0)
	for foe: Body.Foe in [near, rear, far]:
		_still(foe)
	world.finish.gauge = 1.0
	_ok(world.special() and world.duel_left == 0.0, "le Souffle part sans ralenti")
	var all := world.cover.size()
	_run(world, Finisher.BREATH.load - .05)
	_ok(near.hp == 1000.0 and world.finish.loading() > .9, "rien avant la fin de la charge")
	world._fire_foe(near)
	_run(world, .1)
	_ok(near.hp < 1000.0 and rear.hp < 1000.0 and far.hp == 1000.0, "portée courte, tout autour")
	_ok(Footing.metres(near.pos).distance_to(Footing.metres(world.hero.pos)) > 5.0, "il recule")
	_ok(world.foe_shots.is_empty() and crates > 0 and world.cover.size() <= all - crates, "balles effacées, abris brisés : %d" % crates)
	_scope()
	_veteran()
	_aid()
	_snap()
	_distant()
	_sidearm()
	_reach()
	_wheel()
	_volley()
	_shelters()
	# Une balle évitée par la protection de la roulade remplit la jauge, une fois.
	world = _world(5, true)
	world.cover.clear()
	var shooter := _put(world, &"bandit", at + Vector2(0, -8.0), 1e6)
	_still(shooter)
	var best := 0.0
	for wait in range(0, 60, 3):
		world.finish.gauge = 0.0
		world.hero.pos = Skirmish.spot(at)
		world.hero.hp = 100.0
		world.guard_wait = 0.0
		world._dodge_rest = 0.0
		world._fire_foe(shooter)
		for i in wait:
			world.step()
		world.dodge(1)
		_run(world, .7)
		best = maxf(best, world.finish.gauge)
		world.foe_shots.clear()
	_ok(best > Finisher.GAUGE.late and best < Finisher.GAUGE.late * 1.5, "l'esquive tardive rapporte une fois : %.2f" % best)


func _veteran() -> void:
	for hard: bool in [false, true]:
		var world := _world(5, true)
		world.cover.clear()
		world.veteran = hard
		var hp := world.hero.hp
		world._damage_hero(10.0)
		_ok(absf(hp - world.hero.hp - (13.0 if hard else 10.0)) < .01, "Aguerri %s : dégâts %.1f" % [hard, hp - world.hero.hp])
		_ok(absf(Skirmish.lead(world, 1.0) - (.8 if hard else 1.0)) < .001, "Aguerri %s : visée" % hard)


func _scope() -> void:
	for case: Array in [["tête", true, 0.0], ["corps", false, .4], ["chef", true, .85]]:
		var world := _world(5, true)
		world.cover.clear()
		world.weapon = &"carbine"
		var at := Footing.metres(world.hero.pos)
		var prey := _put(world, &"marshal" if case[0] == "chef" else &"sniper", at + Vector2(1.5, -14.0), 100.0)
		_still(prey)
		world.finish.gauge = 1.0
		var place := world.hero.pos.copy()
		_ok(world.special() and world.finish.kind == &"scope" and world.duel_left > 4.0, "la carabine ouvre la lunette")
		_run(world, .5)
		_ok(world.finish.seen(world)[0] == prey and not world.finish.seen(world)[1], "elle s'ouvre sur le corps, pas sur la tête")
		world.follow_target(Vec.new(0.0, 0.0))
		_ok(world.hero.pos.x == place.x and world.hero.pos.y == place.y, "Vesper ne bouge plus")
		var skull := Finisher.head(prey)
		if case[1]:
			world.finish.pull((Vector2(skull.x, skull.y) - world.finish.sight) / Finisher.SCOPE.gain)
			_ok(world.finish.seen(world)[1], "le doigt amène la croix sur la tête")
		world.finish.release = true
		world.step()
		_ok(absf(prey.hp - 100.0 * case[2]) < .01 and world.duel_left == 0.0, "%s : %.0f PV" % [case[0], prey.hp])
		_ok(world.finish.kind == &"echo" and world.finish.echo.sort == (&"head" if case[1] else &"body"), "résultat montré : %s" % world.finish.echo)
		_run(world, Finisher.ECHO.time + .1)
		_ok(not world.finish.busy(), "la vue revient au combat")
	# Un coup manqué dit de quel côté il est passé.
	for case: Array in [[Vector2(-1.2, -.9), "GAUCHE"], [Vector2(1.2, -.9), "DROITE"], [Vector2(0, -2.6), "HAUT"], [Vector2(0, .6), "BAS"]]:
		var world := _world(5, true)
		world.cover.clear()
		world.weapon = &"carbine"
		var prey := _put(world, &"sniper", Footing.metres(world.hero.pos) + Vector2(1.5, -14.0), 100.0)
		_still(prey)
		world.finish.gauge = 1.0
		world.special()
		var feet := Yard.project(prey.pos).to_vector()
		world.finish.sight = feet + (case[0] as Vector2) * Yard.height(feet.y, 1.0)
		world.finish.release = true
		world.finish.update(world, World.STEP)
		_ok(world.finish.kind == &"scope", "lever le doigt dans le vide ne gâche pas le coup")
		world.duel_left = .0
		world.finish.fan(world)
		_ok(prey.hp == 100.0 and world.finish.echo.sort == &"miss" and (world.finish.echo.word as String).ends_with(case[1]), "manqué : %s" % world.finish.echo.word)
	# L'acier arrête la balle, le bois non ; l'acier ne cède jamais.
	for sort: StringName in [&"steel", &"crate"]:
		var world := _world(5, true)
		var wall: Body = world.cover.filter(func(c: Body) -> bool: return c.sort == sort)[0]
		world.cover.assign([wall])
		world.weapon = &"revolver"
		var behind := _put(world, &"bandit", Footing.metres(wall.pos) + Vector2(0.0, -1.6), 40.0)
		_still(behind)
		behind.crouch = 1.0
		world.hero.pos = Skirmish.spot(Vector2(Footing.metres(wall.pos).x, Footing.metres(world.hero.pos).y))
		world.target_id = behind.id
		world.step()
		_ok(world.walled() == (sort == &"steel"), "%s : il retient son tir ou non" % sort)
		_run(world, .8)
		_ok((world.ammo.clip[&"revolver"] == 6) == (sort == &"steel"), "%s : balles gardées ou non" % sort)
		behind.hp = 40.0
		world.shots.clear()
		world.weapon = &"carbine"
		world.finish.gauge = 1.0
		world.special()
		var feet := Yard.project(behind.pos).to_vector()
		world.finish.sight = feet - Vector2(0.0, Yard.height(feet.y, .5))
		_ok(world.finish.seen(world)[2] == (sort == &"steel"), "%s : arrêtée ou non" % sort)
		world.duel_left = .05
		_run(world, .2)
		_ok((behind.hp == 40.0) == (sort == &"steel"), "fin du temps : le coup part (%s)" % sort)
		world._damage_cover(wall, 1e6)
		_ok((wall.hp > 0.0) == (sort == &"steel"), "%s : résistance" % sort)
	# Un ennemi derrière l'acier finit toujours par se montrer : la lunette n'est jamais obligatoire.
	var world := _world(5, true)
	world.cover.assign(world.cover.filter(func(c: Body) -> bool: return c.sort == &"steel"))
	var foe := _put(world, &"bandit", Vector2(Footing.metres(world.hero.pos).x, Footing.metres(world.hero.pos).y - 14.0), 1e6)
	var hidden := 0
	var worst := 0
	for i in 60 * 60:
		world.hero.hp = 100.0
		world.step()
		hidden = hidden + 1 if world._masked(foe) else 0
		worst = maxi(worst, hidden)
	print("  ennemi masqué par l'acier : %.1f s au plus" % (worst / 60.0))
	_ok(worst < 60 * 8, "il ressort de derrière l'acier")
	# Vesper collé derrière l'acier n'y est jamais tranquille, où qu'il se mette.
	for type: StringName in [&"bandit", &"robot", &"enforcer"]:
		for x: float in [-1.0, -.4, .3, 1.0]:
			world = _world(5, true)
			world.cover.assign(world.cover.filter(func(c: Body) -> bool: return c.sort == &"steel"))
			var wall := Footing.metres(world.cover[0].pos)
			world.hero.pos = Skirmish.spot(Vector2(clampf(wall.x + x, .5, 6.3), wall.y + .6))
			_put(world, type, Vector2(wall.x, wall.y - 8.0), 1e6)
			var harm := 0.0
			for i in 60 * 40:
				world.step()
				harm += 100.0 - world.hero.hp
				world.hero.hp = 100.0
			_ok(harm > 0.0, "%s le déloge, x=%.1f" % [type, x])
	# Entre le coffre et le baril voisin, il trouve toujours la sortie.
	world = _world(5, true)
	var stuck := _put(world, &"enforcer", Vector2(4.2516, 9.782), 1e6)
	_still(stuck)
	for i in 60 * 6:
		Skirmish._walk(world, stuck, Vector2(3.0, 16.5), 3.4, World.STEP)
	_ok(Footing.metres(stuck.pos).distance_to(Vector2(3.0, 16.5)) < .1, "il contourne deux couverts serrés : %s" % Footing.metres(stuck.pos))


## Le tireur d'élite serré de près sort son arme de poing : trois balles, sans attendre.
func _sidearm() -> void:
	for gap: float in [5.0, 12.0]:
		var world := _world(3, true)
		world.cover.clear()
		world.hero.hp = 1e6
		world.hero.pos = Skirmish.spot(Vector2(2.9, 12.0 + gap))
		var foe := _put(world, &"sniper", Vector2(2.9, 12.0), 1e6)
		foe.mind = Skirmish.Mind.new()
		foe.fire_in = INF
		var mind: Skirmish.Mind = foe.mind
		mind.state = &"aim"
		mind.left = Skirmish.PATIENCE
		mind.peek = Vector2(2.9, 12.0)
		# Acculé : il vient de rompre le contact et ne peut pas recommencer tout de suite.
		mind.flee_at = INF
		var salvo := 0
		for i in 60 * 3:
			world.step()
			world.hero.hp = 1e6
			if salvo == 0:
				# De si près, les balles touchent dans le pas même du tir : on compte aussi les coups reçus.
				salvo = world.foe_shots.size() + world.events.filter(func(e: Dictionary) -> bool: return e.type == &"hero_hit").size()
		_ok(salvo == (3 if gap < Skirmish.SIDEARM.near else 1), "sniper à %.0f m : %d balle(s)" % [gap, salvo])


## Vesper fonce : l'ennemi tout proche s'arrête et tire vite, au lieu de courir sans répondre.
func _distant() -> void:
	for source in 6:
		var world := _world(source, true)
		world.hero.hp = 1e6
		var foe := _put(world, &"sniper", Vector2(2.9 + source * .3, 4.0), 1e6)
		var advance := 0.0
		var least := INF
		var posts := {}
		var fired := 0
		for i in 60 * 40:
			# Vesper avance jusqu'au milieu, puis fonce.
			var want := 22.0 if i < 60 * 15 else 14.0 if i < 60 * 30 else 5.0
			world.follow_target(Skirmish.spot(Vector2(Footing.metres(world.hero.pos).x, want)))
			var before := Footing.metres(foe.pos).y
			world.step()
			world.hero.hp = 1e6
			var me := Footing.metres(foe.pos)
			advance = maxf(advance, me.y - 4.0)
			if i < 60 * 30:
				least = minf(least, me.distance_to(Footing.metres(world.hero.pos)))
			if foe.fired_at == world.time:
				fired += 1
				posts[Vector2i(me * 1.0)] = true
		_ok(advance < 1.5, "sniper %d : il n'avance pas, %.1f m" % [source, advance])
		_ok(least > 8.0, "sniper %d : il garde ses distances, %.1f m" % [source, least])
		_ok(fired >= 4 and posts.size() >= 2, "sniper %d : %d tirs de %d postes" % [source, fired, posts.size()])


## Où que Vesper se tienne, la vague suivante arrive toujours.
func _reach() -> void:
	for type: StringName in Skirmish.MINDS:
		for y: float in [2.0, 6.0, 9.0, 13.0, 20.0, 25.0]:
			for x: float in [.8, 2.9, 5.0]:
				var world := _world(3, true)
				world.hero.pos = Skirmish.spot(Vector2(x, y))
				world.time = 20.0
				_ok(Skirmish.announce(world, type), "%s arrive, Vesper en (%.1f, %.0f)" % [type, x, y])


## Éventail ouvert : ralenti court, qui ne se renouvelle pas en l'ouvrant et le fermant.
func _wheel() -> void:
	var world := _world(3, true)
	world.browsing = true
	var real := 0.0
	var from := world.time
	while real < 3.0:
		world.step()
		real += World.STEP
	var lost := real - (world.time - from)
	_ok(absf(lost - .7) < .03, "ouvert 3 s : %.2f s gagnées" % lost)
	real = 0.0
	from = world.time
	while real < 10.0:
		world.browsing = fmod(real, .4) < .2
		world.step()
		real += World.STEP
	lost = real - (world.time - from)
	_ok(lost < .7, "ouvert et fermé 10 s : %.2f s gagnées" % lost)
	print("éventail : %.2f s gagnées en 10 s" % lost)


func _snap() -> void:
	for type: StringName in Skirmish.MINDS:
		if Vane.is_vane(type):
			continue      # elle ne s'arrête pas pour tirer d'instinct : son fouet est testé dans vane.gd
		if type in [Drone.TYPE, Veuve.TYPE, Sloane.TYPE]:
			continue      # visée chargée ou annonce de maître : testés dans arc3.gd et sloane.gd
		var world := _world(5, true)
		world.cover.clear()
		var at := Footing.metres(world.hero.pos)
		var foe := _put(world, type, at + Vector2(.4, -3.5), 1e6)
		foe.mind = Skirmish.Mind.new()
		var first := INF
		for i in 60 * 3:
			world.hero.hp = 100.0
			world.step()
			if foe.fired_at == world.time:
				first = minf(first, i * World.STEP)
		# Cole garde la durée de son éventail : un geste de maître se lit.
		var lead: float = Cole.FAN.lead if type == &"marshal" else Skirmish.MINDS[type].lead * Skirmish.SNAP.lead
		_ok(first < lead + .1, "%s répond de près en %.2f s" % [type, first])


## La croix aide près de la tête : elle suit l'ennemi, sans viser à la place du joueur.
func _aid() -> void:
	var world := _world(5, true)
	world.cover.clear()
	world.weapon = &"carbine"
	var at := Footing.metres(world.hero.pos)
	var prey := _put(world, &"bandit", at + Vector2(.5, -14.0), 1e6)
	_still(prey)
	world.finish.gauge = 1.0
	world.special()
	_run(world, 1.5)
	_ok(not world.finish.seen(world)[1], "sans geste, la croix ne va pas seule à la tête")
	var skull := Finisher.head(prey)
	world.finish.sight = Vector2(skull.x + skull.z * 1.3, skull.y)
	_run(world, 1.0)
	_ok(world.finish.seen(world)[1], "tout près de la tête, elle y glisse")
	prey.pos = Skirmish.spot(Footing.metres(prey.pos) + Vector2(.15, 0.0))
	world.step()
	_ok(world.finish.seen(world)[1], "elle suit l'ennemi qui bouge")
	var before := world.finish.sight
	world.finish.pull(Vector2(100, 0))
	_ok(absf(world.finish.sight.x - before.x - 100.0 * Finisher.SCOPE.gain) < .1, "le doigt garde le même pas")
	world.finish.sight = Vector2(Finisher.head(prey).x + 6.0, before.y + 14.0)
	_run(world, 1.0)
	_ok(absf(world.finish.sight.x - Finisher.head(prey).x) < 1.0 and not world.finish.seen(world)[1], "doigt posé : elle se centre sans monter")
	var other := _put(world, &"bandit", at + Vector2(-2.0, -12.0), 1e6)
	_still(other)
	world.finish.turn(world)
	_ok(world.finish.seen(world)[0] == other and not world.finish.seen(world)[1], "un toucher passe à la cible suivante, au buste")
	world.finish.turn(world)
	_ok(world.finish.seen(world)[0] == prey, "puis revient à la première")


func _volley() -> void:
	for case: Array in [[2, -1, 2], [2, 0, 1], [1, -1, 1], [4, -1, 2]]:
		var world := _world(5, true)
		world.cover.clear()
		world.weapon = &"dual"
		var at := Footing.metres(world.hero.pos)
		var foes: Array[Body.Foe] = []
		for i: int in case[0]:
			foes.append(_put(world, &"bandit", at + Vector2(-1.5 + i, -7.0 - i), 1e6))
			_still(foes[-1])
		world.target_id = foes[case[1]].id if case[1] >= 0 else -1
		var clip: int = world.ammo.clip[&"dual"]
		world.finish.gauge = 1.0
		_ok(world.special(), "la Rafale part")
		_run(world, Finisher.VOLLEY.time + .8)
		var hit := foes.filter(func(f: Body.Foe) -> bool: return f.hp < 1e6).size()
		_ok(hit == case[2], "%s : %d touchés" % [case, hit])
		_ok(world.ammo.clip[&"dual"] == clip or case[1] >= 0, "les chargeurs ne se vident pas")
		_ok(not world.finish.busy() and not world.finish.second.is_finite(), "fin de rafale")


## Les abris arrêtent le Verdict : refus lisible, jauge gardée, abri abîmé.
func _shelters() -> void:
	for sort: StringName in [&"crate", &"steel"]:
		var world := _world(5, true)
		world.cover.assign(world.cover.filter(func(c: Body) -> bool: return c.sort == sort).slice(0, 1))
		var wall := world.cover[0]
		var there := Footing.metres(wall.pos)
		var side := 1.0 if there.x < 3.4 else -1.0
		world.weapon = &"revolver"
		world.hero.pos = Skirmish.spot(there + Vector2(1.2 * side, 6.0))
		var hidden := _put(world, &"bandit", there - Vector2(0.0, 1.2), 1e6)
		hidden.crouch = 1.0
		_still(hidden)
		world.finish.gauge = 1.0
		_ok(not world.screen(hidden).is_empty(), "%s : il masque" % sort)
		_ok(not world.special() and world.finish.gauge == 1.0 and world.duel_left == 0.0, "%s : personne à portée, jauge gardée" % sort)
		world.step()
		_ok(world.events.any(func(e: Dictionary) -> bool: return e.type == &"verdict_denied"), "%s : le refus se voit" % sort)
		var bare := _put(world, &"bandit", there + Vector2(3.5 * side, -1.0), 1e6)
		_still(bare)
		_ok(world.special() and not world.mark(hidden) and world.marked.is_empty(), "%s : la cible masquée se refuse" % sort)
		_ok(world.mark(bare), "%s : l'autre se désigne" % sort)
		var hp := wall.hp
		_run(world, 1.5)
		_ok(bare.hp < 1e6 and hidden.hp == 1e6 and wall.hp == hp, "%s : une seule touchée" % sort)
		# Désigné à découvert, il s'abrite avant le coup.
		world.finish.gauge = 1.0
		world.hero.hp = 100.0
		_ok(world.special() and world.mark(bare), "%s : second Verdict" % sort)
		bare.pos = hidden.pos.copy()
		bare.crouch = 1.0
		hidden.hp = 0.0
		world.foes.erase(hidden)
		var life := bare.hp
		hp = wall.hp
		_run(world, 1.5)
		_ok(bare.hp == life, "%s : la balle s'arrête" % sort)
		_ok(wall.hp == hp if sort == &"steel" else wall.hp < hp, "%s : abri abîmé ou intact, %.0f → %.0f" % [sort, hp, wall.hp])
		# Tous abrités pendant le ralenti, sans rien désigner : la jauge revient.
		wall.hp = maxf(wall.hp, 60.0)
		if wall not in world.cover:
			world.cover.append(wall)
		var other := bare.pos.copy()
		bare.pos = Skirmish.spot(there + Vector2(3.5 * side, -1.0))
		world.finish.gauge = 1.0
		_ok(world.special(), "%s : troisième Verdict" % sort)
		bare.pos = other
		for i in 60 * 14:
			if world.duel_left > 0.0:
				world.step()
		_ok(world.finish.gauge > .99 and not world.finish.busy() and bare.hp == life, "%s : jauge rendue, %.2f" % [sort, world.finish.gauge])


func _foes() -> void:
	var longest := 0.0
	var shelters := 0
	var fired := 0
	for source in 12:
		var world := _world(source)
		var stay := {}
		var most := 0
		var usual := 0
		var inside := 0
		for i in 60 * 60:
			world.hero.hp = 100.0
			if source % 2:
				world.follow_target(Vec.new(200.0 + 150.0 * sin(world.time * .8), world.hero.pos.y))
			world.step()
			var walls := Footing.walls(world.cover, Vector2(.1, .1))
			most = maxi(most, world.foes.filter(func(f: Body.Foe) -> bool: return f.telegraph > 0.0).size())
			usual = maxi(usual, world.foes.filter(func(f: Body.Foe) -> bool: return f.telegraph > 0.0 and not (f.mind as Skirmish.Mind).snap).size())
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
		_ok(usual <= Skirmish.SHOOTERS and most <= Skirmish.SNAP.shooters, "jamais plus de %d tireurs, %d de près : %d, %d" % [Skirmish.SHOOTERS, Skirmish.SNAP.shooters, usual, most])
		_ok(inside == 0, "personne dans un couvert, partie %d : %d" % [source, inside])
		_ok(world.foes.size() >= 1, "ils restent en jeu")
	_ok(shelters > 0, "ils se mettent à l'abri")
	_ok(fired > 100, "ils tirent : %d" % fired)
	_ok(longest < 3.0, "personne ne reste terré : %.1f s" % longest)
	print("  12 minutes : %d tirs ennemis, abri le plus long %.1f s, %.0f s à l'abri" % [fired, longest, shelters / 60.0])


func _elsewhere() -> void:
	for path: String in ["gare-neons", "gare-triage", "gare-depot", "saloon-couvre-feu"]:
		_ok(not World.new(Blueprint.open("res://niveaux/%s.json" % path).level).tactic, "campagne inchangée : " + path)


## Gatling : elle annonce, blesse à découvert, jamais derrière une caisse, et ne touche que dans la bande.
func _cart() -> void:
	for case: String in ["découvert", "abrité", "esquivé"]:
		var world := _world(5, true)
		var crate: Body = world.cover[7]
		world.hero.pos = Skirmish.spot(Vector2(2.9, 18.0) if case != "abrité" else Footing.metres(crate.pos) + Vector2(0, .7))
		if case != "abrité":
			world.cover.clear()
		world.hero.hp = 1000.0
		_ok(Skirmish.announce(world, &"gatling") and world.foes.is_empty(), "gatling signalée avant d'entrer")
		_ok(not Skirmish.announce(world, &"gatling"), "une seule à la fois")
		var warned := 0.0
		var open := 0.0
		var early := 0
		for i in 60 * 8:
			world.step()
			world._fire_timer = 0.0
			if world.foes.is_empty():
				continue
			var foe := world.foes[0]
			match foe.mind.state:
				&"spin":
					warned += World.STEP
					early += world.foe_shots.size()
				&"burst":
					if case == "esquivé":
						world.hero.pos = Skirmish.spot(Vector2(foe.mind.middle + (Gatling.BAND + 1.2) * (1.0 if foe.mind.middle < 2.8 else -1.0), 18.0))
				&"open": open += World.STEP
			if foe.mind.state == &"roll" and warned > 0.0:
				break
		var lost := 1000.0 - world.hero.hp
		_ok(warned > 1.3 and early == 0, "rafale annoncée %.1f s, sans tir" % warned)
		_ok(open > 1.7, "servant à découvert %.1f s" % open)
		_ok(lost > 8.0 and lost < 35.0 if case == "découvert" else lost == 0.0, "%s : %.0f PV" % [case, lost])
	var world := _world(5, true)
	var cart := _put(world, &"gatling", Vector2(2.9, 1.0), 1000.0)
	Gatling.enter(world, cart)
	for state: StringName in [&"roll", &"open"]:
		cart.mind.state = state
		for id: StringName in Skirmish.AMMO:
			_ok(Gatling.armour(cart, id) >= .5, "chariot jamais invulnérable")
	_ok(Finisher.needed(world, cart) == &"carbine", "servant debout : carabine conseillée")
	world.cover.clear()
	world.hero.pos = cart.pos.copy()
	world.step()
	_ok(cart.hp > 0.0, "le heurter ne le détruit pas")
	_crossing()
	_ok(not World.new(Level.NEON_LINE).tactic, "campagne inchangée")


## Un seul passage : deux rafales, les caisses balayées cèdent, l'acier tient, puis le chariot sort sans prime.
func _crossing() -> void:
	var world := _world(5, true)
	var crate: Body = world.cover[7]
	var steel: Body = world.cover.filter(func(c: Body) -> bool: return c.sort == &"steel")[0]
	world.hero.pos = Skirmish.spot(Footing.metres(crate.pos) + Vector2(0, .7))
	world.hero.hp = 1000.0
	Skirmish.announce(world, &"gatling")
	var volleys := 0
	var last := &""
	var first := -1.0
	var held := 0.0
	for i in 60 * 30:
		world.step()
		world._fire_timer = 0.0
		if world.foes.is_empty():
			if last: break
			continue
		var state: StringName = world.foes[0].mind.state
		if state == &"burst" and last != &"burst":
			volleys += 1
			if volleys == 1: first = 1000.0 - world.hero.hp
		if state == &"open" and last == &"burst": held = 1000.0 - world.hero.hp
		last = state
	_ok(volleys == 2 and last == &"leave" and world.foes.is_empty(), "un passage, %d rafales, puis il sort" % volleys)
	_ok(world.kills == 0 and world.credits == 0, "sorti, il ne rapporte rien")
	_ok(held == 0.0 and crate.hp == 0.0, "la caisse protège la première rafale, puis cède : %.0f PV" % held)
	_ok(steel.hp > 0.0, "le coffre d'acier tient")
	var level: Dictionary = Blueprint.open("res://niveaux/essai-tactique.json").level
	var with := Gatling.added(level)
	_ok(&"gatling" not in level.waves[-1].order and with.waves[-1].order.count(&"gatling") == 1 and &"enforcer" not in with.waves[-1].order
			and with.total == with.waves.reduce(func(sum: int, w: Dictionary) -> int: return sum + w.order.size(), 0), "activable à part, à la place des enforcers")
	var slow := Finisher.new()
	var fast := Finisher.new()
	slow.gain(.05)
	Finisher.quick = true
	fast.gain(.05)
	Finisher.quick = false
	_ok(is_equal_approx(fast.gauge, slow.gauge * Finisher.QUICK), "jauge rapide à la demande seulement")
