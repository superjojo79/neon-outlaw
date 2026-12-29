class_name Power
extends RefCounted
## Arc 4, la Citadelle : couper le courant. Toucher un transformateur y fait tirer Vesper ; le secteur passe
## au noir pendant `DARK` secondes. Perché sur un poteau : les abris ne le cachent pas et il n'arrête rien. Les ennemis ne voient plus Vesper : ils tirent là où il était au moment
## de la coupure, et visent plus lentement. Un transformateur ne sert qu'une fois. Les balles ennemies ne le
## grillent pas. Distances en mètres, durées en secondes.

const SORT := &"fuse"
const DARK := 5.0
## Perchés : les abris ne les cachent pas et ils n'arrêtent aucune balle. Seul Vesper les atteint, visés.
const PERCHED := [SORT, Water.SORT, Baron.CELL, Baron.VALVE]
const BLIND := 1.5      # visées ennemies plus longues dans le noir
const HEIGHT := 1.6     # hauteur du boîtier


static func dark(world: World) -> bool:
	return world.tactic and world.dark_left > 0.0


static func cut(world: World, at: Vec) -> void:
	world.dark_left = DARK
	world.dark_mark = Footing.metres(world.hero.pos)
	world.events.append({type = &"blackout", pos = at.copy()})


## La balle tirée vers un transformateur : rien ne l'arrête avant lui. Vrai quand elle l'atteint.
static func strike(world: World, shot: Body.Shot) -> bool:
	var box := Tactics._standing(world.cover, shot.fuse)
	if not box:
		shot.fuse = -1
		return false
	if shot.line > Yard.project(box.pos).y + 2.0:
		return false
	world._damage_cover(box, shot.damage)
	shot.ttl = 0.0
	return true


static func update(world: World, dt: float) -> void:
	if world.dark_left <= 0.0:
		return
	world.dark_left = maxf(0.0, world.dark_left - dt)
	if world.dark_left == 0.0:
		world.events.append({type = &"power_back"})


## Où les ennemis croient que Vesper se trouve, à l'écran.
static func believed(world: World) -> Vec:
	return Yard.project(Skirmish.spot(world.dark_mark)) if dark(world) else Yard.project(world.hero.pos)
