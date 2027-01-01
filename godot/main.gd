extends Node2D
## Boucle du jeu : pas fixes de 1/60 s, affichage interpolé, toucher relatif.
## Deux modes : la campagne, et le terrain d'essai avec ses mesures.

const TAP_TIME := 350
const TAP_SLOP := 12.0

## Le premier prête son décor à Level.STATION, pour essayer aussi un ennemi seul.
const LEVELS := ["res://niveaux/gare-neons.json", "res://niveaux/gare-triage.json", "res://niveaux/gare-depot.json", "res://niveaux/saloon-couvre-feu.json", "res://niveaux/essai-tactique.json", "res://niveaux/essai-courant.json",
	"res://niveaux/arc5-toit.json"]
const ARENA := 4          # prototype du combat tactique, voir core/skirmish.gd
const NIGHT := 5          # essai du noir (arc 4), voir core/power.gd
const DUEL := 6           # essai du duel contre le Baron (arc 5), sans jouer les arcs d’avant
const TACTIC := "Touche un ennemi ou un baril : Vesper tire dessus.\nBalaie d'un coup sec, à gauche ou à droite : esquiver.\nChevron blanc près de la cible : bonne arme en main."
const TACTIC_MORE := "Retouche la cible pour cesser le feu.\nBouton d'arme : ouvre le choix ; touche l'arme voulue, ou glisse dessus.\nPouce gauche : bouger.\nRecharge avant d'être à vide : deux fois plus rapide.\nPrès d'une caisse, Vesper se baisse tant qu'il n'a pas de cible.\nJauge pleine : attaque spéciale, selon l'arme en main.\nCaisses : abris qui cèdent. Barils : ils blessent aussi Vesper."
var _held := {}           # prototype, doigt posé sur un bouton : [bouton, date, place]
var _trail := {}          # prototype, trajet récent de chaque doigt : [[date, place], …]
var _wish := &""          # arme choisie dans l'éventail, prise dès que possible
var _wish_until := 0.0
var _fan_until := 0.0
var _spent := {}          # doigts qui doivent ralentir avant une autre esquive
var _hint_until := 0.0
var _zoom := 0.0          # lunette, de 0 à 1
const HELP := "Glisse le doigt pour déplacer Vesper. Il tire seul.\nTouche un ennemi pour le viser."

var _which := 0
var _weapon := 0
var _rank := 0
var _trial := -1         # ennemi à l'essai, -1 : le niveau entier
var _blueprint: Blueprint
var _level := Level.STATION
var world := _fresh()
var stage := Stage.new()
var hud := Hud.new()
var settings := Settings.new()
var sound := Sound.new(settings)
var calls := Calls.new()
var campaign := Campaign.new()
var screens := Screens.new(campaign, settings)
var jolt := Jolt.new()
var prologue: Prologue      # la bande dessinée en cours : prologue ou scène
var scenes_on := false      # scènes jouées d'office : en jeu, pas sous un test
var curtain := Curtain.new()   # entrées et sorties de niveau
var staged := false        # transitions jouées : en jeu, pas sous les autres tests
var _watched := {}          # lieux dont la scène d'entrée a été jouée depuis le lancement
var _inset := Vector2.ZERO
var trials := false      # terrain d'essai plutôt que campagne
var _from := &"menu"     # page à retrouver en fermant l'atelier ou les commandes
var _detail := 2.7
var _front := true
var playing := false
var _rest := 0.0
var _clock := 0.0
var _top := 0.0
var _drag := -1
var _last: Vec
var _target: Vec
var _presses := {}
var _paused_at := 0
var _rate := 60


func _ready() -> void:
	add_child(stage)
	add_child(hud)
	add_child(sound)
	add_child(screens)
	add_child(curtain)
	screens.chosen.connect(_choose_page)
	screens.wanted.connect(_shop)
	screens.picked.connect(_pick)
	hud.left.connect(_menu)
	hud.halted.connect(_pause)
	jolt.enabled = settings.on(&"shake")
	Blackout.clear = settings.on(&"clear_night")
	Gunman.chosen = settings.on(&"new_hero")
	hud.show_settings(settings)
	hud.changed.connect(_change)
	hud.play.connect(_play)
	hud.toggled.connect(_toggle)
	hud.turned.connect(func() -> void: choose(_after()))
	get_viewport().size_changed.connect(_fit)
	_fit()
	stage.reset(world)
	_detail = clampf(DisplayServer.window_get_size().x / 400.0, 2.7, 3.6)
	Cadence.ask(_rate)
	hud.tried.connect(_try)
	hud.offer(_title(_after()))
	_show_trials()
	_menu()
	# Une seule fois, au premier lancement du jeu (pas quand un test le charge).
	scenes_on = get_tree().current_scene == self
	staged = scenes_on
	if scenes_on and not settings.on(&"prologue_seen"):
		play_prologue()


