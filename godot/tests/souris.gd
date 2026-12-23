extends SceneTree
## Joue à la souris, par événements internes : commencer, glisser, viser.
##   godot --path godot --resolution 480x900 -s tests/souris.gd


func _initialize() -> void:
	_run.call_deferred()


func _button(at: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = at
	event.global_position = at
	Input.parse_input_event(event)
	await process_frame


func _move(from: Vector2, to: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	event.position = to
	event.global_position = to
	event.relative = to - from
	Input.parse_input_event(event)
	await process_frame


func _run() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	main.open_trials()
	for i in 20:
		await process_frame
	var ratio := root.get_final_transform()
	var start: Vector2 = ratio * (main.hud._action.get_global_rect() as Rect2).get_center()
	await _button(start, true)
	await _button(start, false)
	print("SOURIS commencer : ", main.playing)
	for i in 60:
		await process_frame
	var x: float = main.world.hero.pos.x
	var at := Vector2(240, 700)
	await _button(at, true)
	for i in 25:
		await _move(at, at + Vector2(5, 0))
		at.x += 5
	await _button(at, false)
	print("SOURIS glisser : x %.0f puis %.0f" % [x, main.world.hero.pos.x])
	while main.playing and not main.world.foes.any(func(f: Body.Foe) -> bool: return f.pos.y > 40.0):
		await process_frame
	var foe: Body.Foe = main.world.foes.filter(func(f: Body.Foe) -> bool: return f.pos.y > 40.0)[0]
	var chest := Yard.project(foe.pos).to_vector() - Vector2(0, 14)
	chest.y -= main._top
	await _button(ratio * chest, true)
	await _button(ratio * chest, false)
	print("SOURIS viser : cible %d, ennemi touché %d" % [main.world.target_id, foe.id])
	print(main.hud._stats.text)
	quit()
