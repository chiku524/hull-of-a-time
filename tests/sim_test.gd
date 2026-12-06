extends SceneTree
## Headless smoke test: bots join, play a Mutiny round, and exercise every
## station and hazard. Run with:
##   godot --headless --path . --script res://tests/sim_test.gd

var game
var frame := 0
var failures: Array[String] = []
var paused_water := 0.0
var slide_x := 0.0


func _initialize() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)


func _bot(id: String, move := Vector2.ZERO, act := false, spc := false) -> void:
	game.input_override[id] = {"move": move, "act": act, "spc": spc}


func _check(cond: bool, msg: String) -> void:
	if not cond:
		failures.append(msg)
		push_error("FAIL: " + msg)


func _process(_delta: float) -> bool:
	frame += 1
	if frame == 1 and (game.get_script() == null or game.get("view") == null):
		print("FAILURES: game script failed to load")
		return true
	if frame == 1:
		game.platform.reset_local()
	match frame:
		1:
			for i in 4:
				_bot("bot%d" % i)
		2:
			for i in 4:
				_bot("bot%d" % i, Vector2.ZERO, true)
		4:
			_check(game.sailors.size() == 4, "4 bots should join the lobby")
			game.mode = "mutiny"
			game.start_game()
			_check(game.phase == game.Phase.REVEAL, "mutiny should start with role reveal")
	# Reveal: each bot holds ACT then releases.
	if game.phase == game.Phase.REVEAL:
		var s = game.sailors[game.reveal_idx]
		var holding: bool = (frame / 40) % 2 == 0
		_bot(s.device, Vector2.ZERO, holding)
		return false
	if frame == 400:
		_check(game.phase == game.Phase.VOYAGE, "voyage should begin after reveal")
		# Walk bot0 to the sails and grab them.
		var s0 = game.sailors[0]
		s0.pos = game.stations["sails"]["pos"]
		_bot(s0.device, Vector2.ZERO, false)
	if frame == 402:
		_bot(game.sailors[0].device, Vector2.ZERO, true)
	if frame == 404:
		_check(game.sailors[0].station == "sails", "bot0 should man the sails")
		game.wind = 0.9
		_bot(game.sailors[0].device, Vector2(0, -1), false)
	if frame == 520:
		_check(game.trim > 0.6, "trimming sails should move trim toward wind (trim=%.2f)" % game.trim)
		# Leak + patch.
		game.leaks.clear()
		game._add_leak(Vector2(400, 380))
		var s1 = game.sailors[1]
		s1.pos = game.leaks[0]["pos"]
		_bot(s1.device, Vector2.ZERO, true)
	if frame == 640:
		_check(game.leaks.is_empty(), "holding ACT on a leak should patch it")
		# Kraken + cannon.
		game._start_event("kraken")
		game.kraken_warn = 0.01
	if frame == 650:
		_check(not game.tentacles.is_empty(), "kraken should spawn tentacles")
		for tn in game.tentacles:
			tn["side"] = -1
		var s2 = game.sailors[2]
		s2.pos = game.stations["cannon_top"]["pos"]
		_bot(s2.device, Vector2.ZERO, false)
	if frame == 652:
		_bot(game.sailors[2].device, Vector2.ZERO, true)
	if frame >= 654 and frame < 900:
		# Charge then release, repeatedly.
		_bot(game.sailors[2].device, Vector2.ZERO, (frame / 30) % 2 == 0)
	if frame == 900:
		_check(game.tentacles.is_empty(), "cannon should clear port-side tentacles (left %d)" % game.tentacles.size())
		game._start_event("parrot")
		game._start_event("storm")
	if frame == 1100:
		# Mutiny vote: everyone accuses the traitor.
		var traitor = null
		for s in game.sailors:
			if s.traitor:
				traitor = s
		_check(traitor != null, "there should be a traitor")
		var k := 0
		for s in game.sailors:
			s.stun = 0.0
			s.vel = Vector2.ZERO
			if s != traitor:
				game._leave_station(s)
				var a := k * TAU / 3.0
				s.pos = traitor.pos + Vector2(cos(a), sin(a)) * 30.0
				k += 1
				_bot(s.device, Vector2.ZERO, false, true)
	if frame == 1103:
		for s in game.sailors:
			_bot(s.device, Vector2.ZERO, false, false)
	if frame == 1110:
		_check(game.phase == game.Phase.END, "majority vote on the traitor should end the round")
		_check(game.end_title == "MUTINY CRUSHED!", "crew should win: got '%s'" % game.end_title)
		_check(game.awards.size() > 0, "crew who patched and fired should get awards")
		_check(game.platform.unlocked.has("MUTINY_CRUSHED"), "crushing the mutiny should unlock its achievement")
		_check(game.platform.stats["patched"] >= 1 and game.platform.stats["tentacles"] >= 1, "lifetime stats should count patches and tentacles")
		_check(not game.toasts.is_empty(), "unlocking should show a toast")
		# Chaos run to port, fast-forwarded.
		game.phase = game.Phase.LOBBY
		game.mode = "chaos"
		game.start_game()
		game.distance = game.GOAL_DIST - 0.5
	if frame == 1300:
		_check(game.phase == game.Phase.END and game.end_title.begins_with("LAND HO"), "reaching port should win (%s)" % game.end_title)
		_check(game.platform.unlocked.has("FIRST_PORT"), "reaching port should unlock Land Ho!")
		game.start_game()
		game.water = 99.9
		game._add_leak(Vector2(300, 380))
	if frame == 1301:
		game.paused = true
		paused_water = game.water
	if frame == 1330:
		_check(game.water == paused_water, "nothing should happen while paused")
		game.paused = false
	if frame == 1400:
		_check(game.phase == game.Phase.END and game.end_title.contains("SANK"), "full water should sink the ship (%s)" % game.end_title)
		# Difficulty, prompts, button names, play-again.
		game.difficulty = "calm"
		game.start_game()
		_check(game.goal == 800.0, "calm seas should shorten the voyage")
		_check(game.button_name("kb0", "act") == "E", "kb0 ACT should read E (got %s)" % game.button_name("kb0", "act"))
		var s0 = game.sailors[0]
		s0.pos = game.stations["helm"]["pos"]
		_check(game.act_hint(s0).contains("take HELM"), "prompt should offer the helm (got '%s')" % game.act_hint(s0))
		game.difficulty = "choppy"
		# Fire: ignite next to bot1 and have them douse it.
		game.route = "home"
		game.start_game()
		game.tips_shown = true
		game.next_event = 999.0
		var s1 = game.sailors[1]
		s1.pos = Vector2(400, 380)
		game._ignite(Vector2(400, 380))
		game._take_station(game.sailors[2], "pump")
		_bot(s1.device, Vector2.ZERO, true)
	if frame == 1401:
		game._ignite(game.stations["pump"]["pos"])
	if frame == 1403:
		_check(game.sailors[2].station == "", "a burning station should throw its crew off")
	if frame == 1460:
		_check(game._nearest_fire(Vector2(400, 380), 30.0) == null, "holding ACT should douse a fire")
		_bot(game.sailors[1].device, Vector2.ZERO, false)
		# Frozen North: momentum on ice.
		game.fires.clear()
		game.route = "north"
		game.start_game()
		game.next_event = 999.0
		_bot(game.sailors[0].device, Vector2(1, 0), false)
	if frame == 1500:
		_bot(game.sailors[0].device, Vector2.ZERO, false)
		slide_x = game.sailors[0].pos.x
	if frame == 1510:
		_check(game.sailors[0].pos.x > slide_x + 5.0, "sailors should keep sliding on the iced deck")
		game.route = "home"
	if frame == 1520:
		if failures.is_empty():
			print("ALL SIM CHECKS PASSED")
		else:
			print("FAILURES: ", failures)
		return true
	return false
