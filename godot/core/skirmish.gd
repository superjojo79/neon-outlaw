class_name Skirmish
extends RefCounted
## Prototype du combat tactique, dans l'arène du Terrain d'essai seulement : un niveau
## l'active par « tactique ». Tous les réglages sont ici. Distances en mètres, durées en secondes.
##
## Vesper ne tire que sur la cible choisie, ennemi ou baril. Les ennemis courent d'un abri
## à l'autre, sortent pour viser, et changent de place. Les abris cèdent, les barils sautent.

# ------------------------------------------------------- à trancher à l'essai

## La cible tombe : &"stop", Vesper cesse le feu ; &"next", il passe à l'ennemi le plus proche.
static var on_fall := &"stop"
## Changement d'arme : &"stop", il cesse le feu ; &"keep", il garde sa cible.
static var on_swap := &"stop"

# ------------------------------------------------------------------- ennemis

## pace : course. near, far : distance recherchée. covers : se met à l'abri. lead : visée
## visible avant le tir. after : pause après le tir. shots : tirs avant de changer de place.
const MINDS := {
	&"bandit": {pace = 4.6, near = 8.0, far = 17.0, covers = true, lead = .60, after = .25, shots = 2},
	&"masked": {pace = 4.2, near = 9.0, far = 16.0, covers = true, lead = .70, after = .30, shots = 2},
	&"robot": {pace = 2.6, near = 7.5, far = 13.0, covers = false, lead = .75, after = .45, shots = 2},
	&"enforcer": {pace = 3.4, near = 4.5, far = 7.5, covers = false, lead = .70, after = .50, shots = 1},
	&"sniper": {pace = 3.6, near = 15.0, far = 24.0, covers = true, lead = 1.10, after = .40, shots = 2},
	# Vane a ses propres règles (vane.gd) : seule `lead` sert ici, à l'anneau d'annonce.
	&"cavalier": {pace = 2.6, near = 8.0, far = 24.0, covers = false, lead = .9, after = .45, shots = 2},
	&"vane": {pace = 5.6, near = 8.0, far = 18.0, covers = false, lead = .95, after = .35, shots = 2},
	# Le drone et la Veuve ont leurs règles (drone.gd, veuve.gd) : seule `lead` de la Veuve sert, à l'anneau.
	&"drone": {pace = 2.4, near = 7.0, far = 11.0, covers = false, lead = 1.0, after = .5, shots = 1},
	&"veuve": {pace = 4.6, near = 12.0, far = 30.0, covers = false, lead = 1.25, after = .7, shots = 1},
	&"sloane": {pace = 3.4, near = 1.0, far = 3.0, covers = false, lead = .9, after = .7, shots = 1},
	&"baron": {pace = 3.0, near = 1.0, far = 3.0, covers = false, lead = .9, after = .7, shots = 1},
	# Cole tient les abris ; ses gestes propres sont dans cole.gd.
	&"marshal": {pace = 3.2, near = 8.0, far = 15.0, covers = true, lead = .85, after = .45, shots = 2},
}
## Le sniper reste au loin : il ne se rapproche jamais, ne vient ni de flanc ni dans le dos, change de poste
## après ses tirs, et recule si Vesper passe sous `flee` mètres (au plus toutes les `again` secondes).
const ALOOF := {&"sniper": {flee = 10.0, again = 4.0, enter = 12.0}}
## Arme de poing des tireurs d'élite : Vesper à moins de `near` mètres, ils tirent trois balles en éventail,
## vite. Ils ne viennent toujours pas au contact ; c'est foncer sur eux qui coûte.
const SIDEARM := {near = 7.0, lead = .5, spread = .2, harm = 1.3}
## Mode « Aguerri » des réglages, éteint par défaut : dégâts reçus multipliés par `harm`, visées par `lead`.
const VETERAN := {harm = 1.3, lead = .8}


static func lead(world: World, seconds: float) -> float:
	return seconds * (VETERAN.lead if world.veteran else 1.0) * world.foe_haste * (Heat.BLIND if Heat.on(world) and Heat.steamed(world) else 1.0) * (Power.BLIND if Power.dark(world) else 1.0)


## Le frisson. `low` : part de vie sous laquelle le danger se voit et s'entend.
const DANGER := {low = .30}
## Balle frôlée : à `near` pixels du corps sans le toucher ; au plus une récompense toutes les `every` secondes.
## La part de jauge reste petite : rester à découvert ne doit pas rapporter.
const GRAZE := {near = 11.0, every = 2.0, gauge = .02}
## Dernier assaut, à la dernière vague : visées `lead`, abris usés `wreck` fois plus vite par les balles
## ennemies, ennemis `press` mètres plus près, et `flank` fois plus attirés par ses flancs.
const ASSAULT := {lead = .92, wreck = 1.25, press = .75, flank = 2.0}
const BOSSES := [&"boss", &"marshal", &"cavalier", &"vane", &"veuve", &"sloane", &"baron"]
const CALM_PLACE := "arc1-camp"      # le camp apprend à jouer : pas d'assaut


static func danger(world: World) -> bool:
	return world.tactic and world.hero.hp > 0.0 and world.hero.hp < world.hero.max_hp * DANGER.low


## La dernière vague presse Vesper. Si un chef la compose, c'est la précédente qui le fait aussi.
static func assault(world: World) -> bool:
	if not world.tactic or world.wave_count < 3 or world.config.get("id", "") == CALM_PLACE or not world.config.has("waves"):
		return false
	var last: Dictionary = world.config.waves[-1]
	var led: bool = last.order.any(func(t: StringName) -> bool: return t in BOSSES)
	return world.wave >= world.wave_count - (1 if led else 0)


const SHOOTERS := 2          # ennemis qui visent en même temps
const STAGGER := .35         # écart entre deux débuts de visée
const HIDE := [.6, 1.4]      # attente à l'abri, tirée au hasard entre les deux
const PATIENCE := 1.0        # attente d'un tour de tir, à découvert
const STAY := 7.0            # jamais plus longtemps à la même place
const PRESS := 1.2           # chaque changement de place le rapproche d'autant
const BYPASS := [-1.2, 1.8, 3.5, 5.0, 7.0]   # sans aucune vue sur lui : distances d'approche, ou dans son dos
## Vesper fonce sur lui : à moins de `near` mètres, il s'arrête et tire d'instinct, visée réduite à `lead`
## fois la sienne, sans attendre son tour ; `rest` : pause entre deux de ces tirs.
const SNAP := {near = 5.0, lead = .6, rest = .9, shooters = 3}
const FLOOR := 6.0           # sans jamais venir plus près
const APART := 1.6           # entre deux ennemis
const LANES := [-2.3, -1.15, 0.0, 1.15, 2.3]

