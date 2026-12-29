extends SceneTree
## Tous les personnages de face, sur la même ligne de sol, à leur taille réelle.
##   godot --path godot -s tests/tailles.gd -- <image.png>

const SIZE := Vector2i(3260, 640)
const METRE := 150.0
const GROUND := 490.0
const ORDER := [&"hero", &"bandit", &"sniper", &"marshal", &"enforcer", &"robot", &"boss", &"rider", &"charger", &"drone", &"explosive"]

var _board := SubViewport.new()


func _initialize() -> void:
	_run.call_deferred()


func _bar(at: Vector2, size: Vector2, color: Color) -> void:
	var bar := ColorRect.new()
	bar.color = color
	bar.position = at
	bar.size = size
	_board.add_child(bar)


func _note(text: String, middle: Vector2, points: int, color := Color.WHITE) -> void:
	var note := Label.new()
	note.text = text
	note.add_theme_font_size_override(&"font_size", points)
	note.add_theme_color_override(&"font_color", color)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.size = Vector2(300, 40)
	note.position = middle - Vector2(150, 0)
	_board.add_child(note)


func _run() -> void:
	_board.size = SIZE
	_board.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_board)
	_bar(Vector2.ZERO, SIZE, Color("33414f"))
	for half in 7:
		var y := GROUND - half * .5 * METRE
		var full := half % 2 == 0
		_bar(Vector2(100, y), Vector2(SIZE.x - 100, 3 if half == 0 else 2), Color(1, 1, 1, .7 if half == 0 else .22 if full else .09))
		_bar(Vector2(78 if full else 88, y), Vector2(22 if full else 12, 3), Color.WHITE)
		if full:
			@warning_ignore("integer_division")
			_note("%d m" % (half / 2), Vector2(42, y - 20), 28)
	_bar(Vector2(97, GROUND - 3.0 * METRE), Vector2(3, 3.0 * METRE), Color.WHITE)
	var x := 110.0
	for type: StringName in ORDER:
		var hero := type == &"hero"
		var sheet: Texture2D = ImageTexture.create_from_image(Image.load_from_file("res://art/sources/outlaw.webp")) if hero else (Stage.FOES as Texture2D)
		var cell := sheet.get_width() / 4.0
		var pose: Array = [0, .944] if hero else Stage.POSES[type]
		var size: float = Yard.TALL[type] / Yard.DRAWN[type] * METRE
		var room := maxf(size * .84, 200.0)
		x += room / 2.0
		var body := Sprite2D.new()
		body.texture = sheet
		body.region_enabled = true
		@warning_ignore("integer_division")
		body.region_rect = Rect2(Vector2(pose[0] % 4, pose[0] / 4) * cell, Vector2(cell, cell))
		body.scale = Vector2.ONE * size / cell
		body.position = Vector2(x, GROUND - (pose[1] - .5) * size - Yard.lift(type) * METRE)
		_board.add_child(body)
		_note("Vesper" if hero else Level.NAMES[type].left(1).to_upper() + Level.NAMES[type].substr(1) if type != &"boss" else "Baron Neon", Vector2(x, GROUND + 14), 28)
		_note(("%.2f m" % Yard.TALL[type]).replace(".", ","), Vector2(x, GROUND + 50), 28, Color("ffd9a0"))
		if Yard.lift(type) > 0.0:
			_note(("vole à %.1f m" % Yard.lift(type)).replace(".", ","), Vector2(x, GROUND + 88), 24, Color("9fe8ff"))
		x += room / 2.0 + 22.0
	print("TAILLES largeur utilisée ", x)
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	_board.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0])
	quit()
