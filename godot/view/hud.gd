class_name Hud
extends CanvasLayer
## Vie, score, mesures de fluidité et panneaux de début, de pause et de fin.

signal play
signal toggled(name: StringName)
signal changed(key: StringName)      # réglage à inverser
signal turned      # niveau suivant
signal left        # retour au menu
signal halted      # bouton pause
signal tried(what: StringName)      # essai : arme, rang ou ennemi suivant

const TEAL := Color("76ffd8")
const PINK := Color("fa728d")

var measuring := true
var _root := Control.new()
var _life := ProgressBar.new()
var _status := Label.new()
var _score := Label.new()
var _stats := Label.new()
var _panel := PanelContainer.new()
var _title := Label.new()
var _text := Label.new()
var _action := Button.new()
var _more := Button.new()       # montre ou cache toutes les commandes
var _long := ""
var _short := ""
var _scroll := ScrollContainer.new()
var _body := VBoxContainer.new()
var _rows := VBoxContainer.new()
var _level := Button.new()
var controls := Controls.new()
var cutin := CutIn.new()      # entrée en scène des attaques spéciales
var _trials := {}
var _choices := {}
var _guard := ProgressBar.new()
var _rival := ProgressBar.new()
var _name := Label.new()
var pace := Pace.new()
var _refresh := 0.0
var _rate: Button
var _tools: Array[Button] = []
var _hold := Button.new()
var _place_name := Label.new()
var _gun := Label.new()
var _chain := Label.new()
var _duel := Label.new()


func _ready() -> void:
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_life.show_percentage = false
	_life.position = Vector2(14, 14)
	_life.custom_minimum_size = Vector2(150, 10)
	_life.add_theme_stylebox_override(&"background", _box(Color("10141fcc"), 5, Color("3a6b6b")))
	_life.add_theme_stylebox_override(&"fill", _box(TEAL, 5))
	_place(_life)
	for bar: ProgressBar in [_guard, _rival]:
		bar.show_percentage = false
		bar.hide()
	_guard.position = Vector2(14, 7)
	_guard.custom_minimum_size = Vector2(150, 5)
	_guard.add_theme_stylebox_override(&"background", _box(Color("10141f99"), 2))
	_guard.add_theme_stylebox_override(&"fill", _box(Color("6fb8ff"), 2))
	_place(_guard)
	_rival.position = Vector2(80, 192)
	_rival.custom_minimum_size = Vector2(240, 8)
	_rival.add_theme_stylebox_override(&"background", _box(Color("10141fcc"), 4, Color("6b3a4a")))
	_rival.add_theme_stylebox_override(&"fill", _box(Color("ff8f6a"), 4))
	_place(_rival)
	_label(_name, Vector2(80, 173), 12, Color("ffd9a0"))
	_place(controls)
	_root.add_child(cutin)
	_label(_status, Vector2(14, 26), 13, Color("cfeee6"))
	_label(_score, Vector2(172, 9), 20, Color.WHITE)
	_score.size = Vector2(150, 26)
	_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label(_chain, Vector2(172, 34), 15, Color("ffd9a0"))
	_chain.size = Vector2(150, 20)
	_chain.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label(_place_name, Vector2(14, 44), 13, Color("ffd9a0"))
	_label(_gun, Vector2(14, 62), 13, Color("a9d8d0"))
	_label(_duel, Vector2(0, 128), 19, Color("ffcc66"))
	_duel.size = Vector2(400, 50)
	_duel.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hold.text = "II"
	_hold.focus_mode = Control.FOCUS_NONE
	_hold.add_theme_font_size_override(&"font_size", 18)
	for state: StringName in [&"normal", &"hover", &"pressed"]:
		_hold.add_theme_stylebox_override(state, _box(Color("10141f99"), 8, Color("3a6b6b")))
	_hold.position = Vector2(334, 8)
	_hold.custom_minimum_size = Vector2(54, 54)
	_hold.pressed.connect(func() -> void: halted.emit())
	_place(_hold)
	_label(_stats, Vector2(14, 128), 10, Color("ffd9a0"))
	var x := 388.0
	for item: Array in [["LUM", &"light"], ["IPS", &"stats"], ["60 Hz", &"rate"]]:
		var button := Button.new()
		button.text = item[0]
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override(&"font_size", 10)
		button.add_theme_stylebox_override(&"normal", _box(Color("10141f99"), 6, Color("3a6b6b")))
		var width := 54.0
		x -= width
		button.position = Vector2(x, 68)
		x -= 5.0
		button.custom_minimum_size = Vector2(width, 54)
		if item[1] == &"rate":
			_rate = button
		button.pressed.connect(func() -> void: toggled.emit(item[1]))
		_tools.append(button)
		_place(button)
	_build_panel()


