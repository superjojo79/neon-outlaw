class_name Rng
extends RefCounted
## Mulberry32, identique à src/core/rng.ts.

const MASK := 0xffffffff
var _state: int


func _init(source := 1) -> void:
	_state = source & MASK


func next() -> float:
	_state = (_state + 0x6d2b79f5) & MASK
	var t := _state
	t = ((t ^ (t >> 15)) * (t | 1)) & MASK
	t = (t ^ (t + (((t ^ (t >> 7)) * (t | 61)) & MASK))) & MASK
	return float(t ^ (t >> 14)) / 4294967296.0


func between(low: float, high: float) -> float:
	return low + next() * (high - low)


func pick(items: Array) -> Variant:
	return items[floori(next() * items.size())]
