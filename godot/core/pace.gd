class_name Pace
extends RefCounted
## Fluidité mesurée à l'horloge, entre deux images réellement traitées.
## Le delta de _process ne convient pas : Godot le lisse et cache les à-coups.

const WINDOW := 20_000_000

var _spans := PackedInt64Array()
var _head := 0
var _total := 0
var _last := -1


## À appeler une fois par image de jeu, avec Time.get_ticks_usec().
func tick(now: int) -> void:
	if _last >= 0:
		var span := now - _last
		_spans.append(span)
		_total += span
		while _total > WINDOW and _spans.size() - _head > 1:
			_total -= _spans[_head]
			_head += 1
		if _head > 4096:
			_spans = _spans.slice(_head)
			_head = 0
	_last = now


## Chargement, pause ou panneau : le prochain intervalle ne compte pas.
func rest() -> void:
	_last = -1


func clear() -> void:
	_spans.clear()
	_head = 0
	_total = 0
	_last = -1


## Temps en millisecondes. `late` compte les images de plus de 1,5 période.
func report(rate: float) -> Dictionary:
	var spans := _spans.slice(_head)
	if spans.is_empty():
		return {}
	spans.sort()
	var limit := 1.5e6 / rate
	return {
		count = spans.size(), seconds = _total / 1e6, fps = spans.size() * 1e6 / _total,
		mean = _total / 1000.0 / spans.size(),
		p99 = spans[int((spans.size() - 1) * .99)] / 1000.0, worst = spans[-1] / 1000.0,
		late = spans.size() - spans.bsearch(int(limit) + 1),
	}
