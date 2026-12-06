extends Node
## Presentation for Hull of a Time. The simulation lives in game.gd and the 3D
## world in world3d.gd; this file lays the split-screen panes out, runs the
## film grade and paints the HUD: a private overlay inside each sailor's pane
## (prompts, gauges only that station can read) and the shared banners, menus
## and end screens on top.

const SKIN_TONES := [
	Color("e8b98e"), Color("8d5a3b"), Color("c99066"), Color("f3d2b3"),
	Color("6b4430"), Color("d7a57a"), Color("a86f4c"), Color("f0c9a0"),
]
const LIGHT := Vector2(-0.55, -0.7)

var g  # the game node (game.gd)
var cv: CanvasItem  # canvas currently being painted
var world: Node3D
var panes: Control
var post_rect: ColorRect
var post_mat: ShaderMaterial
var hud: Node2D
var flash := 0.0
var lightning_t := 3.0
var font: Font


func setup(game) -> void:
	g = game
	font = ThemeDB.fallback_font
	panes = Control.new()
	panes.size = Vector2(g.W, g.H)
	panes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.add_child(panes)
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.02, 0.03, 0.05)
	backdrop.size = Vector2(g.W, g.H)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panes.add_child(backdrop)
	world = preload("res://scripts/world3d.gd").new()
	g.add_child(world)
	world.setup(g, panes)

	var post_layer := CanvasLayer.new()
	post_layer.layer = 5
	g.add_child(post_layer)
	post_rect = ColorRect.new()
	post_rect.size = Vector2(g.W, g.H)
	post_mat = ShaderMaterial.new()
	post_mat.shader = load("res://shaders/post.gdshader")
	post_rect.material = post_mat
	post_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post_layer.add_child(post_rect)

	var hud_layer := CanvasLayer.new()
	hud_layer.layer = 10
	g.add_child(hud_layer)
	hud = Node2D.new()
	hud_layer.add_child(hud)
	hud.draw.connect(func():
		cv = hud
		_paint_hud())


func update(delta: float) -> void:
	var storm: float = 1.0 if g.event == "storm" else 0.0
	# Lightning: a flash for everyone, and sometimes a fire on deck.
	flash = max(0.0, flash - delta * 3.0)
	if storm > 0 and g.phase == g.Phase.VOYAGE and not g.paused and g.route == "home":
		lightning_t -= delta
		if lightning_t <= 0:
			lightning_t = randf_range(3.5, 8.0)
			flash = 0.9
			world.flash = 1.0
			g.sfx.play("thunder", -2.0)
			g.lightning_strike()
	world.update(delta)
	post_mat.set_shader_parameter("cold", world.north_amt)
	post_mat.set_shader_parameter("storm", world.storm_amt)
	post_mat.set_shader_parameter("flash", flash)
	var danger: float = clamp((g.water - 60.0) / 40.0, 0.0, 1.0) * (0.6 + 0.4 * sin(g.t * 6.0))
	post_mat.set_shader_parameter("danger", danger if g.phase == g.Phase.VOYAGE else 0.0)
	hud.queue_redraw()


# ============================================================================
# Primitive helpers
# ============================================================================


func _ellipse_pts(c: Vector2, rx: float, ry: float, ang: float, n: int = 28) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var ca := cos(ang)
	var sa := sin(ang)
	for i in n:
		var a := i * TAU / n
		var lx := cos(a) * rx
		var ly := sin(a) * ry
		pts.append(c + Vector2(lx * ca - ly * sa, lx * sa + ly * ca))
	return pts


func _ellipse(c: Vector2, rx: float, ry: float, ang: float, col: Color) -> void:
	cv.draw_colored_polygon(_ellipse_pts(c, rx, ry, ang), col)


func _ball(c: Vector2, r: float, base: Color, steps: int = 5) -> void:
	cv.draw_circle(c, r, base.darkened(0.45))
	for i in steps:
		var f := float(i + 1) / steps
		var rr := r * (1.0 - f * 0.7)
		var cc := c + LIGHT * r * 0.35 * f
		cv.draw_circle(cc, rr, base.darkened(0.45).lerp(base.lightened(0.25), f))
	cv.draw_circle(c + LIGHT * r * 0.5, r * 0.16, Color(1, 1, 1, 0.35))


func _txt(s: String, c: Vector2, size: int = 20, col: Color = Color.WHITE, outline: int = 5) -> void:
	var w := 1400.0
	var p := Vector2(c.x - w * 0.5, c.y)
	if outline > 0:
		cv.draw_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_CENTER, w, size, outline, Color(0, 0, 0, 0.8))
	cv.draw_string(font, p, s, HORIZONTAL_ALIGNMENT_CENTER, w, size, col)


func _panel(r: Rect2, accent: Color = Color("c9a227")) -> void:
	cv.draw_rect(r, Color(0.04, 0.06, 0.09, 0.82))
	cv.draw_rect(r, Color(accent, 0.7), false, 1.5)