## Le prologue couvre le menu ; il se relit depuis le menu.
func play_prologue() -> void:
	if prologue:
		return
	var comic := _comic(Prologue.PANELS)
	comic.finished.connect(func() -> void:
		if not settings.on(&"prologue_seen"):
			settings.toggle(&"prologue_seen"))


## Scène de la campagne (`Scenes`), par-dessus la page en cours.
func play_scene(panels: Array) -> void:
	if prologue or panels.is_empty():
		return
	# Le toucher qui ferme la scène ne doit pas tomber sur un bouton dessous.
	_comic(panels).finished.connect(func() -> void: screens.shelter(.4))


func _comic(panels: Array) -> Prologue:
	var reduced: bool = DisplayServer.has_method(&"accessibility_should_reduce_animation") and DisplayServer.call(&"accessibility_should_reduce_animation") == 1
	prologue = Prologue.new(settings.on(&"still") or reduced, _inset, settings.on(&"music"), settings.on(&"effects"), panels)
	prologue.finished.connect(func() -> void: prologue = null)
	add_child(prologue)
	return prologue


## Reprend src/core/viewport.ts : le surplus de hauteur va au ciel et au sol.
func _fit() -> void:
	var size := get_viewport_rect().size
	var extra := maxf(0.0, size.y - 700.0)
	var below := minf(minf(extra, 12.0 + extra * .3), World.MAX_FOREGROUND)
	_top = below - extra
	stage.position.y = -_top
	stage.backdrop.fit(_top, 700.0 + below)
	var pixels := float(maxi(1, DisplayServer.window_get_size().x))
	var safe := DisplayServer.get_display_safe_area()
	var mobile := OS.has_feature("mobile")
	var above := safe.position.y * 400.0 / pixels if mobile else 0.0
	var under := maxf(0.0, DisplayServer.window_get_size().y - safe.end.y) * 400.0 / pixels if mobile else 0.0
	hud.inset(above, under)
	screens.inset(above, under)
	_inset = Vector2(above, under)


func _fresh() -> World:
	var fresh := World.new(Gatling.added(_level) if Gatling.on and _level.get("tactic", false) else _level, _level.get("seed", Level.SEED))
	fresh.fitted = true
	fresh.equip(Level.WEAPONS.keys()[_weapon], {gunslinger = _rank, cyber = _rank, deadeye = _rank})
	fresh.carried.assign(Level.WEAPONS.keys())
	return fresh


## « Autre niveau » : le prototype n'y passe pas, il a son bouton.
func _after() -> int:
	return (_which + 1) % ARENA if _which < ARENA else 0


func _title(which: int) -> String:
	var path: String = LEVELS[which % LEVELS.size()]
	var blueprint := Blueprint.open(path)
	return blueprint.plan.get("titre", path.get_file())


## Les règles de `level` avec les couverts du décor affiché.
func _placed(level: Dictionary) -> Dictionary:
	return level.merged({cover = _blueprint.level.cover}, true)


## Charge un autre niveau et recommence. Un fichier faux est refusé et expliqué.
func choose(which: int) -> void:
	which %= LEVELS.size()
	var blueprint := Blueprint.open(LEVELS[which])
	if not blueprint.errors.is_empty():
		push_error("\n".join(blueprint.errors))
		hud.ask("Niveau invalide", "\n".join(blueprint.errors.slice(0, 5)), "Garder " + _level.title)
		return
	var began := Time.get_ticks_usec()
	_which = which
	_trial = -1
	_blueprint = blueprint
	_level = _placed(Level.STATION) if which == 0 else blueprint.level
	stage.dress(blueprint, _detail)
	world = _fresh()
	stage.reset(world)
	stage.warm()
	hud.pace.clear()
	hud.offer(_title(_after()))
	_show_trials()
	_time_load(began)
	hud.ask(_level.title, _help(), "Commencer", TACTIC_MORE if _level.get("tactic", false) else "")


func _play() -> void:
	if world.phase != &"playing":
		world = _fresh()
		stage.reset(world)
	if world.time == 0.0:
		sound.begin()
		jolt.reset()
	# Relu à chaque reprise : le réglage se change aussi depuis la pause.
	world.veteran = settings.on(&"veteran")
	_rest = 0.0
	_release()
	playing = true
	hud.dismiss()


