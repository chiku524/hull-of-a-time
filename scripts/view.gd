extends Node
## All rendering for Hull of a Time. The game logic lives in game.gd; this file
## builds the layered scene (ocean shader, planked hull, world layers, fog,
## post-process grade, HUD) and paints everything procedurally.
##
## Art direction: "semi-realistic toy diorama". Top-down light from the
## upper-left, soft drop shadows, shaded volumes, textured wood and water,
## film-style grade. No external textures or sprites are used anywhere.

const LIGHT := Vector2(-0.55, -0.7)
const SHADOW_OFF := Vector2(7, 9)
const SKIN_TONES := [
	Color("e8b98e"), Color("8d5a3b"), Color("c99066"), Color("f3d2b3"),
	Color("6b4430"), Color("d7a57a"), Color("a86f4c"), Color("f0c9a0"),
]

var g  # the game node (game.gd)
var cv: CanvasItem  # canvas currently being painted

var world: Node2D
var ocean: ColorRect
var below: Node2D
var hull_poly: Polygon2D
var deck_poly: Polygon2D
var above: Node2D
var overhead: Node2D
var fog_rect: ColorRect
var weather: Node2D
var post_rect: ColorRect
var hud: Node2D

var ocean_mat: ShaderMaterial
var deck_mat: ShaderMaterial
var fog_mat: ShaderMaterial
var post_mat: ShaderMaterial
var fog_density := 1.0
var storm_amt := 0.0
var flash := 0.0
var lightning_t := 3.0
var font: Font


func setup(game) -> void:
	g = game
	font = ThemeDB.fallback_font

	ocean = ColorRect.new()
	ocean.position = Vector2(-40, -40)
	ocean.size = Vector2(g.W + 80, g.H + 80)
	ocean_mat = ShaderMaterial.new()
	ocean_mat.shader = load("res://shaders/ocean.gdshader")
	ocean_mat.set_shader_parameter("rect_origin", ocean.position)
	ocean_mat.set_shader_parameter("rect_size", ocean.size)
	ocean_mat.set_shader_parameter("hull", Vector4(g.STERN_X, g.SHIP_CY - g.HULL_HALF, g.BOW_BASE_X, g.SHIP_CY + g.HULL_HALF))
	ocean_mat.set_shader_parameter("bow_tip", g.BOW_TIP_X)
	ocean.material = ocean_mat
	ocean.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.add_child(ocean)

	world = Node2D.new()
	g.add_child(world)

	below = _layer(world, _paint_below)

	var wood := load("res://shaders/wood.gdshader")
	hull_poly = Polygon2D.new()
	hull_poly.polygon = g._hull_points(16.0)
	var rim_mat := ShaderMaterial.new()
	rim_mat.shader = wood
	rim_mat.set_shader_parameter("rim", 1.0)
	hull_poly.material = rim_mat
	world.add_child(hull_poly)

	deck_poly = Polygon2D.new()
	deck_poly.polygon = g._hull_points(0.0)
	deck_mat = ShaderMaterial.new()
	deck_mat.shader = wood
	deck_mat.set_shader_parameter("cy", g.SHIP_CY)
	deck_mat.set_shader_parameter("half_h", g.HULL_HALF)
	deck_poly.material = deck_mat
	world.add_child(deck_poly)

	above = _layer(world, _paint_above)
	overhead = _layer(world, _paint_overhead)

	fog_rect = ColorRect.new()
	fog_rect.position = Vector2(g.FOG_X - 110, -40)
	fog_rect.size = Vector2(g.W - g.FOG_X + 160, g.H + 80)
	fog_mat = ShaderMaterial.new()
	fog_mat.shader = load("res://shaders/fog.gdshader")
	fog_mat.set_shader_parameter("rect_size", fog_rect.size)
	fog_rect.material = fog_mat
	fog_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.add_child(fog_rect)

	weather = _layer(g, _paint_weather)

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
	hud = _layer(hud_layer, _paint_hud)


func _layer(parent: Node, painter: Callable) -> Node2D:
	var n := Node2D.new()
	parent.add_child(n)
	n.draw.connect(func():
		cv = n
		painter.call())
	return n


func update(delta: float) -> void:
	var lobby: bool = g.phase == g.Phase.LOBBY
	var off := Vector2.ZERO
	if g.shake > 0 and g.settings["shake"]:
		off = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * g.shake
	if lobby:
		off = Vector2(0, 250)
	world.position = off
	var storm: float = 1.0 if g.event == "storm" else 0.0
	ocean_mat.set_shader_parameter("scroll", g.wave_scroll)
	ocean_mat.set_shader_parameter("ship_y", g.ship_y)
	ocean_mat.set_shader_parameter("speed", g.speed)
	ocean_mat.set_shader_parameter("hull_offset_y", off.y)
	storm_amt = move_toward(storm_amt, storm, delta * 0.5)
	var cur_storm := storm_amt
	ocean_mat.set_shader_parameter("storm", cur_storm)
	var north: float = 1.0 if g.route == "north" else 0.0
	ocean_mat.set_shader_parameter("ice", north)
	deck_mat.set_shader_parameter("frost", north)
	post_mat.set_shader_parameter("cold", north)
	deck_mat.set_shader_parameter("wet", clamp(g.water / 80.0 + cur_storm * 0.35, 0.0, 1.0))
	var fog_target: float = 0.12 if g._station_manned("lookout") else 0.97
	if lobby:
		fog_target = 0.0
	fog_density = move_toward(fog_density, fog_target, delta * 1.5)
	fog_mat.set_shader_parameter("density", fog_density)
	fog_mat.set_shader_parameter("scroll", g.wave_scroll)
	# Lightning.
	flash = max(0.0, flash - delta * 3.0)
	if storm > 0 and g.phase == g.Phase.VOYAGE and not g.paused and g.route == "home":
		lightning_t -= delta
		if lightning_t <= 0:
			lightning_t = randf_range(3.5, 8.0)
			flash = 0.9
			g.sfx.play("thunder", -2.0)
			g.lightning_strike()
	post_mat.set_shader_parameter("storm", cur_storm)
	post_mat.set_shader_parameter("flash", flash)
	var danger: float = clamp((g.water - 60.0) / 40.0, 0.0, 1.0) * (0.6 + 0.4 * sin(g.t * 6.0))
	post_mat.set_shader_parameter("danger", danger if g.phase == g.Phase.VOYAGE else 0.0)
	fog_rect.visible = not lobby
	for n in [below, above, overhead, weather, hud]:
		n.queue_redraw()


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


func _shadow(c: Vector2, rx: float, ry: float, ang: float = 0.0, strength: float = 0.28) -> void:
	for i in 3:
		var k := 1.0 + i * 0.18
		_ellipse(c + SHADOW_OFF, rx * k, ry * k, ang, Color(0, 0, 0, strength / (i + 1.6)))


## A lit sphere: concentric discs shifted toward the light.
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


# ============================================================================
# Layer: below the hull (rocks, kraken bubbles)
# ============================================================================

func _paint_below() -> void:
	if g.phase == g.Phase.LOBBY:
		return
	_paint_kraken_warning()
	for rock in g.rocks:
		if rock.get("ice", false):
			_paint_iceberg(rock)
		else:
			_paint_rock(rock)
	for tn in g.tentacles:
		_paint_tentacle_base(tn)


