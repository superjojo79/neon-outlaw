class_name Curtain
extends CanvasLayer
## Entrée et sortie de niveau, communes à tous les lieux : carton d'ouverture, bandeau de
## victoire ou de défaite, fondus entre les pages. Un toucher passe au plus vite à la suite.
## Durées en secondes.

## Entrée : noir et titre, puis le décor se découvre ; le combat part à `go`.
const ENTRY := {go = 1.15, length = 1.55}
## Sortie : on laisse tomber le dernier (`wait`), bandeau (`hold`), fondu au noir (`dark`).
const EXIT := {won = .9, lost = .75, hold = 1.25, dark = .35, guard = .5}
const DIP := .28            # ouverture depuis le noir après un changement de page
const NIGHT := Color("0b0712")

var mode := &""             # &"entry", &"exit", &"dip" ou rien
var t := 0.0
var _then := Callable()
var _wait := 0.0
var _face := Face.new()


class Face extends Control:
	var dark := 0.0         # voile plein
	var band := 0.0         # bandeau du milieu
	var ink := 0.0          # texte
	var brow := ""
	var words := ""
	var color := Color.WHITE
	var serif := SystemFont.new()

	func _draw() -> void:
		if dark > 0.0:
			draw_rect(Rect2(Vector2.ZERO, size), Color(NIGHT, dark))
		if band > 0.0:
			var mid := size.y * .40
			draw_rect(Rect2(0.0, 0.0, size.x, size.y), Color(NIGHT, .28 * band))
			draw_rect(Rect2(0.0, mid - 62.0 * band, size.x, 124.0 * band), Color(NIGHT, .82 * band))
			for edge: float in [-62.0, 62.0]:
				draw_line(Vector2(size.x * .5 * (1.0 - band), mid + edge * band), Vector2(size.x * .5 * (1.0 + band), mid + edge * band), Color(color, band), 2.0, true)
		if ink <= 0.0:
			return
		var y := size.y * .40
		draw_string(get_theme_default_font(), Vector2(0.0, y - 20.0), brow, HORIZONTAL_ALIGNMENT_CENTER, size.x, 13, Color(color, ink))
		var big := 34
		while big > 18 and serif.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1.0, big).x > size.x - 32.0:
			big -= 2
		draw_string(serif, Vector2(0.0, y + 24.0), words, HORIZONTAL_ALIGNMENT_CENTER, size.x, big, Color(Color("fff0d6"), ink))


func _ready() -> void:
	layer = 20
	_face.serif.font_names = PackedStringArray(["Georgia", "Noto Serif", "serif"])
	_face.serif.font_weight = 800
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_face)
	_stop()


## Vrai tant que le combat doit attendre.
func holding() -> bool:
	return mode == &"entry" and t < ENTRY.go


func busy() -> bool:
	return mode == &"entry" or mode == &"exit"


func entry(brow: String, title: String) -> void:
	_start(&"entry", brow, title, Color("ffba78"))


## `then` change la page, sous le noir.
func exit(won: bool, brow: String, title: String, then: Callable) -> void:
	_start(&"exit", brow, title, Color("72f9d2") if won else Color("ff6a4d"))
	_wait = EXIT.won if won else EXIT.lost
	_then = then
	_paint()


func dip() -> void:
	if not busy():
		_start(&"dip", "", "", Color.WHITE)


## Abandonne sans rien appeler : pause, retour au menu.
func drop() -> void:
	_then = Callable()
	_stop()


## Toucher ou retour : l'entrée s'ouvre tout de suite, la sortie va à la page.
func skip() -> void:
	if mode == &"entry" and t < ENTRY.go:
		t = ENTRY.go
		_paint()
	elif mode == &"exit" and t >= EXIT.guard:
		_leave()


func _start(which: StringName, brow: String, title: String, color: Color) -> void:
	mode = which
	t = 0.0
	_face.brow = brow.to_upper()
	_face.words = title
	_face.color = color
	visible = true
	set_process(true)
	_paint()


func _stop() -> void:
	mode = &""
	visible = false
	set_process(false)


func _leave() -> void:
	var then := _then
	_then = Callable()
	mode = &""
	if then.is_valid():
		then.call()
	dip()


func _process(delta: float) -> void:
	# Une image bloquée (chargement) ne doit pas avaler le carton.
	t += minf(delta, .05)
	match mode:
		&"entry" when t >= ENTRY.length: _stop()
		&"dip" when t >= DIP: _stop()
		&"exit" when t >= _wait + EXIT.hold + EXIT.dark: _leave()
	_paint()


func _paint() -> void:
	_face.dark = 0.0
	_face.band = 0.0
	_face.ink = 0.0
	match mode:
		&"entry":
			var open := smoothstep(ENTRY.go - .25, ENTRY.length, t)
			_face.dark = 1.0 - open
			_face.ink = smoothstep(0.0, .2, t) * (1.0 - smoothstep(ENTRY.go, ENTRY.length, t))
		&"exit":
			var shown := t - _wait
			_face.band = smoothstep(0.0, .22, shown)
			_face.ink = smoothstep(.08, .3, shown) * (1.0 - smoothstep(EXIT.hold, EXIT.hold + EXIT.dark, shown))
			_face.dark = smoothstep(EXIT.hold, EXIT.hold + EXIT.dark, shown)
		&"dip":
			_face.dark = 1.0 - smoothstep(0.0, DIP, t)
	_face.queue_redraw()


## Avant les boutons et le terrain : rien ne passe au travers pendant une entrée ou une sortie.
func _input(event: InputEvent) -> void:
	if not busy() or not (event is InputEventScreenTouch or event is InputEventScreenDrag or event is InputEventMouseButton):
		return
	# L'entrée finit de s'effacer pendant le combat : le doigt y passe déjà.
	if mode == &"entry" and t >= ENTRY.go:
		return
	get_viewport().set_input_as_handled()
	if (event is InputEventScreenTouch or event is InputEventMouseButton) and event.pressed:
		skip()
