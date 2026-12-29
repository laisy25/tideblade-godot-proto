extends RefCounted
## Deterministic 1v1 fighting-game core.
## One call to step() advances one 60 Hz frame. No physics nodes, rendering,
## or randomness are used here, so the same input sequence always produces the
## same state. The playable scene and the headless tests both drive this class.

const FPS := 60
const ROUND_SECONDS := 60
const ROUND_FRAMES := ROUND_SECONDS * FPS
const INTRO_FRAMES := 75
const ROUND_END_FRAMES := 100
const STAGE_HALF_WIDTH := 520.0
const WALK_SPEED := 235.0
const JUMP_SPEED := -760.0
const GRAVITY := 2300.0
const PUSH_DISTANCE := 64.0
const MAX_HEALTH := 400.0
const MAX_METER := 100.0
const START_X := 210.0
const CHIP_RATIO := 0.15

const ATTACKS := {
	"light": {
		"startup": 4, "active": 3, "recovery": 8,
		"damage": 35.0, "hitstun": 14, "blockstun": 9,
		"range": 84.0, "min_y": -55.0, "max_y": 20.0,
		"meter_gain": 5.0, "meter_cost": 0.0,
		"knockback": 55.0, "hitstop": 4,
	},
	"heavy": {
		"startup": 10, "active": 4, "recovery": 16,
		"damage": 85.0, "hitstun": 22, "blockstun": 13,
		"range": 108.0, "min_y": -130.0, "max_y": 20.0,
		"meter_gain": 9.0, "meter_cost": 0.0,
		"knockback": 110.0, "hitstop": 6,
	},
	"special": {
		"startup": 8, "active": 5, "recovery": 18,
		"damage": 130.0, "hitstun": 28, "blockstun": 16,
		"range": 126.0, "min_y": -145.0, "max_y": 25.0,
		"meter_gain": 0.0, "meter_cost": 50.0,
		"knockback": 175.0, "hitstop": 7,
	},
}

class Fighter:
	var id: int = 0
	var x: float = 0.0
	var y: float = 0.0
	var vx: float = 0.0
	var vy: float = 0.0
	var facing: int = 1
	var health: float = MAX_HEALTH
	var meter: float = 0.0
	var wins: int = 0
	var state: String = "idle"
	var attack_id: String = ""
	var attack_frame: int = 0
	var has_hit: bool = false
	var hitstun: int = 0
	var blockstun: int = 0
	var on_ground: bool = true

	func _init(fighter_id: int, start_x: float, start_facing: int) -> void:
		id = fighter_id
		x = start_x
		facing = start_facing

var p1: Fighter
var p2: Fighter
var frame: int = 0
var phase: String = "intro"
var phase_frames: int = INTRO_FRAMES
var round_number: int = 1
var round_frames_left: int = ROUND_FRAMES
var round_winner: int = 0
var match_winner: int = 0
var match_over: bool = false
var hitstop: int = 0

func _init() -> void:
	reset()


func reset() -> void:
	p1 = Fighter.new(1, -START_X, 1)
	p2 = Fighter.new(2, START_X, -1)
	frame = 0
	phase = "intro"
	phase_frames = INTRO_FRAMES
	round_number = 1
	round_frames_left = ROUND_FRAMES
	round_winner = 0
	match_winner = 0
	match_over = false
	hitstop = 0


func skip_intro() -> void:
	phase = "fight"
	phase_frames = 0


func set_positions(x1: float, x2: float) -> void:
	p1.x = x1
	p2.x = x2
	p1.vx = 0.0
	p2.vx = 0.0
	_face_opponents()


func step(input1: Dictionary, input2: Dictionary) -> void:
	frame += 1

	if phase == "intro":
		phase_frames -= 1
		if phase_frames <= 0:
			phase = "fight"
		return
	if phase == "round_end":
		phase_frames -= 1
		if phase_frames <= 0:
			if match_over:
				phase = "match_end"
			else:
				_start_next_round()
		return
	if phase == "match_end":
		return
	if hitstop > 0:
		hitstop -= 1
		return

	_tick_fighter(p1, input1)
	_tick_fighter(p2, input2)
	_separate_pushboxes()
	_resolve_hits()
	_face_opponents()

	if phase == "fight":
		round_frames_left -= 1
		if round_frames_left <= 0:
			_time_over()


