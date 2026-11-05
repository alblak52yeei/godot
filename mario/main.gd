extends Node2D

enum State { MENU, PLAY, DEAD, WIN, OVER }

const T = 32
const W = 800
const H = 480
const COLS = 120
const ROWS = 15
const SOLID = "#BH?UP"
const GRAV = 1500.0
const WALK_SPEED = 160.0
const RUN_SPEED = 270.0
const JUMP = 560.0
const FLAG_COL = 110

var font = load("res://atariclassic-regular.ttf")

var state = State.MENU
var menu_index = 0
var menu_items = ["START", "QUIT"]

var tiles = []
var contents = {}
var enemies = []
var items = []
var debris = []
var pops = []
var p = {}
var big = false
var face = 1
var walk_t = 0.0
var on_ground = false
var inv = 0.0
var jump_buf = 0.0
var dead_t = 0.0
var cam_x = 0.0
var score = 0
var coins = 0
var lives = 3
var time = 0.0


func _process(delta):
	delta = min(delta, 0.033)
	time += delta
	if state == State.MENU:
		cam_x += 70 * delta
	elif state == State.PLAY:
		update_play(delta)
	elif state == State.DEAD:
		update_dead(delta)
	queue_redraw()


func _unhandled_key_input(event):
	if not event.pressed or event.echo:
		return
	var k = event.keycode
	if state == State.MENU:
		if k == KEY_UP or k == KEY_DOWN:
			menu_index = 1 - menu_index
		elif k == KEY_ENTER or k == KEY_SPACE:
			if menu_index == 1:
				get_tree().quit()
			else:
				score = 0
				coins = 0
				lives = 3
				load_level()
	elif k == KEY_ESCAPE:
		state = State.MENU
	elif state == State.PLAY and (k == KEY_SPACE or k == KEY_UP or k == KEY_W):
		jump_buf = 0.12
	elif (state == State.WIN or state == State.OVER) and k == KEY_ENTER:
		state = State.MENU


# ---------- Уровень ----------

func put(c, r, ch):
	tiles[r][c] = ch


func load_level():
	tiles = []
	for r in range(ROWS):
		var row = []
		for c in range(COLS):
			row.append(".")
		tiles.append(row)
	var gaps = [[40, 42], [62, 64], [85, 88]]
	for c in range(COLS):
		var pit = false
		for g in gaps:
			if c >= g[0] and c <= g[1]:
				pit = true
		if not pit:
			put(c, 13, "#")
			put(c, 14, "#")

	contents = {Vector2i(11, 9): "mushroom", Vector2i(72, 9): "mushroom"}
	for i in range(5):
		put(10 + i, 9, "?" if i % 2 == 1 else "B")
		put(70 + i, 9, "?" if i == 2 else "B")
	for i in range(4):
		put(66 + i, 9, "B")
	for r in [11, 12]:
		put(26, r, "P")
		put(27, r, "P")
	for r in [10, 11, 12]:
		put(34, r, "P")
		put(35, r, "P")

	var steps = [1, 2, 3, 2, 1]
	for i in range(steps.size()):
		for h in range(steps[i]):
			put(50 + i, 12 - h, "H")
	for i in range(6):
		for h in range(i + 1):
			put(98 + i, 12 - h, "H")

	for i in range(4):
		put(21 + i, 8, "o")
	for i in range(3):
		put(40 + i, 10, "o")
	for i in range(4):
		put(85 + i, 10, "o")
	for i in range(3):
		put(76 + i, 7, "o")
	put(FLAG_COL, 12, "F")

	enemies = []
	var spawns = [[16, 0], [20, 0], [30, 1], [38, 0], [46, 0], [58, 1], [60, 0], [68, 0], [72, 0], [80, 1], [82, 0], [92, 0], [94, 1]]
	for s in spawns:
		var speed = 50.0 if s[1] == 0 else 95.0
		enemies.append({"x": s[0] * T + 2.0, "y": 13.0 * T - 28, "vx": -speed, "vy": 0.0, "kind": s[1], "active": false, "squish": 0.0, "gone": false})
	items = []
	debris = []
	pops = []
	p = {"x": 3.0 * T, "y": 12.0 * T - 8, "vx": 0.0, "vy": 0.0}
	big = false
	face = 1
	inv = 0.0
	cam_x = 0.0
	state = State.PLAY


