extends Node2D
## Playable VS-AI scene and a debug view of the deterministic combat core.
## All combat decisions happen in combat_sim.gd; this file only reads input,
## drives one 60 Hz step, and draws the resulting state.

const SimScript := preload("res://scripts/combat_sim.gd")
const FLOOR_Y := 604.0
const SCREEN_CENTER_X := 640.0
const P1_COLOR := Color("#52d7ff")
const P2_COLOR := Color("#ff7a66")
const PANEL_COLOR := Color(0.03, 0.06, 0.10, 0.90)
const MUTED := Color("#93a7c2")

var sim = SimScript.new()
var rng := RandomNumberGenerator.new()
var ai_block_hold: int = 0
var ai_attack_cooldown: int = 0
var font: Font


func _ready() -> void:
	font = ThemeDB.fallback_font
	rng.seed = 20261229
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_R:
			sim.reset()
			rng.seed = 20261229
			ai_block_hold = 0
			ai_attack_cooldown = 0
		elif event.keycode == KEY_ESCAPE:
			get_tree().quit()


func _physics_process(_delta: float) -> void:
	sim.step(_player_input(), _ai_input())
	queue_redraw()


func _player_input() -> Dictionary:
	var input: Dictionary = {}
	input["left"] = Input.is_key_pressed(KEY_A)
	input["right"] = Input.is_key_pressed(KEY_D)
	input["jump"] = Input.is_key_pressed(KEY_W)
	input["block"] = Input.is_key_pressed(KEY_S)
	input["light"] = Input.is_key_pressed(KEY_J)
	input["heavy"] = Input.is_key_pressed(KEY_K)
	input["special"] = Input.is_key_pressed(KEY_L)
	return input


func _ai_input() -> Dictionary:
	if sim.phase != "fight":
		return {}
	if ai_block_hold > 0:
		ai_block_hold -= 1
		return {"block": true}
	if ai_attack_cooldown > 0:
		ai_attack_cooldown -= 1
	var distance: float = absf(sim.p1.x - sim.p2.x)
	if sim.p1.state == "attack" and distance < 155.0 and ai_block_hold == 0:
		if rng.randf() < 0.32:
			ai_block_hold = rng.randi_range(8, 15)
			return {"block": true}
	if distance > 94.0:
		var towards := 1 if sim.p1.x > sim.p2.x else -1
		if rng.randf() < 0.012:
			return {"jump": true}
		if towards > 0:
			return {"right": true}
		return {"left": true}
	if ai_attack_cooldown <= 0:
		var roll := rng.randf()
		if sim.p2.meter >= 50.0 and roll < 0.20:
			ai_attack_cooldown = 42
			return {"special": true}
		if roll < 0.58:
			ai_attack_cooldown = 22
			return {"light": true}
		if roll < 0.82:
			ai_attack_cooldown = 38
			return {"heavy": true}
		ai_block_hold = rng.randi_range(10, 18)
		return {"block": true}
	return {}


func _draw() -> void:
	_draw_arena()
	_draw_fighter(sim.p1, P1_COLOR)
	_draw_fighter(sim.p2, P2_COLOR)
	_draw_hud()


