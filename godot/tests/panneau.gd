extends SceneTree
## Terrain d'essai : tout reste accessible, texte court ou long, en bougeant le doigt comme un joueur.
##   godot --path godot --resolution 480x1040 -s tests/panneau.gd

var _checks := 0
var _failures := 0


func _initialize() -> void:
	Settings.path = "user://essai-panneau.json"
	_run.call_deferred()


func _ok(good: bool, label: String) -> void:
	_checks += 1
	if not good:
		_failures += 1
		print("ÉCHEC ", label)


func _touch(at: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.position = at
	event.pressed = down
	Input.parse_input_event(event)
	await process_frame


func _swipe(from: Vector2, by: float) -> void:
	await _touch(from, true)
	for i in 12:
		var event := InputEventScreenDrag.new()
		event.position = from + Vector2(0, by * (i + 1) / 12.0)
		event.relative = Vector2(0, by / 12.0)
		event.velocity = event.relative * 60.0
		Input.parse_input_event(event)
		await process_frame
	await _touch(from + Vector2(0, by), false)
	for i in 20:
		await process_frame


func _run() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	main.hud.inset(40.0, 20.0)
	main.open_trials()
	main.choose(main.ARENA)
	var hud: Hud = main.hud
	for long: bool in [false, true]:
		if long:
			hud._more.pressed.emit()
		for i in 8:
			await process_frame
		var frame := Rect2(0, 40, 400, root.get_visible_rect().size.y - 60)
		var label := "texte long" if long else "texte court"
		_ok(frame.encloses(hud._panel.get_global_rect()), "%s : panneau dans l'écran %s" % [label, hud._panel.get_global_rect()])
		_ok(hud._panel.get_global_rect().encloses(hud._action.get_global_rect()), "%s : « Commencer » toujours visible" % label)
		var level: Dictionary = main._level
		var view := hud._scroll.get_global_rect()
		var scale := root.get_final_transform().get_scale()
		# Le doigt part d'un bouton : la page défile, le bouton n'est pas déclenché.
		for i in 6:
			await _swipe((view.position + Vector2(view.size.x * .5, view.size.y * .85)) * scale, -view.size.y * .7 * scale.y)
		_ok(main._level == level and not main.playing, "%s : défiler ne déclenche aucun bouton" % label)
		for button: Button in hud._choices.values() + hud._trials.values():
			if button.is_visible_in_tree():
				_ok(button.get_global_rect().end.y <= hud._action.global_position.y + .5, "%s : « %s » accessible" % [label, button.text])
		var last: Control = hud._body.get_child(-1)
		_ok(view.grow(1.0).encloses(last.get_global_rect()), "%s : la fin de la page s'atteint au doigt %s dans %s" % [label, last.get_global_rect(), view])
	print("PANNEAU %d vérifications à %s, %d échecs" % [_checks, root.get_visible_rect().size, _failures])
	quit(1 if _failures else 0)