func _paint_rock(rock: Dictionary) -> void:
	var p := Vector2(rock["x"], rock["wy"] - g.ship_y + g.SHIP_CY)
	var r: float = rock["r"]
	var sd: float = rock["seed"]
	# Shadow and churning foam ring.
	_ellipse(p + SHADOW_OFF * 1.4, r * 1.05, r * 0.95, 0.0, Color(0, 0, 0, 0.3))
	for i in 18:
		var a := i * TAU / 18.0 + sd * 10.0
		var wob := 1.08 + 0.12 * sin(g.t * 3.0 + i * 1.7 + sd * 20.0)
		cv.draw_circle(p + Vector2(cos(a), sin(a)) * r * wob, 3.0 + 2.5 * (0.5 + 0.5 * sin(g.t * 4.0 + i)), Color(0.92, 0.96, 1.0, 0.55))
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var base := Color("4a4640").lerp(Color("5d5547"), sd)
	for i in 11:
		var a := i * TAU / 11.0
		var jitter := 0.72 + 0.34 * sin(sd * 50.0 + i * 2.3) + 0.08 * sin(i * 5.1)
		var dir := Vector2(cos(a), sin(a))
		pts.append(p + dir * r * jitter)
		var lit: float = clamp(0.5 - dir.dot(LIGHT.normalized()) * -0.5, 0.0, 1.0)
		cols.append(base.darkened(0.5).lerp(base.lightened(0.15), lit))
	cv.draw_polygon(pts, cols)
	# Upper facets.
	for k in 3:
		var fp := PackedVector2Array()
		var center := p + LIGHT * r * (0.12 + k * 0.08) + Vector2(sin(sd * 9.0 + k) * r * 0.15, 0)
		var fr := r * (0.55 - k * 0.14)
		for i in 7:
			var a := i * TAU / 7.0 + sd * 3.0 + k
			fp.append(center + Vector2(cos(a), sin(a)) * fr * (0.8 + 0.25 * sin(sd * 30.0 + i * 3.1 + k)))
		cv.draw_colored_polygon(fp, base.lightened(0.08 + k * 0.08))
	# Weed and wet sheen.
	cv.draw_circle(p + Vector2(r * 0.35, r * 0.3), r * 0.18, Color(0.2, 0.3, 0.15, 0.7))
	cv.draw_arc(p, r * 0.72, PI * 1.05, PI * 1.45, 10, Color(1, 1, 1, 0.25), 2.0)


func _paint_kraken_warning() -> void:
	if g.event != "kraken" or g.kraken_warn <= 0 or not g._station_manned("lookout"):
		return
	for i in 22:
		var a: float = i * 0.9 + g.t * 2.0
		var side := -1.0 if i % 2 == 0 else 1.0
		var p := Vector2(g.STERN_X + fposmod(i * 61.0, g.BOW_BASE_X - g.STERN_X), g.SHIP_CY + side * (g.HULL_HALF + 40 + sin(a) * 26))
		var rr := 3.0 + fmod(g.t * 7.0 + i, 7.0)
		cv.draw_arc(p, rr, 0, TAU, 14, Color(0.85, 0.95, 1.0, 0.7 - rr * 0.07), 1.5)
	# A dark mass under the surface.
	for side in [-1.0, 1.0]:
		_ellipse(Vector2(500, g.SHIP_CY + side * (g.HULL_HALF + 70)), 260, 40, 0.0, Color(0.05, 0.02, 0.08, 0.25))


func _tentacle_points(tn: Dictionary) -> Array:
	var side: float = tn["side"]
	var base := Vector2(tn["x"], g.SHIP_CY + side * (g.HULL_HALF + 110))
	var tip := Vector2(tn["x"] + 30, g.SHIP_CY + side * (g.HULL_HALF - 40))
	var raise: float = clamp(1.0 - tn["slam"] / 1.2, 0.0, 1.0)
	var pts := []
	for i in 17:
		var f := float(i) / 16.0
		var p := base.lerp(tip, f)
		p.x += sin(tn["phase"] * 3.0 + f * 5.0) * 18.0 * f
		p.y -= side * raise * 34.0 * f
		pts.append(p)
	return pts


func _paint_tentacle_base(tn: Dictionary) -> void:
	var side: float = tn["side"]
	var base := Vector2(tn["x"], g.SHIP_CY + side * (g.HULL_HALF + 110))
	_ellipse(base, 34, 16, 0.0, Color(0.02, 0.05, 0.08, 0.45))
	for i in 10:
		var a: float = i * TAU / 10.0 + g.t
		cv.draw_circle(base + Vector2(cos(a) * 30, sin(a) * 13), 3.5, Color(0.9, 0.95, 1.0, 0.6))


# ============================================================================
# Layer: on deck
# ============================================================================

func _paint_above() -> void:
	_paint_rail()
	_paint_deck_water()
	for l in g.leaks:
		_paint_leak(l)
	for f in g.fires:
		_paint_scorch(f)
	_paint_stations()
	if g.phase == g.Phase.LOBBY:
		return
	for tn in g.tentacles:
		_paint_tentacle(tn)
	for s in g.sailors:
		if s.alive:
			_paint_sailor(s)
	for f in g.fires:
		_paint_fire(f)
	_paint_effects(false)


func _paint_rail() -> void:
	var pts: PackedVector2Array = g._hull_points(0.0)
	pts.append(pts[0])
	cv.draw_polyline(pts, Color(0.12, 0.07, 0.03, 0.9), 5.0, true)
	var hi := PackedVector2Array()
	for p in pts:
		hi.append(p + Vector2(0, -2))
	cv.draw_polyline(hi, Color(0.85, 0.65, 0.42, 0.35), 1.5, true)
	# Stanchions along the rail.
	for i in 16:
		var x: float = g.STERN_X + 40 + i * 52.0
		if x > g.BOW_BASE_X:
			break
		for y in [g.SHIP_CY - g.HULL_HALF - 6, g.SHIP_CY + g.HULL_HALF + 6]:
			_ball(Vector2(x, y), 4.0, Color("6b4a2c"), 2)


func _paint_deck_water() -> void:
	var w: float = g.water / 100.0
	if w < 0.02:
		return
	var pts: PackedVector2Array = g._hull_points(-8.0)
	cv.draw_colored_polygon(pts, Color(0.16, 0.36, 0.5, 0.05 + w * 0.42))
	for i in 9:
		var wx: float = fposmod(g.t * 35.0 + i * 113.0, g.BOW_BASE_X - g.STERN_X - 40) + g.STERN_X + 20
		var wy: float = g.SHIP_CY + sin(g.t * 0.7 + i * 1.3) * 90.0
		cv.draw_arc(Vector2(wx, wy), 10.0 + w * 16.0, PI * 1.1, PI * 1.9, 12, Color(0.85, 0.95, 1.0, 0.12 + w * 0.2), 1.5)


