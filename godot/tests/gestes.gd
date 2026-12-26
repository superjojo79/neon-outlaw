extends "res://tests/joystick.gd"
## Les deux pouces dans le prototype : balayer esquive des deux côtés, où que le doigt parte ;
## déplacer, désigner et toucher un bouton restent ce qu'ils sont.
##   godot --path godot -s tests/gestes.gd

const STARTS := {"gauche, au bord": Vector2(40, 600), "gauche, milieu": Vector2(130, 560), "droite, milieu": Vector2(250, 560),
	"droite, sur Recharger": Vector2(-44, -210), "droite, sur l'arme": Vector2(-44, -134), "droite, sur l'attaque": Vector2(-44, -58)}
var _main: Node
var _failed := 0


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
	while w.dodge_left > 0.0 or w._dodge_rest > 0.0 or w.swap_left > 0.0:
		await process_frame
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
	if w.dodge_left > 0.0:
		got = w.dodge_way
	await _finger(index, at + way, false)
	return got


func _run() -> void:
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
	# Bouton : au lever ou après un court appui, une seule fois.
	var gun: Vector2 = _main.hud.controls.global_position + _main.hud.controls._spot(&"weapon")
	for ms: int in [40, 400]:
		await _calm()
		var had := w.weapon
		await _finger(1, gun, true)
		await _pass(ms)
		await _finger(1, gun, false)
		await process_frame
		_ok(w.weapon != had and w.weapon == w.carried[(w.carried.find(had) + 1) % w.carried.size()], "bouton touché %d ms : une arme plus loin" % ms)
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
	print("GESTES %d échecs" % _failed)
	quit(int(_failed > 0))
