extends Node2D

enum State { MENU, PLAY, WIN, LOSE }
enum Phase { AIM, FLY, WAIT }

const W = 960
const H = 540
const WORLD_W = 1500
const GROUND = 470.0
const SLING = Vector2(200, 392)
const MAX_PULL = 100.0
const POWER = 11.0
const LEVELS = 3


class Piece extends RigidBody2D:
	var kind = "wood"
	var size = Vector2(40, 20)
	var hp = 40.0
	var max_hp = 40.0
	var thresh = 80.0
	var last_vel = Vector2.ZERO
	var main
	var alive = true
	var blink = 0.0

	func setup(m, k, s):
		main = m
		kind = k
		size = s
		var mat = PhysicsMaterial.new()
		mat.friction = 0.8
		mat.bounce = 0.05
		physics_material_override = mat
		linear_damp = 0.15
		angular_damp = 0.8
		contact_monitor = true
		max_contacts_reported = 6
		can_sleep = false
		var shape = CollisionShape2D.new()
		if k == "pig":
			var c = CircleShape2D.new()
			c.radius = 18
			shape.shape = c
			hp = 20.0
			thresh = 110.0
			mass = 0.8
		else:
			var r = RectangleShape2D.new()
			r.size = s
			shape.shape = r
			var area = s.x * s.y / 800.0
			if k == "wood":
				hp = 40.0
				mass = area
			elif k == "stone":
				hp = 100.0
				mass = area * 2.5
			else:
				hp = 14.0
				mass = area * 0.6
		max_hp = hp
		add_child(shape)
		add_to_group("pieces")
		body_entered.connect(_hit)

	func _physics_process(delta):
		sleeping = false
		last_vel = linear_velocity
		blink = max(blink - delta, 0.0)

	func _hit(other):
		var ov = other.get("last_vel")
		if ov == null:
			ov = Vector2.ZERO
		var dmg = ((last_vel - ov).length() - thresh) * 0.1
		if other is Bird:
			dmg *= 2.0
		if dmg > 2:
			take(dmg)

	func take(n):
		if main.settle > 0:
			return
		hp -= n
		blink = 0.1
		queue_redraw()
		if hp <= 0 and alive:
			alive = false
			main.piece_died(self)

	func _process(_delta):
		if blink > 0:
			queue_redraw()

	static func paint_pig(c, hurt, flash):
		c.draw_circle(Vector2(-11, -15), 6, Color("5cbf3a"))
		c.draw_circle(Vector2(11, -15), 6, Color("5cbf3a"))
		c.draw_circle(Vector2.ZERO, 18, Color("7ed957"))
		c.draw_arc(Vector2.ZERO, 18, 0, TAU, 28, Color("3f8a2a"), 2)
		c.draw_circle(Vector2(0, 4), 8, Color("a3e870"))
		c.draw_arc(Vector2(0, 4), 8, 0, TAU, 16, Color("3f8a2a"), 2)
		c.draw_circle(Vector2(-3, 4), 1.8, Color("3f8a2a"))
		c.draw_circle(Vector2(3, 4), 1.8, Color("3f8a2a"))
		for sx in [-7, 7]:
			c.draw_circle(Vector2(sx, -5), 4.5, Color.WHITE)
			c.draw_circle(Vector2(sx, -4 if hurt else -5), 2, Color.BLACK)
		if hurt:
			c.draw_line(Vector2(-10, -11), Vector2(-4, -9), Color("3f8a2a"), 2)
			c.draw_line(Vector2(10, -11), Vector2(4, -9), Color("3f8a2a"), 2)
		if flash:
			c.draw_circle(Vector2.ZERO, 18, Color(1, 1, 1, 0.6))

	func _draw():
		var f = 1.0 - hp / max_hp
		if kind == "pig":
			paint_pig(self, f > 0.4, blink > 0)
			return
		var r = Rect2(-size / 2.0, size)
		var horizontal = size.x >= size.y
		if kind == "wood":
			draw_rect(r, Color("c8934f"))
			var off = size.y * 0.22 if horizontal else size.x * 0.22
			for s in [-1, 1]:
				if horizontal:
					draw_line(Vector2(-size.x / 2 + 3, s * off), Vector2(size.x / 2 - 3, s * off), Color("a06f33"), 1.5)
				else:
					draw_line(Vector2(s * off, -size.y / 2 + 3), Vector2(s * off, size.y / 2 - 3), Color("a06f33"), 1.5)
			draw_rect(r, Color("6b4318"), false, 2)
		elif kind == "stone":
			draw_rect(r, Color("9a9aa6"))
			draw_rect(Rect2(r.position + Vector2(3, 3), Vector2(size.x * 0.4, 3)), Color("c4c4d0"))
			draw_circle(Vector2(size.x * 0.2, size.y * 0.15), 1.5, Color("6a6a76"))
			draw_circle(Vector2(-size.x * 0.25, -size.y * 0.1), 1.5, Color("6a6a76"))
			draw_rect(r, Color("4a4a55"), false, 2)
		else:
			draw_rect(r, Color(0.6, 0.9, 1.0, 0.55))
			draw_line(r.position + Vector2(4, size.y - 4), r.position + Vector2(min(size.x, size.y) * 0.6, 4), Color(1, 1, 1, 0.8), 2)
			draw_rect(r, Color(0.9, 1, 1, 0.9), false, 2)
		if f > 0.3:
			draw_polyline(PackedVector2Array([Vector2(-size.x * 0.2, -size.y / 2), Vector2(0, 0), Vector2(size.x * 0.15, size.y / 2)]), Color(0, 0, 0, 0.5), 2)
		if f > 0.6:
			draw_polyline(PackedVector2Array([Vector2(size.x * 0.3, -size.y / 2), Vector2(size.x * 0.05, -size.y * 0.1), Vector2(-size.x * 0.3, size.y * 0.3)]), Color(0, 0, 0, 0.5), 2)
		if blink > 0:
			draw_rect(r, Color(1, 1, 1, 0.5))


