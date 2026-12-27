extends SceneTree
## Images du duel contre Vane à la taille du téléphone : en selle, le fouet annoncé, à découvert.
##   godot --path . --resolution 432x936 -s outils/planche_vane.gd -- <dossier>


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var scene := Blueprint.open("res://niveaux/arc2-providence.json")
	var world := World.new(scene.level, 3)
	world.fitted = true
	world.to_spawn = 1
	world._spawn_timer = -INF
	world.foes.clear()
	world.hero.hp = 1e6
	var stage := Stage.new()
	root.add_child(stage)
	var zoom := root.size.y / 700.0
	stage.dress(scene, zoom)
	stage.backdrop.fit(-300.0, 900.0)
	stage.scale = Vector2(zoom, zoom)
	stage.position = Vector2((root.size.x - 400.0 * zoom) / 2.0, 0)
	Skirmish.announce(world, &"cavalier")
	stage.reset(world)
	var shots := {}
	for frame in 60 * 20:
		world.step()
		world.hero.hp = 1e6
		var foe: Body.Foe = world.foes[0] if world.foes else null
		stage.capture(world)
		stage.consume(world)
		stage.render(world, 1.0, frame / 60.0)
		if not foe:
			continue
		var mind: Vane.Mind = foe.mind
		var key := ""
		if foe.type == &"cavalier" and mind.state == &"sweep" and mind.left_shots == 2:
			key = "selle"
		elif foe.type == &"vane" and mind.state == &"whip" and foe.telegraph < .35:
			key = "fouet"
		elif foe.type == &"vane" and mind.state == &"aim" and foe.telegraph < .2:
			key = "pied"
		if key and not shots.has(key):
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(folder.path_join("vane-%s.png" % key))
			shots[key] = true
		if shots.has("selle") and foe.type == &"cavalier":
			world._damage_foe(foe, foe.max_hp)
		if shots.size() == 3:
			break
		await process_frame
	print("PLANCHE ", shots.keys())
	quit()
