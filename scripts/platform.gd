extends Node
## Steam layer for Hull of a Time.
##
## Uses GodotSteam (GDExtension, https://godotsteam.com) when the addon is
## installed in addons/godotsteam AND the Steam client is running. Otherwise
## every call here is a harmless no-op and achievements are tracked locally,
## so the same build runs on Steam, itch.io, the web, or from the editor.
##
## Every Steam call goes through has_method()/call() so the project compiles
## and runs whether or not GodotSteam is present.

signal achievement_unlocked(id: String, title: String)

const APP_ID_SETTING := "steam/app_id"
const LOCAL_PATH := "user://achievements.cfg"

## API names must match the achievements created in Steamworks
## (see steam/achievements.md). Icons live in steam/achievements/.
const ACHIEVEMENTS := {
	"FIRST_PORT": {"title": "Land Ho!", "desc": "Reach port for the first time."},
	"FIRST_SINK": {"title": "Ship Happened", "desc": "Sink. It happens."},
	"HURRICANE_PORT": {"title": "Eye of the Storm", "desc": "Reach port on Hurricane seas."},
	"NORTH_PORT": {"title": "Cold Feet", "desc": "Reach port through the Frozen North."},
	"WATERTIGHT": {"title": "Watertight", "desc": "Reach port without the water ever rising above 20%."},
	"CLOSE_CALL": {"title": "Close Call", "desc": "Reach port with the ship more than 90% flooded."},
	"KRAKEN_10": {"title": "Calamari Tonight", "desc": "Blast 10 kraken tentacles.", "stat": "tentacles", "goal": 10},
	"PATCH_50": {"title": "Duct Tape Legend", "desc": "Patch 50 leaks.", "stat": "patched", "goal": 50},
	"FIRE_10": {"title": "Bucket Brigade", "desc": "Douse 10 deck fires.", "stat": "doused", "goal": 10},
	"PARROT_SHOO": {"title": "Pest Control", "desc": "Shoo the parrot off a crewmate."},
	"MUTINY_CRUSHED": {"title": "Loyal to the Last", "desc": "Throw every traitor overboard."},
	"MUTINY_WON": {"title": "Under New Management", "desc": "Let the traitors win a round of Mutiny Mode."},
	"WRONG_PLANK": {"title": "Oops", "desc": "Make a loyal crewmate walk the plank."},
	"FULL_CREW": {"title": "All Hands on Deck", "desc": "Set sail with 8 sailors."},
}

var steam: Object = null
var steam_ok := false
var on_deck := false
var unlocked := {}
var stats := {"tentacles": 0, "patched": 0, "doused": 0}
var init_message := "Steam not installed (GodotSteam addon missing)"


func _ready() -> void:
	_load_local()
	if Engine.has_singleton("Steam"):
		steam = Engine.get_singleton("Steam")
		var app_id := int(ProjectSettings.get_setting(APP_ID_SETTING, 480))
		# Setting the app id through the environment works across GodotSteam
		# versions (steamInitEx's parameters changed between releases).
		OS.set_environment("SteamAppId", str(app_id))
		OS.set_environment("SteamGameId", str(app_id))
		var res = _call("steamInitEx")
		if typeof(res) == TYPE_DICTIONARY:
			steam_ok = int(res.get("status", 1)) == 0
			init_message = str(res.get("verbal", ""))
		elif typeof(res) == TYPE_BOOL:
			steam_ok = res
		if steam_ok:
			on_deck = bool(_call("isSteamRunningOnSteamDeck"))
			_push_local_unlocks()
	print("[platform] steam_ok=%s deck=%s (%s)" % [steam_ok, on_deck, init_message])


func _process(_delta: float) -> void:
	if steam_ok:
		_call("run_callbacks")


func _call(method: String, args: Array = []):
	if steam == null or not steam.has_method(method):
		return null
	return steam.callv(method, args)


func is_steam() -> bool:
	return steam_ok


# --- Achievements -------------------------------------------------------------

func unlock(id: String) -> void:
	if not ACHIEVEMENTS.has(id) or unlocked.has(id):
		return
	unlocked[id] = true
	_save_local()
	if steam_ok:
		_call("setAchievement", [id])
		_call("storeStats")
	achievement_unlocked.emit(id, ACHIEVEMENTS[id]["title"])


func add_stat(stat: String, amount: int = 1) -> void:
	stats[stat] = int(stats.get(stat, 0)) + amount
	for id in ACHIEVEMENTS:
		var a: Dictionary = ACHIEVEMENTS[id]
		if a.get("stat", "") == stat and stats[stat] >= int(a["goal"]):
			unlock(id)
	_save_local()


func unlocked_count() -> int:
	return unlocked.size()


## Local unlocks earned before Steam was available are pushed once Steam is up.
func _push_local_unlocks() -> void:
	for id in unlocked:
		_call("setAchievement", [id])
	if not unlocked.is_empty():
		_call("storeStats")


func _load_local() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(LOCAL_PATH) != OK:
		return
	for id in cfg.get_value("achievements", "unlocked", []):
		unlocked[id] = true
	for k in stats.keys():
		stats[k] = int(cfg.get_value("stats", k, 0))


func _save_local() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("achievements", "unlocked", unlocked.keys())
	for k in stats.keys():
		cfg.set_value("stats", k, stats[k])
	cfg.save(LOCAL_PATH)


## Test helper: forget everything earned on this machine.
func reset_local() -> void:
	unlocked.clear()
	for k in stats.keys():
		stats[k] = 0
	_save_local()


# --- Rich presence and Remote Play Together -----------------------------------

## Tokens are defined in steam/rich_presence/english.vdf (upload in Steamworks).
func set_presence(token: String, values: Dictionary = {}) -> void:
	if not steam_ok:
		return
	for k in values:
		_call("setRichPresence", [k, str(values[k])])
	_call("setRichPresence", ["steam_display", token])


## Opens Steam's Remote Play Together invite UI so online friends can join this
## local game as extra controllers. Returns false when Steam isn't available.
func invite_remote_play() -> bool:
	if not steam_ok:
		return false
	if steam.has_method("showRemotePlayTogetherUI"):
		_call("showRemotePlayTogetherUI")
	else:
		_call("activateGameOverlay", ["Friends"])
	return true