class Bird extends RigidBody2D:
	var kind = 0
	var last_vel = Vector2.ZERO
	var used = false
	var fly_t = 0.0
	var still_t = 0.0
	var launch_v = null

	func setup(k):
		kind = k
		var shape = CollisionShape2D.new()
		var c = CircleShape2D.new()
		c.radius = 16
		shape.shape = c
		add_child(shape)
		var mat = PhysicsMaterial.new()
		mat.friction = 0.6
		mat.bounce = 0.25
		physics_material_override = mat
		mass = 3.0
		gravity_scale = 0.0
		linear_damp_mode = RigidBody2D.DAMP_MODE_REPLACE
		linear_damp = 0.0
		angular_damp = 1.0
		continuous_cd = RigidBody2D.CCD_MODE_CAST_RAY
		freeze = true
		freeze_mode = RigidBody2D.FREEZE_MODE_KINEMATIC

	func _physics_process(delta):
		if launch_v != null:
			linear_velocity = launch_v
			launch_v = null
		last_vel = linear_velocity
		if not freeze:
			linear_velocity.y += 980.0 * delta

	func _process(_delta):
		if kind == 2:
			queue_redraw()

	static func paint(c, k, r):
		if k == 0:
			for i in range(3):
				c.draw_circle(Vector2(-4 + i * 4, -r - 1 + abs(i - 1) * 2), 3.5, Color("e03a2e"))
			c.draw_circle(Vector2.ZERO, r, Color("e03a2e"))
			c.draw_circle(Vector2(0, r * 0.45), r * 0.6, Color("f3d9b5"))
			c.draw_arc(Vector2.ZERO, r, 0, TAU, 24, Color("8a1a14"), 2)
		elif k == 1:
			c.draw_colored_polygon(PackedVector2Array([Vector2(-r, -r), Vector2(-r, r), Vector2(r * 1.25, 0)]), Color("f5d130"))
			c.draw_polyline(PackedVector2Array([Vector2(-r, -r), Vector2(-r, r), Vector2(r * 1.25, 0), Vector2(-r, -r)]), Color("a68a10"), 2)
			c.draw_colored_polygon(PackedVector2Array([Vector2(-r - 2, -4), Vector2(-r - 8, -8), Vector2(-r - 4, 0)]), Color("e03a2e"))
		else:
			c.draw_circle(Vector2.ZERO, r, Color("2a2a33"))
			c.draw_arc(Vector2.ZERO, r, 0, TAU, 24, Color.BLACK, 2)
			c.draw_line(Vector2(0, -r), Vector2(4, -r - 7), Color("8a6a3a"), 2)
			var flick = 3 + sin(Time.get_ticks_msec() / 60.0)
			c.draw_circle(Vector2(4, -r - 8), flick, Color("ff9a1a"))
		var ex = 4.0 if k != 1 else 6.0
		c.draw_circle(Vector2(ex - 7, -3), 4.5, Color.WHITE)
		c.draw_circle(Vector2(ex + 3, -3), 4.5, Color.WHITE)
		c.draw_circle(Vector2(ex - 6, -3), 2, Color.BLACK)
		c.draw_circle(Vector2(ex + 4, -3), 2, Color.BLACK)
		c.draw_line(Vector2(ex - 12, -11), Vector2(ex + 7, -6), Color.BLACK, 2.5)
		var bx = ex + 8
		c.draw_colored_polygon(PackedVector2Array([Vector2(bx, 0), Vector2(bx + 9, 3), Vector2(bx, 7)]), Color("ff9a1a"))

	func _draw():
		paint(self, kind, 16)


