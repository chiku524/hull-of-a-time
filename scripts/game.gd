extends Node2D
## Ship Happens: prototype of the "Chaos Crew" core loop plus "Mutiny Mode".
##
## Everything (ship, sea, sailors, kraken, parrot) is drawn procedurally in
## _draw(), so the prototype ships with zero external art assets.
## Input is polled per device so up to 8 local players can share one screen:
## 4 keyboard layouts + up to 8 gamepads, join-in from the lobby.

enum Phase { LOBBY, REVEAL, VOYAGE, END }

# --- Layout -----------------------------------------------------------------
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

const PLAYER_COLORS := [
	Color("ff5a5f"), Color("3fa7d6"), Color("fac05e"), Color("59cd90"),
	Color("ee6eb5"), Color("9d79f2"), Color("ff9f43"), Color("e8e8e8"),
]

const KB_SCHEMES := [
	{"name": "WASD  act E  special Q", "up": KEY_W, "down": KEY_S, "left": KEY_A, "right": KEY_D, "act": KEY_E, "spc": KEY_Q},
	{"name": "IJKL  act O  special U", "up": KEY_I, "down": KEY_K, "left": KEY_J, "right": KEY_L, "act": KEY_O, "spc": KEY_U},
	{"name": "Arrows  act .  special /", "up": KEY_UP, "down": KEY_DOWN, "left": KEY_LEFT, "right": KEY_RIGHT, "act": KEY_PERIOD, "spc": KEY_SLASH},
	{"name": "Numpad 8456  act 9  special 7", "up": KEY_KP_8, "down": KEY_KP_5, "left": KEY_KP_4, "right": KEY_KP_6, "act": KEY_KP_9, "spc": KEY_KP_7},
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

const STATION_INFO := {
	"helm": {"label": "HELM", "hint": "stick up/down: steer"},
	"pump": {"label": "PUMP", "hint": "mash ACT: pump water"},
	"cannon_top": {"label": "PORT CANNON", "hint": "hold+release ACT: fire"},
	"sails": {"label": "SAILS", "hint": "stick up/down: trim to wind"},
	"cannon_bot": {"label": "STARBOARD CANNON", "hint": "hold+release ACT: fire"},
	"lookout": {"label": "LOOKOUT", "hint": "you see what's coming"},
}


class Sailor:
	var idx := 0
	var device := ""
	var color := Color.WHITE
	var pos := Vector2.ZERO
	var vel := Vector2.ZERO
	var face := Vector2.RIGHT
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


# --- State ------------------------------------------------------------------
var font: Font
var shake_off := Vector2.ZERO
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
	font = ThemeDB.fallback_font
	randomize()
	_reset_stations()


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
		if Input.is_joy_button_pressed(j, JOY_BUTTON_DPAD_LEFT): mv.x = -1
		if Input.is_joy_button_pressed(j, JOY_BUTTON_DPAD_RIGHT): mv.x = 1
		if Input.is_joy_button_pressed(j, JOY_BUTTON_DPAD_UP): mv.y = -1
		if Input.is_joy_button_pressed(j, JOY_BUTTON_DPAD_DOWN): mv.y = 1
		act = Input.is_joy_button_pressed(j, JOY_BUTTON_A)
		spc = Input.is_joy_button_pressed(j, JOY_BUTTON_B) or Input.is_joy_button_pressed(j, JOY_BUTTON_X)
	if mv.length() > 1.0:
		mv = mv.normalized()
	return {"move": mv, "act": act, "spc": spc}


func _poll_input() -> void:
	prev = cur
	cur = {}
	for id in _device_ids():
		cur[id] = _read_device(id)
	sys_prev = sys_cur
	var start := Input.is_physical_key_pressed(KEY_SPACE) or Input.is_physical_key_pressed(KEY_ENTER)
	var mode_btn := Input.is_physical_key_pressed(KEY_TAB)
	var back := Input.is_physical_key_pressed(KEY_ESCAPE)
	for j in Input.get_connected_joypads():
		start = start or Input.is_joy_button_pressed(j, JOY_BUTTON_START)
		mode_btn = mode_btn or Input.is_joy_button_pressed(j, JOY_BUTTON_BACK)
	sys_cur = {"start": start, "mode": mode_btn, "back": back}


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


# ============================================================================
# Main loop
# ============================================================================

func _process(delta: float) -> void:
	delta = min(delta, 0.05)
	t += delta
	_poll_input()
	match phase:
		Phase.LOBBY:
			_update_lobby()
		Phase.REVEAL:
			_update_reveal(delta)
		Phase.VOYAGE:
			_update_voyage(delta)
		Phase.END:
			_update_end(delta)
	queue_redraw()


func _update_lobby() -> void:
	for id in cur.keys():
		var taken := _sailor_by_device(id)
		if _pressed(id, "act") and taken == null and sailors.size() < 8:
			var s := Sailor.new()
			s.device = id
			sailors.append(s)
			_reindex()
		elif _pressed(id, "spc") and taken != null:
			sailors.erase(taken)
			_reindex()
	if _sys_pressed("mode"):
		mode = "mutiny" if mode == "chaos" else "chaos"
	if _sys_pressed("start") and sailors.size() >= 1:
		start_game()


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
	if _sys_pressed("start") or _sys_pressed("back"):
		phase = Phase.LOBBY


func _sailor_by_device(id: String) -> Sailor:
	for s in sailors:
		if s.device == id:
			return s
	return null


func _reindex() -> void:
	for i in sailors.size():
		sailors[i].idx = i
		sailors[i].color = PLAYER_COLORS[i]


func _reset_stations() -> void:
	stations = {
		"helm": {"pos": Vector2(150, SHIP_CY)},
		"pump": {"pos": Vector2(300, SHIP_CY + 80)},
		"cannon_top": {"pos": Vector2(440, SHIP_CY - 112)},
		"sails": {"pos": Vector2(530, SHIP_CY)},
		"cannon_bot": {"pos": Vector2(620, SHIP_CY + 112)},
		"lookout": {"pos": Vector2(905, SHIP_CY)},
	}
	for k in stations:
		stations[k]["manned"] = -1
		stations[k]["jam"] = 0.0
		stations[k]["fix"] = 0.0
		stations[k]["charge"] = 0.0


func start_game() -> void:
	_reset_stations()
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
	kraken_warn = 0.0
	event = ""
	event_time = 0.0
	next_event = 14.0
	last_event = ""
	parrot = {}
	effects.clear()
	shake = 0.0
	stats = {"time": 0.0, "patched": 0, "rocks_hit": 0, "shots": 0, "overboard": 0}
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
		var col := s.idx % 4
		var row := s.idx / 4
		s.pos = Vector2(260 + col * 130, SHIP_CY - 40 + row * 80)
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


# ============================================================================
# Voyage
# ============================================================================

func _update_voyage(delta: float) -> void:
	stats["time"] += delta
	if _sys_pressed("back"):
		phase = Phase.LOBBY
		return
	_update_wind(delta)
	_update_events(delta)
	for s in sailors:
		if s.alive:
			_update_sailor(s, delta)
	_update_stations(delta)
	_update_ship(delta)
	_update_rocks(delta)
	_update_leaks(delta)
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
	elif distance >= GOAL_DIST:
		var sub2 := "Made port in %.0f seconds with %d rocks to the face." % [stats["time"], stats["rocks_hit"]]
		if mode == "mutiny":
			sub2 = "The traitor%s %s. " % ["s were" if _traitor_names().contains(",") else " was", _traitor_names()] + sub2
		_finish("LAND HO! YOU MADE IT. SOMEHOW.", sub2)


func _finish(title: String, sub: String) -> void:
	end_title = title
	end_sub = sub
	phase = Phase.END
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
			_say("A STORM ROLLS IN! Sails, watch the wind!")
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
			_say("Rocky waters! Lookout, eyes ahead!")


func _end_event(msg: String) -> void:
	event = ""
	next_event = randf_range(14.0, 22.0)
	if msg != "":
		_say(msg)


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
	var mv := _move(s.device)
	if _parrot_on(s):
		mv = -mv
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

	# Walking.
	var slow := 0.65 if water > 55.0 else 1.0
	if mv != Vector2.ZERO:
		s.face = mv.normalized()
	s.pos = _clamp_deck(s.pos + mv * WALK_SPEED * slow * delta)

	if _pressed(s.device, "act"):
		var st := _nearest_station(s.pos)
		if st != "" and stations[st]["manned"] == -1 and stations[st]["jam"] <= 0:
			_take_station(s, st)
			return
		if _try_shoo(s):
			return
	if _down(s.device, "act"):
		s.act_hold += delta
		var leak = _nearest_leak(s.pos, 34.0)
		if leak != null:
			leak["patch"] += delta * 2.0  # decays at 1x, so net 1x
			if leak["patch"] >= PATCH_TIME:
				leaks.erase(leak)
				stats["patched"] += 1
				_float_text(leak["pos"], "PATCHED!", Color("caffbf"))
		else:
			var st2 := _nearest_station(s.pos)
			if st2 != "" and stations[st2]["jam"] > 0:
				stations[st2]["fix"] += delta * 2.0
				if stations[st2]["fix"] >= UNJAM_TIME:
					stations[st2]["jam"] = 0.0
					stations[st2]["fix"] = 0.0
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


func _nearest_sailor(s: Sailor, radius: float) -> Sailor:
	var best: Sailor = null
	var best_d := radius
	for o in sailors:
		if o == s or not o.alive:
			continue
		var d := s.pos.distance_to(o.pos)
		if d < best_d:
			best_d = d
			best = o
	return best


func _take_station(s: Sailor, st: String) -> void:
	s.station = st
	stations[st]["manned"] = s.idx
	stations[st]["charge"] = 0.0
	s.pos = stations[st]["pos"]


func _leave_station(s: Sailor) -> void:
	if s.station == "":
		return
	stations[s.station]["manned"] = -1
	var away: Vector2 = (Vector2(530, SHIP_CY) - s.pos)
	s.pos = _clamp_deck(s.pos + away.normalized() * 30.0) if away.length() > 1 else s.pos + Vector2(0, 30)
	s.station = ""


func _tap_special(s: Sailor) -> void:
	var o := _nearest_sailor(s, 70.0)
	if o == null:
		return
	if mode == "mutiny":
		s.accuse = -1 if s.accuse == o.idx else o.idx
		if s.accuse >= 0:
			_float_text(s.pos + Vector2(0, -40), "P%d accuses P%d!" % [s.idx + 1, o.idx + 1], s.color)
		_check_votes()
	elif s.shove_cd <= 0:
		s.shove_cd = 1.0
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
	var st := s.station if s.station != "" else _nearest_station(s.pos)
	if st != "":
		stations[st]["jam"] = 1.0
		stations[st]["fix"] = 0.0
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
	if target.traitor:
		_say("P%d walks the plank... and WAS A TRAITOR!" % (target.idx + 1))
	else:
		_say("P%d walks the plank... and was loyal. Oops." % (target.idx + 1))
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
	s.pos = st["pos"]
	match s.station:
		"sails":
			trim = clamp(trim - mv.y * 0.55 * delta, 0.0, 1.0)
		"pump":
			if _pressed(s.device, "act"):
				water = max(0.0, water - PUMP_AMOUNT)
				_effect("pump", st["pos"], 0.25)
		"cannon_top", "cannon_bot":
			if _down(s.device, "act"):
				st["charge"] = min(1.0, st["charge"] + delta * 1.6)
			elif _released(s.device, "act"):
				if st["charge"] >= 0.5:
					_fire_cannon(s.station)
				st["charge"] = 0.0


func _update_stations(delta: float) -> void:
	for k in stations:
		var st: Dictionary = stations[k]
		if st["fix"] > 0:
			st["fix"] = max(0.0, st["fix"] - delta)


func _station_manned(k: String) -> bool:
	return stations[k]["manned"] >= 0


func _fire_cannon(k: String) -> void:
	var side := -1 if k == "cannon_top" else 1
	var origin: Vector2 = stations[k]["pos"] + Vector2(0, side * 26)
	stats["shots"] += 1
	shake = max(shake, 3.0)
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
	else:
		_effect("shot", origin, 0.25, origin + Vector2(randf_range(-60, 60), side * 260))
		_float_text(origin + Vector2(0, side * 40), "splash...", Color("bde0fe"))


# --- Ship, rocks, leaks -----------------------------------------------------

func _update_ship(delta: float) -> void:
	var steer := 0.0
	if _station_manned("helm"):
		var helmsman: Sailor = sailors[stations["helm"]["manned"]]
		steer = _move(helmsman.device).y * (-1.0 if _parrot_on(helmsman) else 1.0)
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
		var r := randf_range(22, 42)
		rocks.append({"x": W + 520.0, "wy": ship_y + randf_range(-240, 240), "r": r, "seed": randf()})
	var scroll := 60.0 + 150.0 * speed
	for rock in rocks.duplicate():
		rock["x"] -= scroll * delta
		var sy: float = rock["wy"] - ship_y + SHIP_CY
		var rx: float = rock["x"]
		if rx < -80:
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
			_say("CRUNCH! We hit a rock!")
			var near_x: float = clamp(rx, STERN_X + 40, BOW_BASE_X - 20)
			for i in 2:
				_add_leak(Vector2(near_x + randf_range(-90, 20), SHIP_CY + clamp(sy - SHIP_CY, -90, 90) + randf_range(-30, 30)))


func _add_leak(p: Vector2) -> void:
	leaks.append({"pos": _clamp_deck(p), "patch": 0.0, "age": 0.0})
	_effect("spray", _clamp_deck(p), 0.6)


func _update_leaks(delta: float) -> void:
	for l in leaks:
		l["age"] += delta
		l["patch"] = max(0.0, l["patch"] - delta)
	water = min(100.0, water + leaks.size() * LEAK_WATER_RATE * delta)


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
# Drawing
# ============================================================================

func _draw() -> void:
	shake_off = Vector2.ZERO
	if shake > 0:
		shake_off = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake
	draw_set_transform(shake_off)
	_draw_sea()
	if phase == Phase.LOBBY:
		draw_set_transform(Vector2(0, 250))
		_draw_ship()
		draw_set_transform(Vector2.ZERO)
		_draw_lobby()
		return
	_draw_kraken_warning()
	_draw_rocks()
	_draw_ship()
	_draw_tentacles()
	_draw_sailors()
	_draw_parrot()
	_draw_effects()
	_draw_fog()
	_draw_storm()
	draw_set_transform(Vector2.ZERO)
	_draw_station_panels()
	_draw_hud()
	if phase == Phase.REVEAL:
		_draw_reveal()
	elif phase == Phase.END:
		_draw_end()


func _txt(s: String, c: Vector2, size: int = 20, col: Color = Color.WHITE, outline: int = 5) -> void:
	var w := 1400.0
	var p := Vector2(c.x - w * 0.5, c.y)
	if outline > 0:
		draw_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_CENTER, w, size, outline, Color(0, 0, 0, 0.8))
	draw_string(font, p, s, HORIZONTAL_ALIGNMENT_CENTER, w, size, col)