# ------------------------------------------------------------------ arrivées

## Personne ne surgit de nulle part : chaque ennemi sort d'un des points d'entrée du
## niveau (« entrees »), assez grand pour lui, après un signal de `WARN` secondes.
const WARN := {&"flank": 1.0, &"door": .7, &"cover": .8, &"teleport": 1.0}
const TELEPORTS := [&"robot"]    # le seul type qui se téléporte
const NEAR := [4.2, 5.8]         # arrivée proche, devant Vesper : à portée utile du fusil à pompe
const CLOSE := 7.0               # en deçà, une arrivée compte comme proche
const CLOSE_GAP := 7.0           # secondes entre deux arrivées proches, une seule à la fois
const REAR_ROOM := 1.5           # recul minimal de Vesper pour qu'on arrive derrière lui
const REAR_LEAD := .3            # visée plus longue de qui tire dans son dos
const REAR_LANES := [-1.4, -.5, .5, 1.4]
const DAZE := .5                 # après l'arrivée proche, avant de pouvoir viser
const CLOSE_RANGE := [3.6, 8.0]  # il reste ensuite à cette distance

## Aucun ennemi ne reste introuvable ni intouchable. Quand il n'en reste que `last` et que Vesper ne peut pas
## toucher l'un d'eux, un repère le signale après `mark` secondes. S'il le vise et que ses balles sont arrêtées
## pendant `wait` secondes en tout, celui-là est débusqué : il quitte son abri et vient se poster
## où les balles de Vesper passent, le temps d'y tirer.
## Passé dans le dos, il peut errer au fond, hors de l'écran, sans jamais trouver de ligne de tir : parmi les
## derniers, après `rear` secondes sans tirer, il est débusqué de la même façon, devant Vesper.
const HUNT := {last = 2, mark = 3.0, wait = 6.0, rear = 10.0}

# --------------------------------------------------------------------- décor

const HOLD := {&"tank": 20.0, &"cell": 90.0, &"valve": 150.0, &"grave": 3.0, &"crate": 130.0, &"barrier": 200.0, &"barrel": 20.0, &"steel": 1.0, &"glass": Ricochet.HOLD, &"civil": 3.0, &"chained": 3.0, &"fuse": 1.0}   # résistance ; l'acier ne cède jamais
## Effet des balles de Vesper sur un abri : le fusil à pompe déloge.
const WALL := {&"revolver": 1.0, &"dual": .6, &"shotgun": 1.7, &"carbine": 1.2}
const BLAST := 3.0           # rayon de l'explosion
const EDGE := .4             # part des dégâts au bord
const HARM := {hero = 38.0, foe = 85.0, cover = 110.0}
const FUSE := .16            # retard d'un baril touché par l'explosion d'un autre
const LEAN := Vector2(.95, 1.5)   # Vesper est à l'abri derrière une caisse : écart, profondeur
## Il s'y baisse seul, sans cible ou le temps de recharger ; avec une cible il se découvre.
const DUCK := {sink = .66, pace = 6.0, up = .35}   # abaissement, allure du geste, seuil pour tirer
const PEEK := 1.55           # découvert, il montre la tête et les épaules : on vise là, en mètres
const FLANK := 3.0           # Vesper à l'abri : préférence des ennemis pour une place qui le prend de flanc

# ------------------------------------------------------------------- esquive

## Le pouce droit balaie : glissade s'il y a un abri de ce côté, roulade sinon.
## Roulade : pas de tir ; elle protège, puis ne protège plus pendant `wait`, mais répond
## toujours. Glissade : tir permis, aucune protection, corps bas et penché en arrière.
const ROLL := {time = .42, far = 2.1, guard = .36, wait = 3.0}
const SLIDE := {pace = 6.0, reach = 3.2, depth = 2.4, lean = .95, sink = .30, ease = .18}
const BREATH := .15          # entre deux esquives
const SWIPE := 30.0          # balayage : écart minimal en travers, sur un écran large de 400
const SWIPE_TIME := 300      # en millisecondes au plus
## Le doigt qui déplace Vesper esquive aussi, d'un coup sec : `far` en travers en moins de `time` ms.
## Il doit ensuite ralentir, à moins de `rest`, avant d'en refaire un.
const FLICK := {far = 70.0, time = 120, rest = 18.0}
const STRAIGHT := 1.4        # nettement plus en travers qu'en hauteur

# --------------------------------------------------------------------- armes

## Éventail des armes ouvert : le temps ralentit à `slow`, au plus `full` secondes. Fermé, cette réserve
## revient de `back` par seconde : l'ouvrir et le fermer sans cesse n'arrête pas le jeu.
const WHEEL := {slow = .3, full = 1.0, back = .1}

## stock : balles de réserve. spoil : balles rendues par ennemi abattu.
## reload : rechargement demandé au bouton avant d'être à vide. dry : automatique, à vide.
const AMMO := {
	&"revolver": {clip = 6, stock = -1, reload = .9, dry = 1.8, spoil = 0},
	&"dual": {clip = 14, stock = 42, reload = 1.1, dry = 2.2, spoil = 5},
	&"shotgun": {clip = 6, stock = 8, reload = 1.2, dry = 2.4, spoil = 1},
	&"carbine": {clip = 5, stock = 10, reload = 1.3, dry = 2.6, spoil = 1},
}
## Recharger trop tôt, avec plus de `half` du chargeur, prévient ; recommencer dans les
## `within` secondes enraye cette arme pour `jam` secondes. Règle fixe, sans hasard.
const HASTE := {half = .5, within = 6.0, jam = 2.5}
const COVERED := .8          # à l'abri, recharge plus courte
const FEW := .34             # part du chargeur sous laquelle le compteur alerte
## Un problème par ennemi : l'arme qui y répond le mieux, et ce que valent les autres, jamais rien.
## Le bandit va vite et vient en groupe, l'enforcer avance blindé, le sniper reste loin, le robot encaisse.
const WOUND := {
	&"bandit": {&"dual": 1.1, &"revolver": .85, &"shotgun": .9, &"carbine": .85},
	&"cavalier": {&"carbine": 1.25, &"shotgun": .8},
	&"drone": {&"dual": 1.3, &"revolver": 1.0, &"carbine": .9, &"shotgun": .7},
	&"veuve": {&"carbine": 1.3, &"shotgun": .8},
	&"masked": {&"carbine": 1.2, &"dual": 1.0, &"revolver": 1.0, &"shotgun": .9},
	&"robot": {&"carbine": 1.6, &"shotgun": 1.15, &"revolver": .7, &"dual": .5},
	&"enforcer": {&"shotgun": 1.8, &"carbine": .9, &"revolver": .6, &"dual": .5},
	&"sniper": {&"carbine": 2.0, &"revolver": .85, &"dual": .8, &"shotgun": .8},
}


