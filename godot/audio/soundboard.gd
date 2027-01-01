class_name Soundboard
extends Node
## Bruitages, d'après src/audio/audio.ts. Les ondes sont rendues par art/sons.py.

const NAMES := [&"revolver", &"dual", &"shotgun", &"carbine", &"wood", &"metal", &"body", &"enemy", &"duel", &"critical", &"ricochet",
	&"blast", &"hit", &"pickup", &"level_complete", &"game_over", &"special", &"marshal", &"baron", &"phase", &"victory", &"wind", &"heart", &"graze", &"pump", &"pump_close"]
## Silence minimal entre deux sons d'une même famille, en secondes.
const GAPS := {shoot = .078, critical = .05, hit = .05, impact = .06, enemy = .11}
const LANES := 3         # places de chaque côté du centre
const PAN := .19

var enabled := true
var played := {}         # nombre de sons joués, pour les essais
var _bank := {}
var _lanes := {}
var _last := {}


func _init() -> void:
	for sound: StringName in NAMES:
		_bank[sound] = load("res://assets/sons/%s.wav" % sound)


func _ready() -> void:
	for lane in range(-LANES, LANES + 1):
		var bus := &"Effets"
		if lane:
			bus = StringName("Effets %+d" % lane)
			if AudioServer.get_bus_index(bus) < 0:
				AudioServer.add_bus()
				var index := AudioServer.bus_count - 1
				AudioServer.set_bus_name(index, bus)
				AudioServer.set_bus_send(index, &"Effets")
				var side := AudioEffectPanner.new()
				side.pan = lane * PAN
				AudioServer.add_bus_effect(index, side)
		var player := AudioStreamPlayer.new()
		var voices := AudioStreamPolyphonic.new()
		voices.polyphony = 12
		player.stream = voices
		player.bus = bus
		add_child(player)
		_lanes[lane] = player
		# Ouvert dès maintenant : le premier bruit ne retarde aucune image.
		player.play()


func hold(on: bool) -> void:
	for player: AudioStreamPlayer in _lanes.values():
		player.stream_paused = on


## `x` est la place à l'écran, de 0 à 400 ; `family` limite la cadence.
func play(sound: StringName, x := 200.0, family := &"") -> void:
	if not enabled:
		return
	if family:
		var now := Time.get_ticks_usec() / 1e6
		if now - _last.get(family, -1.0) < GAPS[family]:
			return
		_last[family] = now
	var player: AudioStreamPlayer = _lanes[roundi(clampf((x - 200.0) / 65.0, -LANES, LANES))]
	if not player.playing:
		player.play()
	(player.get_stream_playback() as AudioStreamPlaybackPolyphonic).play_stream(_bank[sound])
	played[sound] = played.get(sound, 0) + 1
