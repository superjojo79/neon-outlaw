extends SceneTree
## Personne ne traverse un couvert, sauf ce qui vole. Emprises au sol en mètres.
##   godot --headless --path godot -s tests/couverts.gd -- <première graine> <nombre>

var _failures := 0
var _checks := 0
var _still := {}


func _initialize() -> void:
	_geometry()
	if not OS.get_cmdline_user_args().has("geometrie"):
		_ways()
		_places()
		_giants()
		_games()
	print("COUVERTS %d vérifications, %d échecs" % [_checks, _failures])
	quit(1 if _failures else 0)


func _ok(good: bool, label: String) -> void:
	_checks += 1
	if not good:
		_failures += 1
		if _failures < 25:
			print("ÉCHEC ", label)


## Cas courts et déterministes pour les mutations : -- geometrie.
func _geometry() -> void:
	_ok(Footing.metres(Vec.new(400, 700)).is_equal_approx(Vector2(Yard.ACROSS, Yard.RUN)), "voie complète en mètres")
	_ok(Footing.half(&"hero").is_equal_approx(Vector2(.38, .20)), "emprise du manteau")
	_ok(Footing.half(&"bandit").is_equal_approx(Vector2(Yard.SOLID[&"bandit"] / 2.0, .2)), "emprise du bandit")
	var crate := Body.new()
	crate.pos = Vec.new(0, 0)
	crate.hp = .05
	var covers: Array[Body] = [crate]
	var walls := Footing.walls(covers, Footing.HERO)
	_ok(walls.size() == 1 and walls[0].is_equal_approx(Rect2(-.903, -1.25, 1.806, 1.45)), "caisse encore debout, élargie des deux côtés")
	crate.hp = 0.0
	_ok(Footing.walls(covers, Footing.HERO).is_empty(), "caisse détruite")
	walls.assign([Rect2(1, 1, 2, 2)])
	var zone := Rect2(0, 0, 4, 4)
	for edge: Vector2 in [Vector2(1, 2), Vector2(3, 2), Vector2(2, 1), Vector2(2, 3)]:
		_ok(not Footing.blocked(edge, walls), "bord libre : %s" % edge)
		_ok(Footing.release(edge, walls, zone) == edge, "ne pas déplacer un point libre")
		var inside := edge.lerp(Vector2(2, 2), .05)
		_ok(Footing.blocked(inside, walls), "juste à l'intérieur : %s" % inside)
		var outside := edge + (edge - Vector2(2, 2)) * .002
		_ok(Footing.release(inside, walls, zone).is_equal_approx(outside), "sortie la plus proche : %s" % outside)
	_ok(Footing.release(Vector2(1.1, 1.3), walls, Rect2(1, 0, 3, 4)).is_equal_approx(Vector2(1.1, .998)), "sortir sans quitter la zone")
	_ok(Footing.release(Vector2(2, 2), walls, zone).is_equal_approx(Vector2(2, .998)), "sorties à égalité : première conservée")
	_ok(Footing.slide(Vector2(0, 1), Vector2(4, 1), walls) == Vector2(4, 1), "longer le haut")
	_ok(Footing.slide(Vector2(0, 3), Vector2(4, 3), walls) == Vector2(4, 3), "longer le bas")
	for y: float in [.95, 1.05, 2.95, 3.05]:
		var end := Footing.slide(Vector2(0, y), Vector2(4, y), walls)
		_ok(end.is_equal_approx(Vector2(.998 if y > 1 and y < 3 else 4.0, y)), "trajet horizontal à %.2f" % y)
	_ok(Footing.slide(Vector2(0, 2), Vector2(1, 2), walls) == Vector2(1, 2), "arrivée pile au bord")
	_ok(Footing.slide(Vector2(1, 2), Vector2(3, 2), walls).is_equal_approx(Vector2(.998, 2)), "départ au bord vers le mur")
	_ok(Footing.slide(Vector2(0, 2), Vector2(2, 0), walls) == Vector2(2, 0), "effleurer le coin sans entrer")
	_ok(Footing.slide(Vector2.ZERO, Vector2(2, 2), walls).is_equal_approx(Vector2(.998, 2)), "au coin, glisser sur le premier axe")
	_ok(Footing.slide(Vector2(2, 4), Vector2(2.5, 0), walls).is_equal_approx(Vector2(2.5, 3.002)), "garder le déplacement latéral")
	_ok(Footing.slide(Vector2(0, 2), Vector2(1.05, 2), walls).is_equal_approx(Vector2(.998, 2)), "obstacle dans les derniers centimètres")
	_ok(Footing.slide(Vector2(0, 2.95), Vector2(2, 3), walls).is_equal_approx(Vector2(.998, 3)), "angle rasant : la face est rencontrée avant le coin")
	# La marge d'entrée s'exprime en fraction du trajet, pas en mètres.
	_ok(Footing.slide(Vector2(1.0005, 2), Vector2(1001, 2), walls).is_equal_approx(Vector2(.9985, 2)), "entrée à peine négative ramenée au départ")
	_ok(Footing.slide(Vector2(1.0015, 2), Vector2(1001, 2), walls).is_equal_approx(Vector2(1001, 2)), "face déjà dépassée hors marge")
	_ok(Footing.slide(Vector2.ZERO, Vector2(.5e-6, 0), walls) == Vector2.ZERO, "ignorer une vibration de moins d'un micron")
	_ok(Footing.slide(Vector2.ZERO, Vector2(1.2e-6, 0), walls).x > 0.0, "conserver un déplacement au-delà d'un micron")
	# Une unité de précision à x = 1, sur un million d'unités de trajet :
	# l'entrée vaut exactement -1e-6, donc elle est hors de la marge ouverte.
	var unit := 1.0 / 1048576.0
	var target := Vector2(1.0 + 1000001.0 * unit, 2)
	_ok(Footing.slide(Vector2(1.0 + unit, 2), target, walls) == target, "borne stricte de la marge d'entrée")
	# Placer le bord à zéro pour pouvoir représenter ces dérives avec Vector2.
	walls.assign([Rect2(0, 1, 2, 2)])
	_ok(Footing.slide(Vector2(-.1e-9, 0), Vector2(.4e-9, 2), walls).y == 2.0, "trajet traité comme parallèle")
	_ok(Footing.slide(Vector2(-.1e-9, 0), Vector2(1.4e-9, 2), walls).y < 1.0, "dérive suffisante pour toucher le haut")


