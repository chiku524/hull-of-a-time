extends Node
## Hull of a Time: the "Chaos Crew" core loop plus "Mutiny Mode".
##
## This file is the whole simulation. It runs on a flat deck plan measured in
## "deck units" (x runs stern to bow, y runs port to starboard, 40 units to the
## metre). world3d.gd turns that plan into the 3D ship and gives every sailor a
## first-person camera in their own split-screen pane; view.gd draws the HUD.
## Nothing is loaded from outside art files: meshes, materials, sky and sea are
## all built in code.
## Input is polled per device so up to 8 local players can share one screen:
## 4 keyboard layouts + up to 8 gamepads, join-in from the lobby.

enum Phase { LOBBY, REVEAL, VOYAGE, END }

# --- Layout -----------------------------------------------------------------
const Crew = preload("res://scripts/crew.gd")
const W := 1280.0
const H := 720.0
const SHIP_CY := 380.0
const HULL_HALF := 130.0
const STERN_X := 80.0
const BOW_BASE_X := 900.0
const BOW_TIP_X := 1000.0
const FOG_X := 1110.0

# --- Tuning -----------------------------------------------------------------
const GOAL_DIST := 1000.0
const DIST_RATE := 6.0           # distance per second at full speed
const WALK_SPEED := 230.0
const LEAK_WATER_RATE := 0.75    # % water per second per open leak
const PUMP_AMOUNT := 1.6         # % water removed per pump stroke
const PATCH_TIME := 1.2
const UNJAM_TIME := 2.0
const SABOTAGE_TIME := 2.0
const SABOTAGE_COOLDOWN := 15.0
const STATION_RADIUS := 44.0
const ROCK_SPAWN_X := 3400.0     # far enough ahead to be born inside the fog
const TURN_SPEED := 2.5          # radians per second, keyboard turning
const LOOK_SPEED := 2.8          # radians per second, right stick

const PLAYER_COLORS := [
	Color("ff5a5f"), Color("3fa7d6"), Color("fac05e"), Color("59cd90"),
	Color("ee6eb5"), Color("9d79f2"), Color("ff9f43"), Color("e8e8e8"),
]

const KB_SCHEMES := [
	{"name": "W/S walk  A/D turn  act E  special Q", "up": KEY_W, "down": KEY_S, "left": KEY_A, "right": KEY_D, "act": KEY_E, "spc": KEY_Q},
	{"name": "I/K walk  J/L turn  act O  special U", "up": KEY_I, "down": KEY_K, "left": KEY_J, "right": KEY_L, "act": KEY_O, "spc": KEY_U},
	{"name": "Arrows walk/turn  act .  special /", "up": KEY_UP, "down": KEY_DOWN, "left": KEY_LEFT, "right": KEY_RIGHT, "act": KEY_PERIOD, "spc": KEY_SLASH},
	{"name": "Numpad 8/5 walk  4/6 turn  act 9  special 7", "up": KEY_KP_8, "down": KEY_KP_5, "left": KEY_KP_4, "right": KEY_KP_6, "act": KEY_KP_9, "spc": KEY_KP_7},
]

const PARROT_LINES := [
	"LEFT! NO, THE OTHER LEFT!",
	"PUMP THE SAILS!",
	"STEER INTO THE ROCK! TRUST ME!",
	"THE KRAKEN JUST WANTS A HUG!",
	"ALL HANDS TO THE SNACKS!",
	"RAISE THE ANCHOR! WE DON'T HAVE ONE!",
	"FIRE THE CAPTAIN!",
	"I'M NOT DRUNK, THE SHIP IS!",
]
const PARROT_MUTINY_LINES := [
	"I SAW THE TRAITOR! IT WAS... BRAWK!",
	"TRUST NOBODY! ESPECIALLY ME!",
	"THROW THE TALL ONE OVERBOARD!",
]

const DIFFICULTIES := {
	"calm": {"label": "CALM SEAS", "desc": "Gentler hazards, shorter voyage. Great for first-timers.", "hazard": 1.35, "leak": 0.7, "goal": 800.0, "color": Color("59cd90")},
	"choppy": {"label": "CHOPPY", "desc": "The intended chaos.", "hazard": 1.0, "leak": 1.0, "goal": 1000.0, "color": Color("ffd166")},
	"hurricane": {"label": "HURRICANE", "desc": "Relentless hazards, longer voyage. Good luck.", "hazard": 0.7, "leak": 1.3, "goal": 1200.0, "color": Color("ff5a5f")},
}
const DIFF_ORDER := ["calm", "choppy", "hurricane"]
const ROUTES := {
	"home": {"label": "HOME WATERS", "desc": "Rocks, storms with lightning (and deck fires), the kraken, the parrot.", "color": Color("8ecae6")},
	"north": {"label": "FROZEN NORTH", "desc": "Icebergs, blizzards and a deck slick with ice. Walking is... optional.", "color": Color("e0fbfc")},
}
const ROUTE_ORDER := ["home", "north"]
const FIRE_DOUSE_RADIUS := 42.0
const SETTINGS_PATH := "user://settings.cfg"

const STATION_INFO := {
	"helm": {"label": "HELM", "hint": "left/right: steer"},
	"pump": {"label": "PUMP", "hint": "mash ACT: pump water"},
	"cannon_top": {"label": "PORT CANNON", "hint": "hold+release ACT: fire"},
	"sails": {"label": "SAILS", "hint": "up/down: trim to wind"},
	"cannon_bot": {"label": "STARBOARD CANNON", "hint": "hold+release ACT: fire"},
	"lookout": {"label": "LOOKOUT", "hint": "left/right: scan the sea. Shout what you see!"},
}


class Sailor:
	var idx := 0
	var device := ""
	var color := Color.WHITE
	var pos := Vector2.ZERO
	var vel := Vector2.ZERO
	var face := Vector2.RIGHT
	## First-person view. yaw is the body heading on the deck plan (0 = toward
	## the bow, positive = turning to starboard), look_off is the extra head
	## turn allowed while manning a station, pitch is looking up (+) or down (-).
	var yaw := 0.0
	var look_off := 0.0
	var pitch := 0.0
	var walk := 0.0
	var alive := true
	var station := ""
	var act_hold := 0.0
	var spc_hold := 0.0
	var spc_fired := false
	var traitor := false
	var accuse := -1
	var sabotage_cd := 0.0
	var shove_cd := 0.0
	var stun := 0.0
	var bob := 0.0
	var station_t := -99.0
	# Per-voyage stats for end-of-round awards.
	var n_patched := 0
	var n_pumps := 0
	var n_hits := 0
	var n_shoves := 0
	var n_sabotage := 0
	var n_doused := 0
	var slide := Vector2.ZERO
	var helm_time := 0.0
	var lookout_time := 0.0
	var parrot_time := 0.0


# --- State ------------------------------------------------------------------
var sfx: Node
var difficulty := "choppy"
var route := "home"
var fires: Array = []
var goal := GOAL_DIST
var settings := {"master": 8, "music": 6, "shake": true, "fx": true, "shadows": true, "fullscreen": false, "tour_done": false}
## Solid things on deck that sailors walk around: {pos, r}. Shared with the 3D view.
var obstacles: Array = []
## The training voyage, while one is running (see tour.gd).
var tour = null
var touring := false
var _pre_tour := {}
var settings_open := false
var settings_idx := 0
var platform: Node
## The game's display name. Change it in Project Settings > game/title.
var game_title: String = ProjectSettings.get_setting("game/title", "Hull of a Time")
var toasts: Array = []
var max_water := 0.0
var achievements_open := false
var menu_prev := Vector2.ZERO
var view: Node
var paused := false
var awards: Array = []
var tips_shown := false
var tip_step := 0
var tip_timer := 0.0
var phase: Phase = Phase.LOBBY
var mode := "chaos"  # "chaos" or "mutiny"
var sailors: Array[Sailor] = []
var stations := {}
var t := 0.0

var cur := {}    # device id -> {move, act, spc}
var prev := {}
var sys_cur := {}
var sys_prev := {}
## Tests and bots can inject device input here: device id -> {move, act, spc}.
var input_override := {}

var ship_y := 0.0
var ship_vy := 0.0
var distance := 0.0
var water := 0.0
var wind := 0.5
var wind_target := 0.5
var wind_timer := 6.0
var trim := 0.5
var speed := 0.0
var wave_scroll := 0.0
var rocks: Array = []
var rock_timer := 3.0
var leaks: Array = []
var tentacles: Array = []
var kraken_warn := 0.0
var event := ""
var event_time := 0.0
var next_event := 14.0
var last_event := ""
var storm_wave := 4.0
var parrot := {}
var effects: Array = []
var banner := ""
var banner_time := 0.0
var shake := 0.0
var reveal_idx := 0
var reveal_peeked := false
var end_title := ""
var end_sub := ""
var stats := {}


