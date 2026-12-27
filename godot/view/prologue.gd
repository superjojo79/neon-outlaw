class_name Prologue
extends CanvasLayer
## Prologue en bande dessinée : images peintes, mouvement de caméra, texte.
## Un toucher passe à la case suivante, « Passer » (ou Retour) ferme tout.
## Avec « Images fixes » : image entière, sans mouvement ni effets.

signal finished

const COVER := preload("res://assets/vesper.webp")
const DARK := Color("0a0610")
const CREAM := Color("ffeed6")
const FADE := .6
const LAST_FADE := 1.6
const CAPTION := 110.0      # hauteur réservée au texte sous l'image

## Caméra : [instant, zoom, centre x, centre y] ; zoom 1 = image couvrant le cadre.
## Textes : [texte, début, fin]. Lueurs, en pixels de la planche d'origine (largeur
## `wide`) : [x, y, rayon x, rayon y, couleur, force, amplitude, rythme].
const PANELS := [
	{image = "01-maison", cue = "maison", time = 8.0, camera = [[0, 1.0, .5, .52], [8, 1.09, .5, .52]],
		text = [["Avant, il y avait cette maison.", 1.2, 99]], dust = 30},
	{image = "02-famille", cue = "maison", time = 8.5, camera = [[0, 1.95, .33, .45], [2, 1.95, .34, .45], [4.6, 1.6, .55, .47], [8.5, 1.02, .5, .5]],
		text = [["Et il y avait\nClara et June.", 1.8, 99]], dust = 30,
		glow = [[390, 398, 55, 65, Color(.31, .98, .92), .35, .25, 2.6], [690, 330, 230, 260, Color(1, .67, .35), .12, .06, .8]]},
	{image = "03-refus", cue = "refus", time = 10.0, camera = [[0, 1.0, .5, .5], [10, 1.06, .5, .5]],
		text = [["Ici, le Syndicat possède l’eau,\nle rail et la lumière.", .8, 4.8], ["Le Baron voulait ceux de cette ville.\nVesper a dit non.", 4.8, 99]], dust = 14},
	{image = "04-trahison", cue = "trahison", time = 8.5, camera = [[0, 1.55, .24, .36], [2.4, 1.55, .24, .36], [6.6, 1.0, .5, .5]],
		text = [["Cette nuit-là,\nCole a ouvert la porte.", 5.2, 99]], dust = 14},
	{image = "05-incendie", cue = "incendie", time = 8.0, camera = [[0, 1.0, .55, .46], [8, 1.09, .55, .46]],
		text = [["Le Syndicat\nlui a tout pris.", 1.2, 99]], embers = 60, haze = 1.0,
		glow = [[360, 620, 300, 260, Color(1, .55, .16), .16, .1, 10.0]]},
	{image = "06-flammes", cue = "incendie", time = 7.0, camera = [[0, 1.0, .5, .45], [1.2, 1.0, .5, .45], [6, 2.05, .39, .57]],
		text = [["Il est entré dans les flammes.", 1.0, 6.2]], embers = 90, haze = 1.0, collapse = true, shake = 4.6,
		glow = [[265, 760, 150, 230, Color(1, .6, .16), .22, .12, 11.0], [373, 657, 45, 50, Color(.31, .98, .92), .3, .25, 17.0]]},
	{image = "07-ruines", cue = "ruines", time = 9.5, camera = [[0, 1.02, .55, .48], [1.5, 1.02, .55, .48], [7.5, 1.28, .53, .55]],
		text = [["Il n’en a ramené qu’un foulard.", .8, 4.6], ["Laissé pour mort.\nLe Syndicat est revenu le chercher.", 4.6, 99]], dust = 30},
	{image = "08-table", cue = "syndicat", wide = 864.0, time = 8.5, camera = [[0, 1.55, .44, .603], [2.2, 1.55, .44, .603], [6.8, 1.0, .523, .5]],
		text = [["Le docteur Sloane\nen a fait son premier soldat.", 3.0, 99]],
		glow = [[380, 695, 60, 60, Color(.3, .95, 1), .25, .25, 5.0]]},
	{image = "09-evasion", cue = "syndicat", time = 8.5, camera = [[0, 1.55, .45, .68], [1.6, 1.55, .45, .68], [7, 1.0, .5, .5]],
		text = [["À moitié terminé,\nil s’est évadé.", 2.0, 99]], dust = 50,
		glow = [[440, 420, 240, 130, Color(1, .2, .16), .08, .1, 4.0], [478, 960, 55, 60, Color(.31, .86, 1), .2, .3, 23.0]]},
	{image = "10-camp", cue = "camp", time = 8.5, camera = [[0, 1.75, .56, .47], [1.4, 1.75, .56, .47], [6.8, 1.0, .56, .5]],
		text = [["Un vieil homme lui a réappris\nà se battre.", 2.2, 99]], dust = 25,
		glow = [[356, 810, 110, 80, Color(1, .55, .16), .22, .12, 11.0], [266, 447, 16, 10, Color(.27, 1, .94), .65, .25, 4.0]]},
	{image = "11-crepuscule", cue = "crepuscule", time = 7.0, camera = [[0, 2.1, .78, .8], [1.4, 2.1, .76, .79], [4.2, 1.0, .5, .5], [5, 1.0, .5, .5], [7, 1.45, .47, .36]],
		text = [], embers = 30,
		glow = [[390, 430, 290, 260, Color(1, .47, .16), .14, .06, 1.3], [349, 450, 24, 13, Color(.27, 1, .94), .7, .2, 5.0], [620, 1128, 38, 30, Color(1, .59, .2), .6, .3, 11.0]]},
	{cue = "nom", time = 5.5, text = [["Il lui reste un nom : Cole.", 2.0, 99]]},
]

