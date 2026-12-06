extends RefCounted
## The training voyage: a guided, hazard-free tour for first-time crews.
##
## Each step stages one thing on deck (a leak, a fire, a tentacle...), points
## at it, and waits until any sailor does it. Normal hazards are switched off
## while the tour runs, and the ship can't sink. game.gd owns the world; this
## file only decides what to stage next and when a step is done.

const STEPS := [
	{"id": "move", "title": "Welcome aboard!", "text": "This pane is your sailor's eyes. Have a wander: {move}."},
	{"id": "helm", "title": "Stations", "text": "Every job happens at a station. Walk to the HELM at the stern and press {act} to take it.", "target": "helm"},
	{"id": "steer", "title": "The helm", "text": "Push left or right to steer the whole ship. Give it a good turn.", "target": "helm"},
	{"id": "leave", "title": "Stepping away", "text": "Tap {spc} to leave a station. The helm drifts when nobody holds it."},
	{"id": "leak", "title": "Leaks", "text": "Water is pouring in! Stand on the hole and hold {act} until it's patched.", "target": "leak"},
	{"id": "pump", "title": "The pump", "text": "The ship has taken on water. Take the PUMP and mash {act} to bail it out.", "target": "pump"},
	{"id": "sails", "title": "The sails", "text": "Only whoever is on the SAILS can read the wind. Take them and push up or down until the gold mark sits under the blue arrow.", "target": "sails"},
	{"id": "lookout", "title": "The fog", "text": "Fog hides the sea from the deck. Only the LOOKOUT, up in the crow's nest, sees over it. Walk to the foremast and take the LOOKOUT.", "target": "lookout"},
	{"id": "rocks", "title": "Shout it out", "text": "Rocks ahead, and only the lookout can see them coming! Lookout: read out the range and yell which way to steer. Playing alone? Run back to the helm and dodge.", "target": "helm"},
	{"id": "cannon", "title": "Kraken!", "text": "A tentacle grabs the port side (your left, facing the bow). Take the PORT CANNON, hold {act} to load, then release to fire.", "target": "cannon_top"},
	{"id": "fire", "title": "Fire!", "text": "Lightning sets the deck alight, and a burning station throws its crew off. Stand next to the fire and hold {act} to douse it.", "target": "fire"},
	{"id": "parrot", "title": "The parrot", "text": "A drunk parrot lands on someone and flips their controls. A crewmate can shoo it off with {act}. Otherwise it gets bored eventually.", "target": "parrot"},
	{"id": "mutiny", "title": "Mutiny Mode", "text": "In Mutiny Mode, one of you is secretly a traitor. Face a sailor and tap {spc} to accuse them, and once most of the crew agrees, they walk the plank. Press {act} to finish training."},
]

var g
var step := 0
var step_t := 0.0
var done_t := -1.0   # counts down after a step is completed, then advances
var hold := 0.0      # time a "keep it there" condition has held
var base := {}       # snapshot taken when a step starts


func _init(game) -> void:
	g = game


func begin() -> void:
	step = 0
	_enter()


func total() -> int:
	return STEPS.size()


func current() -> Dictionary:
	return STEPS[min(step, STEPS.size() - 1)]


func finished() -> bool:
	return step >= STEPS.size()


## Step text with this crew's real buttons filled in.
func text() -> String:
	var s: String = current()["text"]
	return s.replace("{act}", _buttons("act")).replace("{spc}", _buttons("spc")).replace("{move}", _moves())


func _buttons(which: String) -> String:
	var names: Array[String] = []
	for s in g.sailors:
		var n: String = g.button_name(s.device, which)
		if not names.has(n):
			names.append(n)
	return " / ".join(names) if not names.is_empty() else which.to_upper()


func _moves() -> String:
	var names: Array[String] = []
	for s in g.sailors:
		var n := "left stick to walk, right stick to look"
		if s.device.begins_with("kb"):
			n = ["W/S to walk and A/D to turn", "I/K to walk and J/L to turn", "up/down to walk and left/right to turn", "numpad 8/5 to walk and 4/6 to turn"][int(s.device.substr(2))]
		elif not s.device.begins_with("pad"):
			n = "up/down to walk and left/right to turn"
		if not names.has(n):
			names.append(n)
	return " or ".join(names)


