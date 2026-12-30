extends SceneTree
## Film : le duel contre Cole (1.3, la prison). Joueur automatique : il vise le plus proche, esquive les tirs
## annoncés et, quand Cole recharge, le vise avec l'arme la plus forte à cette distance.
func _initialize() -> void:
	Settings.path = "user://essai-film.json"
	Campaign.path = "user://essai-film-campagne.json"
	_go.call_deferred()
func _go() -> void:
	var m: Node = load("res://main.tscn").instantiate()
	root.content_scale_size = Vector2i(400, 700)
	root.add_child(m)
	var c: Campaign = m.campaign
	c.new_game()
	c.done = ["P", "1.1", "1.2"]
	c.hero.weapons = ["revolver", "dual", "shotgun"]
	c.phase = &"map"
	m._pick("1.3")
	for i in 60 * 3: await process_frame
	m._enter()
	var w: World = m.world
	# Seule la dernière vague, celle de Cole : le duel sans les deux minutes qui le précèdent.
	w.config = w.config.duplicate(true)
	w.config.waves = [w.config.waves[-1]]
	w.config.total = w.config.waves[0].order.size()
	w.to_spawn = w.config.total
	w.wave_count = 1
	var pick := 0.0; var seen: Array[float] = []; var shots := 0; var way := 1.0; var side := 0.0; var veiled := 0.0; var end := 0; var last := 0; var met := false; var aimed := false
	for i in 60 * 45:
		if w.phase != &"playing": end += 1
		if end > 100: break
		if not m.playing and w.phase == &"playing": m._play()
		pick -= 1.0 / 60.0; side -= 1.0 / 60.0
		if w.walled() and w.foes.size() > 1 and pick <= 0.0: w.target_id = -1
		if pick <= 0.0 and not w.aimed_foe():
			pick = .45
			var near := Finisher._near(w)
			var clear := near.filter(func(f: Body.Foe) -> bool: return not w._masked(f))
			if clear or near: w.select_target((clear if clear else near)[0].id)
		for f in w.foes:
			if f.type != &"marshal": continue
			if not met: met = true; print("pv cole %.2f" % (i / 60.0 + 3.0))
			if Cole.reloading(f) and w.target_id != f.id: w.select_target(f.id)
		if not met: w.follow_target(Vec.new(200.0, 690.0))     # il attend Cole au fond, pour voir le tir ajusté
		for f in w.foes:
			if f.type == &"marshal" and f.telegraph > 0.0 and (f.mind as Skirmish.Mind).heavy and not aimed:
				aimed = true; print("pv ajusté %.2f" % (i / 60.0))
		var foe := w.aimed_foe()
		if foe and pick <= 0.2:
			var gap := Footing.metres(foe.pos).distance_to(Footing.metres(w.hero.pos))
			var want := &"shotgun" if foe.type == &"enforcer" and gap < 10.0 else &"dual" if gap < 13.0 else &"revolver"
			if w.ammo.dry(want): want = &"revolver"
			w.swap_to(want)
		for e: Dictionary in w.events:
			if e.type == &"foe_fire": seen.append(w.time + .25)
		if seen and w.time >= seen[0]:
			seen.pop_front(); shots += 1
		if shots >= 2:
			shots = 0
			way = -1.0 if w.hero.pos.x > 260.0 else 1.0 if w.hero.pos.x < 140.0 else -way
			w.dodge(int(way)); side = .5
		veiled = veiled + 1.0 / 60.0 if foe and w._masked(foe) else 0.0
		if side > 0.0: w.follow_target(Vec.new(w.hero.pos.x + 60.0 * way, w.hero.pos.y))
		elif veiled > 1.5: w.follow_target(Vec.new(200.0 + 130.0 * sin(w.time * .9), w.hero.pos.y))
		if w.finish.gauge >= 1.0 and w.foes.size() >= 2: w.special()
		if w.wave != last:
			last = w.wave; print("pv vague %d à %.1f s, %.0f PV" % [w.wave, w.time, w.hero.hp])
		await process_frame
	print("pv fin %s %.1f s %.0f PV" % [w.phase, w.time, w.hero.hp])
	for t: String in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(Campaign.path + t)
	quit()