func _draw_sea() -> void:
	var deep := Color("12355b")
	if event == "storm":
		deep = Color("0b1f33")
	draw_rect(Rect2(-40, -40, W + 80, H + 80), deep)
	var wave_col := Color(1, 1, 1, 0.08)
	for row in range(-1, 14):
		var y := fposmod(row * 60.0 - ship_y, 60.0 * 14.0) - 40.0
		for i in range(-1, 12):
			var x := fposmod(i * 130.0 + row * 47.0 - wave_scroll, 130.0 * 12.0) - 80.0
			draw_arc(Vector2(x, y), 18.0, PI * 1.15, PI * 1.85, 8, wave_col, 2.0)
	# Wake behind the stern.
	for i in 6:
		var a := 0.12 - i * 0.018
		draw_line(Vector2(STERN_X - 10 - i * 20, SHIP_CY - 40 - i * 10), Vector2(STERN_X - 30 - i * 20, SHIP_CY - 50 - i * 12), Color(1, 1, 1, a), 3.0)
		draw_line(Vector2(STERN_X - 10 - i * 20, SHIP_CY + 40 + i * 10), Vector2(STERN_X - 30 - i * 20, SHIP_CY + 50 + i * 12), Color(1, 1, 1, a), 3.0)


func _hull_points(grow: float = 0.0) -> PackedVector2Array:
	var top := SHIP_CY - HULL_HALF - grow
	var bot := SHIP_CY + HULL_HALF + grow
	return PackedVector2Array([
		Vector2(STERN_X - grow, top + 18), Vector2(STERN_X + 18 - grow, top),
		Vector2(BOW_BASE_X, top), Vector2(BOW_TIP_X + grow * 1.5, SHIP_CY),
		Vector2(BOW_BASE_X, bot), Vector2(STERN_X + 18 - grow, bot),
		Vector2(STERN_X - grow, bot - 18),
	])