func _ready() -> void:
	randomize()
	_reset_stations()
	_load_settings()
	sfx = preload("res://scripts/sfx.gd").new()
	add_child(sfx)
	view = preload("res://scripts/view.gd").new()
	add_child(view)
	view.setup(self)
	platform = preload("res://scripts/platform.gd").new()
	add_child(platform)
	platform.achievement_unlocked.connect(_on_achievement)
	Input.joy_connection_changed.connect(_on_joy_connection)
	if platform.on_deck and not settings["fullscreen"]:
		settings["fullscreen"] = true
	platform.set_presence("#Status_Lobby")
	_apply_settings()


# ============================================================================
# Input
# ============================================================================

func _device_ids() -> Array:
	var ids := ["kb0", "kb1", "kb2", "kb3"]
	for j in Input.get_connected_joypads():
		ids.append("pad%d" % j)
	for k in input_override.keys():
		if not ids.has(k):
			ids.append(k)
	return ids


func _read_device(id: String) -> Dictionary:
	if input_override.has(id):
		return (input_override[id] as Dictionary).duplicate()
	var mv := Vector2.ZERO
	var look := Vector2.ZERO
	var act := false
	var spc := false
	if id.begins_with("kb"):
		var s: Dictionary = KB_SCHEMES[int(id.substr(2))]
		if Input.is_physical_key_pressed(s["left"]): mv.x -= 1
		if Input.is_physical_key_pressed(s["right"]): mv.x += 1
		if Input.is_physical_key_pressed(s["up"]): mv.y -= 1
		if Input.is_physical_key_pressed(s["down"]): mv.y += 1
		act = Input.is_physical_key_pressed(s["act"])
		spc = Input.is_physical_key_pressed(s["spc"])
	elif id.begins_with("pad"):
		var j := int(id.substr(3))
		mv = Vector2(Input.get_joy_axis(j, JOY_AXIS_LEFT_X), Input.get_joy_axis(j, JOY_AXIS_LEFT_Y))
		if mv.length() < 0.25:
			mv = Vector2.ZERO
		look = Vector2(Input.get_joy_axis(j, JOY_AXIS_RIGHT_X), Input.get_joy_axis(j, JOY_AXIS_RIGHT_Y))
		if look.length() < 0.2:
			look = Vector2.ZERO
		if Input.is_joy_button_pressed(j, JOY_BUTTON_DPAD_LEFT): mv.x = -1
		if Input.is_joy_button_pressed(j, JOY_BUTTON_DPAD_RIGHT): mv.x = 1
		if Input.is_joy_button_pressed(j, JOY_BUTTON_DPAD_UP): mv.y = -1
		if Input.is_joy_button_pressed(j, JOY_BUTTON_DPAD_DOWN): mv.y = 1
		act = Input.is_joy_button_pressed(j, JOY_BUTTON_A)
		spc = Input.is_joy_button_pressed(j, JOY_BUTTON_B) or Input.is_joy_button_pressed(j, JOY_BUTTON_X)
	if mv.length() > 1.0:
		mv = mv.normalized()
	return {"move": mv, "look": look, "act": act, "spc": spc}


func _poll_input() -> void:
	prev = cur
	cur = {}
	for id in _device_ids():
		cur[id] = _read_device(id)
	sys_prev = sys_cur
	var start := Input.is_physical_key_pressed(KEY_SPACE) or Input.is_physical_key_pressed(KEY_ENTER)
	var mode_btn := Input.is_physical_key_pressed(KEY_TAB)
	var back := Input.is_physical_key_pressed(KEY_ESCAPE)
	var diff := Input.is_physical_key_pressed(KEY_F2)
	var menu := Input.is_physical_key_pressed(KEY_F3)
	var full := Input.is_physical_key_pressed(KEY_F11)
	var route_btn := Input.is_physical_key_pressed(KEY_F4)
	for j in Input.get_connected_joypads():
		start = start or Input.is_joy_button_pressed(j, JOY_BUTTON_START)
		mode_btn = mode_btn or Input.is_joy_button_pressed(j, JOY_BUTTON_BACK)
		diff = diff or Input.is_joy_button_pressed(j, JOY_BUTTON_LEFT_SHOULDER)
		menu = menu or Input.is_joy_button_pressed(j, JOY_BUTTON_RIGHT_SHOULDER)
		route_btn = route_btn or Input.is_joy_button_pressed(j, JOY_BUTTON_Y)
	sys_cur = {"start": start, "mode": mode_btn, "back": back, "diff": diff, "menu": menu, "full": full, "route": route_btn}


func _down(id: String, key: String) -> bool:
	return cur.has(id) and cur[id][key]


func _pressed(id: String, key: String) -> bool:
	return _down(id, key) and not (prev.has(id) and prev[id][key])


func _released(id: String, key: String) -> bool:
	return (not _down(id, key)) and prev.has(id) and prev[id][key]


func _sys_pressed(key: String) -> bool:
	return sys_cur.get(key, false) and not sys_prev.get(key, false)


func _move(id: String) -> Vector2:
	return cur[id]["move"] if cur.has(id) else Vector2.ZERO


func _look(id: String) -> Vector2:
	return cur[id].get("look", Vector2.ZERO) if cur.has(id) else Vector2.ZERO


## Gamepads walk and strafe on the left stick and look with the right one.
## Keyboards (and bots) have four keys, so they turn with left/right instead.
func _twin_stick(id: String) -> bool:
	return id.begins_with("pad")


# ============================================================================
# Main loop
# ============================================================================

func _process(delta: float) -> void:
	delta = min(delta, 0.05)
	t += delta
	for tt in toasts.duplicate():
		tt["t"] += delta
		if tt["t"] > 4.0:
			toasts.erase(tt)
	_poll_input()
	if _sys_pressed("full"):
		settings["fullscreen"] = not settings["fullscreen"]
		_apply_settings()
		_save_settings()
	if settings_open:
		_update_settings_menu()
		sfx.set_storm(0.0)
		view.update(delta)
		return
	if _sys_pressed("menu") and (phase == Phase.LOBBY or paused):
		settings_open = true
		settings_idx = 0
		sfx.play("creak", -8.0, 1.4)
		view.update(delta)
		return
	match phase:
		Phase.LOBBY:
			_update_lobby()
		Phase.REVEAL:
			_update_reveal(delta)
		Phase.VOYAGE:
			if _sys_pressed("start") or _sys_pressed("back"):
				paused = not paused
				sfx.play("creak", -6.0)
			elif paused and _sys_pressed("mode"):
				paused = false
				_go_lobby()
			elif not paused:
				_update_voyage(delta)
		Phase.END:
			_update_end(delta)
	sfx.set_storm(1.0 if event == "storm" and phase == Phase.VOYAGE and not paused else 0.0)
	var tempo := 1.0
	if phase == Phase.VOYAGE:
		tempo = 1.0 + 0.3 * clamp((water - 30.0) / 60.0, 0.0, 1.0)
	sfx.set_music_tempo(tempo, phase == Phase.VOYAGE and not paused)
	view.update(delta)


func _update_lobby() -> void:
	for id in cur.keys():
		var taken := _sailor_by_device(id)
		if _pressed(id, "act") and taken == null and sailors.size() < 8:
			var s := Sailor.new()
			s.device = id
			sailors.append(s)
			_reindex()
			_muster()
			sfx.play("join")
			_rumble(id, 0.4, 0.2, 0.15)
		elif _pressed(id, "spc") and taken != null:
			sailors.erase(taken)
			_reindex()
			_muster()
	if _sys_pressed("mode"):
		mode = "mutiny" if mode == "chaos" else "chaos"
		sfx.play("bell", -10.0, 1.5 if mode == "mutiny" else 1.0)
	if _sys_pressed("diff"):
		difficulty = DIFF_ORDER[(DIFF_ORDER.find(difficulty) + 1) % DIFF_ORDER.size()]
		sfx.play("bell", -10.0, [0.8, 1.0, 1.3][DIFF_ORDER.find(difficulty)])
	if _sys_pressed("route"):
		route = ROUTE_ORDER[(ROUTE_ORDER.find(route) + 1) % ROUTE_ORDER.size()]
		sfx.play("wave", -8.0, 1.3 if route == "north" else 1.0)
	if _sys_pressed("start") and sailors.size() >= 1:
		if settings["tour_done"]:
			start_game()
		else:
			start_tour()  # first time aboard: learn the ropes first


