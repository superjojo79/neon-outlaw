extends SceneTree
## Cole : choix du geste selon la distance, recharge après deux salves, garde et ouverture, tir doublé à mi-vie.
##   godot --headless --path . -s tests/cole.gd
var _failures := 0
var _checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _ok(good: bool, label: String) -> void:
	_checks += 1
	if not good:
		_failures += 1
		print("ÉCHEC ", label)


func _duel(away: float) -> Array:
	var world := World.new(Campaign.plan_of("1.3"), 3)
	world.fitted = true
	world.to_spawn = 1
	world._spawn_timer = -INF
	world.foes.clear()
	world.cover.clear()
	var foe := Body.Foe.new()
	world._enlist(foe, &"enemy", Skirmish.spot(Footing.metres(world.hero.pos) - Vector2(0.0, away)), 30.0, 100.0)
	foe.type = &"marshal"
	foe.mind = Skirmish.Mind.new()
	world.foes.append(foe)
	return [world, foe, foe.mind]


func _run() -> void:
	var d := _duel(14.0)
	var world: World = d[0]
	var foe: Body.Foe = d[1]
	var mind: Skirmish.Mind = d[2]
	Cole.ready(world, foe, mind)
	_ok(mind.heavy and foe.aim_point != null and Cole.fan(mind).size() == 1, "de loin : un tir ajusté, point figé")
	_ok(is_equal_approx(Cole.factor(foe), Cole.GUARD), "en garde, les coups portent moins")
	foe.telegraph = 0.0
	Cole.fired(world, foe, mind)
	_ok(not Cole.reloading(foe), "pas de recharge après une salve")
	Cole.fired(world, foe, mind)
	_ok(Cole.reloading(foe) and is_equal_approx(Cole.factor(foe), Cole.OPEN), "recharge après deux salves : à découvert")
	world._damage_foe(foe, 10.0)
	_ok(is_equal_approx(foe.hp, 100.0 - 10.0 * Cole.OPEN), "dégâts accrus pendant la recharge : %.1f" % foe.hp)
	# Un coup spécial ne l'achève jamais, recharge comprise.
	foe.hp = 5.0
	Finisher._hurt(world, foe, 1000.0)
	_ok(foe.hp > 0.0, "le coup spécial ne l'achève pas : %.2f" % foe.hp)
	for i in int(Cole.RELOAD / World.STEP) + 2:
		Skirmish.update(world, foe, World.STEP)
		world.time += World.STEP
	_ok(not Cole.reloading(foe), "la recharge finit")

	d = _duel(4.0)
	Cole.ready(d[0], d[1], d[2])
	_ok(not d[2].heavy and Cole.fan(d[2]).size() == 3, "de près : l'éventail")

	d = _duel(14.0)
	d[1].hp = 40.0
	Cole.ready(d[0], d[1], d[2])
	d[1].telegraph = 0.0
	Cole.fired(d[0], d[1], d[2])
	_ok(d[1].telegraph > 0.0 and d[2].salvos == 0, "à mi-vie, un second tir ajusté suit")
	d[1].telegraph = 0.0
	Cole.fired(d[0], d[1], d[2])
	_ok(d[2].salvos == 1, "la paire compte pour une salve")

	print("COLE %d vérifications, %d échecs" % [_checks, _failures])
	quit(1 if _failures else 0)