func _draw_ship() -> void:
	var sink := water / 100.0
	draw_colored_polygon(_hull_points(14.0), Color("3b2412"))
	draw_colored_polygon(_hull_points(0.0), Color("9a6a3a").lerp(Color("4d6f85"), clamp((sink - 0.4) * 0.8, 0.0, 0.5)))
	# Planks.
	for i in range(1, 9):
		var y := SHIP_CY - HULL_HALF + i * (HULL_HALF * 2.0 / 9.0)
		var x_end := BOW_BASE_X + (BOW_TIP_X - BOW_BASE_X) * (1.0 - absf(y - SHIP_CY) / HULL_HALF)
		draw_line(Vector2(STERN_X + 6, y), Vector2(x_end - 6, y), Color(0, 0, 0, 0.18), 2.0)
	# Water sloshing on deck.
	if water > 1.0:
		var wcol := Color(0.25, 0.55, 0.85, 0.04 + sink * 0.32)
		draw_colored_polygon(_hull_points(-6.0), wcol)
		for i in 5:
			var wx := fposmod(t * 40.0 + i * 170.0, BOW_BASE_X - STERN_X) + STERN_X
			draw_arc(Vector2(wx, SHIP_CY + sin(t + i) * 70.0), 14.0 + sink * 10.0, 0, PI, 10, Color(1, 1, 1, 0.15 + sink * 0.2), 2.0)
	# Leaks.
	for l in leaks:
		var p: Vector2 = l["pos"]
		draw_circle(p, 13.0, Color("1a0f08"))
		draw_arc(p, 13.0 + fmod(l["age"] * 20.0, 10.0), 0, TAU, 16, Color(0.6, 0.85, 1.0, 0.6), 2.0)
		for k in 4:
			var ang: float = l["age"] * 3.0 + k * TAU / 4.0
			draw_circle(p + Vector2(cos(ang), sin(ang)) * 8.0, 2.5, Color("bde0fe"))
		if l["patch"] > 0:
			draw_arc(p, 20.0, -PI / 2, -PI / 2 + TAU * l["patch"] / PATCH_TIME, 24, Color("caffbf"), 4.0)
	_draw_stations()