func _paint_leak(l: Dictionary) -> void:
	var p: Vector2 = l["pos"]
	var age: float = l["age"]
	var sd: float = fmod(p.x * 0.37 + p.y * 0.11, 10.0)
	# Wet stain spreading out.
	var stain := PackedVector2Array()
	var sr: float = 16.0 + min(age, 8.0) * 2.5
	for i in 14:
		var a := i * TAU / 14.0
		stain.append(p + Vector2(cos(a), sin(a)) * sr * (0.75 + 0.3 * sin(sd + i * 2.7)))
	cv.draw_colored_polygon(stain, Color(0.05, 0.08, 0.1, 0.35))
	# Splintered hole.
	var hole := PackedVector2Array()
	for i in 12:
		var a := i * TAU / 12.0
		var rr := 11.0 if i % 2 == 0 else 7.0
		hole.append(p + Vector2(cos(a), sin(a)) * rr * (0.85 + 0.3 * sin(sd * 3.0 + i)))
	cv.draw_colored_polygon(hole, Color("0c0806"))
	for i in 5:
		var a := sd + i * 1.3
		var d := Vector2(cos(a), sin(a))
		cv.draw_line(p + d * 9.0, p + d * 17.0, Color("c49a64"), 2.0)
	# Water welling up.
	for k in 7:
		var ph := fmod(age * 1.6 + k / 7.0, 1.0)
		var a := k * 2.4 + sd
		var q := p + Vector2(cos(a), sin(a)) * ph * 16.0
		cv.draw_circle(q, 2.8 * (1.0 - ph) + 0.8, Color(0.75, 0.9, 1.0, 0.85 * (1.0 - ph)))
	cv.draw_arc(p, 9.0 + fmod(age * 14.0, 9.0), 0, TAU, 16, Color(0.7, 0.88, 1.0, 0.45), 1.5)
	if l["patch"] > 0:
		cv.draw_arc(p, 22.0, -PI / 2, -PI / 2 + TAU * l["patch"] / g.PATCH_TIME, 24, Color("caffbf"), 4.0)


func _paint_stations() -> void:
	for k in g.stations:
		var st: Dictionary = g.stations[k]
		var p: Vector2 = st["pos"]
		match k:
			"helm":
				_paint_helm(p)
			"pump":
				_paint_pump(p, st["manned"] >= 0)
			"cannon_top", "cannon_bot":
				_paint_cannon(p, -1.0 if k == "cannon_top" else 1.0, st["charge"])
			"sails":
				_shadow(p, 14, 14)
				_ball(p, 13, Color("7a5530"))
			"lookout":
				_paint_lookout(p)
		if st["jam"] > 0:
			_paint_jam(p)
			if st["fix"] > 0:
				cv.draw_arc(p, 36, -PI / 2, -PI / 2 + TAU * st["fix"] / g.UNJAM_TIME, 24, Color("caffbf"), 4.0)


func _paint_helm(p: Vector2) -> void:
	var rot: float = g.ship_vy * 0.012
	_shadow(p, 30, 30, 0.0, 0.22)
	cv.draw_arc(p, 24, 0, TAU, 40, Color("3a2312"), 7.0, true)
	cv.draw_arc(p + LIGHT * 1.2, 24, 0, TAU, 40, Color("8a5e34"), 3.5, true)
	for i in 8:
		var a := rot + i * TAU / 8.0
		var d := Vector2(cos(a), sin(a))
		cv.draw_line(p + d * 6, p + d * 31, Color("3a2312"), 4.0, true)
		cv.draw_line(p + d * 6 + LIGHT, p + d * 31 + LIGHT, Color("9b6b3c"), 1.6, true)
		_ball(p + d * 33, 3.6, Color("7a5530"), 2)
	_ball(p, 7, Color("c9a227"))


func _paint_pump(p: Vector2, working: bool) -> void:
	_shadow(p, 18, 18)
	# Outlet pipe to the rail.
	cv.draw_line(p, Vector2(p.x, g.SHIP_CY + g.HULL_HALF + 4), Color("2a2a2c"), 8.0)
	cv.draw_line(p + Vector2(-2, 0), Vector2(p.x - 2, g.SHIP_CY + g.HULL_HALF + 4), Color(1, 1, 1, 0.15), 2.0)
	_ball(p, 16, Color("6d7378"))
	cv.draw_arc(p, 16, 0, TAU, 32, Color("2b2f33"), 2.0, true)
	var lift := -8.0 if working and fmod(g.t, 0.5) < 0.25 else 0.0
	var h := p + Vector2(28, -10 + lift)
	cv.draw_line(p, h, Color("1f1f22"), 5.0, true)
	cv.draw_line(p + LIGHT, h + LIGHT, Color(1, 1, 1, 0.25), 1.5, true)
	_ball(h, 4.5, Color("5a3a1c"), 2)


func _paint_cannon(p: Vector2, side: float, charge: float) -> void:
	_shadow(p + Vector2(0, side * 6), 20, 24)
	# Wooden carriage.
	var cr := PackedVector2Array([p + Vector2(-16, -side * 16), p + Vector2(16, -side * 16), p + Vector2(14, side * 12), p + Vector2(-14, side * 12)])
	var cc := PackedColorArray([Color("7a5530"), Color("6b4a2a"), Color("3e2714"), Color("4f331b")])
	cv.draw_polygon(cr, cc)
	for wx in [-16.0, 16.0]:
		for wy in [-10.0, 8.0]:
			_ball(p + Vector2(wx, wy * side), 4.5, Color("3a2716"), 2)
	# Iron barrel, tapered, with a highlight.
	var back := p + Vector2(0, -side * 12)
	var muzzle := p + Vector2(0, side * 40)
	var bar := PackedVector2Array([back + Vector2(-9, 0), back + Vector2(9, 0), muzzle + Vector2(6, 0), muzzle + Vector2(-6, 0)])
	var bc := PackedColorArray([Color("2c2e31"), Color("141517"), Color("141517"), Color("3c3f43")])
	cv.draw_polygon(bar, bc)
	cv.draw_line(back + Vector2(-4, 0), muzzle + Vector2(-3, 0), Color(1, 1, 1, 0.22), 2.0)
	_ball(back, 9, Color("2c2e31"), 3)
	cv.draw_circle(muzzle, 6.5, Color("2c2e31"))
	cv.draw_circle(muzzle, 4.0, Color("050505"))
	if charge > 0:
		cv.draw_arc(p, 32, -PI / 2, -PI / 2 + TAU * charge, 32, Color("ffd166") if charge >= 0.5 else Color("ff6b6b"), 4.0, true)


func _paint_lookout(p: Vector2) -> void:
	_shadow(p, 30, 30, 0.0, 0.35)
	cv.draw_circle(p, 27, Color("3a2312"))
	for i in 12:
		var a := i * TAU / 12.0
		var d := Vector2(cos(a), sin(a))
		cv.draw_line(p + d * 18, p + d * 27, Color("6b4a2a").lerp(Color("9b7046"), 0.5 + 0.5 * d.dot(-LIGHT.normalized())), 6.0)
	cv.draw_arc(p, 27, 0, TAU, 40, Color("c9a227"), 2.0, true)
	cv.draw_circle(p, 17, Color("4a3320"))
	# Coiled rope.
	for i in 3:
		cv.draw_arc(p + Vector2(-8, 8), 4.0 + i * 2.2, 0, TAU, 16, Color("b8a57a"), 1.4, true)


func _paint_jam(p: Vector2) -> void:
	# Chains wrapped over the station and a padlock.
	for k in 2:
		var a := PI * 0.25 + k * PI * 0.5
		var d := Vector2(cos(a), sin(a))
		for i in range(-5, 6):
			var c := p + d * i * 6.0
			_ellipse(c, 4.0, 2.6, a + (PI * 0.5 if i % 2 == 0 else 0.0), Color("8b8f94"))
	cv.draw_rect(Rect2(p + Vector2(-7, -4), Vector2(14, 12)), Color("b8860b"))
	cv.draw_arc(p + Vector2(0, -4), 5, PI, TAU, 10, Color("8b8f94"), 2.5)
	cv.draw_circle(p + Vector2(0, 2), 2, Color.BLACK)