func _tick_fighter(f: Fighter, input: Dictionary) -> void:
	if f.state == "ko":
		return

	if f.state == "hitstun":
		f.hitstun -= 1
		_apply_knockback_motion(f)
		if f.hitstun <= 0:
			f.state = "idle"
			f.vx = 0.0
		return

	if f.state == "blockstun":
		f.blockstun -= 1
		if f.blockstun <= 0:
			f.state = "block" if bool(input.get("block", false)) else "idle"
		return

	if f.state == "attack":
		f.attack_frame += 1
		var attack: Dictionary = ATTACKS[f.attack_id]
		var total: int = int(attack["startup"]) + int(attack["active"]) + int(attack["recovery"])
		if f.attack_frame >= total:
			f.state = "idle"
			f.attack_id = ""
			f.attack_frame = 0
		return

	if not f.on_ground:
		f.vy += GRAVITY / FPS
		f.y += f.vy / FPS
		f.x += f.vx / FPS
		if f.y >= 0.0:
			f.y = 0.0
			f.vy = 0.0
			f.on_ground = true
			f.state = "idle"
		else:
			f.state = "air"
		_clamp_x(f)
		return

	f.facing = 1 if p2.x >= p1.x else -1
	if f.id == 2:
		f.facing = -1 if p1.x <= p2.x else 1

	if bool(input.get("block", false)):
		f.state = "block"
		f.vx = 0.0
		return
	elif f.state == "block":
		f.state = "idle"

	if bool(input.get("special", false)):
		if _begin_attack(f, "special"):
			return
	if bool(input.get("heavy", false)):
		if _begin_attack(f, "heavy"):
			return
	if bool(input.get("light", false)):
		if _begin_attack(f, "light"):
			return

	if bool(input.get("jump", false)):
		f.vy = JUMP_SPEED
		f.on_ground = false
		f.y = -0.5
		f.state = "air"
		var jump_dir := _input_dir(input)
		if jump_dir == 0:
			jump_dir = f.facing
		f.vx = jump_dir * WALK_SPEED
		return

	var direction := _input_dir(input)
	if direction != 0:
		f.x += direction * WALK_SPEED / FPS
		f.state = "walk"
		_clamp_x(f)
	else:
		f.state = "idle"


func _begin_attack(f: Fighter, attack_id: String) -> bool:
	var attack: Dictionary = ATTACKS[attack_id]
	if f.meter < float(attack["meter_cost"]):
		return false
	f.meter -= float(attack["meter_cost"])
	f.state = "attack"
	f.attack_id = attack_id
	f.attack_frame = 0
	f.has_hit = false
	f.vx = 0.0
	return true


func _resolve_hits() -> void:
	if phase != "fight":
		return
	_try_hit(p1, p2)
	_try_hit(p2, p1)


func _try_hit(attacker: Fighter, defender: Fighter) -> void:
	if attacker.state != "attack" or attacker.has_hit:
		return
	var attack: Dictionary = ATTACKS[attacker.attack_id]
	var startup := int(attack["startup"])
	var active_end := startup + int(attack["active"])
	if attacker.attack_frame < startup or attacker.attack_frame >= active_end:
		return
	var dx := (defender.x - attacker.x) * float(attacker.facing)
	if dx < -12.0 or dx > float(attack["range"]):
		return
	var relative_y := defender.y - attacker.y
	if relative_y < float(attack["min_y"]) or relative_y > float(attack["max_y"]):
		return

	attacker.has_hit = true
	if defender.state == "ko":
		return

	var blocked := defender.state == "block" or defender.state == "blockstun"
	if blocked:
		blocked = defender.facing == -attacker.facing
	if blocked:
		var chip: float = float(attack["damage"]) * CHIP_RATIO
		defender.health = maxf(0.0, defender.health - chip)
		defender.blockstun = int(attack["blockstun"])
		defender.state = "blockstun"
		attacker.meter = minf(MAX_METER, attacker.meter + float(attack["meter_gain"]) * 0.5)
		hitstop = int(attack["hitstop"])
	else:
		defender.health = maxf(0.0, defender.health - float(attack["damage"]))
		defender.hitstun = int(attack["hitstun"])
		defender.state = "hitstun"
		defender.attack_id = ""
		defender.attack_frame = 0
		defender.vx = float(attacker.facing) * float(attack["knockback"])
		attacker.meter = minf(MAX_METER, attacker.meter + float(attack["meter_gain"]))
		hitstop = int(attack["hitstop"])
		if defender.y < 0.0:
			defender.vy = -160.0
		if defender.health <= 0.0:
			_knockout(defender, attacker)