class Ammo:
	var clip := {}
	var stock := {}
	var left := 0.0          # rechargement en cours, pour l'arme en main
	var span := 1.0          # sa durée totale
	var pace := 1.0          # Détente réflexe : facteur de durée
	var now := 0.0
	var sheltered := false
	var hasty := {}          # date de la dernière recharge trop précoce, par arme
	var jammed := {}         # fin de l'enrayage, par arme : il court même rangée
	var size := {}           # chargeur, par arme : les ajouts l'agrandissent
	var reserve := {}        # réserve au départ et au plus, par arme ; -1 : sans limite

	func _init() -> void:
		for id: StringName in AMMO:
			clip[id] = AMMO[id].clip
			stock[id] = AMMO[id].stock
			size[id] = AMMO[id].clip
			reserve[id] = AMMO[id].stock

	## Ajout de boutique ou trophée : `clip` cartouches de plus au chargeur, `spare` en réserve.
	func enlarge(id: StringName, more_clip: int, spare: int) -> void:
		size[id] += more_clip
		clip[id] += more_clip
		if reserve[id] >= 0:
			reserve[id] += spare
			stock[id] += spare

	func dry(id: StringName) -> bool:
		return clip[id] == 0 and stock[id] == 0

	func ready(id: StringName) -> bool:
		return left <= 0.0 and clip[id] > 0 and not jam(id)

	func jam(id: StringName) -> bool:
		return now < jammed.get(id, -INF)

	## Le chargeur est encore trop plein pour recharger sans risque.
	func early(id: StringName) -> bool:
		return clip[id] > size[id] * HASTE.half

	## Une recharge de plus maintenant enrayerait l'arme.
	func risky(id: StringName) -> bool:
		return early(id) and clip[id] < size[id] and now - hasty.get(id, -INF) < HASTE.within

	func ask(id: StringName, time: float, covered: bool) -> void:
		now = time
		sheltered = covered
		if jam(id) or clip[id] >= size[id] or stock[id] == 0:
			return
		if risky(id):
			jammed[id] = now + HASTE.jam
			hasty.erase(id)
			return
		if early(id):
			hasty[id] = now
		load_up(id)

	func take(id: StringName) -> void:
		clip[id] -= 1
		if clip[id] == 0:
			load_up(id)

	func load_up(id: StringName) -> void:
		if left <= 0.0 and clip[id] < size[id] and stock[id] != 0:
			span = (AMMO[id].reload if clip[id] > 0 else AMMO[id].dry) * (COVERED if sheltered else 1.0) * pace
			left = span

	func tick(id: StringName, dt: float) -> void:
		if left > 0.0:
			left = maxf(0.0, left - dt)
			if left == 0.0:
				var need: int = size[id] - clip[id]
				var got: int = need if stock[id] < 0 else mini(need, stock[id])
				clip[id] += got
				if stock[id] > 0:
					stock[id] -= got
		elif clip[id] == 0:
			load_up(id)

	## L'arme rangée garde son chargeur ; le rechargement interrompu est perdu.
	func put_away() -> void:
		left = 0.0

	func gain() -> void:
		for id: StringName in stock:
			if stock[id] >= 0:
				stock[id] = mini(stock[id] + AMMO[id].spoil, reserve[id])


class Mind:
	var path: Array[Vector2] = []   # coins à passer, puis le but
	var plan_at := -INF
	var snap := false        # tir d'instinct en cours
	var snap_at := -INF
	var blind := 0          # postes de suite sans vue sur Vesper
	var flee_at := -INF     # sniper : prochain recul permis
	var state := &"choose"
	var cover := -1          # abri choisi, -1 : à découvert
	var goal := Vector2.ZERO # où il va
	var peek := Vector2.ZERO # d'où il tire
	var left := 0.0          # reste de l'attente en cours
	var stay := 0.0          # temps passé à cette place
	var shots := 0
	var moves := 0
	var close := false       # arrivé tout près : il y reste
	var lob := Vector2.INF   # grenade en préparation : son point de chute
	var rear := false        # passé derrière Vesper
	var heavy := false       # Cole : la salve préparée est un tir ajusté
	var unseen := 0.0        # depuis combien de temps Vesper ne peut pas le toucher (les derniers seulement)
	var close_shot := false  # tireur d'élite : la salve préparée part de son arme de poing
	var blocked := 0.0       # dont le temps passé à le viser pour rien
	var flushed := false     # débusqué : à découvert jusqu'à son prochain tir
	var quiet := 0.0         # dans le dos, depuis combien de temps il n'a pas tiré (les derniers seulement)
	var again := false       # Cole : second tir ajusté en cours
	var salvos := 0          # Cole : salves depuis la dernière recharge


## Sens d'un balayage : -1, 1, ou 0 si ce n'en est pas un. Un toucher bouge moins de 12.
static func swipe(way: Vector2, spent: int) -> int:
	return int(signf(way.x)) if absf(way.x) >= SWIPE and absf(way.x) >= STRAIGHT * absf(way.y) and spent <= SWIPE_TIME else 0


static func flick(way: Vector2) -> int:
	return int(signf(way.x)) if absf(way.x) >= FLICK.far and absf(way.x) >= STRAIGHT * absf(way.y) else 0


## Corps en glissade : [penché, en radians, abaissé, en mètres], de rien à tout et retour.
static func low(world: World) -> Vector2:
	if world.dodge_kind != &"slide":
		return Vector2(0.0, DUCK.sink * smoothstep(0.0, 1.0, world.ducked))
	var part := 1.0 - world.dodge_left / world.dodge_time
	var full := smoothstep(0.0, 1.0, minf(part, 1.0 - part) / float(SLIDE.ease))
	return Vector2(-world.dodge_way * float(SLIDE.lean), SLIDE.sink) * full