func _draw_stations() -> void:
	for k in stations:
		var st: Dictionary = stations[k]
		var p: Vector2 = st["pos"]
		var manned: bool = st["manned"] >= 0
		draw_circle(p, STATION_RADIUS - 6, Color(0, 0, 0, 0.12))
		match k:
			"helm":
				var rot := ship_vy * 0.01 + t * 0.0
				draw_circle(p, 22, Color("5a3a1c"))
				draw_arc(p, 22, 0, TAU, 24, Color("2b1a0b"), 4.0)
				for i in 8:
					var a := rot + i * TAU / 8.0
					draw_line(p, p + Vector2(cos(a), sin(a)) * 30.0, Color("2b1a0b"), 3.0)
			"pump":
				draw_rect(Rect2(p - Vector2(16, 16), Vector2(32, 32)), Color("6b7b8c"))
				var pump_y := -10.0 if fmod(t, 0.5) < 0.25 and manned else 0.0
				draw_line(p, p + Vector2(26, -12 + pump_y), Color("2b2b2b"), 5.0)
			"cannon_top", "cannon_bot":
				var side := -1.0 if k == "cannon_top" else 1.0
				draw_rect(Rect2(p - Vector2(14, 12), Vector2(28, 24)), Color("3b2412"))
				draw_line(p, p + Vector2(0, side * 34), Color("2b2b2b"), 14.0)
				draw_circle(p, 10, Color("2b2b2b"))
				if st["charge"] > 0:
					draw_arc(p, 30, -PI / 2, -PI / 2 + TAU * st["charge"], 24, Color("ffd166") if st["charge"] >= 0.5 else Color("ff6b6b"), 4.0)
			"sails":
				var sail_ang := lerpf(-1.1, 1.1, trim)
				var dir := Vector2(sin(sail_ang), cos(sail_ang))
				draw_line(p - dir * 110, p + dir * 110, Color("3b2412"), 6.0)
				var belly := Vector2(-dir.y, dir.x) * (14.0 + speed * 26.0)
				var pts := PackedVector2Array()
				for i in 11:
					var f := i / 10.0
					pts.append(p - dir * 100 + dir * 200 * f + belly * sin(f * PI))
				draw_colored_polygon(pts, Color(0.96, 0.93, 0.85, 0.85))
				draw_circle(p, 12, Color("5a3a1c"))
			"lookout":
				draw_circle(p, 24, Color("5a3a1c"))
				draw_arc(p, 24, 0, TAU, 24, Color("2b1a0b"), 3.0)
		if st["jam"] > 0:
			_draw_x(p, 18, Color("ff3b3b"))
			if st["fix"] > 0:
				draw_arc(p, 34, -PI / 2, -PI / 2 + TAU * st["fix"] / UNJAM_TIME, 24, Color("caffbf"), 4.0)
		var label: String = STATION_INFO[k]["label"]
		if st["jam"] > 0:
			label += " (JAMMED)"
		var ly := p.y + (46.0 if k != "cannon_top" else -40.0)
		if k == "cannon_bot":
			ly = p.y - 34.0
		_txt(label, Vector2(p.x, ly), 13, Color(1, 1, 1, 0.85) if not manned else Color("ffd166"), 3)


