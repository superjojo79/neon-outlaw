extends SceneTree
## Vesper. Sans affichage : canon, pieds, pause et chute, pour chaque arme. Avec « film » : images à
## 60 par seconde, pour une arme.
##   godot --headless --path . -s tests/vesper.gd
##   godot --path . --resolution 960x720 -s tests/vesper.gd -- film <dossier> revolver|dual|shotgun|carbine

var _failures := 0
var _checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _ok(good: bool, label: String) -> void:
	_checks += 1
	if not good:
		_failures += 1
		if _failures < 20:
			print("ÉCHEC ", label)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	Stance.used = Stance.TURNED or args.has("tourne")
	Gunman.chosen = args.has("nouveau")
	if args and args[0] == "chute":
		await _tumble(args[1])
	elif args and args[0] == "film":
		await _film(args[1], args[2])
	else:
		await _check()
	quit(1 if _failures else 0)


func _stage(world: World) -> Stage:
	var stage := Stage.new()
	root.add_child(stage)
	stage.dress(Campaign.scene(1), 2.7)
	stage.backdrop.fit(-200.0, 772.0)
	stage.reset(world)
	return stage


func _world() -> World:
	var world := World.new(Level.STATION.merged({cover = []}, true), 3)
	world.fitted = true
	world.to_spawn = 0
	world.hero.pos = Vec.new(200, 560)
	return world


func _check() -> void:
	for weapon: StringName in Level.WEAPONS:
		await _walk(weapon)
	await _aim_transition()
	await _defeat()
	print("VESPER %d vérifications, %d échecs" % [_checks, _failures])


## Visée contrôlée au départ d'un pas : les quatre armes, les trois côtés.
## L'arme doit prendre son angle à la première image du tir, sans attendre la pose de marche.
func _aim_transition() -> void:
	for weapon: StringName in Level.WEAPONS:
		for side: float in [-1.0, 0.0, 1.0]:
			var world := _world()
			world.weapon = weapon
			var stage := _stage(world)
			await process_frame
			var actor: Gunman = stage._shown[world.hero.id]
			var motion := actor.motion
			var feet := Yard.project(world.hero.pos).to_vector()
			var aim_angle: float = side * .72
			var target := feet + Vector2(sin(aim_angle), -cos(aim_angle)) * 180.0
			world.hero.goal = target
			world._face(target)
			motion.side_to = world.hero.side
			motion.weapon = weapon
			# Deux pas courts mettent les appuis en mouvement avant le tir.
			for i in 2:
				world.time += World.STEP
				world.hero.pos.x += 1.0
				motion.step(world.hero.pos)
				actor.play(world.hero, 1.0, world.time, world.time, false, true, target)
			world.time += World.STEP
			world.hero.fired_at = world.time
			motion.step(world.hero.pos)
			actor.play(world.hero, 1.0, world.time, world.time, false, true, target)
			_ok(motion._fired == world.time, "%s %s : tir reçu à l'image" % [weapon, side])
			_ok(motion._aim >= .99, "%s %s : bras levé dès le tir (%.2f)" % [weapon, side, motion._aim])
			_ok(motion.turned.body_turned(), "%s %s : corps dessiné en rotation" % [weapon, side])
			if side != 0.0:
				_ok(motion.turned.yaw * side > deg_to_rad(8.0), "%s %s : rotation du corps (%.1f°)" % [weapon, side, rad_to_deg(motion.turned.yaw)])
			var grip: Grip = motion.grips.filter(func(g: Grip) -> bool: return g.weapon == weapon and g.aimed)[0]
			var turn: float = motion._turn if Stance.braced(weapon) else float(motion._angle.get(grip, NAN))
			_ok(is_finite(turn) and (absf(turn) > .25 if side != 0.0 else absf(turn) < .25), "%s %s : pose orientée vers la cible (%.2f rad)" % [weapon, side, turn])
			if side != 0.0:
				var mirror := motion._flank() if weapon == &"revolver" and Stance.braced(weapon) else 1.0
				_ok(angle_difference(motion.head.rest.get_rotation(), motion.head.rotation) * mirror * side > .01, "%s %s : la tête accompagne la visée" % [weapon, side])
			var shoulder := grip.upper.global_position
			var wrist := grip.hand.global_position
			var scale := maxf(.001, absf(actor.scale.x))
			var extension := shoulder.distance_to(wrist) / scale
			_ok(extension <= Grip.ARM * 1.2, "%s %s : bras sans extension excessive (%.1f)" % [weapon, side, extension])
			stage.reset(_world())
			stage.queue_free()