func _place(node: Control) -> void:
	_root.add_child(node)


func _box(color: Color, radius: int, border := Color.TRANSPARENT) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	if border.a > 0.0:
		style.border_color = border
		style.set_border_width_all(1)
	return style


func _label(label: Label, at: Vector2, size: int, color: Color) -> void:
	label.position = at
	label.add_theme_font_size_override(&"font_size", size)
	label.add_theme_color_override(&"font_color", color)
	label.add_theme_color_override(&"font_outline_color", Color("0a0c14"))
	label.add_theme_constant_override(&"outline_size", 4)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(label)


func _build_panel() -> void:
	var style := _box(Color("0c111ce8"), 14, Color("4bb3a4"))
	style.set_content_margin_all(24)
	_panel.add_theme_stylebox_override(&"panel", style)
	_panel.custom_minimum_size = Vector2(300, 0)
	# Titre et bouton d'action restent visibles ; tout le reste défile s'il est trop haut.
	var stack := _body
	for box: VBoxContainer in [_rows, stack]:
		box.add_theme_constant_override(&"separation", 8)
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_panel.add_child(_rows)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.scroll_deadzone = 8
	_scroll.custom_minimum_size.x = 252.0
	for label: Label in [_title, _text]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		# Sans largeur minimale, un texte à la ligne réclame une hauteur démesurée.
		label.custom_minimum_size.x = 252.0
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		(_rows if label == _title else stack).add_child(label)
	_rows.add_child(_scroll)
	_scroll.add_child(stack)
	_title.add_theme_font_size_override(&"font_size", 25)
	_title.add_theme_color_override(&"font_color", TEAL)
	_text.add_theme_font_size_override(&"font_size", 15)
	_action.custom_minimum_size = Vector2(0, 54)
	_action.focus_mode = Control.FOCUS_NONE
	_action.add_theme_font_size_override(&"font_size", 18)
	_action.add_theme_color_override(&"font_color", Color("07201c"))
	_action.add_theme_stylebox_override(&"normal", _box(TEAL, 10))
	_action.add_theme_stylebox_override(&"hover", _box(TEAL.lightened(.1), 10))
	_action.add_theme_color_override(&"font_hover_color", Color("07201c"))
	_action.add_theme_stylebox_override(&"pressed", _box(TEAL.darkened(.2), 10))
	_action.pressed.connect(func() -> void: play.emit())
	_rows.add_child(_action)
	for node: Control in [_rows, stack]:
		node.minimum_size_changed.connect(_settle)
	_root.resized.connect(_settle)
	var more := _plain(1.0)
	more.pressed.connect(func() -> void: _explain(_text.text == _short))
	_more = more
	stack.add_child(more)
	_level.custom_minimum_size = Vector2(0, 54)
	_level.focus_mode = Control.FOCUS_NONE
	_level.mouse_filter = Control.MOUSE_FILTER_PASS
	_level.add_theme_font_size_override(&"font_size", 14)
	_level.add_theme_stylebox_override(&"normal", _box(Color("10141f99"), 10, Color("3a6b6b")))
	for state: StringName in [&"hover", &"pressed"]:
		_level.add_theme_stylebox_override(state, _box(Color("1c2a38"), 10, Color("3a6b6b")))
	_level.pressed.connect(func() -> void: turned.emit())
	stack.add_child(_level)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	for item: Array in [[&"weapon", 1.5], [&"rank", 1.0]]:
		row.add_child(_trial(item[0], item[1]))
	stack.add_child(row)
	stack.add_child(_trial(&"foe", 1.0))
	stack.add_child(_trial(&"arena", 1.0))
	stack.add_child(_trial(&"night", 1.0))
	stack.add_child(_trial(&"baron", 1.0))
	var rules := HBoxContainer.new()
	rules.add_theme_constant_override(&"separation", 8)
	for what: StringName in [&"on_fall", &"on_swap", &"touch"]:
		var rule := _trial(what, 1.0)
		rule.add_theme_font_size_override(&"font_size", 11)
		rules.add_child(rule)
	stack.add_child(rules)
	var trials := HBoxContainer.new()
	trials.add_theme_constant_override(&"separation", 8)
	for what: StringName in [&"gatling", &"gauge"]:
		var option := _trial(what, 1.0)
		option.add_theme_font_size_override(&"font_size", 11)
		trials.add_child(option)
	stack.add_child(trials)
	var choices := HBoxContainer.new()
	choices.add_theme_constant_override(&"separation", 8)
	for key: StringName in [&"music", &"effects", &"haptics"]:
		var button := _plain(1.0)
		button.pressed.connect(func() -> void: changed.emit(key))
		_choices[key] = button
		choices.add_child(button)
	stack.add_child(choices)
	var back := _plain(1.0)
	back.text = "Menu principal"
	back.pressed.connect(func() -> void: left.emit())
	stack.add_child(back)
	var middle := CenterContainer.new()
	middle.set_anchors_preset(Control.PRESET_FULL_RECT)
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	middle.add_child(_panel)
	_place(middle)


