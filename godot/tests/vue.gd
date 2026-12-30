extends SceneTree
## Contrôle l'affichage seul : projection à l'échelle, tirs, impacts et doigt.
## La simulation est comparée au moteur TypeScript par run.gd.
##   godot --headless --path godot -s tests/vue.gd

var _checks := 0
var _failures := 0
var _through := 0
var _bows: Array[float] = []
var _turns: Array[float] = []


func _ok(good: bool, label: String) -> void:
	_checks += 1
	if not good:
		_failures += 1
		if _failures <= 15:
			print("ÉCHEC ", label)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	Stance.used = Stance.TURNED or OS.get_cmdline_user_args().has("tourne")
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
	_ok(absf(Yard.line(0) - Yard.BACK) < 1e-9 and absf(Yard.line(700) - Yard.FRONT) < 1e-9, "bornes du terrain")
	var paces: Array[float] = []
	for y in range(0, 690, 10):
		paces.append(Yard.away(Yard.line(y)) - Yard.away(Yard.line(y + 10)))
	_ok(paces.max() - paces.min() < 1e-9, "avance constante en mètres")
	print("terrain : %.1f m de long, %.1f m de large ; robot %.1f m/s, bandit %.1f m/s" % [Yard.RUN, Yard.ACROSS, 75.0 * Yard.RUN / 700.0, 100.0 * Yard.RUN / 700.0])
	print("réciprocité : écart maximal ", String.num_scientific(worst))
	_orphans()
	var bins := {}
	var taps := [0, 0]
	for source: int in [2, 5, 9, 14, 21, 33]:
		_play(source, bins, taps)
	for bin: int in [0, 1, 2]:
		var gaps: Array = bins.get(bin, [])
		gaps.sort()
		if not gaps.is_empty():
			@warning_ignore("integer_division")  # Troncature voulue : médiane, indice du milieu.
			var mid: int = gaps.size() / 2
			print("impacts %s : %d, hors silhouette %d, écart médian %.1f, 95 %% %.1f, max %.1f" % [["fond", "milieu", "avant"][bin], gaps.size(),
				gaps.filter(func(g: float) -> bool: return g > 0.0).size(), gaps[mid], gaps[int(gaps.size() * .95)], gaps[-1]])
	_bows.sort()
	_turns.sort()
	@warning_ignore("integer_division")  # Troncature voulue : médianes, indices du milieu.
	var mid_bow: int = _bows.size() / 2
	@warning_ignore("integer_division")  # Troncature voulue : médiane, indice du milieu.
	var mid_turn: int = _turns.size() / 2
	print("balles : %d, écart à la droite médian %.2f, max %.2f ; virage médian %.2f, max %.2f degrés ; corps traversés %d" % [_bows.size(),
		_bows[mid_bow], _bows[-1], _turns[mid_turn], _turns[-1], _through])
	print("doigt au centre d'un ennemi : %d sur %d choisissent le bon" % [taps[0], taps[1]])
	print("VUE %d vérifications, %d échecs" % [_checks, _failures])
	quit(1 if _failures else 0)


## Un personnage détruit ne laisse derrière lui aucun Sprite2D (issue #54).
## Chaque fabrication indique le nombre de sprites qu'elle doit créer.
func _orphans() -> void:
	var makers := {
		"Gunman": [func() -> Actor: return Gunman.new(&"hero"), 0],
		"Walker": [func() -> Actor: return Walker.new().raise(&"boss"), 1],
		"Cart": [func() -> Actor: return Cart.new(), 0],
		"Actor": [func() -> Actor: return Actor.new().setup(Stage.FOES, Stage.FOES_N), 2],
	}
	for label: String in makers:
		var ids: Array[int] = []
		var attached := true
		for i in 100:
			var actor: Actor = makers[label][0].call()
			for sprite: Sprite2D in [actor.body, actor.shadow]:
				if sprite == null:
					continue
				attached = attached and sprite.get_parent() == actor
				ids.append(sprite.get_instance_id())
			actor.free()
		var left := ids.filter(func(id: int) -> bool: return instance_from_id(id) != null).size()
		var expected: int = makers[label][1] * 100
		_ok(ids.size() == expected and attached, "%s : %d sprites rattachés, %d attendus" % [label, ids.size(), expected])
		_ok(left == 0, "%s : %d sprites survivent à la destruction" % [label, left])


