extends SceneTree
## Joue chaque ennemi, chaque arme, le Duel et l'onde avec l'affichage.
##   godot --path godot --resolution 480x900 -s tests/essai.gd -- [dossier des captures]

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	main.open_trials()
	await process_frame
	main.set_process(false)
	var good := 0
	for i in Level.NAMES.size():
		var type: StringName = Level.NAMES.keys()[i]
		main._weapon = i % 4
		main._rank = i % 4
		main._try(&"foe")
		main._play()
		var world: World = main.world
		var seen := false
		var fired := false
		for step in 900:
			world.hero.hp = world.hero.max_hp
			world.follow_target(Vec.new(200.0 + 90.0 * sin(step / 50.0), 610.0))
			if step == 330:
				world.start_duel()
			if step > 340 and step % 15 == 0 and world.duel_left > 0.0 and not world.foes.is_empty():
				world.mark(world.foes[step % world.foes.size()])
			if step == 600:
				world.special()
			if main.playing:
				main._simulate()
			main.stage.render(world, 1.0, step / 60.0)
			seen = seen or world.foes.any(func(f: Body.Foe) -> bool: return f.type == type)
			fired = fired or world.events.any(func(e: Dictionary) -> bool: return e.type == &"foe_fire")
			if step % 30 == 0 or step in [210, 352, 604]:
				main.hud.update(world, 1.0 / 60.0, "essai")
				await process_frame
			if args and step in [210, 352, 604]:
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(args[0].path_join("%s-%d.png" % [type, step]))
		good += int(seen)
		print("ESSAI %s, %s, rang %d : %s, abattus %d, %s" % [Level.NAMES[type], main.world.weapon, main._rank, "vu" if seen else "ABSENT", world.kills, "a tiré" if fired else "n'a pas tiré"])
	print("ESSAI %d ennemis sur %d" % [good, Level.NAMES.size()])
	quit(0 if good == Level.NAMES.size() else 1)