## Où glisser de ce côté pour finir derrière un abri, sinon l'infini.
static func haven(world: World, way: int) -> Vector2:
	var me := Footing.metres(world.hero.pos)
	var own := shelter(world)
	var best := Vector2.INF
	for c in world.cover:
		var at := Footing.metres(c.pos)
		var hide := Vector2(at.x, at.y + Footing.HERO.y + .12)
		var gap := (hide.x - me.x) * way
		if c == own or not shields(c) or gap < .4 or gap > SLIDE.reach or absf(hide.y - me.y) > SLIDE.depth:
			continue
		if me.distance_to(hide) < me.distance_to(best):
			best = hide
	return best


## Ennemi derrière Vesper : le revolver seul l'atteint, par-dessus l'épaule.
static func behind(world: World, foe: Body.Foe) -> bool:
	var feet := Yard.project(world.hero.pos)
	var at := Yard.project(foe.pos)
	return Yard.rear(Vector2(at.x - feet.x, at.y - Yard.height(at.y, world._chest(foe)) - feet.y), Yard.width(feet.y, &"hero"))


static func wound(type: StringName, weapon: StringName) -> float:
	return WOUND.get(type, {}).get(weapon, 1.0)


static func spot(at: Vector2) -> Vec:
	return Vec.new(at.x / Footing.X, at.y / Footing.Y)


static func _middle(world: World) -> float:
	return world.config.width / 2.0 * Footing.X


## Voit-il Vesper depuis `at` ? L'abri que Vesper touche ne compte pas : ils tirent dessus.
static func clear(world: World, type: StringName, at: Vector2, strict := false) -> bool:
	var feet := Yard.project(spot(at)).to_vector()
	var hero := Yard.project(world.hero.pos).to_vector()
	var chest := world.hero_chest()
	return not world._blocked(&"enemyBullet", Yard.aimed_muzzle(feet, type, chest), feet.y, Vec.new(chest.x, chest.y), hero.y, world.cover if strict else open(world))


## Les couverts, sans l'abri que touche Vesper.
static func open(world: World) -> Array[Body]:
	var own := shelter(world)
	if own and own.sort == &"steel" and world.ducked >= .5:
		return world.cover      # tirer sur l'acier ne mène à rien : il faut le contourner
	return world.cover.filter(func(c: Body) -> bool: return c != own) if own else world.cover


## Ce derrière quoi on peut s'abriter : ni un baril, ni une paroi de verre, ni un civil.
static func shields(c: Body) -> bool:
	return c.hp > 0.0 and c.sort not in [&"barrel", &"glass", &"civil", &"chained", &"fuse", &"tank", &"cell", &"valve", &"grave"]


## L'abri debout juste devant Vesper, sinon rien. Un baril n'en est pas un.
static func shelter(world: World) -> Body:
	var me := Footing.metres(world.hero.pos)
	for c in world.cover:
		var gap := me - Footing.metres(c.pos)
		if shields(c) and absf(gap.x) < LEAN.x and gap.y > 0.0 and gap.y < LEAN.y:
			return c
	return null


# ------------------------------------------------------------ choix d'une place

static func _choose(world: World, foe: Body.Foe) -> void:
	var mind: Mind = foe.mind
	if mind.flushed:
		_flush(world, foe)
		return
	var plan: Dictionary = MINDS[foe.type]
	var me := Footing.metres(foe.pos)
	var hero := Footing.metres(world.hero.pos)
	var half := Footing.half(foe.type)
	var walls := Footing.walls(world.cover, half)
	var middle := _middle(world)
	var aloof := ALOOF.has(foe.type)
	var push := assault(world) and foe.type not in BOSSES
	var press := 0.0 if aloof or foe.type == Gas.TYPE else mind.moves * PRESS + (float(ASSAULT.press) if push else 0.0)      # le lanceur garde ses distances
	var near := maxf(FLOOR, plan.near - press)
	var far := maxf(near + 3.0, plan.far - press)
	if aloof:
		# Vesper a avancé : le fond du terrain est la seule limite.
		near = minf(near, maxf(1.0, (hero.y - .8) * .6))
	if mind.close:
		near = CLOSE_RANGE[0]
		far = CLOSE_RANGE[1]
	var last := mind.cover
	var best := INF
	var own := shelter(world)
	mind.cover = -1
	mind.goal = me
	mind.peek = me
	if mind.rear:
		if me.y > hero.y + .6:
			var lanes := REAR_LANES.filter(func(x: float) -> bool: return absf(middle + x - hero.x) > .8 and absf(middle + x - me.x) > .3)
			if lanes:
				mind.goal = Vector2(middle + lanes[int(world._rng.between(0.0, lanes.size() - .001))], me.y)
				mind.peek = mind.goal
			mind.state = &"go"
			mind.left = 2.0
			mind.shots = 0
			mind.stay = 0.0
			return
		mind.rear = false
	var spots: Array[Array] = []
	if plan.covers:
		for c in world.cover:
			if not shields(c) or c.id == last or _held(world, foe, c.id):
				continue
			var at := Footing.metres(c.pos)
			var base := c.base if c.base else Footing.CRATE
			var hide := Vector2(at.x + (base.x + base.y) / 2.0, at.y - base.z - half.y - .2)
			for side: float in [base.x - half.x - .3, base.y + half.x + .3]:
				spots.append([c.id, hide, Vector2(at.x + side, hide.y), 0.0])
	for lane: float in LANES:
		for away: float in ([hero.y - 1.2, hero.y - 3.2, near + .5] if aloof else [near + .5, (near + far) / 2.0, far - .5]):
			var at := Vector2(middle + lane, hero.y - away)
			spots.append([-1, at, at, 5.0 if plan.covers else 0.0])
	for place in spots:
		var hide: Vector2 = place[1]
		var stand: Vector2 = place[2]
		var away := hero.y - stand.y
		if stand.y < .8 or away < near or away > far or absf(stand.x - middle) > Blueprint.HALF - half.x:
			continue
		if place[0] < 0 and me.distance_to(stand) < 1.0 or Footing.blocked(hide, walls) or Footing.blocked(stand, walls) or _crowded(world, foe, stand):
			continue
		if not aloof and not clear(world, foe.type, stand):
			continue
		var cost: float = place[3] + me.distance_to(hide) + (2.5 if _risky(world, stand) else 0.0) + world._rng.between(0.0, 1.5)
		if aloof:
			cost += (0.0 if clear(world, foe.type, stand) else 12.0) + 6.0 * maxf(0.0, stand.y - me.y - .5)
		if own and not clear(world, foe.type, stand, true):
			cost += FLANK * (float(ASSAULT.flank) if push else 1.0)
		if cost < best:
			best = cost
			mind.cover = place[0]
			mind.goal = hide
			mind.peek = stand
	if best == INF and not aloof:
		# Aucune place ne voit Vesper : il vient le contourner de près, quitte à changer de couloir.
		for lane: float in LANES:
			for away: float in BYPASS:
				var at := Vector2(middle + lane, hero.y - away)
				if away < 0.0 and (absf(at.x - hero.x) < .9 or at.y > world.config.height * Footing.Y - .3):
					continue
				if at.y < .8 or me.distance_to(at) < 1.0 or Footing.blocked(at, walls) or _crowded(world, foe, at):
					continue
				var cost := world._rng.between(0.0, 3.0) + (0.0 if clear(world, foe.type, at) else 10.0)
				if cost < best:
					best = cost
					mind.goal = at
					mind.peek = at
					mind.rear = away < 0.0
	mind.blind = 0 if clear(world, foe.type, mind.peek) else mind.blind + 1
	mind.state = &"go"
	mind.left = 6.0
	mind.shots = 0
	mind.stay = 0.0
	mind.moves += 1


