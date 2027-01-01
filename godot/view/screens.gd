class_name Screens
extends CanvasLayer
## Pages de la campagne : menu, récit, atelier, pause, fins, commandes. Textes de
## index.html et src/main.ts. Tout bouton mesure au moins 54 unités de haut, soit
## 48 dp sur un écran de 360 dp de large.

signal chosen(what: StringName)              # bouton d'une page
signal wanted(tab: StringName, id: StringName)      # ligne de l'atelier
signal picked(id: String)                    # lieu touché sur la carte

const INK := Color("110c19")
const CREAM := Color("fff0d6")
const MUTED := Color("d3bcb0")
const AMBER := Color("ffba78")
const TEAL := Color("72f9d2")
const LINE := Color("765a65")
const TOUCH := 54.0
const INNER := 328.0         # largeur de texte dans un panneau
const CHAPTERS := preload("res://assets/chapitres.webp")
const COVER := preload("res://assets/vesper.webp")
const STALL := preload("res://view/etal.tscn")

const TABS := {&"upgrades": "Ajouts", &"arsenal": "Arsenal", &"body": "Corps", &"skills": "Compétences"}
const CHOICES := {&"stick": "Visée", &"effects": "Effets", &"music": "Musique", &"haptics": "Vibrations", &"shake": "Secousses",
	&"still": "Images fixes", &"new_hero": "Nouveau Vesper", &"veteran": "Aguerri", &"clear_night": "Noir clair"}
## Page « Crédits » : mention des outils d’IA, politique de confidentialité et
## licences de tiers. Même texte que docs/publication/, à tenir à jour ensemble.
const CREDITS := [
	["Neon Outlaw", "© 2026 Benoit JOSEPH. Code sous licence Apache 2.0. Images, musique, sons, personnages et histoire sous licence CC BY-NC-ND 4.0."],
	["Outils d’intelligence artificielle", "Une partie des images a été générée avec Google Gemini, Gamma et OpenAI ImageGen, puis retouchée et animée. Une partie de la musique a été produite avec l’aide d’ACE-Step. Le code a été écrit avec l’aide d’assistants d’IA. Les personnages et les événements sont fictifs."],
	["Politique de confidentialité", "Le jeu fonctionne hors ligne, sans compte ni publicité. Son éditeur ne collecte, ne reçoit et ne partage aucune donnée personnelle. La partie et les réglages restent sur votre appareil ; désinstaller le jeu les efface. Pour adapter son affichage et mettre la partie en pause pendant un appel, le jeu lit deux réglages du téléphone (réduction des animations, mode audio), sans les conserver ni les transmettre. Seule permission demandée : le vibreur. Questions : utilisez le contact indiqué sur la fiche Google Play du jeu."],
	["Moteur et instruments", "Godot Engine (licence MIT). Musique rendue en partie avec les banques d’instruments FluidR3 GM, © 2000-2002, 2008 Frank Wen, et MuseScore General, © 2018-2021 S. Christian Collins (licence MIT). Les textes complets sont dans « Licences de tiers »."],
]

const HELP := [
	["Déplacement", "Glissez un doigt n’importe où sur le terrain. Vesper se déplace avec le geste. Au clavier, utilisez les flèches."],
	["Cible", "Vesper ne tire que sur la cible désignée. Touchez un ennemi ou un baril ; touchez-le encore pour cesser le feu. Le réglage Visée permet aussi un joystick à droite."],
	["Esquive", "Balayez d’un coup sec à gauche ou à droite. Vers une caisse proche, Vesper glisse derrière et peut tirer ; sinon il roule, protégé un court instant."],
	["Abris", "Près d’une caisse, Vesper se baisse tant qu’il n’a pas de cible. Les caisses finissent par céder."],
	["Armes", "Le bouton de l’arme ouvre le choix entre toutes les armes possédées. Un chevron blanc près de la cible : la bonne arme est en main."],
	["Recharge", "Rechargez avant d’être à vide : c’est deux fois plus rapide. Trop souvent, l’arme s’enraye."],
	["Attaque spéciale", "La jauge pleine lance une attaque selon l’arme : Verdict (revolver), Rafale (jumeaux), Souffle (pompe), Lunette (carabine)."],
]