func _update_reveal(delta: float) -> void:
	var s: Sailor = sailors[reveal_idx]
	if _down(s.device, "act"):
		s.act_hold += delta
		if s.act_hold > 0.4:
			reveal_peeked = true
	else:
		s.act_hold = 0.0
		if reveal_peeked:
			reveal_peeked = false
			reveal_idx += 1
			if reveal_idx >= sailors.size():
				phase = Phase.VOYAGE
				_say("Set sail! Somebody aboard is lying...")


func _update_end(_delta: float) -> void:
	_tick_effects(_delta)
	if _sys_pressed("start"):
		start_game()  # same crew, same mode: sail again
	elif _sys_pressed("mode") or _sys_pressed("back"):
		_go_lobby()


func _go_lobby() -> void:
	if touring:
		_end_tour(false)
	phase = Phase.LOBBY
	platform.set_presence("#Status_Lobby")
	paused = false
	leaks.clear()
	rocks.clear()
	tentacles.clear()
	fires.clear()
	effects.clear()
	parrot = {}
	event = ""
	water = 0.0
	banner_time = 0.0
	_reset_stations()


func _sailor_by_device(id: String) -> Sailor:
	for s in sailors:
		if s.device == id:
			return s
	return null


func _reindex() -> void:
	for i in sailors.size():
		sailors[i].idx = i
		sailors[i].color = PLAYER_COLORS[i]


## Lines the crew up on deck: where they stand in the lobby and at cast-off.
func _muster() -> void:
	for s in sailors:
		# One line along the port side, so the lobby camera gets its crew photo.
		# P1 stands at the bow end so the line reads left to right from the camera.
		s.pos = Vector2(458 - (s.idx - (sailors.size() - 1) * 0.5) * 56, SHIP_CY - 52)
		s.yaw = 0.0
		s.look_off = 0.0
		s.pitch = 0.0
		s.face = Vector2.RIGHT
		s.walk = 0.0


func _reset_stations() -> void:
	# "stand" is where the sailor's feet go, "yaw" the way they face while working.
	stations = {
		"helm": {"pos": Vector2(160, SHIP_CY), "stand": Vector2(-46, 0), "yaw": 0.0},
		"pump": {"pos": Vector2(300, SHIP_CY + 80), "stand": Vector2(-28, 0), "yaw": 0.0},
		"cannon_top": {"pos": Vector2(440, SHIP_CY - 112), "stand": Vector2(0, 40), "yaw": -PI * 0.5},
		"sails": {"pos": Vector2(530, SHIP_CY), "stand": Vector2(-72, 0), "yaw": 0.0},
		"cannon_bot": {"pos": Vector2(620, SHIP_CY + 112), "stand": Vector2(0, -40), "yaw": PI * 0.5},
		"lookout": {"pos": Vector2(820, SHIP_CY), "stand": Vector2(-26, 0), "yaw": 0.0},
	}
	for k in stations:
		stations[k]["manned"] = -1
		stations[k]["jam"] = 0.0
		stations[k]["fix"] = 0.0
		stations[k]["charge"] = 0.0
		stations[k]["fired"] = -99.0
	obstacles = [
		{"pos": stations["helm"]["pos"], "r": 12.0},
		{"pos": stations["pump"]["pos"], "r": 14.0},
		{"pos": stations["cannon_top"]["pos"], "r": 17.0},
		{"pos": stations["cannon_bot"]["pos"], "r": 17.0},
		{"pos": stations["sails"]["pos"], "r": 11.0},
		{"pos": stations["lookout"]["pos"], "r": 10.0},
		{"pos": Vector2(215, SHIP_CY - 104), "r": 15.0, "kind": "barrel"},
		{"pos": Vector2(700, SHIP_CY - 100), "r": 19.0, "kind": "crate"},
		{"pos": Vector2(760, SHIP_CY + 104), "r": 15.0, "kind": "barrel"},
		{"pos": Vector2(118, SHIP_CY + 92), "r": 18.0, "kind": "crate"},
	]


func start_game() -> void:
	_reset_stations()
	max_water = 0.0
	if sailors.size() >= 8:
		platform.unlock("FULL_CREW")
	goal = DIFFICULTIES[difficulty]["goal"]
	ship_y = 0.0
	ship_vy = 0.0
	distance = 0.0
	water = 0.0
	wind = 0.5
	wind_target = randf_range(0.2, 0.8)
	wind_timer = 8.0
	trim = 0.5
	rocks.clear()
	rock_timer = 3.0
	leaks.clear()
	tentacles.clear()
	fires.clear()
	kraken_warn = 0.0
	event = ""
	event_time = 0.0
	next_event = 14.0
	last_event = ""
	parrot = {}
	effects.clear()
	shake = 0.0
	stats = {"time": 0.0, "patched": 0, "rocks_hit": 0, "shots": 0, "overboard": 0}
	awards = []
	paused = false
	tip_step = 0
	tip_timer = 1.0
	var n := sailors.size()
	for s in sailors:
		s.alive = true
		s.station = ""
		s.vel = Vector2.ZERO
		s.traitor = false
		s.accuse = -1
		s.sabotage_cd = 8.0
		s.act_hold = 0.0
		s.spc_hold = 0.0
		s.stun = 0.0
		s.n_patched = 0
		s.n_pumps = 0
		s.n_hits = 0
		s.n_shoves = 0
		s.n_sabotage = 0
		s.n_doused = 0
		s.slide = Vector2.ZERO
		s.helm_time = 0.0
		s.lookout_time = 0.0
		s.parrot_time = 0.0
	_muster()
	if mode == "mutiny" and n < 3:
		mode = "chaos"
		_say("Mutiny needs 3+ sailors. Pure chaos it is!")
	if mode == "mutiny":
		var traitor_count := 2 if n >= 6 else 1
		var pool := sailors.duplicate()
		pool.shuffle()
		for i in traitor_count:
			pool[i].traitor = true
		reveal_idx = 0
		reveal_peeked = false
		phase = Phase.REVEAL
	else:
		phase = Phase.VOYAGE
		_say("Set sail! Shout at each other!")
	sfx.play("bell")


# ============================================================================
# Voyage
# ============================================================================

func _update_voyage(delta: float) -> void:
	if stats["time"] == 0.0:
		platform.set_presence("#Status_Voyage", {"mode": "Mutiny" if mode == "mutiny" else "Chaos", "crew": str(_alive_count()), "route": ROUTES[route]["label"].capitalize()})
	stats["time"] += delta
	max_water = max(max_water, water)
	if touring:
		# Training: no random hazards, no sinking, no arriving. The tour stages everything.
		tour.update(delta)
		rock_timer = 999.0
		distance = min(distance, goal * 0.85)
		if phase != Phase.VOYAGE:
			return
	else:
		_update_tips(delta)
		_update_wind(delta)
		_update_events(delta)
	for s in sailors:
		if s.alive:
			_update_sailor(s, delta)
	_separate()
	_update_stations(delta)
	_update_ship(delta)
	_update_rocks(delta)
	_update_leaks(delta)
	_update_fires(delta)
	_update_tentacles(delta)
	_update_parrot(delta)
	_tick_effects(delta)
	if banner_time > 0:
		banner_time -= delta
	shake = max(0.0, shake - delta * 18.0)
	if phase != Phase.VOYAGE:
		return

	if water >= 100.0:
		var sub := "Days at sea: %.0f seconds. Leaks patched: %d." % [stats["time"], stats["patched"]]
		if mode == "mutiny":
			sub = "The traitor%s: %s. " % ["s were" if _traitor_names().contains(",") else " was", _traitor_names()] + sub
			_finish("THE SEA WINS. AGAIN.", sub)
		else:
			_finish("SHIP HAPPENED. YOU SANK.", sub)
	elif distance >= goal:
		var sub2 := "Made port in %.0f seconds with %d rock%s to the face." % [stats["time"], stats["rocks_hit"], "" if stats["rocks_hit"] == 1 else "s"]
		if mode == "mutiny":
			sub2 = "The traitor%s %s. " % ["s were" if _traitor_names().contains(",") else " was", _traitor_names()] + sub2
		_finish("LAND HO! YOU MADE IT. SOMEHOW.", sub2)