func _prompt(text: String, c: Vector2) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 14.0
	var r := Rect2(c - Vector2(w * 0.5, 13), Vector2(w, 18))
	cv.draw_rect(r, Color(0.03, 0.05, 0.08, 0.78))
	cv.draw_rect(r, Color(1, 0.82, 0.4, 0.55), false, 1.0)
	_txt(text, c + Vector2(0, 1), 12, Color(1, 0.93, 0.75), 0)


func _skull(p: Vector2) -> void:
	cv.draw_circle(p, 7, Color(0.95, 0.93, 0.88))
	cv.draw_circle(p + Vector2(-2.5, -1), 1.9, Color.BLACK)
	cv.draw_circle(p + Vector2(2.5, -1), 1.9, Color.BLACK)
	cv.draw_rect(Rect2(p + Vector2(-3, 4), Vector2(6, 3)), Color(0.95, 0.93, 0.88))


func _wrap(text: String, width: float, size: int) -> Array[String]:
	var lines: Array[String] = []
	var line := ""
	for word in text.split(" "):
		var trial := word if line == "" else line + " " + word
		if line != "" and font.get_string_size(trial, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
			lines.append(line)
			line = word
		else:
			line = trial
	if line != "":
		lines.append(line)
	return lines


# ============================================================================
# HUD
# ============================================================================

func _paint_hud() -> void:
	if g.phase == g.Phase.LOBBY:
		_paint_lobby()
	else:
		if g.phase == g.Phase.VOYAGE and not world.cinema:
			for i in world.active_views:
				_paint_pane(world.views[i])
		_paint_bar()
		if g.touring and g.phase == g.Phase.VOYAGE:
			_paint_tour()
		if g.phase == g.Phase.REVEAL:
			_paint_reveal()
		elif g.phase == g.Phase.END:
			_paint_end()
		if g.paused:
			_paint_pause()
	if g.settings_open:
		_paint_settings()
		if g.achievements_open:
			_paint_achievements()
	_paint_toasts()


## Text that stays inside a pane: centred on c, shrunk for small panes.
func _ptxt(s: String, c: Vector2, size: float, col: Color, k: float, outline: int = 4) -> void:
	_txt(s, c, int(maxf(9.0, size * k)), col, outline)


func _arc(c: Vector2, r: float, frac: float, col: Color, width: float = 4.0) -> void:
	cv.draw_arc(c, r, -PI / 2, -PI / 2 + TAU * clamp(frac, 0.0, 1.0), 32, col, width, true)


## Everything one sailor sees on top of their own first-person view.
func _paint_pane(p) -> void:
	var s = g.sailors[p.sailor]
	var r: Rect2 = p.area
	var c := r.get_center()
	var k: float = clampf(r.size.x / 640.0, 0.62, 1.0)
	cv.draw_rect(r, Color(s.color, 0.85), false, 2.0)
	# Name plate.
	var plate := "P%d %s" % [s.idx + 1, g.Crew.name_of(s.idx)]
	if s.station != "":
		plate += "  ·  " + g.STATION_INFO[s.station]["label"]
	var pw := font.get_string_size(plate, HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * k)).x + 16.0
	cv.draw_rect(Rect2(r.position + Vector2(2, 2), Vector2(pw, 20 * k + 2)), Color(s.color.darkened(0.55), 0.85))
	cv.draw_string(font, r.position + Vector2(10, 16 * k + 2), plate, HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * k), s.color.lightened(0.45))
	if not s.alive:
		cv.draw_rect(r, Color(0.02, 0.08, 0.14, 0.35))
		_ptxt("OVERBOARD", c + Vector2(0, -6), 34, Color("8ecae6"), k, 7)
		_ptxt("You walked the plank. Heckle from the water.", c + Vector2(0, 22), 14, Color(1, 1, 1, 0.8), k)
		return
	var act: String = g.button_name(s.device, "act")
	var low := r.end.y - 16.0
	if s.station == "":
		cv.draw_circle(c, 2.2, Color(1, 1, 1, 0.55))
	# Work in progress: one ring in the middle of the view.
	var leak = g._nearest_leak(s.pos, 34.0)
	var fire = g._nearest_fire(s.pos, g.FIRE_DOUSE_RADIUS)
	var near: String = g._nearest_station(s.pos) if s.station == "" else ""
	if s.station == "" and fire != null and fire["douse"] > 0.0:
		_arc(c, 26 * k, 1.0 - fire["size"], Color("8ecae6"))
	elif s.station == "" and leak != null and leak["patch"] > 0.0:
		_arc(c, 26 * k, leak["patch"] / g.PATCH_TIME, Color("caffbf"))
	elif near != "" and g.stations[near]["fix"] > 0.0:
		_arc(c, 26 * k, g.stations[near]["fix"] / g.UNJAM_TIME, Color("caffbf"))
	if g.mode == "mutiny" and s.spc_hold > 0.4 and not s.spc_fired:
		_arc(c, 34 * k, s.spc_hold / g.SABOTAGE_TIME, Color(1, 1, 1, 0.75), 3.0)

	# Station instruments. Only the sailor on the job gets the gauge.
	match s.station:
		"helm":
			var w := 150.0 * k
			var hx: float = clamp(g.ship_vy / 180.0, -1.0, 1.0)
			cv.draw_rect(Rect2(c.x - w, low - 34, w * 2.0, 6), Color(1, 1, 1, 0.2))
			cv.draw_rect(Rect2(c.x - 1, low - 38, 2, 14), Color(1, 1, 1, 0.5))
			_ball(Vector2(c.x + hx * w, low - 31), 7 * k + 2, Color("c9a227"), 3)
			_ptxt("PORT", Vector2(c.x - w - 30 * k, low - 26), 11, Color(1, 1, 1, 0.6), k, 3)
			_ptxt("STARBOARD", Vector2(c.x + w + 46 * k, low - 26), 11, Color(1, 1, 1, 0.6), k, 3)
		"sails":
			var w2 := 120.0 * k
			var y := low - 40.0
			var good: float = 1.0 - clamp(abs(g.trim - g.wind) / 0.45, 0.0, 1.0)
			_panel(Rect2(c.x - w2 - 14, y - 26, w2 * 2 + 28, 52))
			cv.draw_rect(Rect2(c.x - w2, y - 4, w2 * 2, 8), Color(1, 1, 1, 0.2))
			var wx: float = c.x - w2 + w2 * 2 * g.wind
			var tx: float = c.x - w2 + w2 * 2 * g.trim
			cv.draw_colored_polygon(PackedVector2Array([Vector2(wx, y - 6), Vector2(wx - 8, y - 18), Vector2(wx + 8, y - 18)]), Color("8ecae6"))
			cv.draw_rect(Rect2(Vector2(tx - 3, y - 8), Vector2(6, 16)), Color("ffd166"))
			_ptxt("WIND vs SAIL TRIM   speed %d%%" % int(g.speed * 100), Vector2(c.x, y + 20), 11, Color.WHITE.lerp(Color("59cd90"), good), 1.0, 0)
		"pump":
			var gh := minf(140.0, r.size.y * 0.5)
			var gp := Vector2(r.end.x - 34, c.y)
			_panel(Rect2(gp - Vector2(16, gh * 0.5 + 6), Vector2(32, gh + 12)))
			var lvl: float = g.water / 100.0
			cv.draw_rect(Rect2(gp + Vector2(-10, gh * 0.5 - gh * lvl), Vector2(20, gh * lvl)), Color("3fa7d6").lerp(Color("e63946"), clamp(lvl * 1.4 - 0.5, 0.0, 1.0)))
			_ptxt("%d%%" % int(g.water), gp + Vector2(0, -gh * 0.5 - 12), 13, Color.WHITE, 1.0, 3)
			_ptxt("mash %s!" % act, Vector2(c.x, low - 30), 15, Color("8ecae6"), k)
		"cannon_top", "cannon_bot":
			var ch: float = g.stations[s.station]["charge"]
			cv.draw_arc(c, 30 * k, 0, TAU, 32, Color(1, 1, 1, 0.25), 2.0, true)
			if ch > 0.0:
				_arc(c, 30 * k, ch, Color("ffd166") if ch >= 0.5 else Color("ff6b6b"))
			var side := -1 if s.station == "cannon_top" else 1
			var targets := 0
			for tn in g.tentacles:
				if tn["side"] == side:
					targets += 1
			var msg := "release %s to FIRE!" % act if ch >= 0.5 else ("hold %s to load" % act)
			_ptxt(msg, Vector2(c.x, low - 30), 15, Color("ffd166") if ch >= 0.5 else Color(1, 1, 1, 0.8), k)
			_ptxt("%d tentacle%s on this side" % [targets, "" if targets == 1 else "s"] if targets > 0 else "nothing to shoot on this side", Vector2(c.x, low - 50), 12, Color("ff9f9f") if targets > 0 else Color(1, 1, 1, 0.5), k, 3)
		"lookout":
			_paint_lookout(p, s, k)
	if s.station != "":
		_ptxt(g.STATION_INFO[s.station]["hint"], Vector2(c.x, low), 11, Color(1, 1, 1, 0.65), k, 3)

	# Prompt for whatever ACT would do right now.
	var hint: String = g.act_hint(s)
	if hint != "":
		_prompt(hint, Vector2(c.x, low - 8))
	elif s.station != "" and g.t - s.station_t < 4.0:
		_prompt("%s: leave" % g.button_name(s.device, "spc"), Vector2(c.x, low - 72 if s.station != "lookout" else low - 26))

	if g._parrot_on(s):
		_ptxt("CONTROLS SCRAMBLED!", Vector2(c.x, r.position.y + 74 * k + 12), 20, Color("e9ff70"), k, 5)
		_paint_peeking_parrot(Vector2(c.x, r.position.y + 2), k)
	if s.stun > 0.0:
		for i in 3:
			var a: float = g.t * 8.0 + i * TAU / 3.0
			_ball(c + Vector2(cos(a) * 46, -40 + sin(a) * 12) * k, 5.0, Color("ffd166"), 2)
	if g.mode == "mutiny":
		var votes := 0
		for o in g.sailors:
			if o.alive and o.accuse == s.idx:
				votes += 1
		for v in votes:
			_skull(Vector2(r.end.x - 18 - v * 20, r.position.y + 16))
		if votes > 0:
			_ptxt("accused!", Vector2(r.end.x - 34, r.position.y + 42), 11, Color("ff6b6b"), 1.0, 3)
		if s.accuse >= 0 and g.sailors[s.accuse].alive:
			_ptxt("You accuse P%d" % (s.accuse + 1), Vector2(r.position.x + 62, r.position.y + 42 * k + 6), 12, g.sailors[s.accuse].color, 1.0, 3)
	if g.touring:
		_paint_waypoint(p, s, k)