func _draw_arena() -> void:
	var top := Color("#07101f")
	var horizon := Color("#19364f")
	for i in range(18):
		var t := float(i) / 17.0
		draw_rect(Rect2(0, i * 34, 1280, 35), top.lerp(horizon, t))
	draw_circle(Vector2(1024, 222), 64, Color(0.55, 0.72, 0.80, 0.10))
	draw_circle(Vector2(1024, 222), 46, Color("#c9d8d8"))
	draw_circle(Vector2(1038, 210), 39, Color("#19243a"))
	for i in range(15):
		var h := 70.0 + float((i * 53) % 130)
		var x := float(i * 93) - 24.0
		var shade := 0.06 + float((i * 17) % 9) * 0.012
		draw_rect(Rect2(x, 470.0 - h, 76, h + 134), Color(0.03, 0.06, 0.11, 1.0).lightened(shade))
		if i % 3 == 0:
			for row in range(3):
				for col in range(3):
					draw_rect(Rect2(x + 12 + col * 18, 470 - h + 18 + row * 24, 8, 11), Color(0.95, 0.70, 0.32, 0.38))
	# Harbour water and dock.
	draw_rect(Rect2(0, 470, 1280, 134), Color("#0a1b2a"))
	for row in range(10):
		var y := 486.0 + row * 10.0
		var shift := sin(float(sim.frame + row * 9) * 0.035) * 16.0
		draw_line(Vector2(-30 + shift, y), Vector2(1310 + shift, y), Color(0.20, 0.42, 0.55, 0.13), 2.0)
	draw_rect(Rect2(0, FLOOR_Y, 1280, 116), Color("#16212b"))
	draw_rect(Rect2(0, FLOOR_Y, 1280, 4), Color(0.20, 0.74, 0.86, 0.55))
	for x in range(0, 1281, 80):
		draw_line(Vector2(x, FLOOR_Y + 4), Vector2(x - 36, 720), Color(0.33, 0.48, 0.55, 0.17), 2.0)
	# Hanging dockside lamp.
	draw_line(Vector2(640, 0), Vector2(640, 115), Color(0.12, 0.16, 0.22), 3.0)
	draw_circle(Vector2(640, 126), 30, Color(1.0, 0.70, 0.34, 0.08))
	draw_circle(Vector2(640, 126), 10, Color("#ffc77a"))
	# Deterministic rain.
	for i in range(44):
		var rx := fmod(float(i * 173 + sim.frame * 7), 1340.0) - 30.0
		var ry := fmod(float(i * 97 + sim.frame * 19), 560.0)
		draw_line(Vector2(rx, ry), Vector2(rx - 5, ry + 17), Color(0.62, 0.82, 0.95, 0.12), 1.0)
	_draw_sign()


func _draw_sign() -> void:
	var rect := Rect2(64, 158, 300, 70)
	draw_rect(rect, Color(0.02, 0.08, 0.12, 0.72))
	draw_rect(rect, Color(0.28, 0.86, 0.96, 0.35), false, 2.0)
	draw_string(font, Vector2(84, 204), "TIDEBLADE", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color("#8fe7f2"))
	draw_string(font, Vector2(286, 204), "// 01", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.93, 0.46, 0.36, 0.9))