const HAZE := "shader_type canvas_item;
uniform float strength = 0.0;
// COLOR arrive dans fragment() déjà multipliée par la texture : garder le fondu à part.
varying vec4 tint;
void vertex() {
	tint = COLOR;
}
void fragment() {
	vec4 base = texture(TEXTURE, UV);
	float fire = smoothstep(.75, .9, base.r) * smoothstep(.25, .45, base.g) * (1.0 - smoothstep(.5, .65, base.b));
	vec2 wave = vec2(sin(UV.y * 110.0 + TIME * 11.0), sin(UV.x * 80.0 + TIME * 9.0)) * .004;
	COLOR = texture(TEXTURE, UV + wave * fire * strength) * tint;
}"

var panels: Array
var index := -1
var still := false
var _music := true
var _effects := true
var _voice: AudioStreamPlayer     # l'ambiance en cours
var _cue := ""
var _held := false
var _root := Control.new()
var _pages := Control.new()
var _skip := Button.new()
var _serif := SystemFont.new()
var _page: Dictionary = {}     # nœuds de la case affichée
var _t := 0.0
var _inset := Vector2.ZERO
var _over := false


## `story` : les cases à jouer, le prologue par défaut, sinon une scène de `Scenes`.
func _init(fixed := false, inset := Vector2.ZERO, music := true, effects := true, story: Array = PANELS) -> void:
	panels = story
	_music = music
	_effects = effects
	still = fixed
	_inset = inset
	layer = 10
	_serif.font_names = PackedStringArray(["Georgia", "Noto Serif", "serif"])
	_serif.font_weight = 700


