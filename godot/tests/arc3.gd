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


func _pane(at: Vector2, id: int, hp := 90.0) -> Body:
	return _body(&"glass", at, hp, id)


func _foe(type: StringName, at: Vector2, id: int, hp := 100.0) -> Body.Foe:
	var foe := Body.Foe.new()
	foe.type = type
	foe.kind = &"enemy"
	foe.id = id
	foe.hp = hp
	foe.max_hp = hp
	foe.pos = Skirmish.spot(at)
	foe.radius = 18.0
	return foe


func _shot(pane: Body, weapon: StringName, damage: float, kind := &"bullet") -> Body.Shot:
	var shot := Body.Shot.new()
	shot.kind = kind
	shot.weapon = weapon
	shot.damage = damage
	shot.flight = Ballistics.Flight.new()
	shot.flight.velocity = Vec.new(0.0, -600.0)
	shot.relay = pane.id
	shot.relay_at = Ricochet.point(pane)
	shot.then_goal = shot.relay_at
	shot.then_line = Ricochet.line(pane) - 60.0
	return shot


func _tap_glass() -> void:
	# La paroi au doigt : la plus proche, dans son cadre, et elle seule.
	var world := _world("3.1")
	world.cover.clear()
	var vitree := _pane(Vector2(2.4, 12.0), 600)
	var voisine := _pane(Vector2(3.4, 12.0), 601)
	var fente := _pane(Vector2(4.2, 12.0), 602, .05)
	var caisse := _body(&"crate", Vector2(1.2, 12.0), 130.0, 603)
	var brisee := _pane(Vector2(4.8, 12.0), 604, 0.0)
	for c: Body in [vitree, voisine, fente, caisse, brisee]:
		world.cover.append(c)
	_ok(Ricochet.panes(world).size() == 3, "les parois debout seules : %d" % Ricochet.panes(world).size())
	_ok(Ricochet.find(world, fente.id) == fente and Ricochet.find(world, brisee.id) == null, "une paroi entamée relaie encore, une brisée non")
	var pied := Yard.project(vitree.pos)
	var demi := Yard.height(pied.y, .75) + 10.0
	var haut := pied.y - Yard.height(pied.y, 2.3) - 8.0
	_ok(Ricochet.tapped(world, Vec.new(pied.x, pied.y)) == vitree, "le doigt sur les pieds de la paroi la vise")
	_ok(Ricochet.tapped(world, Vec.new(pied.x, pied.y + 8.0)) == vitree, "jusqu'à 8 unités sous ses pieds")
	_ok(Ricochet.tapped(world, Vec.new(pied.x, pied.y + 8.05)) == null, "pas plus bas")
	_ok(Ricochet.tapped(world, Vec.new(pied.x, haut)) == vitree, "la limite haute est incluse")
	_ok(Ricochet.tapped(world, Vec.new(pied.x, haut - .05)) == null, "pas au-dessus")
	_ok(Ricochet.tapped(world, Vec.new(pied.x - demi + .01, pied.y)) == vitree, "juste dans le bord gauche")
	_ok(Ricochet.tapped(world, Vec.new(pied.x - demi - .01, pied.y)) == null, "juste hors du bord gauche")
	_ok(Ricochet.tapped(world, Vec.new(pied.x + (Yard.project(voisine.pos).x - pied.x) * .55, pied.y)) == voisine, "entre deux parois, la plus proche")
	_ok(Ricochet.tapped(world, Vec.new(Yard.project(brisee.pos).x + demi + 3.0, pied.y)) == null, "au-delà de la dernière, rien")
	voisine.pos = vitree.pos.copy()
	_ok(Ricochet.tapped(world, pied) == vitree, "à égalité, la première paroi garde la priorité")
	# Ancrer le pied à x = 0 pour tester l'égalité sans arrondi de la soustraction.
	vitree.pos = Vec.new(0.0, 700.0)
	pied = Yard.project(vitree.pos)
	_ok(Ricochet.tapped(world, Vec.new(pied.x + Yard.height(pied.y, .75) + 10.0, pied.y)) == vitree, "la limite droite est incluse")


