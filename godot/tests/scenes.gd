extends SceneTree
## Scènes de l'arc 1 : déclenchement, saut, images fixes, reprise d'une partie
## enregistrée. Avec un dossier, enregistre des images de chaque scène (écran requis).
##   godot --path godot --resolution 432x936 -s tests/scenes.gd [-- dossier]

var _failures := 0


func _initialize() -> void:
	Campaign.path = "user://essai-scenes.json"
	Settings.path = "user://essai-scenes-reglages.json"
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


func _start() -> Node:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await _wait()
	return main


## Gagne le lieu en cours sans le jouer : le monde est déclaré fini, puis un pas.
func _win(main: Node) -> void:
	main._choose_page(&"start")
	main.world.phase = &"levelComplete"
	main.playing = true
	main._simulate()


func _run() -> void:
	var main := await _start()
	var folder := "".join(OS.get_cmdline_user_args())
	main.scenes_on = true
	if folder:
		RenderingServer.render_loop_enabled = false

	# Contenu : chaque texte apparaît, le son couvre la case.
	for panel: Dictionary in [Scenes.RETOUR, Scenes.ETOILE, Scenes.CHUTE, Scenes.WAGONS, Scenes.PROVIDENCE, Scenes.VANE, Scenes.PORTES, Scenes.MINE, Scenes.VEUVE,
			Scenes.RELAIS, Scenes.TOIT, Scenes.BARON, Scenes.AUBE, Scenes.POMPES, Scenes.CAMP, Scenes.RETROUVAILLES]:
		for data: Array in panel.text:
			_ok(data[1] < panel.time, "texte jamais affiché : " + panel.image)
		var cue: AudioStream = load("res://assets/prologue/son/%s.ogg" % panel.cue)
		_ok(cue.get_length() >= panel.time, "ambiance trop courte : " + panel.image)
		if folder:
			main.play_scene([panel])
			var show: Prologue = main.prologue
			show.set_process(false)
			for moment: float in [1.6, panel.time * .55, panel.time * .92]:
				show._t = moment
				show._animate()
				await create_timer(.8).timeout
				RenderingServer.render_loop_enabled = true
				await _wait(3)
				root.get_texture().get_image().save_png("%s/%s-%d.png" % [folder, panel.image, roundi(moment * 10)])
				RenderingServer.render_loop_enabled = false
			show.skip()
			await _wait()

	main._choose_page(&"replace")
	await _wait()
	main._choose_page(&"start")
	main.world.phase = &"levelComplete"
	main.playing = true
	main._simulate()
	main._choose_page(&"next")
	_ok(main.prologue == null, "pas de scène au camp")

	# Avant Couvre-feu : le retour, qu'un toucher trop tôt ne ferme pas.
	main._pick("1.1")
	await _wait()
	_ok(main.prologue != null and main.prologue.panels[0].image == "retour", "scène du retour")
	_ok(main.screens.page == &"story" and main.sound.hushed, "récit dessous, musique du jeu coupée")
	var touch := InputEventMouseButton.new()
	touch.button_index = MOUSE_BUTTON_LEFT
	touch.pressed = false
	main.prologue._on_input(touch)
	_ok(main.prologue != null, "un doigt resté en jeu ne ferme pas la scène")
	main.prologue._t = 2.0
	main.prologue._on_input(touch)
	await _wait()
	_ok(main.prologue == null and main.screens.page == &"story", "un toucher passe au récit")
	main._choose_page(&"map")
	main._pick("1.1")
	await _wait()
	_ok(main.prologue == null, "pas rejouée en revenant de la carte")
	main._choose_page(&"scene")
	await _wait()
	_ok(main.prologue != null, "revoir la scène")
	main._back()
	await _wait()
	_ok(main.prologue == null and main.screens.page == &"story", "Retour ferme la scène seule")
	_win(main)
	await _wait()
	_ok(main.prologue == null and main.screens.page == &"done", "rien après Couvre-feu")
	main._choose_page(&"next")

	# Reprise : la partie est relue depuis le disque par un nouveau lancement.
	main.free()
	main = await _start()
	main.scenes_on = true
	main._choose_page(&"continue")
	_ok(main.campaign.done == ["P", "1.1"], "partie reprise : %s" % str(main.campaign.done))
	main._pick("1.2")
	_win(main)
	await _wait()
	_ok(main.prologue == null, "rien au saloon")
	main._choose_page(&"next")
	main._pick("1.3")
	await _wait()
	_ok(main.prologue != null and main.prologue.panels[0].image == "etoile", "scène de l’étoile après reprise")
	main.prologue.skip()
	await _wait()
	_win(main)
	_ok(main.prologue == null, "la chute attend le dernier tombé")
	await create_timer(1.6).timeout
	_ok(main.prologue != null and main.prologue.panels[0].image == "chute" and main.screens.page == &"done", "chute de Cole sur la boutique")
	main.prologue.skip()
	await _wait()
	_ok(main.prologue == null and main.screens.page == &"done" and not main.sound.hushed, "boutique ensuite")
	main._choose_page(&"next")

	# Partie qui a déjà fini l'arc : rien d'office, les deux scènes à revoir.
	main._pick("1.3")
	await _wait()
	_ok(main.prologue == null, "lieu déjà gagné : pas de scène d’office")
	_ok(Scenes.seen_at("1.3", main.campaign.done).size() == 2, "étoile et chute à revoir")
	_win(main)
	await create_timer(1.6).timeout
	_ok(main.prologue == null, "rejoué : pas de chute")
	main._choose_page(&"next")

	main.settings.toggle(&"still")
	main.play_scene([Scenes.RETOUR])
	await _wait()
	var before: Transform2D = main.prologue._page.sprite.get_transform()
	await create_timer(1.0).timeout
	_ok(main.prologue._page.sprite.get_transform() == before and main.prologue._page.sprite.material.get_shader_parameter(&"motion") == 0.0, "images fixes")
	main.prologue.skip()
	print("Scènes : %d échec(s)" % _failures)
	quit(1 if _failures else 0)
