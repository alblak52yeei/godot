extends Node2D

enum State { MENU, PLAY, DEAD, OVER, WIN }

const T = 32
const COLS = 20
const ROWS = 13
const OY = 64
const W = 640
const H = 480
const SOLID = "T~RbCO"
const DIRS = [Vector2(0, 1), Vector2(0, -1), Vector2(-1, 0), Vector2(1, 0)]

var font = load("res://atariclassic-regular.ttf")

var rooms = [
	[
		[
			"TTTTTTTTTTTTTTTTTTTT",
			"T..b.......T....b..T",
			"T...........RR.....T",
			"T..TT..............T",
			"T..................T",
			"T......b...........p",
			"T..................p",
			"T.........b........p",
			"T..................T",
			"T...~~.............T",
			"T...~~.....b.......T",
			"T..................T",
			"TTTTTTTTTppTTTTTTTTT",
		],
		[
			"TTTTTTTTTTTTTTTTTTTT",
			"T..................T",
			"T......RRCRR.......T",
			"T.....b......b.....T",
			"T..................T",
			"p..................p",
			"p....~~~~..........p",
			"p....~~~~..........p",
			"T..................T",
			"T.........T........T",
			"T..................T",
			"T..................T",
			"TTTTTTTTTppTTTTTTTTT",
		],
		[
			"TTTTTTTTTTTTTTTTTTTT",
			"TTT.....TT.....b..TT",
			"TT.......b.......TTT",
			"T..................T",
			"T....TT.......bb...T",
			"p..................T",
			"p......R...........T",
			"p..................T",
			"T..................T",
			"T.....bb...........T",
			"T..................T",
			"T...TT.............T",
			"TTTTTTTTTppTTTTTTTTT",
		],
	],
	[
		[
			"TTTTTTTTTppTTTTTTTTT",
			"T..................T",
			"T..TT..............T",
			"T..................T",
			"T.....~~~~~~.......T",
			"T.....~~~~~~.......p",
			"T..................p",
			"T....b.............p",
			"T..................T",
			"T.......b..........T",
			"T..................T",
			"T...R...........R..T",
			"TTTTTTTTTTTTTTTTTTTT",
		],
		[
			"TTTTTTTTTppTTTTTTTTT",
			"T..................T",
			"T..bb..........bb..T",
			"T..................T",
			"T......RR..RR......T",
			"p..................p",
			"p..................p",
			"p..................p",
			"T......RR..RR......T",
			"T..................T",
			"T..bb..........bb..T",
			"T..................T",
			"TTTTTTTTTTTTTTTTTTTT",
		],
		[
			"TTTTTTTTTppTTTTTTTTT",
			"T..................T",
			"T..................T",
			"T.......RRRRRR.....T",
			"T.......R....R.....T",
			"p.......R..C.R.....T",
			"p.......R....R.....T",
			"p..................T",
			"T..................T",
			"T...T..........T...T",
			"T..................T",
			"T..................T",
			"TTTTTTTTTTTTTTTTTTTT",
		],
	],
]

var spawns = {
	Vector2i(0, 0): [[8, 3, 0], [14, 9, 0]],
	Vector2i(1, 0): [[5, 10, 0], [15, 3, 1], [12, 8, 0]],
	Vector2i(2, 0): [[6, 3, 1], [14, 7, 1], [10, 10, 0], [12, 3, 2]],
	Vector2i(0, 1): [[4, 8, 0], [14, 9, 0], [10, 2, 1]],
	Vector2i(1, 1): [[4, 3, 2], [15, 9, 2], [10, 6, 0]],
	Vector2i(2, 1): [[5, 9, 2], [15, 3, 2], [10, 9, 1], [4, 2, 1]],
}

var state = State.MENU
var menu_index = 0
var menu_items = ["START", "QUIT"]

var world = []
var grid = []
var rx = 0
var ry = 0
var p = {}
var enemies = []
var arrows = []
var pickups = []
var parts = []
var fx = {}
var msg = ""
var msg_t = 0.0
var fade = 0.0
var finish_t = 0.0
var dead_t = 0.0
var swing_id = 0
var time = 0.0