func _paint_tentacle(tn: Dictionary) -> void:
	var pts: Array = _tentacle_points(tn)
	var n := pts.size()
	var dark := Color("2e1022")
	var base_col := Color("5a1f3d")
	var tip_col := Color("b04a5e")
	# Shadow on deck/water.
	for i in range(1, n):
		var f := float(i) / (n - 1)
		var w := lerpf(26.0, 6.0, f)
		cv.draw_line(pts[i - 1] + SHADOW_OFF * 1.3, pts[i] + SHADOW_OFF * 1.3, Color(0, 0, 0, 0.22), w)
	# Outline, body, highlight passes.
	for pass_i in 3:
		for i in range(1, n):
			var f := float(i) / (n - 1)
			var w := lerpf(26.0, 6.0, f)
			var a: Vector2 = pts[i - 1]
			var b: Vector2 = pts[i]
			match pass_i:
				0:
					cv.draw_line(a, b, dark, w + 4.0)
					cv.draw_circle(b, (w + 4.0) * 0.5, dark)
				1:
					var col := base_col.lerp(tip_col, f)
					cv.draw_line(a, b, col, w)
					cv.draw_circle(b, w * 0.5, col)
				2:
					var hl := LIGHT.normalized() * w * 0.22
					cv.draw_line(a + hl, b + hl, Color(1, 0.8, 0.85, 0.22), w * 0.3)
	# Suckers along the underside.
	for i in range(2, n - 1, 2):
		var f := float(i) / (n - 1)
		var w := lerpf(26.0, 6.0, f)
		var dir: Vector2 = (pts[i + 1] - pts[i - 1]).normalized()
		var nrm := Vector2(-dir.y, dir.x)
		var c: Vector2 = pts[i] + nrm * w * 0.28
		_ellipse(c, w * 0.2, w * 0.14, dir.angle(), Color("f2c4c8"))
		cv.draw_circle(c, w * 0.07, Color("8a3a4c"))
	# Glistening wet highlights.
	for i in range(3, n, 4):
		cv.draw_circle(pts[i] + LIGHT * 3.0, 1.8, Color(1, 1, 1, 0.6))


## Top-down sailor: shadow, swinging arms, shaded torso, head with cap.
func _paint_sailor(s) -> void:
	var p: Vector2 = s.pos
	var f: Vector2 = s.face.normalized()
	var side := Vector2(-f.y, f.x)
	var walking: bool = g._move(s.device) != Vector2.ZERO and s.station == ""
	var swing := sin(s.bob * 12.0) if walking else 0.0
	var shirt: Color = s.color.lerp(Color(0.42, 0.42, 0.42), 0.22)
	var skin: Color = SKIN_TONES[s.idx % SKIN_TONES.size()]
	var hair: Color = Color("2b1d14").lerp(Color("6b4a2a"), float(s.idx % 3) / 2.0)
	# Identity ring on the deck.
	cv.draw_arc(p, 25, 0, TAU, 32, Color(s.color, 0.5), 2.0, true)
	_shadow(p, 19, 13, side.angle())
	# Arms.
	for k in [-1.0, 1.0]:
		var shoulder: Vector2 = p + side * k * 15.0
		var hand: Vector2 = shoulder + f * (6.0 + swing * k * 8.0)
		if s.station != "":
			hand = p + side * k * 9.0 + f * 16.0  # hands on the job
		cv.draw_line(shoulder, hand, shirt.darkened(0.3), 8.0, true)
		_ball(hand, 4.0, skin, 2)
	# Torso (shoulders seen from above).
	var ang := side.angle()
	_ellipse(p, 18.0, 10.5, ang, shirt.darkened(0.45))
	_ellipse(p + LIGHT * 1.3, 16.5, 9.2, ang, shirt)
	_ellipse(p + LIGHT * 3.0, 10.0, 5.0, ang, shirt.lightened(0.16))
	# Sash across the chest.
	cv.draw_line(p + side * 12 - f * 5, p - side * 8 + f * 7, Color(0.22, 0.14, 0.08, 0.85), 3.0, true)
	# Head: face toward the facing direction, hair and a knotted bandana behind.
	var hp := p + f * 1.5
	_ball(hp, 9.5, skin, 4)
	var back := hp - f * 3.2
	_ellipse(back, 8.0, 9.2, f.angle(), hair)
	var band := PackedVector2Array()
	for i in 12:
		var a: float = f.angle() + PI * 0.5 + i * PI / 11.0
		band.append(hp + Vector2(cos(a), sin(a)) * 9.8)
	band.append(hp - f * 1.0)
	cv.draw_colored_polygon(band, s.color.darkened(0.15))
	cv.draw_line(hp - f * 9.0, hp - f * 15.0 + side * 3.0, s.color.darkened(0.3), 3.0, true)
	cv.draw_line(hp - f * 9.0, hp - f * 14.0 - side * 4.0, s.color.darkened(0.3), 3.0, true)
	cv.draw_circle(hp + f * 9.0, 2.2, skin.darkened(0.18))  # nose
	if s.stun > 0:
		for k in 3:
			var a2: float = g.t * 8.0 + k * TAU / 3.0
			_ball(p + Vector2(cos(a2) * 15, -22 + sin(a2) * 4), 3.0, Color("ffd166"), 2)


# ============================================================================
# Layer: overhead (sails, parrot, effects in the air)
# ============================================================================

func _paint_overhead() -> void:
	_paint_sail()
	if g.phase == g.Phase.LOBBY:
		return
	for f in g.fires:
		_paint_smoke(f)
	_paint_parrot()
	_paint_effects(true)


func _paint_sail() -> void:
	var p: Vector2 = g.stations["sails"]["pos"]
	var sail_ang := lerpf(-1.1, 1.1, g.trim)
	var dir := Vector2(sin(sail_ang), cos(sail_ang))
	var belly_dir := Vector2(dir.y, -dir.x)
	var belly: float = 16.0 + g.speed * 30.0
	# Shadow of the sail on the deck.
	var shp := PackedVector2Array()
	for i in 13:
		var f := i / 12.0
		shp.append(p + SHADOW_OFF * 3.0 - dir * 108 + dir * 216 * f + belly_dir * belly * sin(f * PI))
	cv.draw_colored_polygon(shp, Color(0, 0, 0, 0.16))
	# Rigging.
	for e in [-1.0, 1.0]:
		var end: Vector2 = p + dir * 112.0 * e
		cv.draw_line(end, Vector2(end.x - 60, g.SHIP_CY + e * g.HULL_HALF), Color(0.85, 0.8, 0.65, 0.45), 1.2, true)
	# Cloth with vertex-color shading: bright in the belly, dim at the edges.
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var cloth := Color(0.93, 0.89, 0.8)
	for i in 13:
		var f := i / 12.0
		pts.append(p - dir * 106 + dir * 212 * f + belly_dir * belly * sin(f * PI))
		cols.append(cloth.darkened(0.25).lerp(cloth.lightened(0.08), sin(f * PI)))
	for i in range(12, -1, -1):
		var f := i / 12.0
		pts.append(p - dir * 106 + dir * 212 * f + belly_dir * belly * 0.15 * sin(f * PI))
		cols.append(cloth.darkened(0.35))
	cv.draw_polygon(pts, cols)
	# Seams.
	for k in range(1, 6):
		var f := k / 6.0
		var a := p - dir * 106 + dir * 212 * f
		cv.draw_line(a + belly_dir * belly * 0.15 * sin(f * PI), a + belly_dir * belly * sin(f * PI), Color(0.55, 0.5, 0.42, 0.35), 1.2, true)
	# Yard and mast top.
	cv.draw_line(p - dir * 114, p + dir * 114, Color("3a2312"), 6.0, true)
	cv.draw_line(p - dir * 114 + LIGHT, p + dir * 114 + LIGHT, Color("8a5e34"), 2.0, true)
	_ball(p, 9, Color("7a5530"))
	# Pennant shows the TRUE wind, but tiny and only readable up close.
	var wa: float = lerpf(-1.1, 1.1, g.wind)
	var wdir := Vector2(-cos(wa * 0.5), sin(wa) * 0.6).normalized()
	var flag := PackedVector2Array([p, p + wdir * 22 + Vector2(0, -3), p + wdir * 22 + Vector2(0, 3)])
	cv.draw_colored_polygon(flag, Color("b3202a"))


