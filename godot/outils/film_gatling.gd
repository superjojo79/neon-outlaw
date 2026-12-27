extends SceneTree
## Film : la gatling parmi d'autres ennemis. Vesper s'abrite de la première rafale, voit la caisse céder,
## esquive la seconde, puis abat le servant à la carabine pendant qu'il recharge.
func _initialize() -> void:
	Settings.path = "user://essai-film.json"
	_go.call_deferred()
func _go() -> void:
	var m: Node = load("res://main.tscn").instantiate()
	root.content_scale_size = Vector2i(400, 700)
	root.add_child(m)
	m.open_trials(); m.choose(m.ARENA)
	m.hud.measuring = false; m.hud._stats.hide()
	for i in 6: await process_frame
	m._play()
	var w: World = m.world
	w.to_spawn = 1; w._spawn_timer = -INF
	w.foes.clear(); w.arrivals.clear()
	w.hero.hp = 600; w.hero.max_hp = 600
	var refuge: Body = w.cover[7]
	w.hero.pos = Skirmish.spot(Footing.metres(refuge.pos) + Vector2(0, .8))
	w.swap_to(&"carbine")
	for t: StringName in [&"gatling", &"bandit", &"sniper"]:
		Skirmish.announce(w, t)
	var turn := 0; var last := &""; var rolled := false; var end := 0; var gone := false
	for i in 60 * 24:
		if not m.playing: m._play()
		var found: Array = w.foes.filter(func(f: Body.Foe) -> bool: return f.type == &"gatling")
		var foe: Body.Foe = found[0] if found else null
		var state: StringName = foe.mind.state if foe else &""
		gone = gone or foe != null
		if state != last:
			print("%.2f %s pv %.0f chariot %.0f caisse %.0f" % [w.time, state, w.hero.hp, foe.hp if foe else 0.0, refuge.hp]); last = state
			if state == &"spin": turn += 1; w.target_id = -1
			if state == &"open" and turn >= 2: w.select_target(foe.id)
		if foe and turn == 2 and state == &"burst" and not rolled:
			var band := Gatling.band(foe)
			var x := lerpf(band[0], band[1], band[2]); var me := Footing.metres(w.hero.pos).x
			if absf(x - me) < .8: rolled = w.dodge(int(signf(band[0] - band[1])))
		if gone and not foe:
			end += 1
			if end > 90: break
		await process_frame
	quit()
