class_name Showtime
extends Node2D
## Gestuelle de Vesper pendant les attaques spéciales, et fumée peinte. Tout est à l'écran seulement :
## le recul et la secousse déplacent son dessin, jamais sa place dans la partie. Temps : celui de la partie.

const PUFF := preload("res://assets/speciaux/fumee.webp")
const SMOKE := Color(.78, .70, .80)
const DUST := Color(.80, .60, .48, .82)
const KICK := {&"verdict": Vector2(2.0, 7.0), &"breath": Vector2(0.0, 24.0), &"scope": Vector2(0.0, 10.0)}
const SETTLE := .32          # secondes pour revenir du recul
const GROW := .14            # Vesper grandit autour de ses pieds pendant son attaque

var _puffs: Array = []       # [départ, dérive, taille, couleur, naissance, durée]
var _kick := Vector2.ZERO
var _kicked := -INF
var _scoped := false
var _since := -1.0           # début de l'attaque en cours, ou -1


func clear() -> void:
	_puffs.clear()
	_kicked = -INF
	_scoped = false
	_since = -1.0
	queue_redraw()


func puff(at: Vector2, drift: Vector2, size: float, color: Color, now: float, life: float) -> void:
	_puffs.append([at, drift, size, color, now, life])


func kick(kind: StringName, side: float, now: float) -> void:
	var by: Vector2 = KICK[kind]
	_kick = Vector2(by.x * side, by.y)
	_kicked = now


## Fumée qui s'échappe du canon après un coup.
func smoke(at: Vector2, size: float, now: float) -> void:
	for i in 4:
		puff(at + Vector2(randf_range(-4, 4), randf_range(-4, 4)), Vector2(randf_range(-10, 10), -22.0 - 9.0 * i), size * (.6 + .18 * i), SMOKE, now, .5 + .08 * i)


## Onde du Souffle : un anneau de poussière qui court au sol jusqu'à sa portée. `ring` : rayons à l'écran.
func blast(at: Vector2, ring: Vector2, now: float) -> void:
	const COUNT := 46
	for i in COUNT:
		var way := Vector2.from_angle(TAU * i / COUNT + randf_range(-.14, .14))
		# Un front serré devant, des traînées en retard : un anneau régulier ferait dessiné au compas.
		var reach := randf_range(.86, 1.0) if i % 3 else randf_range(.45, .75)
		var tint := DUST.darkened(randf_range(0.0, .25))
		puff(at + way * ring * .1, way * ring * .9 * reach - Vector2(0, randf_range(2, 30)), ring.x * randf_range(.06, .19), tint, now, randf_range(.4, .8))


## Décalage et posture du dessin de Vesper à cet instant : [déplacement, accroupi en plus, liseré, taille].
func stance(world: World, now: float) -> Array:
	var move := Vector2.ZERO
	var low := 0.0
	var glow := Color(0, 0, 0, 0)
	match world.finish.kind:
		&"breath":
			# Il se ramasse et tremble pendant que l'arme se charge.
			var charge := world.finish.loading()
			low = .17 * charge if charge < 1.0 else 0.0
			move.x = sin(now * 90.0) * 2.2 * charge if charge < 1.0 else 0.0
			glow = Color(1.0, .62, .25, charge)
		&"volley":
			# Il danse d'un pied sur l'autre au rythme des deux armes, liseré turquoise.
			var beat := now / Finisher.VOLLEY.gap * PI
			move = Vector2(sin(beat * .5) * 5.0, -absf(sin(beat)) * 3.0)
			low = .08
			glow = Color(CutIn.TEAL, .75 + .25 * sin(beat))
		&"verdict":
			low = .09
		&"":
			if world.tactic and world.duel_left > 0.0:
				low = .09
	var age := now - _kicked
	if age >= 0.0 and age < SETTLE:
		move += _kick * pow(1.0 - age / SETTLE, 2.0)
	var on := CutIn.running(world) != &""
	_since = -1.0 if not on else now if _since < 0.0 else _since
	var size := 1.0 + (GROW * smoothstep(0.0, .1, now - _since) if on else 0.0)
	return [move, low, glow, size]


## La lunette vient de se fermer : la carabine fume.
func lens_closed(world: World) -> bool:
	var on := world.finish.kind == &"scope" or world.finish.kind == &"echo"
	var closed := _scoped and not on
	_scoped = on
	return closed


func refresh(now: float) -> void:
	if _puffs:
		_puffs = _puffs.filter(func(p: Array) -> bool: return now - p[4] < p[5])
		queue_redraw()
	set_meta(&"now", now)


func _draw() -> void:
	var now: float = get_meta(&"now", 0.0)
	for p: Array in _puffs:
		var part := clampf((now - p[4]) / p[5], 0.0, 1.0)
		var eased := 1.0 - pow(1.0 - part, 3.0)
		var at: Vector2 = p[0] + (p[1] as Vector2) * eased
		var size: float = p[2] * (.55 + .85 * eased)
		draw_texture_rect(PUFF, Rect2(at - Vector2(size, size * .8), Vector2(size * 2.0, size * 1.6)), false, Color(p[3], (p[3] as Color).a * .85 * (1.0 - part * part)))