## L'un des derniers, visé trop longtemps pour rien : le voilà débusqué.
static func _hunt(world: World, foe: Body.Foe, mind: Mind, dt: float) -> void:
	var few: bool = world.arrivals.is_empty() and world.foes.size() <= HUNT.last
	mind.quiet = mind.quiet + dt if few and mind.rear else 0.0
	if mind.quiet >= HUNT.rear and foe.telegraph <= 0.0:
		_drive_out(world, foe, mind)
		return
	if not few or not world._masked(foe):
		mind.unseen = 0.0
		mind.blocked = 0.0
		return
	mind.unseen += dt
	if world.target_id == foe.id:
		mind.blocked += dt
	if mind.blocked < HUNT.wait or foe.telegraph > 0.0:
		return
	mind.blocked = 0.0      # nouvel essai s'il reste caché
	_drive_out(world, foe, mind)


static func _drive_out(world: World, foe: Body.Foe, mind: Mind) -> void:
	mind.quiet = 0.0
	mind.flushed = true
	mind.rear = false
	mind.close = false
	_flush(world, foe)


## La place à découvert la plus proche d'où les balles de Vesper l'atteignent, devant lui.
static func _flush(world: World, foe: Body.Foe) -> void:
	var mind: Mind = foe.mind
	var me := Footing.metres(foe.pos)
	var hero := Footing.metres(world.hero.pos)
	var half := Footing.half(foe.type)
	var walls := Footing.walls(world.cover, half)
	var middle := _middle(world)
	var chest := world._chest(foe)
	var best := INF
	mind.cover = -1
	mind.goal = me
	# Un tireur d'élite reste loin et n'avance pas, tant qu'une place le permet.
	for strict: bool in ([true, false] if ALOOF.has(foe.type) else [false]):
		for i in range(-8, 9):
			var x := middle + i * .3
			var y := 1.0
			while y < hero.y - 2.0:
				var at := Vector2(x, y)
				y += .8
				if strict and (at.y > me.y + .1 or hero.y - at.y < 8.5):
					continue
				var cost := me.distance_to(at) + (3.0 * maxf(0.0, 8.5 - hero.distance_to(at)) if ALOOF.has(foe.type) else 0.0)
				if cost >= best or absf(x - middle) > Blueprint.HALF - half.x or Footing.blocked(at, walls):
					continue
				# Vue franche : un pas à gauche ou à droite ne doit pas suffire à la perdre.
				if [-.12, 0.0, .12].any(func(side: float) -> bool:
						var seen := Yard.project(spot(at + Vector2(side, 0.0)))
						return world._screened(Vec.new(seen.x, seen.y - Yard.height(seen.y, chest)), seen.y)):
					continue
				best = cost
				mind.goal = at
		if best < INF:
			break
	mind.peek = mind.goal
	mind.state = &"go"
	mind.left = 6.0
	mind.shots = 0
	mind.stay = 0.0
	mind.moves += 1


static func _held(world: World, foe: Body.Foe, id: int) -> bool:
	return world.foes.any(func(f: Body.Foe) -> bool: return f != foe and f.hp > 0.0 and f.mind and (f.mind as Mind).cover == id)


static func _crowded(world: World, foe: Body.Foe, at: Vector2) -> bool:
	return world.foes.any(func(f: Body.Foe) -> bool: return f != foe and f.hp > 0.0 and f.mind and (f.mind as Mind).peek.distance_to(at) < APART)


## À découvert, ils évitent les barils ; un abri voisin d'un baril reste tentant.
static func _risky(world: World, at: Vector2) -> bool:
	return world.cover.any(func(c: Body) -> bool: return c.hp > 0.0 and c.sort == &"barrel" and Footing.metres(c.pos).distance_to(at) < BLAST * .7)


# ----------------------------------------------------------------- arrivées