func _paint_parrot() -> void:
	if g.parrot.is_empty():
		return
	var p: Vector2 = g.parrot["pos"]
	var flying: bool = g.parrot["state"] != "perch"
	var flap: float = sin(g.t * 22.0) if flying else sin(g.t * 3.0) * 0.2
	var tilt: float = sin(g.t * 2.3) * 0.4
	if flying:
		_ellipse(p + SHADOW_OFF * 4.0, 12, 7, 0.0, Color(0, 0, 0, 0.2))
	cv.draw_set_transform(p, tilt)
	var wing := Color("1f8a70")
	for k in [-1.0, 1.0]:
		var span: float = 20.0 if flying else 9.0
		var wp := PackedVector2Array([Vector2(k * 4, -2), Vector2(k * span, -6 - flap * 6), Vector2(k * (span - 4), 4), Vector2(k * 4, 5)])
		var wc := PackedColorArray([wing, wing.lightened(0.2), Color("2b59c3"), wing.darkened(0.3)])
		cv.draw_polygon(wp, wc)
	# Tail.
	cv.draw_colored_polygon(PackedVector2Array([Vector2(-3, 7), Vector2(0, 21), Vector2(3, 7)]), Color("c1121f"))
	cv.draw_colored_polygon(PackedVector2Array([Vector2(-1, 8), Vector2(0, 18), Vector2(1, 8)]), Color("2b59c3"))
	_ellipse(Vector2(0, 1), 6.5, 9.0, 0.0, Color("c1121f").darkened(0.3))
	_ellipse(Vector2(-1, -1), 5.0, 7.0, 0.0, Color("e63946"))
	_ball(Vector2(0, -8), 5.5, Color("e63946"), 3)
	cv.draw_circle(Vector2(1.5, -9.5), 2.4, Color(1, 1, 1, 0.9))
	cv.draw_circle(Vector2(2.0, -9.5), 1.2, Color.BLACK)
	cv.draw_colored_polygon(PackedVector2Array([Vector2(3, -9), Vector2(9, -6), Vector2(4, -4)]), Color("e9c46a"))
	cv.draw_colored_polygon(PackedVector2Array([Vector2(3, -6), Vector2(7, -5), Vector2(4, -4)]), Color("2b2b2b"))
	cv.draw_set_transform(Vector2.ZERO)


func _paint_effects(air: bool) -> void:
	for e in g.effects:
		var f: float = e["t"] / e["life"]
		var p: Vector2 = e["pos"]
		match e["kind"]:
			"boom":
				if not air:
					continue
				# Smoke billows outlast the fireball.
				for k in 6:
					var a := k * TAU / 6.0 + p.x
					var sp := p + Vector2(cos(a), sin(a)) * 26.0 * f + Vector2(0, -12.0 * f)
					cv.draw_circle(sp, 8.0 + 16.0 * f, Color(0.32, 0.3, 0.28, 0.45 * (1.0 - f)))
				var fire: float = clamp(1.0 - f * 2.2, 0.0, 1.0)
				if fire > 0:
					cv.draw_circle(p, 12 + 26 * f, Color(0.95, 0.45, 0.1, 0.75 * fire))
					cv.draw_circle(p, 7 + 15 * f, Color(1.0, 0.8, 0.35, 0.85 * fire))
					cv.draw_circle(p, 3 + 6 * f, Color(1, 1, 0.9, fire))
			"spray", "splash":
				if air:
					continue
				for k in 10:
					var a := k * TAU / 10.0
					var dist := 34.0 * f * (0.7 + 0.3 * sin(k * 3.3))
					cv.draw_circle(p + Vector2(cos(a), sin(a)) * dist, 3.5 * (1 - f) + 1, Color(0.82, 0.93, 1, 1 - f))
				cv.draw_arc(p, 6 + 30 * f, 0, TAU, 24, Color(1, 1, 1, 0.6 * (1 - f)), 2.0)
			"pump":
				if air:
					continue
				var out := Vector2(p.x, g.SHIP_CY + g.HULL_HALF + 14)
				for k in 4:
					cv.draw_circle(out + Vector2(sin(k * 2.0) * 6, 26 * f + k * 4), 4 * (1 - f) + 1.5, Color(0.7, 0.88, 1, 1 - f))
			"shot":
				if not air:
					continue
				var to: Vector2 = e["to"]
				var bp := p.lerp(to, min(1.0, f * 1.6))
				for k in 5:
					var sp2 := p.lerp(bp, k / 5.0)
					cv.draw_circle(sp2, 5 + k, Color(0.8, 0.78, 0.75, 0.25 * (1 - f)))
				_ball(bp, 5, Color("2a2a2a"), 2)
				cv.draw_circle(p, 14 * (1 - f), Color(1, 0.75, 0.3, 0.8 * (1 - f)))


# ============================================================================
# Layer: weather (rain over everything in the world, under the grade)
# ============================================================================

func _paint_weather() -> void:
	if g.phase == g.Phase.LOBBY:
		return
	if g.route == "north":
		_paint_snow(g.event == "storm")
		return
	if g.event != "storm":
		return
	for i in 140:
		var x: float = fposmod(i * 97.3 - g.t * 260.0, g.W + 200) - 100
		var y: float = fposmod(i * 53.1 + g.t * 950.0, g.H + 100) - 50
		cv.draw_line(Vector2(x, y), Vector2(x - 5, y + 16), Color(0.75, 0.82, 0.95, 0.28), 1.2)
	for i in 30:
		var sx: float = fposmod(i * 211.7 + floor(g.t * 6.0) * 37.0, g.W)
		var sy: float = fposmod(i * 131.3 + floor(g.t * 6.0) * 53.0, g.H)
		var ph: float = fmod(g.t * 6.0, 1.0)
		cv.draw_arc(Vector2(sx, sy), 2.0 + ph * 5.0, 0, TAU, 10, Color(0.85, 0.9, 1.0, 0.35 * (1.0 - ph)), 1.0)


# ============================================================================
# HUD (above the grade so text stays crisp)
# ============================================================================

func _paint_hud() -> void:
	_paint_hud_main()
	if g.settings_open:
		_paint_settings()
		if g.achievements_open:
			_paint_achievements()
	_paint_toasts()


