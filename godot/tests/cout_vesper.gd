extends SceneTree
## Coût des deux dessins de Vesper : temps par image, appels de dessin, mémoire.
##   godot --path . --resolution 480x1000 --disable-vsync -s tests/cout_vesper.gd

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	main.open_trials()
	main._play()
	main.set_process(false)
	# La même scène, en alternance : seule la figure change.
	var world: World = main.world
	var spent := [[], []]
	var whole := [[], []]
	var draws := [0, 0]
	for i in 4800:
		var side := i / 60 % 2
		Gunman.jointed = side == 1
		world.hero.hp = world.hero.max_hp
		world.time += World.STEP
		world.hero.pos = Vec.new(200.0 + 120.0 * sin(i / 40.0), 580.0 + 50.0 * sin(i / 23.0))
		if i % 18 == 0:
			world.hero.fired_at = world.time
		main.stage.capture(world)
		var began := Time.get_ticks_usec()
		main.stage.render(world, 1.0, i / 60.0)
		var ready := Time.get_ticks_usec()
		await process_frame
		if i % 60 > 5:
			spent[side].append(ready - began)
			whole[side].append(Time.get_ticks_usec() - began)
			draws[side] = Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	for side in 2:
		spent[side].sort()
		whole[side].sort()
		print("COUT %s : image médiane %.2f ms, 99 %% %.2f ms, préparation %.3f ms, %d dessins" % [["actuel", "articulé"][side],
			whole[side][whole[side].size() / 2] / 1000.0, whole[side][whole[side].size() * 99 / 100] / 1000.0, spent[side][spent[side].size() / 2] / 1000.0, draws[side]])
	print("COUT textures %.1f Mo, mémoire %.1f Mo" % [Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, OS.get_static_memory_usage() / 1048576.0])
	quit()