var page := &""
var tab := &"upgrades"
var campaign: Campaign
var settings: Settings
var _root := Control.new()
var _warning := Label.new()
var _serif := SystemFont.new()
var _inset := Vector2.ZERO      # encoche en haut, barre de gestes en bas
var _body: VBoxContainer
var _scroll: ScrollContainer
var _kept := 0                  # défilement gardé après un achat
var _above := 0.0               # hauteur prise par l'étal au-dessus du panneau
var _decor: SubViewport         # décor de la boutique, assemblé une fois par lieu
var _decor_of := ""


func _init(it: Campaign, choices: Settings) -> void:
	campaign = it
	settings = choices
	layer = 5
	_serif.font_names = PackedStringArray(["Georgia", "Noto Serif", "serif"])
	_serif.font_weight = 800


func _ready() -> void:
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	get_viewport().size_changed.connect(func() -> void: open(page))


func inset(top: float, bottom: float) -> void:
	_inset = Vector2(top, bottom)
	if page:
		open(page)


## Affiche une page, ou rien si `which` est vide.
func open(which: StringName) -> void:
	_kept = _scroll.scroll_vertical if which == page and is_instance_valid(_scroll) else 0
	page = which
	for child in _root.get_children():
		_root.remove_child(child)
		child.queue_free()
	_above = 0.0
	visible = which != &""
	if not visible:
		return
	match which:
		&"menu": _menu()
		&"options": _settings_page()
		&"map": _map()
		&"story": _story()
		&"shop": _shop("Boutique", "Retour", &"close")
		&"done":
			if campaign.place == Route.LAST and not campaign.replay:
				# Plus d'étal après le duel : il ne resterait rien à faire des achats.
				var stack := _sheet("Le Baron est tombé", "La vanne est ouverte", false, campaign.level)
				_text(stack, Route.find(Route.LAST).outro, CREAM, 15)
				_foot([["Voir la fin", &"next", true]])
			else:
				_shop("Niveau terminé", "Retour à la carte", &"next")
		&"pause":
			var stack := _sheet("Partie interrompue", "En pause", true)
			_options(stack)
			_foot([["Reprendre", &"resume", true], ["Menu principal", &"menu", false]])
		&"lost":
			var stack := _sheet("Mission échouée", "Vesper à terre")
			_text(stack, "%s points sur cette tentative." % number(campaign.world.score if campaign.world else 0))
			if campaign.place == "4.3":
				_text(stack, Route.find(campaign.place).tip, TEAL)
			_foot([["Réessayer", &"retry", true], ["Menu principal", &"menu", false]])
		&"won":
			var stack := _sheet("Campagne terminée", "Red Mesa est libre")
			_text(stack, campaign.epilogue(), CREAM, 15)
			_text(stack, "%s points · Meilleur combo ×%d" % [number(campaign.score), campaign.best_combo])
			_foot([["Retour à la carte", &"map", true], ["Menu principal", &"menu", false]])
		&"help":
			var stack := _sheet("Guide de Vesper", "Commandes", true)
			for item: Array in HELP:
				_text(stack, item[0], CREAM, 15)
				_text(stack, item[1])
			_foot([["Compris", &"close", true]])
		&"credits":
			_ink()
			var stack := _sheet("À propos", "Crédits", true)
			for item: Array in CREDITS:
				_text(stack, item[0], CREAM, 15)
				_text(stack, item[1])
			_foot([["Licences de tiers", &"licenses", false], ["Retour", &"options", true]])
		&"licenses":
			_ink()
			_licenses(_sheet("Logiciels et sons", "Licences de tiers", true))
			_foot([["Retour", &"credits", true]])
		&"confirm":
			var stack := _sheet("Sauvegarde", "Nouvelle partie", true)
			_text(stack, "Remplacer la campagne sauvegardée par une nouvelle partie ?")
			_foot([["Remplacer", &"replace", true], ["Annuler", &"close", false]])
	if campaign.session_only:
		_warn()


## Page venue d'elle-même en fin de combat : un appui destiné au jeu ne doit pas
## tomber sur un bouton apparu sous le pouce.
func shelter(seconds := .8) -> void:
	var guard := Control.new()
	_fill(guard)
	guard.mouse_filter = Control.MOUSE_FILTER_STOP
	# La minuterie suit le garde : elle meurt avec lui. Comme create_timer, elle
	# tourne aussi quand l'arbre est en pause et suit Engine.time_scale.
	var wait := guard.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	wait.tween_interval(seconds)
	wait.tween_callback(guard.queue_free)