func _ready():
	build_world()
	grid = world[0][0]


func _process(delta):
	delta = min(delta, 0.033)
	time += delta
	if state == State.PLAY:
		update_play(delta)
	elif state == State.DEAD:
		dead_t -= delta
		update_parts(delta)
		if dead_t <= 0:
			state = State.OVER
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
				new_game()
	elif k == KEY_ESCAPE:
		state = State.MENU
		grid = world[0][0]
	elif state == State.PLAY:
		if k == KEY_SPACE or k == KEY_J:
			attack()
		elif k == KEY_K or k == KEY_X:
			shoot()
		elif k == KEY_E:
			interact()
	elif (state == State.OVER or state == State.WIN) and k == KEY_ENTER:
		state = State.MENU
		grid = world[0][0]


# ---------- Мир ----------

func build_world():
	world = []
	for y in range(2):
		var line = []
		for x in range(3):
			var g = []
			for s in rooms[y][x]:
				var row = []
				for c in range(COLS):
					row.append(s[c] if c < s.length() else ".")
				g.append(row)
			line.append(g)
		world.append(line)


func new_game():
	build_world()
	rx = 0
	ry = 0
	grid = world[0][0]
	p = {"x": 3.0 * T, "y": 6.5 * T, "face": 0, "hp": 6, "max": 6, "arrows": 0, "bow": false,
		"swing": 0.0, "cd": 0.0, "inv": 0.0, "kn": Vector2.ZERO, "walk": 0.0, "moving": false}
	arrows = []
	pickups = []
	parts = []
	fx = {}
	msg = ""
	finish_t = 0.0
	fade = 0.0
	spawn_enemies()
	state = State.PLAY


func tile_at(x, y):
	var c = floori(x / T)
	var r = floori(y / T)
	if c < 0 or c >= COLS or r < 0 or r >= ROWS:
		return "."
	return grid[r][c]


func box_hits(x, y, hw, hh):
	for d in [Vector2(-hw, -hh), Vector2(hw, -hh), Vector2(-hw, hh), Vector2(hw, hh)]:
		if SOLID.contains(tile_at(x + d.x, y + d.y)):
			return true
	return false


func move_actor(b, d, hw, flying = false, bounded = true):
	var blocked = false
	if flying or not box_hits(b.x + d.x, b.y, hw, hw):
		b.x += d.x
	else:
		blocked = true
	if flying or not box_hits(b.x, b.y + d.y, hw, hw):
		b.y += d.y
	else:
		blocked = true
	if bounded:
		b.x = clamp(b.x, 12, COLS * T - 12)
		b.y = clamp(b.y, 12, ROWS * T - 12)
	return blocked


func spawn_enemies():
	enemies = []
	for s in spawns[Vector2i(rx, ry)]:
		var e = {"kind": s[2], "x": s[0] * T + 16.0, "y": s[1] * T + 16.0, "hp": [2, 1, 3][s[2]],
			"dir": Vector2.RIGHT, "t": randf_range(0.2, 1.0), "moving": false, "flash": 0.0,
			"kn": Vector2.ZERO, "dying": -1.0, "hit": 0}
		for i in range(30):
			if not SOLID.contains(tile_at(e.x, e.y)):
				break
			e.x += T
		enemies.append(e)


func change_room(nx, ny):
	rx = nx
	ry = ny
	grid = world[ry][rx]
	arrows = []
	pickups = []
	fade = 0.3
	spawn_enemies()


func check_edges():
	var nx = rx
	var ny = ry
	if p.x < 0:
		nx -= 1
		p.x = COLS * T - 12
	elif p.x > COLS * T:
		nx += 1
		p.x = 12
	elif p.y < 0:
		ny -= 1
		p.y = ROWS * T - 12
	elif p.y > ROWS * T:
		ny += 1
		p.y = 12
	else:
		return
	if nx < 0 or nx > 2 or ny < 0 or ny > 1:
		p.x = clamp(p.x, 12, COLS * T - 12)
		p.y = clamp(p.y, 12, ROWS * T - 12)
	else:
		change_room(nx, ny)


