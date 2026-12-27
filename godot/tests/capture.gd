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
	_run.call_deferred(Array(args).filter(func(a: String) -> bool: return a.begins_with("campagne")), "sans-lumiere" in args)
	(func() -> void: Gunman.chosen = "nouveau" in args).call_deferred()


## Options : triage, depot, campagne=<niveau>, sans-lumiere.
func _run(story: Array, dark: bool) -> void:
	await process_frame
	if story:
		# La sauvegarde du poste n'est pas touchée.
		Campaign.path = "user://essai-capture.json"
		_main.campaign.level = int(story[0].get_slice("=", 1)) - 1
		_main.campaign.phase = &"story"
		_main._tell()
		for i in 10:
			await process_frame
		_main._enter()
	else:
		_main.open_trials()
	for level: String in ["triage", "depot", "couvre-feu"]:
		if level in OS.get_cmdline_user_args():
			_main.choose({"triage": 1, "depot": 2, "couvre-feu": 3}[level])
	if dark:
		_main._toggle(&"light")
	# Laisse finir Stage.warm(), qui dessine presque invisible ce qui servira en combat.
	for i in 10:
		await process_frame
	if not story:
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