func _knockout(loser: Fighter, winner: Fighter) -> void:
	loser.state = "ko"
	loser.health = 0.0
	loser.vx = 0.0
	loser.vy = 0.0
	winner.wins += 1
	round_winner = winner.id
	phase = "round_end"
	phase_frames = ROUND_END_FRAMES
	hitstop = 0
	if winner.wins >= 2:
		match_over = true
		match_winner = winner.id


func _time_over() -> void:
	phase = "round_end"
	phase_frames = ROUND_END_FRAMES
	if p1.health > p2.health:
		round_winner = p1.id
		p1.wins += 1
	elif p2.health > p1.health:
		round_winner = p2.id
		p2.wins += 1
	else:
		round_winner = 0
	if p1.wins >= 2:
		match_over = true
		match_winner = p1.id
	elif p2.wins >= 2:
		match_over = true
		match_winner = p2.id


func _start_next_round() -> void:
	round_number += 1
	round_winner = 0
	round_frames_left = ROUND_FRAMES
	phase = "intro"
	phase_frames = INTRO_FRAMES
	hitstop = 0
	var keep_meter1 := p1.meter
	var keep_meter2 := p2.meter
	p1 = Fighter.new(1, -START_X, 1)
	p2 = Fighter.new(2, START_X, -1)
	p1.meter = keep_meter1
	p2.meter = keep_meter2


func _apply_knockback_motion(f: Fighter) -> void:
	f.x += f.vx / FPS
	f.vx *= 0.88
	if not f.on_ground:
		f.vy += GRAVITY / FPS
		f.y += f.vy / FPS
		if f.y >= 0.0:
			f.y = 0.0
			f.vy = 0.0
			f.on_ground = true
	_clamp_x(f)


func _separate_pushboxes() -> void:
	if p1.state == "ko" or p2.state == "ko":
		return
	var dx := p2.x - p1.x
	if absf(dx) >= PUSH_DISTANCE:
		return
	var overlap := PUSH_DISTANCE - absf(dx)
	var direction := 1.0 if dx >= 0.0 else -1.0
	p1.x -= direction * overlap * 0.5
	p2.x += direction * overlap * 0.5
	_clamp_x(p1)
	_clamp_x(p2)


func _face_opponents() -> void:
	if p1.state == "ko" or p2.state == "ko":
		return
	if p1.state != "attack" and p1.state != "hitstun" and p1.state != "blockstun":
		p1.facing = 1 if p2.x >= p1.x else -1
	if p2.state != "attack" and p2.state != "hitstun" and p2.state != "blockstun":
		p2.facing = -1 if p1.x <= p2.x else 1


func _clamp_x(f: Fighter) -> void:
	f.x = clampf(f.x, -STAGE_HALF_WIDTH, STAGE_HALF_WIDTH)


func _input_dir(input: Dictionary) -> int:
	if bool(input.get("left", false)) and not bool(input.get("right", false)):
		return -1
	if bool(input.get("right", false)) and not bool(input.get("left", false)):
		return 1
	return 0


func is_attack_active(f: Fighter) -> bool:
	if f.state != "attack":
		return false
	var attack: Dictionary = ATTACKS[f.attack_id]
	return f.attack_frame >= int(attack["startup"]) and f.attack_frame < int(attack["startup"]) + int(attack["active"])


func snapshot() -> Dictionary:
	return {
		"frame": frame,
		"phase": phase,
		"round": round_number,
		"timer": round_frames_left,
		"p1": _fighter_snapshot(p1),
		"p2": _fighter_snapshot(p2),
		"match_over": match_over,
		"winner": match_winner,
	}


func _fighter_snapshot(f: Fighter) -> Dictionary:
	return {
		"x": snappedf(f.x, 0.0001),
		"y": snappedf(f.y, 0.0001),
		"health": snappedf(f.health, 0.0001),
		"meter": snappedf(f.meter, 0.0001),
		"wins": f.wins,
		"state": f.state,
		"attack_id": f.attack_id,
		"attack_frame": f.attack_frame,
		"hitstun": f.hitstun,
		"blockstun": f.blockstun,
		"facing": f.facing,
	}
