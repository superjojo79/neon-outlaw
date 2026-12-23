extends SceneTree
## Musique en couches, boucle, enchaînements, pause, bruitages et réglages.
##   godot --headless --path godot -s tests/son.gd [-- <dossier des enregistrements>]

var _failures := 0
var _checks := 0
var _record := AudioEffectRecord.new()
var _folder := ""


func _initialize() -> void:
	_run.call_deferred()


func _ok(good: bool, label: String) -> void:
	_checks += 1
	if not good:
		_failures += 1
		print("ÉCHEC ", label)


func _wait(seconds: float) -> void:
	var end := Time.get_ticks_msec() + seconds * 1000.0
	while Time.get_ticks_msec() < end:
		await process_frame


func _keep(name: String) -> void:
	var wav := _record.get_recording()
	_record.set_recording_active(false)
	if _folder:
		wav.save_to_wav(_folder.path_join(name + ".wav"))


## Place les couches ensemble dans le morceau.
func _seek(box: Jukebox, at: float) -> void:
	AudioServer.lock()
	for player in box.deck.layers:
		player.seek(at)
	AudioServer.unlock()
	box.deck.last = at


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_folder = args[0] if args else ""
	Settings.path = "user://essai-reglages.json"
	for file: String in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(Settings.path + file)
	var settings := Settings.new()
	_ok(settings.on(&"music") and settings.on(&"effects") and not settings.on(&"haptics"), "réglages de départ")
	var sound := Sound.new(settings)
	root.add_child(sound)
	AudioServer.add_bus_effect(0, _record)
	var box := sound.music
	var world := World.new()
	world.fitted = true
	for id: StringName in Songs.ALL:
		for path in Songs.paths(id):
			_ok(ResourceLoader.exists(path), "fichier " + path)

	# Chaque niveau joue son morceau, la boutique le sien.
	sound.set_process(false)
	box.volume = 1.0
	for id: StringName in Songs.ALL:
		box.play(id)
		await _wait(.8)
		_ok(box.deck != null and box.deck.id == id and box.deck.layers.all(func(p: AudioStreamPlayer) -> bool: return p.playing), "morceau %s" % id)
		_ok(box._leaving.size() <= 5, "anciens morceaux non libérés")
	await _wait(4.5)
	_ok(box._leaving.is_empty(), "anciens morceaux libérés")

	# Boucle et synchronisation : les trois couches à plein volume, autour du raccord.
	for id: StringName in [&"rails", &"canyon", &"baron"]:
		box.intensity = 2
		box.play(id)
		await _wait(4.0)
		_seek(box, box.deck.length() - 3.0)
		await _wait(.3)
		_record.set_recording_active(true)
		await _wait(5.0)
		_keep("boucle-" + id)
		_ok(box.deck.loops == 1, "%s a bouclé %d fois" % [id, box.deck.loops])

	# Montée calée sur le temps, avec l'accent.
	box.intensity = 0
	await _wait(5.0)
	_ok(box.deck.gains[1] < .02, "retour au calme")
	_record.set_recording_active(true)
	await _wait(.37)
	box.intensity = 1
	await _wait(3.0)
	_keep("montee-baron")
	_ok(box.deck.gains[1] > .98 and box.deck.gains[2] < .01, "tension seule au premier palier")

	# Arrière-plan : tout s'arrête et reprend au même endroit, encore ensemble.
	var at := box.deck.layers[0].get_playback_position()
	sound.foreground(false)
	await _wait(1.0)
	var still := box.deck.layers[0].get_playback_position()
	await _wait(.5)
	_ok(absf(box.deck.layers[0].get_playback_position() - still) < .001 and still - at < .1, "musique arrêtée en arrière-plan")
	box.intensity = 2
	sound.foreground(true)
	await _wait(3.0)
	var places := box.deck.layers.map(func(p: AudioStreamPlayer) -> float: return p.get_playback_position())
	_ok(places.max() - places.min() < .03, "couches ensemble après la pause : %s" % [places])
	_record.set_recording_active(true)
	await _wait(2.0)
	_keep("reprise-baron")

	# Paliers : quatre secondes de calme avant de redescendre.
	var tension := Tension.new()
	_ok(tension.update(3, 0.0) == 1 and tension.update(5, .1) == 2 and tension.update(4, 1.0) == 2, "montée des paliers")
	tension.update(0, 2.0)
	_ok(tension.update(0, 5.9) == 2 and tension.update(0, 6.0) == 1, "descente après quatre secondes")

	# Une partie : chaque famille de bruits se fait entendre, puis réglage coupé.
	settings.toggle(&"haptics")
	sound.refresh()
	sound.begin()
	world = World.new(Level.trial(&"boss"), 5)
	world.fitted = true
	for step in 1500:
		if world.phase != &"playing":
			break
		world.hero.hp = world.hero.max_hp
		if step == 400:
			world.start_duel()
		if step % 500 == 499:
			world.special()
		world.follow_target(Vec.new(200.0 + 100.0 * sin(step / 50.0), 600))
		world.step()
		sound.consume(world)
		if step % 6 == 0:
			sound.tick(1.0 / 60.0, &"level", &"baron", world, true)
			await process_frame
	print("SONS ", sound.board.played)
	for name: StringName in [&"wind", &"revolver", &"enemy", &"metal", &"hit", &"duel", &"special", &"baron", &"phase"]:
		_ok(sound.board.played.has(name), "bruit absent : " + name)
	await _wait(.3)
	sound.haptics.pulse(&"duel")
	await _wait(.1)
	sound.haptics.tick()
	_ok(35 in sound.haptics.sent and 55 in sound.haptics.sent and 70 in sound.haptics.sent and 12 in sound.haptics.sent, "vibrations %s" % [sound.haptics.sent])
	for name: StringName in Soundboard.NAMES:
		sound.board.play(name)
	settings.toggle(&"effects")
	settings.toggle(&"music")
	sound.refresh()
	var count: int = sound.board.played[&"hit"]
	sound.board.play(&"hit")
	_ok(sound.board.played[&"hit"] == count, "effets coupés")
	for i in 240:
		sound.tick(1.0 / 60.0, &"level", &"baron", world, true)
		await _wait(.017)
	_ok(box.deck == null and box._leaving.is_empty(), "musique coupée")
	var again := Settings.new()
	_ok(not again.on(&"music") and not again.on(&"effects") and again.on(&"haptics"), "réglages gardés")

	# Fichier abîmé : la copie précédente sert.
	var broken := FileAccess.open(Settings.path, FileAccess.WRITE)
	broken.store_string("{\"music\": fal")
	broken.close()
	_ok(not Settings.new()._values.is_empty() and Store.read(Settings.path).has("haptics"), "fichier abîmé")
	for file: String in ["", ".bak"]:
		DirAccess.remove_absolute(Settings.path + file)
	print("SON %d vérifications, %d échecs" % [_checks, _failures])
	sound.free()
	quit(1 if _failures else 0)
