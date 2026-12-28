class_name Dread
extends Node2D
## Vie basse : le décor perd ses couleurs et le bord de l'écran bat en rouge, au rythme du cœur.
## Seul le décor est touché : ennemis, annonces d'attaque et balles gardent leurs couleurs.

const BEAT := .85        # secondes entre deux battements
const RISE := 2.5        # par seconde
const DRAIN := """shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float amount = 0.0;
void fragment() {
	vec3 seen = texture(screen, SCREEN_UV).rgb;
	float grey = dot(seen, vec3(.299, .587, .114));
	COLOR = vec4(mix(seen, vec3(grey * .88), amount * .9), 1.0);
}"""
const RIM := """shader_type canvas_item;
render_mode unshaded;
uniform float amount = 0.0;
void fragment() {
	vec2 from = (UV - .5) * 2.0;
	float edge = smoothstep(.62, 1.35, length(from * vec2(1.0, .9)));
	COLOR = vec4(.78, .03, .07, edge * amount);
}"""

var still := false       # images fixes : pas de battement
var _level := 0.0
var _clock := -1.0
var _drain := ColorRect.new()
var _over := CanvasLayer.new()
var _rim := ColorRect.new()


func _ready() -> void:
	_drain.position = Vector2(-200.0, -900.0)
	_drain.size = Vector2(800.0, 2200.0)
	_drain.material = _shaded(DRAIN)
	add_child(_drain)
	_rim.material = _shaded(RIM)
	_rim.set_anchors_preset(Control.PRESET_FULL_RECT)
	for rect: ColorRect in [_drain, _rim]:
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.add_child(_rim)
	add_child(_over)
	_apply(0.0)


static func _shaded(code: String) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = code
	var made := ShaderMaterial.new()
	made.shader = shader
	return made


func amount() -> float:
	return _level


func reset() -> void:
	_level = 0.0
	_apply(0.0)


## `clock` : horloge de l'affichage.
func show_danger(on: bool, clock: float) -> void:
	var step := clampf(clock - _clock, 0.0, .1) if _clock >= 0.0 else 0.0
	_clock = clock
	_level = move_toward(_level, float(on), step * RISE)
	var phase := fposmod(clock, BEAT) / BEAT
	# Deux coups rapprochés, comme un cœur.
	var beat := 0.0 if still else maxf(exp(-phase * 14.0), .7 * exp(-absf(phase - .24) * 18.0))
	_apply(beat)


func _apply(beat: float) -> void:
	_drain.visible = _level > 0.0      # éteint, il ne coûte rien
	_over.visible = _level > 0.0 and is_visible_in_tree()
	if _level > 0.0:
		(_drain.material as ShaderMaterial).set_shader_parameter(&"amount", _level)
		(_rim.material as ShaderMaterial).set_shader_parameter(&"amount", _level * (.24 + .30 * beat))


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		_over.visible = _level > 0.0 and is_visible_in_tree()