func _draw_x(p: Vector2, r: float, c: Color) -> void:
	draw_line(p + Vector2(-r, -r), p + Vector2(r, r), c, 5.0)
	draw_line(p + Vector2(r, -r), p + Vector2(-r, r), c, 5.0)


func _draw_rocks() -> void:
	for rock in rocks:
		var p := Vector2(rock["x"], rock["wy"] - ship_y + SHIP_CY)
		var r: float = rock["r"]
		var pts := PackedVector2Array()
		for i in 9:
			var a := i * TAU / 9.0
			var jitter := 0.75 + 0.35 * sin(rock["seed"] * 50.0 + i * 2.3)
			pts.append(p + Vector2(cos(a), sin(a)) * r * jitter)
		draw_circle(p, r * 1.25, Color(1, 1, 1, 0.12))
		draw_colored_polygon(pts, Color("5c5f66"))
		draw_circle(p + Vector2(-r * 0.25, -r * 0.25), r * 0.3, Color("7d818a"))


func _draw_kraken_warning() -> void:
	if event != "kraken" or kraken_warn <= 0 or not _station_manned("lookout"):
		return
	for i in 14:
		var a := i * 0.9 + t * 2.0
		var p := Vector2(STERN_X + fposmod(i * 83.0, BOW_BASE_X - STERN_X), SHIP_CY + (-1 if i % 2 == 0 else 1) * (HULL_HALF + 30 + sin(a) * 20))
		draw_arc(p, 6 + fmod(t * 8 + i, 6), 0, TAU, 12, Color(0.8, 0.6, 1.0, 0.6), 2.0)


func _draw_tentacles() -> void:
	for tn in tentacles:
		var side: float = tn["side"]
		var base := Vector2(tn["x"], SHIP_CY + side * (HULL_HALF + 110))
		var tip := Vector2(tn["x"] + 30, SHIP_CY + side * (HULL_HALF - 40))
		var raise: float = clamp(1.0 - tn["slam"] / 1.2, 0.0, 1.0)
		var segs := 14
		var prev_p := base
		for i in range(1, segs + 1):
			var f := float(i) / segs
			var p := base.lerp(tip, f)
			p.x += sin(tn["phase"] * 3.0 + f * 5.0) * 18.0 * f
			p.y -= side * raise * 30.0 * f
			var w := lerpf(26.0, 8.0, f)
			draw_line(prev_p, p, Color("8e3b8f"), w)
			draw_circle(p, w * 0.5, Color("8e3b8f"))
			if i % 3 == 0:
				draw_circle(p + Vector2(w * 0.2, 0), w * 0.18, Color("f6c1f0"))
			prev_p = p


func _draw_sailors() -> void:
	for s in sailors:
		if not s.alive:
			continue
		var p := s.pos + Vector2(0, sin(s.bob * 10.0) * 1.5 if _move(s.device) != Vector2.ZERO else 0.0)
		draw_circle(p + Vector2(0, 6), 17, Color(0, 0, 0, 0.25))
		draw_circle(p, 17, s.color.darkened(0.45))
		draw_circle(p, 14, s.color)
		# Bandana knot points away from facing direction.
		var back := -s.face
		draw_colored_polygon(PackedVector2Array([p + back * 12 + Vector2(-back.y, back.x) * 6, p + back * 24, p + back * 12 - Vector2(-back.y, back.x) * 6]), s.color.darkened(0.3))
		# Eyes.
		var side := Vector2(-s.face.y, s.face.x)
		for e in [-1.0, 1.0]:
			var ep: Vector2 = p + s.face * 6 + side * e * 5
			draw_circle(ep, 3.6, Color.WHITE)
			draw_circle(ep + s.face * 1.4, 1.8, Color.BLACK)
		_txt("P%d" % (s.idx + 1), p + Vector2(0, -24), 14, s.color, 4)
		# Special hold ring (shown for everyone in Mutiny so it gives nothing away).
		if mode == "mutiny" and s.spc_hold > 0.4 and not s.spc_fired:
			draw_arc(p, 24, -PI / 2, -PI / 2 + TAU * clamp(s.spc_hold / SABOTAGE_TIME, 0, 1), 24, Color(1, 1, 1, 0.7), 3.0)
		# Accusation pips.
		if mode == "mutiny":
			var votes := 0
			for o in sailors:
				if o.alive and o.accuse == s.idx:
					votes += 1
			for v in votes:
				_draw_skull(p + Vector2(-10 * (votes - 1) + v * 20, -46))
		if s.stun > 0:
			for k in 3:
				var a := t * 8.0 + k * TAU / 3.0
				draw_circle(p + Vector2(cos(a) * 14, -18 + sin(a) * 4), 3, Color("ffd166"))


