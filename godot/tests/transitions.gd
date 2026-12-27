extends SceneTree
## Entrées et sorties de niveau : le combat attend le carton, la page de résultat attend le
## bandeau, un toucher passe à la suite.
##   godot --headless --path . -s tests/transitions.gd

var _failures := 0
var _checks := 0


func _initialize() -> void:
	Settings.path = "user://essai-transitions.json"
	Campaign.path = "user://essai-transitions-campagne.json"
	_run.call_deferred()


func _ok(good: bool, label: String) -> void:
	_checks += 1
	if not good:
		_failures += 1
		print("ÉCHEC ", label)


func _wait(frames := 3) -> void:
	for i in frames:
		await process_frame


func _touch(main: Node) -> void:
	var event := InputEventScreenTouch.new()
	event.pressed = true
	main.curtain._input(event)


func _end(main: Node, won: bool) -> void:
	main.world.phase = &"levelComplete" if won else &"gameOver"
	main.playing = true
	main._simulate()


func _run() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await _wait()
	main.staged = true
	main._choose_page(&"new")
	if main.screens.page == &"confirm":
		main._choose_page(&"replace")
	main._choose_page(&"start")
	_ok(main.curtain.mode == &"entry" and main.curtain.holding(), "carton d'entrée")
	await _wait(5)
	_ok(main.world.time == 0.0, "le combat attend le carton")
	_touch(main)
	_ok(not main.curtain.holding(), "un toucher ouvre l'entrée")
	await _wait(5)
	_ok(main.world.time > 0.0, "puis le combat part")

	for won: bool in [false, true]:
		if not won:
			_end(main, won)
		else:
			main._choose_page(&"retry")
			main._choose_page(&"start")
			main.curtain.skip()
			_end(main, won)
		var page: StringName = &"done" if won else &"lost"
		_ok(main.curtain.mode == &"exit" and main.screens.page == &"", "%s : bandeau avant la page" % page)
		_touch(main)
		_ok(main.screens.page == &"", "%s : un doigt encore en jeu ne passe pas le bandeau" % page)
		main.curtain._process(.05)
		for i in 14:
			main.curtain._process(.05)
		_touch(main)
		_ok(main.screens.page == page, "%s : un toucher mène à la page" % page)

	# Sans toucher, la page vient seule.
	main._choose_page(&"next")
	main._pick("1.1")
	if main.prologue:
		main.prologue.skip()
	await _wait()
	main._choose_page(&"start")
	main.curtain.skip()
	_end(main, true)
	for i in 80:
		main.curtain._process(.05)
	_ok(main.screens.page == &"done" and not main.curtain.busy(), "la page de victoire vient seule")

	# La pause pendant l'entrée retire le carton.
	main._choose_page(&"next")
	main._pick("1.1")
	main._choose_page(&"start")
	main._pause()
	_ok(main.screens.page == &"pause" and not main.curtain.busy(), "pause pendant l'entrée")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(Campaign.path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.path))
	print("TRANSITIONS %d vérifications, %d échecs" % [_checks, _failures])
	quit(int(_failures > 0))