func _levels() -> Array:
	return [Level.STATION, Blueprint.open("res://niveaux/gare-triage.json").level, Blueprint.open("res://niveaux/gare-depot.json").level, Blueprint.open("res://niveaux/saloon-couvre-feu.json").level]


func _world(level: Dictionary) -> World:
	var world := World.new(level)
	world.fitted = true
	world.to_spawn = 0
	return world


func _free(world: World) -> bool:
	return not Footing.blocked(Footing.metres(world.hero.pos), Footing.walls(world.cover, Footing.HERO))


## Le segment parcouru entre-t-il dans un couvert ?
func _crossed(from: Vector2, to: Vector2, walls: Array[Rect2]) -> bool:
	for i in 41:
		if Footing.blocked(from.lerp(to, i / 40.0), walls):
			return true
	return false


## Trente-deux directions, au pas normal et d'un seul geste, contre chaque couvert.
func _ways() -> void:
	for level: Dictionary in _levels():
		for index: int in level.cover.size():
			for turn in 32:
				var way := Vector2.from_angle(turn * TAU / 32.0)
				for quick: bool in [false, true]:
					var world := _world(level)
					var crate := world.cover[index]
					var walls := Footing.walls(world.cover, Footing.HERO)
					var middle := walls[index].get_center()
					var start := (middle - way * 2.2) / Vector2(Footing.X, Footing.Y)
					world.hero.pos = Vec.new(clampf(start.x, 18.0, 382.0), clampf(start.y, 18.0, 682.0))
					world._release_hero()
					var goal := (middle + way * 2.2) / Vector2(Footing.X, Footing.Y)
					var began := Footing.metres(world.hero.pos)
					var clean := true
					for step in (1 if quick else 240):
						var from := Footing.metres(world.hero.pos)
						if quick:
							world.move_hero(goal.x - world.hero.pos.x, goal.y - world.hero.pos.y)
						else:
							world.follow_target(Vec.new(goal.x, goal.y))
						clean = clean and not _crossed(from, Footing.metres(world.hero.pos), walls)
					_ok(clean, "%s couvert %d, direction %d, %s" % [level.title, index, turn, "geste" if quick else "pas"])
					# Jamais coincé : il repart d'où il s'est arrêté.
					var stuck := Footing.metres(world.hero.pos)
					for step in 60:
						world.follow_target(Vec.new(began.x / Footing.X, began.y / Footing.Y))
					_ok(Footing.metres(world.hero.pos).distance_to(stuck) > .3 or stuck.distance_to(began) < .5, "%s couvert %d, direction %d : reste coincé" % [level.title, index, turn])
					# Détruite, elle laisse passer.
					crate.hp = 0.0
					world.cover.erase(crate)
					world.hero.pos = Vec.new(middle.x / Footing.X, middle.y / Footing.Y)
					if index == 0 and _free(world):
						var spot := world.hero.pos.copy()
						world.move_hero(3.0, 0.0)
						_ok(world.hero.pos.x > spot.x + 2.9 or world.hero.pos.x >= 381.9, "passage après destruction")