## Where the on-screen pointer should aim (world coordinates), or null.
func target_pos():
	if done_t >= 0.0 or finished():
		return null
	var tgt: String = current().get("target", "")
	match tgt:
		"":
			return null
		"leak":
			return g.leaks[0]["pos"] if not g.leaks.is_empty() else null
		"fire":
			return g.fires[0]["pos"] if not g.fires.is_empty() else null
		"parrot":
			return g.parrot["pos"] if not g.parrot.is_empty() else null
		_:
			if g.stations[tgt]["manned"] >= 0 and current()["id"] != "steer":
				return null
			if current()["id"] == "steer":
				return null
			return g.stations[tgt]["pos"] + g.stations[tgt]["stand"]


func update(delta: float) -> void:
	if finished():
		return
	step_t += delta
	# Keep the tour forgiving: the ship never sinks during training.
	g.water = min(g.water, 60.0)
	if done_t >= 0.0:
		done_t -= delta
		if done_t < 0.0:
			step += 1
			if finished():
				g._finish_tour()
			else:
				_enter()
		return
	if _check(delta):
		done_t = 1.3
		g.sfx.play("bell", -6.0, 1.4)
		g._say(["Nice!", "Got it!", "Aye!", "Shipshape!"][step % 4])


func _enter() -> void:
	step_t = 0.0
	hold = 0.0
	base = {}
	match current()["id"]:
		"move":
			for s in g.sailors:
				base[s.idx] = s.pos
		"steer":
			base["y"] = g.ship_y
		"leak":
			g.leaks.clear()
			g._add_leak(Vector2(360, g.SHIP_CY - 50))
		"pump":
			g.leaks.clear()
			g.water = 40.0
		"sails":
			g.wind = 0.82
			g.wind_target = 0.82
			g.trim = 0.25
		"rocks":
			# Two rocks in the ship's path, one after the other.
			for i in 2:
				g.rocks.append({"x": g.W + 260.0 + i * 420.0, "wy": g.ship_y + (40.0 if i == 0 else -60.0), "r": 32.0, "seed": randf(), "ice": false})
		"cannon":
			g.tentacles.clear()
			g.tentacles.append({"side": -1, "x": 470.0, "slam": 9999.0, "phase": 0.0})
			g.shake = 6.0
			g.sfx.play("splash", 0.0, 0.6)
		"fire":
			g.fires.clear()
			g.fires.append({"pos": Vector2(330, g.SHIP_CY + 10), "size": 0.7, "spread": 9999.0, "burn": 9999.0, "douse": 0.0, "seed": randf()})
			g.sfx.play("boom", -8.0, 1.6)
		"parrot":
			g._spawn_parrot()


func _check(delta: float) -> bool:
	match current()["id"]:
		"move":
			for s in g.sailors:
				if s.alive and s.pos.distance_to(base.get(s.idx, s.pos)) > 120.0:
					return true
		"helm":
			return g._station_manned("helm")
		"steer":
			return absf(g.ship_y - base["y"]) > 90.0
		"leave":
			for k in g.stations:
				if g._station_manned(k):
					return false
			return true
		"leak":
			return g.leaks.is_empty()
		"pump":
			return g.water <= 10.0
		"sails":
			g.wind = 0.82
			if g._station_manned("sails") and absf(g.trim - g.wind) < 0.08:
				hold += delta
			else:
				hold = 0.0
			return hold > 0.8
		"lookout":
			return g._station_manned("lookout")
		"rocks":
			# Done once everything has slid past the stern (or hit us).
			for rock in g.rocks:
				if rock["x"] > g.STERN_X - 60.0:
					return false
			return true
		"cannon":
			return g.tentacles.is_empty()
		"fire":
			return g.fires.is_empty()
		"parrot":
			if not g.parrot.is_empty() and step_t > 14.0 and g.parrot["state"] != "leave":
				g._parrot_leave()
			return g.parrot.is_empty()
		"mutiny":
			return step_t > 1.5 and g._any_pressed("act")
	return false