func _plain(share: float) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(0, 54)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.size_flags_stretch_ratio = share
	button.clip_text = true
	button.mouse_filter = Control.MOUSE_FILTER_PASS      # le doigt posé dessus peut faire défiler
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override(&"font_size", 12)
	for state: StringName in [&"normal", &"hover", &"pressed"]:
		button.add_theme_stylebox_override(state, _box(Color("1c2a38") if state != &"normal" else Color("10141f99"), 10, Color("6b5a3a")))
	return button


func _trial(what: StringName, share: float) -> Button:
	var button := _plain(share)
	button.pressed.connect(func() -> void: tried.emit(what))
	_trials[what] = button
	return button


## Textes des boutons d'essai.
func show_trials(texts: Dictionary) -> void:
	for what: StringName in texts:
		_trials[what].text = texts[what]
		_trials[what].visible = texts[what] != ""


## Terrain d'essai : panneau et mesures. Campagne : le combat seul.
func mode(trials: bool) -> void:
	show()
	for button in _tools:
		button.visible = trials
	measuring = trials
	_stats.visible = trials
	_place_name.visible = not trials
	if not trials:
		_panel.hide()


func caption(text: String) -> void:
	_place_name.text = text


func show_settings(settings: Settings) -> void:
	controls.stick = settings.on(&"stick")
	for item: Array in [[&"music", "Musique"], [&"effects", "Effets"], [&"haptics", "Vibrations"]]:
		_choices[item[0]].text = item[1] + (" ✓" if settings.on(item[0]) else " ×")


## `long` : la suite du texte, montrée à la demande.
func ask(title: String, text: String, action: String, long := "") -> void:
	_title.text = title
	_short = text
	_long = long
	_explain(false)
	_scroll.set_deferred(&"scroll_vertical", 0)
	_action.text = action
	_panel.show()


func _explain(all: bool) -> void:
	_text.text = _short + ("\n" + _long if all else "")
	_text.visible = not _text.text.is_empty()
	_more.visible = not _long.is_empty()
	_more.text = "Masquer les commandes" if all else "Toutes les commandes"


## Hauteur du contenu, dans la limite de l'écran.
func _settle() -> void:
	var fixed := _rows.get_combined_minimum_size().y - _scroll.get_combined_minimum_size().y + 48.0
	var tall := clampf(_body.get_combined_minimum_size().y, 0.0, maxf(54.0, _root.size.y - 24.0 - fixed))
	if absf(_scroll.custom_minimum_size.y - tall) > .5:
		_scroll.custom_minimum_size.y = tall
		_panel.reset_size.call_deferred()


