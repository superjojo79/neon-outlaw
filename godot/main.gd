extends Node2D
## Boucle du pilote : pas fixes de 1/60 s, affichage interpolé, toucher relatif.

const TAP_TIME := 350
const TAP_SLOP := 12.0

var world := _fresh()
var stage := Stage.new()
var hud := Hud.new()
var playing := false
var _rest := 0.0
var _clock := 0.0
var _top := 0.0
var _drag := -1
var _last: Vec
var _target: Vec
var _presses := {}
var _paused_at := 0
var _rate := 60


func _ready() -> void:
	add_child(stage)
	add_child(hud)
	hud.play.connect(_play)
	hud.toggled.connect(_toggle)
	get_viewport().size_changed.connect(_fit)
	_fit()
	stage.reset(world)
	Cadence.ask(_rate)
	hud.ask(Level.STATION.title, "Glisse le doigt pour déplacer Vesper. Il tire seul.\nTouche un ennemi pour le viser.", "Commencer")


## Reprend src/core/viewport.ts : le surplus de hauteur va au ciel et au sol.
func _fit() -> void:
	var size := get_viewport_rect().size
	var extra := maxf(0.0, size.y - 700.0)
	var below := minf(minf(extra, 12.0 + extra * .3), World.MAX_FOREGROUND)
	_top = below - extra
	stage.position.y = -_top
	stage.backdrop.fit(_top, 700.0 + below)
	var pixels := float(maxi(1, DisplayServer.window_get_size().x))
	hud.inset(DisplayServer.get_display_safe_area().position.y * 400.0 / pixels if OS.has_feature("mobile") else 0.0)


func _fresh() -> World:
	var fresh := World.new(Level.STATION)
	fresh.fitted = true
	return fresh


func _play() -> void:
	if world.phase != &"playing":
		world = _fresh()
		stage.reset(world)
	_rest = 0.0
	_release()
	playing = true
	hud.dismiss()


func _pause() -> void:
	if not playing:
		return
	playing = false
	_paused_at = Time.get_ticks_msec()
	_release()
	hud.ask("Pause", "", "Reprendre")


func _toggle(which: StringName) -> void:
	match which:
		&"backdrop": stage.backdrop.show_plate(stage.backdrop.index + 1)
		&"light":
			stage.set_lit(not stage.lit)
			hud.pace.clear()
		&"rate":
			_rate = 180 - _rate
			hud.show_rate(_rate)
			hud.pace.clear()
			Cadence.ask(_rate)
		&"stats": hud.measuring = not hud.measuring


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_RESUMED:
			# Android recrée la surface : la demande est à refaire.
			if is_node_ready():
				get_tree().create_timer(.5).timeout.connect(func() -> void: Cadence.ask(_rate))
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			_pause()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			if playing:
				_pause()
			elif Time.get_ticks_msec() - _paused_at > 600:
				# Android signale parfois deux fois le même appui.
				get_tree().quit()


func _process(delta: float) -> void:
	_clock += delta
	# Une image en jeu, précédée d'une image en jeu : seul cas mesuré.
	if playing:
		hud.pace.tick(Time.get_ticks_usec())
	else:
		hud.pace.rest()
	if playing:
		_rest += minf(delta, .09)
		while _rest >= World.STEP and playing:
			_rest -= World.STEP
			_simulate()
	stage.render(world, _rest / World.STEP if playing else 1.0, _clock)
	hud.update(world, delta, "LUM %s\n%s  v%s  demande %d Hz : %s" % ["oui" if stage.lit else "non",
		Backdrop.PLATES[stage.backdrop.index].name, ProjectSettings.get_setting("application/config/version"), _rate, Cadence.answer])


func _simulate() -> void:
	if _drag >= 0:
		world.follow_target(Yard.inverse(_target))
	world.step()
	stage.capture(world)
	stage.consume(world)
	if world.phase == &"playing":
		return
	playing = false
	_release()
	var won := world.phase == &"levelComplete"
	hud.ask("Ligne sécurisée" if won else "Vesper est tombé",
		"Score %d\n%d éliminations, série de %d" % [world.score, world.kills, world.max_combo], "Rejouer")


# -------------------------------------------------- toucher, comme input.ts

func _release() -> void:
	_drag = -1
	_presses.clear()


func _scene(at: Vector2) -> Vec:
	return Vec.new(at.x, at.y + _top)


func _unhandled_input(event: InputEvent) -> void:
	if not playing:
		return
	if event is InputEventScreenTouch:
		var point := _scene(event.position)
		if event.pressed:
			_presses[event.index] = [Time.get_ticks_msec(), point]
			if _drag < 0:
				_drag = event.index
				_last = point
				_target = Yard.project(world.hero.pos)
			return
		if _presses.has(event.index) and not event.canceled:
			var press: Array = _presses[event.index]
			if Time.get_ticks_msec() - press[0] <= TAP_TIME and Vec.span(point.x - press[1].x, point.y - press[1].y) <= TAP_SLOP:
				var foe := Yard.foe_at(point, world.foes)
				if foe:
					world.select_target(-1 if foe.id == world.target_id else foe.id)
		_presses.erase(event.index)
		if event.index == _drag:
			_drag = -1
	elif event is InputEventScreenDrag and event.index == _drag:
		var point := _scene(event.position)
		var r := world.hero.radius
		_target = Yard.constrain(Vec.new(_target.x + point.x - _last.x, _target.y + point.y - _last.y), r)
		_last = point
