extends SceneTree
## Vérifie que le compteur voit un à-coup que le delta de Godot peut cacher.
##   godot --path godot -s tests/cadence.gd

var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	_failed += int(not ok)
	print("%s %s" % ["ok   " if ok else "ÉCHEC", what])


func _run() -> void:
	var pace := Pace.new()
	var now := 0
	for i in 3000:
		pace.tick(now)
		now += 16667
	var r := pace.report(60.0)
	_check(r.late == 0 and absf(r.fps - 60.0) < .1, "cadence régulière : aucun retard")
	_check(r.seconds <= 20.0 and r.seconds > 19.9, "fenêtre de 20 s")
	pace.rest()
	now += 5_000_000
	pace.tick(now)
	_check(pace.report(60.0).worst < 17.0, "pause de 5 s exclue")
	now += 50_000
	pace.tick(now)
	r = pace.report(60.0)
	_check(r.late == 1 and is_equal_approx(r.worst, 50.0), "à-coup de 50 ms compté")

	# Le vrai jeu, avec un blocage volontaire de 50 ms.
	var main: Node = load("res://main.tscn").instantiate()
	root.add_child(main)
	for i in 60:
		await process_frame
	main._play()
	for i in 200:
		await process_frame
	main.hud.pace.clear()
	for i in 60:
		await process_frame
	var before: Dictionary = main.hud.pace.report(60.0)
	OS.delay_msec(50)
	for i in 3:
		await process_frame
	var after: Dictionary = main.hud.pace.report(60.0)
	_check(after.worst >= 50.0 and after.late > before.late, "blocage de 50 ms vu en jeu : max %.1f puis %.1f ms, retards %d puis %d" % [before.worst, after.worst, before.late, after.late])
	main._pause()
	await create_timer(.3).timeout
	main._play()
	for i in 3:
		await process_frame
	_check(main.hud.pace.report(60.0).worst < 200.0, "pause en jeu exclue")
	print("CADENCE %d échecs\n%s" % [_failed, main.hud._stats.text])
	quit(_failed)