## Départ sur un couvert, coin entre deux couverts, bords de la zone, hasard.
func _places() -> void:
	seed(7)
	for level: Dictionary in _levels():
		for i in 400:
			var world := _world(level)
			var at := world.cover[i % world.cover.size()].pos
			world.hero.pos = Vec.new(clampf(at.x + randf_range(-60, 60), 18, 382), clampf(at.y + randf_range(-45, 15), 18, 682))
			world.step()
			_ok(_free(world), "%s : départ sur un couvert" % level.title)
	for i in 300:
		# Deux couverts collés, bout à bout ou en équerre, parfois contre le bord.
		var world := _world(Level.STATION)
		var x := 16.0 if i % 3 == 0 else 200.0
		world.cover[0].pos = Vec.new(x, 440)
		world.cover[1].pos = Vec.new(x + 72.0, 440.0 + [0.0, 26.0, 13.0][i % 3])
		world.hero.pos = Vec.new(x + randf_range(0, 70), 500)
		var walls := Footing.walls(world.cover, Footing.HERO)
		var clean := true
		var goal := Vec.new(x + 36.0, 300)
		for step in 300:
			if step % 40 == 0:
				goal = Vec.new(randf_range(0, 400), randf_range(300, 690))
			var from := Footing.metres(world.hero.pos)
			world.follow_target(goal)
			clean = clean and not _crossed(from, Footing.metres(world.hero.pos), walls)
			if step == 150:
				world.special()
			world.step()
			world.phase = &"playing"
		_ok(clean and _free(world), "coin %d" % i)
		var last := world.hero.pos.copy()
		# Un doigt juste derrière les caisses l'y arrête ; il en repart par le côté.
		for step in 360:
			world.follow_target(Vec.new(380, 330) if step < 150 else Vec.new(380, 680))
		_ok(world.hero.pos.y > 640.0, "coin %d : ne revient pas de %.0f, %.0f" % [i, last.x, last.y])


