extends SceneTree
## Changer d'arme en plein niveau : ordre, délai, recharge gardée, bouton et doigts.
##   godot --headless --path . -s tests/arsenal.gd
##   godot --path . --resolution 480x1000 -s tests/arsenal.gd -- image <fichier.png>

var _failures := 0
var _checks := 0


func _initialize() -> void:
	Settings.path = "user://essai-arsenal.json"
	_run.call_deferred()


func _ok(good: bool, label: String) -> void:
	_checks += 1
	if not good:
		_failures += 1
		print("ÉCHEC ", label)


func _world(carried: Array) -> World:
	var world := World.new(Level.STATION.merged({cover = []}, true), 3)
	world.fitted = true
	world.to_spawn = 0
	world.hero.hp = 1e6
	world.carried.assign(carried)
	var foe := Body.Foe.new()
	world._enlist(foe, &"enemy", Vec.new(200, 480), 16.0, 1e9)
	foe.type = &"bandit"
	foe.origin_x = 200.0
	foe.fire_in = 1e9
	world.foes.append(foe)
	return world


## Dégâts en 20 s ; `every` : changement d'arme tous les tant de pas, 0 pour aucun.
func _harm(carried: Array, every: int) -> float:
	var world := _world(carried)
	world.weapon = carried[0]
	var foe := world.foes[0]
	for i in 1200:
		foe.pos = Vec.new(200, 480)
		if every and i % every == 0:
			world.swap()
		world.step()
	return 1e9 - foe.hp


func _run() -> void:
	var alone := _world([&"revolver"])
	_ok(not alone.swap() and alone.weapon == &"revolver", "une seule arme : rien à changer")
	for carried: Array in [Level.WEAPONS.keys(), [&"revolver", &"carbine"]]:
		var world := _world(carried)
		for turn in carried.size() + 1:
			_ok(world.swap(), "changement accepté")
			_ok(world.weapon == carried[(turn + 1) % carried.size()], "ordre des armes")
			_ok(not world.swap(), "pas deux changements d'affilée")
			var before := world.time
			world.step()
			_ok(world.events.any(func(e: Dictionary) -> bool: return e.type == &"swap"), "événement")
			while world.swap_left > 0.0:
				_ok(world.hero.fired_at <= before, "aucun tir pendant le délai")
				world.step()
			_ok(absf(world.time - before - World.SWAP) < .02, "délai de %.2f s" % (world.time - before))
			_ok(world.hero.fired_at >= world.time - World.STEP * 1.5, "tir dès la fin du délai")
	# Alterner ne doit jamais faire mieux que garder la meilleure des deux armes.
	var names: Array = Level.WEAPONS.keys()
	for a in names.size():
		for b in range(a + 1, names.size()):
			var best := maxf(_harm([names[a]], 0), _harm([names[b]], 0))
			for every in [22, 30, 45]:
				_ok(_harm([names[a], names[b]], every) <= best * 1.02, "alterner %s et %s ne rapporte rien" % [names[a], names[b]])
	_distance()
	await _touch()
	print("ARSENAL %d vérifications, %d échecs" % [_checks, _failures])
	for tail: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(Settings.path + tail):
			DirAccess.remove_absolute(Settings.path + tail)
	quit(1 if _failures else 0)


## Le jeu garde ses valeurs ; chaque réglage à l'essai fait ce qu'il annonce.
func _distance() -> void:
	_ok(Arms.used == Arms.CHOICE and Arms.CHOICE == &"actuel", "valeurs actuelles par défaut")
	var harm := {}
	for used: StringName in Arms.SETS:
		Arms.used = used
		harm[used] = {}
		for weapon: StringName in Level.WEAPONS:
			for y: float in [60.0, 400.0]:
				var world := _world([weapon])
				world.weapon = weapon
				world.hero.pos = Vec.new(200, 620)
				for i in 600:
					world.foes[0].pos = Vec.new(200, y)
					world.step()
				var away := Footing.metres(Vec.new(200, y)).distance_to(Footing.metres(world.hero.pos))
				harm[used][[weapon, y]] = 1e9 - world.foes[0].hp
				var wanted: float = harm[&"actuel"][[weapon, y]] * Arms.power(weapon, away) if away < Arms.reach(weapon) else 0.0
				_ok(absf(harm[used][[weapon, y]] - wanted) <= maxf(1.0, wanted * .02), "%s, %s à %.0f m" % [used, weapon, away])
	Arms.used = Arms.CHOICE


## Le deuxième doigt change d'arme pendant que le premier déplace Vesper.
func _touch() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.open_trials()
	main._play()
	for stick in [false, true]:
		if main.settings.on(&"stick") != stick:
			main._change(&"stick")
		await process_frame
		await process_frame
		var controls: Controls = main.hud.controls
		var spot := controls.global_position + controls._spot(&"weapon")
		for other: StringName in [&"duel", &"special"]:
			_ok(controls._spot(other).distance_to(controls._spot(&"weapon")) > 2.0 * Controls.REACH, "boutons séparés")
		_ok(not stick or controls._centre().distance_to(controls._spot(&"weapon")) > Controls.STICK + Controls.REACH, "joystick dégagé")
		var was: StringName = main.world.weapon
		for down: Array in [[0, Vector2(150, 600), true], [1, spot, true], [1, spot, false]]:
			var event := InputEventScreenTouch.new()
			event.index = down[0]
			event.position = down[1]
			event.pressed = down[2]
			main._unhandled_input(event)
		_ok(main.world.weapon != was, "le bouton change l'arme")
		_ok(main._drag == 0, "le premier doigt garde Vesper")
		main._release()
		for i in 40:
			await process_frame
		var hero: Gunman = main.stage._shown[main.world.hero.id]
		_ok(hero.motion.weapon == main.world.weapon, "arme dessinée")
		var args := OS.get_cmdline_user_args()
		if args and args[0] == "image" and not stick:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(args[1])
		main.world.swap_left = 0.0
