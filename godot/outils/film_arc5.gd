extends SceneTree
## Film : le duel contre le Baron. Un joueur automatique casse les batteries, sort des cercles, roule
## quand on le tire à soi, profite de la poitrine ouverte et rouvre la vanne.
##   outils/film.sh film_arc5            (secondes en argument, 90 par défaut)
func _initialize() -> void:
	Settings.path = "user://essai-film.json"
	Campaign.path = "user://essai-film-campagne.json"
	_go.call_deferred()


func _go() -> void:
	var args := OS.get_cmdline_user_args()
	var seconds := int(args[0]) if args else 90
	var m: Node = load("res://main.tscn").instantiate()
	root.content_scale_size = Vector2i(400, 700)
	root.add_child(m)
	for i in 10:
		await process_frame
	m.open_trials()
	m.choose(m.NIGHT)
	for i in 30:
		await process_frame
	# Le duel seul : la dernière vague du toit, sur son décor.
	var bp := Blueprint.open("res://niveaux/arc5-toit.json")
	bp.level.waves = [bp.level.waves[-1]]
	bp.level.total = bp.level.waves[0].order.size()
	m._blueprint = bp
	m._level = bp.level
	m.stage.dress(bp, m._detail)
	m.world = m._fresh()
	m.stage.reset(m.world)
	for i in 10:
		await process_frame
	m._play()
	m.hud.visible = true
	m.hud.measuring = false
	var w: World = m.world
	w.carried.assign([&"revolver", &"dual", &"shotgun", &"carbine"])
	var pick := 0.0
	var side := 0.0
	var way := 1.0
	var end := 0
	var pulled := 0.0
	var hurt := 0.0
	var seen := {}
	var last := w.hero.hp
	for i in 60 * seconds:
		if w.phase != &"playing":
			end += 1
			m.hud._panel.hide()  # la fin du Baron se voit sous le bandeau d'essai
		if end > 150:
			break
		if not m.playing and w.phase == &"playing":
			m._play()
		hurt += maxf(0.0, last - w.hero.hp)
		w.hero.hp = maxf(w.hero.hp, w.hero.max_hp * .5)
		last = w.hero.hp
		var dt := 1.0 / 60.0
		pick -= dt
		side -= dt
		var boss := Baron.find(w)
		var mind: Baron.Mind = boss.mind if boss and boss.mind is Baron.Mind else null
		if mind:
			if not seen.has(mind.phase):
				seen[mind.phase] = w.time
				print("pv phase %d à %.1f s, vie %d/%d, dégâts reçus %d" % [mind.phase, w.time, boss.hp, boss.max_hp, hurt])
			var cells := w.cover.filter(func(c: Body) -> bool: return c.sort == Baron.CELL and c.hp > 0.0)
			if mind.phase == 1 and cells:
				if not w.aimed_barrel():
					w.aim_barrel(cells[0])
			elif pick <= 0.0 and w.target_id != boss.id and not w.aimed_barrel():
				pick = .5
				w.select_target(boss.id)
			# Il réagit à la traction après une demi-seconde.
			pulled = pulled + dt if mind.action == &"pull" else 0.0
			if pulled > .9:
				w.dodge(1 if w.hero.pos.x < 200.0 else -1)
				pulled = 0.0
			var threat := Vector2.INF
			for strike: Dictionary in mind.strikes:
				if strike.left < .8:
					threat = strike.at
			if mind.action == &"aim" and mind.wait < .6:
				threat = mind.punch_at
			for fire: Baron.Fire in w.fires:
				if Footing.metres(w.hero.pos).distance_to(fire.at) < 1.5:
					threat = fire.at
			if threat.is_finite() and Footing.metres(w.hero.pos).distance_to(threat) < 1.9 and side <= 0.0:
				way = 1.0 if w.hero.pos.x < 200.0 else -1.0
				side = .6
		if side > 0.0:
			w.follow_target(Vec.new(w.hero.pos.x + 60.0 * way, w.hero.pos.y))
		await process_frame
	var left := Baron.find(w)
	print("pv fin %s %.1f s, Baron %d, dégâts reçus %d" % [w.phase, w.time, left.hp if left else 0.0, hurt])
	quit()
