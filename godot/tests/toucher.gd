extends SceneTree
## Toucher les objets à détruire : dans chaque niveau, leur repère et leur dessin les désignent, sans
## voler les touchers destinés aux ennemis.
##   godot --headless --path . -s tests/toucher.gd
const COMFORT := 250   # surface touchable minimale d'un objet, en pixels carrés (disque de 9 px de rayon)

var _failures := 0
var _checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _ok(good: bool, label: String) -> void:
	_checks += 1
	if not good:
		_failures += 1
		print("ÉCHEC ", label)


func _things(world: World) -> Array:
	return world.cover.filter(func(c: Body) -> bool: return c.sort == &"barrel" or c.sort in Power.PERCHED)


func _tap(world: World, at: Vector2) -> Body:
	world._decoy = null
	world.target_id = -1
	world.designate(Vec.new(at.x, at.y))
	return world.aimed_barrel()


## Surface de l'écran qui désigne l'objet, comptée tous les 4 px sur son dessin et autour.
func _area(world: World, thing: Body) -> int:
	var bounds := Rect2(Touch.mark(thing), Vector2.ZERO)
	for box in Touch.ink(thing):
		bounds = bounds.merge(box)
	bounds = bounds.grow(Touch.REACH)
	var total := 0
	var y := bounds.position.y
	while y < bounds.end.y:
		var x := bounds.position.x
		while x < bounds.end.x:
			if _tap(world, Vector2(x, y)) == thing:
				total += 16
			x += 4.0
		y += 4.0
	return total


func _levels() -> void:
	var seen := 0
	for file in DirAccess.get_files_at("res://niveaux"):
		if not file.ends_with(".json"):
			continue
		var read := Blueprint.open("res://niveaux/" + file)
		if not read.errors.is_empty():
			continue
		var world := World.new(read.level, 3)
		world.fitted = true
		world.foes.clear()
		for thing: Body in _things(world):
			if thing.sort == Baron.VALVE:
				continue
			seen += 1
			var name := "%s : %s %d" % [file, thing.sort, thing.id]
			if thing.sort in Power.PERCHED:
				_ok(_tap(world, Touch.mark(thing)) == thing, name + ", son repère le désigne")
			var area := _area(world, thing)
			_ok(area >= COMFORT, "%s, assez grand sous le doigt (%d px²)" % [name, area])
	_ok(seen > 30, "des objets à détruire dans les niveaux (%d)" % seen)


func _foe(world: World, at: Vector2) -> Body.Foe:
	var foe := Body.Foe.new()
	foe.id = 9000
	foe.type = &"bandit"
	foe.hp = 40.0
	foe.pos = Skirmish.spot(at)
	world.foes.clear()
	world.foes.append(foe)
	return foe


func _priority() -> void:
	var read := Blueprint.open("res://niveaux/essai-courant.json")
	var world := World.new(read.level, 3)
	world.fitted = true
	world.foes.clear()
	var box: Body = _things(world)[0]
	world.cover.assign([box])
	var at := Footing.metres(box.pos)
	var mark := Touch.mark(box)
	var feet := Yard.project(box.pos).to_vector()
	var metre := Yard.height(feet.y, 1.0)

	var near := _foe(world, at + Vector2(1.0, 0.0))
	var body := Yard.project(near.pos).to_vector() - Vector2(0.0, Yard.height(Yard.project(near.pos).y, .9))
	_ok(_tap(world, body) == null and world.target_id == near.id, "toucher le corps d'un ennemi voisin le vise")
	_ok(_tap(world, mark) == box, "toucher le repère vise l'objet malgré l'ennemi voisin")
	_ok(_tap(world, feet - Vector2(0.0, metre * .3)) == box, "toucher le pied du poteau, hors du corps de l'ennemi")

	var front := _foe(world, at + Vector2(0.0, 3.0))
	var chest := Yard.project(front.pos).to_vector() - Vector2(0.0, Yard.height(Yard.project(front.pos).y, .9))
	_ok(_tap(world, chest) == null and world.target_id == front.id, "l'ennemi devant l'objet l'emporte")

	_foe(world, at + Vector2(0.0, -2.0))
	_ok(_tap(world, feet - Vector2(0.0, metre * .5)) == box, "l'objet devant l'ennemi l'emporte")

	_tap(world, mark)
	world.designate(Vec.new(mark.x, mark.y))
	_ok(world.aimed_barrel() == null, "retoucher l'objet le relâche")

	world.foes.clear()
	_ok(_tap(world, mark + Vector2(Touch.MARK - 2.0, 0.0)) == box, "un toucher un peu à côté compte encore")
	_ok(_tap(world, mark + Vector2(80.0, 0.0)) == null, "loin de tout : rien")


func _run() -> void:
	_levels()
	_priority()
	print("%d vérifications, %d échec(s)" % [_checks, _failures])
	quit(1 if _failures else 0)