## The crow's nest readout: range and bearing of what's coming, to shout down.
func _paint_lookout(p, s, k: float) -> void:
	var r: Rect2 = p.area
	var c := r.get_center()
	var nearest = null
	for rock in g.rocks:
		if rock["x"] < g.BOW_TIP_X:
			continue
		if nearest == null or rock["x"] < nearest["x"]:
			nearest = rock
		var wp := Vector3((rock["wy"] - g.ship_y) * world.S, rock["r"] * world.S * 3.0 + 0.8, -(rock["x"] - world.CX) * world.S)
		if p.cam.is_position_behind(wp):
			continue
		var sp: Vector2 = r.position + p.cam.unproject_position(wp) / world._pix_scale
		if r.grow(-12).has_point(sp):
			cv.draw_colored_polygon(PackedVector2Array([sp, sp + Vector2(-7, -12), sp + Vector2(7, -12)]), Color("ff6b6b"))
			_ptxt("%dm" % int((rock["x"] - g.BOW_TIP_X) * world.S), sp + Vector2(0, -16), 12, Color("ff6b6b"), 1.0, 3)
	var y := r.position.y + 30 * k + 14
	if nearest != null:
		var off: float = nearest["wy"] - g.ship_y
		var what := "ICEBERG" if nearest.get("ice", false) else "ROCK"
		var where := "DEAD AHEAD! STEER!"
		var col := Color("ff6b6b")
		if absf(off) > g.HULL_HALF + nearest["r"] * 0.6:
			where = "%dm to %s, will miss" % [int(absf(off) * world.S), "PORT" if off < 0 else "STARBOARD"]
			col = Color("caffbf")
		_ptxt("%s %dm  ·  %s" % [what, int((nearest["x"] - g.BOW_TIP_X) * world.S), where], Vector2(c.x, y), 16, col, k, 4)
	else:
		_ptxt("sea ahead is clear", Vector2(c.x, y), 13, Color(1, 1, 1, 0.55), k, 3)
	if g.event == "kraken" and g.kraken_warn > 0:
		_ptxt("BUBBLES BELOW... KRAKEN INCOMING!", Vector2(c.x, y + 24 * k), 16, Color("cdb4ff"), k, 4)


