extends SceneTree
## Film des quatre attaques spéciales : Verdict, Rafale, Souffle, Lunette.
func _initialize() -> void: Settings.path = "user://essai-film.json"; _go.call_deferred()
func _go() -> void:
	var m: Node = load("res://main.tscn").instantiate()
	root.content_scale_size = Vector2i(400, 866); root.add_child(m)
	m.open_trials(); m.choose(m.ARENA); m.hud.measuring = false; m.hud._stats.hide()
	for i in 6: await process_frame
	m._play()
	var w: World = m.world
	w.to_spawn = 1; w._spawn_timer = -INF; w.arrivals.clear()
	for c: Body in w.cover.duplicate():
		w._damage_cover(c, c.hp)
	var frame := 0
	for weapon: StringName in [&"revolver", &"dual", &"shotgun", &"carbine"]:
		w.foes.clear(); w.foe_shots.clear(); w.weapon = weapon
		for spot: Vector2 in [Vector2(2.6, 12.0), Vector2(5.0, 14.5), Vector2(7.4, 12.5)]:
			w._spawn(&"bandit")
			var f: Body.Foe = w.foes[-1]
			if weapon == &"shotgun": spot = Vector2(spot.x, spot.y + 2.6)
			f.pos = Skirmish.spot(spot); f.age = 1.0
			f.mind = Skirmish.Mind.new(); f.mind.state = &"rest"; f.mind.left = INF; f.fire_in = INF
		for i in 30: frame += await _one(m)
		print("SPE ", weapon, " debut ", frame)
		w.finish.gauge = 1.0; print("SPE parti ", w.special())
		if weapon == &"carbine":
			for i in 20: frame += await _one(m)
			var skull := Finisher.head(w.foes[0])
			var from := w.finish.sight
			for i in 50:
				w.finish.sight = from.lerp(Vector2(skull.x, skull.y), smoothstep(0, 1, i / 49.0)); w.finish._held_foe = -1; frame += await _one(m)
			w.finish.release = true
		for i in (200 if weapon == &"revolver" else 160): frame += await _one(m)
		print("SPE ", weapon, " fin ", frame)
	quit()
func _one(m: Node) -> int:
	if not m.playing: m._play()
	await process_frame
	return 1