var font = load("res://atariclassic-regular.ttf")

var world
var fg
var ui
var bg
var cam
var state = State.MENU
var phase = Phase.AIM
var menu_index = 0
var sel_level = 1
var level = 1
var queue = []
var bird = null
var dragging = false
var pig_count = 0
var winning = false
var settle = 0.0
var cam_x = 0.0
var cam_target = 0.0
var score = 0
var start_score = 0
var wait_t = 0.0
var end_t = 0.0
var shake = 0.0
var parts = []
var pops = []
var rings = []
var time = 0.0


func _ready():
	var space = get_world_2d().space
	PhysicsServer2D.area_set_param(space, PhysicsServer2D.AREA_PARAM_GRAVITY, 980.0)
	PhysicsServer2D.area_set_param(space, PhysicsServer2D.AREA_PARAM_GRAVITY_VECTOR, Vector2(0, 1))
	world = Node2D.new()
	add_child(world)
	world.draw.connect(draw_world)
	fg = Node2D.new()
	fg.z_index = 1
	world.add_child(fg)
	fg.draw.connect(draw_fg)
	var back = CanvasLayer.new()
	back.layer = -1
	add_child(back)
	bg = Node2D.new()
	back.add_child(bg)
	bg.draw.connect(draw_bg)
	var front = CanvasLayer.new()
	front.layer = 10
	add_child(front)
	ui = Node2D.new()
	front.add_child(ui)
	ui.draw.connect(draw_ui)
	cam = Camera2D.new()
	cam.anchor_mode = Camera2D.ANCHOR_MODE_FIXED_TOP_LEFT
	add_child(cam)
	cam.make_current()


func _process(delta):
	delta = min(delta, 0.033)
	time += delta
	if state == State.MENU:
		cam_x = 270.0 + 270.0 * sin(time * 0.2)
	else:
		cam_x += (cam_target - cam_x) * min(1.0, 3.0 * delta)
		if state == State.PLAY:
			update_play(delta)
	shake = max(shake - 30 * delta, 0.0)
	cam.position = Vector2(cam_x, randf_range(-shake, shake))
	update_effects(delta)
	bg.queue_redraw()
	world.queue_redraw()
	fg.queue_redraw()
	ui.queue_redraw()


