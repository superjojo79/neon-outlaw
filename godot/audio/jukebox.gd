class_name Jukebox
extends Node
## Joue les couches d'un morceau au même échantillon près et dose leur volume,
## d'après src/audio/layers.ts. Les fichiers sont lus au fil de l'eau.

const FADE := .5
## Le fouet précède le temps fort de cette durée dans les fichiers « sting ».
const LEAD := .19
const REST := 6.0
const SILENT := .0005


class Deck extends Node:
	var id: StringName
	var layers: Array[AudioStreamPlayer] = []
	var gains := PackedFloat64Array()
	var sting: AudioStreamPlayer
	var fade := 0.0
	var level := 0
	var pace := .12          # constante de temps du fondu entre couches
	# Position du prochain temps fort, en secondes : la montée l'attend.
	var beat_at := -1.0
	var cued := false
	var loops := 0
	var last := 0.0

	## Position dans le morceau, boucles comprises, au prochain bloc mixé.
	func position() -> float:
		var at := layers[0].get_playback_position()
		if at < last - 1.0:
			loops += 1
		last = at
		return at + loops * length()

	func length() -> float:
		var song: Dictionary = Songs.ALL[id]
		return song.beats * 60.0 / song.tempo if song.has("tempo") else layers[0].stream.get_length()


var volume := 0.0        # volume visé de la musique, 0 à 1
var bus := &"Musique"
var deck: Deck
var intensity := 0
var _wanted := &""
var _leaving: Array[Deck] = []
var _loud := 0.0
var _sting_at := -INF
var _clock := 0.0
var _held := false


func play(id: StringName) -> void:
	if id == _wanted:
		return
	_wanted = id
	if deck:
		_leaving.append(deck)
		deck = null
	if id:
		for path in Songs.paths(id):
			ResourceLoader.load_threaded_request(path)


## Où en est le morceau, en secondes.
func place() -> float:
	return deck.layers[0].get_playback_position() if deck else 0.0


## Arrêt net et reprise au même endroit, pour l'arrière-plan.
func hold(on: bool) -> void:
	_held = on
	AudioServer.lock()
	for each: Deck in _leaving + ([deck] if deck else []):
		for player in each.layers:
			player.stream_paused = on
		if each.sting:
			each.sting.stream_paused = on
	AudioServer.unlock()


func _process(delta: float) -> void:
	if _held:
		return
	delta = minf(delta, .1)
	_clock += delta
	if _wanted and not deck:
		_open()
	_loud = _toward(_loud, volume, delta, .05)
	for old: Deck in _leaving.duplicate():
		old.fade = _toward(old.fade, 0.0, delta, FADE)
		_apply(old)
		if old.fade < SILENT:
			_leaving.erase(old)
			old.queue_free()
	if deck:
		deck.fade = _toward(deck.fade, 1.0, delta, FADE)
		_follow(deck, delta)
		_apply(deck)


static func _toward(value: float, goal: float, delta: float, tau: float) -> float:
	return goal + (value - goal) * exp(-delta / tau)


func _open() -> void:
	var paths := Songs.paths(_wanted)
	for path in paths:
		if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
	var song: Dictionary = Songs.ALL[_wanted]
	var fresh := Deck.new()
	fresh.id = _wanted
	add_child(fresh)
	for i in paths.size():
		var stream: AudioStream = ResourceLoader.load_threaded_get(paths[i])
		var player := AudioStreamPlayer.new()
		player.bus = bus
		player.volume_linear = 0.0
		player.stream = stream
		fresh.add_child(player)
		if i < song.files.size():
			stream.loop = true
			if song.has("tempo"):
				# Le codec peut ajouter quelques échantillons : la boucle suit la partition.
				stream.bpm = song.tempo
				stream.beat_count = song.beats
			fresh.layers.append(player)
			fresh.gains.append(song.mix[intensity][i])
		else:
			stream.loop = false
			fresh.sting = player
	fresh.level = intensity
	# Sous verrou, aucun bloc n'est mixé entre deux départs.
	AudioServer.lock()
	for player in fresh.layers:
		player.play()
	AudioServer.unlock()
	deck = fresh


## Suit le palier de tension. Une montée attend le temps suivant, une descente non.
func _follow(it: Deck, delta: float) -> void:
	var song: Dictionary = Songs.ALL[it.id]
	var at := it.position()
	if intensity < it.level:
		it.level = intensity
		it.pace = 1.1 if song.has("tempo") else FADE
		it.beat_at = -1.0
	elif intensity > it.level and it.beat_at < 0.0:
		if song.has("tempo"):
			var beat: float = 60.0 / song.tempo
			it.beat_at = ceilf((at + LEAD) / beat) * beat
			it.cued = it.sting != null and _clock - _sting_at >= REST
		else:
			it.beat_at = at
			it.cued = false
	if it.beat_at >= 0.0:
		# L'image tombe rarement juste : l'accent part de l'endroit déjà atteint.
		if it.cued and at >= it.beat_at - LEAD:
			it.cued = false
			_sting_at = _clock
			it.sting.volume_linear = _loud * it.fade
			it.sting.play(maxf(0.0, at - it.beat_at + LEAD))
		if at >= it.beat_at:
			it.level = intensity
			it.pace = .12 if song.has("tempo") else FADE
			it.beat_at = -1.0
	var goal: Array = song.mix[it.level]
	for i in it.gains.size():
		it.gains[i] = _toward(it.gains[i], goal[i], delta, it.pace)


func _apply(it: Deck) -> void:
	for i in it.layers.size():
		it.layers[i].volume_linear = it.gains[i] * it.fade * _loud
	if it.sting and it.sting.playing:
		it.sting.volume_linear = it.fade * _loud
