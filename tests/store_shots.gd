extends SceneTree
## Renders Steam store screenshots and key art from the real game.
##   xvfb-run -s "-screen 0 1920x1080x24" godot --resolution 1920x1080 --path . \
##     --script res://tests/store_shots.gd -- out=steam/store/raw/hud
## With the HUD on you get the real six-player split screen. Pass hud=0 for key
## art: the HUD is hidden and the world's photo mode swaps the panes for one
## wide camera (only the two shots the capsules use, unless all=1 is given).

var game
var frame := 0
var out := "steam/store/raw"
var hud := true
var all := false
var shots: Array = []
## Photo-mode camera per shot: [from, look-at], in metres around the ship.
var cams := {
	"01_kraken": [Vector3(-16, 7.0, -23), Vector3(2.0, 6.2, 0)],
	"02_storm_fire": [Vector3(-19, 6.0, -20), Vector3(1.5, 5.6, 1)],
	"03_frozen_north": [Vector3(-18, 9, -30), Vector3(2, 6, -4)],
	"04_mutiny": [Vector3(-9, 7, 6), Vector3(1, 2.5, -1)],
	"05_parrot_reef": [Vector3(14, 10, -34), Vector3(-2, 5, -6)],
	"06_awards": [Vector3(-16, 7.0, -23), Vector3(2.0, 6.2, 0)],
}
const PER := 60


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		elif a == "hud=0":
			hud = false
		elif a == "all=1":
			all = true
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://" + out))
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	for i in 6:
		game.input_override["bot%d" % i] = {"move": Vector2.ZERO, "act": false, "spc": false}
	shots = [_kraken, _storm_fire, _north, _mutiny, _parrot_reef, _awards]
	if not hud and not all:
		shots = [_kraken, _storm_fire]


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
	game.view.world.cinema = not hud


func _kraken() -> String:
	_setup_common("chaos", "home")
	var s = game.sailors
	game._take_station(s[0], "helm")
	game._take_station(s[1], "lookout")
	game._take_station(s[2], "sails")
	game._take_station(s[3], "cannon_top")
	game._take_station(s[4], "cannon_bot")
	s[5].pos = Vector2(690, 400)
	s[5].yaw = -1.2
	game.water = 28.0
	game._add_leak(Vector2(690, 440))
	game._start_event("kraken")
	game.kraken_warn = 0.01
	game.rocks.append({"x": 900.0, "wy": -520.0, "r": 38.0, "seed": 0.3})
	game.rocks.append({"x": 1100.0, "wy": 330.0, "r": 42.0, "seed": 0.55})
	game.distance = 380.0
	game.stations["cannon_top"]["charge"] = 0.8
	return "01_kraken"


func _storm_fire() -> String:
	_setup_common("chaos", "home")
	var s = game.sailors
	game._take_station(s[0], "helm")
	game._take_station(s[2], "sails")
	game._take_station(s[3], "pump")
	s[1].pos = Vector2(430, 350)
	s[1].yaw = -0.35
	s[4].pos = Vector2(690, 400)
	s[4].yaw = 0.4
	s[5].pos = Vector2(600, 330)
	s[5].yaw = 2.8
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
	s[3].yaw = 0.3
	s[4].pos = Vector2(360, 440)
	s[4].yaw = 0.1
	s[5].pos = Vector2(520, 300)
	s[5].yaw = PI
	game.rocks.append({"x": 1700.0, "wy": -30.0, "r": 52.0, "seed": 0.4, "ice": true})
	game.rocks.append({"x": 1230.0, "wy": 260.0, "r": 38.0, "seed": 0.8, "ice": true})
	game.rocks.append({"x": 2300.0, "wy": -300.0, "r": 46.0, "seed": 0.15, "ice": true})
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
	s[0].pos = Vector2(600, 400)
	s[0].yaw = PI * 0.8
	s[2].pos = Vector2(520, 440)
	s[2].yaw = -0.45
	s[3].pos = Vector2(650, 470)
	s[3].yaw = -2.0
	s[4].pos = Vector2(690, 330)
	s[4].yaw = 2.5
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
	s[2].pos = Vector2(330, 330)
	s[2].yaw = 0.75
	s[3].pos = Vector2(400, 420)
	s[3].yaw = PI
	s[4].pos = Vector2(450, 450)
	s[4].yaw = -2.6
	s[5].pos = Vector2(300, 440)
	s[5].yaw = -0.2
	game._start_event("reef")
	for i in 5:
		game.rocks.append({"x": 1250.0 + i * 330.0, "wy": -200.0 + (i * 170) % 430, "r": 26.0 + i * 4.0, "seed": 0.19 * i + 0.05})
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
	# Each shot: set up at frame N, let the weather and particles settle, then snap.
	var idx := (frame - 20) / PER
	var local := (frame - 20) % PER
	if frame >= 20 and idx < shots.size():
		if local == 0:
			var shot_name: String = shots[idx].call()
			set_meta("name", shot_name)
			game.view.world.cinema_from = cams[shot_name][0]
			game.view.world.cinema_at = cams[shot_name][1]
		elif local == PER - 14:
			# Hide the "how to leave" prompts and settle the camera before the snap.
			for x in game.sailors:
				x.station_t = -99.0
			game.shake = 0.0
		elif local == PER - 8:
			game.shake = 0.0
			game.view.flash = 0.0
			for x in game.sailors:
				x.station_t = -99.0
			game.banner_time = 0.0 if idx != 3 else 2.0
			_snap(get_meta("name"))
	if frame >= 20 + shots.size() * PER:
		return true
	return false