## Réserve une entrée au prochain ennemi. Faux si aucune ne convient encore.
static func announce(world: World, type: StringName) -> bool:
	if type == &"gatling":
		return Gatling.announce(world)
	if type == &"veuve" or type == Sloane.TYPE or type == Drone.TYPE or type == Baron.TYPE:
		# Elle descend de ses rochers, le drone du ciel : toujours au fond.
		var chief := type == Sloane.TYPE or type == Baron.TYPE
		var side: float = 0.0 if chief else world._rng.between(-1.8, 1.8)
		world.arrivals.append({entry = {}, kind = &"door", type = type, at = Vector2(_middle(world) + side, world._rng.between(2.0, 6.0) + (7.0 if chief else 0.0)),
			cover = -1, close = false, left = 1.2, span = 1.2})
		return true
	if type == &"cavalier":
		world.arrivals.append({entry = {}, kind = &"door", type = type, at = Vector2(_middle(world) - float(Vane.RIDE.side), float(Vane.RIDE.line)),
			cover = -1, close = false, left = 1.2, span = 1.2})
		return true
	var shape := Tomb.body(Sewn.body(type))
	var me := Footing.metres(world.hero.pos)
	var walls := Footing.walls(world.cover, Footing.half(shape))
	var middle := _middle(world)
	var close_free: bool = world.time >= world.next_close and not world.foes.any(func(f: Body.Foe) -> bool: return f.hp > 0.0 and f.mind and (f.mind as Mind).close)
	var options: Array[Dictionary] = []
	var last: Array[Dictionary] = []       # Vesper s'est avancé jusqu'au fond : toute porte, même à sa hauteur
	var spare: Array[Dictionary] = []      # porte, si la téléportation n'a aucune place libre
	for entry: Dictionary in world.config.entries:
		if Yard.TALL[shape] > entry.tall or world.arrivals.any(func(a: Dictionary) -> bool: return a.entry == entry):
			continue
		var at := Vector2(middle + entry.get("x", 0.0), entry.get("y", 0.0) * Footing.Y)
		var cover := -1
		match entry.kind:
			&"door":
				pass
			&"flank":
				if ALOOF.has(shape) or not close_free or at.y < me.y + REAR_ROOM:
					continue
			&"cover":
				var c := world.cover_at(entry.cover)
				if not c or _held(world, null, c.id):
					continue
				var base := c.base if c.base else Footing.CRATE
				at = Footing.metres(c.pos) + Vector2((base.x + base.y) / 2.0, -base.z - Footing.half(shape).y - .2)
				cover = c.id
			&"teleport":
				if shape not in TELEPORTS or not close_free:
					continue
				at = Vector2(clampf(me.x + world._rng.between(-1.8, 1.8), middle - 2.4, middle + 2.4), me.y - world._rng.between(NEAR[0], NEAR[1]))
				if not clear(world, shape, at) or _risky(world, at):
					continue
		var close: bool = at.distance_to(me) < CLOSE
		if entry.kind == &"door" and at.distance_to(me) > 2.5:
			last.append({entry = entry, kind = entry.kind, type = type, at = at, cover = cover, close = false, left = WARN[entry.kind], span = WARN[entry.kind]})
		if ALOOF.has(shape) and me.y - at.y < ALOOF[shape].enter:
			if entry.kind == &"door":
				spare.append({entry = entry, kind = entry.kind, type = type, at = at, cover = cover, close = false, left = WARN[entry.kind], span = WARN[entry.kind]})
			continue
		if entry.kind != &"flank" and at.y > me.y - 3.0 or close and not close_free or entry.kind not in [&"door", &"flank"] and Footing.blocked(at, walls):
			continue
		(spare if entry.kind == &"door" and shape in TELEPORTS and close_free else options).append({entry = entry, kind = entry.kind, type = type, at = at, cover = cover, close = close, left = WARN[entry.kind], span = WARN[entry.kind]})
	if options.is_empty():
		options = spare
	if options.is_empty() and world.foes.is_empty() and world.arrivals.is_empty():
		options = last
	if options.is_empty():
		return false
	var chosen: Dictionary = options[int(world._rng.between(0.0, options.size() - .001))]
	if chosen.close:
		world.next_close = world.time + CLOSE_GAP
	world.arrivals.append(chosen)
	return true


static func arrive(world: World, dt: float) -> void:
	for a: Dictionary in world.arrivals.duplicate():
		a.left -= dt
		if a.left > 0.0:
			continue
		world.arrivals.erase(a)
		world._spawn(a.type)
		var foe: Body.Foe = world.foes[-1]
		if a.type == &"marshal":
			foe.hp = ceilf(foe.hp * Cole.HEALTH)
			foe.max_hp = foe.hp
		var mind := Mind.new()
		foe.mind = mind
		foe.fire_in = INF
		foe.pos = spot(a.at)
		foe.origin_x = foe.pos.x
		foe.vel = Vec.new()
		if a.type == &"cavalier":
			Vane.enter(world, foe)
			world.events.append({type = &"arrival", kind = a.kind, foe = foe, pos = foe.pos.copy()})
			continue
		if a.type == Baron.TYPE:
			Baron.enter(world, foe)
			world.events.append({type = &"arrival", kind = a.kind, foe = foe, pos = foe.pos.copy()})
			continue
		if a.type == Sloane.TYPE:
			Sloane.enter(world, foe)
			world.events.append({type = &"arrival", kind = a.kind, foe = foe, pos = foe.pos.copy()})
			continue
		if a.type == &"veuve":
			Veuve.enter(world, foe)
			world.events.append({type = &"arrival", kind = a.kind, foe = foe, pos = foe.pos.copy()})
			continue
		if a.type == Drone.TYPE:
			foe.hp = ceilf(foe.hp * Drone.HEALTH)
			foe.max_hp = foe.hp
			Drone.enter(world, foe)
			world.events.append({type = &"arrival", kind = a.kind, foe = foe, pos = foe.pos.copy()})
			continue
		if a.type == &"gatling":
			Gatling.enter(world, foe)
			world.events.append({type = &"arrival", kind = a.kind, foe = foe, pos = foe.pos.copy()})
			continue
		mind.close = a.close
		mind.goal = a.at
		mind.peek = a.at
		match a.kind:
			&"flank":
				mind.state = &"enter"
				mind.left = 3.0
				mind.rear = true
				var x := signf(a.at.x - _middle(world)) * 1.4
				if absf(_middle(world) + x - Footing.metres(world.hero.pos).x) < .8:
					x *= -.35
				mind.goal = Vector2(_middle(world) + x, a.at.y)
			&"door":
				mind.state = &"enter"
				mind.left = 4.0
				mind.goal = Vector2(_middle(world) + signf(a.at.x - _middle(world)) * 2.3, a.at.y)
			&"cover":
				mind.state = &"hide"
				mind.left = DAZE
				foe.crouch = 1.0
				var c := Tactics._standing(world.cover, a.cover)
				if not c:
					mind.state = &"choose"
				else:
					mind.cover = a.cover
					var base := c.base if c.base else Footing.CRATE
					var side := 1.0 if c.pos.x < world.hero.pos.x else -1.0
					var step := (base.y if side > 0.0 else -base.x) + Footing.half(foe.type).x + .3
					mind.peek = Vector2(Footing.metres(c.pos).x + side * step, a.at.y)
			&"teleport":
				mind.state = &"land"
				mind.left = DAZE
		world.events.append({type = &"arrival", kind = a.kind, foe = foe, pos = foe.pos.copy()})


# ----------------------------------------------------------------- un ennemi

