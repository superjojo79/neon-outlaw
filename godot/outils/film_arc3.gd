extends SceneTree
## Film : un lieu de l'arc 3 (-- 3.1). Un joueur automatique vise, passe par les parois quand la cible est
## cachée, sort des cercles des drones et esquive. Sert au contrôle visuel.
func _initialize() -> void:
	Settings.path = "user://essai-film.json"
	Campaign.path = "user://essai-film-campagne.json"
	_go.call_deferred()
func _go() -> void:
	var args := OS.get_cmdline_user_args()
	var id: String = args[0] if args else "3.1"
	var seconds := int(args[1]) if args.size() > 1 else 40
	var m: Node = load("res://main.tscn").instantiate()
	root.content_scale_size = Vector2i(400, 700)
	root.add_child(m)
	var c: Campaign = m.campaign
	c.new_game()
	c.done = ["P", "1.1", "1.2", "1.3", "2.1", "2.2", "2.3", "3.1", "3.2"].filter(func(x: String) -> bool: return x < id or id == "Q3" and x == "3.1" or x == "P")
	c.hero.weapons = ["revolver", "dual", "shotgun", "carbine"]
	c.phase = &"map"
	m._pick(id)
	for i in 30 * 2: await process_frame
	m._enter()
	var w: World = m.world
	var pick := 0.0; var seen: Array[float] = []; var way := 1.0; var side := 0.0; var veiled := 0.0; var end := 0
	var dt := 1.0 / 30.0
	for i in 30 * seconds:
		if w.phase != &"playing": end += 1
		if end > 60: break
		if not m.playing and w.phase == &"playing": m._play()
		w.hero.hp = maxf(w.hero.hp, w.hero.max_hp * .5)   # le film doit aller au bout
		pick -= dt; side -= dt
		if pick <= 0.0 and not w.aimed_foe():
			pick = .45
			var near := Finisher._near(w)
			var clear := near.filter(func(f: Body.Foe) -> bool: return not w._masked(f))
			if clear or near:
				w.relay = -1
				w.select_target((clear if clear else near)[0].id)
		var foe := w.aimed_foe()
		if foe and pick <= .2 and w.relay < 0 and w._masked(foe):
			for pane in Ricochet.panes(w):
				if Ricochet.reaches(w, pane, foe):
					w.relay = pane.id
					break
		for f: Body.Foe in w.foes:
			if f.type == &"drone" and f.mind is Drone.Mind and f.mind.lock > .45 and Footing.metres(w.hero.pos).distance_to(f.mind.mark) < Drone.RADIUS + .2:
				way = 1.0 if Footing.metres(w.hero.pos).x < Skirmish._middle(w) else -1.0
				side = .8
		for e: Dictionary in w.events:
			if e.type == &"foe_fire": seen.append(w.time + .3)
		if seen and w.time >= seen[0]:
			seen.pop_front()
			way = -1.0 if w.hero.pos.x > 260.0 else 1.0 if w.hero.pos.x < 140.0 else -way
			w.dodge(int(way)); side = .5
		veiled = veiled + dt if foe and w._masked(foe) else 0.0
		if side > 0.0: w.follow_target(Vec.new(w.hero.pos.x + 60.0 * way, w.hero.pos.y))
		elif veiled > 1.5: w.follow_target(Vec.new(200.0 + 130.0 * sin(w.time * .9), w.hero.pos.y))
		if w.finish.gauge >= 1.0 and w.foes.size() >= 2: w.special()
		await process_frame
	print("pv fin %s %s %.1f s %.0f PV" % [id, w.phase, w.time, w.hero.hp])
	for t: String in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(Campaign.path + t)
	quit()
