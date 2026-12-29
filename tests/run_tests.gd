extends SceneTree

const SimScript := preload("res://scripts/combat_sim.gd")
var failures: int = 0
var checks: int = 0

func _init() -> void:
	print("TAP version 13")
	_run("initial state", _test_initial_state)
	_run("walking moves stage position", _test_walking)
	_run("auto facing after crossing", _test_facing)
	_run("light attack hits once for 35", _test_light_hit)
	_run("blocking chips 15% and applies blockstun", _test_blocking)
	_run("special requires and spends 50 meter", _test_special_meter)
	_run("KO awards one round and enters round_end", _test_ko_round)
	_run("best of three ends the match", _test_match_end)
	_run("time-over decides by remaining health", _test_time_over)
	_run("pushboxes keep a 64px gap", _test_pushbox)
	_run("input sequence is deterministic", _test_determinism)
	print("1..%d" % checks)
	if failures == 0:
		print("ALL TESTS PASSED (%d checks)" % checks)
		quit(0)
	else:
		print("FAILED %d OF %d CHECKS" % [failures, checks])
		quit(1)


func _run(name: String, callback: Callable) -> void:
	checks += 1
	var before := failures
	callback.call()
	if failures == before:
		print("ok %d - %s" % [checks, name])
	else:
		print("not ok %d - %s" % [checks, name])


func _check(condition: bool, detail: String) -> void:
	if not condition:
		failures += 1
		print("  # FAIL: %s" % detail)


func _fresh() -> RefCounted:
	var sim := SimScript.new()
	sim.skip_intro()
	sim.set_positions(0.0, 80.0)
	sim.round_frames_left = 3600
	return sim


func _test_initial_state() -> void:
	var sim = SimScript.new()
	_check(sim.phase == "intro", "new game should start in intro")
	_check(sim.p1.health == 400.0 and sim.p2.health == 400.0, "both start at 400 health")
	sim.skip_intro()
	_check(sim.phase == "fight", "skip_intro enters fight")
	_check(sim.round_number == 1 and sim.p1.wins == 0 and sim.p2.wins == 0, "round one, no wins")
	_check(sim.round_frames_left == 3600, "60 second timer")


func _test_walking() -> void:
	var sim = _fresh()
	sim.set_positions(-200.0, 80.0)
	var start_x: float = sim.p1.x
	for _i in range(30):
		sim.step({"right": true}, {})
	_check(sim.p1.x > start_x + 100.0, "right should move p1 toward p2")
	_check(sim.p1.state == "walk", "state should be walk")


func _test_facing() -> void:
	var sim = _fresh()
	sim.set_positions(200.0, -200.0)
	sim.step({}, {})
	_check(sim.p1.facing == -1, "p1 should face left toward p2")
	_check(sim.p2.facing == 1, "p2 should face right toward p1")


func _test_light_hit() -> void:
	var sim = _fresh()
	sim.step({"light": true}, {})
	for _i in range(14):
		sim.step({}, {})
	_check(is_equal_approx(sim.p2.health, 365.0), "light damage should be 35, got %.2f" % sim.p2.health)
	_check(is_equal_approx(sim.p1.meter, 5.0), "light should grant 5 meter, got %.2f" % sim.p1.meter)
	_check(sim.p2.state == "hitstun" or sim.p2.hitstun > 0, "defender should enter hitstun")


func _test_blocking() -> void:
	var sim = _fresh()
	sim.step({"light": true}, {"block": true})
	for _i in range(14):
		sim.step({}, {"block": true})
	_check(is_equal_approx(sim.p2.health, 394.75), "chip should be 15%% of 35, got %.2f" % sim.p2.health)
	_check(sim.p2.state == "blockstun" or sim.p2.blockstun > 0, "defender should enter blockstun")
	_check(is_equal_approx(sim.p1.meter, 2.5), "blocked hit should grant half meter")


func _test_special_meter() -> void:
	var sim = _fresh()
	sim.p1.meter = 49.0
	sim.step({"special": true}, {})
	sim.step({}, {})
	_check(sim.p1.state != "attack" and sim.p1.meter == 49.0, "49 meter must not start the special")
	sim.p1.meter = 50.0
	sim.p2.health = 400.0
	sim.step({"special": true}, {})
	for _i in range(14):
		sim.step({}, {})
	_check(sim.p1.meter == 0.0, "special should spend all 50 meter, got %.2f" % sim.p1.meter)
	_check(is_equal_approx(sim.p2.health, 270.0), "special should deal 130, got %.2f" % sim.p2.health)


func _test_ko_round() -> void:
	var sim = _fresh()
	sim.p2.health = 10.0
	sim.step({"light": true}, {})
	for _i in range(14):
		sim.step({}, {})
	_check(sim.p2.health == 0.0 and sim.p2.state == "ko", "p2 should be knocked out")
	_check(sim.phase == "round_end" and sim.round_winner == 1, "round should end for p1")
	_check(sim.p1.wins == 1 and not sim.match_over, "one win, match not over")


func _test_match_end() -> void:
	var sim = _fresh()
	sim.p1.wins = 1
	sim.p2.health = 10.0
	sim.step({"light": true}, {})
	for _i in range(14):
		sim.step({}, {})
	_check(sim.match_over and sim.match_winner == 1, "second win should end the match")
	for _i in range(110):
		sim.step({}, {})
	_check(sim.phase == "match_end", "round_end should reach match_end")


func _test_time_over() -> void:
	var sim = _fresh()
	sim.p1.health = 300.0
	sim.p2.health = 200.0
	sim.round_frames_left = 1
	sim.step({}, {})
	_check(sim.phase == "round_end", "timer zero should end the round")
	_check(sim.round_winner == 1 and sim.p1.wins == 1, "higher health should win")


func _test_pushbox() -> void:
	var sim = _fresh()
	sim.set_positions(0.0, 40.0)
	sim.step({}, {})
	_check(is_equal_approx(absf(sim.p2.x - sim.p1.x), 64.0), "fighters should be 64px apart, got %.2f" % absf(sim.p2.x - sim.p1.x))


func _test_determinism() -> void:
	var a = SimScript.new()
	var b = SimScript.new()
	a.skip_intro()
	b.skip_intro()
	var p1_inputs: Array[Dictionary] = []
	var p2_inputs: Array[Dictionary] = []
	for i in range(320):
		var i1: Dictionary = {}
		var i2: Dictionary = {}
		if i % 37 == 5:
			i1 = {"light": true}
		elif i % 83 == 11:
			i1 = {"heavy": true}
		elif i % 111 == 17:
			i1 = {"special": true}
		elif i % 29 < 8:
			i1 = {"right": true}
		elif i % 53 < 5:
			i1 = {"block": true}
		if i % 41 == 7:
			i2 = {"light": true}
		elif i % 79 == 13:
			i2 = {"block": true}
		elif i % 31 < 6:
			i2 = {"left": true}
		p1_inputs.append(i1)
		p2_inputs.append(i2)
	for i in range(320):
		a.step(p1_inputs[i], p2_inputs[i])
		b.step(p1_inputs[i], p2_inputs[i])
	_check(a.snapshot() == b.snapshot(), "two runs of the same 320-frame input log must match exactly")
	_check(a.frame == 320, "all frames must be stepped")
