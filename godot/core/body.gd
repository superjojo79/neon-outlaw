class_name Body
extends RefCounted
## Entité de simulation. Les champs d'affichage sont des dates, jamais des nœuds.

var id: int
var kind: StringName
var pos: Vec
var vel := Vec.new()
var radius: float
var hp := 1.0
var max_hp := 1.0
var impact_at := -INF
var impact_side := 0.0
var fired_at := -INF


class Shot extends Body:
	var damage: float
	var ttl: float
	var flight: Ballistics.Flight
	# Ligne au sol et sa vitesse, voir Yard.
	var line := 0.0
	var sink := 0.0


class Loot extends Body:
	var value: float
	var ttl := 6.0


class Foe extends Body:
	var type: StringName
	var speed: float
	var score: int
	var xp: int
	var age := 0.0
	var origin_x: float
	var fire_in: float
	var telegraph := 0.0
	var hurt_at := -INF
	var yield_speed := 0.0
	# Couverts, voir tactics.gd.
	var sheltered := false
	var cover_id := -1
	var cover_phase := &""
	var cover_side := 0
	var crouch := 0.0
	var move: Tactics.Movement
