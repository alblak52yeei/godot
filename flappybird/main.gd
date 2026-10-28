extends Node2D

enum State { MENU, READY, GAME, OVER }

const W = 480
const H = 720
const GROUND_Y = 630
const GRAVITY = 1500.0
const FLAP = -430.0
const BIRD_X = 150.0
const BIRD_R = 15
const PIPE_W = 70
const GAP = 170
const PIPE_SPEED = 170.0
const PIPE_DIST = 250
const WIN_SCORE = 20

var font = load("res://atariclassic-regular.ttf")

var state = State.MENU
var menu_index = 0
var menu_items = ["PLAY", "QUIT"]

var bird_y = H / 2.0
var bird_vel = 0.0
var pipes = []
var score = 0
var best = 0
var won = false
var scroll = 0.0
var time = 0.0


func _process(delta):
	time += delta
	if state != State.OVER:
		scroll += PIPE_SPEED * delta
	if state == State.READY:
		bird_y = H / 2.0 + sin(time * 5.0) * 8
	elif state == State.GAME:
		update_game(delta)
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
				reset()
	elif k == KEY_ESCAPE:
		state = State.MENU
	elif k == KEY_SPACE or k == KEY_UP:
		if state == State.READY:
			state = State.GAME
			bird_vel = FLAP
		elif state == State.GAME:
			bird_vel = FLAP
		elif state == State.OVER:
			reset()


func reset():
	bird_y = H / 2.0
	bird_vel = 0.0
	pipes.clear()
	score = 0
	won = false
	state = State.READY


func update_game(delta):
	bird_vel += GRAVITY * delta
	bird_y += bird_vel * delta

	if pipes.is_empty() or pipes.back().x < W - PIPE_DIST:
		pipes.append({"x": W + 20.0, "gap": randf_range(170, GROUND_Y - 170), "passed": false})

	for p in pipes:
		p.x -= PIPE_SPEED * delta
		if not p.passed and p.x + PIPE_W < BIRD_X:
			p.passed = true
			score += 1
			if score >= WIN_SCORE:
				finish(true)
				return
	if pipes[0].x < -PIPE_W:
		pipes.pop_front()

	if bird_y + BIRD_R > GROUND_Y or bird_y - BIRD_R < 0:
		finish(false)
		return
	for p in pipes:
		var in_x = BIRD_X + BIRD_R > p.x and BIRD_X - BIRD_R < p.x + PIPE_W
		var in_gap = bird_y - BIRD_R > p.gap - GAP / 2.0 and bird_y + BIRD_R < p.gap + GAP / 2.0
		if in_x and not in_gap:
			finish(false)
			return


func finish(win):
	won = win
	best = max(best, score)
	state = State.OVER