static func number(value: int) -> String:
	var text := str(value)
	var out := ""
	while text.length() > 3:
		out = "\u202f" + text.right(3) + out
		text = text.left(-3)
	return text + out


# ------------------------------------------------------------------- pages

## L'image d'ouverture, partagée par le menu et les options.
func _cover() -> void:
	var picture := TextureRect.new()
	picture.texture = COVER
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_fill(picture)


## Ouverture : le titre, le bouton de jeu et « Options ». Rien d'autre ne doit
## couvrir l'image.
func _menu() -> void:
	_cover()
	var veil := TextureRect.new()
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, .29, .42, .76, 1.0])
	ramp.colors = PackedColorArray([Color("100b17e8"), Color("100b1750"), Color("100b1700"), Color("100b1700"), Color("110b18e0")])
	var shade := GradientTexture2D.new()
	shade.gradient = ramp
	shade.fill_to = Vector2(0, 1)
	shade.width = 4
	veil.texture = shade
	_fill(veil)
	var frame := MarginContainer.new()
	_fill(frame)
	for side: Array in [["left", 24.0], ["right", 24.0], ["top", (68.0 if campaign.session_only else 22.0) + _inset.x], ["bottom", 16.0 + _inset.y]]:
		frame.add_theme_constant_override("margin_" + side[0], int(side[1]))
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override(&"separation", 8)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(stack)
	for line: Array in [["NEON", 74, CREAM], ["OUTLAW", 56, Color("ffbe89")]]:
		var label := _title(stack, line[0], line[1], line[2], true)
		label.add_theme_color_override(&"font_shadow_color", Color("8e3f64"))
		label.add_theme_constant_override(&"shadow_offset_x", 2)
		label.add_theme_constant_override(&"shadow_offset_y", 3)
		label.add_theme_constant_override(&"line_spacing", 0)
		label.custom_minimum_size.y = line[1] * 1.02
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.clip_text = true
	var space := Control.new()
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(space)
	var known := not campaign.saved.is_empty()
	stack.add_child(_button("Reprendre" if known else "Nouvelle partie", &"continue" if known else &"new", true))
	stack.add_child(_button("Options", &"options", false))


## Tout ce qui n'est pas « jouer ». Avec une partie en cours, « Nouvelle partie »
## est ici : loin du pouce, et toujours confirmée.
func _settings_page() -> void:
	_cover()
	var stack := _sheet("Neon Outlaw", "Options", true)
	if not campaign.saved.is_empty():
		var at: Dictionary = campaign.saved
		_text(stack, "Lieux libérés : %d · %s points" % [at.done.size(), number(at.score)])
		stack.add_child(_button("Nouvelle partie", &"new", false))
	_options(stack)
	# Accès direct aux essais (duels, armes), à retirer avant la publication.
	stack.add_child(_button("Terrain d’essai", &"trials", false, 13))
	_foot([["Retour", &"menu", true]])


## Carte en plein écran : en-tête, image qui défile si l'écran est court, boutons.
func _map() -> void:
	var back := ColorRect.new()
	back.color = INK
	_fill(back)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", 6)
	rows.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rows.offset_top = 8.0 + _inset.x + (60.0 if campaign.session_only else 0.0)
	rows.offset_bottom = -8.0 - _inset.y
	_root.add_child(rows)
	var next := Route.next(campaign.done)
	var head := "Red Mesa est libre"
	if next and Route.is_ready(next):
		head = "%s · %s" % [Route.ARCS[Route.find(next).arc][0], Route.find(next).title]
	elif next:
		head = "La suite arrive bientôt"
	_title(rows, head, 17, CREAM, false)
	_title(rows, "%s crédits · lieux libérés : %d" % [number(campaign.hero.credits), campaign.done.size()], 13, AMBER, false)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.scroll_deadzone = 8
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rows.add_child(_scroll)
	var chart := Carte.new(campaign.done, _root.size.x - 8.0)    # la barre de défilement
	chart.picked.connect(func(id: String) -> void: picked.emit(id))
	_scroll.add_child(chart)
	for item: Array in [["Boutique · %s" % _merchant_at(_stall_place())[1], &"shop"], ["Menu principal", &"menu"]]:
		rows.add_child(_button(item[0], item[1], false, 14))
	# Le prochain lieu au milieu de l'écran.
	var aim: String = next if next else Route.LAST
	var drawn: WeakRef = weakref(chart)    # la page peut être refermée avant l'image suivante
	var show_it := func() -> void:
		var shown := drawn.get_ref() as Carte
		if shown and is_instance_valid(_scroll) and shown.get_parent() == _scroll:
			_scroll.scroll_vertical = _kept if _kept else int(shown.at(aim).y - _scroll.size.y / 2.0)
	get_tree().process_frame.connect(show_it, CONNECT_ONE_SHOT)