func _walk(weapon: StringName) -> void:
	var world := _world()
	world.hero.hp = 1e6
	world.hero.max_hp = 1e6
	world.weapon = weapon
	var stage := _stage(world)
	await process_frame
	var actor: Gunman = stage._shown[world.hero.id]
	var motion := actor.motion
	var slip := 0.0
	var gap := 0.0
	var worst_reach := 0.0
	var shots := 0
	var lifted := 0
	var seed_ := RandomNumberGenerator.new()
	seed_.seed = 7
	var way := Vector2.ZERO
	for step in 6000:
		if step % 45 == 0:
			way = Vector2(seed_.randf_range(-1, 1), seed_.randf_range(-1, 1)).normalized() * [0.0, .8, 2.0, 3.6][seed_.randi() % 4]
		world.hero.pos = Vec.new(clampf(world.hero.pos.x + way.x, 30, 370), clampf(world.hero.pos.y + way.y, 420, 660))
		world.time += World.STEP
		if step % 17 == 0:
			world.hero.fired_at = world.time
			shots += 1
		var before := motion.feet_to.duplicate()
		var held := motion.planted.duplicate()
		stage.capture(world)
		for leg in 2:
			if held[leg] and motion.planted[leg]:
				slip = maxf(slip, (before[leg] as Vector3).distance_to(motion.feet_to[leg]))
			lifted += int(held[leg] and not motion.planted[leg])
			worst_reach = maxf(worst_reach, Vector2(motion.feet_to[leg].x, motion.feet_to[leg].y).distance_to(motion.spot))
		stage.render(world, 1.0, world.time)
		if world.hero.fired_at == world.time and step > 60:
			# Le canon dessiné, dans le repère de la scène de jeu.
			for grip in motion.grips:
				if grip.weapon == weapon and grip.aimed:
					_ok((motion.turned.gun_front.visible != motion.turned.gun_back.visible) if motion.turned.on else grip.pieces[-1].visible, "arme montrée")
					var tip := stage._actors.get_global_transform().affine_inverse() * grip.barrel.global_position
					gap = maxf(gap, tip.distance_to(world.hero_tip(world.hero.goal) if Stance.braced(weapon) else Yard.muzzle(Yard.project(world.hero.pos).to_vector(), &"hero", grip.tip)))
	_ok(gap < .05, "départ des balles au canon dessiné : %.3f px" % gap)
	_ok(slip == 0.0, "pied posé immobile : %.4f m" % slip)
	_ok(worst_reach < 2.2, "pied à portée : %.2f m" % worst_reach)
	_ok(lifted > 60, "il fait des pas : %d" % lifted)
	# Pause : le temps de la simulation ne bouge plus, l'image non plus.
	var pose := _pose(motion)
	for i in 30:
		stage.render(world, 1.0, world.time + i / 60.0)
	var after := _pose(motion)
	var drift := 0.0
	for i in pose.size():
		if pose[i] is Transform2D:
			drift = maxf(drift, (pose[i] as Transform2D).origin.distance_to((after[i] as Transform2D).origin))
			drift = maxf(drift, (pose[i] as Transform2D).x.distance_to((after[i] as Transform2D).x))
	_ok(drift < .001, "figé pendant la pause : %.4f" % drift)
	# Duel au ralenti : l'animation avance avec la simulation, pas avec l'horloge.
	world.hero.fired_at = world.time
	stage.render(world, 1.0, world.time)
	for i in 4:
		world.time += World.STEP * .25
		stage.render(world, 1.0, world.time + i)
	_ok(motion.recoil < 1.0, "recul au rythme de la simulation : %.2f" % motion.recoil)
	# Chute jusqu'au bout alors que la simulation est arrêtée, puis relance.
	world.hero.hp = 0.0
	for i in 100:
		stage.render(world, 1.0, 1000.0 + i / 60.0)
	_ok(motion.prone > .99, "chute terminée : %.2f" % motion.prone)
	stage.reset(_world())
	stage.queue_free()
	print("VESPER %s : %d tirs, écart au canon %.4f px, glissement %.4f m, %d pas" % [Level.WEAPONS[weapon], shots, gap, slip, lifted])


