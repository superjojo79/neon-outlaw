extends SceneTree
## Film : l'essai du noir (Terrain d'essai). Un joueur automatique vise, coupe un transformateur quand
## les gardes sont là, change de place dans le noir. Sert au contrôle visuel.
func _initialize() -> void:
	Settings.path = "user://essai-film.json"
	Campaign.path = "user://essai-film-campagne.json"
	_go.call_deferred()
func _go() -> void:
	var args := OS.get_cmdline_user_args()
	var seconds := int(args[0]) if args else 32
	var m: Node = load("res://main.tscn").instantiate()
	root.content_scale_size = Vector2i(400, 700)
	root.add_child(m)
	for i in 10: await process_frame
	m.open_trials()
	m.choose(m.NIGHT)
	for i in 30: await process_frame
	m._play()
	m.hud.visible = false
	var w: World = m.world
	w.carried.assign([&"revolver", &"dual", &"shotgun", &"carbine"])
	var pick := 0.0; var way := 1.0; var side := 0.0; var dt := 1.0 / 30.0; var next_cut := 3.5; var moved := false; var end := 0
	for i in 30 * seconds:
		if w.phase != &"playing": end += 1
		if end > 45: break
		if not m.playing and w.phase == &"playing": m._play()
		w.hero.hp = maxf(w.hero.hp, w.hero.max_hp * .6)   # le film doit aller au bout
		pick -= dt; side -= dt
		var boxes := w.cover.filter(func(c: Body) -> bool: return c.sort == Power.SORT and c.hp > 0.0)
		if w.time >= next_cut and boxes and not Power.dark(w) and w.foes.size() >= 2:
			var box: Body = boxes[0]
			if not w.aimed_barrel(): w.aim_barrel(box)
		elif pick <= 0.0 and not w.aimed_foe() and not w.aimed_barrel():
			pick = .45
			var near := Finisher._near(w)
			var clear := near.filter(func(f: Body.Foe) -> bool: return not w._masked(f))
			if clear or near: w.select_target((clear if clear else near)[0].id)
		if Power.dark(w):
			if not moved:
				moved = true
				way = 1.0 if w.hero.pos.x < 200.0 else -1.0
				side = 1.3
				next_cut = w.time + 9.0
		else:
			moved = false
		if side > 0.0: w.follow_target(Vec.new(w.hero.pos.x + 60.0 * way, w.hero.pos.y))
		await process_frame
	print("pv fin %s %.1f s, transformateurs restants %d" % [w.phase, w.time, w.cover.filter(func(c: Body) -> bool: return c.sort == Power.SORT and c.hp > 0.0).size()])
	quit()
