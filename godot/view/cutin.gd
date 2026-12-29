class_name CutIn
extends Node2D
## Entrée en scène d'une attaque spéciale : une vignette peinte de Vesper traverse l'écran avec son nom.
## Elle ne prend aucun toucher et ne change rien à la partie : ni durée, ni dégâts, ni réactivité.

const ART := {
	&"revolver": preload("res://assets/speciaux/revolver.webp"),
	&"dual": preload("res://assets/speciaux/dual.webp"),
	&"shotgun": preload("res://assets/speciaux/shotgun.webp"),
	&"carbine": preload("res://assets/speciaux/carbine.webp"),
}
const TEAL := Color("76ffd8")
const WIDE := 400.0
const TALL := 130.0
const SKEW := 22.0           # pente des côtés du bandeau
const IN := .09
const OUT := .14
const LIFE := .62
## Hauteur du bandeau, en part de l'écran : dans le ciel ; sous le verre pour la lunette.
const AT := .29
const AT_SCOPE := .78

var still := false           # animations réduites : pas de glissement
var _weapon := &""
var _age := LIFE
var _last := &""


## L'attaque que Vesper exécute, ou rien. Le Verdict commence par le choix des cibles.
static func running(world: World) -> StringName:
	if not world.tactic or world.phase != &"playing":
		return &""
	match world.finish.kind:
		&"scope": return &"carbine"
		&"volley": return &"dual"
		&"breath": return &"shotgun"
		&"verdict": return &"revolver"
		&"": return &"revolver" if world.duel_left > 0.0 else &""
	return &""


func show_world(world: World, delta: float) -> void:
	var now := running(world)
	if now and now != _last:
		_weapon = now
		_age = 0.0
		queue_redraw()
	_last = now
	if _age < LIFE:
		_age += delta
		queue_redraw()


func _draw() -> void:
	if _age >= LIFE:
		return
	var screen := get_viewport_rect().size
	var come := 1.0 - pow(1.0 - clampf(_age / IN, 0.0, 1.0), 3.0)
	var go := pow(clampf((_age - (LIFE - OUT)) / OUT, 0.0, 1.0), 2.0)
	var alpha := 1.0 - go
	var slide := 0.0 if still else -WIDE * (1.0 - come) + WIDE * go
	var top := screen.y * (AT_SCOPE if _weapon == &"carbine" else AT) - TALL / 2.0
	var shape := PackedVector2Array([Vector2(slide - 8.0, top + SKEW), Vector2(slide + WIDE + 8.0, top), Vector2(slide + WIDE + 8.0, top + TALL), Vector2(slide - 8.0, top + TALL + SKEW)])
	# La peinture dérive un peu dans son cadre, pour ne pas paraître collée.
	var drift := 0.0 if still else .04 * (_age / LIFE)
	var uv := PackedVector2Array([Vector2(.04 - drift, 0), Vector2(1.0 - drift, 0), Vector2(1.0 - drift, 1), Vector2(.04 - drift, 1)])
	draw_colored_polygon(shape, Color(1, 1, 1, alpha), uv, ART[_weapon])
	for edge: Array in [[shape[0], shape[1]], [shape[3], shape[2]]]:
		draw_line(edge[0], edge[1], Color(.05, .02, .09, alpha), 7.0, true)
		draw_line(edge[0], edge[1], Color(TEAL, alpha), 2.0, true)
	var font := ThemeDB.fallback_font
	var title: String = Finisher.NAMES[_weapon]
	var at := Vector2(slide * 1.4 + 14.0, top + TALL + SKEW - 14.0)
	draw_string_outline(font, at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, 9, Color(.05, .02, .09, alpha))
	draw_string(font, at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(TEAL, alpha))
