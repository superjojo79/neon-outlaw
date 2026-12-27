extends SceneTree
## Film des entrées et sorties de niveau : carte, récit, combat, victoire, puis défaite.
##   outils/film.sh film_transitions
const FPS := 30


func _initialize() -> void:
	Settings.path = "user://essai-film.json"
	Campaign.path = "user://essai-film-campagne.json"
	_go.call_deferred()


func _go() -> void:
	var m: Node = load("res://main.tscn").instantiate()
	root.content_scale_size = Vector2i(400, 866)
	root.add_child(m)
	for i in 4:
		await process_frame
	m.set(&"staged", true)
	m._choose_page(&"new")
	if m.screens.page == &"confirm":
		m._choose_page(&"replace")
	m._choose_page(&"map")
	await _pass(1.0)
	m._pick("P")
	await _pass(1.2)
	for won: bool in [true, false]:
		m._choose_page(&"start")
		await _pass(3.2)
		var w: World = m.world
		if won:
			w.to_spawn = 0
			w.arrivals.clear()
			for f: Body.Foe in w.foes.duplicate():
				w._damage_foe(f, 1e9)
		else:
			w.hero.hp = 0.0
		await _pass(4.0)
		print("pv fin ", won, " ", m.screens.page)
		if won:
			m._choose_page(&"next")
			await _pass(1.2)
			m._pick("1.1")
			if m.prologue:
				m.prologue.skip()
			await _pass(1.2)
	quit()


func _pass(seconds: float) -> void:
	for i in roundi(seconds * FPS):
		await process_frame
