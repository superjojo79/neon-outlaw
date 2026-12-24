class_name Gunman
extends Actor
## Vesper à l'écran : la scène articulée `personnages/vesper/Vesper.tscn`.

const SCENE := preload("res://personnages/vesper/Vesper.tscn")
## Le panneau de défaite attend la fin de la chute, en secondes.
const FALL := 1.3

var figure: Node2D = SCENE.instantiate()
var motion: ProceduralMotion = figure.get_node(^"Appuis")
var _now := NAN
var _clock := 0.0
var _down := 0.0             # temps d'horloge depuis la défaite


func _init() -> void:
	add_child(figure)
	paint = (figure.get_node(^"Dessin/Pieces/torso") as Sprite2D).material


func play(world: World, alpha: float, now: float, clock: float, target: Vector2) -> void:
	# Après la défaite, la simulation s'arrête : la chute suit l'horloge.
	var down := world.hero.hp <= 0.0
	var elapsed := clock - _clock if down else now - _now
	_down = _down + clampf(clock - _clock, 0.0, .1) if down else 0.0
	_clock = clock
	_now = now
	motion.weapon = world.weapon
	paint.set_shader_parameter(&"flash", .3 * maxf(0.0, 1.0 - (now + _down - world.hero.impact_at) / .16))
	motion.present(self, alpha, now, clampf(elapsed, 0.0, .1) if is_finite(elapsed) else 0.0, world.hero, not world.foes.is_empty(), target)