func text(s, x, y, size, color):
	var w = font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var pos = Vector2(x - w / 2.0, y)
	draw_string(font, pos + Vector2(3, 3), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color("3b2a1a"))
	draw_string(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func draw_background():
	draw_rect(Rect2(0, 0, W, GROUND_Y), Color("6ec6f2"))
	draw_rect(Rect2(0, 380, W, 250), Color("9fdcf7"))
	for i in range(3):
		var cx = fposmod(i * 220 - scroll * 0.15, W + 200) - 60
		var cy = 100 + i * 70
		draw_circle(Vector2(cx, cy), 28, Color.WHITE)
		draw_circle(Vector2(cx + 30, cy + 6), 22, Color.WHITE)
		draw_circle(Vector2(cx - 28, cy + 8), 20, Color.WHITE)
	# холмы
	for i in range(6):
		var hx = fposmod(i * 140 - scroll * 0.3, W + 280) - 140
		draw_circle(Vector2(hx, GROUND_Y + 30), 110, Color("7bc96f"))


func draw_ground():
	draw_rect(Rect2(0, GROUND_Y, W, H - GROUND_Y), Color("d8c27a"))
	draw_rect(Rect2(0, GROUND_Y, W, 22), Color("5dbb3a"))
	draw_rect(Rect2(0, GROUND_Y + 22, W, 4), Color("3b2a1a"))
	var off = fmod(scroll, 40.0)
	for x in range(-40, W + 40, 40):
		draw_rect(Rect2(x - off, GROUND_Y, 20, 22), Color("4aa52c"))


func draw_pipe(p):
	var top_h = p.gap - GAP / 2.0
	var bottom_y = p.gap + GAP / 2.0
	draw_pipe_part(p.x, 0, top_h, true)
	draw_pipe_part(p.x, bottom_y, GROUND_Y - bottom_y, false)


func draw_pipe_part(x, y, h, is_top):
	var dark = Color("2f7d1e")
	var body = Color("5dbb3a")
	draw_rect(Rect2(x, y, PIPE_W, h), body)
	draw_rect(Rect2(x + 8, y, 10, h), Color("8be26a"))
	draw_rect(Rect2(x, y, PIPE_W, h), dark, false, 3)
	var cap_y = y + h - 28 if is_top else y
	draw_rect(Rect2(x - 5, cap_y, PIPE_W + 10, 28), body)
	draw_rect(Rect2(x + 3, cap_y, 10, 28), Color("8be26a"))
	draw_rect(Rect2(x - 5, cap_y, PIPE_W + 10, 28), dark, false, 3)


func draw_bird():
	var tilt = clamp(bird_vel / 700.0, -0.5, 1.2)
	draw_set_transform(Vector2(BIRD_X, bird_y), tilt)
	draw_circle(Vector2.ZERO, BIRD_R + 2, Color("3b2a1a"))
	draw_circle(Vector2.ZERO, BIRD_R, Color("ffd93b"))
	draw_circle(Vector2(-4, 6), 8, Color("ffb627"))
	var flap = sin(time * 20.0) * 5 if state != State.OVER else 0.0
	draw_circle(Vector2(-7, 2 + flap), 7, Color("fff3a0"))
	draw_circle(Vector2(7, -6), 6, Color.WHITE)
	draw_circle(Vector2(9, -6), 3, Color.BLACK)
	draw_colored_polygon(PackedVector2Array([Vector2(12, 0), Vector2(26, 4), Vector2(12, 9)]), Color("ff7a1a"))
	draw_set_transform(Vector2.ZERO, 0)


func draw_menu():
	var bob = sin(time * 3.0) * 6
	text("FLAPPY", W / 2.0, 190 + bob, 52, Color("ffd93b"))
	text("BIRD", W / 2.0, 260 + bob, 52, Color("ff7a1a"))
	for i in range(menu_items.size()):
		var selected = i == menu_index
		var color = Color("ff4d6d") if selected else Color.WHITE
		var label = "> " + menu_items[i] + " <" if selected else menu_items[i]
		text(label, W / 2.0, 420 + i * 60, 24, color)
	text("SPACE - FLAP", W / 2.0, 680, 12, Color("3b2a1a"))
	bird_y = 330 + sin(time * 3.0) * 6
	draw_bird()


func draw_over():
	draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, 0.5))
	text("YOU WIN!" if won else "GAME OVER", W / 2.0, 250, 36, Color("ffd93b") if won else Color("ff4d6d"))
	text("SCORE " + str(score), W / 2.0, 330, 24, Color.WHITE)
	text("BEST " + str(best), W / 2.0, 380, 24, Color.WHITE)
	if int(time * 2) % 2 == 0:
		text("PRESS SPACE", W / 2.0, 500, 18, Color("ff4d6d"))


func _draw():
	draw_background()
	if state == State.MENU:
		draw_ground()
		draw_menu()
		return
	for p in pipes:
		draw_pipe(p)
	draw_ground()
	draw_bird()
	if state == State.READY:
		text("GET READY", W / 2.0, 220, 30, Color.WHITE)
		text("SPACE", W / 2.0, 520, 18, Color("ff4d6d"))
	else:
		text(str(score), W / 2.0, 100, 48, Color.WHITE)
	if state == State.OVER:
		draw_over()
