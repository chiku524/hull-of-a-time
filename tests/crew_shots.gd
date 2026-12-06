extends SceneTree
## Close-up renders of the crew, the kraken and the parrot for checking the art.
var game
var frame := 0

func _initialize() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	for i in 8:
		game.input_override["bot%d" % i] = {"move": Vector2.ZERO, "act": false, "spc": false}

func _snap(name: String) -> void:
	root.get_viewport().get_texture().get_image().save_png("res://docs/%s.png" % name)
	print("saved ", name)

func _cam(from: Vector3, at: Vector3) -> void:
	var w = game.view.world
	w.cinema = true
	w.cinema_from = from
	w.cinema_at = at

func _process(_d: float) -> bool:
	frame += 1
	var w = game.view.world
	if frame == 2:
		for i in 8:
			game.input_override["bot%d" % i]["act"] = true
	if frame == 8:
		for i in 8:
			game.input_override["bot%d" % i]["act"] = false
	if frame == 24:
		_cam(Vector3(-6.2, w.DECK_Y + 1.5, 3.5), Vector3(-1.3, w.DECK_Y + 1.1, 3.5))
	if frame == 30:
		_snap("crew_a")
		_cam(Vector3(-6.2, w.DECK_Y + 1.5, -0.6), Vector3(-1.3, w.DECK_Y + 1.1, -0.6))
	if frame == 36:
		_snap("crew_b")
		_cam(Vector3(3.0, w.DECK_Y + 2.4, 0.0), Vector3(-1.3, w.DECK_Y + 1.0, 0.0))
	if frame == 42:
		pass
		game.mode = "chaos"
		game.start_game()
		game.next_event = 999.0
		game.tentacles.append({"side": 1, "x": 400.0, "slam": 3.0, "phase": 0.0})
		game.tentacles.append({"side": 1, "x": 640.0, "slam": 4.0, "phase": 2.0})
		game._spawn_parrot()
		game.parrot["state"] = "perch"
		game.parrot["target"] = 0
		w.kraken_rise = 1.0
		w.kraken_side = 1.0
		w.cinema = false
	if frame > 42 and frame < 76:
		for tn in game.tentacles:
			tn["slam"] = 3.0
		game.sailors[1].pos = Vector2(430, game.SHIP_CY + 20)
		game.sailors[1].yaw = PI * 0.5
		game.sailors[1].pitch = 0.1
		game.sailors[0].pos = Vector2(430, game.SHIP_CY + 70)
		game.sailors[0].yaw = -PI * 0.5
	if frame == 68:
		pass
		_cam(Vector3(1.6, w.DECK_Y + 3.4, -1.0), Vector3(11.5, 2.4, -3.0))
	if frame == 74:
		_snap("kraken")
		quit()
	return false