func offer(other: String) -> void:
	_level.text = "Autre niveau : " + other


func dismiss() -> void:
	_panel.hide()


func inset(top: float, bottom := 0.0) -> void:
	_root.offset_top = top
	_root.offset_bottom = -bottom


func update(world: World, delta: float, info: String) -> void:
	_life.max_value = world.hero.max_hp
	_life.value = world.hero.hp
	_life.modulate = PINK if world.hero.hp <= 35.0 else Color.WHITE
	_status.text = "%d PV   Vague %d/%d" % [int(world.hero.hp), world.wave, world.wave_count]
	_score.text = Screens.number(world.score)
	_gun.text = Campaign.WEAPONS[world.weapon][0]
	_chain.text = "série ×%d" % world.combo if world.combo > 1 else ""
	_duel.visible = world.duel_left > 0.0 and world.finish.kind != &"scope"
	if _duel.visible:
		# Sous les mesures de fluidité quand elles sont affichées.
		_duel.position.y = 204.0 if _stats.visible else 128.0
		var count := world.marked.size()
		_duel.text = "%s\n%s · %.1f s" % ["Marquez vos cibles" if count == 0 else "1 cible marquée" if count == 1 else "%d cibles marquées" % count, Showdown.of(world.weapon).name, world.duel_left]
	_guard.visible = world.max_shield > 0.0
	_guard.max_value = maxf(1.0, world.max_shield)
	_guard.value = world.shield
	var rival: Body.Foe = null
	for foe in world.foes:
		if foe.type in [&"boss", &"marshal", &"cavalier", &"vane", &"sloane", &"baron"] and foe.pos.y >= 0.0:
			rival = foe
	_rival.visible = rival != null
	_name.visible = rival != null
	if rival:
		_rival.max_value = rival.max_hp
		_rival.value = rival.hp
		_name.text = "Baron Neon · " + ["Blindage", "Surcharge", "Furie"][rival.phase - 1] if rival.type == &"boss" else "Marshal Cole · RECHARGE, frappe !" if Cole.reloading(rival) else "Marshal Cole"
		if rival.type == &"baron":
			var mind := rival.mind as Baron.Mind
			_name.text = "Baron · armure : casse les batteries" if not mind or mind.phase == 1 else "Baron · POITRINE OUVERTE !" if mind.action in [&"reach", &"pull"] \
				else "Baron · il se referme" if mind.phase == 2 else "Baron · rouvre la vanne" if rival.hp <= Baron.floor_of(world, rival) else "Baron · à découvert"
		if rival.type == &"sloane":
			_name.text = "Sloane · vitre blindée : coupe le courant" if Sloane.shielded(world, rival) else "Sloane · le bras" if rival.mind is Sloane.Mind and (rival.mind as Sloane.Mind).broken else "Sloane · À DÉCOUVERT, frappe !"
		if Vane.is_vane(rival.type):
			_name.text = "Vane · en selle" if rival.type == &"cavalier" else "Vane · À DÉCOUVERT, frappe !" if Vane.open(rival) else "Vane"
	controls.visible = not _panel.visible
	_hold.visible = controls.visible
	controls.show_state(world)
	cutin.visible = controls.visible
	cutin.show_world(world, delta)
	_refresh -= delta
	if _refresh > 0.0:
		return
	_refresh = .4
	_stats.visible = measuring
	_stats.text = measure() + "  " + info


## Sur les 20 dernières secondes de jeu, pauses exclues.
func measure() -> String:
	var rate := DisplayServer.screen_get_refresh_rate()
	var screen := "écran %.0f Hz" % rate if rate > 0.0 else "écran inconnu"
	var r := pace.report(rate if rate > 0.0 else 60.0)
	if r.is_empty():
		return screen
	return "%.1f i/s  moy %.1f ms  99 %% %.1f ms\nmax %.1f ms  %d en retard sur %d (%.0f s)\n%s" % [
		r.fps, r.mean, r.p99, r.worst, r.late, r.count, r.seconds, screen]


func show_rate(rate: int) -> void:
	_rate.text = "%d Hz" % rate