func _ready() -> void:
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.gui_input.connect(_on_input)
	add_child(_root)
	_pages.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pages.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_pages)
	_skip.text = "Passer"
	_skip.focus_mode = Control.FOCUS_NONE
	_skip.add_theme_font_size_override(&"font_size", 15)
	_skip.add_theme_color_override(&"font_color", CREAM)
	for state: StringName in [&"normal", &"hover", &"pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color(DARK, .66)
		style.set_corner_radius_all(3)
		_skip.add_theme_stylebox_override(state, style)
	_skip.pressed.connect(skip)
	_root.add_child(_skip)
	_skip.size = Vector2(88, 54)
	_skip.position = Vector2(_root.size.x - 96.0, 8.0 + _inset.x)
	advance()


## Case suivante ; après la dernière, le prologue se ferme.
func advance() -> void:
	if _over:
		return
	if index + 1 >= panels.size():
		skip()
		return
	index += 1
	var old: Control = _page.get("node")
	_page = _build(panels[index])
	_t = 0.0
	_animate()
	_score(panels[index])
	var node: Control = _page.node
	if old:
		node.modulate.a = 0.0
		var tween := node.create_tween()
		tween.tween_property(node, "modulate:a", 1.0, LAST_FADE if index == panels.size() - 1 else FADE)
		tween.tween_callback(old.queue_free)
	# La case suivante se charge pendant que celle-ci est à l'écran.
	if index + 1 < panels.size() and panels[index + 1].has("image"):
		ResourceLoader.load_threaded_request(_path(panels[index + 1]))


func skip() -> void:
	if _over:
		return
	_over = true
	_release(1.2)
	finished.emit()
	queue_free()


## Arrière-plan ou appel : le son s'arrête et reprend au même endroit.
func hold(on: bool) -> void:
	_held = on
	for child: Node in get_children():
		if child is AudioStreamPlayer:
			child.stream_paused = on


## Le joueur avance au toucher : la musique suit les cases, pas une durée fixe.
## Une ambiance continue tant que les cases la partagent, sinon fondu.
func _score(panel: Dictionary) -> void:
	if not _music or panel.cue == _cue:
		return
	_release(.8)
	_cue = panel.cue
	_voice = _player(_cue, &"Musique")
	_voice.volume_linear = 0.0
	_voice.play()
	_voice.create_tween().tween_property(_voice, "volume_linear", 1.0, .3)


func _player(sound: String, bus: StringName) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = load("res://assets/prologue/son/%s.ogg" % sound)
	player.bus = bus
	add_child(player)
	player.stream_paused = _held
	return player


## Fait taire l'ambiance en douceur ; à la fermeture elle survit au prologue.
func _release(seconds: float) -> void:
	if not is_instance_valid(_voice):
		return
	if _over and get_parent():
		_voice.reparent(get_parent())
	var tween := _voice.create_tween()
	tween.tween_property(_voice, "volume_linear", 0.0, seconds)
	tween.tween_callback(_voice.queue_free)
	_voice = null


static func _path(panel: Dictionary) -> String:
	return "res://assets/%s/%s.webp" % [panel.get("folder", "prologue"), panel.image]


func _on_input(event: InputEvent) -> void:
	# Un doigt arrive aussi comme un clic : un seul des deux compte.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and _t > panels[index].get("guard", .4):
		advance()


func _process(delta: float) -> void:
	if _over or _held or _page.is_empty():
		return
	var before := _t
	_t += minf(delta, .1)
	_animate()
	var panel: Dictionary = panels[index]
	if _effects and panel.has("collapse") and before < panel.shake and _t >= panel.shake:
		var crash := _player("effondrement", &"Effets")
		crash.finished.connect(crash.queue_free)
		crash.play()
	if _t >= panels[index].time:
		advance()


func _build(panel: Dictionary) -> Dictionary:
	var size := _root.size
	var node := Control.new()
	node.size = size
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pages.add_child(node)
	var back := ColorRect.new()
	back.color = DARK
	back.size = size
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.add_child(back)
	var built := {node = node, glows = [], labels = []}
	var cover := not panel.has("image")
	var height := size.y if cover else minf(size.x * 16.0 / 9.0, size.y - CAPTION - _inset.x - _inset.y)
	var top := 0.0 if cover else maxf(_inset.x, (size.y - height - CAPTION) / 2.0)
	var frame := Control.new()
	frame.position = Vector2(0, top)
	frame.size = Vector2(size.x, height)
	frame.clip_contents = true
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.add_child(frame)
	built.frame = frame
	if cover:
		var picture := TextureRect.new()
		picture.texture = COVER
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		picture.size = frame.size
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(picture)
		_shade(node, Rect2(0, size.y - 220.0, size.x, 220.0), [Color(DARK, 0), Color(DARK, .9)])
	else:
		var sprite := Sprite2D.new()
		var path := _path(panel)
		sprite.texture = ResourceLoader.load_threaded_get(path) if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE else load(path)
		sprite.centered = false
		frame.add_child(sprite)
		built.sprite = sprite
		# La retouche animée reste en images fixes : c'est elle qui dessine le faisceau.
		if panel.has("fx"):
			sprite.material = _material(panel.fx)
			sprite.material.set_shader_parameter(&"motion", 0.0 if still else 1.0)
		if not still:
			for spot: Array in panel.get("smoke", []):
				sprite.add_child(_smoke(Vector2(spot[0], spot[1]) * (sprite.texture.get_width() / 756.0)))
			if panel.has("haze"):
				var material := _material(HAZE)
				material.set_shader_parameter(&"strength", panel.haze)
				sprite.material = material
			var scale: float = sprite.texture.get_width() / panel.get("wide", 756.0)
			for data: Array in panel.get("glow", []):
				var glow := _glow(data[4])
				glow.position = Vector2(data[0], data[1]) * scale
				glow.scale = Vector2(data[2], data[3]) * scale * 2.0 / 64.0
				sprite.add_child(glow)
				built.glows.append([glow, data])
		_shade(node, Rect2(0, top, size.x, 36), [DARK, Color(DARK, 0)])
		_shade(node, Rect2(0, top + height - 36.0, size.x, 36), [Color(DARK, 0), DARK])
		if not still:
			if panel.has("embers"):
				node.add_child(_particles(panel.embers, Rect2(0, top, size.x, height), Color(1, .66, .25), Vector2(8, -70)))
			if panel.has("dust"):
				node.add_child(_particles(panel.dust, Rect2(0, top, size.x, height), Color(1, .88, .7, .6), Vector2(16, -3)))
	for data: Array in panel.text:
		var label := Label.new()
		label.text = data[0]
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_font_override(&"font", _serif)
		label.add_theme_font_size_override(&"font_size", 18)
		label.add_theme_color_override(&"font_color", CREAM)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.position = Vector2(16, size.y - _inset.y - CAPTION if cover else top + height + 4.0)
		label.size = Vector2(size.x - 32.0, CAPTION - 16.0)
		label.modulate.a = 0.0
		node.add_child(label)
		built.labels.append([label, data[1], data[2]])
	if panel.has("collapse") and not still:
		var flash := ColorRect.new()
		flash.size = size
		flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
		flash.color = Color.TRANSPARENT
		node.add_child(flash)
		built.flash = flash
	return built


## Position de la caméra et opacité des textes à l'instant `_t`.
func _animate() -> void:
	var panel: Dictionary = panels[index]
	for data: Array in _page.labels:
		data[0].modulate.a = clampf(minf(_t - data[1], data[2] - _t), 0.0, 1.0)
	if not _page.has("sprite"):
		return
	var view := _camera(panel.camera, _t)
	if still:
		view = [1.0, .5, .5]
	var sprite: Sprite2D = _page.sprite
	var frame: Vector2 = _page.frame.size
	var picture := sprite.texture.get_size()
	var scale: float = maxf(frame.x / picture.x, frame.y / picture.y) * view[0]
	var seen := frame / scale
	var corner := (Vector2(view[1], view[2]) * picture - seen / 2.0).clamp(Vector2.ZERO, (picture - seen).max(Vector2.ZERO))
	sprite.scale = Vector2(scale, scale)
	sprite.position = -corner * scale
	if panel.has("fx"):
		sprite.material.set_shader_parameter(&"t", _t)
	if not still and panel.has("shake") and _t > panel.shake:
		var force := clampf(_t - panel.shake, 0.0, 1.0) * 3.0
		sprite.position += Vector2(sin(_t * 47.0), sin(_t * 61.0)) * force
	for data: Array in _page.glows:
		var it: Array = data[1]
		data[0].modulate.a = clampf(it[5] + it[6] * sin(_t * it[7]), 0.0, 1.0)
	if _page.has("flash"):
		var bright := smoothstep(5.9, 6.25, _t)
		var dark := smoothstep(6.35, 7.0, _t)
		_page.flash.color = Color(Color(1, .84, .59).lerp(DARK, dark), bright)


static func _camera(keys: Array, t: float) -> Array:
	var before: Array = keys[0]
	for key: Array in keys:
		if t <= key[0]:
			var k := 0.0 if key[0] == before[0] else smoothstep(0.0, 1.0, (t - before[0]) / float(key[0] - before[0]))
			return [lerpf(before[1], key[1], k), lerpf(before[2], key[2], k), lerpf(before[3], key[3], k)]
		before = key
	return [before[1], before[2], before[3]]


func _material(code: String) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = code
	return material


## Filet de fumée qui monte, en pixels de l'image.
func _smoke(at: Vector2) -> CPUParticles2D:
	var smoke := CPUParticles2D.new()
	smoke.position = at
	smoke.amount = 14
	smoke.lifetime = 3.2
	smoke.preprocess = 3.2
	smoke.direction = Vector2.UP
	smoke.spread = 14.0
	smoke.gravity = Vector2.ZERO
	smoke.initial_velocity_min = 36.0
	smoke.initial_velocity_max = 70.0
	smoke.texture = _glow(Color.WHITE).texture
	smoke.scale_amount_min = .5
	smoke.scale_amount_max = 1.1
	smoke.color = Color(.93, .9, .86, .16)
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, .2, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color(1, 1, 1, 0)])
	smoke.color_ramp = fade
	return smoke


