extends SceneTree
## Chaque tireur s'arrête, prévient, tire vers la place de Vesper, puis repart ; le
## tireur d'élite reste. Personne ne s'arrête pour tirer dans un couvert.
##   godot --headless --path . -s tests/arrets.gd

var _failures := 0
var _checks := 0


func _ok(good: bool, label: String) -> void:
	_checks += 1
	if not good:
		_failures += 1
		if _failures < 20:
			print("ÉCHEC ", label)


func _initialize() -> void:
	_ok(Aiming.approach == Aiming.APPROACH, "réglage du jeu par défaut")
	for near: bool in [false, true]:
		Aiming.approach = near
		for type: StringName in Aiming.TYPES:
			# La Veuve et Sloane n’existent qu’au combat tactique, sans ces arrêts : voir arc3.gd et sloane.gd.
			if type not in [&"veuve", &"sloane"] and not is_inf(Aiming.reach(type)):
				for x: float in [60.0, 200.0, 340.0]:
					_cycle(type, x)
				_rush(type)
	Aiming.approach = Aiming.APPROACH
	for type: StringName in [&"charger", &"explosive"]:
		var world := _world([])
		var foe := _foe(world, type, 200.0, 100.0)
		for i in 60:
			world.step()
			_ok(not foe.halted and world.foe_shots.is_empty(), "%s ne tire pas" % type)
	_masked()
	print("ARRÊTS %d vérifications, %d échecs" % [_checks, _failures])
	quit(1 if _failures else 0)


func _world(cover: Array) -> World:
	var world := World.new(Level.STATION.merged({cover = cover}, true), 3)
	world.fitted = true
	world.to_spawn = 0
	world.hero.pos = Vec.new(200, 620)
	world.hero.hp = 1e6
	world._fire_timer = -1e6
	return world


func _foe(world: World, type: StringName, x: float, y: float) -> Body.Foe:
	var foe := Body.Foe.new()
	world._enlist(foe, &"enemy", Vec.new(x, y), World.FOES[type].radius, 1e6)
	foe.type = type
	foe.speed = 70.0
	foe.vel.y = 70.0
	foe.origin_x = x
	foe.fire_in = .1
	world.foes.append(foe)
	return foe


## Hors de portée, il presse le pas ; à portée, il reprend le sien.
func _rush(type: StringName) -> void:
	for y: float in [20.0, 560.0]:
		var world := _world([])
		var foe := _foe(world, type, 200.0, y)
		foe.fire_in = 9.0
		var far := Footing.metres(foe.pos).distance_to(Footing.metres(world.hero.pos)) > Aiming.reach(type)
		var pace := maxf(70.0, Aiming.rush(type) / Footing.Y if far else 0.0)
		world.step()
		var gone := (foe.pos.y - y) / World.STEP
		_ok(foe.halted or absf(gone - pace) < 1.0, "%s à %.0f avance à %.0f au lieu de %.0f" % [type, y, gone, pace])


func _cycle(type: StringName, x: float) -> void:
	var plan: Dictionary = Aiming.TYPES[type]
	var world := _world([])
	var foe := _foe(world, type, x, 20.0)
	var name := "%s à %d" % [type, x]
	var warned := 0.0
	var fired := 0
	var walked := 0.0
	var was := foe.pos.y
	var way := 1.6
	for i in 720:
		# Vesper bouge : la balle part vers sa place au départ du coup, pas vers la suivante.
		world.hero.pos.x += way
		if world.hero.pos.x > 340.0 or world.hero.pos.x < 60.0:
			way = -way
		var held := foe.halted
		world.step()
		if held and foe.halted:
			_ok(absf(foe.pos.y - was) < 1e-6, name + " immobile à l'arrêt")
		if foe.fired_at == world.time:
			fired += 1
			_ok(warned > plan.lead - .05, "%s prévient : %.2f s" % [name, warned])
			_ok(Footing.metres(foe.pos).distance_to(Footing.metres(world.hero.pos)) <= Aiming.reach(type) + Aiming.SLACK, name + " à portée")
			var feet := Yard.project(foe.pos).to_vector()
			var tip := Yard.aimed_muzzle(feet, type, foe.goal)
			var count := Aiming.fan(foe).size()
			var hits := world.events.filter(func(e: Dictionary) -> bool: return e.type == &"hero_hit").size()
			if hits:
				# À bout portant, tout ou partie de la salve touche dès l'image du tir : ces balles ne sont plus en vol.
				_ok(hits + world.foe_shots.size() >= count, name + " : balle perdue à bout portant")
			else:
				var heading := 0.0
				for shot: Body.Shot in world.foe_shots.slice(-count):
					heading += shot.flight.velocity.to_vector().angle() / count
				_ok(absf(angle_difference(heading, (foe.goal - tip).angle())) < .02, name + " vise son but")
			if type != &"sniper":
				_ok(foe.goal.distance_to(Yard.chest(Yard.project(world.hero.pos).to_vector())) < .1, name + " vise Vesper")
			warned = 0.0
		elif foe.telegraph > 0.0:
			warned += World.STEP
		if fired and foe.pos.y > was:
			walked += foe.pos.y - was
		was = foe.pos.y
		if foe.pos.y > world.hero.pos.y - 40.0:
			break
	_ok(fired >= 2, "%s tire : %d" % [name, fired])
	_ok(walked < 1.0 if plan.stays else walked > 60.0, "%s après le tir : %.0f" % [name, walked])
	if plan.stays:
		# Vesper recule tout au fond de sa portée : il termine son tir, puis avance.
		foe.pos.y = 16.0
		world.hero.pos = Vec.new(200, 690)
		foe.telegraph = 0.0
		foe.rest = 0.0
		foe.fire_in = 9.0
		var far: bool = Footing.metres(foe.pos).distance_to(Footing.metres(world.hero.pos)) > Aiming.reach(type) + Aiming.SLACK
		world.step()
		_ok(foe.halted != far, name + " repart hors de portée")


## Derrière une caisse, il avance jusqu'à voir Vesper.
func _masked() -> void:
	var held := 0
	for x in range(40, 361, 20):
		var world := _world([[200.0, 420.0]])
		world.hero.pos.x = 200.0
		world.cover[0].hp = 1e6
		var foe := _foe(world, &"bandit", x, 150.0)
		for i in 400:
			world.step()
			held += int(foe.halted)
			if foe.fired_at == world.time:
				var feet := Yard.project(foe.pos).to_vector()
				var spot := Yard.project(world.hero.pos).to_vector()
				var chest := Yard.chest(spot)
				_ok(not world._blocked(&"enemyBullet", Yard.aimed_muzzle(feet, &"bandit", chest), feet.y, Vec.new(chest.x, chest.y), spot.y), "ligne dégagée depuis %d" % x)
	_ok(held > 0, "il finit par s'arrêter")