## Durée jusqu'à la première image affichée, dans le journal d'Android.
func _time_load(began: int) -> void:
	await RenderingServer.frame_post_draw
	var spent := (Time.get_ticks_usec() - began) / 1000.0
	for i in 30:
		await get_tree().process_frame
	print("NIVEAU %s : %.0f ms, textures %.1f Mo" % [_level.title, spent, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0])


## Terrain d'essai : une arme, un rang de compétences, ou un seul type d'ennemi.
func _try(what: StringName) -> void:
	match what:
		&"weapon": _weapon = (_weapon + 1) % Level.WEAPONS.size()
		&"rank": _rank = (_rank + 1) % 4
		&"arena":
			choose(0 if _level.get("tactic", false) else ARENA)
			return
		&"night":
			choose(NIGHT if _which != NIGHT else 0)
			return
		&"baron":
			choose(DUEL if _which != DUEL else 0)
			return
		&"on_fall": Skirmish.on_fall = &"next" if Skirmish.on_fall == &"stop" else &"stop"
		&"touch":
			var names := Finisher.TOUCHES.keys()
			Finisher.touch = names[(names.find(Finisher.touch) + 1) % names.size()]
			_show_trials()
			return
		&"on_swap": Skirmish.on_swap = &"keep" if Skirmish.on_swap == &"stop" else &"stop"
		&"gatling": Gatling.on = not Gatling.on
		&"gauge": Finisher.quick = not Finisher.quick
		&"foe":
			var next := _trial + 1 if _trial + 1 < Level.NAMES.size() else -1
			if _which != 0:
				choose(0)
			_trial = next
			_level = _placed(Level.trial(Level.NAMES.keys()[next]) if next >= 0 else Level.STATION)
	world = _fresh()
	stage.reset(world)
	_show_trials()
	hud.ask(_level.title, _help(), "Commencer", TACTIC_MORE if _level.get("tactic", false) else "")


func _help() -> String:
	return TACTIC if _level.get("tactic", false) else HELP


func _show_trials() -> void:
	hud.show_trials({weapon = "Arme : " + Level.WEAPONS.values()[_weapon], rank = "Rang %d" % _rank,
		foe = "Essayer : " + (Level.NAMES.values()[_trial + 1] if _trial + 1 < Level.NAMES.size() else "niveau entier") if not _level.get("tactic", false) else "",
		arena = "Quitter le combat tactique" if _level.get("tactic", false) else "Combat tactique (prototype)",
		night = "Quitter l’essai du noir" if _which == NIGHT else "Essai du noir (arc 4)",
		baron = "Quitter le duel du Baron" if _which == DUEL else "Essai : le Baron (arc 5)",
		on_fall = "" if not _level.get("tactic", false) else "Cible à terre :\n" + ("cesser le feu" if Skirmish.on_fall == &"stop" else "la suivante"),
		touch = "" if not _level.get("tactic", false) else "Lunette :\n" + Finisher.touch,
		gatling = "" if not _level.get("tactic", false) else "Gatling (3e vague) :\n" + ("oui" if Gatling.on else "non"),
		gauge = "" if not _level.get("tactic", false) else "Jauge spéciale :\n" + ("rapide" if Finisher.quick else "normale"),
		on_swap = "" if not _level.get("tactic", false) else "Autre arme :\n" + ("cesser le feu" if Skirmish.on_swap == &"stop" else "garder la cible")})


func _change(key: StringName) -> void:
	settings.toggle(key)
	sound.refresh()
	jolt.enabled = settings.on(&"shake")
	Blackout.clear = settings.on(&"clear_night")
	Gunman.chosen = settings.on(&"new_hero")
	hud.show_settings(settings)


# ---------------------------------------------------------------- campagne

func _menu() -> void:
	curtain.drop()
	trials = false
	playing = false
	_release()
	campaign.to_menu()
	_show(&"menu")


func open_trials() -> void:
	trials = true
	screens.open(&"")
	hud.mode(true)
	stage.show()
	choose(_which)


func _show(page: StringName) -> void:
	if page != screens.page:
		curtain.drop()
		# La pause et les pages ouvertes par-dessus une autre restent immédiates.
		if staged and page in [&"map", &"story", &"done", &"lost", &"won"] and screens.page not in [&"shop", &"help"]:
			curtain.dip()
	screens.open(page)
	hud.mode(false)
	hud.visible = page == &""
	# Les pages qui couvrent tout n'ont pas besoin du décor derrière elles.
	stage.visible = page not in [&"menu", &"options", &"map", &"credits", &"licenses"]