func _paint_peeking_parrot(top: Vector2, k: float) -> void:
	# Hanging upside down from the top of your view, because of course it is.
	cv.draw_set_transform(top + Vector2(0, 26 * k), PI + sin(g.t * 2.3) * 0.25, Vector2(2.6, 2.6) * k)
	_ellipse(Vector2(0, 1), 6.5, 9.0, 0.0, Color("c1121f").darkened(0.3))
	_ellipse(Vector2(-1, -1), 5.0, 7.0, 0.0, Color("e63946"))
	_ball(Vector2(0, -8), 5.5, Color("e63946"), 3)
	cv.draw_circle(Vector2(1.5, -9.5), 2.4, Color(1, 1, 1, 0.9))
	cv.draw_circle(Vector2(2.0, -9.5), 1.2, Color.BLACK)
	cv.draw_colored_polygon(PackedVector2Array([Vector2(3, -9), Vector2(9, -6), Vector2(4, -4)]), Color("e9c46a"))
	cv.draw_set_transform(Vector2.ZERO)


## Training: points this sailor toward the thing the current step is about.
func _paint_waypoint(p, s, k: float) -> void:
	if g.tour == null:
		return
	var tp = g.tour.target_pos()
	if tp == null or s.station != "":
		return
	var r: Rect2 = p.area
	var sp = world.project(p, world.to3(tp, 1.2))
	var pulse := 0.5 + 0.5 * sin(g.t * 6.0)
	if sp != null and r.grow(-30).has_point(sp):
		cv.draw_arc(sp, 22.0 + 5.0 * pulse, 0, TAU, 32, Color(1, 0.82, 0.4, 0.45 + 0.4 * pulse), 3.0, true)
		_ptxt("%dm" % int(s.pos.distance_to(tp) * world.S), sp + Vector2(0, 44), 12, Color("ffd166"), 1.0, 3)
		return
	var d: Vector2 = tp - s.pos
	var ang := wrapf(d.angle() - (s.yaw + s.look_off), -PI, PI)
	var right := ang > 0.0
	var e := Vector2(r.end.x - 26 if right else r.position.x + 26, r.get_center().y)
	var dx := (10.0 + 6.0 * pulse) * (1.0 if right else -1.0)
	cv.draw_colored_polygon(PackedVector2Array([e + Vector2(dx, 0), e + Vector2(dx - signf(dx) * 18, -14), e + Vector2(dx - signf(dx) * 18, 14)]), Color("ffd166"))
	_ptxt("turn", e + Vector2(-signf(dx) * 34, 5), 12, Color("ffd166"), 1.0, 3)