func solid_at(x, y):
	var c = floori(x / T)
	var r = floori(y / T)
	if c < 0 or c >= COLS:
		return true
	if r < 0 or r >= ROWS:
		return false
	return SOLID.contains(tiles[r][c])


func box_hits(x, y, w, h):
	var c0 = floori(x / T)
	var c1 = floori((x + w - 0.01) / T)
	var r0 = floori(y / T)
	var r1 = floori((y + h - 0.01) / T)
	for c in range(c0, c1 + 1):
		for r in range(r0, r1 + 1):
			if solid_at(c * T + 1, r * T + 1):
				return true
	return false


func move_body(b, w, h, dt, is_player = false):
	var flags = 0
	b.x += b.vx * dt
	if box_hits(b.x, b.y, w, h):
		if b.vx > 0:
			b.x = floor((b.x + w) / T) * T - w
		else:
			b.x = (floor(b.x / T) + 1) * T
		b.vx = 0.0 if is_player else b.vx
		flags |= 1
	b.y += b.vy * dt
	if box_hits(b.x, b.y, w, h):
		if b.vy > 0:
			b.y = floor((b.y + h) / T) * T - h
			flags |= 2
		else:
			if is_player:
				bump_head(b, w)
			b.y = (floor(b.y / T) + 1) * T
			flags |= 4
		b.vy = 0.0
	return flags


func bump_head(b, w):
	var r = floori(b.y / T)
	var cc = floori((b.x + w / 2.0) / T)
	for c in [cc, floori(b.x / T), floori((b.x + w - 0.01) / T)]:
		if r >= 0 and c >= 0 and c < COLS and (tiles[r][c] == "?" or tiles[r][c] == "B"):
			hit_block(c, r)
			return


func hit_block(c, r):
	if tiles[r][c] == "?":
		tiles[r][c] = "U"
		if contents.get(Vector2i(c, r), "coin") == "mushroom":
			items.append({"x": c * T + 2.0, "y": r * T - 30.0, "vx": 80.0, "vy": 0.0})
		else:
			coins += 1
			score += 100
			pops.append({"x": c * T + T / 2.0, "y": r * T - 10.0, "t": 0.0})
	elif big:
		tiles[r][c] = "."
		score += 50
		for i in range(4):
			var dx = -1 if i % 2 == 0 else 1
			debris.append({"x": c * T + 8.0 + (i % 2) * 16, "y": r * T + 8.0 + (i / 2) * 16, "vx": dx * randf_range(60, 140), "vy": randf_range(-420, -260), "t": 0.0})


# ---------- Логика ----------

func overlap(ax, ay, aw, ah, bx, by, bw, bh):
	return ax < bx + bw and ax + aw > bx and ay < by + bh and ay + ah > by


func update_play(delta):
	var ph = 56 if big else 32
	var dir = 0
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		dir -= 1
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		dir += 1
	var run = Input.is_key_pressed(KEY_SHIFT)
	var held = Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W)

	var target = dir * (RUN_SPEED if run else WALK_SPEED)
	var acc = 900.0 if on_ground else 550.0
	if dir == 0:
		acc = 700.0 if on_ground else 200.0
	elif on_ground and p.vx * dir < 0:
		acc = 1800.0
	p.vx = move_toward(p.vx, target, acc * delta)
	if dir != 0:
		face = dir

	jump_buf -= delta
	if jump_buf > 0 and on_ground:
		p.vy = -JUMP - abs(p.vx) * 0.12
		jump_buf = 0.0
		on_ground = false
	var g = GRAV
	if p.vy < 0 and not held:
		g *= 2.5
	p.vy = min(p.vy + g * delta, 850.0)

	var f = move_body(p, 24, ph, delta, true)
	on_ground = f & 2 != 0
	if p.x < cam_x:
		p.x = cam_x
		p.vx = max(p.vx, 0.0)
	if on_ground:
		walk_t += abs(p.vx) * delta * 0.045
	inv = max(inv - delta, 0.0)

	cam_x = clamp(max(cam_x, p.x - 300), 0, COLS * T - W)

	collect_coins(ph)
	update_enemies(delta, ph)
	update_items(delta, ph)
	update_effects(delta)

	if p.y > H + 60:
		die()
	elif p.x + 24 > FLAG_COL * T + 14:
		score += 1000
		state = State.WIN


