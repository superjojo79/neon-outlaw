extends SceneTree
## Tireur d’élite articulé. Sans affichage : canon, pieds, pause et chute. Avec « film » : images à 60 par seconde.
##   godot --headless --path . -s tests/sniper.gd
##   godot --path . --resolution 960x720 -s tests/sniper.gd -- film <dossier> [une image sur n] [gauche]

var type := &"sniper"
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
	if args and args[0] == "film":
		await _film(args[1], int(args[2]) if args.size() > 2 else 1)
	else:
		await _check()
	quit(1 if _failures else 0)


func _world() -> World:
	var world := World.new(Level.STATION.merged({cover = []}, true), 3)
	world.fitted = true
	world.to_spawn = 0
	world.foes.clear()
	world.hero.pos = Vec.new(200, 690)
	return world


func _sniper(world: World, at: Vec) -> Body.Foe:
	var foe := Body.Foe.new()
	world._enlist(foe, &"enemy", at, 16.0, 40.0)
	foe.type = type
	foe.origin_x = at.x
	foe.fire_in = 99.0
	foe.impact_side = -1.0 if OS.get_cmdline_user_args().has("gauche") else 1.0
	world.foes.append(foe)
	return foe


func _stage(world: World) -> Stage:
	var stage := Stage.new()
	root.add_child(stage)
	stage.dress(Campaign.scene(1), 2.7)
	stage.backdrop.fit(-200.0, 772.0)
	stage.reset(world)
	return stage