func _choose_page(what: StringName) -> void:
	match what:
		&"help", &"shop":
			_from = screens.page
			_show(what)
		&"close": _show(_from)
		&"options", &"credits", &"licenses": _show(what)
		&"map":
			campaign.to_map()
			_show(&"map")
		&"new" when not campaign.saved.is_empty():
			_from = screens.page
			_show(&"confirm")
		&"new", &"replace":
			campaign.new_game()
			_watched.clear()
			_tell()
		&"continue":
			if campaign.resume_save():
				_show(&"map")
		&"start": _enter()
		&"resume":
			campaign.resume()
			_show(&"")
			_play()
		&"retry":
			campaign.retry()
			_tell()
		&"next":
			campaign.next_level()
			if campaign.phase == &"won":
				sound.board.play(&"victory")
				_show(&"won")
			else:
				_show(&"map")
		&"menu": _menu()
		&"prologue": play_prologue()
		&"scene": play_scene(Scenes.seen_at(campaign.place, campaign.done, campaign.hero.choices))
		&"trials": open_trials()
		_:
			_change(what)
			screens.open(screens.page)


## Récit du niveau, devant son décor.
func _tell() -> void:
	_set_scene()
	_show(&"story")


func _set_scene() -> void:
	_blueprint = Campaign.decor_of(campaign.place)
	_level = Campaign.plan_of(campaign.place)
	stage.dress(_blueprint, _detail, Backdrop.CAMPAIGN[campaign.level])
	# Les essais du Terrain d'essai ne suivent pas dans la campagne.
	Skirmish.on_fall = &"stop"
	Skirmish.on_swap = &"stop"
	Finisher.quick = false
	world = World.new(_level, campaign.level + 1)
	world.fitted = true
	campaign.outfit(world)
	stage.reset(world)
	stage.warm()      # sous la page de récit, la scène est dessinée


func _enter() -> void:
	campaign.veteran = settings.on(&"veteran")
	if not campaign.start_level():
		return
	world = campaign.world
	stage.reset(world)
	var code: String = Route.find(campaign.place).code
	hud.caption("%s  %s" % ["Quête" if code == "?" else code, _level.title])
	_show(&"")
	_play()
	if staged:
		curtain.entry(_brow(), _level.title)
		sound.board.play(&"duel")


## Surtitre des cartons : l'arc, et le numéro du lieu.
func _brow() -> String:
	var spot := Route.find(campaign.place)
	return Route.ARCS[spot.arc][0] + (" · Quête" if spot.has("after") else "" if spot.code == "P" else " · " + spot.code)


func _pick(id: String) -> void:
	if not campaign.choose(id):
		return
	_tell()
	if scenes_on and id not in campaign.done and not _watched.has(id):
		_watched[id] = true
		play_scene(Scenes.BEFORE.get(id, []))


func _shop(tab: StringName, id: StringName) -> void:
	var taken: bool
	if tab == &"jonas":
		taken = campaign.decide("jonas", String(id))
	else:
		taken = campaign.take(tab, id)
	if taken:
		sound.board.play(&"pickup")
		screens.open(screens.page)


## Touche retour d'Android ou Échap.
func _back() -> void:
	if curtain.busy() and not prologue:
		var at_exit := curtain.mode == &"exit"
		curtain.skip()
		if at_exit:
			return
	if prologue:
		_paused_at = Time.get_ticks_msec()
		prologue.skip()
		return
	# Le second signal du même appui ne doit pas quitter le jeu.
	if screens.page == &"menu" and Time.get_ticks_msec() - _paused_at <= 600:
		return
	if playing:
		_pause()
		return
	# Android signale parfois deux fois le même appui.
	if Time.get_ticks_msec() - _paused_at <= 600:
		return
	_paused_at = Time.get_ticks_msec()
	if trials:
		_menu()
		return
	match screens.page:
		&"help", &"shop", &"confirm": _show(_from)
		&"credits": _show(&"options")
		&"options": _menu()
		&"licenses": _show(&"credits")
		&"pause": _choose_page(&"resume")
		&"story", &"lost", &"won": _choose_page(&"map")
		&"menu": get_tree().quit()
		_: _menu()


