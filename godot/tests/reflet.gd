extends SceneTree
## Reflet des voies et avis holographique : défilement, boucle, arrêt, et lisibilité
## des balles sur les rails. Demande un affichage.
##   godot --path godot --resolution 720x1260 -s tests/reflet.gd -- [dossier]

const LOOP := 13.0          # 7,8 m à 0,6 m/s
const SPOTS := [[-.7175, 12.0], [.7175, 13.5], [-.7175, 17.0], [.7175, 24.0], [-.7175, 33.0]]
var _failures := 0
var _main: Node
var _folder := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_folder = args[0] if args else ""
	_run.call_deferred()


func _ok(right: bool, message: String) -> void:
	print("ok    " if right else "ÉCHEC ", message)
	_failures += 0 if right else 1


func _shot(clock: float) -> Image:
	_main.stage.backdrop.animate(clock)
	_main.stage.effects.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


func _gap(a: Image, b: Image) -> int:
	return a.compute_image_metrics(b, false).max


func _light(c: Color) -> float:
	var l := c.srgb_to_linear()
	return .2126 * l.r + .7152 * l.g + .0722 * l.b


func _run() -> void:
	_main = load("res://main.tscn").instantiate()
	root.add_child(_main)
	_main.open_trials()
	await process_frame
	var seen := root.get_texture().get_image().get_size()
	if seen.y < seen.x * 1.7:
		print("ÉCHEC fenêtre trop basse : %s" % seen)
		quit(1)
		return
	for which: int in [0, 2]:
		_main.choose(which)
		for i in 10:
			await process_frame
		_main.set_process(false)
		_main.hud.visible = false
		_main.stage._actors.visible = false
		_main.stage.backdrop.still = false
		await _motion(_main._level.title)
		await _bullets(_main._level.title)
		_main.stage._actors.visible = true
		_main.set_process(true)
	print("REFLET %d échecs" % _failures)
	quit(1 if _failures else 0)


func _motion(title: String) -> void:
	var zero := await _shot(0.0)
	_ok(_gap(zero, await _shot(3.0)) > 20, title + " : le reflet défile")
	_ok(_gap(await _shot(1.0), await _shot(1.0 + LOOP * 4.0)) <= 2, title + " : même image après une boucle entière")
	var step := _gap(await _shot(LOOP * .5), await _shot(LOOP * .5 + 1.0 / 60.0))
	var seam := _gap(await _shot(LOOP - 1.0 / 120.0), await _shot(LOOP + 1.0 / 120.0))
	_ok(seam <= step + 4, "%s : pas de saut à la reprise (%d, contre %d entre deux images)" % [title, seam, step])
	_main.stage.backdrop.still = true
	var held := await _shot(5.0)
	_ok(_gap(held, await _shot(9.0)) == 0, title + " : image fixe en mouvements réduits")
	_main.stage.backdrop.still = false


## Cœur de la balle contre le pixel le plus clair du rail à cet endroit, et traînée
## colorée contre le rail nu, sur une boucle entière.
func _bullets(title: String) -> void:
	var unit := root.get_texture().get_image().get_width() / 400.0
	var low := {teal = [INF, INF], pink = [INF, INF]}
	for tick in 26:
		var clock := tick * LOOP / 26.0
		_main.stage.effects.streaks.clear()
		var bare := await _shot(clock)
		for ours: bool in [true, false]:
			_main.stage.effects.streaks.clear()
			var places: Array[Vector2] = []
			for spot: Array in SPOTS:
				var k: float = Kit.FOCAL / spot[1]
				var at := Vector2(205.0 + (spot[0] - Yard.DRIFT) * k, Yard.HORIZON + Kit.EYE * k)
				var deep := Yard.depth(at.y)
				places.append(at)
				_main.stage.effects.streaks.append([at, Vector2(0, -1 if ours else 1), (34.0 if ours else 17.0) * deep,
					(4.0 if ours else 5.0) * maxf(.45, deep), Effects.TEAL if ours else Effects.PINK, deep, 0.0])
			var full := await _shot(clock)
			if _folder and tick in [0, 9, 18]:
				full.save_png(_folder.path_join("%s-%s-%02d.png" % [_main._blueprint.plan.id, "nous" if ours else "eux", tick]))
			var found: Array = low.teal if ours else low.pink
			for at in places:
				var spot: Vector2 = (_main.stage.position + at) * unit
				var most := 0.0
				for y in range(-int(8 * unit), int(8 * unit), 2):
					for x in range(-int(8 * unit), int(8 * unit), 2):
						most = maxf(most, _light(bare.get_pixelv(Vector2i(spot) + Vector2i(x, y))))
				found[0] = minf(found[0], (_light(full.get_pixelv(Vector2i(spot))) + .05) / (most + .05))
				var tail := Vector2i(spot + Vector2(0, (1 if ours else -1) * 7.0 * Yard.depth(at.y) * unit))
				var a := full.get_pixelv(tail)
				var b := bare.get_pixelv(tail)
				found[1] = minf(found[1], Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length())
	for name: String in low:
		_ok(low[name][0] >= 3.0, "%s, balle %s : contraste minimal du cœur %.1f:1, écart minimal de couleur de la traînée %.2f" % [title, name, low[name][0], low[name][1]])
	_main.stage.effects.streaks.clear()