# ---------- Логика ----------

func fvec():
	return DIRS[p.face]


func attack():
	if p.swing > 0:
		return
	p.swing = 0.22
	swing_id += 1
	for dist in [14, 26, 36]:
		var pos = Vector2(p.x, p.y) + fvec() * dist
		var c = floori(pos.x / T)
		var r = floori(pos.y / T)
		if c >= 0 and c < COLS and r >= 0 and r < ROWS and grid[r][c] == "b":
			grid[r][c] = "."
			burst(c * T + 16.0, r * T + 16.0, Color("4fa83d"), 8)
			if randf() < 0.4:
				pickups.append({"x": c * T + 16.0, "y": r * T + 16.0, "kind": 0, "t": 0.0})


func shoot():
	if not p.bow or p.arrows <= 0 or p.cd > 0:
		return
	p.arrows -= 1
	p.cd = 0.35
	arrows.append({"x": p.x, "y": p.y, "v": fvec() * 420.0})


func interact():
	for dist in [20, 30]:
		var pos = Vector2(p.x, p.y) + fvec() * dist
		var c = floori(pos.x / T)
		var r = floori(pos.y / T)
		if c >= 0 and c < COLS and r >= 0 and r < ROWS and grid[r][c] == "C":
			open_chest(c, r)
			return


func open_chest(c, r):
	grid[r][c] = "O"
	if Vector2i(rx, ry) == Vector2i(1, 0):
		p.bow = true
		p.arrows += 15
		fx = {"kind": 0, "x": c * T + 16.0, "y": r * T, "t": 0.0}
		show_msg("YOU FOUND THE BOW! PRESS K")
	else:
		fx = {"kind": 1, "x": c * T + 16.0, "y": r * T, "t": 0.0}
		show_msg("THE GOLDEN TRIFORCE!")
		finish_t = 2.5


func show_msg(s):
	msg = s
	msg_t = 3.0


func burst(x, y, color, n):
	for i in range(n):
		parts.append({"x": x, "y": y, "v": Vector2.from_angle(randf() * TAU) * randf_range(40, 150), "t": 0.0, "color": color})


func update_parts(delta):
	for q in parts:
		q.x += q.v.x * delta
		q.y += q.v.y * delta
		q.v *= 0.94
		q.t += delta
	parts = parts.filter(func(q): return q.t < 0.5)


func update_play(delta):
	var v = Vector2.ZERO
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		v.x -= 1
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		v.x += 1
	if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W):
		v.y -= 1
	if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S):
		v.y += 1
	p.moving = v != Vector2.ZERO
	if p.moving:
		if abs(v.x) > abs(v.y) or (abs(v.x) == abs(v.y) and p.face >= 2):
			p.face = 2 if v.x < 0 else 3
		else:
			p.face = 1 if v.y < 0 else 0
	var speed = 190.0 if Input.is_key_pressed(KEY_SHIFT) else 110.0
	var d = v.normalized() * speed * delta + p.kn * delta
	move_actor(p, d, 9, false, false)
	p.kn = p.kn.move_toward(Vector2.ZERO, 900 * delta)
	if p.moving:
		p.walk += speed * delta * 0.07
	p.swing = max(p.swing - delta, 0.0)
	p.cd = max(p.cd - delta, 0.0)
	p.inv = max(p.inv - delta, 0.0)
	fade = max(fade - delta, 0.0)
	msg_t = max(msg_t - delta, 0.0)
	check_edges()

	update_enemies(delta)
	update_arrows(delta)
	update_pickups(delta)
	update_parts(delta)
	if not fx.is_empty():
		fx.t += delta
	if finish_t > 0:
		finish_t -= delta
		if finish_t <= 0:
			state = State.WIN


