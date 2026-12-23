class_name Haptics
extends RefCounted
## Vibrations du Duel, des coups reçus et des tirs, d'après src/game/haptics.ts.

const SHOTS := {&"revolver": 12, &"dual": 8, &"shotgun": 24, &"carbine": 17}

var enabled := false
var sent: Array[int] = []            # durées demandées, pour les essais
var _pulse_at := -INF
var _shot_at := -INF
var _echo_at := INF


func pulse(kind: StringName) -> void:
	var now := Time.get_ticks_msec()
	if not enabled or now - _pulse_at < 250:
		return
	_pulse_at = now
	_buzz(35 if kind == &"duel" else 70)
	if kind == &"duel":
		_echo_at = now + 60


func shot(weapon: StringName) -> void:
	var now := Time.get_ticks_msec()
	if not enabled or now - _pulse_at < 250 or now - _shot_at < 160:
		return
	_shot_at = now
	_buzz(SHOTS[weapon])


## Deuxième coup du Duel. Android ne reçoit ici qu'une durée à la fois.
func tick() -> void:
	if Time.get_ticks_msec() >= _echo_at:
		_echo_at = INF
		if enabled:
			_buzz(55)


func stop() -> void:
	_echo_at = INF


func _buzz(length: int) -> void:
	sent.append(length)
	Input.vibrate_handheld(length)
