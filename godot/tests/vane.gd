extends SceneTree
## Vane : la salve balayée en selle, la chute de la monture à la place d'une mort, le fouet (touche, traîne,
## se quitte d'un pas, la laisse à découvert), et le duel joué jusqu'au bout sans blocage.
##   godot --headless --path . -s tests/vane.gd
var _failures := 0
var _checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _ok(good: bool, label: String) -> void:
	_checks += 1
	if not good:
		_failures += 1
		print("ÉCHEC ", label)


func _duel() -> World:
	var world := World.new(Campaign.plan_of("2.3"), 3)
	world.fitted = true
	world.to_spawn = 1
	world._spawn_timer = -INF
	world.foes.clear()
	world.cover.clear()
	Skirmish.announce(world, &"cavalier")
	for i in 90:
		world.step()
	return world


func _run() -> void:
	var world := _duel()
	_ok(world.foes.size() == 1 and world.foes[0].type == &"cavalier", "elle arrive en selle")
	var foe: Body.Foe = world.foes[0]
	var mind: Vane.Mind = foe.mind
	var volleys := 0
	var seen := 0
	var low := INF
	var high := -INF
	for i in 60 * 12:
		world.hero.hp = 1e6
		world.step()
		for e in world.events:
			if e.type == &"foe_fire":
				volleys += 1
				var x := Footing.metres(foe.pos).x
				low = minf(low, mind.aim)
				high = maxf(high, mind.aim)
				seen += int(x > 0.0)
	_ok(volleys >= Vane.RIDE.shots * 2, "au moins deux salves en 12 s : %d balles" % volleys)
	_ok(high - low > 2.0, "la salve balaie : %.1f m" % (high - low))

	world._damage_foe(foe, foe.max_hp * 5.0)
	_ok(foe.type == &"vane" and foe.hp > 0.0 and is_equal_approx(foe.hp, ceilf(foe.max_hp * Vane.FOOT)), "en selle, on abat la monture, pas elle : %.0f/%.0f" % [foe.hp, foe.max_hp])

	# Fouet : immobile, Vesper est touché et traîné ; écarté, il la laisse à découvert.
	for stay: bool in [true, false]:
		world = _duel()
		foe = world.foes[0]
		world._damage_foe(foe, foe.max_hp)
		mind = foe.mind
		var hits := 0
		var lashed := false
		var before := Vector2.ZERO
		var from := Vector2.ZERO
		for i in 60 * 30:
			world.hero.hp = 1000.0
			world.hero.max_hp = 1000.0
			if mind.state == &"whip" and not stay and Vane.caught(world, foe):
				var line := mind.lash - Footing.metres(foe.pos)
				var out := line.orthogonal().normalized()
				if out.x * (mind.lash.x - Skirmish._middle(world)) > 0.0:
					out = -out
				world.follow_target(Skirmish.spot(Footing.metres(world.hero.pos) + out * 1.5))
			before = Footing.metres(world.hero.pos)
			from = Footing.metres(foe.pos)
			world.step()
			for e in world.events:
				if e.type == &"vane" and e.what == &"lash":
					lashed = true
					hits += int(e.hit)
			if lashed:
				break
		_ok(lashed, "le fouet claque")
		if stay:
			_ok(hits == 1 and Footing.metres(world.hero.pos).distance_to(from) < before.distance_to(from) - 1.0, "immobile : touché et traîné vers elle")
		else:
			_ok(hits == 0 and Vane.open(foe), "écarté : manqué, elle reste à découvert")
			var hp := foe.hp
			world._damage_foe(foe, 10.0)
			_ok(is_equal_approx(hp - foe.hp, 10.0 * Vane.OPEN), "à découvert, les coups portent plus")
			world._damage_foe(foe, foe.hp * 2.0)
			_ok(foe.hp <= 0.0, "à pied, elle peut mourir")

	print("VANE %d vérifications, %d échecs" % [_checks, _failures])
	quit(1 if _failures else 0)
