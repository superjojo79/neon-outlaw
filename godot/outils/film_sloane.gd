extends SceneTree
## Film : le duel contre Sloane. Un joueur automatique coupe le courant, sort des cercles et tire.
func _initialize() -> void:
	Settings.path = "user://essai-film.json"
	Campaign.path = "user://essai-film-campagne.json"
	_go.call_deferred()

func _go() -> void:
	var args := OS.get_cmdline_user_args()
	var seconds := int(args[0]) if args else 60
	var m: Node = load("res://main.tscn").instantiate()
	root.content_scale_size = Vector2i(400, 700)
	root.add_child(m)
	for i in 10: await process_frame
	m.open_trials()
	m.choose(m.NIGHT)
	for i in 30: await process_frame
	# Le duel seul : la dernière vague du 4.3, sur son décor.
	var bp := Blueprint.open("res://niveaux/arc4-sloane.json")
	bp.level.waves = [bp.level.waves[-1]]
	bp.level.total = bp.level.waves[0].order.size()
	m._blueprint = bp
	m._level = bp.level
	m.stage.dress(bp, m._detail)
	m.world = m._fresh()
	m.stage.reset(m.world)
	for i in 10: await process_frame
	m._play()
	m.hud.visible = true
	var w: World = m.world
	w.carried.assign([&"revolver", &"dual", &"shotgun", &"carbine"])
	var pick := 0.0; var way := 1.0; var side := 0.0; var dt := 1.0 / 30.0; var next_cut := 7.0; var end := 0
	for i in 30 * seconds:
		if w.phase != &"playing": end += 1
		if end > 45: break
		if not m.playing and w.phase == &"playing": m._play()
		w.hero.hp = maxf(w.hero.hp, w.hero.max_hp * .5)
		pick -= dt; side -= dt
		var boss: Body.Foe = null
		for f: Body.Foe in w.foes:
			if f.type == Sloane.TYPE: boss = f
		var boxes := w.cover.filter(func(c: Body) -> bool: return c.sort == Power.SORT and c.hp > 0.0)
		if w.time >= next_cut and boxes and not Power.dark(w) and boss:
			if not w.aimed_barrel(): w.aim_barrel(boxes[0])
		elif pick <= 0.0 and not w.aimed_foe() and not w.aimed_barrel():
			pick = .45
			var near := Finisher._near(w)
			var clear := near.filter(func(f: Body.Foe) -> bool: return not w._masked(f))
			if clear or near: w.select_target((clear if clear else near)[0].id)
		if Power.dark(w):
			next_cut = w.time + 10.0
			if boss and w.target_id != boss.id: w.select_target(boss.id)
		if boss and boss.mind is Sloane.Mind:
			for strike: Dictionary in (boss.mind as Sloane.Mind).strikes:
				if strike.left < .9 and Footing.metres(w.hero.pos).distance_to(strike.at) < 1.7 and side <= 0.0:
					way = 1.0 if w.hero.pos.x < 200.0 else -1.0
					side = .8
		if side > 0.0: w.follow_target(Vec.new(w.hero.pos.x + 60.0 * way, w.hero.pos.y))
		await process_frame
	print("pv fin %s %.1f s" % [w.phase, w.time])
	quit()