func _unhandled_input(event):
	if event is InputEventKey and event.pressed and not event.echo:
		key_pressed(event.keycode)
	elif state == State.PLAY and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if phase == Phase.AIM and bird:
				if (event.position + Vector2(cam_x, 0)).distance_to(bird.position) < 45:
					dragging = true
			elif phase == Phase.FLY:
				ability()
		elif dragging:
			release()
	elif state == State.PLAY and event is InputEventMouseMotion and dragging:
		drag_to(event.position + Vector2(cam_x, 0))


func key_pressed(k):
	if state == State.MENU:
		if k == KEY_UP or k == KEY_DOWN:
			menu_index = (menu_index + (2 if k == KEY_UP else 1)) % 3
		elif menu_index == 1 and (k == KEY_LEFT or k == KEY_RIGHT):
			sel_level = (sel_level - 1 + (1 if k == KEY_RIGHT else -1) + LEVELS) % LEVELS + 1
		elif k == KEY_ENTER or k == KEY_SPACE:
			if menu_index == 2:
				get_tree().quit()
			else:
				score = 0
				start_level(sel_level)
	elif k == KEY_ESCAPE:
		clear_level()
		state = State.MENU
	elif state == State.PLAY and k == KEY_SPACE and phase == Phase.FLY:
		ability()
	elif state == State.WIN and k == KEY_ENTER:
		if level < LEVELS:
			start_level(level + 1)
		else:
			clear_level()
			state = State.MENU
	elif state == State.LOSE and k == KEY_ENTER:
		score = start_score
		start_level(level)


# ---------- Уровни ----------

func clear_level():
	for ch in world.get_children():
		if ch != fg:
			ch.queue_free()
	bird = null
	dragging = false
	pig_count = 0
	winning = false
	queue = []
	cam_target = 0.0


func block(mat, cx, bottom, w, h):
	var b = Piece.new()
	b.setup(self, mat, Vector2(w, h))
	b.position = Vector2(cx, bottom - h / 2.0 - 0.5)
	world.add_child(b)


func pig(cx, bottom):
	var b = Piece.new()
	b.setup(self, "pig", Vector2(36, 36))
	b.position = Vector2(cx, bottom - 18.5)
	world.add_child(b)
	pig_count += 1


func start_level(n):
	clear_level()
	level = n
	start_score = score
	var ground = StaticBody2D.new()
	var shape = CollisionShape2D.new()
	var r = RectangleShape2D.new()
	r.size = Vector2(WORLD_W + 800, 200)
	shape.shape = r
	ground.add_child(shape)
	ground.position = Vector2(WORLD_W / 2.0, GROUND + 100)
	var mat = PhysicsMaterial.new()
	mat.friction = 1.0
	ground.physics_material_override = mat
	world.add_child(ground)

	var g = GROUND
	if n == 1:
		block("wood", 850, g, 20, 70)
		block("wood", 950, g, 20, 70)
		block("wood", 900, g - 70, 140, 20)
		pig(900, g)
		pig(900, g - 90)
		block("wood", 1100, g, 20, 60)
		block("wood", 1160, g, 20, 60)
		block("wood", 1130, g - 60, 100, 20)
		pig(1130, g)
		queue = [0, 0, 1]
	elif n == 2:
		block("glass", 800, g, 40, 40)
		block("glass", 800, g - 40, 40, 40)
		pig(800, g - 80)
		block("stone", 940, g, 24, 70)
		block("stone", 1060, g, 24, 70)
		block("wood", 1000, g - 70, 150, 20)
		pig(1000, g)
		pig(1000, g - 90)
		block("wood", 960, g - 90, 20, 60)
		block("wood", 1040, g - 90, 20, 60)
		block("glass", 1000, g - 150, 110, 16)
		pig(1000, g - 166)
		queue = [0, 1, 2, 0]
	else:
		for i in range(3):
			block("wood", 860 + i * 40, g, 40, 40)
		for i in range(2):
			block("wood", 880 + i * 40, g - 40, 40, 40)
		block("wood", 900, g - 80, 40, 40)
		pig(900, g - 120)
		block("stone", 1050, g, 24, 80)
		block("stone", 1150, g, 24, 80)
		block("wood", 1100, g - 80, 140, 20)
		pig(1100, g)
		pig(1100, g - 100)
		block("glass", 1070, g - 100, 16, 60)
		block("glass", 1130, g - 100, 16, 60)
		block("stone", 1100, g - 160, 110, 20)
		pig(1100, g - 180)
		queue = [0, 1, 2, 2, 0]
	cam_x = 0.0
	settle = 1.0
	state = State.PLAY
	next_bird()