func _finish(title: String, sub: String) -> void:
	end_title = title
	end_sub = sub
	phase = Phase.END
	_award_achievements(title)
	platform.set_presence("#Status_Docked")
	_compute_awards()
	sfx.play("bell", 0.0, 0.8 if title.begins_with("THE") or title.contains("SANK") else 1.2)
	for k in stations:
		stations[k]["manned"] = -1


func _traitor_names() -> String:
	var names: Array[String] = []
	for s in sailors:
		if s.traitor:
			names.append("P%d" % (s.idx + 1))
	return ", ".join(names)


func _update_wind(delta: float) -> void:
	wind_timer -= delta
	if wind_timer <= 0:
		wind_target = randf_range(0.05, 0.95)
		wind_timer = randf_range(2.5, 4.0) if event == "storm" else randf_range(8.0, 14.0)
	var rate := 0.5 if event == "storm" else 0.15
	wind = move_toward(wind, wind_target, rate * delta)


func _update_events(delta: float) -> void:
	if event == "":
		next_event -= delta
		if next_event <= 0:
			var options := ["storm", "kraken", "parrot", "reef"]
			options.erase(last_event)
			_start_event(options[randi() % options.size()])
		return
	event_time -= delta
	match event:
		"storm":
			storm_wave -= delta
			if storm_wave <= 0:
				storm_wave = randf_range(3.5, 5.5)
				var dir := -1.0 if randf() < 0.5 else 1.0
				for s in sailors:
					if s.alive and s.station == "":
						s.vel += Vector2(randf_range(-80, 80), dir * 380)
				water = min(100.0, water + 2.0)
				shake = 6.0
				view.world.roll_kick = -dir
				_effect("splash", Vector2(randf_range(250, 800), SHIP_CY - dir * (HULL_HALF + 20)), 1.0)
				sfx.play("wave")
				_rumble_all(0.5, 0.3, 0.4)
				_float_text(Vector2(W * 0.5, SHIP_CY + dir * -150), "ROGUE WAVE!", Color("bde0fe"))
			if event_time <= 0:
				_end_event("The storm passes.")
		"kraken":
			if kraken_warn > 0:
				kraken_warn -= delta
				if kraken_warn <= 0:
					var count := 2 + _alive_count() / 3
					for i in count:
						_spawn_tentacle()
					_say("KRAKEN! Man the cannons!")
					shake = 8.0
					sfx.play("splash", 2.0, 0.6)
					_rumble_all(0.3, 0.8, 0.5)
			elif tentacles.is_empty():
				_end_event("The kraken sulks back into the deep.")
			elif event_time <= 0:
				tentacles.clear()
				_end_event("The kraken got bored.")
		"parrot":
			if parrot.is_empty() or event_time <= 0:
				if not parrot.is_empty():
					_parrot_leave()
				_end_event("")
		"reef":
			if event_time <= 0:
				_end_event("Clear waters... for now.")


func _start_event(e: String) -> void:
	event = e
	last_event = e
	match e:
		"storm":
			event_time = 18.0
			storm_wave = 3.0
			wind_timer = 0.0
			_say("A BLIZZARD HITS! Sails, watch the wind!" if route == "north" else "A STORM ROLLS IN! Sails, watch the wind!")
		"kraken":
			event_time = 45.0
			kraken_warn = 4.0
			# Only the lookout sees the bubbles coming.
		"parrot":
			event_time = 30.0
			_spawn_parrot()
			_say("A drunk parrot has boarded the ship.")
		"reef":
			event_time = 14.0
			_say("Iceberg field! Lookout, call them out!" if route == "north" else "Rocky waters! Lookout, call them out!")


func _end_event(msg: String) -> void:
	event = ""
	# Calm spells get shorter as the voyage goes on and with bigger crews.
	next_event = randf_range(14.0, 22.0) * (1.0 - 0.35 * _heat()) / _crew_factor()
	if msg != "":
		_say(msg)


## 0 at the harbor, 1 at port: hazards ramp up as the voyage goes on.
func _heat() -> float:
	return clamp(distance / goal, 0.0, 1.0)


## More sailors means more hands, so the sea fights back harder.
func _crew_factor() -> float:
	return (0.8 + 0.07 * _alive_count()) / DIFFICULTIES[difficulty]["hazard"]


func _alive_count() -> int:
	var n := 0
	for s in sailors:
		if s.alive:
			n += 1
	return n


# --- Sailors ----------------------------------------------------------------

func _update_sailor(s: Sailor, delta: float) -> void:
	s.bob += delta
	s.sabotage_cd = max(0.0, s.sabotage_cd - delta)
	s.shove_cd = max(0.0, s.shove_cd - delta)
	if s.station == "helm":
		s.helm_time += delta
	elif s.station == "lookout":
		s.lookout_time += delta
	if _parrot_on(s):
		s.parrot_time += delta
	var mv := _move(s.device)
	var look := _look(s.device)
	if _parrot_on(s):
		mv = -mv
		look = -look
	s.walk = 0.0
	if s.vel.length() > 1.0:
		s.pos += s.vel * delta
		s.vel = s.vel.move_toward(Vector2.ZERO, 900.0 * delta)
	if s.stun > 0:
		s.stun -= delta
		s.pos = _clamp_deck(s.pos)
		return

	# Special button: tap = leave station / shove / accuse, hold = sabotage.
	if _pressed(s.device, "spc"):
		s.spc_hold = 0.0
		s.spc_fired = false
	if _down(s.device, "spc"):
		s.spc_hold += delta
		if s.spc_hold >= SABOTAGE_TIME and not s.spc_fired and mode == "mutiny":
			s.spc_fired = true
			_try_sabotage(s)
	elif _released(s.device, "spc"):
		if not s.spc_fired and s.spc_hold < 0.4:
			if s.station != "":
				_leave_station(s)
			else:
				_tap_special(s)
		s.spc_hold = 0.0

	if s.station != "":
		_operate_station(s, mv, delta)
		return

	# Walking, first person: turn the body, then move along where it faces.
	var slow := 0.65 if water > 55.0 else 1.0
	var turn := look.x * LOOK_SPEED
	var fwd := Vector2(cos(s.yaw), sin(s.yaw))
	var wish := fwd * -mv.y
	if _twin_stick(s.device):
		wish += Vector2(-fwd.y, fwd.x) * mv.x
		if look.y != 0.0:
			s.pitch = clamp(s.pitch - look.y * 1.8 * delta, -1.2, 1.1)
	else:
		turn += mv.x * TURN_SPEED
		# No look keys: glance down by yourself when there is work at your feet.
		var busy := _nearest_leak(s.pos, 70.0) != null or _nearest_fire(s.pos, 80.0) != null
		s.pitch = lerpf(s.pitch, -0.5 if busy else -0.05, clamp(delta * 4.0, 0.0, 1.0))
	if wish.length() > 1.0:
		wish = wish.normalized()
	if mv.y > 0.0:
		wish *= 0.7  # backing up is slower
	s.yaw = wrapf(s.yaw + turn * delta, -PI, PI)
	s.look_off = 0.0
	s.face = Vector2(cos(s.yaw), sin(s.yaw))
	s.walk = wish.length()
	if route == "north":
		# Iced deck: you build up momentum and slide past where you meant to stop.
		s.slide = s.slide.move_toward(wish * WALK_SPEED * 1.15 * slow, 420.0 * delta)
		var np := s.pos + s.slide * delta
		var cl := _collide(_clamp_deck(np))
		if absf(cl.x - np.x) > 0.01:
			s.slide.x *= -0.3
		if absf(cl.y - np.y) > 0.01:
			s.slide.y *= -0.3
		s.pos = cl
	else:
		s.pos = _collide(_clamp_deck(s.pos + wish * WALK_SPEED * slow * delta))

	if _pressed(s.device, "act"):
		var st := _nearest_station(s.pos)
		if st != "" and stations[st]["manned"] == -1 and stations[st]["jam"] <= 0 and not _station_burning(st):
			_take_station(s, st)
			s.slide = Vector2.ZERO
			return
		if _try_shoo(s):
			return
	if _down(s.device, "act"):
		s.act_hold += delta
		var leak = _nearest_leak(s.pos, 34.0)
		var fire = _nearest_fire(s.pos, FIRE_DOUSE_RADIUS)
		if fire != null:
			fire["size"] -= delta * 0.75
			fire["douse"] = 0.3
			if fire["size"] <= 0.0:
				fires.erase(fire)
				s.n_doused += 1
				platform.add_stat("doused")
				sfx.play("splash", -2.0, 1.5)
				_float_text(fire["pos"], "DOUSED!", Color("8ecae6"))
		elif leak != null:
			leak["patch"] += delta * 2.0  # decays at 1x, so net 1x
			if leak["patch"] >= PATCH_TIME:
				leaks.erase(leak)
				stats["patched"] += 1
				s.n_patched += 1
				platform.add_stat("patched")
				sfx.play("patch")
				_float_text(leak["pos"], "PATCHED!", Color("caffbf"))
		else:
			var st2 := _nearest_station(s.pos)
			if st2 != "" and stations[st2]["jam"] > 0:
				stations[st2]["fix"] += delta * 2.0
				if stations[st2]["fix"] >= UNJAM_TIME:
					stations[st2]["jam"] = 0.0
					stations[st2]["fix"] = 0.0
					sfx.play("patch", 0.0, 0.7)
					_float_text(stations[st2]["pos"], "UNJAMMED!", Color("caffbf"))
	else:
		s.act_hold = 0.0