func collect_coins(ph):
	for c in range(floori(p.x / T), floori((p.x + 23) / T) + 1):
		for r in range(floori(p.y / T), floori((p.y + ph - 1) / T) + 1):
			if r >= 0 and r < ROWS and c >= 0 and c < COLS and tiles[r][c] == "o":
				tiles[r][c] = "."
				coins += 1
				score += 50


func update_enemies(delta, ph):
	for e in enemies:
		if e.squish > 0:
			e.squish -= delta
			if e.squish <= 0:
				e.gone = true
			continue
		if not e.active:
			if e.x < cam_x + W + 40:
				e.active = true
			else:
				continue
		e.vy = min(e.vy + GRAV * delta, 800.0)
		var f = move_body(e, 28, 28, delta)
		if f & 1:
			e.vx = -e.vx
		if e.kind == 1 and f & 2:
			var ahead = e.x + (34 if e.vx > 0 else -6)
			if not solid_at(ahead, e.y + 32):
				e.vx = -e.vx
		if e.y > H + 60:
			e.gone = true
			continue
		if overlap(p.x + 2, p.y, 20, ph, e.x, e.y, 28, 28):
			if p.vy > 0 and p.y + ph - e.y < 20:
				e.squish = 0.5
				p.vy = -380.0
				score += 100
			elif inv <= 0:
				hurt()
	enemies = enemies.filter(func(e): return not e.gone)


func update_items(delta, ph):
	for it in items:
		it.vy = min(it.vy + GRAV * delta, 800.0)
		var f = move_body(it, 28, 28, delta)
		if f & 1:
			it.vx = -it.vx
		if overlap(p.x, p.y, 24, ph, it.x, it.y, 28, 28):
			it.y = 9999
			score += 1000
			if not big:
				big = true
				p.y -= 24
		elif it.y > H + 60:
			it.y = 9999
	items = items.filter(func(it): return it.y < 9000)


func update_effects(delta):
	for d in debris:
		d.vy += GRAV * delta
		d.x += d.vx * delta
		d.y += d.vy * delta
		d.t += delta
	debris = debris.filter(func(d): return d.t < 1.2)
	for c in pops:
		c.t += delta
	pops = pops.filter(func(c): return c.t < 0.5)


func hurt():
	if big:
		big = false
		p.y += 24
		inv = 1.5
	else:
		die()


func die():
	state = State.DEAD
	p.vy = -520.0
	dead_t = 2.0


func update_dead(delta):
	p.vy += GRAV * delta
	p.y += p.vy * delta
	dead_t -= delta
	if dead_t <= 0:
		lives -= 1
		if lives <= 0:
			state = State.OVER
		else:
			load_level()


# ---------- Рисование ----------

