extends SceneTree
## Voile du Duel : même durée à toutes les cadences, arrêté par la pause, immédiat
## en mouvements réduits.
##   godot --headless --fixed-fps 30 --path godot -s tests/voile.gd -- 30

var _failures := 0


func _initialize() -> void:
	_run.call_deferred(float(OS.get_cmdline_user_args()[0]))


func _ok(good: bool, label: String) -> void:
	if not good:
		_failures += 1
		print("ÉCHEC ", label)


func _run(fps: float) -> void:
	var stage := Stage.new()
	root.add_child(stage)
	stage.backdrop.still = false
	var world := World.new(Level.STATION)
	world.fitted = true
	stage.reset(world)
	await process_frame
	_ok(stage._dusk.modulate.a == 0.0, "voile absent au départ")
	var times := []
	for on: bool in [true, false]:
		world.duel_left = 3.0 if on else 0.0
		var goal := float(on)
		var frames := 0
		while frames < 200:
			stage.render(world, 1.0, 0.0)
			await process_frame
			frames += 1
			if is_equal_approx(stage._dusk.modulate.a, goal):
				break
			# À mi-course, une pause d'une seconde ne change rien.
			if frames == int(.075 * fps):
				stage.hold(true)
				var held := stage._dusk.modulate.a
				for i in int(fps):
					stage.render(world, 1.0, 0.0)
					await process_frame
				_ok(stage._dusk.modulate.a == held and held > 0.0 and held < 1.0, "arrêt pendant la pause, à %.2f" % held)
				stage.hold(false)
		times.append(frames * 1000.0 / fps)
		_ok(absf(frames / fps - Stage.VEIL) <= 1.5 / fps, "durée %.0f ms" % times[-1])
	stage.backdrop.still = true
	world.duel_left = 3.0
	stage.render(world, 1.0, 0.0)
	_ok(stage._dusk.modulate.a == 1.0, "immédiat en mouvements réduits")
	stage.reset(world)
	_ok(stage._dusk.modulate.a == 0.0, "retiré au nouveau départ")
	print("VOILE à %d images par seconde : pose %.0f ms, levée %.0f ms, %d échecs" % [fps, times[0], times[1], _failures])
	quit(1 if _failures else 0)