func next_bird():
	phase = Phase.AIM
	cam_target = 0.0
	bird = Bird.new()
	bird.setup(queue.pop_front())
	bird.position = SLING
	world.add_child(bird)


# ---------- Стрельба ----------

func drag_to(wp):
	var p = SLING + (wp - SLING).limit_length(MAX_PULL)
	p.y = min(p.y, GROUND - 20)
	bird.position = p


func release():
	dragging = false
	var pull = SLING - bird.position
	if pull.length() < 18:
		bird.position = SLING
		return
	bird.freeze = false
	bird.launch_v = pull * POWER
	phase = Phase.FLY


func ability():
	if bird == null or bird.used:
		return
	bird.used = true
	if bird.kind == 1:
		bird.linear_velocity *= 1.9
		burst(bird.position, Color("f5d130"), 8, 3)
	elif bird.kind == 2:
		explode()


func explode():
	var c = bird.position
	for pc in get_tree().get_nodes_in_group("pieces"):
		if not pc.alive:
			continue
		var d = pc.position - c
		var k = 1.0 - d.length() / 170.0
		if k > 0:
			pc.apply_central_impulse(d.normalized() * k * 700.0 * pc.mass)
			pc.take(k * 70.0)
	rings.append({"pos": c, "t": 0.0})
	shake = 10.0
	burst(c, Color("ff9a1a"), 18, 5)
	finish_bird()


func finish_bird():
	burst(bird.position, Color(1, 1, 1), 6, 3)
	bird.queue_free()
	bird = null
	phase = Phase.WAIT
	wait_t = 1.5


func piece_died(pc):
	if pc.kind == "pig":
		pig_count -= 1
		score += 5000
		pops.append({"pos": pc.position, "s": "5000", "t": 0.0})
		burst(pc.position, Color("7ed957"), 14, 4)
	else:
		score += 500
		var col = {"wood": Color("c8934f"), "stone": Color("9a9aa6"), "glass": Color("b8ecff")}[pc.kind]
		burst(pc.position, col, 10, 5)
	shake = max(shake, 3.0)
	pc.queue_free()


func burst(pos, color, n, size):
	for i in range(n):
		parts.append({"pos": pos, "v": Vector2.from_angle(randf() * TAU) * randf_range(60, 260), "t": 0.0, "color": color, "size": size})


func update_effects(delta):
	for q in parts:
		q.v.y += 700 * delta
		q.pos += q.v * delta
		q.t += delta
	parts = parts.filter(func(q): return q.t < 0.8)
	for q in pops:
		q.t += delta
	pops = pops.filter(func(q): return q.t < 1.2)
	for q in rings:
		q.t += delta
	rings = rings.filter(func(q): return q.t < 0.35)


func update_play(delta):
	settle = max(settle - delta, 0.0)
	if phase == Phase.FLY and bird:
		bird.fly_t += delta
		if bird.linear_velocity.length() < 40 and bird.fly_t > 0.5:
			bird.still_t += delta
		else:
			bird.still_t = 0.0
		cam_target = clamp(bird.position.x - 300, 0, WORLD_W - W)
		var p = bird.position
		if bird.still_t > 1.0 or bird.fly_t > 7 or p.x > WORLD_W + 200 or p.x < -200 or p.y > H + 200:
			finish_bird()
	elif phase == Phase.WAIT:
		wait_t -= delta
		if wait_t <= 0:
			if not queue.is_empty():
				cam_target = 0.0
				if cam_x < 4.0:
					next_bird()
			elif pig_count > 0:
				state = State.LOSE
	if pig_count <= 0 and settle <= 0 and not winning:
		winning = true
		end_t = 1.5
	if winning:
		end_t -= delta
		if end_t <= 0:
			score += (queue.size() + (1 if bird else 0)) * 10000
			state = State.WIN