func text(s, x, y, size, color, centered = true):
	var pos = Vector2(x, y)
	if centered:
		var w = font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		pos.x = x - w / 2.0
	draw_string(font, pos + Vector2(3, 3), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0, 0, 0, 0.6))
	draw_string(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func draw_background():
	var bands = ["4a90e2", "6aaef0", "8cc4f5", "b4dcf8", "d6eefa"]
	for i in range(bands.size()):
		draw_rect(Rect2(0, i * 100, W, 100), Color(bands[i]))
	for i in range(-1, 4):
		var cx = i * 400 - fposmod(cam_x * 0.2, 400)
		draw_colored_polygon(PackedVector2Array([Vector2(cx, 416), Vector2(cx + 150, 210), Vector2(cx + 300, 416)]), Color("7d9bc4"))
		draw_colored_polygon(PackedVector2Array([Vector2(cx + 120, 416), Vector2(cx + 260, 270), Vector2(cx + 400, 416)]), Color("8aa8cc"))
	for i in range(-1, 5):
		var cx = i * 260 - fposmod(cam_x * 0.45, 260)
		draw_circle(Vector2(cx + 100, 440), 90, Color("5fb04a"))
		draw_circle(Vector2(cx + 190, 450), 60, Color("55a342"))
	for i in range(-1, 4):
		var cx = i * 300 - fposmod(cam_x * 0.1, 300) + 60
		var cy = 70 + (i % 2) * 50
		draw_circle(Vector2(cx, cy), 22, Color.WHITE)
		draw_circle(Vector2(cx + 26, cy + 5), 18, Color.WHITE)
		draw_circle(Vector2(cx - 24, cy + 7), 16, Color.WHITE)


func draw_tile(c, r):
	var x = c * T
	var y = r * T
	var ch = tiles[r][c]
	if ch == "#":
		draw_rect(Rect2(x, y, T, T), Color("a0622d"))
		draw_rect(Rect2(x + 6, y + 14, 4, 4), Color("7d4a20"))
		draw_rect(Rect2(x + 20, y + 22, 4, 4), Color("7d4a20"))
		if r == 0 or tiles[r - 1][c] != "#":
			draw_rect(Rect2(x, y, T, 9), Color("4caf3a"))
			draw_rect(Rect2(x, y + 9, T, 3), Color("2f7d22"))
	elif ch == "B":
		draw_rect(Rect2(x, y, T, T), Color("c9682b"))
		for i in range(1, 3):
			draw_line(Vector2(x, y + i * 11), Vector2(x + T, y + i * 11), Color("6b2e10"), 2)
		draw_line(Vector2(x + 16, y), Vector2(x + 16, y + 11), Color("6b2e10"), 2)
		draw_line(Vector2(x + 8, y + 11), Vector2(x + 8, y + 22), Color("6b2e10"), 2)
		draw_line(Vector2(x + 24, y + 11), Vector2(x + 24, y + 22), Color("6b2e10"), 2)
		draw_line(Vector2(x + 16, y + 22), Vector2(x + 16, y + T), Color("6b2e10"), 2)
		draw_rect(Rect2(x, y, T, T), Color("6b2e10"), false, 2)
	elif ch == "?":
		var shine = 0.12 * sin(time * 6.0 + c)
		draw_rect(Rect2(x, y, T, T), Color("f5b82e").lightened(shine))
		draw_rect(Rect2(x, y, T, T), Color("7a4a0a"), false, 2)
		text("?", x + T / 2.0, y + 25, 20, Color("fff3b0"))
	elif ch == "U":
		draw_rect(Rect2(x, y, T, T), Color("8a6b4a"))
		draw_rect(Rect2(x, y, T, T), Color("4a3622"), false, 2)
	elif ch == "H":
		draw_rect(Rect2(x, y, T, T), Color("8e8e9a"))
		draw_rect(Rect2(x, y, T, 4), Color("c4c4d0"))
		draw_rect(Rect2(x, y + T - 4, T, 4), Color("5a5a66"))
		draw_rect(Rect2(x, y, T, T), Color("3a3a44"), false, 2)
	elif ch == "P":
		draw_rect(Rect2(x, y, T, T), Color("2fa84f"))
		draw_rect(Rect2(x + 5, y, 6, T), Color("6fd98a"))
		draw_rect(Rect2(x + T - 6, y, 6, T), Color("1d7a35"))
		if tiles[r - 1][c] != "P":
			draw_rect(Rect2(x, y, T, 12), Color("39c25c"))
			draw_rect(Rect2(x, y, T, 12), Color("1d5a2a"), false, 2)
	elif ch == "o":
		var w = abs(cos(time * 5.0)) * 9 + 2
		draw_rect(Rect2(x + T / 2.0 - w, y + 7, w * 2, 18), Color("ffd23a"))
		draw_rect(Rect2(x + T / 2.0 - w, y + 7, w * 2, 18), Color("b8860b"), false, 2)


func draw_flag():
	var x = FLAG_COL * T + 14
	draw_rect(Rect2(x, 4 * T, 4, 9 * T), Color("e8e8e8"))
	draw_circle(Vector2(x + 2, 4 * T), 6, Color("ffd23a"))
	var wave = sin(time * 4.0) * 3
	draw_colored_polygon(PackedVector2Array([Vector2(x, 4 * T + 8), Vector2(x - 44, 4 * T + 24 + wave), Vector2(x, 4 * T + 40)]), Color("e63946"))


func draw_hero(feet, dir, frame, air, tall):
	var sy = 1.75 if tall else 1.0
	draw_set_transform(feet, 0, Vector2(dir, sy))
	var skin = Color("f2b880")
	var brown = Color("5a3418")
	var blue = Color("1d4ed8")
	var red = Color("d62828")
	var legs = [Rect2(-10, -9, 9, 9), Rect2(1, -9, 9, 9)]
	if air:
		legs = [Rect2(-12, -10, 10, 9), Rect2(3, -6, 10, 6)]
	elif frame == 1:
		legs = [Rect2(-11, -7, 9, 7), Rect2(3, -9, 8, 9)]
	elif frame == 2:
		legs = [Rect2(-9, -9, 8, 9), Rect2(2, -7, 9, 7)]
	for l in legs:
		draw_rect(l, blue)
		draw_rect(Rect2(l.position.x, -3, l.size.x + 1, 3), brown)
	draw_rect(Rect2(-9, -22, 18, 6), red)
	draw_rect(Rect2(-9, -17, 18, 9), blue)
	draw_rect(Rect2(-5, -15, 3, 3), Color("ffd23a"))
	draw_rect(Rect2(3, -15, 3, 3), Color("ffd23a"))
	if air:
		draw_rect(Rect2(-13, -28, 5, 9), red)
		draw_rect(Rect2(8, -28, 5, 9), red)
		draw_rect(Rect2(-13, -31, 5, 4), skin)
		draw_rect(Rect2(8, -31, 5, 4), skin)
	else:
		draw_rect(Rect2(-13, -22, 5, 9), red)
		draw_rect(Rect2(8, -22, 5, 9), red)
		draw_rect(Rect2(-13, -14, 5, 4), skin)
		draw_rect(Rect2(8, -14, 5, 4), skin)
	draw_rect(Rect2(-9, -30, 18, 9), skin)
	draw_rect(Rect2(-10, -34, 20, 6), red)
	draw_rect(Rect2(2, -30, 10, 3), red)
	draw_rect(Rect2(-9, -28, 3, 7), brown)
	draw_rect(Rect2(3, -27, 3, 4), Color.BLACK)
	draw_rect(Rect2(1, -23, 9, 3), brown)
	draw_set_transform(Vector2(-cam_x, 0))


func draw_enemy(e):
	var x = e.x
	var y = e.y
	var step = int(time * 8 + x * 0.1) % 2
	if e.kind == 0:
		var body = Color("8b4a1c")
		if e.squish > 0:
			draw_rect(Rect2(x, y + 20, 28, 8), body)
			draw_rect(Rect2(x + 4, y + 26, 20, 3), Color("2a1608"))
			return
		draw_circle(Vector2(x + 14, y + 13), 14, body)
		draw_rect(Rect2(x + 3, y + 13, 22, 7), Color("e8c9a0"))
		draw_rect(Rect2(x + 2 + step * 3, y + 22, 10, 6), Color("2a1608"))
		draw_rect(Rect2(x + 16 - step * 3, y + 22, 10, 6), Color("2a1608"))
		draw_rect(Rect2(x + 6, y + 8, 6, 8), Color.WHITE)
		draw_rect(Rect2(x + 16, y + 8, 6, 8), Color.WHITE)
		draw_rect(Rect2(x + 9, y + 11, 3, 5), Color.BLACK)
		draw_rect(Rect2(x + 16, y + 11, 3, 5), Color.BLACK)
		draw_line(Vector2(x + 5, y + 6), Vector2(x + 12, y + 9), Color.BLACK, 2)
		draw_line(Vector2(x + 23, y + 6), Vector2(x + 16, y + 9), Color.BLACK, 2)
	else:
		var green = Color("2fa84f")
		if e.squish > 0:
			draw_rect(Rect2(x, y + 20, 28, 8), green)
			draw_rect(Rect2(x, y + 20, 28, 8), Color("1d5a2a"), false, 2)
			return
		var dir = 1 if e.vx > 0 else -1
		draw_circle(Vector2(x + 14, y + 17), 14, green)
		draw_rect(Rect2(x, y + 17, 28, 8), Color("e8c9a0"))
		draw_circle(Vector2(x + 14, y + 17), 14, Color("1d5a2a"), false, 2)
		draw_line(Vector2(x + 14, y + 4), Vector2(x + 14, y + 17), Color("1d5a2a"), 2)
		draw_line(Vector2(x + 5, y + 10), Vector2(x + 23, y + 10), Color("1d5a2a"), 2)
		draw_circle(Vector2(x + 14 + dir * 12, y + 20), 6, Color("e8c9a0"))
		draw_circle(Vector2(x + 14 + dir * 14, y + 18), 2, Color.BLACK)
		draw_rect(Rect2(x + 3 + step * 4, y + 25, 8, 4), Color("5a3418"))
		draw_rect(Rect2(x + 17 - step * 4, y + 25, 8, 4), Color("5a3418"))


func draw_mushroom(it):
	var x = it.x
	var y = it.y
	draw_rect(Rect2(x + 6, y + 14, 16, 14), Color("f5deb3"))
	draw_circle(Vector2(x + 14, y + 14), 14, Color("e63946"))
	draw_rect(Rect2(x, y + 14, 28, 4), Color("f5deb3"))
	draw_circle(Vector2(x + 8, y + 9), 4, Color.WHITE)
	draw_circle(Vector2(x + 21, y + 9), 4, Color.WHITE)
	draw_rect(Rect2(x + 10, y + 18, 3, 5), Color.BLACK)
	draw_rect(Rect2(x + 16, y + 18, 3, 5), Color.BLACK)


func draw_hud():
	text("SCORE " + str(score).pad_zeros(6), 16, 28, 16, Color.WHITE, false)
	text("COINS " + str(coins).pad_zeros(2), 330, 28, 16, Color("ffd23a"), false)
	text("LIVES " + str(lives), 640, 28, 16, Color.WHITE, false)


func draw_world():
	draw_set_transform(Vector2(-cam_x, 0))
	var c0 = floori(cam_x / T)
	var c1 = min(COLS - 1, c0 + W / T + 1)
	for c in range(c0, c1 + 1):
		for r in range(ROWS):
			if tiles[r][c] != ".":
				draw_tile(c, r)
	draw_flag()
	for it in items:
		draw_mushroom(it)
	for e in enemies:
		if e.active:
			draw_enemy(e)
	for d in debris:
		draw_rect(Rect2(d.x, d.y, 14, 14), Color("c9682b"))
		draw_rect(Rect2(d.x, d.y, 14, 14), Color("6b2e10"), false, 2)
	for c in pops:
		var w = abs(cos(c.t * 20.0)) * 8 + 2
		var cy = c.y - c.t * 120
		draw_rect(Rect2(c.x - w, cy, w * 2, 18), Color("ffd23a"))
	if state != State.DEAD or int(time * 20) % 2 == 0:
		var ph = 56 if big else 32
		var air = not on_ground
		if not (inv > 0 and int(time * 20) % 2 == 0):
			draw_hero(Vector2(p.x + 12, p.y + ph), face, int(walk_t) % 3, air or state == State.DEAD, big)
	draw_set_transform(Vector2.ZERO)


func draw_menu():
	for c in range(-1, W / T + 2):
		var x = c * T - fposmod(cam_x, T)
		draw_rect(Rect2(x, 13 * T, T, 2 * T), Color("a0622d"))
		draw_rect(Rect2(x, 13 * T, T, 9), Color("4caf3a"))
	var bob = sin(time * 3.0) * 6
	text("MARIO", W / 2.0, 150 + bob, 72, Color("ffd23a"))
	text("ADVENTURE", W / 2.0, 205 + bob, 24, Color("e63946"))
	for i in range(menu_items.size()):
		var selected = i == menu_index
		var color = Color("e63946") if selected else Color.WHITE
		var label = "> " + menu_items[i] + " <" if selected else menu_items[i]
		text(label, W / 2.0, 290 + i * 50, 26, color)
	text("ARROWS - MOVE   SHIFT - RUN   SPACE - JUMP", W / 2.0, 458, 12, Color.WHITE)
	var hx = fposmod(time * 120, W + 100) - 50
	draw_hero(Vector2(hx, 13 * T), 1, int(time * 8) % 3, false, false)


func draw_end(title, color):
	draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, 0.6))
	text(title, W / 2.0, 220, 48, color)
	text("SCORE " + str(score), W / 2.0, 290, 24, Color.WHITE)
	if int(time * 2) % 2 == 0:
		text("PRESS ENTER", W / 2.0, 380, 20, Color("e63946"))


func _draw():
	draw_background()
	if state == State.MENU:
		draw_menu()
		return
	draw_world()
	draw_hud()
	if state == State.WIN:
		draw_end("YOU WIN!", Color("ffd23a"))
	elif state == State.OVER:
		draw_end("GAME OVER", Color("e63946"))
