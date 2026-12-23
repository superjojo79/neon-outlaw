extends SceneTree
## Tous les personnages debout sur la même ligne, à leur taille réelle.
##   godot --path godot --resolution 1600x900 -s tests/tailles.gd -- <image.png>

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var board := Node2D.new()
	root.add_child(board)
	var back := ColorRect.new()
	back.color = Color("33414f")
	back.size = Vector2(1600, 900)
	board.add_child(back)
	var metre := 118.0
	var spots := [&"hero", &"bandit", &"sniper", &"enforcer", &"robot", &"marshal", &"charger", &"rider", &"boss", &"drone", &"explosive"]
	for row in 2:
		var ground := 390.0 + row * 440.0
		for m in 4:
			var bar := ColorRect.new()
			bar.color = Color(1, 1, 1, .5 if m == 0 else .13)
			bar.position = Vector2(0, ground - m * metre)
			bar.size = Vector2(1600, 2)
			board.add_child(bar)
			var note := Label.new()
			note.text = "%d m" % m
			note.position = Vector2(6, ground - m * metre - 24)
			board.add_child(note)
	for i in spots.size():
		var type: StringName = spots[i]
		@warning_ignore("integer_division")
		var row := i / 6
		var at := Vector2(170 + (i % 6) * 255, 390.0 + row * 440.0)
		var hero := type == &"hero"
		var sheet: Texture2D = Stage.OUTLAW if hero else Stage.FOES
		var cell := sheet.get_width() / 4.0
		var pose: Array = [0, .944] if hero else Stage.POSES[type]
		var size: float = Yard.TALL[type] / Yard.DRAWN[type] * metre
		var body := Sprite2D.new()
		body.texture = sheet
		body.region_enabled = true
		@warning_ignore("integer_division")
		body.region_rect = Rect2(Vector2(pose[0] % 4, pose[0] / 4) * cell, Vector2(cell, cell))
		body.scale = Vector2.ONE * size / cell
		body.position = at - Vector2(0, (pose[1] - .5) * size + Yard.lift(type) * metre)
		board.add_child(body)
		var name := Label.new()
		name.text = "%s  %s m%s" % ["Vesper" if hero else Level.NAMES[type], str(Yard.TALL[type]).replace(".", ","), "" if Yard.lift(type) == 0.0 else ", vole à %s m" % str(Yard.lift(type)).replace(".", ",")]
		name.position = at + Vector2(-100, 8)
		board.add_child(name)
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	quit()