func _draw_skull(p: Vector2) -> void:
	draw_circle(p, 7, Color.WHITE)
	draw_circle(p + Vector2(-2.5, -1), 1.8, Color.BLACK)
	draw_circle(p + Vector2(2.5, -1), 1.8, Color.BLACK)
	draw_rect(Rect2(p + Vector2(-3, 4), Vector2(6, 3)), Color.WHITE)


func _draw_parrot() -> void:
	if parrot.is_empty():
		return
	var p: Vector2 = parrot["pos"]
	var flap := sin(t * 20.0) * 6.0 if parrot["state"] != "perch" else sin(t * 3.0) * 2.0
	var tilt := sin(t * 2.3) * 0.4  # it's drunk
	draw_set_transform(p, tilt)
	draw_colored_polygon(PackedVector2Array([Vector2(-8, 0), Vector2(-18, -8 - flap), Vector2(-2, -4)]), Color("2ec4b6"))
	draw_colored_polygon(PackedVector2Array([Vector2(8, 0), Vector2(18, -8 - flap), Vector2(2, -4)]), Color("2ec4b6"))
	draw_circle(Vector2.ZERO, 9, Color("b388eb"))
	draw_colored_polygon(PackedVector2Array([Vector2(-3, 8), Vector2(0, 18), Vector2(3, 8)]), Color("ff9f1c"))
	draw_circle(Vector2(0, -8), 6, Color("b388eb"))
	draw_colored_polygon(PackedVector2Array([Vector2(4, -9), Vector2(11, -6), Vector2(4, -5)]), Color("ffbf69"))
	draw_circle(Vector2(1, -10), 1.6, Color.BLACK)
	draw_set_transform(shake_off)
	if parrot["text_t"] > 0:
		_txt(parrot["text"], p + Vector2(0, -26), 15, Color("e9ff70"), 5)


func _draw_effects() -> void:
	for e in effects:
		var f: float = e["t"] / e["life"]
		var p: Vector2 = e["pos"]
		match e["kind"]:
			"boom":
				draw_circle(p, 10 + 40 * f, Color(1, 0.75, 0.3, 0.7 * (1 - f)))
				draw_circle(p, 6 + 22 * f, Color(1, 1, 0.8, 0.8 * (1 - f)))
			"spray", "splash":
				for k in 8:
					var a := k * TAU / 8.0
					draw_circle(p + Vector2(cos(a), sin(a)) * 30 * f, 4 * (1 - f) + 1, Color(0.75, 0.9, 1, 1 - f))
			"pump":
				draw_circle(p + Vector2(30, -10 - 30 * f), 5 * (1 - f) + 2, Color(0.6, 0.85, 1, 1 - f))
			"shot":
				draw_line(p, p.lerp(e["to"], min(1.0, f * 2.0)), Color(1, 0.9, 0.6, 1 - f), 4.0)
			"text":
				_txt(e["text"], p + Vector2(0, -30 * f), 16, Color(e["color"], 1 - f * f), 4)


func _draw_fog() -> void:
	var looking := _station_manned("lookout")
	var alpha := 0.18 if looking else 0.94
	for i in 6:
		var x := FOG_X - 60 + i * 12
		draw_rect(Rect2(x, -40, 12, H + 80), Color(0.78, 0.82, 0.86, alpha * (i + 1) / 7.0))
	draw_rect(Rect2(FOG_X + 12, -40, W - FOG_X + 60, H + 80), Color(0.78, 0.82, 0.86, alpha))
	if looking:
		# The lookout's long-range view: markers for rocks still beyond the horizon.
		for rock in rocks:
			if rock["x"] > W:
				var sy: float = clamp(rock["wy"] - ship_y + SHIP_CY, 70.0, H - 20.0)
				var dist: float = (rock["x"] - W) / 10.0
				draw_colored_polygon(PackedVector2Array([Vector2(W - 6, sy), Vector2(W - 26, sy - 10), Vector2(W - 26, sy + 10)]), Color("ff6b6b"))
				_txt("ROCK %dm" % int(dist), Vector2(W - 70, sy + 5), 12, Color("ff6b6b"), 3)
	else:
		_txt("FOG", Vector2(FOG_X + 85, SHIP_CY - 10), 30, Color(0.4, 0.45, 0.5, 0.9), 0)
		_txt("(nobody on lookout)", Vector2(FOG_X + 85, SHIP_CY + 16), 13, Color(0.4, 0.45, 0.5, 0.9), 0)