func _draw_fighter(f, color: Color) -> void:
	var foot_x: float = SCREEN_CENTER_X + f.x
	var foot_y: float = FLOOR_Y + f.y
	var facing: int = f.facing
	if f.state == "ko":
		_draw_ko_fighter(foot_x, foot_y, facing, color)
		return
	draw_circle(Vector2(foot_x, FLOOR_Y + 6), 34, Color(0, 0, 0, 0.30))
	# Aura behind the fighter.
	draw_circle(Vector2(foot_x, foot_y - 78), 66, Color(color.r, color.g, color.b, 0.045))
	var hip_y := foot_y - 58.0
	draw_line(Vector2(foot_x - 9 * facing, hip_y), Vector2(foot_x - 13 * facing, foot_y), color.darkened(0.27), 11.0, true)
	draw_line(Vector2(foot_x + 9 * facing, hip_y), Vector2(foot_x + 13 * facing, foot_y), color.darkened(0.10), 11.0, true)
	var torso := PackedVector2Array([
		Vector2(foot_x - 18 * facing, foot_y - 118),
		Vector2(foot_x + 18 * facing, foot_y - 118),
		Vector2(foot_x + 15 * facing, foot_y - 55),
		Vector2(foot_x - 15 * facing, foot_y - 55),
	])
	draw_colored_polygon(torso, color.darkened(0.10))
	draw_polyline(PackedVector2Array([torso[0], torso[1], torso[2], torso[3], torso[0]]), color.lightened(0.28), 2.0, true)
	draw_circle(Vector2(foot_x, foot_y - 139), 20, color.darkened(0.18))
	draw_circle(Vector2(foot_x - 5 * facing, foot_y - 144), 15, color.lightened(0.10))
	# Headband.
	draw_line(Vector2(foot_x - 19 * facing, foot_y - 146), Vector2(foot_x + 19 * facing, foot_y - 146), Color("#f3e5c0"), 4.0, true)
	draw_circle(Vector2(foot_x + 9 * facing, foot_y - 141), 2.4, Color("#101823"))
	# Arms and hitbox shape.
	if f.state == "attack":
		var attack = SimScript.ATTACKS[f.attack_id]
		var active: bool = sim.is_attack_active(f)
		var reach: float = float(attack["startup"]) + float(attack["active"])
		var progress: float = clampf(float(f.attack_frame) / maxf(1.0, reach), 0.0, 1.0)
		var hand_x := foot_x + facing * lerpf(28.0, 80.0, progress)
		var hand_y := foot_y - 98.0
		draw_line(Vector2(foot_x + 18 * facing, foot_y - 106), Vector2(hand_x, hand_y), color.lightened(0.18), 13.0, true)
		draw_circle(Vector2(hand_x, hand_y), 10, color.lightened(0.30))
		if active:
			var box_x := foot_x + facing * 28.0 if facing > 0 else foot_x - float(attack["range"])
			draw_rect(Rect2(box_x, foot_y - 105, float(attack["range"]), 58), Color(1, 1, 1, 0.10))
			if f.attack_id == "special":
				draw_circle(Vector2(hand_x, hand_y), 34, Color(1.0, 0.72, 0.35, 0.22))
				draw_arc(Vector2(hand_x, hand_y), 29, -1.2, 1.5, 22, Color(1.0, 0.80, 0.53, 0.62), 4.0, true)
	elif f.state == "block" or f.state == "blockstun":
		draw_line(Vector2(foot_x + 10 * facing, foot_y - 106), Vector2(foot_x + 40 * facing, foot_y - 92), color.lightened(0.18), 13.0, true)
		draw_line(Vector2(foot_x + 40 * facing, foot_y - 110), Vector2(foot_x + 40 * facing, foot_y - 72), Color(0.90, 0.93, 0.95, 0.72), 5.0, true)
	elif f.state == "hitstun":
		draw_line(Vector2(foot_x + 8 * facing, foot_y - 104), Vector2(foot_x - 34 * facing, foot_y - 120), color.lightened(0.18), 12.0, true)
	else:
		draw_line(Vector2(foot_x - 16 * facing, foot_y - 103), Vector2(foot_x - 36 * facing, foot_y - 66), color.darkened(0.02), 11.0, true)
		draw_line(Vector2(foot_x + 16 * facing, foot_y - 103), Vector2(foot_x + 36 * facing, foot_y - 66), color.darkened(0.02), 11.0, true)


func _draw_ko_fighter(x: float, y: float, facing: int, color: Color) -> void:
	draw_circle(Vector2(x, FLOOR_Y + 6), 42, Color(0, 0, 0, 0.30))
	draw_line(Vector2(x - 46 * facing, y - 14), Vector2(x + 42 * facing, y - 14), color.darkened(0.20), 26.0, true)
	draw_circle(Vector2(x + 58 * facing, y - 18), 21, color.darkened(0.15))


