extends SceneTree
## Photographie chaque silhouette seule à trois profondeurs, pour art/metres.py.
##   godot --path godot --resolution 1080x1890 -s tests/echelle.gd -- <dossier>

const LINES := [380.0, 480.0, 640.0]


func _initialize() -> void:
	_run.call_deferred()


func _shoot(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].path_join(name + ".png"))


func _run() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main.set_process(false)
	main._show(&"")
	main.hud.visible = false
	var stage: Stage = main.stage
	stage.set_lit(false)
	for line: float in LINES:
		for type: StringName in [&"", &"hero", &"bandit", &"robot", &"cover"]:
			var world := World.new()
			var column := [&"hero", &"bandit", &"robot", &"cover"].find(type)
			var at := Yard.inverse(Vec.new(200.0 + (column - 1.5) * minf(96.0, Yard.height(line, 2.3)), line))
			world.cover.clear()
			world.hero.pos = at if type == &"hero" else Vec.new(9000, 600)
			if type == &"cover":
				var crate := Body.new()
				world._enlist(crate, &"cover", at, 23.0, 46.0)
				world.cover.append(crate)
			elif type == &"bandit" or type == &"robot":
				var foe := Body.Foe.new()
				world._enlist(foe, &"enemy", at, 16.0, 40.0)
				foe.type = type
				foe.fire_in = 9.0
				world.foes.append(foe)
			stage.reset(world)
			stage.render(world, 1.0, 0.0)
			for id: int in stage._shown:
				var actor: Actor = stage._shown[id]
				if actor.shadow:
					actor.shadow.visible = false
				if actor is Gunman:
					for shadow: Sprite2D in actor.find_children("Ombre", "Sprite2D", true, false):
						shadow.hide()
				actor.paint.set_shader_parameter(&"rim", Color(0, 0, 0, 0))
			await _shoot("%d-%s" % [line, type if type else &"vide"])
	quit()
