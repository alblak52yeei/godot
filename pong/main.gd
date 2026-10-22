extends Node2D

enum State { MENU, GAME, OVER }

const W = 800
const H = 600
const PADDLE_W = 14
const PADDLE_H = 90
const PADDLE_SPEED = 400.0
const AI_SPEED = 300.0
const BALL_R = 9
const BALL_START_SPEED = 380.0
const WIN_SCORE = 5

var font = load("res://atariclassic-regular.ttf")

var state = State.MENU
var menu_index = 0
var menu_items = ["1 PLAYER", "2 PLAYERS", "QUIT"]
var two_players = false

var left_y = H / 2.0
var right_y = H / 2.0
var ball_pos = Vector2(W / 2.0, H / 2.0)
var ball_vel = Vector2.ZERO
var trail = []
var score_left = 0
var score_right = 0
var serve_timer = 0.0
var winner = ""
var time = 0.0


func _process(delta):
	time += delta
	if state == State.GAME:
		update_game(delta)
	queue_redraw()


func _unhandled_key_input(event):
	if not event.pressed or event.echo:
		return
	if state == State.MENU:
		if event.keycode == KEY_UP:
			menu_index = (menu_index + 2) % 3
		elif event.keycode == KEY_DOWN:
			menu_index = (menu_index + 1) % 3
		elif event.keycode == KEY_ENTER:
			if menu_index == 2:
				get_tree().quit()
			else:
				two_players = menu_index == 1
				start_game()
	elif event.keycode == KEY_ESCAPE:
		state = State.MENU
	elif state == State.OVER and event.keycode == KEY_ENTER:
		state = State.MENU


func start_game():
	score_left = 0
	score_right = 0
	left_y = H / 2.0
	right_y = H / 2.0
	state = State.GAME
	serve(1)


func serve(direction):
	ball_pos = Vector2(W / 2.0, H / 2.0)
	ball_vel = Vector2(direction, randf_range(-0.5, 0.5)).normalized() * BALL_START_SPEED
	trail.clear()
	serve_timer = 1.0


func update_game(delta):
	# Левая ракетка: W / S
	if Input.is_key_pressed(KEY_W):
		left_y -= PADDLE_SPEED * delta
	if Input.is_key_pressed(KEY_S):
		left_y += PADDLE_SPEED * delta

	if two_players:
		# Правая ракетка: стрелки
		if Input.is_key_pressed(KEY_UP):
			right_y -= PADDLE_SPEED * delta
		if Input.is_key_pressed(KEY_DOWN):
			right_y += PADDLE_SPEED * delta
	else:
		# Компьютер: едет за мячом, но не быстрее AI_SPEED, поэтому его можно обыграть
		if ball_pos.y < right_y - 10:
			right_y -= AI_SPEED * delta
		elif ball_pos.y > right_y + 10:
			right_y += AI_SPEED * delta

	left_y = clamp(left_y, PADDLE_H / 2.0, H - PADDLE_H / 2.0)
	right_y = clamp(right_y, PADDLE_H / 2.0, H - PADDLE_H / 2.0)

	# Пауза перед подачей
	if serve_timer > 0:
		serve_timer -= delta
		return

	ball_pos += ball_vel * delta
	trail.append(ball_pos)
	if trail.size() > 8:
		trail.pop_front()

	# Отскок от верха и низа
	if ball_pos.y < BALL_R:
		ball_pos.y = BALL_R
		ball_vel.y = abs(ball_vel.y)
	if ball_pos.y > H - BALL_R:
		ball_pos.y = H - BALL_R
		ball_vel.y = -abs(ball_vel.y)

	# Отскок от ракеток
	if ball_vel.x < 0 and hits(30, left_y):
		bounce(left_y, 1)
	if ball_vel.x > 0 and hits(W - 30, right_y):
		bounce(right_y, -1)

	# Гол
	if ball_pos.x < 0:
		score_right += 1
		after_goal(1)
	elif ball_pos.x > W:
		score_left += 1
		after_goal(-1)


func hits(paddle_x, paddle_y):
	return abs(ball_pos.x - paddle_x) < PADDLE_W / 2.0 + BALL_R and abs(ball_pos.y - paddle_y) < PADDLE_H / 2.0 + BALL_R