func _shade(parent: Control, box: Rect2, colors: Array) -> void:
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 1.0])
	ramp.colors = PackedColorArray(colors)
	var texture := GradientTexture2D.new()
	texture.gradient = ramp
	texture.fill_to = Vector2(0, 1)
	texture.width = 4
	var rect := TextureRect.new()
	rect.texture = texture
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.position = box.position
	rect.size = box.size
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)


func _glow(color: Color) -> Sprite2D:
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, .45, 1.0])
	ramp.colors = PackedColorArray([color, Color(color, .35), Color(color, 0)])
	var texture := GradientTexture2D.new()
	texture.gradient = ramp
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(.5, .5)
	texture.fill_to = Vector2(1, .5)
	var glow := Sprite2D.new()
	glow.texture = texture
	var material := CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = material
	return glow


func _particles(amount: int, box: Rect2, color: Color, way: Vector2) -> CPUParticles2D:
	var particles := CPUParticles2D.new()
	particles.amount = amount
	particles.lifetime = 4.0
	particles.preprocess = 4.0
	particles.position = box.get_center()
	particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	particles.emission_rect_extents = box.size * Vector2(.5, .42)
	particles.direction = way.normalized()
	particles.spread = 25.0
	particles.gravity = Vector2.ZERO
	particles.initial_velocity_min = way.length() * .5
	particles.initial_velocity_max = way.length() * 1.3
	particles.texture = _glow(Color.WHITE).texture      # sans texture : des carrés
	particles.scale_amount_min = .03      # la pastille mesure 64 unités
	particles.scale_amount_max = .075
	particles.color = color
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, .25, .75, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	particles.color_ramp = fade
	return particles
