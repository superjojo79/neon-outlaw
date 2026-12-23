extends SceneTree
## Change de niveau par le bouton du panneau, joue, revient. Demande un affichage.
##   godot --path godot -s tests/niveaux.gd

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	main.open_trials()
	var good := true
	for turn in 8:
		for i in 40:
			await process_frame
		main.hud._level.pressed.emit()
		for i in 40:
			await process_frame
		main.hud._action.pressed.emit()
		var expected: String = ["Le Triage", "Le Dépôt", "Couvre-feu", "La Ligne des néons"][turn % 4]
		for i in 90:
			await process_frame
		good = good and main.playing and main._level.title == expected and main.world.time > .5
		main._pause()
	print("NIVEAUX choix par le bouton : ", "OK" if good else "ÉCHEC")
	quit(0 if good else 1)
