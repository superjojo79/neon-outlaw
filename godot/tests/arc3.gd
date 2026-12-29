extends SceneTree
## Arc 3, le canyon de verre : les quatre niveaux se lisent ; la paroi relaie la balle, s'use et éclate ;
## un civil touché coûte la mission au troisième coup et Vesper retient son tir direct ; le drone charge
## sa visée ; la Veuve se découvre en rechargeant, appelle ses drones et se laisse atteindre.
##   godot --headless --path . -s tests/arc3.gd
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
	world.to_spawn = 1
	world._spawn_timer = -INF
	world.foes.clear()
	return world


func _body(sort: StringName, at: Vector2, hp: float, id: int) -> Body:
	var body := Body.new()
	body.sort = sort
	body.kind = &"cover"
	body.id = id
	body.pos = Skirmish.spot(at)
	body.radius = 23.0
	body.hp = hp
	body.max_hp = hp
	return body


func _run() -> void:
	for n: String in ["portes", "mine", "puits", "nid"]:
		var read := Blueprint.open("res://niveaux/arc3-%s.json" % n)
		_ok(read.errors.is_empty(), "%s se lit : %s" % [n, read.errors])

	# La paroi.
	var world := _world("3.1")
	var panes := Ricochet.panes(world)
	_ok(panes.size() >= 2, "le premier niveau a ses parois : %d" % panes.size())
	var pane: Body = panes[0]
	var shot := Body.Shot.new()
	shot.kind = &"bullet"
	shot.weapon = &"revolver"
	shot.damage = 20.0
	shot.flight = Ballistics.Flight.new()
	shot.flight.velocity = Vec.new(0.0, -600.0)
	shot.relay = pane.id
	shot.relay_at = Ricochet.point(pane)
	shot.then_foe = -1
	shot.then_goal = shot.relay_at + Vector2(80, -60)
	shot.then_line = Ricochet.line(pane) - 60.0
	var hp := pane.hp
	_ok(not Ricochet.bounce(world, shot), "sans ennemi derrière, la balle de Vesper meurt sur la paroi")
	_ok(pane.hp < hp, "la paroi s'use à chaque passage")
	shot.relay = pane.id
	shot.kind = &"enemyBullet"
	_ok(Ricochet.bounce(world, shot) and shot.bounced and shot.flight.velocity.x > 0.0, "une balle ennemie repart vers sa cible")
	Skirmish.announce(world, &"bandit")
	for i in 120:
		world.hero.hp = 1e6
		world.step()
	pane.hp = pane.max_hp
	shot.kind = &"bullet"
	shot.damage = 20.0
	shot.relay = pane.id
	shot.then_foe = world.foes[0].id
	Ricochet.bounce(world, shot)
	_ok(is_equal_approx(shot.damage, 20.0 * Ricochet.PAYOFF), "la balle de Vesper frappe plus fort après le verre")
	world.foes.clear()

	Skirmish.announce(world, Drone.TYPE)
	for i in 120:
		world.hero.hp = 1e6
		world.step()
	_ok(world.foes.size() == 1 and world.foes[0].type == Drone.TYPE, "le drone arrive")
	var drone: Body.Foe = world.foes[0]
	drone.pos = Skirmish.spot(Footing.metres(pane.pos) + Vector2(0.0, -1.0))
	pane.hp = .01
	hp = drone.hp
	Ricochet.damage(world, pane, 90.0, true)
	_ok(drone.hp < hp, "les éclats blessent ce qui est derrière")
	_ok(Ricochet.find(world, pane.id) == null, "la paroi brisée ne relaie plus")

	# Le drone : immobile dans son cercle, Vesper se fait tirer dessus.
	world = _world("3.1")
	world.cover.clear()
	Skirmish.announce(world, Drone.TYPE)
	var fired := false
	for i in 60 * 12:
		world.hero.hp = 1e6
		for f in world.foes:
			f.hp = f.max_hp
		world.step()
		for e in world.events:
			fired = fired or e.type == &"drone_strike"
	_ok(fired, "le drone tire sur qui reste dans le cercle")

	# Les civils.
	world = _world("Q3")
	var civils := world.cover.filter(func(c: Body) -> bool: return c.sort == &"civil")
	_ok(civils.size() == 2, "deux civils au puits")
	var civil: Body = civils[0]
	world._damage_cover(civil, 1000.0)
	_ok(civil.hp > 0.0, "ni l'ennemi ni une explosion ne les abat")
	world._hurt_civil(civil)
	world._hurt_civil(civil)
	world.step()
	_ok(world.phase == &"playing", "deux coups : la mission continue")
	world._hurt_civil(civil)
	world.step()
	_ok(world.phase == &"gameOver", "au troisième, elle est perdue")

	world = _world("Q3")
	world.cover.clear()
	Skirmish.announce(world, &"bandit")
	for i in 120:
		world.hero.hp = 1e6
		world.step()
	var foe: Body.Foe = world.foes[0]
	foe.pos = Skirmish.spot(Vector2(Footing.metres(world.hero.pos).x, 8.0))
	world.target_id = foe.id
	var mid := Footing.metres(world.hero.pos).lerp(Footing.metres(foe.pos), .5)
	world.cover.append(_body(&"civil", mid, 3.0, 900))
	world.equip(&"revolver")
	_ok(world._civil_ahead(), "un civil sur la ligne : il retient son tir")
	world.equip(&"shotgun")
	_ok(not world._civil_ahead(), "au fusil à pompe, le risque est au joueur")

	# La Veuve.
	world = _world("3.3")
	Skirmish.announce(world, Veuve.TYPE)
	var reloading := false
	var _relayed := false
	for i in 60 * 40:
		world.hero.hp = 1e6
		world.step()
		if world.foes.is_empty():
			continue
		var widow: Body.Foe = world.foes[0]
		if widow.mind is Veuve.Mind and widow.mind.state == &"reload":
			reloading = true
			_ok(Veuve.factor(widow) > 1.0, "en rechargeant, elle prend plus")
			break
	_ok(reloading, "après trois tirs, elle recharge à découvert")
	var widow: Body.Foe = world.foes[0]
	var seen := false
	for i in 60 * 30:
		world.hero.hp = 1e6
		world.step()
		if widow.mind.state in [&"aim", &"reload"] and not world._masked(widow):
			seen = true
			break
	_ok(seen, "sortie de son rocher, elle se laisse atteindre")
	widow.mind.state = &"aim"
	widow.telegraph = 1.0
	Veuve.shaken(world, widow)
	_ok(widow.mind.state == &"rest" and widow.telegraph == 0.0, "touchée par le verre, elle perd son tir")
	widow.hp = widow.max_hp * .4
	var drones := 0
	for i in 60 * 5:
		world.hero.hp = 1e6
		world.step()
		drones = maxi(drones, world.foes.filter(func(f: Body.Foe) -> bool: return f.type == Drone.TYPE).size())
	_ok(drones == 2, "sous la moitié, deux drones : %d" % drones)

	print("arc3 : %d vérifications, %d échec(s)" % [_checks, _failures])
	quit(1 if _failures else 0)
