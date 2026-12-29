extends "res://tests/contact.gd"
## Rejoue le va-et-vient de contact.gd avec les poses de Stage au pas de simulation.
## godot --headless --path godot -s tests/rejeu_contact.gd -- boss 100 [id du tir]
## Sans id : première balle expirée après trois images sur la planche de référence.
## Sans argument : les tirs 32 et 40 sur le Baron doivent expirer et toucher respectivement.


class Replay extends World:
	var decisions := {}
	var advanced: Array[Body.Shot] = []

	func _advance(shot: Body.Shot) -> Vec:
		var start := super._advance(shot)
		if shot.weapon == &"dual" and shot.kind == &"bullet":
			advanced.append(shot)
			if shot.ttl <= 0.0:
				decisions[shot.id] = "portée" if Footing.metres(shot.pos).distance_to(shot.origin) > Arms.reach(shot.weapon) else "temps"
		return start

	func _contact(start: Vec, shot: Body.Shot, target: Body) -> float:
		var when := super._contact(start, shot, target)
		if target is Body.Foe:
			decisions[Vector2i(shot.id, target.id)] = "non" if when == INF else "contact %.3f" % when
		return when


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var type := StringName(args[0]) if args else &"boss"
	var source := int(args[1]) if args.size() > 1 else 100
	var wanted := int(args[2]) if args.size() > 2 else -1
	if type not in [&"boss", &"charger", &"vane"]:
		print("Types : boss, charger, vane")
		quit(2)
		return
	_foes = FOES.get_image()
	if _foes.is_compressed():
		_foes.decompress()
	var world := Replay.new(Level.trial(type), source)
	world.fitted = true
	world.equip(&"dual", {})
	var stage := Stage.new()
	root.add_child(stage)
	stage.dress(Campaign.scene(1), 2.7)
	stage.backdrop.fit(-200.0, 772.0)
	stage.reset(world)
	var found := _trace(world, stage, wanted, args.is_empty())
	stage.free()
	if not found:
		print("ÉCHEC : tir absent ou décision inattendue")
	elif args.is_empty():
		print("REJEU Baron : tir 32 hors de portée, tir 40 au but")
	quit(0 if found else 1)


func _trace(world: Replay, stage: Stage, wanted: int, check: bool) -> bool:
	var rows := {}
	var seen := {}
	var expired := false
	for step in 2400:
		if world.phase != &"playing":
			break
		world.hero.hp = world.hero.max_hp
		world.follow_target(_aim("va-et-vient", step, world))
		world.advanced.clear()
		world.decisions.clear()
		var foes := world.foes.duplicate()
		world.step()
		stage.capture(world)
		stage.render(world, 1.0, world.time)
		for shot in world.advanced:
			if (check and shot.id not in [32, 40]) or (wanted >= 0 and shot.id != wanted):
				continue
			for foe: Body.Foe in foes:
				if foe.pos.y < 0.0:
					continue
				var key := Vector2i(shot.id, foe.id)
				var at := shot.flight.point.to_vector()
				var visible := shot in world.shots
				var fixed := visible and _on(at, foe)
				seen[key] = seen.get(key, 0) + int(fixed)
				var pose := _piece(stage, foe, at) if visible else "retirée"
				var result: String = world.decisions.get(key, world.decisions.get(shot.id, "non testé"))
				var hit := false
				for event in world.events:
					if event.type == &"impact" and event.shot == shot.id:
						hit = event.target == foe
						result += " impact=%d" % event.target.id
				if not rows.has(key):
					rows[key] = ["%s tir=%d cible=%d départ=%s" % [foe.type, shot.id, foe.id, shot.flight.origin.to_vector()]]
				rows[key].append("%d canons=%s balle=%s profondeur relative=%.2f planche=%s pose=%s verdict=%s" % [
					step, _tips(stage, world), at, shot.line - Yard.project(foe.pos).y, fixed, pose, result])
				if not visible:
					if check:
						print("\n".join(rows[key]))
						if shot.id == 32:
							expired = seen[key] >= 3 and not hit and result == "portée" and shot.line > Yard.project(foe.pos).y
						else:
							return expired and hit and result.begins_with("contact")
						continue
					if wanted >= 0 or (seen[key] >= 3 and world.decisions.has(shot.id)):
						print("\n".join(rows[key]))
						return true
					rows.erase(key)
					seen.erase(key)
	return false


func _tips(stage: Stage, world: World) -> Array:
	var tips := []
	for grip in (stage._shown[world.hero.id] as Gunman).motion.grips:
		if grip.weapon == &"dual":
			tips.append(stage._actors.to_local(grip.barrel.global_position))
	return tips


## Alpha des sprites de la pose, sans l'ombre ni les effets de post-traitement.
func _piece(stage: Stage, foe: Body.Foe, at: Vector2) -> String:
	var actor: Actor = stage._shown.get(foe.id)
	if not actor:
		return "absent"
	var point := stage._actors.to_global(at)
	for sprite: Sprite2D in actor.find_children("*", "Sprite2D", true, false):
		if sprite != actor.shadow and sprite.name != &"Ombre" and sprite.is_visible_in_tree() and sprite.is_pixel_opaque(sprite.to_local(point)):
			return str((actor as Walker)._parts.find_key(sprite)) if actor is Walker else str(sprite.name)
	return "vide"
