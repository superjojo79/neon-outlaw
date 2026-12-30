extends SceneTree
## Joystick de visée et clavier, avec un pouce qui déplace Vesper en même temps.
##   godot --path godot -s tests/joystick.gd

func _initialize() -> void:
	Settings.path = "user://essai-joystick.json"
	_run.call_deferred()


func _finger(index: int, at: Vector2, down: bool) -> void:
	_send(index, at, down)
	await process_frame


func _send(index: int, at: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = root.get_final_transform() * at
	event.pressed = down
	Input.parse_input_event(event)


func _slide(index: int, at: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = root.get_final_transform() * at
	Input.parse_input_event(event)
	await process_frame


func _run() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	if not main.settings.on(&"stick"):
		main._change(&"stick")
	main.open_trials()
	main._play()
	var world: World = main.world
	while world.foes.filter(func(f: Body.Foe) -> bool: return f.pos.y > 60.0).size() < 2:
		world.hero.hp = 100.0
		await process_frame
	var centre: Vector2 = main.hud.controls.global_position + main.hud.controls._centre()
	await _finger(0, Vector2(120, 600), true)
	await _finger(1, centre, true)
	var good := true
	for foe: Body.Foe in world.foes.filter(func(f: Body.Foe) -> bool: return f.pos.y > 60.0):
		var way := Vector2(foe.pos.x - world.hero.pos.x, foe.pos.y - world.hero.pos.y).normalized()
		await _slide(1, centre + way * 50.0)
		for i in 4:
			await process_frame
		var hit := world.target_id == foe.id or world.foes.any(func(f: Body.Foe) -> bool: return f.id == world.target_id and absf(f.pos.x - foe.pos.x) < 40.0)
		print("JOYSTICK vers l'ennemi %d : cible %d" % [foe.id, world.target_id])
		good = good and (hit or foe.hp <= 0.0)
	var x := world.hero.pos.x
	await _slide(0, Vector2(200, 600))
	await _slide(0, Vector2(60, 600))
	for i in 10:
		await process_frame
	good = good and absf(world.hero.pos.x - x) > 5.0
	# Le déplacement peut changer la cible : la référence est celle du relâchement.
	for i in 60:
		if world.target_id >= 0:
			break
		for foe: Body.Foe in world.foes:
			if foe.pos.y > 60.0 and world._in_arc(foe):
				await _slide(1, centre + Vector2(foe.pos.x - world.hero.pos.x, foe.pos.y - world.hero.pos.y).normalized() * 50.0)
				break
		await process_frame
	var held := world.target_id
	_send(1, centre, false)
	Input.flush_buffered_events()    # aucun pas simulé entre la lecture et le relâchement
	var kept: bool = held >= 0 and main.hud.controls.finger == -1
	for i in 6:
		await process_frame
		kept = kept and (world.target_id == held or not world.foes.any(func(f: Body.Foe) -> bool: return f.id == held))
	print("JOYSTICK relâché : cible %d, puis %d" % [held, world.target_id])
	good = good and kept and is_nan(world._free_aim)
	await _finger(0, Vector2(60, 600), false)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_ESCAPE
	key.keycode = KEY_ESCAPE
	key.pressed = true
	Input.parse_input_event(key)
	await process_frame
	await process_frame
	good = good and not main.playing
	print("JOYSTICK déplacement simultané, cible gardée, Échap : ", "OK" if good else "ÉCHEC")
	for tail: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(Settings.path + tail):
			DirAccess.remove_absolute(Settings.path + tail)
	quit(0 if good else 1)