func _merchant_at(id: String) -> Array:
	# Un arc pas encore livré n'a pas de marchand : le dernier livré reste ouvert.
	return Route.ARCS[mini(Route.find(id if id else Route.LAST).arc, Route.shipped)]


## Lieu où le marchand s'est installé : celui qu'on vient de finir, le camp au départ.
func _stall_place() -> String:
	if campaign.phase == &"done":
		return campaign.place
	return campaign.done.back() if campaign.done else "P"


## Image du décor d'un lieu : assemblé depuis son fichier, sinon sa vignette.
func _backdrop(id: String) -> Texture2D:
	var cut := AtlasTexture.new()
	var plan := Campaign.decor_of(id)
	if not plan:
		var index: int = Route.find(id).level
		cut.atlas = CHAPTERS
		@warning_ignore("integer_division")  # Troncature voulue : ligne de la vignette dans l'atlas.
		cut.region = Rect2(index % 2 * 512, index / 2 * 512, 512, 512)
		return cut
	if id != _decor_of:
		if _decor:
			_decor.queue_free()
		_decor = Kit.new(plan, 2.0).scenery()
		_decor_of = id
		add_child(_decor)
	var grain := _decor.size.x / 400.0
	cut.atlas = _decor.get_texture()
	cut.region = Rect2(Vector2(0, Yard.HORIZON - 105.0 - Kit.TOP) * grain, Vector2(400, 340) * grain)
	return cut


func _story() -> void:
	var spot := Route.find(campaign.place)
	var brow: String = Route.ARCS[spot.arc][0] + (" · Quête" if spot.has("after") else "" if campaign.place == "P" else " · " + spot.code)
	var stack := _sheet(brow, spot.title, false, campaign.level)
	_text(stack, campaign.story_text(campaign.place), CREAM, 15)
	if spot.has("tip"):
		_text(stack, spot.tip, TEAL)
	if campaign.place == "2.1" and "carbine" in campaign.hero.weapons:
		_text(stack, "Vesper a trouvé une carabine. Emportez-la, puis touchez le bouton d’arme en jeu : elle atteint les snipers de loin.", TEAL)
	if campaign.replay:
		_text(stack, "Lieu déjà libéré : moitié des crédits, sans points.", TEAL)
	_foot([["Entrer en jeu", &"start", true], ["Équipement de Vesper", &"shop", false], ["Retour à la carte", &"map", false]])
	if spot.has("decor_alone"):
		_jonas(_scroll.get_parent())
	if Scenes.seen_at(campaign.place, campaign.done).is_empty():
		return
	# Côte à côte avec le retour : une quatrième rangée ne tiendrait pas en 9:16.
	var rows := _scroll.get_parent()
	var back := rows.get_child(-1)
	var pair := HBoxContainer.new()
	pair.add_theme_constant_override(&"separation", 8)
	rows.add_child(pair)
	for button: Control in [_button("Revoir la scène", &"scene", false), back]:
		if button.get_parent():
			button.get_parent().remove_child(button)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pair.add_child(button)


