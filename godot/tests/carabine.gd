extends "res://tests/visee.gd"
## Vesper à la carabine et au fusil à pompe : tout le corps tourne, les deux mains restent sur l'arme en marche,
## en visée, au tir, au levier et à la pompe, et rien de tout cela ne change ni ne retarde un tir.
##   godot --headless --path . -s tests/carabine.gd
##   godot --path . --resolution 480x640 -s tests/carabine.gd -- film <dossier> <arme> [avant]


func _run() -> void:
	Gunman.chosen = OS.get_cmdline_user_args().has("nouveau")
	var args := OS.get_cmdline_user_args()
	if args and args[0] == "film":
		Stance.whole = not args.has("avant")
		await _show(args[1], StringName(args[2]))
		quit()
		return
	var same := 0
	for weapon: StringName in [&"carbine", &"shotgun"]:
		var now: Array = await _game(weapon, true)
		var before: Array = await _game(weapon, false)
		_ok(now == before and now.size() > 60, "%s, mêmes tirs, aux mêmes instants : %d et %d" % [weapon, now.size(), before.size()])
		same += now.size()
	Stance.whole = true
	await _changes()
	print("CARABINE %d vérifications, %d échecs, %d tirs identiques" % [_checks, _failures, same])
	quit(1 if _failures else 0)


func _game(weapon: StringName, whole: bool) -> Array:
	Stance.whole = whole
	var world := World.new(Level.STATION, 5)
	world.fitted = true
	world.weapon = weapon
	world.hero.hp = 1e6
	var stage := _stage(world)
	await process_frame
	var motion := (stage._shown[world.hero.id] as Gunman).motion
	var turned := motion.turned
	var shots := []
	var off := 0.0
	var long := 0.0
	var gap := 0.0
	var levers := 0
	var held := 0.0
	var low := 0.0
	var high := 0.0
	var jump := 0.0
	var last := 0.0
	for step in 3600:
		world.follow_target(Vec.new(200.0 + 150.0 * sin(step / 40.0), 560.0 + 60.0 * cos(step / 97.0)))
		if step % 90 == 0 and world.foes:
			@warning_ignore("integer_division")  # Troncature voulue : un ennemi visité tous les 90 pas (step >= 0).
			world.select_target(world.foes[step / 90 % world.foes.size()].id)
		world.step()
		if world.phase != &"playing":
			break
		stage.capture(world)
		stage.render(world, 1.0, world.time)
		var fires := world.hero.fired_at == world.time
		if fires:
			var shot: Body.Shot = world.shots[-1]
			shots.append([world.time, shot.pos.x, shot.pos.y, shot.flight.velocity.to_vector()])
			gap = maxf(gap, _hero_gap(world, motion, world.shots.size() - world.shot_count()))
		if not whole:
			continue
		for hand in turned.hands if turned.lever < .05 else []:
			off = maxf(off, hand.distance_to(Geometry2D.get_closest_point_to_segment(hand, turned.line[0], turned.line[1])))
		long = maxf(long, turned.stretch)
		low = minf(low, turned.yaw)
		high = maxf(high, turned.yaw)
		if step > 30:
			jump = maxf(jump, absf(turned.yaw - last))
		last = turned.yaw
		if fires:
			held = maxf(held, turned.lever)
		levers += int(turned.lever > .97)
		if not turned.on or turned.gun_front.visible == turned.gun_back.visible or motion.grips.any(func(g: Grip) -> bool: return g.pieces[-1].visible):
			_ok(false, "une seule carabine à l'image, pas %d" % step)
	if whole:
		_ok(off < 45.0, "mains sur l'arme : %.0f unités de l'axe" % off)
		_ok(long < 1.4, "bras au plus %.2f fois le dessin" % long)
		_ok(gap < .1, "canon et balle : %.2f°" % gap)
		_ok(held == 0.0, "le levier ne retient aucun tir : %.2f" % held)
		_ok(levers > 30, "levier manœuvré : %d images" % levers)
		_ok(low < -.6 and high > .6, "le corps tourne des deux côtés : %.0f° à %.0f°" % [rad_to_deg(low), rad_to_deg(high)])
		_ok(jump < deg_to_rad(26.0), "pas de saut du corps : %.0f° en une image" % rad_to_deg(jump))
		print(weapon, " : corps %.0f° à %.0f°, au plus %.0f° par image ; mains à %.0f unités de l'axe, bras %.2f" % [rad_to_deg(low), rad_to_deg(high), rad_to_deg(jump), off, long])
	stage.queue_free()
	return shots


