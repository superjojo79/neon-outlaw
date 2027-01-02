extends SceneTree
## Rejoue le passage devant le Baron signalé par contact.gd (graine 100).
## La silhouette suit les pièces articulées et la profondeur reste celle du tir.


func _initialize() -> void:
	_run.call_deferred()


func _on_actor(actor: Walker, at: Vector2, sheet: Image) -> bool:
	for sprite: Sprite2D in actor._parts.values():
		if not sprite.is_visible_in_tree() or is_zero_approx(sprite.global_transform.determinant()):
			continue
		var point := sprite.to_local(at)
		if sprite.get_rect().has_point(point):
			var pixel := Vector2i(point + sprite.region_rect.position)
			if sheet.get_pixelv(pixel).a > .5:
				return true
	return false


func _run() -> void:
	var sheet := Walker.GIANTS.get_image()
	if sheet.is_compressed():
		sheet.decompress()
	var world := World.new(Level.trial(&"boss"), 100)
	world.fitted = true
	world.equip(&"dual", {})
	var stage := Stage.new()
	root.add_child(stage)
	stage.dress(Campaign.scene(1), 2.7)
	stage.reset(world)
	await process_frame
	var tracked := {}
	var hits := {}
	for step in 320:
		world.hero.hp = world.hero.max_hp
		world.follow_target(Vec.new(200.0 + 150.0 * sin(step / 40.0), 560.0 + 60.0 * cos(step / 97.0)))
		world.step()
		stage.capture(world)
		stage.render(world, 1.0, world.time)
		for event in world.events:
			if event.type == &"impact":
				hits[event.shot] = true
		for foe in world.foes:
			if foe.type != &"boss" or not stage._shown.has(foe.id):
				continue
			for shot in world.shots:
				if not _on_actor(stage._shown[foe.id], shot.flight.point.to_vector(), sheet):
					continue
				var record: Dictionary = tracked.get_or_add(shot.id, {shot = shot, frames = 0, gap = INF})
				record.frames += 1
				record.gap = minf(record.gap, Footing.metres(shot.pos).y - Footing.metres(foe.pos).y)
	var short := 0
	var unexplained := 0
	for record: Dictionary in tracked.values():
		var shot: Body.Shot = record.shot
		if record.frames < 3 or hits.has(shot.id) or shot.ttl > 0.0:
			continue
		var metres := Footing.metres(shot.pos).distance_to(shot.origin)
		print("JUMEAUX %d : canon x=%.1f, %d images sur le Baron, écart minimal en profondeur %.2f m, pas de retrait à %.2f m" % [
			shot.id, shot.flight.origin.x, record.frames, record.gap, metres])
		if metres > Arms.reach(shot.weapon) and record.gap > 0.0:
			short += 1
		else:
			unexplained += 1
	stage.queue_free()
	await process_frame
	print("JUMEAUX %d tirs superposés encore devant le Baron, %d passages inexpliqués" % [short, unexplained])
	quit(0 if short >= 2 and unexplained == 0 else 1)