func _pause() -> void:
	if not playing:
		return
	playing = false
	_paused_at = Time.get_ticks_msec()
	_release()
	curtain.drop()
	if trials:
		hud.ask("Pause", "", "Reprendre", TACTIC_MORE if _level.get("tactic", false) else "")
	else:
		campaign.pause()
		_show(&"pause")


func _toggle(which: StringName) -> void:
	match which:
		&"light":
			stage.set_lit(not stage.lit)
			hud.pace.clear()
		&"rate":
			_rate = 180 - _rate
			hud.show_rate(_rate)
			hud.pace.clear()
			Cadence.ask(_rate)
		&"stats": hud.measuring = not hud.measuring


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_IN when is_node_ready():
			_listen(true)
		NOTIFICATION_APPLICATION_RESUMED:
			# Android recrée la surface : la demande est à refaire.
			if is_node_ready():
				_listen(true)
				get_tree().create_timer(.5).timeout.connect(func() -> void: Cadence.ask(_rate))
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT:
			_pause()
			if is_node_ready():
				_listen(false)
		NOTIFICATION_WM_GO_BACK_REQUEST:
			_back()


## Le son suit l'écran et le téléphone : ni en arrière-plan, ni pendant un appel.
func _listen(front: bool) -> void:
	_front = front
	var heard := _front and not calls.ringing
	sound.foreground(heard)
	if prologue:
		prologue.hold(not heard)
	print("SON %s, morceau à %.2f s" % ["actif" if heard else "arrêté", sound.music.place()])


func _process(delta: float) -> void:
	if calls.changed(delta):
		if calls.ringing:
			_pause()
		_listen(_front)
	_clock += delta
	# Une image en jeu, précédée d'une image en jeu : seul cas mesuré.
	if playing:
		hud.pace.tick(Time.get_ticks_usec())
		if delta > .1:
			print("BLOCAGE %.0f ms à %.2f s de jeu, %d ennemis, %d balles" % [delta * 1000.0, world.time, world.foes.size(), world.shots.size() + world.foe_shots.size()])
	else:
		hud.pace.rest()
	if playing and not curtain.holding():
		_rest += minf(delta, .09)
		while _rest >= World.STEP and playing:
			_rest -= World.STEP
			_simulate()
	sound.hushed = prologue != null
	# Sous le carton d'entrée la musique reste basse, puis monte avec le combat.
	sound.tick(delta, _place(), _level.get("music", &"rails"), world, playing and not curtain.holding())
	_tend_fan()
	for index: int in _held.keys():
		if playing and _held[index][0] != &"weapon" and Time.get_ticks_msec() - _held[index][1] > 110 and not _wandered(index):
			var which: StringName = _held[index][0]
			_held.erase(index)
			_push(which)
	if stage.visible:
		var kick := jolt.offset(world, _clock) if playing else Vector2.ZERO
		stage.position = Vector2(kick.x, kick.y - _top)
		_scoped(delta)
		hud.cutin.still = stage.backdrop.still
		stage.backdrop.position.x = -kick.x      # pas de liseré vide sur les côtés
		stage.hold(not playing and world.phase == &"playing")
		stage.render(world, _rest / World.STEP if playing else 1.0, _clock)
		_advise()
	if not hud.visible:
		return
	hud.update(world, delta, "LUM %s\n%s  v%s  demande %d Hz : %s" % ["oui" if stage.lit else "non",
		_blueprint.plan.id if _blueprint else Backdrop.PLATES[stage.backdrop.index].name, ProjectSettings.get_setting("application/config/version"), _rate, Cadence.answer])


## Conseil d'arme, près de la cible. Il tient une demi-seconde, pour ne pas clignoter à la limite.
func _advise() -> void:
	var controls := hud.controls
	var foe := world.aimed_foe() if playing and world.tactic and world.duel_left <= 0.0 and not world.finish.busy() else null
	if not foe or foe.id != world.target_id or world.turned_away() or stage.effects.target.z <= 0.0:
		controls.hint = Vector3.ZERO
		_hint_until = 0.0
		return
	var best := Finisher.needed(world, foe)
	if best != controls.hint_gun and _clock >= _hint_until:
		controls.hint_gun = best
		_hint_until = _clock + .5
	var good := controls.hint_gun == world.weapon
	if not good and (world.ammo.dry(controls.hint_gun) or controls.hint_gun not in world.carried):
		controls.hint = Vector3.ZERO
		return
	var mark := stage.effects.target
	var at := stage.position + Vector2(mark.x + mark.z + 18.0, mark.y - mark.z + 4.0) * stage.scale
	controls.hint = Vector3(at.x, at.y, 1.0 if good else -1.0 if Finisher.poor(world, foe, world.weapon) else .5)