# ---------- Рисование ----------

func text(c, s, x, y, size, color, centered = true):
	var pos = Vector2(x, y)
	if centered:
		var w = font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		pos.x = x - w / 2.0
	c.draw_string(font, pos + Vector2(3, 3), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0, 0, 0, 0.6))
	c.draw_string(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func draw_bg():
	var bands = ["5aa7e8", "7dbcf0", "9fd0f5", "bfe0f8", "dff1fb", "f4f9e8"]
	for i in range(bands.size()):
		bg.draw_rect(Rect2(0, i * 80, W, 82), Color(bands[i]))
	bg.draw_circle(Vector2(790, 110), 62, Color(1, 0.95, 0.6, 0.25))
	bg.draw_circle(Vector2(790, 110), 38, Color("ffe680"))
	for i in range(6):
		var cx = fposmod(i * 230 - cam_x * 0.05 - time * 10, W + 300) - 150
		var cy = 60 + (i % 3) * 45
		bg.draw_circle(Vector2(cx, cy), 24, Color.WHITE)
		bg.draw_circle(Vector2(cx + 28, cy + 6), 19, Color.WHITE)
		bg.draw_circle(Vector2(cx - 26, cy + 8), 17, Color.WHITE)
	for i in range(-1, 4):
		var x = i * 420 - fposmod(cam_x * 0.12, 420)
		bg.draw_colored_polygon(PackedVector2Array([Vector2(x, GROUND), Vector2(x + 140, 250), Vector2(x + 260, GROUND)]), Color("8fb0d8"))
		bg.draw_colored_polygon(PackedVector2Array([Vector2(x + 180, GROUND), Vector2(x + 300, 320), Vector2(x + 420, GROUND)]), Color("9cbbe0"))
		bg.draw_colored_polygon(PackedVector2Array([Vector2(x + 140, 250), Vector2(x + 118, 285), Vector2(x + 162, 285)]), Color.WHITE)
	for i in range(-1, 5):
		var cx = i * 300 - fposmod(cam_x * 0.3, 300) + 150
		bg.draw_circle(Vector2(cx, 560), 160, Color("7fc46a"))
	for i in range(-1, 5):
		var cx = i * 360 - fposmod(cam_x * 0.55, 360) + 100
		bg.draw_circle(Vector2(cx, 590), 160, Color("63b04f"))
	for i in range(-1, 8):
		var tx = i * 220 - fposmod(cam_x * 0.8, 220) + (i % 3) * 30
		bg.draw_rect(Rect2(tx - 3, GROUND - 30, 6, 30), Color("5a3418"))
		bg.draw_circle(Vector2(tx, GROUND - 38), 15 + (i % 2) * 3, Color("2f8a35"))


func draw_world():
	var c = world
	c.draw_rect(Rect2(-400, GROUND, WORLD_W + 800, H - GROUND + 20), Color("8b5a2b"))
	for x in range(-400, WORLD_W + 400, 60):
		c.draw_rect(Rect2(x + 10, GROUND + 28 + (floori(x / 60.0) % 3) * 12, 8, 6), Color("6b4220"))
	c.draw_rect(Rect2(-400, GROUND, WORLD_W + 800, 14), Color("4caf3a"))
	c.draw_rect(Rect2(-400, GROUND + 14, WORLD_W + 800, 4), Color("2f7d22"))
	var sx = SLING.x
	c.draw_line(Vector2(sx, GROUND), Vector2(sx, 430), Color("6b3f1c"), 12)
	c.draw_line(Vector2(sx, 432), Vector2(sx + 16, 388), Color("5a3416"), 9)
	var pouch = SLING
	if bird and phase == Phase.AIM:
		pouch = bird.position
	c.draw_line(Vector2(sx + 16, 388), pouch, Color("3b2312"), 6)
	c.draw_circle(Vector2(sx + 16, 388), 5, Color("5a3416"))
	if state == State.PLAY:
		for i in range(queue.size()):
			c.draw_set_transform(Vector2(70 + i * 40, GROUND - 16))
			Bird.paint(c, queue[i], 16)
		c.draw_set_transform(Vector2.ZERO)
		if dragging and bird:
			var v0 = (SLING - bird.position) * POWER
			for i in range(1, 26):
				var t = i * 0.07
				var p = bird.position + v0 * t + Vector2(0, 490 * t * t)
				if p.y > GROUND:
					break
				c.draw_circle(p, 4.0 - i * 0.08, Color(1, 1, 1, 0.85))


func draw_fg():
	var c = fg
	var sx = SLING.x
	var pouch = SLING
	if bird and phase == Phase.AIM:
		pouch = bird.position
	c.draw_line(Vector2(sx, 432), Vector2(sx - 16, 388), Color("7a4a22"), 9)
	c.draw_line(Vector2(sx - 16, 388), pouch, Color("5c3a1c"), 6)
	c.draw_circle(Vector2(sx - 16, 388), 5, Color("7a4a22"))
	for q in parts:
		var a = 1.0 - q.t / 0.8
		c.draw_rect(Rect2(q.pos.x - q.size, q.pos.y - q.size, q.size * 2, q.size * 2), Color(q.color, a))
	for q in rings:
		c.draw_arc(q.pos, 170 * q.t / 0.35, 0, TAU, 32, Color(1, 0.7, 0.2, 1.0 - q.t / 0.35), 4)
	for q in pops:
		text(c, q.s, q.pos.x, q.pos.y - q.t * 50, 16, Color(1, 1, 1, 1.0 - q.t / 1.2))


func draw_ui():
	var c = ui
	if state == State.MENU:
		c.draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, 0.25))
		var bob = sin(time * 3.0) * 6
		text(c, "ANGRY", W / 2.0, 130 + bob, 60, Color("e03a2e"))
		text(c, "BIRDS", W / 2.0, 195 + bob, 60, Color("f5d130"))
		var labels = ["PLAY", "LEVEL < " + str(sel_level) + " >", "QUIT"]
		for i in range(3):
			var selected = i == menu_index
			var color = Color("ffffff") if selected else Color(1, 1, 1, 0.65)
			var label = "> " + labels[i] + " <" if selected and i != 1 else labels[i]
			text(c, label, W / 2.0, 290 + i * 50, 24, color)
		text(c, "MOUSE - DRAG AND RELEASE   SPACE - POWER", W / 2.0, 500, 12, Color.WHITE)
		for i in range(3):
			c.draw_set_transform(Vector2(180 + i * 70, GROUND - 16 - abs(sin(time * 3.0 + i)) * 50))
			Bird.paint(c, i, 16)
		c.draw_set_transform(Vector2(780, GROUND - 18))
		Piece.paint_pig(c, false, false)
		c.draw_set_transform(Vector2.ZERO)
		return
	text(c, "LEVEL " + str(level), 20, 30, 16, Color.WHITE, false)
	text(c, "SCORE " + str(score).pad_zeros(6), W - 280, 30, 16, Color.WHITE, false)
	if state == State.PLAY and phase == Phase.AIM and score == start_score and level == 1:
		text(c, "DRAG THE BIRD BACK AND RELEASE", W / 2.0, 90, 14, Color(1, 1, 1, 0.9))
	if state == State.WIN or state == State.LOSE:
		c.draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, 0.55))
		var win = state == State.WIN
		text(c, "LEVEL CLEARED!" if win else "LEVEL FAILED", W / 2.0, 210, 40, Color("f5d130") if win else Color("e03a2e"))
		text(c, "SCORE " + str(score), W / 2.0, 280, 24, Color.WHITE)
		if int(time * 2) % 2 == 0:
			var label = "PRESS ENTER"
			if win and level >= LEVELS:
				label = "ALL LEVELS DONE - ENTER"
			text(c, label, W / 2.0, 380, 18, Color("e03a2e"))
