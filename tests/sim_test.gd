extends SceneTree
## Headless smoke test: bots join, play a Mutiny round, and exercise every
## station and hazard, plus the first-person controls and split-screen panes.
## Run with:
##   godot --headless --path . --script res://tests/sim_test.gd

var game
var frame := 0
var failures: Array[String] = []
var paused_water := 0.0
var slide_x := 0.0
var tour_checked := false
var tour_last := ""
var done_frame := 0
var turn_x := 0.0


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
		var w = game.view.world
		_check(w.active_views == 4, "every sailor should get a first-person pane (got %d)" % w.active_views)
		var seen := {}
		for i in 4:
			seen[w.views[i].area] = true
			_check(w.views[i].area.size.x > 200.0 and w.views[i].area.size.y > 200.0, "pane %d should be a usable size" % i)
		_check(seen.size() == 4, "panes should not overlap")
		_check(w.layout(8, Rect2(0, 40, 1280, 680)).size() == 8, "eight sailors should get eight panes")
		# First-person walking: left/right turns the body, forward follows it.
		var s3 = game.sailors[3]
		s3.pos = Vector2(600, 380)
		s3.yaw = 0.0
		turn_x = s3.pos.x
		_bot(s3.device, Vector2(1, 0))
	if frame == 404 + 38:
		var s3 = game.sailors[3]
		_check(absf(s3.yaw - PI * 0.5) < 0.2, "holding right should turn a sailor to starboard (yaw=%.2f)" % s3.yaw)
		_check(absf(s3.pos.x - turn_x) < 1.0, "turning on the spot should not move the sailor")
		_bot(s3.device, Vector2(0, -1))
	if frame == 404 + 60:
		var s3 = game.sailors[3]
		_check(s3.pos.y > 400.0, "walking forward should follow the way the sailor faces (y=%.0f)" % s3.pos.y)
		_bot(s3.device)
		# The lookout's eyes are up the mast, and only they get the long view.
		game._take_station(s3, "lookout")
	if frame == 404 + 100:
		var w = game.view.world
		var s3 = game.sailors[3]
		_check(w.views[3].cam.global_position.y > w.views[0].cam.global_position.y + 5.0, "the lookout's camera should be up in the crow's nest")
		_check(w.views[3].env.fog_depth_end > w.views[0].env.fog_depth_end + 30.0, "only the lookout should see over the fog")
		_check(w.views[3].cam.cull_mask & (w.LAYER_BODY0 << 3) == 0, "a sailor should not see their own body")
		_check(w.views[0].cam.cull_mask & w.LAYER_LOOKOUT == 0, "deck hands should not see the lookout's omens")
		game._leave_station(s3)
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
				s.yaw = (traitor.pos - s.pos).angle()  # accusing means facing them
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
		_bot(game.sailors[0].device, Vector2(0, -1), false)
	if frame == 1500:
		_bot(game.sailors[0].device, Vector2.ZERO, false)
		slide_x = game.sailors[0].pos.x
	if frame == 1510:
		_check(game.sailors[0].pos.x > slide_x + 5.0, "sailors should keep sliding on the iced deck")
		game.route = "home"
	# Training voyage: one bot plays through every step of the guided tour.
	if frame == 1520:
		game._go_lobby()
		game.mode = "mutiny"
		game.settings["tour_done"] = false
		game.start_tour()
		_check(game.touring and game.phase == game.Phase.VOYAGE, "training voyage should start")
		_check(game.mode == "chaos", "training should always be a chaos voyage")
		_check(game.tour.text().find("{") == -1, "tour text should have its buttons filled in")
	if frame > 1520 and frame < 6000 and game.touring:
		_drive_tour()
		return false
	if frame > 1520 and frame < 6000 and not tour_checked:
		tour_checked = true
		_check(game.phase == game.Phase.END and game.end_title == "TRAINING COMPLETE!", "the bot should finish training (%s, step %s)" % [game.end_title, tour_last])
		_check(game.settings["tour_done"], "finishing training should be remembered")
		_check(game.mode == "mutiny", "the lobby mode should come back after training")
		done_frame = frame
	if frame == 6000 or (done_frame > 0 and frame == done_frame + 2):
		_check(tour_checked, "training never finished (stuck on '%s')" % tour_last)
		if failures.is_empty():
			print("ALL SIM CHECKS PASSED")
		else:
			print("FAILURES: ", failures)
		return true
	return false


## Gets bot0 onto a station: step off any other one first, then walk up and press ACT.
func _goto_station(s, st: String) -> bool:
	if s.station == st:
		return true
	if s.station != "":
		_bot(s.device, Vector2.ZERO, false, frame % 6 < 3)
		return false
	s.pos = game.stations[st]["pos"]
	_bot(s.device, Vector2.ZERO, frame % 4 < 2)
	return false


func _goto_deck(s, p: Vector2, act: bool) -> void:
	if s.station != "":
		_bot(s.device, Vector2.ZERO, false, frame % 6 < 3)
		return
	s.pos = p
	_bot(s.device, Vector2.ZERO, act)


func _drive_tour() -> void:
	var s0 = game.sailors[0]
	var id: String = game.tour.current()["id"]
	tour_last = id
	for i in range(1, game.sailors.size()):
		_bot(game.sailors[i].device)
	match id:
		"move":
			_bot(s0.device, Vector2(0, -1))
		"helm", "lookout", "rocks":
			_goto_station(s0, "lookout" if id == "lookout" else "helm")
		"steer":
			if _goto_station(s0, "helm"):
				_bot(s0.device, Vector2(1, 0))
		"leave":
			_bot(s0.device, Vector2.ZERO, false, frame % 6 < 3)
		"leak":
			if not game.leaks.is_empty():
				_goto_deck(s0, game.leaks[0]["pos"], true)
		"pump":
			if _goto_station(s0, "pump"):
				_bot(s0.device, Vector2.ZERO, frame % 4 < 2)
		"sails":
			if _goto_station(s0, "sails"):
				var d: float = game.wind - game.trim
				_bot(s0.device, Vector2(0, 0.0 if absf(d) < 0.03 else (-1.0 if d > 0 else 1.0)))
		"cannon":
			if _goto_station(s0, "cannon_top"):
				_bot(s0.device, Vector2.ZERO, (frame / 40) % 2 == 0)
		"fire":
			if not game.fires.is_empty():
				_goto_deck(s0, game.fires[0]["pos"] + Vector2(30, 0), true)
		"parrot":
			if not game.parrot.is_empty():
				var shooer = game.sailors[0] if game.parrot["target"] != 0 else game.sailors[1]
				shooer.pos = game.parrot["pos"] + Vector2(0, 24)
				_bot(shooer.device, Vector2.ZERO, frame % 4 < 2)
		"mutiny":
			_bot(s0.device, Vector2.ZERO, frame % 4 < 2)