func _reach_glass() -> void:
	# Le relais : qui la balle atteint par la paroi.
	var world := _world("3.1")
	world.cover.clear()
	world.hero.pos = Skirmish.spot(Vector2(2.6, 8.0))
	var relais := _pane(Vector2(3.6, 12.0), 610)
	world.cover.append(relais)
	var vise := _foe(&"bandit", Vector2(4.6, 16.0), 7)
	world.foes.append(vise)
	_ok(Ricochet.reaches(world, relais, vise), "l'ennemi derrière la paroi est atteignable par elle")
	_ok(world._masked(vise), "mais plus en direct")
	_ok(Ricochet.useful(world, relais), "elle mérite d'être signalée")
	_ok(Ricochet.pick(world, relais) == 7, "et désigne l'ennemi caché")
	_ok(not Ricochet.reaches(world, relais, _foe(&"bandit", Vector2(3.94, 16.0), 8)), "collé à elle : 0,34 m d'écart ne suffit pas")
	_ok(not Ricochet.reaches(world, relais, _foe(&"bandit", Vector2(3.945, 16.0), 9)), "ni 0,345 m")
	_ok(Ricochet.reaches(world, relais, _foe(&"bandit", Vector2(3.955, 16.0), 10)), "0,355 m suffit")
	var plaque := _body(&"steel", Vector2(4.1, 14.0), 1.0, 611)
	world.cover.append(plaque)
	_ok(not Ricochet.reaches(world, relais, vise), "l'acier arrête la balle après le verre")
	_ok(Ricochet.reaches(world, relais, _foe(&"veuve", Vector2(4.6, 16.0), 11)), "sauf pour la Veuve, que le verre débusque")
	# Une barrière basse laisse passer le tir au torse, mais pas un tir au sol.
	plaque.boxes = [Rect2(-.7, -.25, 1.4, .25)]
	_ok(Ricochet.reaches(world, relais, vise), "par-dessus la barrière basse")


func _own_shelter() -> void:
	# Son propre abri ne compte pas sur le trajet vers la paroi.
	var world := _world("3.3")
	var rocher: Body = null
	for c in world.cover:
		if c.sort == &"steel":
			rocher = c
			break
	world.cover.clear()
	world.foes.clear()
	var poste := Footing.metres(rocher.pos)
	world.hero.pos = Skirmish.spot(poste + Vector2(0.0, 0.8))
	world.cover.append(rocher)
	var lointaine := _pane(poste + Vector2(0.0, -3.0), 620)
	world.cover.append(lointaine)
	var cible := _foe(&"bandit", poste + Vector2(1.0, -5.0), 12)
	world.foes.append(cible)
	_ok(Ricochet.reaches(world, lointaine, cible), "accoudé à son rocher, Vesper vise par la paroi")
	var barrage := _body(&"steel", poste + Vector2(0.0, -1.5), 1.0, 621)
	barrage.boxes = rocher.boxes
	barrage.base = rocher.base
	world.cover.append(barrage)
	_ok(not Ricochet.reaches(world, lointaine, cible), "un autre rocher sur le trajet l'arrête")