func hurt_enemy(e, n, from):
	e.hp -= n
	e.flash = 0.15
	e.kn = (Vector2(e.x, e.y) - from).normalized() * 260
	if e.hp <= 0:
		e.dying = 0.0
		burst(e.x, e.y, [Color("5bd35b"), Color("a05cd6"), Color("e8e8e8")][e.kind], 10)
		var r = randf()
		if r < 0.35:
			pickups.append({"x": e.x, "y": e.y, "kind": 0, "t": 0.0})
		elif r < 0.6 and p.bow:
			pickups.append({"x": e.x, "y": e.y, "kind": 1, "t": 0.0})


func hurt_player(n, from):
	p.hp -= n
	p.inv = 1.0
	p.kn = (Vector2(p.x, p.y) - from).normalized() * 280
	if p.hp <= 0:
		p.hp = 0
		state = State.DEAD
		dead_t = 1.5
		burst(p.x, p.y, Color("2e9e4a"), 12)


func update_enemies(delta):
	var pp = Vector2(p.x, p.y)
	for e in enemies:
		if e.dying >= 0:
			e.dying += delta
			continue
		e.flash = max(e.flash - delta, 0.0)
		e.t -= delta
		var pos = Vector2(e.x, e.y)
		var v = Vector2.ZERO
		if e.kind == 0:
			if e.t <= 0:
				e.moving = not e.moving
				e.t = 0.4 if e.moving else randf_range(0.6, 1.2)
				e.dir = (pp - pos).normalized() if randf() < 0.5 else Vector2.from_angle(randf() * TAU)
			if e.moving:
				v = e.dir * 90
		elif e.kind == 1:
			if e.t <= 0:
				e.t = randf_range(0.3, 0.8)
				e.dir = (pp - pos).normalized() if randf() < 0.4 else Vector2.from_angle(randf() * TAU)
			v = e.dir * 110
		else:
			if pos.distance_to(pp) < 230:
				v = (pp - pos).normalized() * 65
			else:
				if e.t <= 0:
					e.t = randf_range(0.8, 1.6)
					e.dir = Vector2.from_angle(randf() * TAU)
				v = e.dir * 40
		if move_actor(e, (v + e.kn) * delta, 11, e.kind == 1) and e.kind != 1:
			e.dir = -e.dir
		e.kn = e.kn.move_toward(Vector2.ZERO, 900 * delta)

		if p.swing > 0:
			var sc = pp + fvec() * 24
			if e.hit != swing_id and abs(e.x - sc.x) < 27 and abs(e.y - sc.y) < 27:
				e.hit = swing_id
				hurt_enemy(e, 1, pp)
		if e.dying < 0 and p.inv <= 0 and pos.distance_to(pp) < 20:
			hurt_player(2 if e.kind == 2 else 1, pos)
	enemies = enemies.filter(func(e): return e.dying < 0.45)


func update_arrows(delta):
	for a in arrows:
		a.x += a.v.x * delta
		a.y += a.v.y * delta
		for e in enemies:
			if e.dying < 0 and abs(e.x - a.x) < 14 and abs(e.y - a.y) < 14:
				hurt_enemy(e, 2, Vector2(a.x, a.y) - a.v.normalized() * 10)
				a.x = -999
				break
		if SOLID.contains(tile_at(a.x, a.y)):
			a.x = -999
	arrows = arrows.filter(func(a): return a.x > 0 and a.x < COLS * T and a.y > 0 and a.y < ROWS * T)


func update_pickups(delta):
	for k in pickups:
		k.t += delta
		if abs(k.x - p.x) < 18 and abs(k.y - p.y) < 18:
			if k.kind == 0:
				p.hp = min(p.hp + 2, p.max)
			else:
				p.arrows += 5
			k.t = 99.0
	pickups = pickups.filter(func(k): return k.t < 9.0)


# ---------- Рисование ----------

