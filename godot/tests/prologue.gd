extends SceneTree
## Prologue : avance, saut, mémoire de la lecture, images fixes. Avec un dossier,
## enregistre chaque case (écran requis).
##   godot --path godot --resolution 432x936 -s tests/prologue.gd [-- dossier]

var _failures := 0


func _initialize() -> void:
	Campaign.path = "user://essai-prologue.json"
	Settings.path = "user://essai-prologue-reglages.json"
	for file: String in [Campaign.path, Settings.path]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	_run.call_deferred()


func _ok(good: bool, label: String) -> void:
	if not good:
		_failures += 1
		print("ÉCHEC ", label)


func _wait(frames := 4) -> void:
	for i in frames:
		await process_frame


func _run() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await _wait()
	_ok(main.prologue == null, "un test ne déclenche pas la lecture automatique")
	var folder := "".join(OS.get_cmdline_user_args())
	main.play_prologue()
	await _wait()
	for i in Prologue.PANELS.size():
		var show: Prologue = main.prologue
		_ok(show != null and show.index == i, "case %d" % (i + 1))
		for data: Array in Prologue.PANELS[i].text:
			_ok(data[1] < Prologue.PANELS[i].time, "texte jamais affiché, case %d" % (i + 1))
		var cue: String = Prologue.PANELS[i].cue
		_ok(is_instance_valid(show._voice) and show._voice.playing and show._voice.stream.resource_path.ends_with(cue + ".ogg"), "ambiance, case %d" % (i + 1))
		# Une ambiance couvre au moins ses cases jouées sans toucher.
		var needed := 0.0
		for panel: Dictionary in Prologue.PANELS:
			if panel.cue == cue:
				needed += panel.time
		_ok(show._voice.stream.get_length() >= needed, "ambiance trop courte : " + cue)
		if folder:
			for moment: float in [.5, .96]:
				show.set_process(false)
				show._t = Prologue.PANELS[i].time * moment if moment > .5 else 1.6
				show._animate()
				await create_timer(1.8).timeout
				root.get_texture().get_image().save_png("%s/%02d-%d.png" % [folder, i + 1, roundi(moment * 100)])
		show.advance()
		await _wait(2)
	_ok(main.prologue == null, "fermé après la dernière case")
	_ok(main.settings.on(&"prologue_seen"), "lecture retenue")
	_ok(Settings.new().on(&"prologue_seen"), "lecture gardée d'un lancement à l'autre")
	_ok(not main.sound.hushed, "musique du menu rendue")
	main.settings.toggle(&"music")
	main.play_prologue()
	await _wait()
	_ok(main.prologue._voice == null and main.sound.hushed, "musique coupée dans les réglages")
	main.prologue.skip()
	await _wait()
	main.settings.toggle(&"music")
	main.settings.toggle(&"still")
	main.play_prologue()
	await _wait()
	_ok(main.prologue.still, "images fixes")
	var before: Transform2D = main.prologue._page.sprite.get_transform()
	await create_timer(1.0).timeout
	_ok(main.prologue._page.sprite.get_transform() == before, "rien ne bouge en images fixes")
	main._back()
	await _wait()
	_ok(main.prologue == null and main.screens.page == &"menu", "Retour ferme le prologue et laisse le menu")
	print("Prologue : %d cases, %d échec(s)" % [Prologue.PANELS.size(), _failures])
	quit(1 if _failures else 0)