## Éventail des armes. Il se ferme seul après quelques secondes sans choix.
func _fan(open: bool) -> void:
	hud.controls.fan = open
	hud.controls.fan_over = &""
	world.browsing = open
	_fan_until = _clock + 4.0


func _take(id: StringName) -> void:
	_wish = id
	_wish_until = _clock + .6
	_fan(false)


func _tend_fan() -> void:
	if _wish:
		if world.swap_to(_wish) or _clock > _wish_until or _wish == world.weapon:
			_wish = &""
	if not hud.controls.fan:
		return
	if not playing or not world.tactic or world.finish.busy() or world.duel_left > 0.0 or _clock > _fan_until:
		_fan(false)
		return
	var foe := world.aimed_foe()
	if not foe:
		var near := Finisher._near(world)
		foe = near[0] if near else null
	hud.controls.fan_best = Finisher.needed(world, foe) if foe else &""


## Doigt parti du bouton d'arme : il choisit en se levant sur une arme ; très vif, ou au-delà de l'éventail, il esquive.
func _slide_fan(index: int, at: Vec, screen: Vector2, up: bool) -> void:
	var held: Array = _held[index]
	var way := Vector2(at.x - held[2].x, at.y - held[2].y)
	var over := hud.controls.leaf(screen)
	hud.controls.fan_over = over
	var spent := Time.get_ticks_msec() - int(held[1])
	var side := Skirmish.swipe(way, spent)
	var outward := side != 0 and (side > 0) != hud.controls.stick
	if side and (outward or hud.controls.beyond(screen) or up and spent < 170):
		_held.erase(index)
		_fan(false)
		if world.dodge(side):
			_spent[index] = true
	elif up:
		_held.erase(index)
		if over:
			_take(over)
		elif way.length() > 24.0 or held[3]:
			_fan(false)      # relâché à côté, ou second appui sur le bouton


## Bouton du prototype : il répond au lever, ou après un court appui, pour laisser partir un balayage.
func _push(which: StringName) -> void:
	match which:
		&"special": _start_special()
		&"reload": world.reload()


func _start_special() -> void:
	if world.special():
		if world.finish.kind == &"scope":
			# Les doigts déjà posés ne visent pas et ne tirent pas : il faut en reposer un.
			_presses.clear()
			_drag = -1


func _wandered(index: int) -> bool:
	var at: Vec = _trail[index][-1][1] if _trail.get(index) else _held[index][2]
	return Vec.span(at.x - _held[index][2].x, at.y - _held[index][2].y) > 8.0


## Balayage d'un doigt quelconque : -1, 1, ou 0. Celui qui déplace Vesper doit être plus vif.
func _swept(index: int, at: Vec) -> int:
	var now := Time.get_ticks_msec()
	var trail: Array = _trail.get_or_add(index, [])
	trail.append([now, at])
	while trail.size() > 1 and now - trail[0][0] > Skirmish.FLICK.time:
		trail.pop_front()
	var way := Vector2(at.x - trail[0][1].x, at.y - trail[0][1].y)
	if _spent.has(index):
		if absf(way.x) < Skirmish.FLICK.rest:
			_spent.erase(index)
		return 0
	var side := Skirmish.flick(way)
	var from: Array = _held[index] if _held.has(index) else _presses.get(index, []) if index != _drag else []
	if not side and from:
		var start: Vec = from[2] if _held.has(index) else from[1]
		side = Skirmish.swipe(Vector2(at.x - start.x, at.y - start.y), now - (from[1] if _held.has(index) else from[0]))
	return side


## Lunette : le décor grossit autour du point visé. Le cadre ne sort pas de l'image.
func _scoped(delta: float) -> void:
	var aims := world.finish.kind == &"scope"
	var on := playing and (aims or world.finish.kind == &"echo")
	_zoom = move_toward(_zoom, 1.0 if on else 0.0, delta / .16)
	hud.controls.lens = Vector3.ZERO
	stage.scale = Vector2.ONE
	if _zoom <= 0.0:
		return
	var k := lerpf(1.0, Finisher.SCOPE.zoom, smoothstep(0.0, 1.0, _zoom))
	var size := get_viewport_rect().size
	var at := world.finish.sight
	var corner := Vector2(clampf(size.x / 2.0 - at.x * k, size.x - 400.0 * k, 0.0), size.y * .42 - at.y * k)
	stage.scale = Vector2(k, k)
	stage.position = stage.position.lerp(corner, smoothstep(0.0, 1.0, _zoom))
	var got := world.finish.seen(world) if on and aims else [null, false, false]
	hud.controls.lens = Vector3(stage.position.x + at.x * k, stage.position.y + at.y * k, _zoom)
	hud.controls.lens_state = &"head" if got[1] else &"body" if got[0] else &"steel" if got[2] else &""
	hud.controls.lens_word = "" if aims or world.finish.echo.is_empty() else world.finish.echo.word
	if hud.controls.lens_word:
		hud.controls.lens_state = world.finish.echo.sort