func _pick_target() -> void:
	# Le choix de l'ennemi par la paroi.
	var world := _world("3.1")
	world.cover.clear()
	world.hero.pos = Skirmish.spot(Vector2(2.6, 8.0))
	var relais := _pane(Vector2(3.6, 12.0), 630)
	world.cover.append(relais)
	_ok(Ricochet.pick(world, relais) == -1, "sans ennemi, personne à désigner")
	world.foes.append(_foe(&"bandit", Vector2(4.6, 16.0), 12, 0.0))
	_ok(Ricochet.pick(world, relais) == -1, "un ennemi abattu ne compte pas")
	world.foes.append(_foe(&"bandit", Vector2(4.6, 15.5), 13))
	_ok(Ricochet.pick(world, relais, 13) == 13, "l'ennemi déjà visé garde la paroi")
	_ok(Ricochet.pick(world, relais, 55) == 13, "un visé disparu cède au seul atteignable")
	world.foes.clear()
	var cache := _foe(&"bandit", Vector2(4.6, 16.0), 14)
	var vu := _foe(&"bandit", Vector2(5.0, 12.5), 15)
	world.foes.append(cache)
	world.foes.append(vu)
	_ok(world._masked(cache) and not world._masked(vu), "l'un caché derrière la paroi, l'autre vu")
	_ok(Ricochet.pick(world, relais) == 14, "le caché passe avant le plus proche")
	_ok(Ricochet.pick(world, relais, vu.id) == vu.id, "une cible conservée passe même avant le caché")
	world.foes.clear()
	world.foes.append(vu)
	_ok(not Ricochet.useful(world, relais), "sans ennemi caché, la paroi ne sert à rien")
	world.foes.clear()
	var proche := _foe(&"bandit", Vector2(5.0, 12.5), 1)
	var distant := _foe(&"bandit", Vector2(5.2, 13.0), 0)
	world.foes.append(proche)
	world.foes.append(distant)
	_ok(not world._masked(proche) and not world._masked(distant), "tous deux vus en direct")
	_ok(Ricochet.pick(world, relais) == 1, "à parité, le plus proche de la paroi")
	distant.pos = proche.pos.copy()
	_ok(Ricochet.pick(world, relais) == 1, "à distance égale, le premier reste visé")