func bounce(paddle_y, direction):
	# Чем дальше от центра ракетки удар, тем сильнее угол. Каждый удар ускоряет мяч.
	var offset = (ball_pos.y - paddle_y) / (PADDLE_H / 2.0)
	var speed = ball_vel.length() * 1.05
	ball_vel = Vector2(direction, offset).normalized() * speed


func after_goal(next_direction):
	if score_left >= WIN_SCORE or score_right >= WIN_SCORE:
		state = State.OVER
		if score_left >= WIN_SCORE:
			winner = "PLAYER 1 WINS" if two_players else "YOU WIN!"
		else:
			winner = "PLAYER 2 WINS" if two_players else "YOU LOSE!"
	else:
		serve(next_direction)


# ---------- Рисование ----------

func text(s, x, y, size, color, centered = true):
	var pos = Vector2(x, y)
	if centered:
		var w = font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		pos.x = x - w / 2.0
	draw_string(font, pos + Vector2(3, 3), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0, 0, 0, 0.6))
	draw_string(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func draw_background():
	# Тёмно-фиолетовый фон, неоновая сетка и рамка
	draw_rect(Rect2(0, 0, W, H), Color("14082b"))
	for x in range(0, W + 1, 40):
		draw_line(Vector2(x, 0), Vector2(x, H), Color(0.5, 0.2, 0.9, 0.15), 1)
	for y in range(0, H + 1, 40):
		draw_line(Vector2(0, y), Vector2(W, y), Color(0.5, 0.2, 0.9, 0.15), 1)
	draw_rect(Rect2(4, 4, W - 8, H - 8), Color("00e5ff"), false, 3)


func draw_game():
	# Центральная пунктирная линия
	for y in range(10, H, 30):
		draw_rect(Rect2(W / 2.0 - 2, y, 4, 16), Color(1, 1, 1, 0.5))

	# Счёт
	text(str(score_left), W / 2.0 - 100, 80, 48, Color("00e5ff"))
	text(str(score_right), W / 2.0 + 100, 80, 48, Color("ff2e97"))

	# Ракетки со свечением
	draw_paddle(30, left_y, Color("00e5ff"))
	draw_paddle(W - 30, right_y, Color("ff2e97"))

	# След мяча
	for i in range(trail.size()):
		var k = float(i) / trail.size()
		draw_circle(trail[i], BALL_R * k, Color(1, 0.9, 0.2, 0.3 * k))
	# Мяч (мигает во время паузы перед подачей)
	if serve_timer <= 0 or int(time * 10) % 2 == 0:
		draw_circle(ball_pos, BALL_R + 5, Color(1, 0.9, 0.2, 0.25))
		draw_circle(ball_pos, BALL_R, Color("ffe933"))


func draw_paddle(x, y, color):
	draw_rect(Rect2(x - PADDLE_W / 2.0 - 4, y - PADDLE_H / 2.0 - 4, PADDLE_W + 8, PADDLE_H + 8), Color(color, 0.25))
	draw_rect(Rect2(x - PADDLE_W / 2.0, y - PADDLE_H / 2.0, PADDLE_W, PADDLE_H), color)


func draw_menu():
	# Заголовок слегка "дышит"
	var bob = sin(time * 3.0) * 6
	text("PONG", W / 2.0, 190 + bob, 90, Color("ffe933"))
	for i in range(menu_items.size()):
		var selected = i == menu_index
		var color = Color("ff2e97") if selected else Color(1, 1, 1, 0.7)
		var label = "> " + menu_items[i] + " <" if selected else menu_items[i]
		text(label, W / 2.0, 340 + i * 60, 28, color)
	text("W/S - LEFT   UP/DOWN - RIGHT", W / 2.0, 560, 14, Color(1, 1, 1, 0.5))
	# Шарик, бегающий по меню
	draw_circle(Vector2(W / 2.0 + sin(time * 2.0) * 300, 260), BALL_R, Color("ffe933"))


func draw_over():
	draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, 0.6))
	text(winner, W / 2.0, 270, 44, Color("ffe933"))
	text(str(score_left) + " : " + str(score_right), W / 2.0, 350, 36, Color.WHITE)
	if int(time * 2) % 2 == 0:
		text("PRESS ENTER", W / 2.0, 460, 20, Color("ff2e97"))


func _draw():
	draw_background()
	if state == State.MENU:
		draw_menu()
	else:
		draw_game()
		if state == State.OVER:
			draw_over()