## Lieu musical : le menu, l'atelier ou le niveau.
func _place() -> StringName:
	var page := screens.page
	if page in [&"help", &"confirm"]:
		page = _from
	return &"menu" if page in [&"menu", &"options", &"won", &"credits", &"licenses"] else &"shop" if page in [&"shop", &"done"] else &"level"


func _simulate() -> void:
	if world.dodge_left > 0.0:
		_target = Yard.project(world.hero.pos)      # il ne revient pas sur ses pas
	if _drag >= 0:
		world.follow_target(Yard.inverse(_target))
	else:
		var way := Vector2(_key(KEY_RIGHT) - _key(KEY_LEFT), _key(KEY_DOWN) - _key(KEY_UP))
		if way != Vector2.ZERO:
			way = way.normalized() * 100.0
			world.follow_target(Vec.new(world.hero.pos.x + way.x, world.hero.pos.y + way.y))
	if settings.on(&"stick") and world.duel_left <= 0.0:
		var aim := hud.controls.aim()
		world.aim_toward(aim.x, aim.y)
	world.step()
	stage.capture(world)
	stage.consume(world)
	sound.consume(world)
	jolt.consume(world, _clock)
	if world.phase == &"playing":
		return
	playing = false
	_release()
	var won := world.phase == &"levelComplete"
	sound.finish(won)
	if not trials:
		campaign.settle()
	if staged and not trials:
		_close_level(won)
		return
	if not won:
		# Laisse voir la chute, sauf s'il est déjà parti ailleurs.
		var fallen := world
		await get_tree().create_timer(Gunman.FALL).timeout
		if world != fallen or playing or screens.page != &"":
			return
	if not trials:
		var after: Array = Scenes.after(campaign.place, campaign.done, campaign.hero.choices) if scenes_on and won and not campaign.replay else []
		if after:
			# Le temps de voir tomber le dernier ennemi.
			var last := world
			await get_tree().create_timer(1.2).timeout
			if world != last or playing or screens.page != &"" or campaign.phase != &"done":
				return
		_show(campaign.phase)
		screens.shelter()
		play_scene(after)
		return
	hud.ask("Ligne sécurisée" if won else "Vesper est tombé",
		"Score %d\n%d éliminations, série de %d" % [world.score, world.kills, world.max_combo], "Rejouer")


## Fin de combat : la chute, le bandeau, puis la page de résultat sous le noir.
func _close_level(won: bool) -> void:
	var title := "Vesper à terre" if not won else "Quête accomplie" if Route.find(campaign.place).has("after") else "Lieu libéré"
	var after: Array = Scenes.after(campaign.place, campaign.done, campaign.hero.choices) if scenes_on and won and not campaign.replay else []
	var fallen := world
	curtain.exit(won, _level.title, title, func() -> void:
		if world != fallen or playing or screens.page != &"":
			return
		_show(campaign.phase)
		screens.shelter(.4 if won else .6)
		play_scene(after))


# -------------------------------------------------- toucher, comme input.ts

func _release() -> void:
	_drag = -1
	_presses.clear()
	_held.clear()
	_trail.clear()
	_spent.clear()
	_fan(false)
	hud.controls.release()


func _key(code: Key) -> int:
	return int(Input.is_physical_key_pressed(code))