## Changer d'arme et tomber rendent le dessin de dos.
func _changes() -> void:
	var world := _world()
	var foe := _foe(world, Vec.new(60, 300))
	var stage := _stage(world)
	await process_frame
	var motion := (stage._shown[world.hero.id] as Gunman).motion
	var frames := func(n: int) -> void:
		for i in n:
			world.time += World.STEP
			world._face(world.hero_goal())
			stage.capture(world)
			stage.render(world, 1.0, world.time)
	world.select_target(foe.id)
	for weapon: StringName in [&"revolver", &"carbine", &"shotgun", &"carbine", &"dual"]:
		world.weapon = weapon
		frames.call(20)
		_ok(motion.turned.on == Stance.turned(weapon), "corps tourné seulement à deux mains : %s" % weapon)
		var coat := motion.skeleton.get_node(^"../Pieces/coat_l") as CanvasItem
		_ok(motion.turned.body_turned() and not coat.visible, "un seul manteau tourné : %s" % weapon)
		if not Stance.turned(weapon):
			_ok(motion.turned.pistols and motion.grips.any(func(g: Grip) -> bool: return g.weapon == weapon and g.pieces[-1].visible), "buste tourné et armes visibles : %s" % weapon)
	world.weapon = &"carbine"
	frames.call(20)
	world.hero.hp = 0.0
	for i in 90:
		stage.render(world, 1.0, 1000.0 + i / 60.0)
		if i == 14:
			_ok(not motion.turned.on, "la chute reprend le dessin de dos")
	_ok(motion.prone > .99, "chute terminée")
	stage.queue_free()


## Marche dans les quatre sens, cible qui passe d'un bord à l'autre, tirs et levier.
func _show(folder: String, weapon: StringName) -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var title := Label.new()
	title.add_theme_font_size_override(&"font_size", 22)
	title.position = Vector2(16, 12)
	var above := CanvasLayer.new()
	above.layer = 50
	above.add_child(title)
	root.add_child(above)
	var world := _world()
	world.weapon = weapon
	world.hero.hp = 1e6
	world.hero.pos = Vec.new(200, 590)
	var foe := _foe(world, Vec.new(40, 300))
	foe.speed = 0.0
	var stage := _stage(world)
	await process_frame
	const PLAN := [[0, "Visée et tir"], [270, "Marche de côté"], [540, "Avance et recul"], [720, "Changement de côté"], [900, ""]]
	for i in 900:
		var part: Array = PLAN.filter(func(p: Array) -> bool: return i >= p[0])[-1]
		title.text = ("Avant : " if not Stance.whole else "Après : ") + (part[1] as String).to_lower()
		foe.pos = Vec.new(200.0 - 165.0 * cos(i / 270.0 * TAU), 330.0 + 90.0 * sin(i / 135.0 * PI))
		if i >= 720:
			@warning_ignore("integer_division")  # Troncature voulue : alternance de côté tous les 45 pas (i >= 0).
			foe.pos = Vec.new(60.0 if i / 45 % 2 else 340.0, 330)
		elif i >= 540:
			world.follow_target(Vec.new(200, 590.0 - 110.0 * sin((i - 540) / 180.0 * TAU)))
		elif i >= 270:
			world.follow_target(Vec.new(200.0 + 130.0 * sin((i - 270) / 270.0 * TAU), 590))
		world.select_target(foe.id)
		world.step()
		stage.capture(world)
		stage.render(world, 1.0, world.time)
		var feet := Yard.project(world.hero.pos).to_vector()
		var zoom := 330.0 / Yard.height(feet.y, 1.8)
		stage.scale = Vector2(zoom, zoom)
		stage.position = Vector2(240, 560) - feet * zoom
		await process_frame
		await RenderingServer.frame_post_draw
		if i % 2:
			continue
		var image := root.get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		@warning_ignore("integer_division")  # Troncature voulue : numéro de l’image du film (i >= 0).
		image.save_jpg(folder.path_join("%04d.jpg" % (i / 2)), .92)
	print("CARABINE film")