func _bounce() -> void:
	# Le rebond, pièce par pièce.
	var world := _world("3.1")
	world.cover.clear()
	world.hero.pos = Skirmish.spot(Vector2(2.6, 8.0))
	var vitraille := _pane(Vector2(3.6, 12.0), 640)
	world.cover.append(vitraille)
	var ennemi := _foe(&"bandit", Vector2(4.6, 16.0), 7)
	world.foes.append(ennemi)
	var balle := _shot(vitraille, &"revolver", 20.0)
	balle.then_foe = 7
	_ok(Ricochet.bounce(world, balle), "la balle repart")
	_ok(balle.bounced and balle.free and balle.relay == -1 and balle.over == vitraille.id, "marquée rebondie, libre, sans relais, sur la paroi")
	_ok(not balle.over_rock, "un bandit reste sous ses abris")
	_ok(is_equal_approx(balle.damage, 32.0), "prise à revers : 1,6 fois les dégâts")
	_ok(is_equal_approx(vitraille.hp, 70.0), "le revolver retire 20 points à la paroi")
	_ok(world.events.any(func(e: Dictionary) -> bool: return e.type == &"glass_hit" and is_equal_approx(e.point.x, balle.relay_at.x) and is_equal_approx(e.point.y, balle.relay_at.y)), "le verre touché se signale au point de rebond")
	var visee := Yard.project(ennemi.pos)
	var but := Vector2(visee.x, visee.y - Yard.height(visee.y, world._chest(ennemi)))
	var trajet := but - balle.relay_at
	var portee := maxf(1.0, trajet.length())
	_ok(is_equal_approx(balle.flight.point.x, balle.relay_at.x) and is_equal_approx(balle.flight.point.y, balle.relay_at.y), "elle repart du point de rebond")
	_ok(is_equal_approx(balle.flight.velocity.x, trajet.x / portee * 600.0) and is_equal_approx(balle.flight.velocity.y, trajet.y / portee * 600.0), "vers le torse de l'ennemi, à même allure")
	_ok(is_equal_approx(balle.line, Yard.project(vitraille.pos).y) and is_equal_approx(balle.origin_line, balle.line) and is_equal_approx(balle.goal_line, visee.y), "les lignes du trajet brisé")
	_ok(is_equal_approx(balle.sink, (visee.y - balle.line) * 600.0 / portee), "et sa descente vers la ligne de but")
	_ok(is_equal_approx(balle.pos.x, Yard.inverse(Vec.new(balle.relay_at.x, balle.line)).x) and is_equal_approx(balle.pos.y, Yard.inverse(Vec.new(balle.relay_at.x, balle.line)).y), "sa position au sol part de la paroi")
	_ok(absf(balle.ttl - (portee / 600.0 + .15)) < .0045, "il lui reste le temps de vol, un peu de marge")
	world.hero_bounce = true
	var lunette := _shot(vitraille, &"revolver", 20.0)
	lunette.then_foe = 7
	Ricochet.bounce(world, lunette)
	_ok(is_equal_approx(lunette.damage, 40.0), "la Lunette de la Veuve double la prise à revers")
	world.foes.clear()
	world.foes.append(_foe(&"veuve", Vector2(4.6, 16.0), 8))
	var vers_la_veuve := _shot(vitraille, &"revolver", 20.0)
	vers_la_veuve.then_foe = 8
	Ricochet.bounce(world, vers_la_veuve)
	_ok(vers_la_veuve.over_rock, "après le verre, les rochers n'arrêtent plus la balle vers la Veuve")
	world.foes.clear()
	world.foes.append(_foe(&"bandit", Vector2(4.6, 16.0), 0))
	var premiere := _shot(vitraille, &"revolver", 20.0)
	premiere.then_foe = 0
	_ok(Ricochet.bounce(world, premiere), "un ennemi d'identifiant nul reste un but")
	world.foes.clear()
	world.foes.append(_foe(&"bandit", Vector2(4.6, 16.0), 3, 0.05))
	var presque := _shot(vitraille, &"revolver", 20.0)
	presque.then_foe = 3
	Ricochet.bounce(world, presque)
	_ok(presque.flight.velocity.x > 0.0, "un ennemi à peine vivant reste visé après le verre")
	world.foes.clear()
	world.foes.append(_foe(&"bandit", Vector2(4.6, 16.0), 4, 0.0))
	var cadavre := _shot(vitraille, &"revolver", 20.0)
	cadavre.then_foe = 4
	vitraille.hp = 90.0
	world.foes.append(_foe(&"bandit", Vector2(4.6, 16.0), 5))
	Ricochet.bounce(world, cadavre)
	_ok(cadavre.bounced and cadavre.flight.velocity.x == 0.0, "ni un mort ni un autre ennemi ne redirigent le rebond")
	Ricochet.bounce(world, _shot(vitraille, &"carbine", 20.0))
	_ok(is_equal_approx(vitraille.hp, 50.0), "revolver et carabine retirent chacun 20 points")
	var jumelles := _pane(Vector2(3.6, 12.0), 641)
	world.cover.append(jumelles)
	Ricochet.bounce(world, _shot(jumelles, &"dual", 20.0))
	_ok(is_equal_approx(jumelles.hp, 60.0), "les jumeaux rongent une fois et demie")
	var escopette := _pane(Vector2(3.6, 12.0), 642)
	world.cover.append(escopette)
	_ok(not Ricochet.bounce(world, _shot(escopette, &"shotgun", 20.0)), "les plombs ne rebondissent pas")
	_ok(is_equal_approx(escopette.hp, 30.0), "le fusil à pompe use du triple")
	_ok(world.events.all(func(e: Dictionary) -> bool: return e.type != &"shards"), "une paroi qui tient n'éclate pas")
	var crache := _pane(Vector2(3.6, 12.0), 643)
	world.cover.append(crache)
	var ennemie := _shot(crache, &"", 20.0, &"enemyBullet")
	ennemie.then_goal = ennemie.relay_at + Vector2(0.3, 0.0)
	ennemie.then_line = Ricochet.line(crache) - 0.4
	_ok(Ricochet.bounce(world, ennemie), "la balle ennemie repart par la paroi")
	_ok(is_equal_approx(crache.hp, 70.0), "d'une arme inconnue, l'usure est simple")
	var court := ennemie.then_goal - ennemie.relay_at
	_ok(is_equal_approx(ennemie.flight.velocity.x, court.x * 600.0), "sur un mini-trajet, même allure")
	_ok(is_equal_approx(ennemie.sink, (ennemie.then_line - Ricochet.line(crache)) * 600.0), "et même descente")
	_ok(absf(ennemie.ttl - (1.0 / 600.0 + .15)) < .0045, "temps de vol minimal et marge")
	var eclatee := _pane(Vector2(3.6, 12.0), 644, 0.0)
	world.cover.append(eclatee)
	var perdue := _shot(eclatee, &"revolver", 20.0)
	var verre_touche := world.events.filter(func(e: Dictionary) -> bool: return e.type == &"glass_hit").size()
	_ok(Ricochet.bounce(world, perdue) and perdue.relay == -1, "une paroi brisée ne retient pas la balle arrivée")
	_ok(world.events.filter(func(e: Dictionary) -> bool: return e.type == &"glass_hit").size() == verre_touche, "elle ne compte pas comme verre touché")