## Marshal et Baron : un couvert posé sur leur chemin les fait contourner.
func _giants() -> void:
	for type: StringName in [&"marshal", &"boss"]:
		for x: int in [40, 90, 150, 200, 260, 320, 370]:
			for shift: int in [-70, -30, 0, 30, 70]:
				var level := Level.trial(type)
				var world := World.new(level, 100 + x + shift)
				world.fitted = true
				world.cover[0].pos = Vec.new(x, 120)
				world.cover[1].pos = Vec.new(clampf(x + 72.0, 30, 370), 150)
				world.to_spawn = 1
				var foe: Body.Foe = null
				var clean := true
				var arrived := false
				for step in 2400:
					world.hero.hp = world.hero.max_hp
					world.shots.clear()
					for crate in world.cover:
						crate.hp = crate.max_hp
					world.step()
					if not foe:
						if world.foes.is_empty():
							continue
						foe = world.foes[0]
						foe.pos.x = clampf(x + shift, foe.radius, 400 - foe.radius)
					clean = clean and not Footing.blocked(Footing.metres(foe.pos), Footing.walls(world.cover, Footing.half(type)))
					arrived = arrived or foe.pos.y >= 700 * (.37 if type == &"marshal" else .23) - .5
				_ok(foe != null and foe.type == type, "%s absent" % type)
				_ok(clean, "%s traverse un couvert, départ %d" % [Level.NAMES[type], x + shift])
				# Entré dans un cul-de-sac entre deux couverts et le bord, il y reste et tire.
				_ok(arrived or (x == 260 and shift == 70), "%s bloqué derrière un couvert, départ %d, arrêté en %.0f, %.0f" % [Level.NAMES[type], x + shift, foe.pos.x, foe.pos.y])


## Parties entières : part du temps où les pieds d'un ennemi sont dans un couvert.
func _games() -> void:
	var args := OS.get_cmdline_user_args()
	var first := int(args[0]) if args else 100
	var count := int(args[1]) if args.size() > 1 else 4
	var seen := {}
	var plans := _levels()
	for level: Dictionary in _levels():
		for type: StringName in Level.NAMES:
			if type == &"veuve":
				continue   # voir tests/arc3.gd
			plans.append(Level.trial(type).merged({cover = level.cover}, true))
	for level: Dictionary in plans:
		for source in range(first, first + count):
			_still.clear()
			var world := World.new(level, source)
			world.fitted = true
			for step in 1500:
				if world.phase != &"playing":
					break
				world.hero.hp = world.hero.max_hp
				for crate in world.cover:
					if step < 900:
						crate.hp = crate.max_hp
				world.follow_target(Vec.new(200.0 + 170.0 * sin(step / 60.0), 530.0 + 140.0 * cos(step / 83.0)))
				world.step()
				_ok(_free(world), "Vesper dans un couvert en partie")
				for foe in world.foes:
					var t: Array = seen.get_or_add(foe.type, [0, 0, 0.0])
					var at := Footing.metres(foe.pos)
					var deep := 0.0
					for wall in Footing.walls(world.cover, Footing.half(foe.type)):
						if Footing._inside(at, wall):
							deep = maxf(deep, minf(minf(at.x - wall.position.x, wall.end.x - at.x), minf(at.y - wall.position.y, wall.end.y - at.y)))
					t[0] += 1
					# Bloqué : presque immobile dix secondes au milieu du terrain.
					var still: Array = _still.get_or_add(foe, [at, 0])
					still[1] = still[1] + 1 if still[0].distance_to(at) < .6 else 0
					if still[1] == 0:
						still[0] = at
					if foe.type not in [&"boss", &"marshal", &"sniper", &"cavalier", &"vane", &"veuve", &"sloane"]:   # Sloane reste derrière sa vitre
						_ok(still[1] < 600, "%s bloqué en %.0f, %.0f" % [Level.NAMES[foe.type], foe.pos.x, foe.pos.y])
					t[1] += int(deep > .02)
					t[2] = maxf(t[2], deep)
	for type: StringName in seen:
		var t: Array = seen[type]
		print("COUVERTS %s : dans un couvert %.2f %% du temps, au pire de %.2f m" % [Level.NAMES[type], 100.0 * t[1] / t[0], t[2]])
		if not Yard.LIFT.has(type):
			_ok(t[1] == 0, "%s traverse un couvert" % Level.NAMES[type])
