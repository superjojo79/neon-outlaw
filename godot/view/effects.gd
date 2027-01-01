class_name Effects
extends Node2D
## Tirs, éclairs, étincelles et butin. Un seul nœud additif : tous les halos
## partagent une texture et partent en un même lot de rendu.

const TEAL := Color("76ffd8")
const EMBER := Color("ff9a4a")
const PINK := Color("ff5f86")
const GOLD := Color("ffc287")
const SHELL_LIFE := .42
const VOLT := Color("f4ff4a")     # le jaune électrique de Vane
const LOOT := {&"health": Color("ff6b7d"), &"xp": Color("6fe3ff"), &"credits": Color("ffd166")}

var streaks: Array = []
var gems: Array = []
var dots: Array = []
var guard := Vector4.ZERO     # retour de la protection : place, rayon, part
var lamps: Array = []         # barils explosifs : [sol, taille d'un mètre]
var refused := ""          # cible derrière Vesper, arme incapable de l'atteindre
var arrivals: Array = []      # entrée signalée : [sorte, sol, taille d'un mètre, avancement]
var fumes: Array = []        # grenades et nuages de gaz, voir Fumes
var bands: Array = []        # bandes visées par la gatling : [début, fin, part balayée, tir, mètre]
var warnings: Array = []      # visée ennemie : [place, rayon, avancement]
var target := Vector3.ZERO
var sights: Array = []       # visée du sniper et de Cole : départ, bout, temps restant, couleur
var lashes: Array = []      # fouet annoncé : pieds de Vane, bout au sol, temps restant (1 à 0), main
var charges: Array = []      # Vane à pied : visage, main, hauteur à l'écran
var _cracks: Array = []     # coup de fouet : main, bout, date
var tags: Array = []         # mots au-dessus d'un ennemi : [point, texte, couleur]
var arrows: Array = []       # charge du taureau : place au sol, taille
var denied: Array = []       # [point, texte, fin] : coup spécial refusé
var sheltered: Array = []    # ennemis que le Verdict ne peut pas atteindre
var hunted: Array = []       # [tête, hauteur] : les derniers ennemis cachés, à trouver
var marks: Array = []        # ennemis marqués pendant le Duel
var shield := Vector4.ZERO   # centre, un mètre à l'écran, part restante
var _rings: Array = []
var _beams: Array = []
var clock := 0.0
var _flashes: Array = []
var _sparks: Array = []
var _puffs: Array = []
var _shells: Array = []


func _ready() -> void:
	material = Glow.additive()


func flash(at: Vector2, size: float, color: Color, life: float) -> void:
	_flashes.append([at, size, color, clock, life])


func sparks(at: Vector2, color: Color, count: int, force: float) -> void:
	for i in count:
		var angle := randf() * TAU
		_sparks.append([at, Vector2.from_angle(angle) * force * randf_range(.3, 1.0) - Vector2(0, force * .3), color, clock, randf_range(.18, .5)])


## Poussière soulevée par un pas lourd.
func dust(at: Vector2, k: float) -> void:
	_puffs.append([at, k, clock])


## Onde au sol, en perspective.
func ring(at: Vector2, reach: float, color: Color, life: float) -> void:
	_rings.append([at, reach, color, clock, life])


func beam(from: Vector2, to: Vector2, color: Color, life: float) -> void:
	_beams.append([from, to, color, clock, life])


## Une seule douille par cycle, dans le repère du terrain.
func eject(at: Vector2, side: float, metre: float, now: float) -> void:
	_shells.append([at, side, maxf(5.0, metre * .19), now])


func clear() -> void:
	_rings.clear()
	_beams.clear()
	sights.clear()
	lashes.clear()
	charges.clear()
	_cracks.clear()
	arrows.clear()
	marks.clear()
	denied.clear()
	sheltered.clear()
	shield = Vector4.ZERO
	_flashes.clear()
	_sparks.clear()
	_puffs.clear()
	_shells.clear()
	streaks.clear()
	gems.clear()
	dots.clear()


## La lanière claque : un éclair de la main au sol.
func crack(hand: Vector2, end: Vector2, now: float) -> void:
	_cracks.append([hand, end, now])


func refresh(now: float) -> void:
	clock = now
	_flashes = _flashes.filter(func(f: Array) -> bool: return now - f[3] < f[4])
	_sparks = _sparks.filter(func(s: Array) -> bool: return now - s[3] < s[4])
	_cracks = _cracks.filter(func(c: Array) -> bool: return now - c[2] < .28)
	_shells = _shells.filter(func(s: Array) -> bool: return now - s[3] < SHELL_LIFE)
	_puffs = _puffs.filter(func(p: Array) -> bool: return now - p[2] < .45)
	_rings = _rings.filter(func(r: Array) -> bool: return now - r[3] < r[4])
	_beams = _beams.filter(func(b: Array) -> bool: return now - b[3] < b[4])
	queue_redraw()


