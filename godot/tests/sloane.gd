extends SceneTree
## Arc 4 : le duel contre Sloane (vitre, console, bras, bras mécanique, réarmement), ses trophées, et le
## prisonnier 7.
##   godot --headless --path . -s tests/sloane.gd
var _failures := 0
var _checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _ok(good: bool, label: String) -> void:
	_checks += 1
	if not good:
		_failures += 1
		print("ÉCHEC ", label)


func _arena(level: Dictionary) -> World:
	var world := World.new(level, 3)
	world.fitted = true
	world.to_spawn = 1
	world._spawn_timer = -INF
	world._spawn(Sloane.TYPE)
	var foe: Body.Foe = world.foes[-1]
	foe.pos = Skirmish.spot(Vector2(Footing.metres(world.hero.pos).x, 5.0))
	Sloane.enter(world, foe)
	return world


func _play(world: World, seconds: float) -> void:
	for i in int(seconds * 60.0):
		world.hero.hp = world.hero.max_hp
		Sloane.update(world, world.foes[0], 1.0 / 60.0)
		Power.update(world, 1.0 / 60.0)
		world.time += 1.0 / 60.0


func _run() -> void:
	for name: String in ["arc4-remparts", "arc4-bloc", "arc4-prisonnier", "arc4-sloane"]:
		var read := Blueprint.open("res://niveaux/%s.json" % name)
		_ok(read.errors.is_empty(), "%s se lit : %s" % [name, read.errors])
	var level: Dictionary = Blueprint.open("res://niveaux/arc4-sloane.json").level

	var world := _arena(level)
	var sloane: Body.Foe = world.foes[0]
	var full := sloane.hp
	_ok(Sloane.shielded(world, sloane) and not world._selectable(sloane), "derrière sa vitre, on ne le vise pas")
	world._damage_foe(sloane, 50.0)
	_ok(sloane.hp == full, "la vitre arrête tout")
	_play(world, Sloane.LOCK.first + Sloane.LOCK.warn + .1)
	var what := Sloane.locked(world)
	_ok(what != &"", "sa console coupe une capacité")
	if what == Sloane.ROLL:
		_ok(not world.dodge(1), "la roulade coupée ne part pas")
	world.dark_left = Power.DARK
	_ok(Sloane.locked(world) == &"" and world._selectable(sloane), "sans courant, tout est rendu et il est à découvert")
	world._damage_foe(sloane, full * .6)
	_ok(sloane.hp < full, "il prend des dégâts dans le noir")
	_play(world, .2)
	_ok((sloane.mind as Sloane.Mind).broken and not Sloane.shielded(world, sloane), "sous la moitié, la vitre cède")
	world.dark_left = 0.0
	_ok(world._selectable(sloane) and Sloane.locked(world) == &"", "au contact, plus de vitre ni de console")

	# Les bras : un cercle, puis le coup ; sortir du cercle l'évite.
	world = _arena(level)
	var hp := world.hero.hp
	for i in int((Sloane.ARM.first + .1) * 60.0):
		Sloane.update(world, world.foes[0], 1.0 / 60.0)
	_ok((world.foes[0].mind as Sloane.Mind).strikes.size() == 1 and world.hero.hp == hp, "le bras s'annonce")
	for i in int((Sloane.ARM.lead + .1) * 60.0):
		Sloane.update(world, world.foes[0], 1.0 / 60.0)
	_ok(world.hero.hp < hp, "resté dans le cercle, il est touché")

	# Tous les transformateurs grillés : le secours les réarme, pas de blocage.
	world = _arena(level)
	for c: Body in world.cover.duplicate():
		if c.sort == Power.SORT:
			world._damage_cover(c, c.hp)
	world.cover.assign(world.cover.filter(func(c: Body) -> bool: return c.hp > 0.0))
	world.dark_left = 0.0
	_play(world, Sloane.REARM + .2)
	_ok(world.cover.filter(func(c: Body) -> bool: return c.sort == Power.SORT and c.hp > 0.0).size() == 3, "les trois sont réarmés")

	# Trophées.
	world = World.new(level, 3)
	world.upgrade(Route.ITEMS[&"sloane_arm"].gain)
	world.upgrade(Route.ITEMS[&"trigger"].gain)
	world.equip(&"revolver")
	_ok(is_equal_approx(world.hero_keep, .33) and is_equal_approx(world.ammo.pace, .75), "les deux pièces agissent")

	# Le prisonnier, assis : les balles passent au-dessus en pleine lumière, pas les tirs au jugé dans le noir.
	var quest: Dictionary = Blueprint.open("res://niveaux/arc4-prisonnier.json").level
	for dark: float in [0.0, Power.DARK]:
		world = World.new(quest, 3)
		world.fitted = true
		var civil: Body = world.cover.filter(func(c: Body) -> bool: return c.sort == &"chained")[0]
		var feet := Yard.project(civil.pos)
		var mid := Vec.new(feet.x, feet.y - Yard.height(feet.y, .6))
		var tip := Vec.new(mid.x, mid.y - 60.0)
		var gunner := Body.new()
		gunner.pos = Vec.new(civil.pos.x, civil.pos.y - 80.0)
		world._shoot_drawn(world.foe_shots, &"enemyBullet", gunner, tip, mid, feet.y, tip, mid, 600.0, 4.0, 20.0, 2.0)
		var shot: Body.Shot = world.foe_shots[-1]
		world.dark_left = dark
		var hit := false
		for i in 60:
			var start := shot.flight.point.copy()
			shot.flight.point.x += shot.flight.velocity.x / 60.0
			shot.flight.point.y += shot.flight.velocity.y / 60.0
			if world._hit_cover(start, shot, INF):
				hit = true
				break
		_ok(world.civil_hits == (1 if dark > 0.0 else 0), "prisonnier, noir %.0f s : %d coup(s), touché %s" % [dark, world.civil_hits, hit])

	print("SLOANE %d vérifications, %d échecs" % [_checks, _failures])
	quit(1 if _failures else 0)