func _paint_bar() -> void:
	cv.draw_rect(Rect2(0, 0, g.W, 40), Color(0.02, 0.03, 0.05, 0.92))
	cv.draw_line(Vector2(0, 40), Vector2(g.W, 40), Color("c9a227", 0.5), 1.0)
	var bx := 220.0
	var bw := 740.0
	var prog: float = clamp(g.distance / g.goal, 0, 1)
	# A rope-and-chart style voyage line.
	cv.draw_rect(Rect2(bx, 16, bw, 8), Color(0.85, 0.78, 0.6, 0.18))
	for i in 21:
		cv.draw_line(Vector2(bx + i * bw / 20.0, 14), Vector2(bx + i * bw / 20.0, 26), Color(0.85, 0.78, 0.6, 0.25), 1.0)
	cv.draw_rect(Rect2(bx, 16, bw * prog, 8), Color("59cd90"))
	_ball(Vector2(bx + bw * prog, 20), 8, Color("9a6a3a"), 3)
	_txt("PORT", Vector2(bx + bw + 30, 26), 14, Color("59cd90"), 3)
	_txt(g.game_title.to_upper(), Vector2(105, 27), 18, Color("ffd166"), 4)
	var mode_label: String = ("MUTINY" if g.mode == "mutiny" else "CHAOS CREW") + " · " + g.DIFFICULTIES[g.difficulty]["label"] + (" · NORTH" if g.route == "north" else "")
	_txt(mode_label, Vector2(g.W - 95, 27), 12, Color("ff9f9f") if g.mode == "mutiny" else Color("8ecae6"), 3)
	if g.phase != g.Phase.VOYAGE:
		return
	if g.water > 60.0:
		_txt("WE'RE TAKING ON WATER!", Vector2(g.W * 0.5, 66), 18 + int(sin(g.t * 10.0) * 2.0), Color("ff6b6b"), 5)
	if g.banner_time > 0:
		var a: float = clamp(g.banner_time, 0.0, 1.0)
		var by := 250.0 if g.touring else 98.0
		var bw2 := font.get_string_size(g.banner, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x + 40.0
		cv.draw_rect(Rect2(g.W * 0.5 - bw2 * 0.5, by - 26, bw2, 36), Color(0.02, 0.03, 0.05, 0.6 * a))
		_txt(g.banner, Vector2(g.W * 0.5, by), 24, Color(1, 1, 1, a), 6)
	if not g._station_manned("lookout") and not g.paused and not g.touring and fmod(g.t, 12.0) < 4.0:
		_txt("Nobody is in the crow's nest: the helm is steering blind into the fog.", Vector2(g.W * 0.5, g.H - 8), 12, Color(1, 1, 1, 0.6), 3)


## Training voyage: the current instruction card. The pointer lives in each pane.
func _paint_tour() -> void:
	var tour = g.tour
	if tour == null or tour.finished():
		return
	var cur: Dictionary = tour.current()
	var done: bool = tour.done_t >= 0.0
	var lines := _wrap(tour.text(), 700.0, 17)
	var h: float = 44.0 + lines.size() * 22.0
	var r: Rect2 = Rect2(g.W * 0.5 - 380, 50, 760, h)
	_panel(r, Color("59cd90") if done else Color("ffd166"))
	var head := "TRAINING %d/%d  ·  %s" % [tour.step + 1, tour.total(), cur["title"].to_upper()]
	_txt(head, Vector2(g.W * 0.5, r.position.y + 22), 15, Color("59cd90") if done else Color("ffd166"), 3)
	for i in lines.size():
		_txt(lines[i], Vector2(g.W * 0.5, r.position.y + 46 + i * 22), 17, Color(1, 1, 1, 0.55 if done else 1.0), 3)
	var n: int = tour.total()
	for i in n:
		var px: float = g.W * 0.5 - (n - 1) * 9.0 + i * 18.0
		var c: Color = Color("59cd90") if i < tour.step or (i == tour.step and done) else (Color("ffd166") if i == tour.step else Color(1, 1, 1, 0.25))
		cv.draw_circle(Vector2(px, r.end.y), 4.0, c)
	_txt("Start / ESC: pause, then Tab / Select to skip", Vector2(g.W * 0.5, r.end.y + 20), 11, Color(1, 1, 1, 0.5), 3)


func _paint_lobby() -> void:
	cv.draw_rect(Rect2(0, 0, g.W, 310), Color(0.02, 0.04, 0.07, 0.38))
	cv.draw_rect(Rect2(0, 470, g.W, g.H - 470), Color(0.02, 0.04, 0.07, 0.38))
	_txt(g.game_title.to_upper(), Vector2(g.W * 0.5, 110), 72, Color("ffd166"), 10)
	_txt("one rickety ship  ·  everyone in first person  ·  nobody sees the whole picture", Vector2(g.W * 0.5, 150), 20, Color.WHITE, 4)
	var chaos_col := Color("8ecae6") if g.mode == "chaos" else Color(1, 1, 1, 0.35)
	var mut_col := Color("ff9f9f") if g.mode == "mutiny" else Color(1, 1, 1, 0.35)
	_txt("CHAOS CREW", Vector2(g.W * 0.5 - 150, 205), 26, chaos_col, 5)
	_txt("MUTINY MODE", Vector2(g.W * 0.5 + 150, 205), 26, mut_col, 5)
	var desc := "Co-op: keep the ship afloat and reach port." if g.mode == "chaos" else "One crewmate is a secret traitor. Accuse together to throw them overboard."
	_txt(desc, Vector2(g.W * 0.5, 235), 16, Color(1, 1, 1, 0.85), 4)
	var d: Dictionary = g.DIFFICULTIES[g.difficulty]
	_txt("[TAB / Select] mode      [F2 / LB] seas: %s      [F3 / RB] settings      [F11] fullscreen" % d["label"], Vector2(g.W * 0.5, 260), 13, Color(1, 1, 1, 0.65), 3)
	var rt: Dictionary = g.ROUTES[g.route]
	_txt("%s: %s      [F4 / Y] change route" % [rt["label"], rt["desc"]], Vector2(g.W * 0.5, 296), 12, rt["color"], 3)
	_txt(d["desc"], Vector2(g.W * 0.5, 278), 12, d["color"], 3)
	for i in 8:
		# One row along the bottom, so the ship and the mustered crew stay in view.
		var c := Vector2(g.W * 0.5 - 532 + i * 152, 528)
		var rect := Rect2(c - Vector2(70, 46), Vector2(140, 100))
		if i < g.sailors.size():
			var s = g.sailors[i]
			cv.draw_rect(rect, Color(0.03, 0.05, 0.08, 0.55))
			_panel(rect, s.color)
			cv.draw_rect(rect, Color(s.color, 0.18))
			_ball(c + Vector2(-34, -24), 13, s.color)
			_ball(c + Vector2(-34, -28), 6, SKIN_TONES[i % SKIN_TONES.size()], 3)
			_txt("P%d" % (i + 1), c + Vector2(14, -18), 20, Color.WHITE, 4)
			_txt(g.Crew.name_of(i), c + Vector2(0, 4), 12, s.color.lightened(0.45), 3)
			_txt(g.Crew.CREW[i]["blurb"], c + Vector2(0, 17), 9, Color(1, 1, 1, 0.75), 2)
			var dl := _wrap(g._device_label(s.device).replace("  ", " · "), 128.0, 9)
			for li in mini(dl.size(), 2):
				_txt(dl[li], c + Vector2(0, 31 + li * 11), 9, Color(1, 1, 1, 0.6), 2)
		else:
			_panel(rect, Color(1, 1, 1, 0.4))
			cv.draw_rect(rect, Color(0.03, 0.05, 0.08, 0.35))
			_txt("press ACT", c + Vector2(0, 0), 13, Color(1, 1, 1, 0.5), 0)
			_txt("to join", c + Vector2(0, 16), 13, Color(1, 1, 1, 0.5), 0)
	var start_msg := ("[SPACE / Start] set sail" if g.settings["tour_done"] else "[SPACE / Start] training voyage (first time aboard)") if g.sailors.size() > 0 else "Join with: E (WASD)  ·  O (IJKL)  ·  . (Arrows)  ·  Numpad 9  ·  gamepad A"
	_txt(start_msg, Vector2(g.W * 0.5, 630), 20, Color("ffd166") if g.sailors.size() > 0 else Color.WHITE, 5)
	var sub := "SPECIAL (Q / U / / / Numpad 7 / pad B) leaves the lobby"
	if g.sailors.size() > 0:
		sub = ("Replay the training voyage any time from settings (F3 / RB)." if g.settings["tour_done"] else "A two-minute guided tour of the ship. You can skip it from the pause menu.") + "      " + sub
	_txt(sub, Vector2(g.W * 0.5, 656), 12, Color(1, 1, 1, 0.5), 3)
	if g.banner_time > 0:
		_txt(g.banner, Vector2(g.W * 0.5, 690), 16, Color("ff9f9f"), 4)


func _paint_reveal() -> void:
	cv.draw_rect(Rect2(0, 0, g.W, g.H), Color(0.02, 0.02, 0.04, 1.0))
	var s = g.sailors[g.reveal_idx]
	_txt("SECRET ORDERS", Vector2(g.W * 0.5, 130), 44, Color("ffd166"), 8)
	_txt("Everyone except P%d: look away!" % (s.idx + 1), Vector2(g.W * 0.5, 200), 26, Color.WHITE, 5)
	if s.act_hold > 0.15:
		if s.traitor:
			_txt("YOU ARE THE TRAITOR", Vector2(g.W * 0.5, 330), 52, Color("ff5a5f"), 8)
			var mates: Array[String] = []
			for o in g.sailors:
				if o.traitor and o != s:
					mates.append("P%d" % (o.idx + 1))
			if not mates.is_empty():
				_txt("Fellow traitor: %s" % ", ".join(mates), Vector2(g.W * 0.5, 380), 20, Color("ff9f9f"), 4)
			_txt("Hold SPECIAL 2s: at a station to jam it, on open deck to drill a leak (15s cooldown).", Vector2(g.W * 0.5, 430), 18, Color.WHITE, 4)
			_txt("Sink the ship. Everyone can see your pane, so pick your moment.", Vector2(g.W * 0.5, 460), 18, Color.WHITE, 4)
		else:
			_txt("YOU ARE LOYAL CREW", Vector2(g.W * 0.5, 330), 52, Color("59cd90"), 8)
			_txt("Reach port. Watch for jammed stations and fresh leaks.", Vector2(g.W * 0.5, 410), 18, Color.WHITE, 4)
			_txt("Face a suspect and tap SPECIAL to accuse. Majority vote = overboard.", Vector2(g.W * 0.5, 440), 18, Color.WHITE, 4)
		_txt("Release ACT when you've read it.", Vector2(g.W * 0.5, 560), 16, Color(1, 1, 1, 0.6), 3)
	else:
		_ball(Vector2(g.W * 0.5, 360), 40, s.color)
		_txt("P%d: hold ACT to peek at your role" % (s.idx + 1), Vector2(g.W * 0.5, 450), 24, s.color, 5)
	_txt("%d / %d" % [g.reveal_idx + 1, g.sailors.size()], Vector2(g.W * 0.5, 660), 16, Color(1, 1, 1, 0.5), 0)


func _paint_end() -> void:
	cv.draw_rect(Rect2(0, 0, g.W, g.H), Color(0, 0, 0, 0.62))
	_txt(g.end_title, Vector2(g.W * 0.5, 210), 54, Color("ffd166"), 10)
	_txt(g.end_sub, Vector2(g.W * 0.5, 262), 20, Color.WHITE, 5)
	if g.end_title != "TRAINING COMPLETE!":
		_txt("Leaks patched: %d   Rocks hit: %d   Cannon shots: %d   Overboard: %d" % [g.stats.get("patched", 0), g.stats.get("rocks_hit", 0), g.stats.get("shots", 0), g.stats.get("overboard", 0)], Vector2(g.W * 0.5, 300), 15, Color(1, 1, 1, 0.75), 4)
	var awards: Array = g.awards
	if not awards.is_empty():
		_txt("CREW AWARDS", Vector2(g.W * 0.5, 360), 22, Color("c9a227"), 5)
		for i in awards.size():
			var a: Dictionary = awards[i]
			var y := 400.0 + i * 46.0
			_panel(Rect2(g.W * 0.5 - 300, y - 24, 600, 40), a["color"])
			_ball(Vector2(g.W * 0.5 - 272, y - 4), 11, a["color"], 3)
			_txt("%s  ·  P%d" % [a["title"], a["who"] + 1], Vector2(g.W * 0.5 - 40, y - 4), 17, a["color"].lightened(0.3), 3)
			_txt(a["why"], Vector2(g.W * 0.5 + 170, y - 4), 13, Color(1, 1, 1, 0.75), 0)
	var again := "set sail for real" if g.end_title == "TRAINING COMPLETE!" else "sail again"
	_txt("[SPACE / Start] %s      [TAB / Select / ESC] back to the docks" % again, Vector2(g.W * 0.5, 660), 20, Color("8ecae6"), 5)


func _paint_pause() -> void:
	cv.draw_rect(Rect2(0, 0, g.W, g.H), Color(0, 0, 0, 0.55))
	_txt("PAUSED", Vector2(g.W * 0.5, 320), 56, Color("ffd166"), 8)
	var leave := "skip training (back to lobby)" if g.touring else "abandon ship (back to lobby)"
	_txt("[SPACE / Start / ESC] resume      [TAB / Select] %s      [F3 / RB] settings" % leave, Vector2(g.W * 0.5, 380), 18, Color.WHITE, 4)


func _paint_settings() -> void:
	cv.draw_rect(Rect2(0, 0, g.W, g.H), Color(0, 0, 0, 0.6))
	var r := Rect2(g.W * 0.5 - 300, 90, 600, 560)
	cv.draw_rect(r, Color(0.03, 0.04, 0.06, 0.95))
	_panel(r)
	_txt("SETTINGS", Vector2(g.W * 0.5, 135), 34, Color("ffd166"), 6)
	for i in g.SETTINGS_ITEMS.size():
		var item: Dictionary = g.SETTINGS_ITEMS[i]
		var y: float = 185.0 + i * 42.0
		var sel: bool = i == g.settings_idx
		if sel:
			cv.draw_rect(Rect2(r.position.x + 16, y - 22, r.size.x - 32, 36), Color(1, 0.82, 0.4, 0.14))
		var col := Color("ffd166") if sel else Color(1, 1, 1, 0.85)
		cv.draw_string(font, Vector2(r.position.x + 36, y + 2), item["label"], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, col)
		if item["key"].begins_with("@"):
			var extra := ""
			if item["key"] == "@achievements":
				extra = "%d / %d" % [g.platform.unlocked_count(), g.platform.ACHIEVEMENTS.size()]
			elif item["key"] == "@invite":
				extra = "open >" if g.platform.is_steam() else "Steam only"
			else:
				extra = ">"
			_txt(extra, Vector2(r.end.x - 90, y + 2), 15, Color("8ecae6"), 0)
			continue
		var v = g.settings[item["key"]]
		if v is bool:
			_txt("< ON >" if v else "< OFF >", Vector2(r.end.x - 90, y + 2), 17, Color("59cd90") if v else Color("ff6b6b"), 0)
		else:
			for k in 10:
				var bx: float = r.end.x - 190 + k * 18
				cv.draw_rect(Rect2(bx, y - 10, 14, 14), Color("ffd166") if k < int(v) else Color(1, 1, 1, 0.15))
	_txt("Up/Down: choose     Left/Right: change     ACT: select     [F3 / RB / ESC] close", Vector2(g.W * 0.5, 630), 13, Color(1, 1, 1, 0.6), 0)


func _paint_achievements() -> void:
	cv.draw_rect(Rect2(0, 0, g.W, g.H), Color(0.02, 0.03, 0.05, 0.96))
	var ach: Dictionary = g.platform.ACHIEVEMENTS
	_txt("ACHIEVEMENTS  %d / %d" % [g.platform.unlocked_count(), ach.size()], Vector2(g.W * 0.5, 70), 30, Color("ffd166"), 6)
	var i := 0
	for id in ach:
		var a: Dictionary = ach[id]
		var col := i % 2
		var row := i / 2
		var r := Rect2(100 + col * 550, 100 + row * 74, 530, 64)
		var got: bool = g.platform.unlocked.has(id)
		_panel(r, Color("c9a227") if got else Color(1, 1, 1, 0.25))
		_ball(r.position + Vector2(34, 32), 20, Color("c9a227") if got else Color(0.3, 0.32, 0.35), 4)
		var tcol := Color.WHITE if got else Color(1, 1, 1, 0.45)
		cv.draw_string(font, r.position + Vector2(66, 28), a["title"], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, tcol)
		var desc: String = a["desc"]
		if a.has("stat") and not got:
			desc += "  (%d / %d)" % [g.platform.stats.get(a["stat"], 0), a["goal"]]
		cv.draw_string(font, r.position + Vector2(66, 50), desc, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, 0.65 if got else 0.4))
		i += 1
	_txt("Any button: back", Vector2(g.W * 0.5, g.H - 14), 13, Color(1, 1, 1, 0.6), 0)


func _paint_toasts() -> void:
	for i in g.toasts.size():
		var tt: Dictionary = g.toasts[i]
		var f: float = tt["t"]
		var slide: float = clamp(f * 4.0, 0.0, 1.0) * clamp((4.0 - f) * 4.0, 0.0, 1.0)
		var r := Rect2(g.W - 330 * slide, g.H - 90 - i * 70, 310, 60)
		_panel(r)
		_ball(r.position + Vector2(30, 30), 17, Color("c9a227"), 4)
		cv.draw_string(font, r.position + Vector2(58, 24), "ACHIEVEMENT UNLOCKED", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("c9a227"))
		cv.draw_string(font, r.position + Vector2(58, 46), tt["title"], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color.WHITE)