## En jeu : la chute se voit avant le panneau.
func _defeat() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	main.open_trials()
	main._play()
	main.world.hero.hp = 0.0
	main.world.hero.impact_at = main.world.time
	main.world.phase = &"gameOver"
	main._simulate()
	var hero: Gunman = main.stage._shown[main.world.hero.id]
	_ok(not main.hud._panel.visible, "panneau retardé")
	await create_timer(1.6).timeout
	_ok(main.hud._panel.visible and hero.motion.prone > .99, "panneau après la chute : %.2f" % hero.motion.prone)
	_ok(hero.paint.get_shader_parameter(&"flash") == 0.0, "flash d'impact éteint à terre")


func _pose(motion: ProceduralMotion) -> Array:
	return motion.skeleton.get_children().map(func(b: Node2D) -> Transform2D: return b.transform) + [motion.recoil, motion.grips[0].barrel.global_transform, motion.feet[0].global_transform]


## Planche de la chute : une image toutes les 0,1 s, à 3 fois la taille du jeu.
func _tumble(file: String) -> void:
	var world := _world()
	var stage := _stage(world)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var sheet := Image.create(320 * 7, 400 * 2, false, Image.FORMAT_RGB8)
	for i in 100:
		world.time += World.STEP
		if i == 15:
			world.hero.hp = 0.0
			world.hero.impact_at = world.time
		stage.capture(world)
		stage.render(world, 1.0, world.time)
		var feet := Yard.project(world.hero.pos).to_vector()
		var zoom := 300.0 / Yard.height(feet.y, 1.8)
		stage.scale = Vector2(zoom, zoom)
		stage.position = Vector2(480, 640) - feet * zoom
		await process_frame
		await RenderingServer.frame_post_draw
		@warning_ignore("integer_division")  # Troncature voulue : rang dans la planche (i >= 15).
		if i >= 15 and (i - 15) % 6 == 0 and (i - 15) / 6 < 14:
			var image := root.get_texture().get_image()
			image.convert(Image.FORMAT_RGB8)
			@warning_ignore("integer_division")  # Troncature voulue : rang dans la planche (i >= 15).
			var n := (i - 15) / 6
			@warning_ignore("integer_division")  # Troncature voulue : rangée de la planche (n >= 0).
			sheet.blit_rect(image, Rect2i(320, 300, 320, 400), Vector2i(n % 7 * 320, n / 7 * 400))
	sheet.save_png(file)


## Ce que fait Vesper à chaque instant : direction, tir, coup reçu, chute.
const PLAN := [[0.0, 1.6, 0, 0, "Repos"], [1.6, 1.2, 0, -1, "Vers le fond"], [2.8, 1.2, 0, 1, "Vers l'avant"], [4.0, 1.4, -1, 0, "À gauche"],
	[5.4, 1.4, 1, 0, "À droite"], [6.8, 2.2, 0, 0, "Tir"], [9.0, 1.4, 1, 0, "Tir en marche"], [10.4, 1.2, 0, 0, "Touché"], [11.6, 2.0, 0, 0, "À terre"]]


func _film(folder: String, weapon: StringName) -> void:
	var world := _world()
	world.weapon = weapon
	var stage := _stage(world)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var title := Label.new()
	title.add_theme_font_size_override(&"font_size", 22)
	title.position = Vector2(256, 12)
	var above := CanvasLayer.new()
	above.add_child(title)
	root.add_child(above)
	var frame := 0
	var last := 13.6
	while frame < last * 60.0:
		var t := frame / 60.0
		var part: Array = PLAN.filter(func(p: Array) -> bool: return t >= p[0])[-1]
		if part[2] or part[3]:
			world.hero.pos.x += part[2] * 2.2
			world.hero.pos.y += part[3] * 1.5
		world.time += World.STEP
		if part[4].begins_with("Tir") and frame % 18 == 0:
			world.hero.fired_at = world.time
		if part[4] == "Touché" and frame % 40 == 6:
			world.hero.impact_at = world.time
		if part[4] == "À terre":
			world.hero.hp = 0.0
		stage.capture(world)
		title.text = "%s – %s" % [(Level.WEAPONS[weapon] as String).capitalize(), part[4]]
		stage.render(world, 1.0, world.time)
		var feet := Yard.project(world.hero.pos).to_vector()
		var zoom := 430.0 / Yard.height(feet.y, 1.8)
		stage.scale = Vector2(zoom, zoom)
		stage.position = Vector2(480, 640) - feet * zoom
		await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		image.get_region(Rect2i(240, 0, 480, 720)).save_jpg(folder.path_join("%s-%04d.jpg" % [weapon, frame]), .92)
		frame += 1
	print("VESPER film : %d images" % frame)