func _shards() -> void:
	# Les éclats du verre brisé.
	var world := _world("3.1")
	world.cover.clear()
	world.hero.pos = Skirmish.spot(Vector2(1.0, 8.0))
	var brisante := _pane(Vector2(3.6, 12.0), 650)
	world.cover.append(brisante)
	var temoin := _foe(&"bandit", Vector2(3.6, 13.0), 20)
	world.foes.append(temoin)
	Ricochet.damage(world, brisante, 10.0, true)
	_ok(is_equal_approx(temoin.hp, 100.0) and is_equal_approx(brisante.hp, 80.0), "une paroi qui tient n'éclate pas")
	_ok(world.events.filter(func(e: Dictionary) -> bool: return e.type == &"shards").is_empty(), "pas d'éclats sans brisure")
	brisante.hp = 0.0
	Ricochet.damage(world, brisante, 50.0, true)
	_ok(is_equal_approx(temoin.hp, 100.0), "une paroi déjà morte n'éclate pas")
	brisante.hp = .05
	Ricochet.damage(world, brisante, 0.0, true)
	_ok(is_equal_approx(temoin.hp, 100.0), "une paroi entamée qui tient n'éclate pas")
	brisante.hp = 90.0
	Ricochet.damage(world, brisante, 90.0)
	_ok(brisante.hp <= 0.0 and is_equal_approx(temoin.hp, 100.0), "l'usure seule la casse, sans éclats")
	world.foes.clear()
	world.foes.append(_foe(&"bandit", Vector2(3.6, 13.0), 21))
	world.foes.append(_foe(&"bandit", Vector2(3.6, 14.75), 22))
	world.foes.append(_foe(&"bandit", Vector2(3.6, 14.85), 23))
	world.foes.append(_foe(&"bandit", Vector2(3.6, 15.5), 24))
	world.foes.append(_foe(&"bandit", Vector2(3.6, 13.0), 25, 0.05))
	world.foes.append(_foe(&"bandit", Vector2(3.6, 13.0), 26, 0.0))
	brisante.hp = 90.0
	Ricochet.damage(world, brisante, 90.0, true)
	_ok(is_equal_approx(world.foes[0].hp, 55.0), "à un mètre, 45 de dégâts")
	_ok(is_equal_approx(world.foes[1].hp, 55.0), "à 2,75 m, touché")
	_ok(is_equal_approx(world.foes[2].hp, 100.0), "à 2,85 m, épargné")
	_ok(is_equal_approx(world.foes[3].hp, 100.0), "à 3,5 m, hors de portée")
	_ok(world.foes[4].hp <= 0.0, "un blessé meurt des éclats")
	_ok(world.kills == 1, "un mort déjà compté n'est pas tué deux fois")
	var eclats := world.events.filter(func(e: Dictionary) -> bool: return e.type == &"shards")
	_ok(eclats.size() == 1 and is_equal_approx(eclats[0].radius, 2.8 / Footing.X), "le cercle des éclats")
	world = _world("3.1")
	world.cover.clear()
	world.foes.clear()
	var facette := _pane(Vector2(3.6, 12.0), 660)
	world.cover.append(facette)
	world.hero.pos = Skirmish.spot(Vector2(3.6, 10.45))
	Ricochet.damage(world, facette, 90.0, true)
	_ok(is_equal_approx(world.hero.hp, 86.0), "à 1,55 m, Vesper prend 14")
	world.hero.pos = Skirmish.spot(Vector2(3.6, 10.35))
	facette.hp = 90.0
	Ricochet.damage(world, facette, 90.0, true)
	_ok(is_equal_approx(world.hero.hp, 86.0), "à 1,65 m, il est épargné")
	world.hero.pos = Skirmish.spot(Vector2(3.6, 11.0))
	world.hero.hp = .05
	facette.hp = 90.0
	Ricochet.damage(world, facette, 90.0, true)
	_ok(world.hero.hp <= 0.0, "déjà blessé, les éclats l'achèvent")
	var subis := world.events.filter(func(e: Dictionary) -> bool: return e.type == &"hero_hit").size()
	world.hero.hp = 0.0
	facette.hp = 90.0
	Ricochet.damage(world, facette, 90.0, true)
	_ok(world.events.filter(func(e: Dictionary) -> bool: return e.type == &"hero_hit").size() == subis, "déjà mort, pas de coup de plus")


