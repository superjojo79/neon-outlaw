extends SceneTree
## Enregistre le décor assemblé, couverts compris, pour le superposer à la sortie
## de generateur/assembler.py. Demande un affichage.
##   godot --path godot -s tests/assemblage.gd -- <niveau.json> <image.png> [dossier des kits]

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var it := Blueprint.open(args[0], args[2] if args.size() > 2 else "res://kits")
	if not it.errors.is_empty():
		print("ASSEMBLAGE erreurs :\n", "\n".join(it.errors))
		quit(1)
		return
	var began := Time.get_ticks_usec()
	var kit := Kit.new(it)
	# Centre de l'aperçu Python : 203, sans décalage, échantillonné au coin du pixel.
	kit.axis = Vector2(203.0, 0.0)
	var view := kit.scenery()
	var moving := kit.moving()
	var half := Vector2(.5, .5)
	view.get_child(0).position += half
	root.add_child(view)
	# Le fond, puis les éléments animés à l'arrêt, puis les couverts.
	var whole := kit._open(Rect2(0.0, Kit.TOP, 400.0, Kit.BOTTOM - Kit.TOP), false)
	var plate := Sprite2D.new()
	plate.texture = view.get_texture()
	plate.centered = false
	plate.scale = Vector2.ONE / kit.grain
	plate.position = Vector2(0.0, Kit.TOP) - half / kit.grain
	kit._canvas.add_child(plate)
	kit._canvas.position += half
	for over: SubViewport in moving.views:
		over.get_child(0).position += half
		root.add_child(over)
	for quad: Polygon2D in moving.rails + moving.pulses:
		var frame: Vector4 = quad.material.get_shader_parameter(&"frame")
		quad.material.set_shader_parameter(&"frame", frame - Vector4(half.x, half.y, 0, 0) / kit.grain)
		kit._canvas.add_child(quad)
	for p in it.pieces:
		if p.cover:
			kit._shade(p)
	var covers := it.pieces.filter(func(p: Dictionary) -> bool: return p.cover)
	covers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.z0 > b.z0)
	for p: Dictionary in covers:
		kit._raise(p)
	root.add_child(whole)
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	whole.get_texture().get_image().save_png(args[1])
	print("ASSEMBLAGE %s : %d x %d, %.0f ms avec l'enregistrement" % [it.level.title, view.size.x, view.size.y, (Time.get_ticks_usec() - began) / 1000.0])
	quit()
