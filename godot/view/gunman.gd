class_name Gunman
extends Actor
## Personnage articulé à l'écran : Vesper, un bandit ou un tireur d'élite. La scène de `personnages/`
## contient le dessin et les animations, ProceduralMotion les appuis.

const SCENES := {
	&"hero": preload("res://personnages/vesper/Vesper.tscn"),
	&"bandit": preload("res://personnages/bandit/Bandit.tscn"),
	&"sniper": preload("res://personnages/sniper/Sniper.tscn"),
	&"robot": preload("res://personnages/robot/Robot.tscn"),
	&"enforcer": preload("res://personnages/enforcer/Enforcer.tscn"),
	&"marshal": preload("res://personnages/marshal/Marshal.tscn"),
}
## Le panneau de défaite attend la fin de la chute, en secondes.
const FALL := 1.3

var motion: ProceduralMotion
var _now := NAN


func _init(kind: StringName) -> void:
	var figure: Node2D = SCENES[kind].instantiate()
	add_child(figure)
	motion = figure.get_node(^"Appuis")
	paint = (figure.get_node(^"Dessin/Pieces/torso") as Sprite2D).material


## `now` : temps de l'animation ; `sim` : temps de la simulation à l'image.
func play(who: Body, alpha: float, now: float, sim: float, down: bool, armed: bool, target := Vector2.INF) -> void:
	var elapsed := now - _now
	_now = now
	motion.present(self, alpha, sim, clampf(elapsed, 0.0, .1) if is_finite(elapsed) else 0.0, who, down, armed, target)


## Éclat du coup reçu, de 1 à 0 en `length` secondes.
func flare(strength: float, age: float, length: float) -> void:
	paint.set_shader_parameter(&"flash", strength * maxf(0.0, 1.0 - age / length))
