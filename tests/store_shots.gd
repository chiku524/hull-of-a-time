extends SceneTree
## Renders Steam store screenshots and key art from the real game.
##   xvfb-run -s "-screen 0 1920x1080x24" godot --resolution 1920x1080 --path . \
##     --script res://tests/store_shots.gd -- out=steam/store/raw
## Pass hud=0 to hide the HUD (for key art / library hero).

var game
var frame := 0
var out := "steam/store/raw"
var hud := true
var shots: Array = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		elif a == "hud=0":
			hud = false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + out))
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	for i in 6:
		game.input_override["bot%d" % i] = {"move": Vector2.ZERO, "act": false, "spc": false}
	shots = [_kraken, _storm_fire, _north, _mutiny, _parrot_reef, _awards]


func _snap(name: String) -> void:
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("res://%s/%s.png" % [out, name])
	print("saved ", name, " ", img.get_size())


func _setup_common(mode: String, route: String) -> void:
	game.phase = game.Phase.LOBBY
	game.mode = mode
	game.route = route
	game.start_game()
	if game.phase == game.Phase.REVEAL:
		game.phase = game.Phase.VOYAGE
	game.tips_shown = true
	game.next_event = 999.0
	game.banner_time = 0.0
	game.view.hud.visible = hud


func _kraken() -> String:
	_setup_common("chaos", "home")
	var s = game.sailors
	game._take_station(s[0], "helm")
	game._take_station(s[1], "lookout")
	game._take_station(s[2], "sails")
	game._take_station(s[3], "cannon_top")
	game._take_station(s[4], "cannon_bot")
	s[5].pos = Vector2(700, 420)
	s[5].face = Vector2(-1, 0.4)
	game.water = 28.0
	game._add_leak(Vector2(690, 440))
	game._start_event("kraken")
	game.kraken_warn = 0.01
	game.rocks.append({"x": 1060.0, "wy": -170.0, "r": 38.0, "seed": 0.3})
	game.distance = 380.0
	game.stations["cannon_top"]["charge"] = 0.8
	return "01_kraken"


func _storm_fire() -> String:
	_setup_common("chaos", "home")
	var s = game.sailors
	game._take_station(s[0], "helm")
	game._take_station(s[2], "sails")
	game._take_station(s[3], "pump")
	s[1].pos = Vector2(470, 330)
	s[1].face = Vector2(1, -0.3)
	s[4].pos = Vector2(720, 440)
	s[5].pos = Vector2(820, 330)
	game._start_event("storm")
	game.water = 55.0
	game._ignite(Vector2(500, 320))
	game._ignite(Vector2(760, 430))
	for f in game.fires:
		f["size"] = 0.95
		f["douse"] = 0.2
	for p in [Vector2(330, 300), Vector2(640, 460)]:
		game._add_leak(p)
	game.distance = 700.0
	return "02_storm_fire"


func _north() -> String:
	_setup_common("chaos", "north")
	var s = game.sailors
	game._take_station(s[0], "helm")
	game._take_station(s[1], "lookout")
	game._take_station(s[2], "sails")
	s[3].pos = Vector2(640, 300)
	s[3].face = Vector2(1, 0.3)
	s[4].pos = Vector2(360, 440)
	s[5].pos = Vector2(420, 300)
	game.rocks.append({"x": 1130.0, "wy": -70.0, "r": 52.0, "seed": 0.4, "ice": true})
	game.rocks.append({"x": 1230.0, "wy": 160.0, "r": 38.0, "seed": 0.8, "ice": true})
	game._add_leak(Vector2(600, 430))
	game.distance = 300.0
	return "03_frozen_north"


func _mutiny() -> String:
	_setup_common("mutiny", "home")
	var s = game.sailors
	for x in s:
		x.traitor = x.idx == 0
	game._take_station(s[1], "pump")
	game._take_station(s[5], "lookout")
	s[0].pos = Vector2(600, 420)
	s[2].pos = Vector2(545, 455)
	s[3].pos = Vector2(660, 460)
	s[4].pos = Vector2(700, 330)
	s[2].accuse = 0
	s[3].accuse = 0
	s[4].accuse = 0
	game.stations["helm"]["jam"] = 1.0
	game._add_leak(Vector2(620, 395))
	game.water = 45.0
	game._say("Who jammed the helm?!")
	return "04_mutiny"


func _parrot_reef() -> String:
	_setup_common("chaos", "home")
	var s = game.sailors
	game._take_station(s[0], "helm")
	game._take_station(s[1], "lookout")
	s[2].pos = Vector2(560, 300)
	s[3].pos = Vector2(400, 420)
	s[4].pos = Vector2(430, 440)
	s[5].pos = Vector2(260, 330)
	game._start_event("reef")
	for i in 4:
		game.rocks.append({"x": 1050.0 + i * 120.0, "wy": -200.0 + i * 130.0, "r": 26.0 + i * 5.0, "seed": 0.2 * i})
	game._spawn_parrot()
	game.parrot["target"] = 3
	game.parrot["state"] = "perch"
	game.parrot["perch_t"] = 99.0
	game.parrot["pos"] = s[3].pos + Vector2(0, -24)
	game.parrot["text"] = "STEER INTO THE ROCK! TRUST ME!"
	game.parrot["text_t"] = 99.0
	game.parrot["squawk_t"] = 99.0
	game.distance = 520.0
	return "05_parrot_reef"


func _awards() -> String:
	_setup_common("chaos", "home")
	var s = game.sailors
	s[0].n_patched = 9
	s[1].n_hits = 4
	s[2].n_pumps = 52
	s[3].parrot_time = 14.0
	s[4].n_doused = 3
	s[5].n_shoves = 6
	game.distance = game.goal
	return "06_awards"


func _process(_delta: float) -> bool:
	frame += 1
	if frame == 2:
		for i in 6:
			game.input_override["bot%d" % i]["act"] = true
	if frame == 8:
		for i in 6:
			game.input_override["bot%d" % i]["act"] = false
	# Each shot: set up at frame N, snap 70 frames later.
	var idx := (frame - 20) / 80
	var local := (frame - 20) % 80
	if frame >= 20 and idx < shots.size():
		if local == 0:
			set_meta("name", shots[idx].call())
		elif local == 70:
			game.shake = 0.0
			game.view.flash = 0.0
			for x in game.sailors:
				x.station_t = -99.0
			game.banner_time = 0.0 if idx != 3 else 2.0
			_snap(get_meta("name"))
	if frame >= 20 + shots.size() * 80:
		return true
	return false