func _clamp_deck(p: Vector2) -> Vector2:
	p.x = clamp(p.x, STERN_X + 22, BOW_TIP_X - 30)
	var half := HULL_HALF - 20.0
	if p.x > BOW_BASE_X:
		half = max(8.0, half * (BOW_TIP_X - p.x) / (BOW_TIP_X - BOW_BASE_X))
	p.y = clamp(p.y, SHIP_CY - half, SHIP_CY + half)
	return p


## Keeps a walking sailor out of masts, cannons, barrels and the like.
func _collide(p: Vector2) -> Vector2:
	for o in obstacles:
		var d: Vector2 = p - o["pos"]
		var min_d: float = o["r"] + 10.0
		if d.length() < min_d:
			var dir := d.normalized() if d.length() > 0.5 else Vector2(-1, 0)
			p = o["pos"] + dir * min_d
	return _clamp_deck(p)


## Crewmates don't stand inside each other: gently push walkers apart.
func _separate() -> void:
	for a in sailors:
		if not a.alive or a.station != "":
			continue
		for b in sailors:
			if b == a or not b.alive:
				continue
			var d: Vector2 = a.pos - b.pos
			if d.length() < 22.0 and d.length() > 0.01:
				a.pos = _clamp_deck(a.pos + d.normalized() * (22.0 - d.length()) * 0.5)


func _nearest_station(p: Vector2) -> String:
	var best := ""
	var best_d := STATION_RADIUS
	for k in stations:
		var d: float = p.distance_to(stations[k]["pos"])
		if d < best_d:
			best_d = d
			best = k
	return best


func _nearest_leak(p: Vector2, radius: float):
	var best = null
	var best_d := radius
	for l in leaks:
		var d: float = p.distance_to(l["pos"])
		if d < best_d:
			best_d = d
			best = l
	return best


## The crewmate within reach that this sailor is most nearly looking at.
func _nearest_sailor(s: Sailor, radius: float) -> Sailor:
	var best: Sailor = null
	var best_score := 99999.0
	for o in sailors:
		if o == s or not o.alive:
			continue
		var d := s.pos.distance_to(o.pos)
		if d >= radius:
			continue
		var score: float = d - 30.0 * (o.pos - s.pos).normalized().dot(s.face)
		if score < best_score:
			best_score = score
			best = o
	return best


func _take_station(s: Sailor, st: String) -> void:
	s.station = st
	stations[st]["manned"] = s.idx
	stations[st]["charge"] = 0.0
	s.pos = stations[st]["pos"] + stations[st]["stand"]
	s.yaw = stations[st]["yaw"]
	s.look_off = 0.0
	s.pitch = 0.0
	s.face = Vector2(cos(s.yaw), sin(s.yaw))
	sfx.play("creak", -10.0, 1.6)
	s.station_t = t


func _leave_station(s: Sailor) -> void:
	if s.station == "":
		return
	stations[s.station]["manned"] = -1
	var away: Vector2 = (Vector2(480, SHIP_CY) - s.pos)
	s.pos = _collide(s.pos + away.normalized() * 14.0) if away.length() > 1 else s.pos + Vector2(0, 30)
	s.yaw = wrapf(s.yaw + s.look_off, -PI, PI)
	s.look_off = 0.0
	s.station = ""


func _tap_special(s: Sailor) -> void:
	var o := _nearest_sailor(s, 70.0)
	if o == null:
		return
	if mode == "mutiny":
		s.accuse = -1 if s.accuse == o.idx else o.idx
		if s.accuse >= 0:
			sfx.play("shove", -4.0, 0.7)
			_float_text(s.pos + Vector2(0, -40), "P%d accuses P%d!" % [s.idx + 1, o.idx + 1], s.color)
		_check_votes()
	elif s.shove_cd <= 0:
		s.shove_cd = 1.0
		s.n_shoves += 1
		sfx.play("shove")
		_rumble(o.device, 0.6, 0.4, 0.2)
		var dir := (o.pos - s.pos).normalized()
		o.vel += dir * 560.0
		o.stun = 0.35
		if o.station != "":
			_leave_station(o)
		_float_text(o.pos + Vector2(0, -36), "OOF!", Color.WHITE)


func _try_sabotage(s: Sailor) -> void:
	if not s.traitor or s.sabotage_cd > 0:
		return
	s.sabotage_cd = SABOTAGE_COOLDOWN
	s.n_sabotage += 1
	var st := s.station if s.station != "" else _nearest_station(s.pos)
	if st != "":
		stations[st]["jam"] = 1.0
		stations[st]["fix"] = 0.0
		sfx.play("jam")
		var m: int = stations[st]["manned"]
		if m >= 0:
			_leave_station(sailors[m])
	else:
		_add_leak(s.pos + s.face * 14.0)


func _check_votes() -> void:
	var alive := _alive_count()
	var needed := int(floor((alive - 1) / 2.0)) + 1
	for target in sailors:
		if not target.alive:
			continue
		var votes := 0
		for s in sailors:
			if s.alive and s != target and s.accuse == target.idx:
				votes += 1
		if votes >= needed:
			_throw_overboard(target)
			return


func _throw_overboard(target: Sailor) -> void:
	_leave_station(target)
	target.alive = false
	stats["overboard"] += 1
	if _parrot_on(target):
		_parrot_leave()
	for s in sailors:
		s.accuse = -1
	_effect("splash", Vector2(target.pos.x, SHIP_CY - HULL_HALF - 30), 1.0)
	shake = 6.0
	sfx.play("splash", 3.0)
	if target.traitor:
		_say("P%d walks the plank... and WAS A TRAITOR!" % (target.idx + 1))
	else:
		_say("P%d walks the plank... and was loyal. Oops." % (target.idx + 1))
		platform.unlock("WRONG_PLANK")
	var traitors_left := 0
	var crew_left := 0
	for s in sailors:
		if s.alive:
			if s.traitor:
				traitors_left += 1
			else:
				crew_left += 1
	if traitors_left == 0:
		_finish("MUTINY CRUSHED!", "The loyal crew found every traitor (%s)." % _traitor_names())
	elif crew_left <= traitors_left:
		_finish("THE TRAITORS TAKE THE SHIP!", "Too few loyal hands left. The traitor%s: %s." % ["s were" if traitors_left > 1 else " was", _traitor_names()])


# --- Stations ---------------------------------------------------------------

func _operate_station(s: Sailor, mv: Vector2, delta: float) -> void:
	var st: Dictionary = stations[s.station]
	s.pos = st["pos"] + st["stand"]
	# Head movement at a station: the right stick always works, and left/right
	# does too wherever the job itself doesn't need it (everything but the helm).
	var look := _look(s.device)
	if _parrot_on(s):
		look = -look
	var pan := look.x * LOOK_SPEED
	if s.station != "helm":
		pan += mv.x * TURN_SPEED * 0.8
	var reach := 2.6 if s.station == "lookout" else 1.25
	s.look_off = clamp(s.look_off + pan * delta, -reach, reach)
	var rest := {"sails": 0.5, "lookout": -0.16, "pump": -0.08, "helm": 0.04}
	if look.y != 0.0:
		s.pitch = clamp(s.pitch - look.y * 1.8 * delta, -1.2, 1.1)
	elif not _twin_stick(s.device):
		s.pitch = lerpf(s.pitch, rest.get(s.station, -0.04), clamp(delta * 4.0, 0.0, 1.0))
	s.yaw = st["yaw"]
	s.face = Vector2(cos(s.yaw), sin(s.yaw))
	match s.station:
		"sails":
			trim = clamp(trim - mv.y * 0.55 * delta, 0.0, 1.0)
		"pump":
			if _pressed(s.device, "act"):
				water = max(0.0, water - PUMP_AMOUNT)
				s.n_pumps += 1
				sfx.play("pump", -6.0)
				_effect("pump", st["pos"], 0.25)
		"cannon_top", "cannon_bot":
			if _down(s.device, "act"):
				st["charge"] = min(1.0, st["charge"] + delta * 1.6)
			elif _released(s.device, "act"):
				if st["charge"] >= 0.5:
					if _fire_cannon(s.station):
						s.n_hits += 1
						platform.add_stat("tentacles")
					_rumble(s.device, 0.3, 0.7, 0.25)
				st["charge"] = 0.0


