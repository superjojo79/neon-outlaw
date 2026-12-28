extends "res://tests/joystick.gd"
## Les deux pouces dans le prototype : balayer esquive des deux côtés, où que le doigt parte ;
## déplacer, désigner et toucher un bouton restent ce qu'ils sont.
##   godot --path godot -s tests/gestes.gd

const STARTS := {"gauche, au bord": Vector2(40, 600), "gauche, milieu": Vector2(130, 560), "droite, milieu": Vector2(250, 560),
	"droite, sur Recharger": Vector2(-44, -210), "droite, sur l'arme": Vector2(-44, -134), "droite, sur l'attaque": Vector2(-44, -58)}
var _main: Node
var _failed := 0
var _lost := 0


func _ok(good: bool, what: String) -> void:
	if not good:
		_failed += 1
		print("ÉCHEC ", what)


## Attend `ms` de temps réel, comme un vrai doigt.
func _pass(ms: int) -> void:
	var until := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < until:
		await process_frame


func _calm() -> void:
	var w: World = _main.world
	await _finger(3, Vector2(1, 1), false)
	var since := Time.get_ticks_msec()
	while w.dodge_left > 0.0 or w._dodge_rest > 0.0 or w.swap_left > 0.0:
		if not _main.playing:
			_lost += 1
			_main._play()          # la fenêtre a perdu le focus : le jeu s'est mis en pause
		if Time.get_ticks_msec() - since > 5000:
			_ok(false, "le jeu n'avance plus : %s" % [[w.phase, w.dodge_left, w._dodge_rest, w.swap_left, w.browsing]])
			break
		await process_frame
	if not _main.playing:
		_lost += 1
		_main._play()
	w.hero.pos = Skirmish.spot(Vector2(2.87, 14.0))
	w.hero.hp = 100.0
	w.foes.clear()
	w.foe_shots.clear()


## Trajet `way` en `ms`, par petits pas. Rend l'esquive obtenue : -1, 0 ou 1.
func _stroke(index: int, at: Vector2, way: Vector2, ms: int, rest := 0) -> int:
	var w: World = _main.world
	await _finger(index, at, true)
	await _pass(rest)
	var began := Time.get_ticks_msec()
	var got := 0
	while true:
		var part := minf(1.0, float(Time.get_ticks_msec() - began) / ms)
		await _slide(index, at + way * part)
		if w.dodge_left > 0.0:
			got = w.dodge_way
		if part >= 1.0:
			break
	await process_frame
	await _finger(index, at + way, false)      # vers l'éventail, l'esquive part au lever
	if w.dodge_left > 0.0:
		got = w.dodge_way
	return got


func _run() -> void:
	# Un balayage se juge à sa durée : sans carte graphique, dessiner allonge chaque image jusqu'à
	# doubler celle du geste, et l'esquive partie du bouton d'arme (moins de 170 ms) échouait à tort.
	RenderingServer.render_loop_enabled = false
	_main = load("res://main.tscn").instantiate()
	root.add_child(_main)
	if _main.settings.on(&"stick"):
		_main._change(&"stick")
	_main.open_trials()
	_main.choose(_main.ARENA)
	_main.world.to_spawn = 1
	_main.world.config = _main.world.config.merged({cap = 0}, true)
	_main._play()
	var size: Vector2 = _main.hud.controls.size
	for held: bool in [false, true]:
		for where: String in STARTS:
			var at: Vector2 = STARTS[where]
			if at.x < 0.0:
				at += size + _main.hud.controls.global_position
			for side: int in [-1, 1]:
				await _calm()
				var gun: StringName = _main.world.weapon
				if held:
					await _finger(5, Vector2(100, 640), true)
				var got: int = await _stroke(1, at, Vector2(100.0 * side, -16.0), 110)
				if held:
					await _finger(5, Vector2(100, 640), false)
				_ok(got == side, "%s, vers la %s%s : %d" % [where, "gauche" if side < 0 else "droite", ", l'autre pouce posé" if held else "", got])
				_ok(_main.world.weapon == gun, "%s : le balayage ne touche pas le bouton" % where)
	var w: World = _main.world
	# Déplacer sans brusquerie n'esquive pas, et Vesper suit.
	for ms: int in [350, 600]:
		await _calm()
		var x := w.hero.pos.x
		_ok(await _stroke(0, Vector2(80, 600), Vector2(90, 0), ms) == 0 and w.hero.pos.x > x + 30.0, "déplacement en %d ms" % ms)
	# Désigner d'un toucher, des deux côtés.
	for x: float in [1.4, 4.4]:
		await _calm()
		w._spawn(&"bandit")
		var foe: Body.Foe = w.foes[-1]
		foe.pos = Skirmish.spot(Vector2(x, 9.0))
		foe.mind = Skirmish.Mind.new()
		foe.mind.state = &"rest"
		foe.mind.left = INF
		w.target_id = -1
		var spot := Yard.project(foe.pos).to_vector() - Vector2(0, 14 + _main._top)
		await _finger(1, spot, true)
		await _pass(50)
		await _finger(1, spot, false)
		_ok(w.target_id == foe.id, "toucher à x=%.1f désigne" % x)
	# Éventail des armes, bouton à droite puis à gauche (joystick).
	for stick: bool in [false, true]:
		if _main.settings.on(&"stick") != stick:
			_main._change(&"stick")
		await _pass(60)
		await _fans("joystick" if stick else "doigt")
	_main._change(&"stick")
	await _pass(60)
	# Lunette : le doigt déjà posé ne tire pas en se levant.
	await _calm()
	w._spawn(&"bandit")
	w.foes[-1].pos = Skirmish.spot(Vector2(2.9, 4.0))
	w.foes[-1].hp = 1e6
	w.weapon = &"carbine"
	w.finish.gauge = 1.0
	await _finger(0, Vector2(100, 640), true)
	_main._start_special()
	await _finger(0, Vector2(100, 640), false)
	await _pass(80)
	_ok(w.finish.kind == &"scope", "la lunette reste ouverte")
	await _finger(1, Vector2(200, 600), true)
	await _pass(40)
	await _finger(1, Vector2(200, 600), false)
	await _pass(60)
	_ok(w.finish.kind == &"scope", "un effleurement ne tire pas")
	await _stroke(1, Vector2(200, 600), Vector2(20, -30), 200)
	await _pass(60)
	_ok(w.finish.kind != &"scope", "viser puis lever tire")
	print("GESTES %d échecs, %d pauses de focus" % [_failed, _lost])
	quit(int(_failed > 0))


