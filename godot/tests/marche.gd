extends SceneTree
## Filme et mesure la marche du Baron. Les ennemis articulés ont chacun leur test.
##   godot --path godot --resolution 720x960 -s tests/marche.gd -- <dossier> [images]
## Sans affichage (--headless), donne seulement les mesures.


func _initialize() -> void:
	_run.call_deferred()


func _cast() -> Array:
	return [&"boss"]


func _world() -> World:
	var world := World.new()
	world.fitted = true
	world.cover.clear()
	world.to_spawn = 0
	world.hero.pos = Vec.new(9000, 600)
	for type: StringName in _cast():
		var foe := Body.Foe.new()
		world._enlist(foe, &"enemy", Vec.new(130, 0), 16.0, 40.0)
		foe.type = type
		foe.speed = 55.0
		foe.origin_x = foe.pos.x
		foe.fire_in = 99.0
		world.foes.append(foe)
	return world


func _run() -> void:
	await process_frame
	if not await _destroy_variants():
		quit(1)
		return
	_measure()
	if DisplayServer.get_name() != "headless":
		await _film()
	quit()


func _destroy_variants() -> bool:
	var before := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	for i in 8:
		var actors: Array[Node2D] = [
			Actor.new().setup(load("res://assets/syndicate.webp"), load("res://assets/syndicate_n.webp")),
			Walker.new().raise(&"boss"), Gunman.new(&"hero"), Gunman.new(&"bandit"), Cart.new(),
		]
		for actor: Node2D in actors:
			root.add_child(actor)
			actor.queue_free()
	for i in 2:
		await process_frame
	var after := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	if after > before:
		print("ÉCHEC destruction : %d nœuds orphelins supplémentaires" % (after - before))
		return false
	print("DESTRUCTION Actor, Walker, Gunman, Cart x8 : aucun nœud orphelin supplémentaire")
	return true


func _measure() -> void:
	var world := _world()
	var stage := Stage.new()
	root.add_child(stage)
	stage.reset(world)
	var tally := {}
	for foe in world.foes:
		tally[foe.id] = {type = foe.type, steps = 0, slip = 0.0, slow = INF, fast = 0.0, metres = 0.0}
	for step in 700:
		for foe in world.foes:
			var walker: Walker = stage._shown[foe.id]
			var was := foe.pos.copy()
			var feet := walker.feet_to.duplicate()
			var held := walker.planted.duplicate()
			foe.pos.y += foe.speed * World.STEP
			if foe.pos.y > 690.0:
				continue
			walker.advance(foe.pos)
			var t: Dictionary = tally[foe.id]
			var way := Yard.stroll(was, foe.pos)
			t.metres += way
			t.slow = minf(t.slow, way / World.STEP)
			t.fast = maxf(t.fast, way / World.STEP)
			t.steps += int(walker.landed >= 0)
			for leg in 2:
				if walker.planted[leg] and held[leg]:
					t.slip = maxf(t.slip, (feet[leg] as Vector3).distance_to(walker.feet_to[leg]) * 100.0)
	for id: int in tally:
		var t: Dictionary = tally[id]
		print("MARCHE %s : %d pas sur %.1f m, glissement maximal %.2f cm, vitesse %.2f à %.2f m/s" % [t.type, t.steps, t.metres, t.slip, t.slow, t.fast])
	stage.queue_free()


func _film() -> void:
	var args := OS.get_cmdline_user_args()
	var frames := int(args[1]) if args.size() > 1 else 360
	var world := _world()
	for foe in world.foes:
		foe.pos.y = 180.0
	var stage := Stage.new()
	root.add_child(stage)
	stage.backdrop.fit(-200.0, 772.0)
	stage.reset(world)
	for i in frames:
		for foe in world.foes:
			if foe.pos.y < 660.0:
				foe.pos.y += foe.speed * World.STEP
		world.time += World.STEP
		stage.capture(world)
		stage.render(world, 1.0, world.time)
		# La caméra suit le robot et le garde à la même taille.
		var feet := Yard.project(Vec.new(130.0 if world.foes.size() < 3 else 200.0, world.foes[0].pos.y)).to_vector()
		stage.scale = Vector2.ONE * (215.0 if world.foes.size() < 3 else 165.0) / Yard.height(feet.y, 2.2)
		stage.position = Vector2(110 if world.foes.size() < 3 else 200, 420) - feet * stage.scale
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(args[0].path_join("m-%03d.png" % i))