static func update(world: World, foe: Body.Foe, dt: float) -> void:
	if not foe.mind:
		foe.mind = Mind.new()
		foe.fire_in = INF
	var mind: Mind = foe.mind
	var plan: Dictionary = MINDS[foe.type]
	var me := Footing.metres(foe.pos)
	mind.left -= dt
	mind.stay += dt
	_hunt(world, foe, mind, dt)
	if mind.state == &"enter":
		# Il franchit la porte et rejoint le terrain ; il ne tire pas avant.
		foe.halted = false
		if _walk(world, foe, mind.goal, plan.pace, dt) or mind.left <= 0.0:
			mind.state = &"choose"
		return
	var aiming := foe.telegraph > 0.0
	if mind.cover >= 0 and mind.state not in [&"rest", &"reload"] and not aiming and not Tactics._standing(world.cover, mind.cover):
		mind.state = &"choose"      # son abri a cédé
	if mind.state == &"choose":
		_choose(world, foe)
	if foe.telegraph <= 0.0 and not mind.close and mind.state in [&"choose", &"go", &"hide", &"peek", &"back", &"aim"] and world.time >= mind.snap_at and _pressed(world, foe):
		mind.state = &"aim"
		mind.left = PATIENCE
		mind.snap = true
	if ALOOF.has(foe.type) and foe.telegraph <= 0.0 and not mind.snap and mind.state in [&"hide", &"peek", &"back", &"aim"] and world.time >= mind.flee_at \
			and me.distance_to(Footing.metres(world.hero.pos)) < ALOOF[foe.type].flee:
		mind.flee_at = world.time + float(ALOOF[foe.type].again)
		_choose(world, foe)
	# Le lanceur n'attend pas d'être posté : dès que Vesper s'incruste, il s'arrête et lance.
	if foe.telegraph <= 0.0 and mind.state in [&"choose", &"go", &"hide", &"peek", &"back", &"rest"] and Gas.wants(world, foe):
		mind.state = &"aim"
		mind.left = PATIENCE
		mind.snap = false
		_lob(world, foe, mind)
	var crouch := 0.0
	foe.halted = false
	foe.sheltered = false
	match mind.state:
		&"go":
			if _walk(world, foe, mind.goal, plan.pace, dt) or mind.left <= 0.0:
				if me.distance_to(mind.goal) > .5:
					mind.state = &"choose"
				elif mind.cover >= 0:
					_hide(world, mind)
				else:
					mind.state = &"aim"
					mind.left = PATIENCE
			elif mind.cover >= 0:
				crouch = .6 * clampf(1.0 - me.distance_to(mind.goal) / 1.6, 0.0, 1.0)
		&"hide":
			crouch = 1.0
			foe.sheltered = true
			_stop(foe)
			if mind.left <= 0.0:
				mind.state = &"peek"
				mind.left = 1.5
		&"peek":
			crouch = clampf(me.distance_to(mind.peek) / .6, 0.0, 1.0)
			if _walk(world, foe, mind.peek, plan.pace * .7, dt) or mind.left <= 0.0:
				mind.state = &"aim"
				mind.left = PATIENCE
		&"back":
			crouch = .6
			if _walk(world, foe, mind.goal, plan.pace * .8, dt) or mind.left <= 0.0:
				_hide(world, mind)
		&"aim":
			foe.halted = true
			_stop(foe)
			_aim(world, foe, mind, plan, dt)
		&"land":
			foe.halted = true
			_stop(foe)
			if mind.left <= 0.0:
				mind.state = &"aim"
				mind.left = PATIENCE
		&"rest":
			foe.halted = true
			_stop(foe)
			if mind.left <= 0.0:
				_turn(mind, plan)
		&"reload":
			crouch = .45
			foe.halted = true
			_stop(foe)
			if mind.left <= 0.0:
				mind.state = &"choose"
	foe.crouch = move_toward(foe.crouch, crouch, dt * 5.0)
	foe.cover_id = mind.cover
	foe.cover_phase = {&"go": &"approach", &"hide": &"shelter", &"back": &"approach", &"peek": &"peek", &"aim": &"fire", &"rest": &"fire", &"reload": &"fire"}.get(mind.state, &"approach") if mind.cover >= 0 else &""
	foe.cover_side = 0 if mind.cover < 0 else -1 if mind.peek.x < mind.goal.x else 1


## Vesper est tout près et rien ne les sépare.
static func _pressed(world: World, foe: Body.Foe) -> bool:
	var me := Footing.metres(foe.pos)
	return me.distance_to(Footing.metres(world.hero.pos)) < SNAP.near and clear(world, foe.type, me)


static func _close(world: World, foe: Body.Foe, near: float) -> bool:
	var me := Footing.metres(foe.pos)
	return me.distance_to(Footing.metres(world.hero.pos)) < near and clear(world, foe.type, me)


static func _hide(world: World, mind: Mind) -> void:
	mind.state = &"hide"
	mind.left = world._rng.between(HIDE[0], HIDE[1])


## Après un tir, ou faute de tour : il se remet à l'abri ou change de place.
static func _turn(mind: Mind, plan: Dictionary) -> void:
	if mind.shots >= plan.shots or mind.stay > STAY or mind.cover < 0:
		mind.state = &"choose"
	else:
		mind.state = &"back"
		mind.left = 1.5


## Le point de chute est celui où Vesper se trouve au début du geste.
static func _lob(world: World, foe: Body.Foe, mind: Mind) -> void:
	Gas.begin(world)
	mind.lob = world.dark_mark if Power.dark(world) else Footing.metres(world.hero.pos)
	foe.telegraph = Gas.LEAD


