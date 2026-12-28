extends SceneTree
## Le frisson : danger vu et entendu sous 30 % de vie, balle frôlée récompensée sans excès, dernier assaut
## qui use les abris, secousses coupables dans les réglages.
##   godot --headless --path . -s tests/frisson.gd
var _failures := 0
var _checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _ok(good: bool, label: String) -> void:
	_checks += 1
	if not good:
		_failures += 1
		print("ÉCHEC ", label)


func _world(id: String) -> World:
	var world := World.new(Campaign.plan_of(id), 3)
	world.fitted = true
	world.equip(&"revolver")
	world.to_spawn = 1
	world._spawn_timer = -INF      # sans ennemi à venir, le combat serait gagné et figé
	return world


## Une balle ennemie qui descend à `aside` pixels de l'axe de Vesper. Rend [frôlements, PV perdus].
func _bullet(world: World, aside: float) -> Array:
	var feet := Yard.project(world.hero.pos)
	var chest := world.hero_chest()
	var owner := Body.new()
	owner.pos = Skirmish.spot(Footing.metres(world.hero.pos) - Vector2(0.0, 8.0))
	var line := Yard.project(owner.pos).y
	var from := Vec.new(feet.x + aside, chest.y - (feet.y - line))
	var goal := Vec.new(feet.x + aside, chest.y)
	world.cover.clear()
	world._shoot_drawn(world.foe_shots, &"enemyBullet", owner, from, goal, feet.y, from, goal, 250.0, 4.0, 8.0, 4.0)
	var hp := world.hero.hp
	var grazes := 0
	for i in 90:
		world.step()
		grazes += world.events.filter(func(e: Dictionary) -> bool: return e.type == &"graze").size()
	return [grazes, hp - world.hero.hp]


func _run() -> void:
	var world := _world("2.1")
	_ok(not Skirmish.danger(world), "pleine vie : pas de danger")
	world.hero.hp = world.hero.max_hp * .29
	_ok(Skirmish.danger(world), "sous 30 % : danger")
	_ok(Tension.pressure(world) >= Tension.RISE[1], "la musique se tend au plus haut")

	var width := Yard.width(Yard.project(world.hero.pos).y, &"hero")
	var near := -1.0
	var aside := 2.0
	while aside < width + 40.0 and near < 0.0:
		var trial := _world("2.1")
		var got := _bullet(trial, aside)
		if got[1] == 0.0 and got[0] == 1:
			near = aside
		aside += 2.0
	_ok(near > 0.0, "une balle frôle sans toucher")
	var hit := _bullet(_world("2.1"), 0.0)
	_ok(hit[1] > 0.0 and hit[0] == 0, "une balle qui touche ne compte pas")
	var far := _bullet(_world("2.1"), near + 120.0)
	_ok(far[0] == 0, "une balle loin ne compte pas")
	var twice := _world("2.1")
	var before := twice.finish.gauge
	_bullet(twice, near)
	var gain := twice.finish.gauge - before
	_ok(gain > Skirmish.GRAZE.gauge and gain < Skirmish.GRAZE.gauge + .04, "la jauge gagne peu : %.3f" % gain)
	_ok(Skirmish.GRAZE.gauge / Skirmish.GRAZE.every < 1.0 / Finisher.GAUGE.time, "moins vite que la jauge seule")

	var level := _world("2.1")
	_ok(not Skirmish.assault(level), "première vague : pas d'assaut")
	level.wave = level.wave_count
	_ok(Skirmish.assault(level), "dernière vague : assaut")
	var chief := _world("2.3")
	chief.wave = chief.wave_count - 1
	_ok(Skirmish.assault(chief), "avant le chef : assaut")
	var camp := _world("P")
	camp.wave = camp.wave_count
	_ok(not Skirmish.assault(camp), "le camp reste calme")

	var jolt := Jolt.new()
	jolt.enabled = false
	level.events.assign([{type = &"graze", pos = level.hero.pos, x = 0.0}])
	jolt.consume(level, 1.0)
	_ok(jolt.offset(level, 1.01) == Vector2.ZERO, "secousses coupées")

	print("FRISSON %d vérifications, %d échecs" % [_checks, _failures])
	quit(1 if _failures else 0)