func _update_stations(delta: float) -> void:
	for k in stations:
		var st: Dictionary = stations[k]
		if st["fix"] > 0:
			st["fix"] = max(0.0, st["fix"] - delta)


func _station_manned(k: String) -> bool:
	return stations[k]["manned"] >= 0


func _fire_cannon(k: String) -> bool:
	var side := -1 if k == "cannon_top" else 1
	var origin: Vector2 = stations[k]["pos"] + Vector2(0, side * 26)
	stats["shots"] += 1
	stations[k]["fired"] = t
	shake = max(shake, 3.0)
	sfx.play("boom", -2.0)
	var target = null
	var best := 99999.0
	for tn in tentacles:
		if tn["side"] == side:
			var d: float = abs(tn["x"] - origin.x)
			if d < best:
				best = d
				target = tn
	if target != null:
		var hit := Vector2(target["x"], SHIP_CY + side * (HULL_HALF + 60))
		_effect("shot", origin, 0.25, hit)
		_effect("boom", hit, 0.5)
		tentacles.erase(target)
		_float_text(hit, "BOOM!", Color("ffd166"))
		sfx.play("splash", -2.0, 0.8)
		return true
	else:
		_effect("shot", origin, 0.25, origin + Vector2(randf_range(-60, 60), side * 260))
		_float_text(origin + Vector2(0, side * 40), "splash...", Color("bde0fe"))
		return false


# --- Ship, rocks, leaks -----------------------------------------------------

func _update_ship(delta: float) -> void:
	var steer := 0.0
	if _station_manned("helm"):
		var helmsman: Sailor = sailors[stations["helm"]["manned"]]
		steer = _move(helmsman.device).x * (-1.0 if _parrot_on(helmsman) else 1.0)
	else:
		steer = sin(t * 0.37) * 0.25  # unmanned helm: the ship drifts
	ship_vy = lerpf(ship_vy, steer * 180.0, clamp(delta * 3.0, 0.0, 1.0))
	ship_y += ship_vy * delta

	var sail_match: float = 1.0 - clamp(abs(trim - wind) / 0.45, 0.0, 1.0)
	if not _station_manned("sails"):
		sail_match *= 0.85
	speed = (0.3 + 0.7 * sail_match) * max(0.3, 1.0 - 0.15 * tentacles.size())
	distance += speed * DIST_RATE * delta
	wave_scroll += (60.0 + 150.0 * speed) * delta


func _update_rocks(delta: float) -> void:
	rock_timer -= delta
	if rock_timer <= 0:
		rock_timer = randf_range(0.8, 1.5) if event == "reef" else randf_range(3.2, 5.0)
		rock_timer *= (1.0 - 0.3 * _heat()) / _crew_factor()
		var r := randf_range(22, 42)
		if route == "north":
			r *= 1.35
		rocks.append({"x": ROCK_SPAWN_X, "wy": ship_y + randf_range(-240, 240), "r": r, "seed": randf(), "ice": route == "north"})
	var scroll := 60.0 + 150.0 * speed
	for rock in rocks.duplicate():
		rock["x"] -= scroll * delta
		var sy: float = rock["wy"] - ship_y + SHIP_CY
		var rx: float = rock["x"]
		if rx < -900:
			rocks.erase(rock)
			continue
		var half := HULL_HALF
		if rx > BOW_BASE_X:
			half = HULL_HALF * (BOW_TIP_X - rx) / (BOW_TIP_X - BOW_BASE_X)
		if rx - rock["r"] < BOW_TIP_X and rx + rock["r"] > STERN_X and abs(sy - SHIP_CY) < half + rock["r"] * 0.6:
			rocks.erase(rock)
			stats["rocks_hit"] += 1
			water = min(100.0, water + 6.0)
			shake = 12.0
			_effect("boom", Vector2(clamp(rx, STERN_X, BOW_TIP_X), sy), 0.6)
			sfx.play("crunch", 2.0)
			_rumble_all(1.0, 1.0, 0.45)
			_say("CRUNCH! We hit an iceberg!" if rock.get("ice", false) else "CRUNCH! We hit a rock!")
			var near_x: float = clamp(rx, STERN_X + 40, BOW_BASE_X - 20)
			for i in 2:
				_add_leak(Vector2(near_x + randf_range(-90, 20), SHIP_CY + clamp(sy - SHIP_CY, -90, 90) + randf_range(-30, 30)))


func _add_leak(p: Vector2) -> void:
	sfx.play("splash", -8.0, 1.4)
	leaks.append({"pos": _clamp_deck(p), "patch": 0.0, "age": 0.0})
	_effect("spray", _clamp_deck(p), 0.6)


func _update_leaks(delta: float) -> void:
	for l in leaks:
		l["age"] += delta
		l["patch"] = max(0.0, l["patch"] - delta)
	water = min(100.0, water + leaks.size() * LEAK_WATER_RATE * DIFFICULTIES[difficulty]["leak"] * delta)


func _update_tentacles(delta: float) -> void:
	for tn in tentacles:
		tn["slam"] -= delta
		tn["phase"] += delta
		if tn["slam"] <= 0:
			tn["slam"] = randf_range(4.5, 6.5)
			var p := Vector2(tn["x"] + randf_range(-20, 20), SHIP_CY + tn["side"] * (HULL_HALF - 40))
			_add_leak(p)
			shake = max(shake, 7.0)
			_effect("boom", p, 0.35)
			sfx.play("crunch", -3.0, 0.8)
			for s in sailors:
				if s.alive and s.station == "" and s.pos.distance_to(p) < 60:
					s.vel += (s.pos - p).normalized() * 420.0
					s.stun = 0.4


func _spawn_tentacle() -> void:
	var side := -1 if randf() < 0.5 else 1
	tentacles.append({"side": side, "x": randf_range(170, 860), "slam": randf_range(2.5, 4.5), "phase": randf() * TAU})


# --- Parrot -----------------------------------------------------------------

func _spawn_parrot() -> void:
	var target := _random_alive()
	if target == null:
		return
	parrot = {"pos": Vector2(-40, 120), "target": target.idx, "state": "fly", "perch_t": 0.0, "squawk_t": 1.0, "text": "", "text_t": 0.0}


func _random_alive(exclude: int = -1) -> Sailor:
	var pool: Array = []
	for s in sailors:
		if s.alive and s.idx != exclude:
			pool.append(s)
	if pool.is_empty():
		return null
	return pool[randi() % pool.size()]


func _parrot_on(s: Sailor) -> bool:
	return not parrot.is_empty() and parrot["state"] == "perch" and parrot["target"] == s.idx


func _parrot_leave() -> void:
	if parrot.is_empty():
		return
	parrot["state"] = "leave"
	sfx.play("squawk", 0.0, 1.3)
	parrot["text"] = "BRAWK! FINE!"
	parrot["text_t"] = 1.5


func _try_shoo(s: Sailor) -> bool:
	if parrot.is_empty() or parrot["state"] == "leave":
		return false
	if parrot["target"] == s.idx and parrot["state"] == "perch":
		return false  # can't shoo it off your own head, get a friend
	if s.pos.distance_to(parrot["pos"]) < 55:
		_parrot_leave()
		_say("P%d shoos the parrot away!" % (s.idx + 1))
		platform.unlock("PARROT_SHOO")
		return true
	return false


