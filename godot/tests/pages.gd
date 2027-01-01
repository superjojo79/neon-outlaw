extends SceneTree
## Parcourt la campagne par ses boutons, mesure les zones tactiles et les
## débordements, et enregistre une image de chaque page si un dossier est donné.
##   godot --path godot --resolution 400x860 -s tests/pages.gd [-- dossier] [encoche]

var _main: Node
var _folder := ""
var _failures := 0
var _seen := 0
var args_inset := false      # fausse encoche de 40 unités et barre de 20


func _initialize() -> void:
	Campaign.path = "user://essai-pages.json"
	Settings.path = "user://essai-reglages.json"
	_wipe()
	var args := OS.get_cmdline_user_args()
	args_inset = "encoche" in args
	_folder = args[0] if args and args[0] != "encoche" else ""
	_run.call_deferred()


func _wipe() -> void:
	for file: String in [Campaign.path, Settings.path]:
		for tail: String in ["", ".bak", ".tmp"]:
			if FileAccess.file_exists(file + tail):
				DirAccess.remove_absolute(file + tail)


func _ok(good: bool, label: String) -> void:
	if not good:
		_failures += 1
		print("ÉCHEC ", label)


func _shown() -> Array:
	var words := []
	for button: Button in root.find_children("*", "Button", true, false):
		if button.is_visible_in_tree():
			words.append(button.text)
	return words


func _press(words: String) -> void:
	for button: Button in root.find_children("*", "Button", true, false):
		if button.is_visible_in_tree() and button.text.begins_with(words) and not button.disabled:
			button.pressed.emit()
			await _look(words)
			return
	_ok(false, "bouton absent : " + words)


func _look(label: String) -> void:
	for i in 6:
		await process_frame
	_seen += 1
	var frame := root.get_visible_rect()
	for button: Button in root.find_children("*", "Button", true, false):
		if not button.is_visible_in_tree():
			continue
		var box := button.get_global_rect()
		_ok(box.size.y >= 53.9 and box.size.x >= 53.9, "%s : « %s » mesure %s" % [label, button.text, box.size])
		if button.get_parent().get_parent() is ScrollContainer or button.get_parent().get_parent().get_parent() is ScrollContainer:
			continue
		_ok(frame.grow(.5).encloses(box), "%s : « %s » sort de l'écran %s" % [label, button.text, box])
		var font := button.get_theme_font(&"font")
		_ok(font.get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, button.get_theme_font_size(&"font_size")).x <= box.size.x + .5, "%s : « %s » plus large que son bouton" % [label, button.text])
	for text: Label in root.find_children("*", "Label", true, false):
		if text.is_visible_in_tree() and text.text:
			var box := text.get_global_rect()
			_ok(box.position.x >= -.5 and box.end.x <= frame.end.x + .5, "%s : texte « %s » coupé %s" % [label, text.text.left(30), box])
	if _folder:
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%02d.png" % [_folder, _seen])


func _finish(win: bool) -> void:
	var world: World = _main.world
	for i in 50:
		await process_frame
	await _look("combat")
	if win:
		world.to_spawn = 0
		# Un arrivant encore en chemin empêcherait la victoire sur une machine lente.
		world.arrivals.clear()
		world.foes.clear()
		world.loot.clear()
		world.credits = 420
		world.xp = 130
		world.score = 4200
	else:
		world.hero.hp = 0.0
	while not _main.screens.visible:
		await process_frame
	# Un appui sur ONDE au moment où la page arrive ne doit rien activer.
	var page: StringName = _main.screens.page
	for down: bool in [true, false]:
		var tap := InputEventMouseButton.new()
		tap.button_index = MOUSE_BUTTON_LEFT
		tap.pressed = down
		var at := root.get_visible_rect().size - Vector2(44, 58)
		tap.position = root.get_final_transform() * at
		tap.global_position = tap.position
		Input.parse_input_event(tap)
		await process_frame
	_ok(_main.screens.page == page, "appui perdu en fin de combat")
	await create_timer(.9).timeout
	await _look("fin")