func _draw_storm() -> void:
	if event != "storm":
		return
	draw_rect(Rect2(-40, -40, W + 80, H + 80), Color(0.02, 0.04, 0.1, 0.28))
	for i in 70:
		var x := fposmod(i * 97.3 - t * 300.0, W + 200) - 100
		var y := fposmod(i * 53.1 + t * 900.0, H + 100) - 50
		draw_line(Vector2(x, y), Vector2(x - 6, y + 18), Color(0.7, 0.8, 1.0, 0.35), 1.5)
	if fmod(t, 6.0) < 0.08:
		draw_rect(Rect2(-40, -40, W + 80, H + 80), Color(1, 1, 1, 0.35))


## Hidden information: each gauge only appears while someone mans that station.
func _draw_station_panels() -> void:
	if _station_manned("sails"):
		var p := Vector2(530, SHIP_CY + HULL_HALF + 62)
		draw_rect(Rect2(p - Vector2(110, 22), Vector2(220, 44)), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(p - Vector2(100, 4), Vector2(200, 8)), Color(1, 1, 1, 0.25))
		var wx := p.x - 100 + 200 * wind
		var tx := p.x - 100 + 200 * trim
		draw_colored_polygon(PackedVector2Array([Vector2(wx, p.y - 6), Vector2(wx - 8, p.y - 18), Vector2(wx + 8, p.y - 18)]), Color("8ecae6"))
		draw_rect(Rect2(Vector2(tx - 3, p.y - 8), Vector2(6, 16)), Color("ffd166"))
		_txt("WIND (blue) vs SAIL TRIM (gold)", p + Vector2(0, 18), 11, Color.WHITE, 0)
	if _station_manned("pump"):
		var p2: Vector2 = stations["pump"]["pos"] + Vector2(-70, 0)
		draw_rect(Rect2(p2 - Vector2(14, 60), Vector2(28, 120)), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(p2 + Vector2(-10, 56 - 112 * water / 100.0), Vector2(20, 112 * water / 100.0)), Color("3fa7d6"))
		_txt("%d%%" % int(water), p2 + Vector2(0, -66), 13, Color.WHITE, 3)
	if _station_manned("lookout") and event == "kraken" and kraken_warn > 0:
		_txt("BUBBLES BELOW... KRAKEN INCOMING!", stations["lookout"]["pos"] + Vector2(-60, -60), 15, Color("cdb4ff"), 4)
	# Station hints for whoever is manning.
	for k in stations:
		var m: int = stations[k]["manned"]
		if m >= 0:
			_txt(STATION_INFO[k]["hint"], stations[k]["pos"] + Vector2(0, 62 if k != "cannon_top" else -58), 11, Color(1, 1, 1, 0.7), 3)


func _draw_hud() -> void:
	draw_rect(Rect2(0, 0, W, 54), Color(0, 0, 0, 0.45))
	# Voyage progress.
	var bx := 220.0
	var bw := 840.0
	draw_rect(Rect2(bx, 20, bw, 12), Color(1, 1, 1, 0.15))
	draw_rect(Rect2(bx, 20, bw * clamp(distance / GOAL_DIST, 0, 1), 12), Color("59cd90"))
	draw_circle(Vector2(bx + bw * clamp(distance / GOAL_DIST, 0, 1), 26), 8, Color("9a6a3a"))
	_txt("PORT", Vector2(bx + bw + 30, 32), 14, Color("59cd90"), 3)
	_txt("SHIP HAPPENS", Vector2(105, 33), 18, Color("ffd166"), 4)
	var mode_label := "MUTINY MODE" if mode == "mutiny" else "CHAOS CREW"
	_txt(mode_label, Vector2(W - 80, 33), 13, Color("ff9f9f") if mode == "mutiny" else Color("8ecae6"), 3)
	if water > 60.0:
		_txt("WE'RE TAKING ON WATER!", Vector2(W * 0.5, 80), 20 + int(sin(t * 10.0) * 2.0), Color("ff6b6b"), 5)
	if banner_time > 0:
		var a: float = clamp(banner_time, 0.0, 1.0)
		_txt(banner, Vector2(W * 0.5, 150), 26, Color(1, 1, 1, a), 6)
	if phase == Phase.VOYAGE:
		_txt("Walk: stick   ACT: grab station / patch leak / shoo parrot   SPECIAL tap: leave station, %s   ESC: lobby" % ("accuse" if mode == "mutiny" else "shove"), Vector2(W * 0.5, H - 12), 12, Color(1, 1, 1, 0.6), 3)