func _halo(at: Vector2, size: Vector2, color: Color, angle := 0.0) -> void:
	draw_set_transform(at, angle)
	draw_texture_rect(Glow.spot(2.0), Rect2(-size, size * 2.0), false, color)


## Un éclair brisé, qui change à chaque image.
func _bolt(from: Vector2, to: Vector2, tint: Color) -> void:
	var points := PackedVector2Array([from])
	var side := (to - from).orthogonal().normalized()
	for i in range(1, 9):
		points.append(from.lerp(to, i / 9.0) + side * sin(clock * 61.0 + i * 12.9) * 6.0)
	points.append(to)
	draw_polyline(points, Color(tint, tint.a * .4), 6.0, true)
	draw_polyline(points, tint, 2.0, true)


func _draw() -> void:
	for shell: Array in _shells:
		var age := clampf((clock - shell[3]) / SHELL_LIFE, 0.0, 1.0)
		var size: float = shell[2]
		var at: Vector2 = shell[0] + Vector2(shell[1] * size * 4.5 * age, size * (8.0 * age - 6.0) * age)
		var axis := Vector2.from_angle(shell[1] * (age * TAU - .5)) * size
		var fade := 1.0 - smoothstep(.7, 1.0, age)
		draw_line(at - axis * .5, at + axis * .28, Color(1.0, .34, .2, fade), 2.5, true)
		draw_line(at + axis * .24, at + axis * .53, Color(1.0, .82, .45, fade), 2.5, true)
	for p: Array in _puffs:
		var age: float = (clock - p[2]) / .45
		_halo(p[0] - Vector2(0, 5.0 * age * p[1]), Vector2(16.0 + 26.0 * age, 5.0 + 9.0 * age) * p[1], Color(.55, .42, .42, .22 * (1.0 - age)))
	for f: Array in _flashes:
		var fade: float = 1.0 - (clock - f[3]) / f[4]
		_halo(f[0], Vector2.ONE * f[1], Color(f[2], fade * .75))
		_halo(f[0], Vector2.ONE * f[1] * .36, Color(1, .95, .82, fade))
	for s: Array in streaks:
		# [point, direction, longueur de traînée, rayon, couleur, profondeur, hauteur]
		var angle: float = s[1].angle()
		# Lueur portée au sol, sous la balle.
		_halo(s[0] + Vector2(0, s[6]), Vector2(30, 10) * s[5], Color(s[4], .20))
		_halo(s[0], Vector2.ONE * s[3] * 3.6, Color(s[4], .42))
		_halo(s[0] - s[1] * s[2] * .5, Vector2(s[2] * .5 + s[3], s[3] * .95), Color(s[4], .85), angle)
		_halo(s[0], Vector2(s[3] * 1.5, s[3] * .85), Color(1, 1, .94, 1), angle)
	for s: Array in _sparks:
		var age: float = clock - s[3]
		var fade: float = 1.0 - age / s[4]
		var at: Vector2 = s[0] + s[1] * age + Vector2(0, 150.0 * age * age)
		_halo(at, Vector2(3.4, 1.3) * (.4 + fade), Color(s[2], fade), (s[1] + Vector2(0, 300.0 * age)).angle())
	for l: Array in lamps:
		var beat := .5 + .5 * sin(clock * 5.0)
		_halo(l[0] - Vector2(0, l[1] * .55), Vector2(l[1] * .75, l[1] * .85), Color(1, .3, .12, .28 + .22 * beat))
		draw_set_transform(Vector2.ZERO)
		var tip: Vector2 = l[0] - Vector2(0, l[1] * 1.3)
		var r: float = l[1] * .2
		draw_colored_polygon(PackedVector2Array([tip + Vector2(0, -r), tip + Vector2(r, r * .8), tip + Vector2(-r, r * .8)]), Color(1, .55 + .25 * beat, .15))
	for a: Array in arrivals:
		var m: float = a[2]
		var part: float = a[3]
		match a[0]:
			&"teleport":
				for r: float in [1.0, .6]:
					draw_set_transform(a[1], 0.0, Vector2(1.0, .36))
					draw_arc(Vector2.ZERO, m * r * lerpf(1.5, .7, part), 0.0, TAU, 40, Color(.77, .5, 1, .4 + .6 * part), 2.5, true)
				draw_set_transform(Vector2.ZERO)
				_halo(a[1] - Vector2(0, m * 1.1 * part), Vector2(m * .5, m * 2.2 * part + 1.0), Color(.7, .4, 1, .5 * part))
			&"door":
				# La porte s'ouvre : une lumière chaude grandit dans l'embrasure.
				_halo(a[1] - Vector2(0, m * 1.05), Vector2(m * 1.5 * part + 1.0, m * 2.6), Color(1, .72, .38, .85 * part))
			&"flank":
				# Il arrive du bord de l'image : flèches au ras de l'écran, à hauteur du corps.
				var left: bool = a[1].x < 200.0
				var from := Vector2(10.0 if left else 390.0, a[1].y - m * 1.2)
				_halo(from, Vector2(m * .8, m * 2.4), Color(1, .3, .25, .3 + .4 * part))
				draw_set_transform(Vector2.ZERO)
				for i in 3:
					var x := from.x + (1.0 if left else -1.0) * i * 11.0
					var tail := x - (9.0 if left else -9.0)
					draw_polyline(PackedVector2Array([Vector2(tail, from.y - 11.0), Vector2(x, from.y), Vector2(tail, from.y + 11.0)]), Color(1, .5, .3, clampf(part * 3.0 - i, .15, 1.0)), 3.0, true)
			&"cover":
				_halo(a[1] - Vector2(0, m * 1.3), Vector2(m * 1.1, m * .5), Color(1, .45, .3, .35 + .45 * absf(sin(part * 9.0))))
	Fumes.paint(self)
	for b: Array in bands:
		# Bande que la gatling va balayer : hachures au sol, puis le point visé qui la parcourt.
		var one: Vector2 = b[0]
		var two: Vector2 = b[1]
		var deep: float = b[4] * .16
		var beat := .5 + .5 * sin(clock * 14.0)
		draw_rect(Rect2(minf(one.x, two.x), one.y - deep, absf(two.x - one.x), deep * 2.0), Color(1, .25, .12, .22 if b[3] else .14 + .14 * beat))
		for i in 9:
			var x := lerpf(one.x, two.x, (i + .5) / 9.0)
			var tip := signf(two.x - one.x) * deep * .7
			draw_polyline(PackedVector2Array([Vector2(x - tip, one.y - deep), Vector2(x + tip, one.y), Vector2(x - tip, one.y + deep)]), Color(1, .5, .25, .85 if (i + .5) / 9.0 > b[2] else .15), 2.2, true)
		if b[3]:
			_halo(one.lerp(two, b[2]), Vector2(26, 12), Color(1, .75, .4, .9))
			draw_set_transform(Vector2.ZERO)
	for w: Array in warnings:
		draw_arc(w[0], w[1], 0.0, TAU, 28, Color(1, .2 + .5 * w[2], .22, .55 + .45 * w[2]), 2.2, true)
	for d: Array in dots:
		_halo(d[0], Vector2.ONE * d[1] * 3.2, Color(1, .15, .25, .8))
		_halo(d[0], Vector2.ONE * d[1], Color(1, .9, .7, 1))
	for g: Array in gems:
		var color: Color = LOOT[g[1]]
		var r: float = g[2]
		_halo(g[0], Vector2.ONE * r * 2.6, Color(color, .5))
		draw_set_transform(g[0], 0.0, Vector2(absf(cos(clock * 3.0)) * .55 + .45, 1.0))
		if g[1] == &"health":
			draw_rect(Rect2(-r * .24, -r * .7, r * .48, r * 1.4), color)
			draw_rect(Rect2(-r * .7, -r * .24, r * 1.4, r * .48), color)
		else:
			draw_colored_polygon(PackedVector2Array([Vector2(0, -r * .8), Vector2(r * .6, 0), Vector2(0, r * .8), Vector2(-r * .6, 0)]), color)
	for r: Array in _rings:
		var age: float = (clock - r[3]) / r[4]
		draw_set_transform(r[0], 0.0, Vector2(1.0, .42))
		draw_arc(Vector2.ZERO, r[1] * (1.0 - pow(1.0 - age, 3.0)), 0.0, TAU, 64, Color(r[2], 1.0 - age), 9.0 * (1.0 - age) + 1.0, true)
	draw_set_transform(Vector2.ZERO)
	for b: Array in _beams:
		var fade: float = 1.0 - (clock - b[3]) / b[4]
		draw_line(b[0], b[1], Color(b[2], fade * .5), 6.0 * fade, true)
		draw_line(b[0], b[1], Color(1, 1, .92, fade), 1.6, true)
	for s: Array in sights:
		var tint: Color = s[3] if s.size() > 3 else Color(.97, .5, 1)
		draw_dashed_line(s[0], s[1], Color(tint, .55 + .3 * sin(clock * 40.0)), 2.4 if s.size() > 3 else 1.6, 7.0)
	for c: Array in charges:
		_halo(c[0], Vector2.ONE * c[2] * .16, Color(VOLT, .55))
		draw_set_transform(Vector2.ZERO)
		_bolt(c[1], (c[1] as Vector2) + Vector2(c[2] * .1, c[2] * .34), Color(VOLT, .9))
	for l: Array in lashes:
		# La bande au sol se remplit jusqu'au claquement.
		var side: Vector2 = ((l[1] as Vector2) - (l[0] as Vector2)).orthogonal().normalized() * 8.0
		draw_colored_polygon(PackedVector2Array([l[0] - side * .5, l[1] - side, l[1] + side, l[0] + side * .5]), Color(VOLT, .16 + .1 * sin(clock * 30.0)))
		draw_line(l[0], (l[0] as Vector2).lerp(l[1], 1.0 - l[2]), Color(VOLT, .85), 2.4, true)
		_bolt(l[3], (l[3] as Vector2) + Vector2(0, 14), VOLT)
	for c: Array in _cracks:
		_bolt(c[0], c[1], Color(VOLT, 1.0 - (clock - c[2]) / .28))
	for a: Array in arrows:
		var pulse: float = .55 + .35 * sin(clock * 35.0)
		for i in 2:
			var at: Vector2 = a[0] + Vector2(0, i * a[1] * .28)
			draw_polyline(PackedVector2Array([at - Vector2(a[1] * .5, a[1] * .2), at, at + Vector2(a[1] * .5, -a[1] * .2)]), Color(1, .76, .4, pulse), 2.6, true)
	if guard.z > 0.0:
		draw_set_transform(Vector2(guard.x, guard.y), 0.0, Vector2(1.0, .38))
		draw_arc(Vector2.ZERO, guard.z, 0.0, TAU, 40, Color(TEAL, .35 + .65 * guard.w), 5.0, true)
		draw_set_transform(Vector2.ZERO)
	if shield.w > 0.0:
		draw_set_transform(Vector2(shield.x, shield.y), 0.0, Vector2(.62, 1.05))
		draw_arc(Vector2.ZERO, shield.z, 0.0, TAU, 48, Color(.45, .75, 1, .25 + .35 * shield.w), 2.0, true)
	draw_set_transform(Vector2.ZERO)
	for m: Array in marks:
		draw_arc(m[0], m[1], 0.0, TAU, 32, Color(1, .8, .4), 2.0, true)
		for i in 4:
			var way := Vector2.from_angle(i * PI / 2.0)
			draw_line(m[0] + way * m[1] * .55, m[0] + way * m[1] * 1.35, Color(1, .8, .4), 2.0, true)
	draw_set_transform(Vector2.ZERO)
	for h: Array in hunted:
		# Chevron qui descend au-dessus de l'ennemi caché, visible par-dessus les abris.
		var tip: Vector2 = h[0] - Vector2(0.0, 10.0 - absf(sin(clock * 5.0)) * 7.0)
		var arrow := PackedVector2Array([tip - Vector2(9, 12), tip, tip - Vector2(-9, 12)])
		draw_polyline(arrow, Color(.04, .05, .08), 7.0, true)
		draw_polyline(arrow, EMBER, 3.5, true)
	for at: Vector2 in sheltered:
		_tag(at, "ABRITÉ", Color(.72, .78, .82))
	for t: Array in tags:
		_tag(t[0], t[1], t[2])
	for d: Array in denied:
		if clock < d[2]:
			_tag(d[0], d[1], EMBER)
	if target.z > 0.0:
		var r := target.z + sin(clock * 7.0) * 1.3
		for sx: float in [-1.0, 1.0]:
			for sy: float in [-1.0, 1.0]:
				var corner := Vector2(target.x + sx * r, target.y + sy * r)
				draw_polyline(PackedVector2Array([corner - Vector2(sx * r * .42, 0), corner, corner - Vector2(0, sy * r * .42)]), EMBER if refused else TEAL, 2.0, true)
		if refused:
			_tag(Vector2(target.x, target.y - r - 6.0), refused, EMBER)


func _tag(at: Vector2, text: String, color: Color) -> void:
	var font := ThemeDB.fallback_font
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	# Entier et dans l'écran : une phrase longue était coupée à 140 points.
	var left := Vector2(clampf(at.x - wide / 2.0, 4.0, maxf(4.0, 396.0 - wide)), at.y)
	draw_string_outline(font, left, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 5, Color(.04, .05, .08))
	draw_string(font, left, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, color)