func _paint_hud_main() -> void:
	var off: Vector2 = world.position
	match g.phase:
		g.Phase.LOBBY:
			_paint_lobby()
			return
	_paint_world_labels(off)
	_paint_station_panels(off)
	_paint_fog_info()
	_paint_bar()
	if g.touring and g.phase == g.Phase.VOYAGE:
		_paint_tour(off)
	if g.phase == g.Phase.REVEAL:
		_paint_reveal()
	elif g.phase == g.Phase.END:
		_paint_end()
	if g.paused:
		_paint_pause()


func _paint_world_labels(off: Vector2) -> void:
	for k in g.stations:
		var st: Dictionary = g.stations[k]
		var p: Vector2 = st["pos"] + off
		var manned: bool = st["manned"] >= 0
		var label: String = g.STATION_INFO[k]["label"]
		var burning: bool = g._station_burning(k)
		if burning:
			label += " (ON FIRE)"
		elif st["jam"] > 0:
			label += " (JAMMED)"
		var ly := p.y + 50.0
		if k == "cannon_top":
			ly = p.y - 36.0
		elif k == "cannon_bot":
			ly = p.y - 40.0
		elif k == "sails":
			ly = p.y + 64.0
		var col := Color("ffd166") if manned else Color(1, 1, 1, 0.78)
		if st["jam"] > 0 or burning:
			col = Color("ff6b6b")
		_txt(label, Vector2(p.x, ly), 12, col, 3)
		if manned:
			var hy := ly + 14.0 if k != "cannon_top" else ly - 14.0
			_txt(g.STATION_INFO[k]["hint"], Vector2(p.x, hy), 11, Color(1, 1, 1, 0.65), 3)
	if g.mode == "mutiny":
		for s in g.sailors:
			if s.alive and s.accuse >= 0 and g.sailors[s.accuse].alive:
				_dashed(s.pos + off, g.sailors[s.accuse].pos + off, Color(s.color, 0.75))
	for s in g.sailors:
		if not s.alive:
			continue
		var p2: Vector2 = s.pos + off
		_txt("P%d" % (s.idx + 1), p2 + Vector2(0, -26), 13, s.color, 4)
		if g.phase == g.Phase.VOYAGE:
			var hint: String = g.act_hint(s)
			if hint != "":
				_prompt(hint, p2 + Vector2(0, 44))
			elif s.station != "" and g.t - s.station_t < 4.0:
				_prompt("%s: leave" % g.button_name(s.device, "spc"), p2 + Vector2(0, 44))
		if g.mode == "mutiny":
			if s.spc_hold > 0.4 and not s.spc_fired:
				cv.draw_arc(p2, 27, -PI / 2, -PI / 2 + TAU * clamp(s.spc_hold / g.SABOTAGE_TIME, 0, 1), 24, Color(1, 1, 1, 0.75), 3.0)
			var votes := 0
			for o in g.sailors:
				if o.alive and o.accuse == s.idx:
					votes += 1
			for v in votes:
				_skull(p2 + Vector2(-10 * (votes - 1) + v * 20, -48))
	if not g.parrot.is_empty() and g.parrot["text_t"] > 0:
		_txt(g.parrot["text"], g.parrot["pos"] + off + Vector2(0, -26), 15, Color("e9ff70"), 5)
	for e in g.effects:
		if e["kind"] == "text":
			var f: float = e["t"] / e["life"]
			_txt(e["text"], e["pos"] + off + Vector2(0, -30 * f), 16, Color(e["color"], 1 - f * f), 4)


func _prompt(text: String, c: Vector2) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 14.0
	var r := Rect2(c - Vector2(w * 0.5, 13), Vector2(w, 18))
	cv.draw_rect(r, Color(0.03, 0.05, 0.08, 0.78))
	cv.draw_rect(r, Color(1, 0.82, 0.4, 0.55), false, 1.0)
	_txt(text, c + Vector2(0, 1), 12, Color(1, 0.93, 0.75), 0)


func _dashed(a: Vector2, b: Vector2, col: Color) -> void:
	var d := b - a
	var len := d.length()
	if len < 1.0:
		return
	var dir := d / len
	var x := fmod(g.t * 30.0, 14.0)
	while x < len - 8.0:
		cv.draw_line(a + dir * x, a + dir * min(x + 8.0, len), col, 2.0, true)
		x += 14.0
	cv.draw_colored_polygon(PackedVector2Array([b - dir * 18 + Vector2(-dir.y, dir.x) * 6, b - dir * 8, b - dir * 18 - Vector2(-dir.y, dir.x) * 6]), col)


func _skull(p: Vector2) -> void:
	cv.draw_circle(p, 7, Color(0.95, 0.93, 0.88))
	cv.draw_circle(p + Vector2(-2.5, -1), 1.9, Color.BLACK)
	cv.draw_circle(p + Vector2(2.5, -1), 1.9, Color.BLACK)
	cv.draw_rect(Rect2(p + Vector2(-3, 4), Vector2(6, 3)), Color(0.95, 0.93, 0.88))


## Hidden information: each gauge only appears while someone mans that station.
func _paint_station_panels(off: Vector2) -> void:
	if g._station_manned("sails"):
		var p := Vector2(530, g.SHIP_CY + g.HULL_HALF + 70) + off
		_panel(Rect2(p - Vector2(115, 26), Vector2(230, 52)))
		cv.draw_rect(Rect2(p - Vector2(100, 4), Vector2(200, 8)), Color(1, 1, 1, 0.2))
		var good: float = 1.0 - clamp(abs(g.trim - g.wind) / 0.45, 0.0, 1.0)
		var wx: float = p.x - 100 + 200 * g.wind
		var tx: float = p.x - 100 + 200 * g.trim
		cv.draw_colored_polygon(PackedVector2Array([Vector2(wx, p.y - 6), Vector2(wx - 8, p.y - 18), Vector2(wx + 8, p.y - 18)]), Color("8ecae6"))
		cv.draw_rect(Rect2(Vector2(tx - 3, p.y - 8), Vector2(6, 16)), Color("ffd166"))
		_txt("WIND vs SAIL TRIM   speed %d%%" % int(g.speed * 100), p + Vector2(0, 20), 11, Color.WHITE.lerp(Color("59cd90"), good), 0)
	if g._station_manned("pump"):
		var p2: Vector2 = g.stations["pump"]["pos"] + Vector2(-72, 0) + off
		_panel(Rect2(p2 - Vector2(16, 64), Vector2(32, 128)))
		var lvl: float = g.water / 100.0
		cv.draw_rect(Rect2(p2 + Vector2(-10, 58 - 116 * lvl), Vector2(20, 116 * lvl)), Color("3fa7d6").lerp(Color("e63946"), clamp(lvl * 1.4 - 0.5, 0.0, 1.0)))
		_txt("%d%%" % int(g.water), p2 + Vector2(0, -70), 13, Color.WHITE, 3)
	if g._station_manned("lookout") and g.event == "kraken" and g.kraken_warn > 0:
		_txt("BUBBLES BELOW... KRAKEN INCOMING!", g.stations["lookout"]["pos"] + off + Vector2(-60, -64), 15, Color("cdb4ff"), 4)


