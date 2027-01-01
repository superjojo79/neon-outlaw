extends "res://tests/visee.gd"
## Réarmement du pompe depuis la boucle de tir normale, au cadrage du jeu.
##   godot --headless --path godot -s tests/pompe.gd
##   godot --path godot --resolution 400x700 --fixed-fps 60 --write-movie pompe.avi -s tests/pompe.gd -- film


func _run() -> void:
	var sound := Sound.new(Settings.new())
	root.add_child(sound)
	sound.board.enabled = true
	var film := OS.get_cmdline_user_args().has("film")
	await _cycle(sound, film, false)
	await _cycle(sound, film, true)
	print("POMPE %d vérifications, %d échecs" % [_checks, _failures])
	quit(1 if _failures else 0)


func _cycle(sound: Sound, film: bool, fast: bool) -> void:
	var world := _world()
	world.equip(&"shotgun", {"gunslinger": 2 if fast else 0})
	if fast:
		world.upgrade({rate = 1.0})
	world.carried.assign([&"shotgun", &"revolver"])
	var foe := _foe(world, Vec.new(50.0, 360.0))
	world.hero.pos = Vec.new(200.0, 610.0)
	var stage := _stage(world)
	var shots := 0
	var shells := 0
	var closures := 0
	var peak := false
	var fired := -INF
	var first := int(sound.board.played.get(&"pump", 0))
	var closed_before := int(sound.board.played.get(&"pump_close", 0))
	var period := 1.0 / world.shot_rate()
	for frame in 184:
		foe.pos.x = 50.0 if frame < 60 else 200.0 if frame < 120 else 350.0
		world.select_target(foe.id)
		world.step()
		stage.capture(world)
		stage.consume(world)
		stage.render(world, 1.0, world.time)
		sound.consume(world)
		var pose := (stage._shown[world.hero.id] as Gunman).motion.turned
		peak = peak or pose.lever > .98
		if world.hero.fired_at > fired:
			if is_finite(fired):
				_ok(absf(world.time - fired - period) < World.STEP + .001, "cadence du tir conservée")
			fired = world.hero.fired_at
			shots += 1
			_ok(pose.lever == 0.0, "fût en position au départ du coup")
		for event: Dictionary in world.events:
			if event.type == &"pump_close":
				closures += 1
				_ok(pose.lever < .1 and closures == shells, "claquement au retour du fût, après éjection")
				_ok(int(sound.board.played.get(&"pump_close", 0)) - closed_before == closures, "un bruitage par fermeture")
			if event.type != &"pump_eject":
				continue
			shells += 1
			_ok(pose.lever > .98, "éjection pendant le recul du fût")
			_ok(not stage.effects._shells.is_empty() and stage.effects._shells.back()[3] == event.at, "douille dessinée au pas du bruitage")
			_ok(int(sound.board.played.get(&"pump", 0)) - first == shells, "un bruitage par douille")
			_ok(event.at - fired < period, "éjection avant le prochain tir")
			if film:
				print("POMPE film %s image %d, temps %.3f" % ["rapide" if fast else "standard", frame, event.at])
		if film:
			await process_frame
	_ok(peak and shells >= 5 and shots - shells in [0, 1], "cycle complet aux deux cadences")
	_ok(shells - closures in [0, 1], "les deux contacts sont joués dans l'ordre")
	if world.pump_start != fired or world._pump_step != 1:
		world._fire_hero()
	var heard := sound.board.played.duplicate()
	_ok(world.swap(&"revolver"), "arme rangée")
	for frame in 25:
		world.step()
		sound.consume(world)
	_ok(sound.board.played.get(&"pump", 0) == heard.get(&"pump", 0) and
		sound.board.played.get(&"pump_close", 0) == heard.get(&"pump_close", 0), "cycle annulé quand le pompe est rangé")
	stage.queue_free()
	await process_frame