func _play(source: int, bins: Dictionary, taps: Array) -> void:
	var world := World.new(Level.STATION, source)
	if &"fitted" in world:
		world.set(&"fitted", true)
	var stage := Stage.new()
	root.add_child(stage)
	stage.reset(world)
	var paths := {}
	var sides := {}
	var step := 0
	while step < 3000 and world.phase == &"playing":
		world.follow_target(Vec.new(200.0 + 150.0 * sin(step / 40.0), 560.0 + 60.0 * cos(step / 97.0)))
		# Un ennemi peut tirer et tomber dans le même pas : le chercher parmi les présents.
		var present := world.foes.duplicate()
		world.step()
		stage.capture(world)
		for shot: Body.Shot in world.shots + world.foe_shots:
			var mark: Array = stage._marks[shot.id]
			if not paths.has(shot.id):
				paths[shot.id] = [mark[0]]
				var owner: Body = world.hero
				for foe: Body.Foe in present:
					if shot.kind != &"bullet" and foe.fired_at == world.time and _tip(foe, world).distance_to(mark[0]) < _tip(owner, world).distance_to(mark[0]):
						owner = foe
				var off := _tip(owner, world).distance_to(mark[0])
				_ok(off < .01, "départ au canon dessiné, %s, %.2f unités" % [owner.kind, off])
			paths[shot.id].append(mark[1])
			_crossed(shot, mark[1], world, sides)
		for event in world.events:
			if event.type == &"impact":
				_struck(event, bins)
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
	for id: int in paths:
		_straight(paths[id])
	stage.queue_free()


func _type(body: Body) -> StringName:
	return (body as Body.Foe).type if body is Body.Foe else body.kind


func _tip(body: Body, world: World) -> Vector2:
	if body == world.hero and Stance.braced(world.weapon):
		return world.hero_tip(body.goal)
	return Yard.aimed_muzzle(Yard.project(body.pos).to_vector(), _type(body), body.goal)


## Une balle encore en vol n'a traversé aucun corps par le milieu.
func _crossed(shot: Body.Shot, at: Vector2, world: World, sides: Dictionary) -> void:
	var ground := Yard.project(shot.pos).y
	var targets: Array = world.foes if shot.kind == &"bullet" else [world.hero]
	for body: Body in targets + world.cover:
		if body.pos.y < 0.0:
			continue
		var feet := Yard.project(body.pos)
		var key := Vector2i(shot.id, body.id)
		var side := signf(ground - feet.y)
		if sides.get(key, side) != side:
			var tall := Yard.height(feet.y, Yard.TALL[_type(body)])
			var up := (feet.y - at.y) / tall
			if absf(at.x - feet.x) < tall * .1 and up > .1 and up < .65:
				_through += 1
				_ok(false, "corps traversé au centre")
		sides[key] = side


## Le point d'impact est sur le dessin de la cible.
func _struck(event: Dictionary, bins: Dictionary) -> void:
	var at: Vector2 = event.point.to_vector()
	var body: Body = event.target
	var feet := Yard.project(body.pos)
	var type := _type(body)
	var tall := Yard.height(feet.y, Yard.TALL[type])
	var side: float = {&"hero": .56, &"bandit": .71, &"robot": .87, &"cover": .79}[type] * Yard.width(feet.y, type) * .5
	var gap := Vector2(maxf(0.0, absf(at.x - feet.x) - side), maxf(0.0, maxf(at.y - feet.y, feet.y - tall - at.y))).length()
	var bin := 0 if feet.y < 400.0 else 1 if feet.y < 500.0 else 2
	bins[bin] = bins.get(bin, []) + [gap]
	# Contre Vesper et les caisses, le bord de la balle suffit.
	var reach := Yard.drawn_radius(6.0, feet.y) if type in [&"hero", &"cover"] else .01
	_ok(gap < reach, "impact hors de la silhouette, %.1f unités" % gap)


## Une balle ne tourne pas : cap constant et aucun écart à la droite.
func _straight(path: Array) -> void:
	if path.size() < 4 or path[0].distance_to(path[-1]) < 20.0:
		return
	var chord: Vector2 = (path[-1] - path[0]).normalized()
	var bow := 0.0
	var turn := 0.0
	for i in range(1, path.size()):
		bow = maxf(bow, absf((path[i] - path[0]).cross(chord)))
		if path[i].distance_to(path[i - 1]) > .001:
			turn = maxf(turn, absf(rad_to_deg(chord.angle_to(path[i] - path[i - 1]))))
	_bows.append(bow)
	_turns.append(turn)
	_ok(bow < .1 and turn < .1, "balle déviée de %.1f unités et %.0f degrés" % [bow, turn])
