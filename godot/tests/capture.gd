extends SceneTree
## Joue une partie scriptée et enregistre des images. Demande un affichage.
##   godot --path godot --resolution 540x1200 -s tests/capture.gd -- <dossier> [pas,pas,...] [option]

var _main: Node
var _shots: Array = []
var _folder := ""
var _count := 0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_folder = args[0]
	_shots = Array(args[1].split(",")).map(func(s: String) -> int: return int(s))
	_main = load("res://main.tscn").instantiate()
	root.add_child(_main)
	_run.call_deferred("blender" in args, "sans-lumiere" in args)


func _run(blender: bool, dark: bool) -> void:
	await process_frame
	_main.open_trials()
	for level: String in ["triage", "depot"]:
		if level in OS.get_cmdline_user_args():
			_main.choose(1 if level == "triage" else 2)
	if blender:
		_main._toggle(&"backdrop")
	if dark:
		_main._toggle(&"light")
	_main._play()
	_main.set_process(false)
	var world: World = _main.world
	while _count <= _shots[-1]:
		world.follow_target(Vec.new(200.0 + 120.0 * sin(_count / 70.0), 600.0))
		_main._simulate()
		_main.stage.render(world, 1.0, _count / 60.0)
		if _count in _shots:
			_main.hud.update(world, 1.0 / 60.0, "capture")
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(_folder.path_join("pas-%04d.png" % _count))
		_count += 1
	quit()