func _shop(brow: String, action: String, what: StringName) -> void:
	var hero := campaign.hero
	var place := _stall_place()
	var seller := _merchant_at(place)
	var back := ColorRect.new()
	back.color = INK
	_fill(back)
	var stall: Stall = STALL.instantiate()
	stall.size = Vector2(_root.size.x, clampf(_root.size.y * .66 - 190.0, 270.0, 390.0))
	_root.add_child(stall)
	stall.present(seller[1], seller[2], _backdrop(place), _inset.x)
	_above = stall.size.y
	var stack := _sheet("%s · %s" % [brow, Route.find(place).title], "")
	if campaign.phase == &"done":
		var gain := "+%s crédits" % number(campaign.earned.get("credits", 0))
		if campaign.earned.get("item", &""):
			gain += " · Trophée : " + Route.ITEMS[campaign.earned.item].name
		if campaign.earned.get("weapon", ""):
			gain += " · Nouvelle arme : " + Campaign.WEAPONS[StringName(campaign.earned.weapon)][0]
		_text(stack, gain, TEAL)
		_text(stack, "%s points cumulés · Vesper niv. %d · %d/%d XP" % [number(campaign.score), hero.level, hero.xp, hero.xp_to_next])
		var told := Route.find(campaign.place)
		if told.has("outro"):
			_text(stack, told.outro, CREAM, 15)
	var top := _scroll.get_parent()
	var purse := HBoxContainer.new()
	purse.add_theme_constant_override(&"separation", 12)
	var money := _text(purse, "%s crédits" % number(hero.credits), AMBER, 16)
	money.autowrap_mode = TextServer.AUTOWRAP_OFF
	money.size_flags_horizontal = Control.SIZE_FILL
	# Toutes les armes possédées partent au combat, celle en main d'abord.
	var owned: Array = hero.weapons.duplicate()
	owned.erase(hero.weapon)
	owned.push_front(hero.weapon)
	# Des espaces insécables : la ligne ne se coupe qu'entre deux armes.
	_text(purse, " · ".join(owned.map(func(id: String) -> String:
		return Campaign.WEAPONS[StringName(id)][0].replace(" ", "\u00a0"))), TEAL, 13).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override(&"separation", 4)
	for key: StringName in TABS:
		var button := _button(TABS[key], &"", key == tab, 13)
		if key == tab:
			_dress(button, Color("593447"), AMBER, CREAM)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(func() -> void:
			tab = key
			_scroll.scroll_vertical = 0
			open(page))
		tabs.add_child(button)
	for part: Control in [purse, tabs]:
		top.add_child(part)
		top.move_child(part, _scroll.get_index())
	if tab == &"arsenal":
		_text(stack, "Au combat, Vesper emporte toutes ses armes. La 1re est en main au départ.", MUTED, 13)
	elif tab == &"body":
		# Les quatre emplacements, occupés ou non.
		for slot: StringName in Route.SLOTS:
			var id: String = hero.worn.get(String(slot), "")
			_text(stack, "%s : %s" % [Route.SLOTS[slot], Route.ITEMS[StringName(id)].name if id else "libre"], TEAL if id else MUTED, 13)
	for row: Array in campaign.shelf(tab):
		stack.add_child(_row(row))
	_foot([[action, what, true]])
	if campaign.phase == &"done" and campaign.place == "4.3":
		_jonas(top)


## Le premier choix de la campagne. Définitif ; il jouera au relais (arc 5).
## Les deux réponses restent hors du défilement : on ne doit pas choisir sans voir l'autre.
func _jonas(rows: Node) -> void:
	var made: String = campaign.hero.choices.get("jonas", "")
	var box := VBoxContainer.new()
	if made:
		_text(box, "Vesper a pardonné à Jonas. Il ouvrira la voie au relais." if made == "pardonne" else "Vesper continue seul. Jonas reste au camp.", AMBER)
	if not made or campaign.can_redo_choice():
		_text(box, "L’histoire est finie : tu peux essayer l’autre choix." if made else "Jonas a dessiné le cœur. Choix définitif jusqu’à la fin.", AMBER)
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override(&"separation", 8)
		for item: Array in [["Pardonner", &"pardonne"], ["Y aller seul", &"seul"]]:
			var button := _button(item[0], &"", false)
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button.pressed.connect(func() -> void: wanted.emit(&"jonas", item[1]))
			pair.add_child(button)
		box.add_child(pair)
	rows.add_child(box)
	rows.move_child(box, _scroll.get_index() + 1)


