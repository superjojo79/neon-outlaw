extends SceneTree
## Film de la lunette : tête, corps, manqué à gauche, acier.
func _initialize() -> void: Settings.path = "user://essai-film.json"; _go.call_deferred()
func _go() -> void:
	var m: Node = load("res://main.tscn").instantiate()
	root.content_scale_size = Vector2i(400, 866); root.add_child(m)
	m.open_trials(); m.choose(m.ARENA); m.hud.measuring = false; m.hud._stats.hide()
	for i in 6: await process_frame
	m._play()
	var w: World = m.world
	w.to_spawn = 1; w._spawn_timer = -INF; w.arrivals.clear()
	w.weapon = &"carbine"
	for case: int in 4:
		for i in 25: await _one(m)
		w.foes.clear(); w._spawn(&"bandit" if case != 1 else &"enforcer")
		var f: Body.Foe = w.foes[-1]
		var steel: Body = w.cover.filter(func(c: Body) -> bool: return c.sort == &"steel")[0]
		f.pos = Skirmish.spot(Vector2(3.6, 14.0) if case != 3 else Footing.metres(steel.pos) + Vector2(0, -1.4)); f.age = 1.0
		f.mind = Skirmish.Mind.new(); f.mind.state = &"rest"; f.mind.left = INF; f.fire_in = INF
		w.finish.gauge = 1.0; w.special()
		var skull := Finisher.head(f); var feet := Yard.project(f.pos).to_vector(); var m1 := Yard.height(feet.y, 1.0)
		var goal: Vector2 = [Vector2(skull.x, skull.y), feet - Vector2(0, m1), feet + Vector2(-m1, -m1 * 1.1), feet - Vector2(0, m1 * .5)][case]
		var from := w.finish.sight + Vector2(12, 8)
		for i in 50:
			w.finish.sight = from.lerp(goal, smoothstep(0, 1, i / 49.0)); w.finish._held_foe = -1; await _one(m)
		w.finish.release = true
		for i in 90: await _one(m)
		print("LUN ", case, " ", w.finish.echo, " pv ", f.hp)
	quit()
func _one(m: Node) -> void:
	if not m.playing: m._play()
	await process_frame
