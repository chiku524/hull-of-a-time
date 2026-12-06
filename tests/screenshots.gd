extends SceneTree
## Renders a few staged screenshots into docs/ (needs a display, e.g. xvfb-run):
##   xvfb-run godot --path . --script res://tests/screenshots.gd

var game
var frame := 0


func _initialize() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	for i in 5:
		game.input_override["bot%d" % i] = {"move": Vector2.ZERO, "act": false, "spc": false}


func _snap(name: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("res://docs/%s.png" % name)
	print("saved ", name)


func _process(_delta: float) -> bool:
	frame += 1
	if frame == 2:
		for i in 5:
			game.input_override["bot%d" % i]["act"] = true
	if frame == 8:
		for i in 5:
			game.input_override["bot%d" % i]["act"] = false
	if frame == 20:
		_snap("lobby")
		game.mode = "chaos"
		game.start_game()
		var s = game.sailors
		game._take_station(s[0], "helm")
		game._take_station(s[1], "lookout")
		game._take_station(s[2], "sails")
		game._take_station(s[3], "cannon_top")
		s[4].pos = Vector2(380, 330)
		game.water = 35.0
		game._add_leak(Vector2(360, 330))
		game._add_leak(Vector2(700, 430))
		game._start_event("kraken")
		game.kraken_warn = 0.01
		game.rocks.append({"x": 1060.0, "wy": -40.0, "r": 34.0, "seed": 0.3})
		game.rocks.append({"x": 1500.0, "wy": 120.0, "r": 28.0, "seed": 0.7})
		game.distance = 420.0
	if frame == 22:
		game._spawn_parrot()
		game.parrot["pos"] = Vector2(430, 300)
		game.parrot["text"] = "THE KRAKEN JUST WANTS A HUG!"
		game.parrot["text_t"] = 5.0
		game.next_event = 999.0
	if frame == 60:
		game.stations["cannon_top"]["charge"] = 0.7
		game.shake = 0.0
		_snap("voyage")
	if frame == 62:
		game.phase = game.Phase.LOBBY
		game.mode = "mutiny"
		game.start_game()
		for s in game.sailors:
			s.traitor = s.idx == 0
		game.input_override["bot0"]["act"] = true
	if frame == 80:
		_snap("reveal")
		game.input_override["bot0"]["act"] = false
		game.phase = game.Phase.VOYAGE
		game.next_event = 999.0
		var s = game.sailors
		game._take_station(s[1], "pump")
		s[2].accuse = 0
		s[3].accuse = 0
		s[0].pos = Vector2(600, 420)
		s[2].pos = Vector2(560, 450)
		s[3].pos = Vector2(650, 450)
		s[4].pos = Vector2(760, 330)
		game.stations["helm"]["jam"] = 1.0
		game._add_leak(Vector2(620, 400))
		game.water = 48.0
		game._say("Who jammed the helm?!")
	if frame == 110:
		game.shake = 0.0
		_snap("mutiny")
		# Storm shot.
		game.phase = game.Phase.LOBBY
		game.mode = "chaos"
		game.start_game()
		game.tips_shown = true
		var s = game.sailors
		game._take_station(s[0], "helm")
		game._take_station(s[2], "sails")
		game._take_station(s[3], "pump")
		s[1].pos = Vector2(700, 330)
		s[4].pos = Vector2(420, 420)
		game._start_event("storm")
		game.next_event = 999.0
		game.water = 62.0
		for p in [Vector2(380, 300), Vector2(640, 450), Vector2(780, 300)]:
			game._add_leak(p)
		game.rocks.append({"x": 1080.0, "wy": 60.0, "r": 40.0, "seed": 0.5})
		game.distance = 760.0
		game._ignite(Vector2(470, 300))
		game._ignite(Vector2(760, 420))
		for f in game.fires:
			f["size"] = 0.9
	if frame == 220:
		game.shake = 0.0
		game.view.flash = 0.0
		_snap("storm")
		var s = game.sailors
		s[0].n_patched = 7
		s[1].n_hits = 3
		s[2].n_pumps = 41
		s[3].parrot_time = 12.0
		s[4].n_shoves = 5
		game.distance = game.GOAL_DIST
	if frame == 240:
		_snap("end")
		game._go_lobby()
		game.settings_open = true
		game.settings_idx = 1
	if frame == 250:
		_snap("settings")
		game.settings_open = false
		game.route = "north"
		game.start_game()
		game.tips_shown = true
		game.next_event = 999.0
		var s = game.sailors
		game._take_station(s[0], "helm")
		game._take_station(s[1], "lookout")
		game._take_station(s[2], "sails")
		s[3].pos = Vector2(640, 300)
		s[3].face = Vector2(1, 0.3)
		s[4].pos = Vector2(360, 440)
		game._start_event("storm")
		game.next_event = 999.0
		game.rocks.append({"x": 1150.0, "wy": -60.0, "r": 48.0, "seed": 0.4, "ice": true})
		game.rocks.append({"x": 1240.0, "wy": 170.0, "r": 36.0, "seed": 0.8, "ice": true})
		game.distance = 300.0
	if frame == 330:
		game.shake = 0.0
		game.banner_time = 0.0
		_snap("north")
		return true
	return false