func _draw_hud() -> void:
	draw_rect(Rect2(22, 22, 1236, 122), PANEL_COLOR)
	draw_rect(Rect2(22, 22, 1236, 122), Color(0.30, 0.65, 0.78, 0.18), false, 2.0)
	draw_string(font, Vector2(48, 48), "P1  LAN", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, P1_COLOR)
	draw_string(font, Vector2(954, 48), "YAO  P2", HORIZONTAL_ALIGNMENT_RIGHT, 278, 20, P2_COLOR)
	_draw_health_bar(Rect2(48, 58, 430, 22), sim.p1.health, P1_COLOR, false)
	_draw_health_bar(Rect2(802, 58, 430, 22), sim.p2.health, P2_COLOR, true)
	_draw_meter_bar(Rect2(48, 92, 280, 10), sim.p1.meter, P1_COLOR)
	_draw_meter_bar(Rect2(952, 92, 280, 10), sim.p2.meter, P2_COLOR)
	draw_string(font, Vector2(48, 124), "METER %d" % int(sim.p1.meter), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, MUTED)
	draw_string(font, Vector2(952, 124), "METER %d" % int(sim.p2.meter), HORIZONTAL_ALIGNMENT_RIGHT, 280, 14, MUTED)
	# Round counter and timer.
	draw_string(font, Vector2(540, 89), "%02d" % ceili(float(sim.round_frames_left) / 60.0), HORIZONTAL_ALIGNMENT_CENTER, 200, 44, Color("#f1f5f7"))
	draw_string(font, Vector2(548, 42), "ROUND %d" % sim.round_number, HORIZONTAL_ALIGNMENT_CENTER, 184, 16, MUTED)
	for i in range(2):
		draw_rect(Rect2(596 + i * 34, 108, 26, 6), Color(0.25, 0.34, 0.42, 1.0))
		if i < sim.p1.wins:
			draw_rect(Rect2(596 + i * 34, 108, 26, 6), P1_COLOR)
		draw_rect(Rect2(684 - i * 34, 108, 26, 6), Color(0.25, 0.34, 0.42, 1.0))
		if i < sim.p2.wins:
			draw_rect(Rect2(684 - i * 34, 108, 26, 6), P2_COLOR)
	# State-based center messages.
	if sim.phase == "intro":
		_draw_center_message("ROUND %d" % sim.round_number, "GET READY", P1_COLOR)
	elif sim.phase == "fight" and sim.round_frames_left > 3540:
		_draw_center_message("FIGHT", "", Color("#f5d38a"))
	elif sim.phase == "round_end":
		var banner := "TIME"
		if sim.p1.state == "ko" or sim.p2.state == "ko":
			banner = "K.O."
		var winner_text := "DRAW"
		if sim.round_winner == 1:
			winner_text = "LAN TAKES THE ROUND"
		elif sim.round_winner == 2:
			winner_text = "YAO TAKES THE ROUND"
		_draw_center_message(banner, winner_text, Color("#ffdd93"))
	elif sim.phase == "match_end":
		var victory := "DRAW"
		if sim.match_winner == 1:
			victory = "LAN WINS"
		elif sim.match_winner == 2:
			victory = "YAO WINS"
		_draw_center_message(victory, "PRESS R TO RESET", Color("#ffdd93"))
	# Controls band.
	draw_rect(Rect2(0, 678, 1280, 42), Color(0.01, 0.02, 0.04, 0.74))
	draw_string(font, Vector2(0, 706), "A / D  MOVE     W  JUMP     S  GUARD     J  LIGHT     K  HEAVY     L  SPECIAL (50)     R  RESET", HORIZONTAL_ALIGNMENT_CENTER, 1280, 16, Color(0.76, 0.82, 0.88, 0.90))


func _draw_center_message(title: String, subtitle: String, color: Color) -> void:
	draw_rect(Rect2(420, 238, 440, 118), Color(0.01, 0.03, 0.06, 0.70))
	draw_string(font, Vector2(420, 302), title, HORIZONTAL_ALIGNMENT_CENTER, 440, 56, color)
	if subtitle != "":
		draw_string(font, Vector2(420, 338), subtitle, HORIZONTAL_ALIGNMENT_CENTER, 440, 18, MUTED)


func _draw_health_bar(rect: Rect2, health: float, color: Color, right_to_left: bool) -> void:
	var ratio: float = clampf(health / SimScript.MAX_HEALTH, 0.0, 1.0)
	draw_rect(rect, Color(0.13, 0.17, 0.22, 0.96))
	var fill_width := rect.size.x * ratio
	var fill := Rect2(rect.position.x, rect.position.y, fill_width, rect.size.y)
	if right_to_left:
		fill.position.x = rect.position.x + rect.size.x - fill_width
	draw_rect(fill, color.darkened(0.12))
	draw_rect(Rect2(fill.position.x, fill.position.y, fill.size.x, 5), color.lightened(0.28))
	draw_rect(rect, Color(0.65, 0.75, 0.82, 0.35), false, 2.0)


func _draw_meter_bar(rect: Rect2, meter: float, color: Color) -> void:
	var ratio: float = clampf(meter / SimScript.MAX_METER, 0.0, 1.0)
	draw_rect(rect, Color(0.10, 0.14, 0.18, 0.95))
	draw_rect(Rect2(rect.position, Vector2(rect.size.x * ratio, rect.size.y)), color.darkened(0.20))
	if meter >= 50.0:
		draw_rect(rect, Color(1.0, 0.82, 0.50, 0.85), false, 2.0)