func _update_parrot(delta: float) -> void:
	if parrot.is_empty():
		return
	parrot["text_t"] = max(0.0, parrot["text_t"] - delta)
	var target: Sailor = sailors[parrot["target"]] if parrot["target"] < sailors.size() else null
	match parrot["state"]:
		"fly":
			if target == null or not target.alive:
				var nt := _random_alive()
				if nt == null:
					parrot = {}
					return
				parrot["target"] = nt.idx
				return
			var goal := target.pos + Vector2(0, -24)
			var p: Vector2 = parrot["pos"]
			p = p.move_toward(goal, 280.0 * delta) + Vector2(0, sin(t * 9.0) * 1.5)
			parrot["pos"] = p
			if p.distance_to(goal) < 6:
				parrot["state"] = "perch"
				parrot["perch_t"] = 9.0
				_float_text(target.pos + Vector2(0, -50), "CONTROLS SCRAMBLED!", Color("e9ff70"))
				sfx.play("squawk")
		"perch":
			parrot["pos"] = target.pos + Vector2(0, -24)
			parrot["perch_t"] -= delta
			parrot["squawk_t"] -= delta
			if parrot["squawk_t"] <= 0:
				parrot["squawk_t"] = randf_range(2.0, 3.2)
				var lines: Array = PARROT_LINES.duplicate()
				if mode == "mutiny":
					lines.append_array(PARROT_MUTINY_LINES)
				parrot["text"] = lines[randi() % lines.size()]
				parrot["text_t"] = 2.0
				sfx.play("squawk", -3.0)
			if parrot["perch_t"] <= 0:
				var nt2 := _random_alive(target.idx)
				if nt2 != null:
					parrot["target"] = nt2.idx
					parrot["state"] = "fly"
					parrot["text"] = "HIC! NEW FRIEND!"
					parrot["text_t"] = 1.5
		"leave":
			var p2: Vector2 = parrot["pos"]
			parrot["pos"] = p2 + Vector2(-300, -220) * delta
			if p2.y < -60:
				parrot = {}


# --- Effects ----------------------------------------------------------------

func _effect(kind: String, pos: Vector2, life: float, to: Vector2 = Vector2.ZERO) -> void:
	effects.append({"kind": kind, "pos": pos, "to": to, "life": life, "t": 0.0, "text": "", "color": Color.WHITE})


func _float_text(pos: Vector2, text: String, color: Color) -> void:
	effects.append({"kind": "text", "pos": pos, "to": Vector2.ZERO, "life": 1.4, "t": 0.0, "text": text, "color": color})


func _tick_effects(delta: float) -> void:
	for e in effects.duplicate():
		e["t"] += delta
		if e["t"] >= e["life"]:
			effects.erase(e)


func _say(msg: String) -> void:
	banner = msg
	banner_time = 3.0


# ============================================================================
# Geometry shared with the renderer
# ============================================================================

func _hull_points(grow: float = 0.0) -> PackedVector2Array:
	var top := SHIP_CY - HULL_HALF - grow
	var bot := SHIP_CY + HULL_HALF + grow
	return PackedVector2Array([
		Vector2(STERN_X - grow, top + 18), Vector2(STERN_X + 18 - grow, top),
		Vector2(BOW_BASE_X, top), Vector2(BOW_TIP_X + grow * 1.5, SHIP_CY),
		Vector2(BOW_BASE_X, bot), Vector2(STERN_X + 18 - grow, bot),
		Vector2(STERN_X - grow, bot - 18),
	])


func _device_label(id: String) -> String:
	if id.begins_with("kb"):
		return KB_SCHEMES[int(id.substr(2))]["name"]
	return "Gamepad %d" % (int(id.substr(3)) + 1) if id.begins_with("pad") else id


# ============================================================================
# Rumble, tips, awards
# ============================================================================

func _rumble(device: String, weak: float, strong: float, secs: float) -> void:
	if device.begins_with("pad"):
		Input.start_joy_vibration(int(device.substr(3)), weak, strong, secs)


func _rumble_all(weak: float, strong: float, secs: float) -> void:
	for s in sailors:
		if s.alive:
			_rumble(s.device, weak, strong, secs)


const TIPS := [
	"Every pane is one sailor's eyes. Walk up to a station and press ACT to take it.",
	"Only the LOOKOUT, up in the crow's nest, sees over the fog. Call out the rocks!",
	"Only the SAILS can read the wind. Match the gold mark to the blue one.",
	"Leaks fill the ship. Hold ACT on a hole to patch it, mash ACT at the PUMP.",
]


## Starts the guided training voyage with whoever has joined.
func start_tour() -> void:
	if sailors.is_empty():
		_say("Join with ACT first, then start the training voyage.")
		return
	if touring:
		_end_tour(false)
	_pre_tour = {"mode": mode, "route": route, "difficulty": difficulty}
	mode = "chaos"
	route = "home"
	difficulty = "calm"
	start_game()
	touring = true
	tour = preload("res://scripts/tour.gd").new(self)
	tour.begin()
	wind = 0.5
	wind_target = 0.5
	banner_time = 0.0


## Called by the tour when its last step is done.
func _finish_tour() -> void:
	_end_tour(true)
	_finish("TRAINING COMPLETE!", "You know the ropes. Now find a crew and sail for real.")


## Restores the lobby choices. Finishing or skipping both count: we never force it twice.
func _end_tour(completed: bool) -> void:
	touring = false
	tour = null
	if not _pre_tour.is_empty():
		mode = _pre_tour["mode"]
		route = _pre_tour["route"]
		difficulty = _pre_tour["difficulty"]
		goal = DIFFICULTIES[difficulty]["goal"]
		_pre_tour = {}
	if completed:
		tips_shown = true  # the tour already covered them
	settings["tour_done"] = true
	_save_settings()


## A few gentle tips during the first voyage of a session.
func _update_tips(delta: float) -> void:
	if tips_shown or tip_step >= TIPS.size():
		return
	tip_timer -= delta
	if tip_timer <= 0:
		_say(TIPS[tip_step])
		tip_step += 1
		tip_timer = 4.0
		if tip_step >= TIPS.size():
			tips_shown = true


func _compute_awards() -> void:
	awards = []
	if sailors.size() < 2:
		return
	var defs := [
		{"field": "n_patched", "title": "Duct Tape Legend", "why": "%d leaks patched", "min": 1, "color": Color("59cd90")},
		{"field": "n_doused", "title": "Firefighter", "why": "%d fires put out", "min": 1, "color": Color("ff9f43")},
		{"field": "n_pumps", "title": "Bilge Rat", "why": "%d pump strokes", "min": 5, "color": Color("3fa7d6")},
		{"field": "n_hits", "title": "Kraken's Nightmare", "why": "%d tentacles blasted", "min": 1, "color": Color("ffd166")},
		{"field": "n_shoves", "title": "Professional Shover", "why": "%d crewmates shoved", "min": 2, "color": Color("ff9f43")},
		{"field": "helm_time", "title": "Iron Grip", "why": "%d seconds at the helm", "min": 15, "color": Color("c9a227")},
		{"field": "lookout_time", "title": "Eagle Eye", "why": "%d seconds on lookout", "min": 15, "color": Color("8ecae6")},
		{"field": "parrot_time", "title": "Favorite Perch", "why": "wore the parrot for %d seconds", "min": 4, "color": Color("e63946")},
	]
	if mode == "mutiny":
		defs.append({"field": "n_sabotage", "title": "Master Saboteur", "why": "%d acts of sabotage", "min": 1, "color": Color("ff5a5f")})
	var scored := []
	for d in defs:
		var best = null
		var best_v := 0.0
		for s in sailors:
			var v: float = float(s.get(d["field"]))
			if v > best_v:
				best_v = v
				best = s
		if best != null and best_v >= d["min"]:
			scored.append({"title": d["title"], "why": d["why"] % int(best_v), "who": best.idx, "color": d["color"], "score": best_v / max(1.0, d["min"])})
	scored.sort_custom(func(a, b): return a["score"] > b["score"])
	awards = scored.slice(0, 5)


# ============================================================================
# Settings (persisted to user://settings.cfg)
# ============================================================================

const SETTINGS_ITEMS := [
	{"key": "master", "label": "Master volume"},
	{"key": "music", "label": "Shanty volume"},
	{"key": "shake", "label": "Screen shake"},
	{"key": "fx", "label": "Film effects (grain, vignette, bloom)"},
	{"key": "shadows", "label": "Sun shadows (turn off on slow machines)"},
	{"key": "fullscreen", "label": "Fullscreen (F11)"},
	{"key": "@tour", "label": "Training voyage (learn how to play)"},
	{"key": "@invite", "label": "Invite friends (Steam Remote Play Together)"},
	{"key": "@achievements", "label": "Achievements"},
	{"key": "@quit", "label": "Quit to desktop"},
]


func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		return
	for k in settings.keys():
		settings[k] = cfg.get_value("settings", k, settings[k])


func _save_settings() -> void:
	var cfg := ConfigFile.new()
	for k in settings.keys():
		cfg.set_value("settings", k, settings[k])
	cfg.save(SETTINGS_PATH)