static func _aim(world: World, foe: Body.Foe, mind: Mind, plan: Dictionary, dt: float) -> void:
	if foe.telegraph > 0.0:
		foe.telegraph -= dt
		if foe.telegraph <= 1e-6:
			foe.telegraph = 0.0
			if mind.lob.is_finite():
				Gas.throw(world, foe, mind.lob)
				mind.lob = Vector2.INF
			else:
				world._fire_foe(foe)
			mind.shots += 1
			mind.quiet = 0.0
			mind.flushed = false
			mind.state = &"rest"
			mind.left = plan.after
			if mind.snap:
				mind.snap = false
				mind.snap_at = world.time + SNAP.rest
			if foe.type == &"marshal":
				Cole.fired(world, foe, mind)
				if foe.telegraph > 0.0:
					mind.state = &"aim"      # second tir ajusté
		return
	# Le tireur d'élite serré de près sort son arme de poing, sans attendre son tour.
	if foe.type == &"sniper" and world.time >= mind.snap_at and _close(world, foe, SIDEARM.near):
		mind.snap = false
		mind.close_shot = true
		mind.snap_at = world.time + SNAP.rest
		foe.telegraph = lead(world, SIDEARM.lead)
		foe.aim_point = null
		return
	mind.close_shot = false
	if mind.snap:
		if not _pressed(world, foe):
			mind.snap = false
		elif foe.type == &"marshal":
			Cole.ready(world, foe, mind)
			return
		elif world.foes.filter(func(f: Body.Foe) -> bool: return f.hp > 0.0 and f.telegraph > 0.0).size() < SNAP.shooters:
			foe.telegraph = lead(world, plan.lead * SNAP.lead)
			foe.aim_line = Yard.project(world.hero.pos).y
			foe.aim_point = Vec.new(Yard.project(world.hero.pos).x, world.hero_chest().y) if foe.type == &"sniper" else null
			return
		else:
			return
	# La grenade passe par-dessus l'abri : nul besoin de voir Vesper.
	if Gas.wants(world, foe):
		_lob(world, foe, mind)
		return
	if not clear(world, foe.type, Footing.metres(foe.pos)) and not _pounding(world, foe, mind) or not mind.rear and foe.pos.y > world.hero.pos.y - 35.0:
		if mind.left < PATIENCE - .3:
			mind.state = &"choose"      # Vesper a bougé : il le contourne
		return
	if world.time < world.next_aim or world.foes.filter(func(f: Body.Foe) -> bool: return f.hp > 0.0 and f.telegraph > 0.0).size() >= SHOOTERS:
		if mind.left <= 0.0:
			_turn(mind, plan)
		return
	world.next_aim = world.time + STAGGER
	if foe.type == &"marshal":
		Cole.ready(world, foe, mind)
		return
	foe.telegraph = lead(world, plan.lead + (REAR_LEAD if mind.rear else 0.0)) * (float(ASSAULT.lead) if assault(world) and foe.type not in BOSSES else 1.0)
	if foe.type == &"sniper":
		var at := Yard.project(world.hero.pos)
		foe.aim_line = at.y
		foe.aim_point = Vec.new(at.x, world.hero_chest().y)


## Le sniper sans vue depuis deux postes tire sur le bois qui cache Vesper : attendre derrière une caisse ne
## bloque pas la partie. L'acier, lui, tient.
static func _pounding(world: World, foe: Body.Foe, mind: Mind) -> bool:
	if not ALOOF.has(foe.type) or mind.blind < 2:
		return false
	var feet := Yard.project(foe.pos).to_vector()
	var chest := world.hero_chest()
	return not world._blocked(&"enemyBullet", Yard.aimed_muzzle(feet, foe.type, chest), feet.y, Vec.new(chest.x, chest.y), Yard.project(world.hero.pos).y,
		world.cover.filter(func(c: Body) -> bool: return c.sort == &"steel"))


static func _stop(foe: Body.Foe) -> void:
	foe.vel.x = 0.0
	foe.vel.y = 0.0


## Un pas vers `goal`, en contournant les couverts. Vrai une fois arrivé.
static func _walk(world: World, foe: Body.Foe, goal: Vector2, pace: float, dt: float) -> bool:
	var me := Footing.metres(foe.pos)
	var walls := Footing.walls(world.cover, Footing.half(foe.type))
	var mind: Mind = foe.mind
	if _sees(me, goal, walls):
		mind.path = [goal]
	else:
		if mind.path.size() > 1 and me.distance_to(mind.path[0]) < .04:
			mind.path.pop_front()
		# Le chemin est gardé tant qu'il mène au but ; sinon il est recalculé, sans insister.
		if (mind.path.is_empty() or mind.path[-1] != goal or not _sees(me, mind.path[0], walls)) and world.time >= mind.plan_at:
			mind.plan_at = world.time + .25
			mind.path = route(me, goal, walls, _middle(world))
	var way := (mind.path[0] if mind.path else goal) - me
	if me.distance_to(goal) < .04:
		_stop(foe)
		return true
	var to := Footing.slide(me, me + way.limit_length(pace * dt * Water.drag(world, foe.pos, Water.FOE_SLOW)), walls)
	foe.vel.x = (to.x - me.x) / dt / Footing.X
	foe.vel.y = (to.y - me.y) / dt / Footing.Y
	foe.pos = spot(to)
	return false


## Plus court chemin par les coins des couverts. Vide s'il n'y en a pas.
static func route(from: Vector2, goal: Vector2, walls: Array[Rect2], middle: float) -> Array[Vector2]:
	var at: Array[Vector2] = [from, goal]
	for wall in walls:
		var room := wall.grow(.06)
		for corner: Vector2 in [room.position, room.end, Vector2(room.position.x, room.end.y), Vector2(room.end.x, room.position.y)]:
			if absf(corner.x - middle) <= Blueprint.HALF - .2 and not Footing.blocked(corner, walls):
				at.append(corner)
	var far: Array[float] = []
	var back: Array[int] = []
	var done: Array[bool] = []
	for i in at.size():
		far.append(0.0 if i == 0 else INF)
		back.append(-1)
		done.append(false)
	while true:
		var here := -1
		for i in at.size():
			if not done[i] and far[i] < INF and (here < 0 or far[i] < far[here]):
				here = i
		if here < 0 or here == 1:
			break
		done[here] = true
		for i in at.size():
			var length := far[here] + at[here].distance_to(at[i])
			if not done[i] and length < far[i] and _sees(at[here], at[i], walls):
				far[i] = length
				back[i] = here
	var path: Array[Vector2] = []
	var step := 1 if far[1] < INF else 0
	while step > 0:
		path.push_front(at[step])
		step = back[step]
	return path


static func _sees(from: Vector2, goal: Vector2, walls: Array[Rect2]) -> bool:
	return Footing.slide(from, goal, walls).is_equal_approx(goal)


# ----------------------------------------------------------------- explosion

static func burst(world: World, at: Vec) -> void:
	world.events.append({type = &"explosion", pos = at.copy(), radius = BLAST / Footing.X, barrel = true})
	var core := Footing.metres(at)
	world.finish.decor = true
	if world.hero.hp > 0.0 and _force(core, world.hero.pos) > 0.0:
		world._damage_hero(HARM.hero * _force(core, world.hero.pos))
	for foe: Body.Foe in world.foes.duplicate():
		if foe.hp > 0.0 and foe.pos.y >= 0.0 and _force(core, foe.pos) > 0.0:
			world._damage_foe(foe, HARM.foe * _force(core, foe.pos))
	for c in world.cover:
		if c.hp > 0.0 and _force(core, c.pos) > 0.0:
			world._damage_cover(c, HARM.cover * _force(core, c.pos), FUSE)
	world.finish.decor = false


static func _force(core: Vector2, at: Vec) -> float:
	var gap := Footing.metres(at).distance_to(core)
	return 0.0 if gap > BLAST else lerpf(1.0, EDGE, gap / BLAST)