func _row(row: Array) -> Button:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.disabled = not row[4]
	_dress(button, Color("211a2b"), LINE, CREAM)
	var line := HBoxContainer.new()
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 9)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override(&"separation", 8)
	var words := VBoxContainer.new()
	words.add_theme_constant_override(&"separation", 1)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for item: Array in [[row[1], CREAM, 15], [row[2], MUTED, 13]]:
		var label := _text(words, item[0], item[1], item[2])
		# « Après Couvre-feu » est plus large qu'un prix : le texte lui laisse la place.
		label.custom_minimum_size.x = INNER - (150.0 if row[3].length() > 9 else 100.0)
	line.add_child(words)
	var price := Label.new()
	price.text = row[3]
	price.add_theme_font_size_override(&"font_size", 14)
	price.add_theme_color_override(&"font_color", TEAL if row[4] else MUTED)
	price.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(price)
	button.add_child(line)
	button.custom_minimum_size = Vector2(0, TOUCH)
	words.minimum_size_changed.connect(func() -> void: button.custom_minimum_size.y = maxf(TOUCH, words.get_combined_minimum_size().y + 16.0))
	button.modulate.a = 1.0 if row[4] else .72
	button.pressed.connect(func() -> void: wanted.emit(tab, row[0]))
	return button


func _options(stack: Control) -> void:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 6)
	grid.add_theme_constant_override(&"v_separation", 6)
	var list := [["Commandes", &"help"]]
	for key: StringName in CHOICES:
		var on := settings.on(key)
		list.append([CHOICES[key] + (" : " + ("joystick" if on else "toucher") if key == &"stick" else " ✓" if on else " ×"), key])
	if page == &"options":
		list.append(["Prologue", &"prologue"])
		list.append(["Crédits", &"credits"])
	for item: Array in list:
		var button := _button(item[0], item[1], false, 13)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(button)
	stack.add_child(grid)


func _ink() -> void:
	var back := ColorRect.new()
	back.color = INK
	_fill(back)


## Textes exigés par les licences MIT et des composants embarqués par Godot. Lus
## dans le moteur : ils suivent ses mises à jour.
func _licenses(stack: Control) -> void:
	_text(stack, "Banques FluidR3 GM (© 2000-2002, 2008 Frank Wen), FluidR3 Mono (© 2014-2017 Michael Cowgill) et MuseScore General (© 2018-2021 S. Christian Collins) : licence MIT, dont le texte est celui de Godot ci-dessous.", MUTED, 12)
	_text(stack, "Godot Engine", CREAM, 15)
	_text(stack, Engine.get_license_text(), MUTED, 12)
	_text(stack, "Composants embarqués", CREAM, 15)
	for part: Dictionary in Engine.get_copyright_info():
		var lines := PackedStringArray()
		for piece: Dictionary in part.parts:
			for holder: String in piece.copyright:
				lines.append("© " + holder)
			lines.append("Licence : " + str(piece.license))
		_text(stack, "%s\n%s" % [part.name, "\n".join(lines)], MUTED, 12)
	var texts := Engine.get_license_info()
	for label: String in texts:
		_text(stack, label, CREAM, 14)
		_text(stack, texts[label], MUTED, 12)


# ------------------------------------------------------------------ pièces

func _fill(node: Control) -> void:
	node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(node)


## Panneau : bandeau, titre, contenu qui défile s'il est trop haut, puis les
## boutons, toujours visibles.
func _sheet(brow: String, title: String, centered := false, picture := -1) -> VBoxContainer:
	if not _above:      # la boutique a déjà son fond
		var shade := ColorRect.new()
		shade.color = Color(INK, .72 if centered else .55)
		_fill(shade)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("1f1527f8")
	style.border_color = LINE
	style.set_border_width_all(1)
	style.set_content_margin_all(18)
	panel.add_theme_stylebox_override(&"panel", style)
	_root.add_child(panel)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override(&"separation", 9)
	panel.add_child(rows)
	if picture >= 0:
		var image := TextureRect.new()
		var cell := AtlasTexture.new()
		cell.atlas = CHAPTERS
		@warning_ignore("integer_division")  # Troncature voulue : ligne de la case dans la mosaïque.
		cell.region = Rect2(picture % 2 * 512, picture / 2 * 512, 512, 512)
		image.texture = cell
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		image.custom_minimum_size.y = clampf(_root.size.y - _inset.x - _inset.y - 430.0, 150.0, INNER)
		rows.add_child(image)
	if brow:
		_text(rows, brow.to_upper(), AMBER, 13)
	if title:
		var head := _text(rows, title, CREAM, 31)
		head.add_theme_font_override(&"font", _serif)
		head.add_theme_constant_override(&"line_spacing", -6)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.scroll_deadzone = 8
	rows.add_child(_scroll)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override(&"separation", 8)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_body)
	var settle := func() -> void: _settle(panel, rows, centered)
	_body.minimum_size_changed.connect(settle)
	rows.minimum_size_changed.connect(settle)
	settle.call_deferred()
	return _body