func _check() -> void:
	var world := _world()
	var foe := _sniper(world, Vec.new(200, 200))
	var stage := _stage(world)
	await process_frame
	var actor: Gunman = stage._shown[foe.id]
	var motion := actor.motion
	var slip := 0.0
	var gap := 0.0
	var aside := 0.0
	var drawn := 0.0
	var sides := 0
	var turn := 0.0
	var seen := {}
	var reach := 0.0
	var lifted := 0
	var shots := 0
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	var way := Vector2.ZERO
	for step in 6000:
		if step % 45 == 0:
			way = Vector2(dice.randf_range(-1, 1), dice.randf_range(-.4, 1)).normalized() * [0.0, .8, 1.7, 3.0][dice.randi() % 4]
		var was := foe.pos.y
		foe.pos = Vec.new(clampf(foe.pos.x + way.x, 30, 370), 60.0 if foe.pos.y > 660.0 else maxf(60.0, foe.pos.y + way.y))
		motion = actor.motion      # il change en se tournant
		if was > 660.0:
			motion._placed = false      # un autre tireur arrive
		foe.crouch = clampf(sin(step / 200.0), 0.0, 1.0)
		foe.telegraph = .3 if step % 90 > 60 else 0.0
		world.time += World.STEP
		if step % 90 == 89:
			foe.fired_at = world.time
			foe.goal = Yard.chest(Yard.project(world.hero.pos).to_vector())
			shots += 1
			var feet := Yard.project(foe.pos).to_vector()
			var muzzle := Yard.aimed_muzzle(feet, type, foe.goal)
			world.foe_shots.clear()
			world._shoot_drawn(world.foe_shots, &"enemyBullet", foe, Vec.new(muzzle.x, muzzle.y), Vec.new(foe.goal.x, foe.goal.y),
				feet.y, Vec.new(muzzle.x, muzzle.y), Vec.new(foe.goal.x, foe.goal.y), 400.0, 4.0, 4.0, 4.0)
		var fresh := not motion._placed
		var before := motion.feet_to.duplicate()
		var held := motion.planted.duplicate()
		stage.capture(world)
		for leg in 2:
			if held[leg] and motion.planted[leg] and not fresh:
				slip = maxf(slip, (before[leg] as Vector3).distance_to(motion.feet_to[leg]))
			lifted += int(held[leg] and not motion.planted[leg])
			reach = maxf(reach, Vector2(motion.feet_to[leg].x, motion.feet_to[leg].y).distance_to(motion.spot))
		var jump := actor.yaw
		stage.render(world, 1.0, world.time)
		seen[actor._view] = seen.get(actor._view, 0) + 1
		turn = maxf(turn, absf(angle_difference(jump, actor.yaw)))
		motion = actor.motion
		if foe.fired_at == world.time:
			var grip: Grip = motion.grips.filter(func(g: Grip) -> bool: return g.aimed)[0]
			_ok(grip.pieces[-1].visible or motion.turned and motion.turned.on, "arme levée au tir")
			var tip := stage._actors.get_global_transform().affine_inverse() * grip.barrel.global_position
			var off := tip.distance_to(Yard.aimed_muzzle(Yard.project(foe.pos).to_vector(), type, foe.goal))
			if actor._view == &"side":
				aside = maxf(aside, off / Yard.height(Yard.project(foe.pos).y, 1.0))
				# La balle dessinée, elle, part du canon montré.
				var shot := world.foe_shots[-1]
				var origin := shot.flight.origin.to_vector()
				var lift: Vector3 = stage._lift(world, shot, origin)
				drawn = maxf(drawn, tip.distance_to(origin + Vector2(lift.x, lift.y)))
				sides += 1
			else:
				gap = maxf(gap, off)
	_ok(gap < .05, "départ des balles au canon dessiné : %.3f px" % gap)
	_ok(sides == 0 or drawn < .5, "de profil, la balle dessinée part du canon : %.2f px sur %d tirs" % [drawn, sides])
	_ok(turn < .25, "il se tourne sans saut : %.2f rad par image" % turn)
	_ok(not Gunman.VIEWS.has(type) or seen.size() == 3 and seen.values().min() > 200, "face, dos et profil vus : %s" % seen)
	_ok(slip == 0.0, "pied posé immobile : %.4f m" % slip)
	_ok(reach < 2.2, "pied à portée : %.2f m" % reach)
	_ok(lifted > 60, "il fait des pas : %d" % lifted)
	# De côté, il marche de profil, tourné où il va ; vers le fond, il montre son dos. Jamais de pas chassés.
	for side: float in ([1.0, -1.0] if Gunman.VIEWS.has(type) else []):
		for i in 60:
			foe.pos = Vec.new(foe.pos.x + side * .8, 330)
			world.time += World.STEP
			stage.capture(world)
			stage.render(world, 1.0, world.time)
		_ok(actor._view == &"side" and actor.motion.way == side and actor.motion.narrow == 1.0, "profil vers %.0f" % side)
	for i in 60:
		foe.pos = Vec.new(foe.pos.x, foe.pos.y - .8)
		world.time += World.STEP
		stage.capture(world)
		stage.render(world, 1.0, world.time)
	_ok(not Gunman.VIEWS.has(type) or actor._view == &"back", "de dos quand il s'éloigne")
	motion = actor.motion
	# Pause : le temps de la simulation ne bouge plus, l'image non plus.
	var still := motion.feet[0].global_transform
	var arm := motion.grips[1].barrel.global_transform
	for i in 30:
		stage.render(world, 1.0, world.time + i / 60.0)
	_ok(still.origin.distance_to(motion.feet[0].global_position) < .001 and arm.origin.distance_to(motion.grips[1].barrel.global_position) < .001, "figé pendant la pause")
	# Il tombe du côté du coup, reste à sa place, puis disparaît.
	for side: float in [-1.0, 1.0]:
		var world_ := _world()
		var victim := _sniper(world_, Vec.new(200, 400))
		var other := _sniper(world_, Vec.new(300, 400))
		victim.impact_side = side
		stage.reset(world_)
		stage.render(world_, 1.0, 0.0)
		var figure: Gunman = stage._shown[victim.id]
		var at := figure.position
		_ok(figure.paint != (stage._shown[other.id] as Gunman).paint, "chacun son éclat")
		world_.foes.erase(victim)
		world_.events = [{type = &"kill", foe = victim}]
		stage.capture(world_)
		stage.consume(world_)
		world_.events = []
		for i in 60:
			world_.time += World.STEP
			stage.capture(world_)
			stage.render(world_, 1.0, world_.time)
		_ok(figure.motion.topple > .99 and figure.position.distance_to(at) < .01, "à terre : %.2f" % figure.motion.topple)
		# La pose dessinée, s'il en a une, prend la suite : tête et pieds au même endroit, à une main près.
		var laid: Actor = figure.get_meta(&"laid") if figure.has_meta(&"laid") else null
		_ok((laid != null) == Stage.FALL_ROWS.has(type), "pose dessinée ou corps articulé")
		if laid:
			_ok(figure.modulate.a == 0.0 and laid.modulate.a == 1.0, "pose dessinée à terre")
			var unit := Yard.width(at.y, type)
			var middle := (figure.motion.head.global_position.x + figure.motion.feet[0].global_position.x) / 2.0 - figure.global_position.x
			_ok(absf(laid.body.global_position.x - figure.global_position.x - middle) < .12 * unit * figure.get_global_transform().x.length() / figure.scale.x, "raccord : %.2f" % ((laid.body.global_position.x - figure.global_position.x - middle) / unit))
		_ok((figure.motion.head.global_position.x - figure.global_position.x) * side > 10.0, "tombe du bon côté")
		for i in 100:
			world_.time += World.STEP
			stage.capture(world_)
			stage.render(world_, 1.0, world_.time)
		await process_frame
		_ok(not is_instance_valid(figure) and not is_instance_valid(laid) and stage._leaving.is_empty(), "disparaît après la chute")
	stage.queue_free()
	_still()
	print(type.to_upper() + " de profil : bras à %.2f m de la simulation, balle au canon ; " % aside + "%d tirs, écart au canon %.4f px, glissement %.4f m, %d pas, %d vérifications, %d échecs" % [shots, gap, slip, lifted, _checks, _failures])


