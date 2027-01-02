extends SceneTree
## Arc 4, couper le courant : toucher un transformateur le désigne ; le tir de Vesper coupe le secteur,
## pas celui d'un ennemi ; dans le noir les ennemis tirent sur la dernière place vue ; le courant revient.
##   godot --headless --path . -s tests/courant.gd
var _failures := 0
var _checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _ok(good: bool, label: String) -> void:
	_checks += 1
	if not good:
		_failures += 1
		print("ÉCHEC ", label)


func _fuses(world: World) -> Array:
	return world.cover.filter(func(c: Body) -> bool: return c.sort == Power.SORT and c.hp > 0.0)


func _run() -> void:
	var blackout := Blackout.new()
	var ramparts := World.new(Campaign.plan_of("4.1"), 3)
	blackout.show_world(ramparts, 3.0)
	_ok("transformateur" in blackout.hint(), "conseil avant la coupure")
	Power.cut(ramparts, ramparts.hero.pos)
	blackout.show_world(ramparts, 4.0)
	_ok("Bouge" in blackout.hint(), "première coupure")
	blackout.show_world(ramparts, 7.0)
	_ok(blackout.hint().is_empty(), "fin du conseil")
	ramparts.dark_left = 0.0
	blackout.show_world(ramparts, 10.0)
	Power.cut(ramparts, ramparts.hero.pos)
	blackout.show_world(ramparts, 12.0)
	_ok(blackout.hint().is_empty(), "aucun rappel à la deuxième coupure")
	blackout.show_world(World.new(Campaign.plan_of("4.2"), 3), 3.0)
	_ok(blackout.hint().is_empty(), "conseil limité aux remparts")
	blackout.show_world(World.new(Campaign.plan_of("4.1"), 3), 3.0)
	_ok("transformateur" in blackout.hint(), "conseil réarmé au nouvel essai")
	blackout.free()

	var read := Blueprint.open("res://niveaux/essai-courant.json")
	_ok(read.errors.is_empty(), "l'essai se lit : %s" % [read.errors])
	var world := World.new(read.level, 3)
	world.fitted = true
	_ok(_fuses(world).size() == 3, "trois transformateurs")
	var box: Body = _fuses(world)[0]
	_ok(not Skirmish.shields(box), "on ne s'abrite pas derrière un transformateur")
	var feet := Yard.project(box.pos)
	world.designate(Vec.new(feet.x, feet.y - Yard.height(feet.y, .5)))
	_ok(world.aimed_barrel() == box, "toucher le transformateur le désigne")

	# Une balle ennemie tirée droit sur lui ne le grille pas.
	var mid := Vec.new(feet.x, feet.y - Yard.height(feet.y, .5))
	var tip := Vec.new(mid.x, mid.y - 90.0)
	var gunner := Body.new()      # un tireur plus loin que le transformateur
	gunner.pos = Vec.new(box.pos.x, box.pos.y - 120.0)
	world._shoot_drawn(world.foe_shots, &"enemyBullet", gunner, tip, mid, feet.y, tip, mid, 600.0, 4.0, 20.0, 2.0)
	var shot: Body.Shot = world.foe_shots[-1]
	# Elle passe sous le boîtier (ou finit dans une caisse plus loin).
	for i in 60:
		var start := shot.flight.point.copy()
		shot.flight.point.x += shot.flight.velocity.x / 60.0
		shot.flight.point.y += shot.flight.velocity.y / 60.0
		if world._hit_cover(start, shot, INF):
			break
	_ok(box.hp > 0.0 and world.dark_left == 0.0, "un tir ennemi ne coupe rien")
	world.foe_shots.clear()

	# Le tir de Vesper l'atteint même à travers les abris, depuis les deux côtés de la rue.
	for x: float in [-2.0, 0.0, 2.0]:
		for n in 3:
			var other := World.new(read.level, 3)
			other.fitted = true
			other.to_spawn = 1
			other._spawn_timer = -INF
			var target: Body = _fuses(other)[n]
			other.hero.pos = Skirmish.spot(Vector2(Skirmish._middle(other) + x, Footing.metres(other.hero.pos).y))
			other.aim_barrel(target)
			for i in 150:
				other.step()
				if target.hp <= 0.0:
					break
			_ok(target.hp <= 0.0 and Power.dark(other), "transformateur %d abattu depuis x = %.0f" % [n, x])

	var seen := Footing.metres(world.hero.pos)
	world._damage_cover(box, 20.0)
	_ok(box.hp == 0.0 and is_equal_approx(world.dark_left, Power.DARK), "le tir de Vesper coupe le courant")
	_ok(world.dark_mark.is_equal_approx(seen), "les ennemis retiennent sa place")
	_ok(is_equal_approx(Skirmish.lead(world, 1.0), Power.BLIND), "ils visent plus lentement")
	world.hero.pos.x += 80.0
	_ok(absf(Power.believed(world).x - Yard.project(Skirmish.spot(seen)).x) < .01, "ils visent l'ancienne place")

	# Un tir parti dans le noir va vers l'ancienne place.
	Skirmish.announce(world, &"bandit")
	for i in 90:
		world.hero.hp = 1e6
		world.dark_left = Power.DARK
		world.step()
	var foe: Body.Foe = world.foes[0]
	world.foe_shots.clear()
	world._fire_drawn(foe, world.foe_muzzle(foe))
	var old := Yard.project(Skirmish.spot(seen))
	_ok(is_equal_approx(foe.goal.x, old.x), "le tir vise la place mémorisée")

	for i in int(Power.DARK * 60.0) + 5:
		world.hero.hp = 1e6
		world.step()
	_ok(world.dark_left == 0.0 and not Power.dark(world), "le courant revient")
	_ok(absf(Power.believed(world).x - Yard.project(world.hero.pos).x) < .01, "ils le revoient")

	# Les Recousus : abattus en pleine lumière, libérés dans le noir.
	var arena := World.new(read.level, 3)
	arena.fitted = true
	arena.to_spawn = 1
	arena._spawn_timer = -INF
	_ok(Skirmish.announce(arena, Sewn.TYPE), "un Recousu s'annonce")
	Skirmish.announce(arena, &"bandit")
	for i in 150:
		arena.hero.hp = 1e6
		arena.step()
	var sewn: Array = arena.foes.filter(func(f: Body.Foe) -> bool: return f.sewn)
	_ok(sewn.size() == 1 and sewn[0].type == &"bandit", "il arrive avec le corps d'un bandit")
	var one: Body.Foe = sewn[0]
	var credits := arena.credits
	arena.dark_left = Power.DARK
	arena._damage_foe(one, 1000.0)
	_ok(one.hp > 0.0 and one.freed > 0.0, "touché dans le noir, il est libéré")
	_ok(not arena._selectable(one), "Vesper ne le vise plus")
	_ok(arena.credits - credits == int(World.FOES[&"bandit"].credits) * Sewn.BOUNTY, "libérer paie double")
	var guard: Body.Foe = arena.foes.filter(func(f: Body.Foe) -> bool: return not f.sewn)[0]
	var life := guard.hp
	for i in 60:
		arena.hero.hp = 1e6
		arena.step()
	_ok(guard.hp < life or guard not in arena.foes, "il tire sur les gardes")
	for i in int(Sewn.TIME * 60.0):
		arena.hero.hp = 1e6
		arena.step()
	_ok(one not in arena.foes, "puis il s'en va")

	print("courant : %d vérifications, %d échec(s)" % [_checks, _failures])
	quit(1 if _failures else 0)