func text(s, x, y, size, color, centered = true):
	var pos = Vector2(x, y)
	if centered:
		var w = font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		pos.x = x - w / 2.0
	draw_string(font, pos + Vector2(3, 3), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0, 0, 0, 0.6))
	draw_string(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func xf(pos, rot = 0.0, sc = Vector2.ONE):
	draw_set_transform(pos + Vector2(0, OY), rot, sc)


func draw_tile(c, r):
	var x = c * T
	var y = r * T
	var ch = grid[r][c]
	var h = (c * 7 + r * 13 + rx * 5 + ry * 11) % 5
	if ch == "p":
		draw_rect(Rect2(x, y, T, T), Color("dcc48c"))
		draw_rect(Rect2(x + 6 + h * 3, y + 8, 3, 3), Color("bfa56c"))
		draw_rect(Rect2(x + 20 - h * 2, y + 21, 3, 3), Color("bfa56c"))
		return
	if ch == "~":
		draw_rect(Rect2(x, y, T, T), Color("2f6fd0"))
		var o = sin(time * 2.0 + c + r) * 4
		draw_line(Vector2(x + 5 + o, y + 10), Vector2(x + 15 + o, y + 10), Color("7fb2f0"), 2)
		draw_line(Vector2(x + 14 - o, y + 23), Vector2(x + 26 - o, y + 23), Color("7fb2f0"), 2)
		return
	draw_rect(Rect2(x, y, T, T), Color("5aa845") if (c + r) % 2 == 0 else Color("62b04c"))
	if h == 0:
		draw_line(Vector2(x + 8, y + 24), Vector2(x + 8, y + 18), Color("3f8a30"), 2)
		draw_line(Vector2(x + 12, y + 24), Vector2(x + 13, y + 19), Color("3f8a30"), 2)
	if ch == "T":
		draw_circle(Vector2(x + 16, y + 17), 16, Color("1f5e24"))
		draw_circle(Vector2(x + 14, y + 14), 11, Color("2e8231"))
		draw_circle(Vector2(x + 11, y + 11), 5, Color("43a145"))
	elif ch == "R":
		draw_rect(Rect2(x + 3, y + 6, 26, 22), Color("5d5d68"))
		draw_rect(Rect2(x + 3, y + 6, 26, 14), Color("8a8a96"))
		draw_rect(Rect2(x + 6, y + 8, 10, 4), Color("b4b4c0"))
		draw_rect(Rect2(x + 3, y + 6, 26, 22), Color("34343c"), false, 2)
	elif ch == "b":
		draw_circle(Vector2(x + 16, y + 18), 13, Color("2f8a2f"))
		draw_circle(Vector2(x + 13, y + 14), 10, Color("4fb04a"))
		draw_circle(Vector2(x + 20, y + 20), 2, Color("d63a4a"))
		draw_circle(Vector2(x + 10, y + 19), 2, Color("d63a4a"))
	elif ch == "C" or ch == "O":
		draw_rect(Rect2(x + 3, y + 12, 26, 17), Color("8a5a2b"))
		draw_rect(Rect2(x + 3, y + 12, 26, 17), Color("3e2610"), false, 2)
		draw_rect(Rect2(x + 3, y + 19, 26, 3), Color("d8a93a"))
		if ch == "C":
			draw_rect(Rect2(x + 3, y + 5, 26, 9), Color("a46a32"))
			draw_rect(Rect2(x + 3, y + 5, 26, 9), Color("3e2610"), false, 2)
			draw_rect(Rect2(x + 13, y + 17, 6, 7), Color("ffd23a"))
		else:
			draw_rect(Rect2(x + 5, y + 14, 22, 5), Color("1a0f06"))
			draw_rect(Rect2(x + 3, y + 1, 26, 8), Color("a46a32"))
			draw_rect(Rect2(x + 3, y + 1, 26, 8), Color("3e2610"), false, 2)


func draw_hero(pos, face, walk, moving, alpha = 1.0, rot = 0.0, sc = 1.0):
	var side = face >= 2
	xf(pos, rot, Vector2((-1 if face == 2 else 1) * sc, sc))
	var step = int(walk) % 2 if moving else 0
	var skin = Color("f2c08c", alpha)
	var green = Color("2e9e4a", alpha)
	var dark = Color("1f6e32", alpha)
	draw_circle(Vector2(0, 13), 10, Color(0, 0, 0, 0.25 * alpha))
	draw_rect(Rect2(-7, 6 - step * 2, 6, 7), Color("8a5a2b", alpha))
	draw_rect(Rect2(1, 4 + step * 2, 6, 7), Color("8a5a2b", alpha))
	draw_rect(Rect2(-9, -5, 18, 13), green)
	draw_rect(Rect2(-9, 3, 18, 2), Color("8a5a2b", alpha))
	draw_circle(Vector2(0, -9), 9, skin)
	if face == 1:
		draw_circle(Vector2(0, -10), 9, green)
	else:
		draw_rect(Rect2(-9, -19, 18, 8), green)
		draw_colored_polygon(PackedVector2Array([Vector2(-9, -17), Vector2(-14, -8), Vector2(-7, -11)]), green)
		if side:
			draw_circle(Vector2(4, -8), 1.6, Color("1a1a1a", alpha))
		else:
			draw_circle(Vector2(-3.5, -8), 1.6, Color("1a1a1a", alpha))
			draw_circle(Vector2(3.5, -8), 1.6, Color("1a1a1a", alpha))
	if face == 0:
		draw_rect(Rect2(-13, -3, 5, 11), Color("2a5fb0", alpha))
		draw_rect(Rect2(-13, -3, 5, 11), dark, false, 1)
	draw_rect(Rect2(-12, -3, 3, 7), skin)
	draw_rect(Rect2(9, -3, 3, 7), skin)
	draw_set_transform(Vector2(0, OY))


func draw_sword():
	var base = fvec().angle()
	var prog = 1.0 - p.swing / 0.22
	var a = base + lerp(-1.3, 1.3, prog)
	var pos = Vector2(p.x, p.y)
	draw_set_transform(Vector2(0, OY))
	draw_arc(pos, 30, base - 1.3, a, 10, Color(1, 1, 1, 0.45), 4)
	xf(pos, a)
	draw_rect(Rect2(8, -2, 24, 4), Color("e8eef5"))
	draw_rect(Rect2(8, -2, 24, 4), Color("5a6a7a"), false, 1)
	draw_rect(Rect2(5, -6, 4, 12), Color("ffd23a"))
	draw_set_transform(Vector2(0, OY))


func draw_enemy(e):
	var d = clamp(e.dying / 0.45, 0.0, 1.0) if e.dying >= 0 else 0.0
	var a = 1.0 - d
	xf(Vector2(e.x, e.y), d * 4.0, Vector2.ONE * (1.0 - d * 0.7))
	var f = e.flash > 0
	if e.kind == 0:
		var sq = sin(time * 8.0 + e.x) * (3 if e.moving else 1)
		var col = Color.WHITE if f else Color("4cc44c", a)
		draw_circle(Vector2(0, 12), 11, Color(0, 0, 0, 0.25 * a))
		draw_rect(Rect2(-12 - sq, -4 + sq, 24 + sq * 2, 16 - sq), col)
		draw_circle(Vector2(0, -3 + sq), 12 + sq * 0.5, col)
		draw_circle(Vector2(-4, -7 + sq), 3, Color("b8f2b8", a))
		draw_circle(Vector2(-4, -2), 2.5, Color("1a1a1a", a))
		draw_circle(Vector2(4, -2), 2.5, Color("1a1a1a", a))
	elif e.kind == 1:
		var flap = sin(time * 22.0 + e.x) * 8
		var col = Color.WHITE if f else Color("7a3fb0", a)
		var wing = Color("5a2a88", a)
		draw_colored_polygon(PackedVector2Array([Vector2(-4, 0), Vector2(-22, -8 + flap), Vector2(-16, 6)]), wing)
		draw_colored_polygon(PackedVector2Array([Vector2(4, 0), Vector2(22, -8 + flap), Vector2(16, 6)]), wing)
		draw_circle(Vector2(0, 0), 9, col)
		draw_colored_polygon(PackedVector2Array([Vector2(-8, -6), Vector2(-6, -14), Vector2(-2, -8)]), col)
		draw_colored_polygon(PackedVector2Array([Vector2(8, -6), Vector2(6, -14), Vector2(2, -8)]), col)
		draw_circle(Vector2(-3, -1), 2, Color("ff3a3a", a))
		draw_circle(Vector2(3, -1), 2, Color("ff3a3a", a))
	else:
		var step = int(time * 6 + e.x) % 2
		var col = Color.WHITE if f else Color("e8e4d4", a)
		var dk = Color("3a3a3a", a)
		draw_circle(Vector2(0, 13), 10, Color(0, 0, 0, 0.25 * a))
		draw_rect(Rect2(-7, 7 - step * 2, 5, 7), col)
		draw_rect(Rect2(2, 5 + step * 2, 5, 7), col)
		draw_rect(Rect2(-8, -4, 16, 12), col)
		for i in range(3):
			draw_line(Vector2(-6, -1 + i * 4), Vector2(6, -1 + i * 4), dk, 1)
		draw_circle(Vector2(0, -10), 9, col)
		draw_rect(Rect2(-5, -12, 4, 4), dk)
		draw_rect(Rect2(1, -12, 4, 4), dk)
		draw_rect(Rect2(-3, -5, 6, 2), dk)
	draw_set_transform(Vector2(0, OY))


func draw_heart(c, color, half = false):
	var r = 6.5
	draw_circle(c + Vector2(-r, -2.5), r, color)
	if half:
		draw_colored_polygon(PackedVector2Array([c + Vector2(-13, 0), c + Vector2(0, 0), c + Vector2(0, 13)]), color)
	else:
		draw_circle(c + Vector2(r, -2.5), r, color)
		draw_colored_polygon(PackedVector2Array([c + Vector2(-13, 0), c + Vector2(13, 0), c + Vector2(0, 13)]), color)


func draw_bow(c, s = 1.0):
	draw_arc(c, 10 * s, -1.2, 1.2, 10, Color("a46a32"), 3)
	draw_line(c + Vector2(cos(-1.2), sin(-1.2)) * 10 * s, c + Vector2(cos(1.2), sin(1.2)) * 10 * s, Color.WHITE, 1)


func draw_triforce(c, s):
	var gold = Color("ffd23a")
	for o in [Vector2(0, -s), Vector2(-s, s), Vector2(s, s)]:
		draw_colored_polygon(PackedVector2Array([c + o + Vector2(0, -s), c + o + Vector2(-s, s), c + o + Vector2(s, s)]), gold)


func draw_hud():
	draw_rect(Rect2(0, 0, W, OY), Color("1a1a2e"))
	draw_rect(Rect2(0, OY - 3, W, 3), Color("34345a"))
	for i in range(p.max / 2):
		var c = Vector2(30 + i * 34, 26)
		draw_heart(c, Color("3a1a22"))
		var v = clamp(p.hp - i * 2, 0, 2)
		if v == 2:
			draw_heart(c, Color("e63946"))
		elif v == 1:
			draw_heart(c, Color("e63946"), true)
	if p.bow:
		draw_bow(Vector2(160, 30))
		text("x" + str(p.arrows), 182, 38, 14, Color.WHITE, false)
	for y in range(2):
		for x in range(3):
			var cur = x == rx and y == ry
			draw_rect(Rect2(520 + x * 28, 14 + y * 22, 24, 18), Color("ffd23a") if cur else Color("34345a"))
	text("SPACE-SWORD  E-OPEN", 16, 56, 10, Color(1, 1, 1, 0.6), false)


func draw_scene(full = true):
	draw_set_transform(Vector2(0, OY))
	for r in range(ROWS):
		for c in range(COLS):
			draw_tile(c, r)
	if not full:
		return
	for k in pickups:
		if k.t > 6.0 and int(time * 10) % 2 == 0:
			continue
		var bob = sin(time * 6.0) * 2
		if k.kind == 0:
			draw_heart(Vector2(k.x, k.y + bob - 3), Color("e63946"))
		else:
			draw_line(Vector2(k.x - 8, k.y + bob + 6), Vector2(k.x + 8, k.y + bob - 6), Color("e8e8e8"), 2)
			draw_circle(Vector2(k.x + 8, k.y + bob - 6), 3, Color("ffd23a"))
	for e in enemies:
		draw_enemy(e)
	for a in arrows:
		var ang = a.v.angle()
		xf(Vector2(a.x, a.y), ang)
		draw_line(Vector2(-10, 0), Vector2(8, 0), Color("e8e8e8"), 2)
		draw_colored_polygon(PackedVector2Array([Vector2(8, -4), Vector2(14, 0), Vector2(8, 4)]), Color("ffd23a"))
	draw_set_transform(Vector2(0, OY))
	var blink = p.inv > 0 and int(time * 20) % 2 == 0
	if state == State.DEAD:
		draw_hero(Vector2(p.x, p.y), p.face, 0, false, dead_t / 1.5, time * 12.0, max(dead_t / 1.5, 0.1))
	elif not blink:
		draw_hero(Vector2(p.x, p.y), p.face, p.walk, p.moving)
	if p.swing > 0:
		draw_sword()
	if not fx.is_empty():
		var fy = fx.y - min(fx.t * 40, 36) - 10
		if fx.kind == 0:
			draw_bow(Vector2(fx.x, fy), 1.6)
		else:
			draw_triforce(Vector2(fx.x, fy), 9)
	for q in parts:
		draw_rect(Rect2(q.x - 3, q.y - 3, 6, 6), Color(q.color, 1.0 - q.t * 2))
	if fade > 0:
		draw_rect(Rect2(0, 0, W, ROWS * T), Color(0, 0, 0, fade / 0.3))
	if msg_t > 0:
		draw_rect(Rect2(60, 330, 520, 44), Color(0, 0, 0, 0.75))
		draw_rect(Rect2(60, 330, 520, 44), Color("ffd23a"), false, 2)
		text(msg, W / 2.0, 358, 14, Color.WHITE)


func draw_menu():
	draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, 0.55))
	var bob = sin(time * 3.0) * 6
	text("ZELDA", W / 2.0, 150 + bob, 72, Color("ffd23a"))
	text("ADVENTURE", W / 2.0, 200 + bob, 22, Color("5bd35b"))
	for i in range(menu_items.size()):
		var selected = i == menu_index
		var color = Color("e63946") if selected else Color.WHITE
		var label = "> " + menu_items[i] + " <" if selected else menu_items[i]
		text(label, W / 2.0, 290 + i * 50, 24, color)
	text("MOVE - ARROWS   RUN - SHIFT", W / 2.0, 410, 12, Color.WHITE)
	text("SWORD - SPACE   BOW - K   OPEN - E", W / 2.0, 435, 12, Color.WHITE)
	var hx = 100 + fposmod(time * 70, 440)
	draw_hero(Vector2(hx, 7.5 * T), 3, time * 5.0, true)


func draw_end(title, color):
	draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, 0.65))
	text(title, W / 2.0, 220, 44, color)
	if int(time * 2) % 2 == 0:
		text("PRESS ENTER", W / 2.0, 330, 20, Color("e63946"))


func _draw():
	draw_rect(Rect2(0, 0, W, H), Color("1a1a2e"))
	if state == State.MENU:
		draw_scene_menu()
		return
	draw_scene()
	draw_hud()
	if state == State.WIN:
		draw_end("YOU WIN!", Color("ffd23a"))
	elif state == State.OVER:
		draw_end("GAME OVER", Color("e63946"))


func draw_scene_menu():
	draw_scene(false)
	draw_menu()