## Donne au contenu la hauteur qu'il demande, dans la limite de l'écran.
func _settle(panel: PanelContainer, rows: VBoxContainer, centered: bool) -> void:
	if not is_instance_valid(panel) or not panel.is_inside_tree() or not is_instance_valid(_scroll):
		return
	var top := maxf(12.0 + _inset.x, _above)
	var bottom := 14.0 + _inset.y
	var fixed := rows.get_combined_minimum_size().y - _scroll.get_combined_minimum_size().y + 36.0
	var room := _root.size.y - top - bottom - fixed
	var tall := clampf(_body.get_combined_minimum_size().y, 0.0, maxf(TOUCH, room))
	if _above:          # sous l'étal, le panneau occupe tout le bas
		tall = maxf(TOUCH, room)
	if absf(_scroll.custom_minimum_size.y - tall) > .5:
		_scroll.custom_minimum_size.y = tall
	panel.size = Vector2(_root.size.x - 28.0, 0)
	var height := panel.get_combined_minimum_size().y
	panel.position = Vector2(14.0, (top + _root.size.y - bottom - height) / 2.0 if centered else _root.size.y - bottom - height)
	if _kept:
		_scroll.set_deferred(&"scroll_vertical", _kept)


func _foot(buttons: Array) -> void:
	var rows := _scroll.get_parent()
	for item: Array in buttons:
		rows.add_child(_button(item[0], item[1], item[2]))


func _text(stack: Control, words: String, color := MUTED, size := 14) -> Label:
	var label := Label.new()
	label.text = words
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if stack is VBoxContainer:
		label.custom_minimum_size.x = INNER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override(&"font_size", size)
	label.add_theme_color_override(&"font_color", color)
	stack.add_child(label)
	return label


func _title(stack: Control, words: String, size: int, color: Color, big: bool) -> Label:
	var label := Label.new()
	label.text = words
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override(&"font_size", size)
	label.add_theme_color_override(&"font_color", color)
	if big:
		label.add_theme_font_override(&"font", _serif)
	else:
		label.add_theme_color_override(&"font_outline_color", Color(INK, .8))
		label.add_theme_constant_override(&"outline_size", 4)
	stack.add_child(label)
	return label


func _button(words: String, what: StringName, first: bool, size := 16) -> Button:
	var button := Button.new()
	button.text = words
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.custom_minimum_size = Vector2(0, TOUCH)
	button.add_theme_font_size_override(&"font_size", size)
	if first:
		_dress(button, AMBER, AMBER, Color("231124"))
	else:
		_dress(button, Color("231827ee"), Color("926b67"), CREAM)
	if what:
		button.pressed.connect(func() -> void: chosen.emit(what))
	return button


func _dress(button: Button, fill: Color, edge: Color, ink: Color) -> void:
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = fill.darkened(.18) if state == &"pressed" else fill
		style.border_color = edge
		style.set_border_width_all(1)
		style.set_corner_radius_all(3)
		button.add_theme_stylebox_override(state, style)
		button.add_theme_color_override("font_%scolor" % ("" if state == &"normal" else state + "_"), ink)


func _warn() -> void:
	_warning = Label.new()
	_warning.text = "Stockage indisponible. Progression conservée uniquement pour cette session."
	_warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_warning.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_warning.add_theme_font_size_override(&"font_size", 13)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("44132e")
	style.set_content_margin_all(8)
	_warning.add_theme_stylebox_override(&"normal", style)
	_warning.position = Vector2(20, 6.0 + _inset.x)
	_warning.size = Vector2(_root.size.x - 40.0, 0)
	_root.add_child(_warning)