func _run() -> void:
	_main = load("res://main.tscn").instantiate()
	root.add_child(_main)
	if args_inset:
		_main.hud.inset(40.0, 20.0)
		_main.screens.inset(40.0, 20.0)
	await _look("menu")
	_ok(_shown() == ["Nouvelle partie", "Options"], "menu sans sauvegarde : %s" % [_shown()])
	await _press("Options")
	await _press("Commandes")
	await _press("Compris")
	await _press("Crédits")
	await _press("Licences de tiers")
	await _press("Retour")
	_ok(_main.screens.page == &"credits", "retour aux crédits")
	await _press("Retour")
	_ok(_main.screens.page == &"options", "des crédits aux options")
	await _press("Visée")
	_ok(_main.settings.on(&"stick"), "joystick choisi")
	await _press("Retour")
	_ok(_main.screens.page == &"menu", "retour au menu")
	await _press("Nouvelle partie")
	await _press("Équipement")
	await _press("Retour")
	await _press("Entrer en jeu")
	await _finish(false)
	_ok(_main.screens.page == &"lost", "défaite")
	await _press("Réessayer")
	# Tous les arcs ouverts : le parcours vérifie chaque page de l'histoire.
	Route.shipped = 5
	var mains := Route.mains()
	for index in mains.size():
		var id: String = mains[index].id
		await _press("Entrer en jeu")
		_ok(_main.playing and _main.campaign.place == id, "lieu %s lancé" % id)
		if index == 0:
			_main._pause()
			await _look("pause")
			await _press("Commandes")
			await _press("Compris")
			await _press("Reprendre")
			_ok(_main.playing, "reprise")
		if index == mains.size() - 1:
			for i in 60:
				await process_frame
			_main.world.start_duel()
		if id == "4.3":
			await _finish(false)
			var hinted := false
			for label: Label in root.find_children("*", "Label", true, false):
				if label.is_visible_in_tree() and "transformateur" in label.text and "vitre" in label.text:
					hinted = true
			_ok(hinted, "défaite contre Sloane : comment ouvrir la vitre")
			await _press("Réessayer")
			await _press("Entrer en jeu")
		await _finish(true)
		_ok(_main.screens.page == &"done", "lieu %s gagné" % id)
		if index == 0:
			for tab: StringName in [&"arsenal", &"skills", &"body", &"upgrades"]:
				_main.screens.tab = tab
				_main.screens.open(&"done")
				await _look("atelier " + tab)
			_main._shop(&"upgrades", &"damage_1")
			_ok("damage_1" in _main.campaign.hero.upgrades, "achat depuis l'atelier")
			_main._menu()
			await _look("menu avec sauvegarde")
			_ok(_shown() == ["Reprendre", "Options"], "menu avec sauvegarde : %s" % [_shown()])
			await _press("Options")
			await _press("Nouvelle partie")
			await _press("Annuler")
			_ok(_main.screens.page == &"options", "annuler ramène aux options")
			await _press("Retour")
			await _press("Reprendre")
			_ok(_main.screens.page == &"map", "reprise sur la carte")
			await _look("carte au départ")
		else:
			await _press("Voir la fin" if index == mains.size() - 1 else "Retour à la carte")
		if index < mains.size() - 1:
			_ok(_main.screens.page == &"map", "carte après %s" % id)
			_main._pick(mains[index + 1].id)
	_ok(_main.screens.page == &"won", "histoire finie")
	await _press("Retour à la carte")
	await _look("carte complète")
	await _press("Menu principal")
	# Le terrain d'essai n'a plus de bouton : il sert aux tests et aux films.
	_main.open_trials()
	await _look("terrain d'essai")
	_ok(_main.trials, "terrain d'essai")
	await _press("Commencer")
	_ok(_main.playing, "essai lancé")
	_main._pause()
	await _press("Menu principal")
	_main.campaign.session_only = true
	_main.screens.open(&"menu")
	await _look("avertissement")
	print("PAGES %d vues à %s, %d échecs" % [_seen, root.get_visible_rect().size, _failures])
	_wipe()
	quit(1 if _failures else 0)