func _scene(at: Vector2) -> Vec:
	return Vec.new(at.x, at.y + _top)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ESCAPE: _back()
			KEY_SPACE when playing: _start_special()
			KEY_D when playing: world.start_duel()
			KEY_C when playing: world.swap()
			KEY_R when playing: world.reload()
			KEY_Q when playing: world.dodge(-1)
			KEY_E when playing: world.dodge(1)
		return
	if not playing:
		return
	if event is InputEventScreenTouch:
		var point := _scene(event.position)
		if event.pressed and world.finish.kind == &"echo":
			world.finish.left = 0.0      # le résultat est lu : retour au combat
			return
		if event.pressed:
			_trail[event.index] = [[Time.get_ticks_msec(), point]]
			_spent.erase(event.index)
			var button := hud.controls.under(event.position) if world.tactic and world.finish.kind != &"scope" else &""
			if hud.controls.fan:
				var leaf := hud.controls.leaf(event.position)
				if leaf:
					_take(leaf)
					return
				if (point.x > 200.0) != hud.controls.stick and button != &"weapon":
					_fan(false)
					if not button:
						# À côté : rien ne change et rien n'est visé, mais le doigt peut encore esquiver.
						_presses[event.index] = [Time.get_ticks_msec(), point, true]
						return
			if button:
				_held[event.index] = [button, Time.get_ticks_msec(), point, hud.controls.fan]
				if button == &"weapon":
					_fan(true)
				return
			match hud.controls.under(event.position):
				&"duel":
					world.start_duel()
					return
				&"special":
					world.special()
					return
				&"weapon":
					world.swap()
					return
				&"reload":
					world.reload()
					return
			if world.duel_left > 0.0 and world.finish.kind != &"scope":
				# Pendant le Duel, toucher un ennemi le marque au lieu de le viser.
				var prey := Yard.foe_at(point, world.foes)
				if prey:
					world.mark(prey)
					return
			elif world.finish.kind != &"scope" and hud.controls.grab(event.index, event.position):
				return
			_presses[event.index] = [Time.get_ticks_msec(), point]
			if _drag < 0 and world.finish.kind != &"scope" and not (world.tactic and point.x > 200.0):
				_drag = event.index
				_last = point
				_target = Yard.project(world.hero.pos)
			return
		_trail.erase(event.index)
		_spent.erase(event.index)
		if _held.has(event.index):
			var held: Array = _held[event.index]
			if held[0] == &"weapon":
				if event.canceled:
					_held.erase(event.index)
					_fan(false)
				else:
					_slide_fan(event.index, point, event.position, true)
				return
			_held.erase(event.index)
			if not event.canceled and hud.controls.under(event.position) == held[0]:
				_push(held[0])
			return
		if hud.controls.finger == event.index:
			hud.controls.release()
			return
		if world.finish.kind == &"scope":
			# Lunette : lever le doigt tire.
			# Un simple effleurement ne tire pas : il passe à la cible suivante.
			var press: Array = _presses.get(event.index, [])
			if press and not event.canceled and (Time.get_ticks_msec() - press[0] > 250 or Vec.span(point.x - press[1].x, point.y - press[1].y) > 8.0):
				world.finish.release = true
			elif press and not event.canceled:
				world.finish.turn(world)
			_presses.erase(event.index)
			return
		if _presses.has(event.index) and not event.canceled:
			var press: Array = _presses[event.index]
			if Time.get_ticks_msec() - press[0] <= TAP_TIME and Vec.span(point.x - press[1].x, point.y - press[1].y) <= TAP_SLOP:
				var foe := Yard.foe_at(point, world.foes)
				if world.tactic:
					if press.size() < 3:
						world.designate(point)
				elif foe:
					world.select_target(-1 if foe.id == world.target_id else foe.id)
		_presses.erase(event.index)
		if event.index == _drag:
			_drag = -1
	elif event is InputEventScreenDrag and world.finish.kind == &"scope":
		if _presses.has(event.index):
			world.finish.pull(event.relative)
	elif event is InputEventScreenDrag and event.index == hud.controls.finger:
		hud.controls.pull(event.position)
	elif event is InputEventScreenDrag and world.tactic:
		# Prototype : n'importe quel doigt esquive d'un balayage, dans les deux sens.
		if _held.has(event.index) and _held[event.index][0] == &"weapon":
			_slide_fan(event.index, _scene(event.position), event.position, false)
			return
		var side := _swept(event.index, _scene(event.position))
		if side and world.dodge(side):
			_spent[event.index] = true
			_presses.erase(event.index)
			_held.erase(event.index)
		if event.index == _drag:
			_steer(event)
	elif event is InputEventScreenDrag and event.index == _drag:
		_steer(event)


## Le doigt déplace Vesper d'autant.
func _steer(event: InputEventScreenDrag) -> void:
	var point := _scene(event.position)
	var r := world.hero.radius
	_target = Yard.constrain(Vec.new(_target.x + point.x - _last.x, _target.y + point.y - _last.y), r)
	_last = point