func _draw_lobby() -> void:
	draw_rect(Rect2(0, 0, W, H), Color(0.02, 0.05, 0.1, 0.72))
	_txt("SHIP HAPPENS", Vector2(W * 0.5, 110), 72, Color("ffd166"), 10)
	_txt("one rickety ship  ·  one station each  ·  nobody sees the whole picture", Vector2(W * 0.5, 150), 20, Color.WHITE, 4)
	# Mode selector.
	var chaos_col := Color("8ecae6") if mode == "chaos" else Color(1, 1, 1, 0.35)
	var mut_col := Color("ff9f9f") if mode == "mutiny" else Color(1, 1, 1, 0.35)
	_txt("CHAOS CREW", Vector2(W * 0.5 - 150, 205), 26, chaos_col, 5)
	_txt("MUTINY MODE", Vector2(W * 0.5 + 150, 205), 26, mut_col, 5)
	var desc := "Co-op: keep the ship afloat and reach port." if mode == "chaos" else "One crewmate is a secret traitor. Accuse together to throw them overboard."
	_txt(desc, Vector2(W * 0.5, 235), 16, Color(1, 1, 1, 0.85), 4)
	_txt("[TAB / Select] switch mode", Vector2(W * 0.5, 260), 13, Color(1, 1, 1, 0.6), 3)
	# Player slots.
	for i in 8:
		var col := i % 4
		var row := i / 4
		var c := Vector2(W * 0.5 - 330 + col * 220, 330 + row * 130)
		var rect := Rect2(c - Vector2(100, 45), Vector2(200, 100))
		if i < sailors.size():
			var s: Sailor = sailors[i]
			draw_rect(rect, Color(0.05, 0.1, 0.18, 0.9))
			draw_rect(rect, Color(s.color, 0.25))
			draw_rect(rect, s.color, false, 3.0)
			draw_circle(c + Vector2(0, -8), 18, s.color.darkened(0.45))
			draw_circle(c + Vector2(0, -8), 15, s.color)
			_txt("P%d" % (i + 1), c + Vector2(0, 30), 18, Color.WHITE, 4)
			_txt(_device_label(s.device), c + Vector2(0, 48), 11, Color(1, 1, 1, 0.8), 3)
		else:
			draw_rect(rect, Color(0.05, 0.1, 0.18, 0.85))
			draw_rect(rect, Color(1, 1, 1, 0.2), false, 2.0)
			_txt("press ACT to join", c + Vector2(0, 6), 14, Color(1, 1, 1, 0.45), 0)
	var start_msg := "[SPACE / Start] set sail" if sailors.size() > 0 else "Join with: E (WASD)  ·  O (IJKL)  ·  . (Arrows)  ·  Numpad 9  ·  gamepad A"
	_txt(start_msg, Vector2(W * 0.5, 620), 20, Color("ffd166") if sailors.size() > 0 else Color.WHITE, 5)
	_txt("SPECIAL (Q / U / / / Numpad 7 / pad B) leaves the lobby", Vector2(W * 0.5, 650), 12, Color(1, 1, 1, 0.5), 3)
	if banner_time > 0:
		_txt(banner, Vector2(W * 0.5, 690), 16, Color("ff9f9f"), 4)


func _device_label(id: String) -> String:
	if id.begins_with("kb"):
		return KB_SCHEMES[int(id.substr(2))]["name"]
	return "Gamepad %d" % (int(id.substr(3)) + 1) if id.begins_with("pad") else id


func _draw_reveal() -> void:
	draw_rect(Rect2(0, 0, W, H), Color(0.02, 0.02, 0.05, 1.0))
	var s: Sailor = sailors[reveal_idx]
	_txt("SECRET ORDERS", Vector2(W * 0.5, 130), 44, Color("ffd166"), 8)
	_txt("Everyone except P%d: look away!" % (s.idx + 1), Vector2(W * 0.5, 200), 26, Color.WHITE, 5)
	if s.act_hold > 0.15:
		if s.traitor:
			_txt("YOU ARE THE TRAITOR", Vector2(W * 0.5, 330), 52, Color("ff5a5f"), 8)
			var mates: Array[String] = []
			for o in sailors:
				if o.traitor and o != s:
					mates.append("P%d" % (o.idx + 1))
			if not mates.is_empty():
				_txt("Fellow traitor: %s" % ", ".join(mates), Vector2(W * 0.5, 380), 20, Color("ff9f9f"), 4)
			_txt("Hold SPECIAL 2s: at a station to jam it, on open deck to drill a leak (15s cooldown).", Vector2(W * 0.5, 430), 18, Color.WHITE, 4)
			_txt("Sink the ship. Don't get thrown overboard.", Vector2(W * 0.5, 460), 18, Color.WHITE, 4)
		else:
			_txt("YOU ARE LOYAL CREW", Vector2(W * 0.5, 330), 52, Color("59cd90"), 8)
			_txt("Reach port. Watch for jammed stations and fresh leaks.", Vector2(W * 0.5, 410), 18, Color.WHITE, 4)
			_txt("Tap SPECIAL next to a suspect to accuse. Majority vote = overboard.", Vector2(W * 0.5, 440), 18, Color.WHITE, 4)
		_txt("Release ACT when you've read it.", Vector2(W * 0.5, 560), 16, Color(1, 1, 1, 0.6), 3)
	else:
		draw_circle(Vector2(W * 0.5, 360), 40, s.color)
		_txt("P%d: hold ACT to peek at your role" % (s.idx + 1), Vector2(W * 0.5, 450), 24, s.color, 5)
	_txt("%d / %d" % [reveal_idx + 1, sailors.size()], Vector2(W * 0.5, 660), 16, Color(1, 1, 1, 0.5), 0)


func _draw_end() -> void:
	draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, 0.6))
	_txt(end_title, Vector2(W * 0.5, 300), 54, Color("ffd166"), 10)
	_txt(end_sub, Vector2(W * 0.5, 360), 20, Color.WHITE, 5)
	_txt("Leaks patched: %d   Rocks hit: %d   Cannon shots: %d   Overboard: %d" % [stats.get("patched", 0), stats.get("rocks_hit", 0), stats.get("shots", 0), stats.get("overboard", 0)], Vector2(W * 0.5, 410), 16, Color(1, 1, 1, 0.8), 4)
	_txt("[SPACE / Start] back to the docks", Vector2(W * 0.5, 480), 20, Color("8ecae6"), 5)