func _run() -> void:
	for n: String in ["portes", "mine", "puits", "nid"]:
		var read := Blueprint.open("res://niveaux/arc3-%s.json" % n)
		_ok(read.errors.is_empty(), "%s se lit : %s" % [n, read.errors])
	_aguerri()

	# La paroi.
	var world := _world("3.1")
	var panes := Ricochet.panes(world)
	_ok(panes.size() >= 2, "le premier niveau a ses parois : %d" % panes.size())
	var pane: Body = panes[0]
	_ok(is_equal_approx(pane.max_hp, 90.0), "une paroi neuve tient 90")
	var ancrage := Yard.project(pane.pos)
	_ok(is_equal_approx(Ricochet.point(pane).x, ancrage.x) and is_equal_approx(Ricochet.point(pane).y, ancrage.y - Yard.height(ancrage.y, 1.1)), "le point de rebond, à 1,1 m du sol de la paroi")
	_ok(is_equal_approx(Ricochet.line(pane), ancrage.y), "la ligne de la paroi est celle de ses pieds")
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

	_tap_glass()
	_reach_glass()
	_own_shelter()
	_pick_target()
	_bounce()
	_shards()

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


func _aguerri() -> void:
	var bare := _world("3.3")
	bare.veteran = true
	Grit.harden(bare, 3)
	_ok(bare.grit and bare.foe_toughness == 1.0 and bare.foe_haste == 1.0 and bare.foe_harm == 1.0 and bare.boss_toughness == 1.0 and bare.grit_gear == 0.0, "Aguerri sans équipement : ennemis inchangés")
	_ok(int(bare.config.get("cap", 0)) == int(_world("3.3").config.get("cap", 0)), "et pas un de plus à la fois")
	for case: Array in [[2, true, true], [3, true, true], [4, true, true], [5, true, true], [1, true, false], [3, false, false]]:
		var world := _world("3.3")
		world.veteran = case[1]
		world.upgrade(Campaign.UPGRADES[&"damage_1"][3])
		world.upgrade(Route.ITEMS[&"ceramic"].gain)
		Grit.harden(world, case[0])
		var hard: bool = case[2]
		_ok(world.grit == hard and (world.foe_toughness > 1.0) == hard and (world.foe_haste < 1.0) == hard and (world.foe_harm > 1.0) == hard,
			"arc %d, aguerri %s : durci %s" % case)

