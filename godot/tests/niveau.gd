extends SceneTree
## Lecteur de niveaux, visée qui évite les ennemis masqués, couverts assemblés.
##   godot --headless --path godot -s tests/niveau.gd
## Avec un affichage, vérifie aussi les silhouettes sur les pixels des couverts.

const PATH := "res://niveaux/gare-triage.json"
var _checks := 0
var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _ok(right: bool, message: String) -> void:
	_checks += 1
	if not right:
		_failures += 1
		print("ÉCHEC ", message)


func _run() -> void:
	_reader()
	_waves()
	_aim()
	if DisplayServer.get_name() != "headless":
		await _pixels()
	print("NIVEAU %d vérifications, %d échecs" % [_checks, _failures])
	quit(1 if _failures else 0)


## Le premier lampadaire, où que soient les autres pièces.
func _lamp(plan: Dictionary) -> Dictionary:
	return plan.decor.filter(func(d: Dictionary) -> bool: return d.piece == "lampadaire")[0]


func _reader() -> void:
	var good := Blueprint.open(PATH)
	_ok(good.errors.is_empty(), "le Triage est valide : %s" % "; ".join(good.errors))
	var cases := {
		"format": func(p: Dictionary) -> void: p.format = 2.0,
		"champ manquant : graine": func(p: Dictionary) -> void: p.erase("graine"),
		"kit inconnu": func(p: Dictionary) -> void: p.kit = "lune",
		"ambiance inconnue": func(p: Dictionary) -> void: p.ambiance = "midi",
		"matière inconnue": func(p: Dictionary) -> void: p.sol.matiere = "neige",
		"voies doit être": func(p: Dictionary) -> void: p.sol.voies = "trois",
		"pièce inconnue": func(p: Dictionary) -> void: p.decor[0].piece = "fusée",
		"non multiple": func(p: Dictionary) -> void: p.decor[3].z = [24.0, 37.0],
		"empiète": func(p: Dictionary) -> void: _lamp(p).x = 2.0,
		"x doit être un nombre": func(p: Dictionary) -> void: _lamp(p).x = "gauche",
		"hors de la zone": func(p: Dictionary) -> void: p.couverts[0].z = 12.0,
		"contact absent": func(p: Dictionary) -> void: p.couverts[0].erase("contact"),
		"passage bloqué": func(p: Dictionary) -> void:
			for x: float in [-.6, .6, 1.8]:
				p.couverts.append({piece = "caisse", x = x, z = 20.4, contact = "caisse"}),
		"pv doit être": func(p: Dictionary) -> void: p.ennemis.pv = -1.0,
		"max_presents": func(p: Dictionary) -> void: p.ennemis.max_presents = 2.5,
		"dernier inconnu": func(p: Dictionary) -> void: p.ennemis.dernier = "shérif",
		"pas les deux": func(p: Dictionary) -> void: p.tirage = {},
		"ennemi inconnu": func(p: Dictionary) -> void: p.vagues[0].composition = {"cactus": 2.0},
		"formation inconnue": func(p: Dictionary) -> void: p.vagues[0].formation = "carré",
		"cadence": func(p: Dictionary) -> void: p.vagues[1].cadence = 0.0,
		"zone : seule": func(p: Dictionary) -> void: p.zone.avant = 6.0,
		"types attendus": func(p: Dictionary) -> void:
			p.erase("vagues")
			p.tirage = {total = 5.0},
	}
	for expected: String in cases:
		var it := Blueprint.new()
		it.plan = good.plan.duplicate(true)
		cases[expected].call(it.plan)
		it.read()
		_ok("\n".join(it.errors).contains(expected), "erreur « %s » attendue, reçu : %s" % [expected, "; ".join(it.errors)])
		_ok(it.level.is_empty(), "aucun niveau produit malgré l'erreur « %s »" % expected)


func _waves() -> void:
	for source in 12:
		var level: Dictionary = Blueprint.open(PATH).level
		var world := World.new(level, source)
		world.fitted = true
		var seen := {}
		var counts := [{}, {}]
		var most := 0
		var through := 0
		for step in 9000:
			world.hero.hp = world.hero.max_hp
			world.follow_target(Vec.new(200.0 + 150.0 * sin(step / 40.0), 600.0))
			world.step()
			for shot: Body.Shot in world.shots + world.foe_shots:
				if shot.flight.point.to_vector() == shot.flight.origin.to_vector():
					continue   # à peine tirée, canon devant la caisse : arrêtée au pas suivant
				var goal := Yard.project(world.hero.pos).y if shot.kind == &"enemyBullet" else shot.goal_line
				for crate in world.cover:
					var feet := Yard.project(crate.pos).to_vector()
					if crate.hp > 0.0 and feet.y > minf(shot.origin_line, goal) and feet.y < maxf(shot.origin_line, goal):
						var at := (shot.flight.point.to_vector() - feet) / Yard.height(feet.y, 1.0)
						through += int(crate.boxes.any(func(b: Rect2) -> bool: return b.has_point(at)))
			most = maxi(most, world.foes.size())
			for foe in world.foes:
				if not seen.has(foe.id):
					seen[foe.id] = true
					counts[world.wave - 1][foe.type] = counts[world.wave - 1].get(foe.type, 0) + 1
			if world.phase != &"playing":
				break
		_ok(world.phase == &"levelComplete", "graine %d : niveau terminé" % source)
		_ok(through == 0, "graine %d : %d balles dans un couvert" % [source, through])
		_ok(most <= 3, "graine %d : %d ennemis présents" % [source, most])
		_ok(counts == [{&"bandit": 6, &"robot": 2}, {&"bandit": 5, &"robot": 3}] or counts[0].get(&"bandit") == 6 and counts[0].get(&"robot") == 2 and counts[1].get(&"bandit") == 5 and counts[1].get(&"robot") == 3,
			"graine %d : composition %s" % [source, counts])


