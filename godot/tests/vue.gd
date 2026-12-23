extends SceneTree
## Contrôle l'affichage seul : projection à l'échelle, tirs, impacts et doigt.
## La simulation est comparée au moteur TypeScript par run.gd.
##   godot --headless --path godot -s tests/vue.gd

var _checks := 0
var _failures := 0


func _ok(good: bool, label: String) -> void:
	_checks += 1
	if not good:
		_failures += 1
		if _failures <= 15:
			print("ÉCHEC ", label)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var worst := 0.0
	var last := 0.0
	for y in range(0, 701, 5):
		var v := Yard.line(y)
		for x in range(0, 401, 20):
			var back := Yard.inverse(Yard.project(Vec.new(x, y)))
			worst = maxf(worst, maxf(absf(back.x - x), absf(back.y - y)))
		_ok(Yard.height(v, 1.8) > last, "taille croissante en %d" % y)
		last = Yard.height(v, 1.8)
	_ok(worst < 1e-9, "projection et inverse réciproques")
	_ok(Yard.line(0) == 328.0, "arrivée à la ligne 328")
	_ok(Yard.boost(328.0) == 1.4 and Yard.boost(462.0) == 1.0, "exagération")
	print("réciprocité : écart maximal ", String.num_scientific(worst))
	var bins := {}
	var starts := 0.0
	var taps := [0, 0]
	for source in [2, 5, 9, 14, 21, 33]:
		_play(source, bins, taps)
	for bin: int in [0, 1, 2]:
		var gaps: Array = bins.get(bin, [])
		gaps.sort()
		if not gaps.is_empty():
			print("impacts %s : %d, hors silhouette %d, écart médian %.1f, 95 %% %.1f, max %.1f" % [["fond", "milieu", "avant"][bin], gaps.size(),
				gaps.filter(func(g: float) -> bool: return g > 0.0).size(), gaps[gaps.size() / 2], gaps[int(gaps.size() * .95)], gaps[-1]])
	print("doigt au centre d'un ennemi : %d sur %d choisissent le bon" % [taps[0], taps[1]])
	print("VUE %d vérifications, %d échecs" % [_checks, _failures])
	quit(1 if _failures else 0)


func _play(source: int, bins: Dictionary, taps: Array) -> void:
	var world := World.new(Level.NEON_LINE, source)
	var stage := Stage.new()
	root.add_child(stage)
	stage.reset(world)
	var known := {}
	var step := 0
	while step < 3000 and world.phase == &"playing":
		world.follow_target(Vec.new(200.0 + 150.0 * sin(step / 40.0), 560.0 + 60.0 * cos(step / 97.0)))
		world.step()
		stage.capture(world)
		for shot: Body.Shot in world.shots + world.foe_shots:
			if known.has(shot.id):
				continue
			known[shot.id] = true
			var first: Vector2 = stage._place_shot(shot, shot.flight.origin, world)
			_ok(first.distance_to(stage._leads[shot.id][2]) < .01, "départ au canon dessiné")
		for event in world.events:
			if event.type != &"impact":
				continue
			var at := Yard.chest(Yard.from_sim(event.point, world.road))
			var feet: Vector2 = stage._feet(event.target.pos)
			var type: StringName = stage._type(event.target)
			var tall := Yard.height(feet.y, Yard.TALL[type])
			var side: float = {&"hero": .56, &"bandit": .71, &"robot": .87, &"cover": .79}[type] * Yard.width(feet.y, type) * .5
			var gap := Vector2(maxf(0.0, absf(at.x - feet.x) - side), maxf(0.0, maxf(at.y - feet.y, feet.y - tall - at.y))).length()
			var bin := 0 if feet.y < 400.0 else 1 if feet.y < 500.0 else 2
			bins[bin] = bins.get(bin, []) + [gap]
			var shown: Vector2 = stage._struck(event, world)
			_ok(shown.y < feet.y and shown.y > feet.y - tall and absf(shown.x - feet.x) < side, "impact dessiné sur la cible")
		stage.consume(world)
		stage.render(world, .5, step / 60.0)
		if step % 30 == 0:
			for foe in world.foes:
				if foe.pos.y < 0.0:
					continue
				var feet := Yard.project(foe.pos)
				taps[1] += 1
				if Yard.foe_at(Vec.new(feet.x, feet.y - Yard.height(feet.y, Yard.TALL[foe.type]) * .5), world.foes) == foe:
					taps[0] += 1
		step += 1
	stage.queue_free()
