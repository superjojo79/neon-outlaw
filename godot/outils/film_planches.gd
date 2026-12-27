extends SceneTree
## Comparaison des ennemis montés : face, profil, dos, puis tir et chute, de nuit et de jour.
##   godot --path . --resolution 1280x720 -s outils/film_planches.gd -- <dossier>

const KINDS := [&"bandit", &"masked", &"sniper", &"enforcer", &"robot"]
const PARTS := [[0.0, Vector2(0, .5), "De face"], [2.0, Vector2(.8, 0), "De profil"], [4.0, Vector2(0, -.5), "De dos"],
	[6.0, Vector2(-.8, 0), "De profil, vers la gauche"], [8.0, Vector2.ZERO, "Tir"], [10.5, Vector2.ZERO, "À terre"]]
const STILLS := [111, 231, 351, 591]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var title := Label.new()
	title.add_theme_font_size_override(&"font_size", 26)
	title.add_theme_constant_override(&"outline_size", 6)
	title.add_theme_color_override(&"font_outline_color", Color.BLACK)
	title.position = Vector2(20, 12)
	var above := CanvasLayer.new()
	above.add_child(title)
	root.add_child(above)
	for hour: Array in [["nuit", "gare-triage"], ["jour", "gare-depot"]]:
		var scene := Blueprint.open("res://niveaux/%s.json" % hour[1])
		var level: Dictionary = scene.level
		var world := World.new(level.merged({cover = []}, true), 3)
		world.fitted = true
		world.to_spawn = 1
		world._spawn_timer = -INF
		world.foes.clear()
		world.hero.pos = Vec.new(20, 690)
		for i in KINDS.size():
			var foe := Body.Foe.new()
			world._enlist(foe, &"enemy", Vec.new(30.0 + i * 82.0, 440), 16.0, 40.0)
			foe.type = KINDS[i]
			foe.origin_x = foe.pos.x
			foe.fire_in = 99.0
			foe.age = 1.0
			foe.impact_side = 1.0
			world.foes.append(foe)
		var stage := Stage.new()
		root.add_child(stage)
		stage.dress(scene, 2.7)
		stage.backdrop.fit(-300.0, 900.0)
		stage.reset(world)
		var line := Yard.line(440.0)
		var zoom := 2.6
		stage.scale = Vector2(zoom, zoom)
		stage.position = Vector2(560, 470) - Vector2(205, line) * zoom
		var all: Array = world.foes.duplicate()
		for frame in 744:
			var t := frame / 60.0
			var part: Array = PARTS.filter(func(p: Array) -> bool: return t >= p[0])[-1]
			world.time += World.STEP
			world.events = []
			for foe: Body.Foe in world.foes:
				foe.pos = Vec.new(foe.pos.x + part[1].x, foe.pos.y + part[1].y)
				foe.telegraph = .3 if part[2] == "Tir" and frame % 50 > 10 else 0.0
				foe.halted = part[2] == "Tir"
				if part[2] == "Tir":
					var chest := Yard.chest(Yard.project(world.hero.pos).to_vector())
					foe.aim_point = Vec.new(chest.x, chest.y)
					if frame % 50 == 10:
						foe.goal = chest
						foe.fired_at = world.time
			if part[2] == "À terre" and world.foes:
				for foe: Body.Foe in all:
					foe.hp = 0.0
					foe.hurt_at = world.time
					world.events.append({type = &"kill", foe = foe})
				world.foes.clear()
			stage.capture(world)
			stage.consume(world)
			title.text = "%s, %s" % [part[2], hour[0]]
			stage.render(world, 1.0, world.time)
			await process_frame
			if frame % 2 and frame not in STILLS:
				continue
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			image.convert(Image.FORMAT_RGB8)
			if frame % 2 == 0:
				image.save_jpg(folder.path_join("%s-%04d.jpg" % [hour[0], frame]), .9)
			if frame in STILLS:
				image.save_png(folder.path_join("still-%s-%d.png" % [hour[0], STILLS.find(frame)]))
		stage.queue_free()
		await process_frame
	quit()
