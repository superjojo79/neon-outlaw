extends SceneTree
## Film : la gatling seule. Vesper esquive une rafale, s'abrite de la suivante, puis répond à la carabine.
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
	w.to_spawn = 0; w.config = w.config.merged({cap = 0}, true)
	w.foes.clear(); w.arrivals.clear()
	w.hero.hp = 400; w.hero.max_hp = 400
	var refuge: Body = w.cover[7]
	Skirmish.announce(w, &"gatling")
	var turn := 0; var last := &""; var gone := false
	for i in 60 * 24:
		if not m.playing: m._play()
		var foe: Body.Foe = w.foes[0] if w.foes else null
		var state: StringName = foe.mind.state if foe else &""
		if state != last:
			print("%.2f %s pv %.0f chariot %.0f" % [w.time, state, w.hero.hp, foe.hp if foe else 0.0]); last = state
			if state == &"spin": turn += 1; w.target_id = -1
			if state == &"open" and turn >= 2: w.select_target(foe.id)
			if state == &"roll" and turn == 1: w.swap_to(&"carbine")
		if foe:
			var band := Gatling.band(foe)
			if turn == 1 and state == &"burst" and not gone:
				var x := lerpf(band[0], band[1], band[2]); var me := Footing.metres(w.hero.pos).x
				if absf(x - me) < .75: gone = true; w.dodge(int(signf(x - band[1])))
			if turn >= 2 and state in [&"roll", &"spin", &"burst"] or turn == 1 and state in [&"open", &"roll"]:
				var c: Body = refuge
				if c.hp > 0.0: w.follow_target(Vec.new(c.pos.x, c.pos.y + 24.0 / 1.0))
		elif turn > 0 and i > 300:
			for k in 50: await process_frame
			break
		await process_frame
	quit()
