extends SceneTree
## Film : le bandit au masque déloge Vesper. Vesper s'abrite, voit la marque, reste une fois pour montrer
## le nuage, sort, puis répond.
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
	w.hero.hp = 400; w.hero.max_hp = 400
	var crate: Body = w.cover[7]
	var refuge := Skirmish.spot(Footing.metres(crate.pos) + Vector2(0, 1.0))
	w.hero.pos = refuge.copy()
	w._spawn(&"masked")
	var foe: Body.Foe = w.foes[-1]
	foe.mind = Skirmish.Mind.new()
	foe.fire_in = INF
	foe.hp = 500.0
	foe.pos = Skirmish.spot(Vector2(Skirmish._middle(w) - .8, 9.0))
	foe.mind.state = &"land"; foe.mind.left = 1.4
	var throws := 0; var burst := -1.0
	for i in 60 * 16:
		if not m.playing: m._play()
		if w.gas.cans and not throws: throws = 1; print("%.2f lancer" % w.time)
		if burst < 0.0 and w.gas.cans and (w.gas.cans[0] as Gas.Can).cloud: burst = w.time; print("%.2f nuage, pv %.0f bouclier %.0f" % [w.time, w.hero.hp, w.shield])
		# Il reste 1,6 s dans le nuage, puis s'écarte.
		if burst >= 0.0 and w.time > burst + 1.6 and w.time < burst + 4.0:
			w.follow_target(Vec.new(refuge.x + 75.0, refuge.y))
		if burst >= 0.0 and w.time > burst + 2.6 and w.target_id < 0:
			w.select_target(foe.id)
		await process_frame
	print("grenades %d, pv %.0f bouclier %.0f" % [throws, w.hero.hp, w.shield])
	quit()