## Ce que fait le bandit : début, déplacement par pas, légende.
const PLAN := [[0.0, 0.0, 0.0, "Repos"], [1.2, 0.0, 1.7, "Marche"], [4.2, 1.2, .6, "De côté"], [5.8, 0.0, 1.0, "Tir en marche"], [7.6, 0.0, 0.0, "Tir"], [9.0, 0.0, 0.0, "Touché"], [10.2, 0.0, 0.0, "À terre"]]


func _film(folder: String, every: int) -> void:
	var world := _world()
	var foe := _sniper(world, Vec.new(170, 130))
	var stage := _stage(world)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var title := Label.new()
	title.add_theme_font_size_override(&"font_size", 22)
	title.position = Vector2(256, 12)
	var above := CanvasLayer.new()
	above.add_child(title)
	root.add_child(above)
	for frame in 756:
		var t := frame / 60.0
		var part: Array = PLAN.filter(func(p: Array) -> bool: return t >= p[0])[-1]
		foe.pos.x += part[1]
		foe.pos.y += part[2]
		world.time += World.STEP
		world.events = []
		if (part[3] as String).begins_with("Tir"):
			foe.telegraph = .3 if frame % 50 > 12 else 0.0
			if frame % 50 == 12:
				@warning_ignore("integer_division")
				world.hero.pos.x = [20.0, 380.0, 200.0, 90.0, 300.0][frame / 50 % 5]
				var chest := Yard.chest(Yard.project(world.hero.pos).to_vector())
				foe.aim_point = Vec.new(chest.x, chest.y)
			if frame % 50 == 49 and foe.aim_point:
				foe.goal = foe.aim_point.to_vector()
				foe.fired_at = world.time
		else:
			foe.telegraph = 0.0
		if part[3] == "Touché" and frame % 36 == 6:
			foe.impact_at = world.time
			foe.hurt_at = world.time
		if part[3] == "À terre" and world.foes:
			foe.hp = 0.0
			foe.hurt_at = world.time
			world.foes.clear()
			world.events = [{type = &"kill", foe = foe}]
		stage.capture(world)
		stage.consume(world)
		if frame % every:
			stage.render(world, 1.0, world.time)
			continue
		title.text = part[3]
		stage.render(world, 1.0, world.time)
		var feet := Yard.project(foe.pos).to_vector()
		var zoom := 340.0 / Yard.height(feet.y, 1.8)
		stage.scale = Vector2(zoom, zoom)
		stage.position = Vector2(430 if foe.impact_side > 0.0 or part[3] != "À terre" else 580, 620) - feet * zoom
		await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		image.get_region(Rect2i(240, 0, 480, 720)).save_jpg(folder.path_join("%04d.jpg" % frame), .92)


## Une animation arrêtée laisse l'os tel quel : viser plusieurs fois ne doit pas faire dériver l'arme.
func _still() -> void:
	var gunman := Gunman.new(type)
	root.add_child(gunman)
	var grip: Grip = gunman.motion.grips.filter(func(g: Grip) -> bool: return g.aimed)[0]
	var chest := Transform2D.IDENTITY
	var seen: Array[float] = []
	for i in 6:
		grip.hold(chest, Vector2(-200, 300), PI + .8, 0.0, .5)
		seen.append(grip.upper.rotation)
	_ok(absf(angle_difference(seen[0], seen[5])) < 1e-4, "l'arme ne dérive pas quand l'animation est arrêtée")
	gunman.free()