func _paint_fog_info() -> void:
	if g.phase != g.Phase.VOYAGE and g.phase != g.Phase.END:
		return
	if g._station_manned("lookout"):
		for rock in g.rocks:
			if rock["x"] > g.W:
				var sy: float = clamp(rock["wy"] - g.ship_y + g.SHIP_CY, 70.0, g.H - 20.0)
				var dist: float = (rock["x"] - g.W) / 10.0
				cv.draw_colored_polygon(PackedVector2Array([Vector2(g.W - 6, sy), Vector2(g.W - 26, sy - 10), Vector2(g.W - 26, sy + 10)]), Color("ff6b6b"))
				_txt("ROCK %dm" % int(dist), Vector2(g.W - 70, sy + 5), 12, Color("ff6b6b"), 3)
	else:
		_txt("FOG", Vector2(g.FOG_X + 85, g.SHIP_CY - 10), 28, Color(0.25, 0.3, 0.35, 0.8), 0)
		_txt("(nobody on lookout)", Vector2(g.FOG_X + 85, g.SHIP_CY + 14), 12, Color(0.25, 0.3, 0.35, 0.8), 0)


func _paint_bar() -> void:
	cv.draw_rect(Rect2(0, 0, g.W, 54), Color(0.02, 0.03, 0.05, 0.6))
	cv.draw_line(Vector2(0, 54), Vector2(g.W, 54), Color("c9a227", 0.5), 1.0)
	var bx := 220.0
	var bw := 740.0
	var prog: float = clamp(g.distance / g.goal, 0, 1)
	# A rope-and-chart style voyage line.
	cv.draw_rect(Rect2(bx, 22, bw, 8), Color(0.85, 0.78, 0.6, 0.18))
	for i in 21:
		cv.draw_line(Vector2(bx + i * bw / 20.0, 20), Vector2(bx + i * bw / 20.0, 32), Color(0.85, 0.78, 0.6, 0.25), 1.0)
	cv.draw_rect(Rect2(bx, 22, bw * prog, 8), Color("59cd90"))
	_ball(Vector2(bx + bw * prog, 26), 8, Color("9a6a3a"), 3)
	_txt("PORT", Vector2(bx + bw + 30, 32), 14, Color("59cd90"), 3)
	_txt(g.game_title.to_upper(), Vector2(105, 33), 18, Color("ffd166"), 4)
	var mode_label: String = ("MUTINY" if g.mode == "mutiny" else "CHAOS CREW") + " · " + g.DIFFICULTIES[g.difficulty]["label"] + (" · NORTH" if g.route == "north" else "")
	_txt(mode_label, Vector2(g.W - 95, 33), 12, Color("ff9f9f") if g.mode == "mutiny" else Color("8ecae6"), 3)
	if g.water > 60.0 and g.phase == g.Phase.VOYAGE:
		_txt("WE'RE TAKING ON WATER!", Vector2(g.W * 0.5, 82), 20 + int(sin(g.t * 10.0) * 2.0), Color("ff6b6b"), 5)
	if g.banner_time > 0 and g.phase != g.Phase.END:
		var a: float = clamp(g.banner_time, 0.0, 1.0)
		_txt(g.banner, Vector2(g.W * 0.5, 150), 26, Color(1, 1, 1, a), 6)
	if g.phase == g.Phase.VOYAGE and not g.paused:
		_txt("ACT: grab station / patch / unjam / shoo parrot     SPECIAL tap: leave station, %s     START / ESC: pause" % ("accuse" if g.mode == "mutiny" else "shove"), Vector2(g.W * 0.5, g.H - 12), 12, Color(1, 1, 1, 0.6), 3)


func _paint_lobby() -> void:
	cv.draw_rect(Rect2(0, 0, g.W, g.H), Color(0.02, 0.04, 0.07, 0.62))
	_txt(g.game_title.to_upper(), Vector2(g.W * 0.5, 110), 72, Color("ffd166"), 10)
	_txt("one rickety ship  ·  one station each  ·  nobody sees the whole picture", Vector2(g.W * 0.5, 150), 20, Color.WHITE, 4)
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
		var col := i % 4
		var row := i / 4
		var c := Vector2(g.W * 0.5 - 330 + col * 220, 360 + row * 125)
		var rect := Rect2(c - Vector2(100, 45), Vector2(200, 100))
		if i < g.sailors.size():
			var s = g.sailors[i]
			_panel(rect, s.color)
			cv.draw_rect(rect, Color(s.color, 0.18))
			_ball(c + Vector2(0, -8), 17, s.color)
			_ball(c + Vector2(0, -12), 7, SKIN_TONES[i % SKIN_TONES.size()], 3)
			_txt("P%d" % (i + 1), c + Vector2(0, 30), 18, Color.WHITE, 4)
			_txt(g._device_label(s.device), c + Vector2(0, 48), 11, Color(1, 1, 1, 0.8), 3)
		else:
			_panel(rect, Color(1, 1, 1, 0.4))
			_txt("press ACT to join", c + Vector2(0, 6), 14, Color(1, 1, 1, 0.45), 0)
	var start_msg := ("[SPACE / Start] set sail" if g.settings["tour_done"] else "[SPACE / Start] training voyage (first time aboard)") if g.sailors.size() > 0 else "Join with: E (WASD)  ·  O (IJKL)  ·  . (Arrows)  ·  Numpad 9  ·  gamepad A"
	_txt(start_msg, Vector2(g.W * 0.5, 620), 20, Color("ffd166") if g.sailors.size() > 0 else Color.WHITE, 5)
	var sub := "SPECIAL (Q / U / / / Numpad 7 / pad B) leaves the lobby"
	if g.sailors.size() > 0:
		sub = ("Replay the training voyage any time from settings (F3 / RB)." if g.settings["tour_done"] else "A two-minute guided tour of the ship. You can skip it from the pause menu.") + "      " + sub
	_txt(sub, Vector2(g.W * 0.5, 650), 12, Color(1, 1, 1, 0.5), 3)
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
			_txt("Sink the ship. Don't get thrown overboard.", Vector2(g.W * 0.5, 460), 18, Color.WHITE, 4)
		else:
			_txt("YOU ARE LOYAL CREW", Vector2(g.W * 0.5, 330), 52, Color("59cd90"), 8)
			_txt("Reach port. Watch for jammed stations and fresh leaks.", Vector2(g.W * 0.5, 410), 18, Color.WHITE, 4)
			_txt("Tap SPECIAL next to a suspect to accuse. Majority vote = overboard.", Vector2(g.W * 0.5, 440), 18, Color.WHITE, 4)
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


## Word-wraps text to a pixel width for the given font size.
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


## Training voyage: the current instruction card, plus a pointer at the thing to do.
func _paint_tour(off: Vector2) -> void:
	var tour = g.tour
	if tour == null or tour.finished():
		return
	var cur: Dictionary = tour.current()
	var done: bool = tour.done_t >= 0.0
	var lines := _wrap(tour.text(), 700.0, 17)
	var h: float = 44.0 + lines.size() * 22.0
	var r: Rect2 = Rect2(g.W * 0.5 - 380, 62, 760, h)
	_panel(r, Color("59cd90") if done else Color("ffd166"))
	var head := "TRAINING %d/%d  ·  %s" % [tour.step + 1, tour.total(), cur["title"].to_upper()]
	_txt(head, Vector2(g.W * 0.5, r.position.y + 22), 15, Color("59cd90") if done else Color("ffd166"), 3)
	for i in lines.size():
		_txt(lines[i], Vector2(g.W * 0.5, r.position.y + 46 + i * 22), 17, Color(1, 1, 1, 0.55 if done else 1.0), 3)
	# Progress pips along the bottom edge.
	var n: int = tour.total()
	for i in n:
		var px: float = g.W * 0.5 - (n - 1) * 9.0 + i * 18.0
		var c: Color = Color("59cd90") if i < tour.step or (i == tour.step and done) else (Color("ffd166") if i == tour.step else Color(1, 1, 1, 0.25))
		cv.draw_circle(Vector2(px, r.end.y), 4.0, c)
	_txt("Start / ESC: pause, then Tab / Select to skip", Vector2(g.W * 0.5, r.end.y + 20), 11, Color(1, 1, 1, 0.5), 3)
	var tp = tour.target_pos()
	if tp != null:
		var p: Vector2 = tp + off
		var pulse := 0.5 + 0.5 * sin(g.t * 6.0)
		cv.draw_arc(p, 30.0 + 6.0 * pulse, 0, TAU, 40, Color(1, 0.82, 0.4, 0.5 + 0.4 * pulse), 3.0, true)
		var tip := p + Vector2(0, -40 - 8.0 * pulse)
		cv.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-12, -18), tip + Vector2(12, -18)]), Color("ffd166"))
		cv.draw_rect(Rect2(tip + Vector2(-4, -34), Vector2(8, 17)), Color("ffd166"))


