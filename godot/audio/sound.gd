class_name Sound
extends Node
## Tout ce qui s'entend et se sent : musique selon le lieu et la pression,
## bruitages et vibrations selon les événements du combat.

const OPEN := 18000.0    # filtre ouvert, en Hz
const MUFFLED := 650.0   # pendant le Duel

const BY_EVENT := {
	&"hero_hit": &"hit", &"special": &"special", &"pickup": &"pickup", &"boss_phase": &"phase",
	&"duel_start": &"duel", &"swap": &"metal", &"critical": &"critical", &"scope_shot": &"critical", &"ricochet": &"ricochet", &"explosion": &"blast",
	&"gas_throw": &"phase", &"gas_burst": &"blast",
}

var settings: Settings
var hushed := false     # le prologue a sa propre musique
var music := Jukebox.new()
var board := Soundboard.new()
var haptics := Haptics.new()
var tension := Tension.new()
var _filter := AudioEffectLowPassFilter.new()
var _cut := OPEN
var _clock := 0.0
var _shot := 0
var _foe_shot := 0
var _rival := -1
var _beat := 0.0        # avant le prochain battement de cœur


func _init(choices: Settings) -> void:
	settings = choices


func _ready() -> void:
	for bus: StringName in [&"Musique", &"Effets"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	_filter.cutoff_hz = OPEN
	_filter.resonance = .5
	var index := AudioServer.get_bus_index(&"Musique")
	while AudioServer.get_bus_effect_count(index):
		AudioServer.remove_bus_effect(index, 0)
	AudioServer.add_bus_effect(index, _filter)
	add_child(music)
	add_child(board)
	refresh()


## Relit les réglages.
func refresh() -> void:
	board.enabled = settings.on(&"effects")
	haptics.enabled = settings.on(&"haptics")


func foreground(active: bool) -> void:
	music.hold(not active)
	board.hold(not active)
	if not active:
		haptics.stop()


## Début d'une partie : les compteurs de balles repartent de zéro.
func begin() -> void:
	_shot = 0
	_foe_shot = 0
	_rival = -1
	tension.reset()
	board.play(&"wind")


## À chaque image. `place` : menu, level ou shop ; `song` : morceau du niveau.
func tick(delta: float, place: StringName, song: StringName, world: World, active: bool) -> void:
	_clock += delta
	haptics.tick()
	var duel := active and world.duel_left > 0.0
	if not active:
		tension.reset()
	elif not duel:
		tension.update(Tension.pressure(world), _clock)
	_beat -= delta
	if active and _beat <= 0.0 and Skirmish.danger(world):
		_beat = Dread.BEAT
		board.play(&"heart")
	var heard := settings.on(&"music") and not hushed
	music.play((song if place == &"level" else place) if heard else &"")
	music.intensity = tension.level
	music.volume = 0.0 if not heard else .23 if duel else .56 if active else .4 if place == &"shop" else .17
	_cut = Jukebox._toward(_cut, MUFFLED if duel else OPEN, delta, .08)
	_filter.cutoff_hz = _cut


## Après chaque pas de simulation.
func consume(world: World) -> void:
	for event: Dictionary in world.events:
		match event.type:
			&"impact":
				_impact(event)
			&"pump_eject":
				board.play(&"pump", event.x)
			&"pump_close":
				board.play(&"pump_close", event.x)
			&"graze":
				board.play(&"graze", event.x)
			&"showdown":
				board.play({&"shotgun": &"blast", &"carbine": &"critical"}.get(event.weapon, &"dual"), 200.0)
			&"vane":
				board.play(&"blast" if event.what == &"fall" else &"critical" if event.what == &"lash" else &"phase", 200.0)
			&"kill":
				var heavy: bool = event.foe.type in [&"boss", &"marshal", &"vane"]
				board.play(&"blast" if heavy else &"hit", 200.0, &"" if heavy else &"hit")
			_:
				if BY_EVENT.has(event.type):
					var sound: StringName = BY_EVENT[event.type]
					board.play(sound, 200.0, sound if sound in [&"hit", &"critical"] else &"")
		if event.type == &"duel_start":
			haptics.pulse(&"duel")
		elif event.type == &"hero_hit":
			haptics.pulse(&"damage")
	for shot in world.foe_shots:
		if shot.id > _foe_shot:
			_foe_shot = shot.id
			board.play(&"enemy", shot.flight.point.x, &"enemy")
	for shot in world.shots:
		if shot.id > _shot:
			_shot = shot.id
			board.play(world.weapon, shot.flight.point.x, &"shoot")
			haptics.shot(world.weapon)
	for foe in world.foes:
		if foe.type in [&"boss", &"marshal", &"cavalier"] and foe.pos.y >= 0.0 and foe.id != _rival:
			_rival = foe.id
			board.play(&"baron" if foe.type == &"boss" else &"marshal")


func _impact(event: Dictionary) -> void:
	var target: Body = event.target
	var sound := &"body"
	if target.kind == &"cover":
		sound = &"metal" if target.sort == &"barrier" else &"wood"
	elif target.kind == &"hero" or (target is Body.Foe and (target as Body.Foe).type in [&"robot", &"drone", &"rider", &"cavalier", &"marshal", &"boss", &"explosive"]):
		sound = &"metal"
	board.play(sound, event.point.x, &"impact")


func finish(won: bool) -> void:
	board.play(&"level_complete" if won else &"game_over")
