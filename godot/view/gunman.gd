class_name Gunman
extends Actor
## Vesper à l'écran. Au revolver, il peut prendre la scène articulée
## `personnages/vesper/Vesper.tscn` ; sinon il garde la planche dessinée.

const SCENE := preload("res://personnages/vesper/Vesper.tscn")
## Animation articulée, au choix dans le terrain d'essai.
static var jointed := false

var figure: Node2D
var motion: ProceduralMotion
var _now := NAN
var _clock := 0.0
var _down := 0.0             # temps d'horloge depuis la défaite


func dress() -> Gunman:
	figure = SCENE.instantiate()
	motion = figure.get_node(^"Appuis")
	add_child(figure)
	return self


func tone(ambient: Vector3) -> void:
	paint.set_shader_parameter(&"ambient", ambient)
	_skin().set_shader_parameter(&"ambient", ambient)


func _skin() -> ShaderMaterial:
	return (figure.get_node(^"Dessin/Pieces/torso") as Sprite2D).material


## Dessine la scène articulée si elle convient à l'arme. Rend faux sinon.
func play(world: World, alpha: float, now: float, clock: float, target: Vector2) -> bool:
	var on := jointed and world.weapon == &"revolver"
	figure.visible = on
	body.visible = not on
	shadow.visible = not on
	# Après la défaite, la simulation s'arrête : la chute suit l'horloge.
	var down := world.hero.hp <= 0.0
	var elapsed := clock - _clock if down else now - _now
	_down = _down + clampf(clock - _clock, 0.0, .1) if down and on else 0.0
	if on:
		_clock = clock
		_now = now
		_skin().set_shader_parameter(&"flash", .3 * maxf(0.0, 1.0 - (now + _down - world.hero.impact_at) / .16))
		motion.present(self, alpha, now, clampf(elapsed, 0.0, .1) if is_finite(elapsed) else 0.0, world.hero, not world.foes.is_empty(), target)
	else:
		scale = Vector2.ONE
	return on