func _paint_settings() -> void:
	cv.draw_rect(Rect2(0, 0, g.W, g.H), Color(0, 0, 0, 0.6))
	var r := Rect2(g.W * 0.5 - 300, 110, 600, 520)
	cv.draw_rect(r, Color(0.03, 0.04, 0.06, 0.95))
	_panel(r)
	_txt("SETTINGS", Vector2(g.W * 0.5, 155), 34, Color("ffd166"), 6)
	for i in g.SETTINGS_ITEMS.size():
		var item: Dictionary = g.SETTINGS_ITEMS[i]
		var y: float = 205.0 + i * 42.0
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
	_txt("Up/Down: choose     Left/Right: change     ACT: select     [F3 / RB / ESC] close", Vector2(g.W * 0.5, 610), 13, Color(1, 1, 1, 0.6), 0)


# ============================================================================
# Fire, ice and snow
# ============================================================================

func _paint_scorch(f: Dictionary) -> void:
	var p: Vector2 = f["pos"]
	var r: float = 16.0 + 18.0 * f["size"]
	var pts := PackedVector2Array()
	for i in 14:
		var a := i * TAU / 14.0
		pts.append(p + Vector2(cos(a), sin(a)) * r * (0.75 + 0.3 * sin(f["seed"] * 20.0 + i * 2.1)))
	cv.draw_colored_polygon(pts, Color(0.06, 0.03, 0.02, 0.6))
	# Warm light spilling on the planks.
	for i in 4:
		cv.draw_circle(p, r * (1.4 + i * 0.5), Color(1.0, 0.5, 0.15, 0.07 * f["size"]))


func _paint_fire(f: Dictionary) -> void:
	var p: Vector2 = f["pos"]
	var sz: float = f["size"]
	var sd: float = f["seed"]
	for k in 14:
		var ph := fmod(g.t * (1.6 + 0.4 * sin(k * 3.7)) + k / 14.0 + sd, 1.0)
		var spread := (sin(k * 2.39 + sd * 9.0)) * 24.0 * sz
		var c := p + Vector2(spread * (1.0 - ph * 0.5), -ph * 56.0 * sz + 8.0)
		var r := (15.0 + 7.0 * sin(k)) * sz * (1.0 - ph) + 3.0
		var col := Color(1.0, 0.85, 0.4).lerp(Color(0.95, 0.3, 0.05), ph)
		cv.draw_circle(c, r, Color(col, 0.85 * (1.0 - ph * 0.7)))
	cv.draw_circle(p + Vector2(0, 4), 11.0 * sz + 3.0, Color(1, 0.97, 0.8, 0.9))
	if f["douse"] > 0:
		for k in 6:
			var a: float = g.t * 9.0 + k
			cv.draw_circle(p + Vector2(cos(a), sin(a)) * 14.0 * sz, 3.0, Color(0.8, 0.9, 1.0, 0.8))


func _paint_smoke(f: Dictionary) -> void:
	var p: Vector2 = f["pos"]
	var sz: float = f["size"]
	for k in 6:
		var ph := fmod(g.t * 0.35 + k / 6.0 + f["seed"], 1.0)
		var c := p + Vector2(40.0 * ph + sin(g.t + k) * 8.0, -70.0 * ph - 10.0)
		cv.draw_circle(c, (10.0 + 26.0 * ph) * sz, Color(0.2, 0.19, 0.18, 0.35 * (1.0 - ph) * sz))


func _paint_iceberg(rock: Dictionary) -> void:
	var p := Vector2(rock["x"], rock["wy"] - g.ship_y + g.SHIP_CY)
	var r: float = rock["r"]
	var sd: float = rock["seed"]
	# Submerged bulk shows as a pale turquoise halo under the water.
	_ellipse(p + Vector2(6, 8), r * 1.6, r * 1.45, sd, Color(0.45, 0.8, 0.85, 0.28))
	_ellipse(p + SHADOW_OFF * 1.6, r * 1.05, r * 0.95, 0.0, Color(0, 0.05, 0.1, 0.3))
	for i in 16:
		var a := i * TAU / 16.0 + sd * 10.0
		var wob := 1.12 + 0.1 * sin(g.t * 2.5 + i * 1.7)
		cv.draw_circle(p + Vector2(cos(a), sin(a)) * r * wob, 2.5 + 2.0 * (0.5 + 0.5 * sin(g.t * 3.0 + i)), Color(0.95, 0.98, 1.0, 0.5))
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	for i in 9:
		var a := i * TAU / 9.0
		var jitter := 0.78 + 0.3 * sin(sd * 40.0 + i * 2.9)
		var dir := Vector2(cos(a), sin(a))
		pts.append(p + dir * r * jitter)
		var lit: float = clamp(0.5 + dir.dot(LIGHT.normalized()) * 0.6, 0.0, 1.0)
		cols.append(Color(0.55, 0.75, 0.85).lerp(Color(0.97, 0.99, 1.0), lit))
	cv.draw_polygon(pts, cols)
	# Sharp facets catching the light.
	for k in 3:
		var a0 := sd * 7.0 + k * 2.1
		var tri := PackedVector2Array([p + Vector2(cos(a0), sin(a0)) * r * 0.2, p + Vector2(cos(a0 + 0.9), sin(a0 + 0.9)) * r * 0.75, p + Vector2(cos(a0 + 1.7), sin(a0 + 1.7)) * r * 0.6])
		cv.draw_colored_polygon(tri, Color(1, 1, 1, 0.18 + 0.12 * k))
	cv.draw_line(p + LIGHT * r * 0.6, p + LIGHT * r * 0.1, Color(1, 1, 1, 0.7), 2.0)


func _paint_snow(blizzard: bool) -> void:
	var n := 220 if blizzard else 70
	var drift := 160.0 if blizzard else 40.0
	for i in n:
		var x: float = fposmod(i * 97.3 - g.t * (drift + (i % 5) * 12.0), g.W + 100) - 50
		var y: float = fposmod(i * 53.1 + g.t * (60.0 + (i % 7) * 12.0), g.H + 40) - 20
		x += sin(g.t * 1.3 + i) * 6.0
		cv.draw_circle(Vector2(x, y), 1.2 + (i % 3) * 0.7, Color(1, 1, 1, 0.75 if blizzard else 0.55))
	if blizzard:
		cv.draw_rect(Rect2(-40, -40, g.W + 80, g.H + 80), Color(0.85, 0.9, 0.95, 0.12))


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