func _apply_settings() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(max(0.0001, settings["master"] / 10.0)))
	sfx.set_music_volume(settings["music"] / 10.0)
	if view:
		view.post_rect.visible = settings["fx"]
		view.world.set_shadows(settings["shadows"])
	if DisplayServer.get_name() != "headless":
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if settings["fullscreen"] else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != want:
			DisplayServer.window_set_mode(want)


## Any device can drive the menu: stick/arrows up-down to pick, left-right to change.
func _update_settings_menu() -> void:
	var mv := Vector2.ZERO
	for id in cur.keys():
		var m: Vector2 = cur[id]["move"]
		if m.length() > mv.length():
			mv = m
	var step := Vector2(round(mv.x), round(mv.y))
	var edge := step != menu_prev
	menu_prev = step
	if edge and step.y != 0:
		settings_idx = wrapi(settings_idx + int(step.y), 0, SETTINGS_ITEMS.size())
		sfx.play("patch", -12.0, 1.5)
	if achievements_open:
		if edge and step != Vector2.ZERO or _any_pressed("act") or _sys_pressed("menu") or _sys_pressed("back") or _sys_pressed("start"):
			achievements_open = false
		return
	var key: String = SETTINGS_ITEMS[settings_idx]["key"]
	if key.begins_with("@"):
		if (edge and step.x > 0) or _any_pressed("act"):
			_settings_action(key)
	elif edge and step.x != 0:
		var k := key
		if settings[k] is bool:
			settings[k] = not settings[k]
		else:
			settings[k] = clampi(int(settings[k]) + int(step.x), 0, 10)
		_apply_settings()
		sfx.play("bell", -12.0, 1.2)
	if _sys_pressed("menu") or _sys_pressed("back") or _sys_pressed("start"):
		settings_open = false
		_save_settings()


## Short label for a device's ACT / SPECIAL buttons, for on-screen prompts.
func button_name(device: String, which: String) -> String:
	if device.begins_with("kb"):
		var key: int = KB_SCHEMES[int(device.substr(2))][which]
		var labels := {KEY_PERIOD: ".", KEY_SLASH: "/", KEY_KP_9: "Num9", KEY_KP_7: "Num7"}
		if labels.has(key):
			return labels[key]
		var mapped: int = KEY_NONE
		if DisplayServer.get_name() != "headless":
			mapped = DisplayServer.keyboard_get_keycode_from_physical(key)
		return OS.get_keycode_string(mapped if mapped != KEY_NONE else key)
	if device.begins_with("pad"):
		return "A" if which == "act" else "B"
	return which.to_upper()


## What pressing ACT would do right now for this sailor (for prompts).
func act_hint(s: Sailor) -> String:
	if s.station != "":
		return ""
	var st := _nearest_station(s.pos)
	if st != "":
		if _station_burning(st):
			pass
		elif stations[st]["jam"] > 0:
			return "hold %s: unjam" % button_name(s.device, "act")
		if stations[st]["manned"] == -1:
			return "%s: take %s" % [button_name(s.device, "act"), STATION_INFO[st]["label"]]
	if _nearest_fire(s.pos, FIRE_DOUSE_RADIUS) != null:
		return "hold %s: douse fire" % button_name(s.device, "act")
	if _nearest_leak(s.pos, 34.0) != null:
		return "hold %s: patch" % button_name(s.device, "act")
	if not parrot.is_empty() and parrot["state"] != "leave" and not _parrot_on(s) and s.pos.distance_to(parrot["pos"]) < 55:
		return "%s: shoo parrot" % button_name(s.device, "act")
	return ""


# ============================================================================
# Fire (Home Waters storms): lightning sets the deck alight
# ============================================================================

## Called by the renderer when lightning strikes during a storm.
func lightning_strike() -> void:
	if route != "home" or phase != Phase.VOYAGE or randf() > 0.55:
		return
	var p := _clamp_deck(Vector2(randf_range(STERN_X + 60, BOW_BASE_X - 20), SHIP_CY + randf_range(-100, 100)))
	_ignite(p)
	_say("LIGHTNING STRIKE! THE DECK IS ON FIRE!")
	shake = max(shake, 9.0)
	_rumble_all(0.8, 0.9, 0.4)


func _ignite(p: Vector2) -> void:
	if fires.size() >= 7:
		return
	fires.append({"pos": _clamp_deck(p), "size": 0.35, "spread": randf_range(6.0, 9.0), "burn": 8.0, "douse": 0.0, "seed": randf()})
	sfx.play("boom", -8.0, 1.6)


func _nearest_fire(p: Vector2, radius: float):
	var best = null
	var best_d := radius
	for f in fires:
		var d: float = p.distance_to(f["pos"])
		if d < best_d:
			best_d = d
			best = f
	return best


func _station_burning(k: String) -> bool:
	return _nearest_fire(stations[k]["pos"], 56.0) != null


func _update_fires(delta: float) -> void:
	# A flooded deck slowly puts fires out on its own: the one silver lining.
	var flood_douse: float = clamp((water - 35.0) / 40.0, 0.0, 1.0) * 0.12
	for f in fires.duplicate():
		f["douse"] = max(0.0, f["douse"] - delta)
		if f["douse"] <= 0.0:
			f["size"] = min(1.0, f["size"] + delta * 0.09)
		f["size"] -= flood_douse * delta
		if f["size"] <= 0.0:
			fires.erase(f)
			continue
		if f["size"] >= 1.0:
			f["spread"] -= delta
			if f["spread"] <= 0:
				f["spread"] = randf_range(6.0, 9.0)
				_ignite(f["pos"] + Vector2(randf_range(-70, 70), randf_range(-50, 50)))
			f["burn"] -= delta
			if f["burn"] <= 0:
				f["burn"] = randf_range(9.0, 12.0)
				_add_leak(f["pos"] + Vector2(randf_range(-12, 12), randf_range(-12, 12)))
				_float_text(f["pos"], "BURNED THROUGH!", Color("ff9f43"))
	# Burning stations throw their crew off.
	for k in stations:
		var m: int = stations[k]["manned"]
		if m >= 0 and _station_burning(k):
			_leave_station(sailors[m])
			_float_text(stations[k]["pos"], "TOO HOT!", Color("ff9f43"))
	# Sailors standing in big flames get pushed back.
	for s in sailors:
		if not s.alive or s.station != "":
			continue
		for f in fires:
			var d: float = s.pos.distance_to(f["pos"])
			if d < 14.0 * f["size"] and f["size"] > 0.6:
				s.vel += (s.pos - f["pos"]).normalized() * 200.0


func _any_pressed(button: String) -> bool:
	for id in cur.keys():
		if _pressed(id, button):
			return true
	return false


func _settings_action(key: String) -> void:
	match key:
		"@tour":
			settings_open = false
			_save_settings()
			if phase != Phase.LOBBY:
				_go_lobby()
			start_tour()
		"@invite":
			if platform.invite_remote_play():
				sfx.play("bell", -6.0, 1.2)
			else:
				_say("Remote Play Together needs the Steam version of the game.")
		"@achievements":
			achievements_open = true
		"@quit":
			if OS.has_feature("web"):
				_say("Close the browser tab to quit.")
			else:
				_save_settings()
				get_tree().quit()


## Steam Deck / console etiquette: if a playing gamepad disconnects, pause.
func _on_joy_connection(device: int, connected: bool) -> void:
	if connected or phase != Phase.VOYAGE:
		return
	for s in sailors:
		if s.alive and s.device == "pad%d" % device:
			paused = true
			_say("P%d's controller disconnected. Reconnect it, then press Start." % (s.idx + 1))
			return


func _on_achievement(_id: String, title: String) -> void:
	toasts.append({"title": title, "t": 0.0})
	sfx.play("bell", -4.0, 1.5)


func _award_achievements(title: String) -> void:
	if title.begins_with("LAND HO"):
		platform.unlock("FIRST_PORT")
		if difficulty == "hurricane":
			platform.unlock("HURRICANE_PORT")
		if route == "north":
			platform.unlock("NORTH_PORT")
		if max_water <= 20.0:
			platform.unlock("WATERTIGHT")
		if water > 90.0:
			platform.unlock("CLOSE_CALL")
	elif title.contains("SANK") or title.begins_with("THE SEA WINS"):
		platform.unlock("FIRST_SINK")
	if title == "MUTINY CRUSHED!":
		platform.unlock("MUTINY_CRUSHED")
	if mode == "mutiny" and (title.begins_with("THE TRAITORS") or title.begins_with("THE SEA WINS")):
		platform.unlock("MUTINY_WON")
