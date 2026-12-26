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
	for case: Array in [[&"dual", &"bandit", 9.0, true], [&"carbine", &"bandit", 9.0, false], [&"shotgun", &"bandit", 4.0, true], [&"carbine", &"sniper", 18.0, true], [&"revolver", &"bandit", -1.6, true]]:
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
	world.finish.kind = &""
	world.finish.gauge = 1.0
	world.weapon = &"carbine"
	_ok(not world.special() and world.finish.gauge == 1.0, "arme sans attaque : la jauge reste")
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