func _foe(world: World, x: float, y: float) -> Body.Foe:
	var foe := Body.Foe.new()
	world._enlist(foe, &"enemy", Vec.new(x, y), 16.0, 40.0)
	foe.type = &"bandit"
	world.foes.append(foe)
	return foe


func _aim() -> void:
	var world := World.new()
	world.fitted = true
	world.to_spawn = 0
	world.cover.resize(1)
	world.cover[0].pos = Vec.new(200, 440)
	world.hero.pos = Vec.new(222, 610)
	var hidden := _foe(world, 186, 330)
	_ok(world.aimed_foe() == hidden, "seul et masqué : visé quand même")
	var free := _foe(world, 260, 150)
	_ok(world._masked(hidden) and not world._masked(free), "masque bien calculé : %s, %s" % [world._masked(hidden), world._masked(free)])
	_ok(world.aimed_foe() == free, "l'ennemi dégagé, plus loin, passe devant")
	world.select_target(hidden.id)
	_ok(world.aimed_foe() == hidden, "le choix au doigt reste prioritaire")
	world.target_id = -1
	world.cover[0].hp = 0.0
	_ok(world.aimed_foe() == hidden, "caisse détruite : le plus proche")
	world.cover[0].hp = 46.0
	world.fitted = false
	_ok(world.aimed_foe() == hidden, "règle d'origine inchangée hors de la gare")
	# Sans cible, pas de balle gâchée dans la caisse ; le reste tire toujours.
	world = World.new()
	world.fitted = true
	world.to_spawn = 0
	world.cover.resize(1)
	world.cover[0].pos = Vec.new(200, 440)
	world.hero.pos = Vec.new(190, 610)
	_ok(world._holds(), "sans cible devant une caisse : retient son tir")
	_foe(world, 390, 100)
	for i in 60:
		world.foes[0].pos = Vec.new(390, 100)
		world.step()
	_ok(world.shots.is_empty() and world.cover[0].hp == 46.0, "une seconde sans tir ni dégât à la caisse")
	world.foes[0].pos = Vec.new(200, 330)
	world.foes[0].move = null
	_ok(not world._holds(), "cible masquée : tire comme avant")
	world.step()
	_ok(world.shots.size() == 1, "tir immédiat quand la cible arrive")
	world.foes.clear()
	world.aim_toward(.2, -1.0)
	_ok(not world._holds(), "visée au stick : tire toujours")
	world.aim_toward(0.0, 0.0)
	world.hero.pos = Vec.new(330, 610)
	_ok(not world._holds(), "sans cible ni caisse devant : tire comme avant")
	world.fitted = false
	world.hero.pos = Vec.new(190, 610)
	_ok(not world._holds(), "règle d'origine inchangée")
	# Le masque annonce ce que fait vraiment la balle.
	var wrong := 0
	var total := 0
	for x in range(150, 251, 10):
		for y in range(500, 681, 20):
			for spot: Array in [[200, 330], [228, 150], [180, 60]]:
				var trial := World.new()
				trial.fitted = true
				trial.to_spawn = 0
				trial.cover.resize(1)
				trial.cover[0].pos = Vec.new(200, 440)
				trial.hero.pos = Vec.new(x, y)
				var foe := _foe(trial, spot[0], spot[1])
				foe.hp = 9999.0
				trial.target_id = foe.id
				if trial.aimed_foe() != foe:
					continue
				var masked := trial._masked(foe)
				trial._fire_hero()
				var stopped := false
				for step in 200:
					trial._update_shots()
					for event in trial.events:
						stopped = stopped or event.type == &"impact" and event.target.kind == &"cover"
					trial.events = []
				total += 1
				wrong += int(stopped != masked)
	print("masque annoncé et balle réelle : %d désaccords sur %d" % [wrong, total])
	_ok(wrong <= total * .02, "masque fidèle à la balle")


## Silhouette de tir comparée aux pixels opaques du couvert assemblé.
func _pixels() -> void:
	var it := Blueprint.open(PATH)
	var kit := Kit.new(it)
	var world := World.new(it.level)
	var i := 0
	for p in it.pieces:
		if not p.cover:
			continue
		var prop := kit.cover(p)
		root.add_child(prop.view)
		await process_frame
		await RenderingServer.frame_post_draw
		var ink: Image = prop.view.get_texture().get_image()
		var crate := world.cover[i]
		i += 1
		var feet := Yard.project(crate.pos)
		_ok(absf(feet.y - Yard.HORIZON - Yard.SIGHT / p.z0) < .01, "%s : pieds à leur place" % p.name)
		var metre := Yard.height(feet.y, 1.0)
		var both := 0
		var either := 0
		for y in ink.get_height():
			for x in ink.get_width():
				var at: Vector2 = (Vector2(x + .5, y + .5) / kit.grain + prop.box.position) / metre
				var solid := crate.boxes.any(func(b: Rect2) -> bool: return b.has_point(at))
				var drawn := ink.get_pixel(x, y).a > .5
				both += int(solid and drawn)
				either += int(solid or drawn)
		print("%s : silhouette de tir et dessin communs à %.1f %%" % [p.name, 100.0 * both / either])
		_ok(both > either * .93, "%s : silhouette fidèle" % p.name)