func _tap(at: Vector2, ms := 40) -> void:
	await _finger(1, at, true)
	await _pass(ms)
	await _finger(1, at, false)
	await _pass(40)


func _fans(mode: String) -> void:
	var w: World = _main.world
	var hud: Controls = _main.hud.controls
	var gun: Vector2 = hud.global_position + hud._spot(&"weapon")
	var other := Vector2(400, 640) if hud.stick else Vector2(100, 640)
	var box := Rect2(hud.global_position, hud.size)
	for id: StringName in w.carried:
		w.ammo.stock[id] = 9 if w.ammo.stock[id] >= 0 else -1
	for i in w.carried.size():
		var at := hud._leaf(i) + hud.global_position
		_ok(box.grow(-Controls.FAN_SIZE).has_point(at), "%s : place %d dans l'écran" % [mode, i])
		_ok(hud.leaf(at) == w.carried[i], "%s : place %d reconnue" % [mode, i])
	for i in w.carried.size():
		var id: StringName = w.carried[i]
		var leaf := hud._leaf(i) + hud.global_position
		for slide: bool in [false, true]:
			await _calm()
			w.weapon = w.carried[(i + 1) % w.carried.size()]
			var had := w.weapon
			if slide:
				# Appuyer, glisser, relâcher, pendant que l'autre pouce reste posé.
				await _finger(5, other, true)
				await _stroke(1, gun, leaf - gun, 260, 120)
				await _finger(5, other, false)
				await _pass(40)
			else:
				await _tap(gun)
				_ok(hud.fan and w.weapon == had, "%s : l'appui ouvre sans changer" % mode)
				await _tap(leaf)
			_ok(w.weapon == id and not hud.fan and w.dodge_left <= 0.0, "%s, %s %s : %s" % [mode, "glisser vers" if slide else "toucher", id, w.weapon])
	# À côté, ou de nouveau sur le bouton : fermé sans changement ni nouvelle cible.
	for where: Vector2 in [Vector2(150 if hud.stick else 330, 330), gun]:
		await _calm()
		var had := w.weapon
		var aim := w.target_id
		await _tap(gun)
		await _tap(where)
		_ok(not hud.fan and w.weapon == had and w.target_id == aim, "%s : fermé sans changement" % mode)
	# Arme vide : refusée.
	await _calm()
	w.weapon = &"revolver"
	w.ammo.clip[&"shotgun"] = 0
	w.ammo.stock[&"shotgun"] = 0
	await _tap(gun)
	await _tap(hud._leaf(w.carried.find(&"shotgun")) + hud.global_position)
	await _pass(700)
	_ok(w.weapon == &"revolver", "%s : arme vide refusée" % mode)
	w.ammo.clip[&"shotgun"] = 6
	w.ammo.stock[&"shotgun"] = 8
	# Éventail ouvert : l'autre pouce esquive.
	if not hud.stick:
		await _calm()
		await _tap(gun)
		_ok(await _stroke(2, Vector2(130, 560), Vector2(100, -10), 110) == 1, "esquive éventail ouvert")
		await _calm()
		_main._fan(false)
		await _calm()
		await _tap(gun)
		var x := w.hero.pos.x
		await _stroke(0, Vector2(80, 600), Vector2(90, 0), 600)
		_ok(w.hero.pos.x > x + 20.0, "déplacement éventail ouvert")
	_main._fan(false)
