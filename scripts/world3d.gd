extends Node3D
## The 3D world of Hull of a Time.
##
## game.gd simulates everything on a flat deck plan; this file builds the ship,
## sea, sky and creatures around that plan and keeps them in sync every frame.
## It also owns the split screen: one first-person camera per sailor, each in
## its own pane, plus a cinematic camera for the lobby and the end screens.
##
## Art direction: "cartoon-realistic". Chunky, friendly shapes and proportions,
## lit and shaded like the real thing: sun shadows, wet planks, fresnel on the
## water, fog that actually hides the sea. Every mesh is built here in code.

const S := 0.025           # metres per deck unit
const CX := 540.0          # deck-plan x that sits at the ship's middle
const DECK_Y := 1.5        # deck height above the calm waterline
const EYE := 1.55
const Crew = preload("res://scripts/crew.gd")
const RAIL_H := 0.95
const NEST_Y := 7.2        # crow's nest floor above the deck
const PROW_X := 1050.0     # deck-plan x of the very tip of the prow
const FORE_H := 0.5        # height of the raised foredeck
const LAYER_WORLD := 1
const LAYER_LOOKOUT := 2   # things only the lookout can see
const LAYER_BODY0 := 4     # sailor i's own body sits on LAYER_BODY0 << i

const SKIN_TONES := [
	Color("e8b98e"), Color("8d5a3b"), Color("c99066"), Color("f3d2b3"),
	Color("6b4430"), Color("d7a57a"), Color("a86f4c"), Color("f0c9a0"),
]

var g
var ship: Node3D
var sun: DirectionalLight3D
var sky_mat: ShaderMaterial
var sky: Sky
var ocean_mat: ShaderMaterial
var hull_mat: ShaderMaterial
var deck_mat: ShaderMaterial
var sail_mat: ShaderMaterial
var mats := {}
var puff_tex: GradientTexture2D

var yard: Node3D
var pennant: Node3D
var wheel: Node3D
var pump_lever: Node3D
var cannons := {}
var jam_nodes := {}
var station_labels := {}
var flood: MeshInstance3D
var lantern: OmniLight3D
var rain: CPUParticles3D
var snow: CPUParticles3D
var kraken_omen: Node3D
var island: Node3D
var beacon: Node3D
var parrot_node: Node3D
var parrot_label: Label3D
var kraken_head: Node3D
var kraken_rise := 0.0
var kraken_side := 1.0

var sailor_nodes := {}
var rock_nodes := {}
var leak_nodes := {}
var fire_nodes := {}
var tentacle_nodes := {}
var effect_nodes := {}
var rock_meshes: Array = []
var ice_meshes: Array = []
var _vid := 0

var view_root: Control
var views: Array = []
var active_views := 0
var storm_amt := 0.0
var north_amt := 0.0
var flash := 0.0
var roll_kick := 0.0
var sink := 0.0
var shadows_on := true
var _pix_scale := 1.0
## Photo mode for trailers and key art: one free camera instead of the panes.
var cinema := false
var cinema_from = null
var cinema_at := Vector3(0, 4, 0)


class Pane:
	var vp: SubViewport
	var rect: TextureRect
	var cam: Camera3D
	var env: Environment
	var area := Rect2()
	var pos := Vector3.ZERO
	var fresh := true
	var sailor := -1   # index into g.sailors, or -1 for the cinematic camera


## Collects primitive shapes per material and bakes each group into one mesh,
## so the whole ship is a handful of draw calls.
class Kit:
	var tools := {}

	func add(mesh: Mesh, xf: Transform3D, mat: Material) -> void:
		if not tools.has(mat):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			tools[mat] = st
		(tools[mat] as SurfaceTool).append_from(mesh, 0, xf)

	func box(size: Vector3, pos: Vector3, mat: Material, basis := Basis.IDENTITY) -> void:
		var m := BoxMesh.new()
		m.size = size
		add(m, Transform3D(basis, pos), mat)

	func cyl(r_top: float, r_bot: float, h: float, pos: Vector3, mat: Material, basis := Basis.IDENTITY, segs := 14) -> void:
		var m := CylinderMesh.new()
		m.top_radius = r_top
		m.bottom_radius = r_bot
		m.height = h
		m.radial_segments = segs
		m.rings = 1
		add(m, Transform3D(basis, pos), mat)

	func ball(r: float, pos: Vector3, mat: Material, scale := Vector3.ONE, basis := Basis.IDENTITY) -> void:
		var m := SphereMesh.new()
		m.radius = r
		m.height = r * 2.0
		m.radial_segments = 16
		m.rings = 8
		add(m, Transform3D(basis * Basis.from_scale(scale), pos), mat)

	func capsule(r: float, h: float, pos: Vector3, mat: Material, basis := Basis.IDENTITY) -> void:
		var m := CapsuleMesh.new()
		m.radius = r
		m.height = h
		m.radial_segments = 12
		m.rings = 4
		add(m, Transform3D(basis, pos), mat)

	func torus(r_in: float, r_out: float, pos: Vector3, mat: Material, basis := Basis.IDENTITY) -> void:
		var m := TorusMesh.new()
		m.inner_radius = r_in
		m.outer_radius = r_out
		m.rings = 20
		m.ring_segments = 8
		add(m, Transform3D(basis, pos), mat)

	## A cylinder running from a to b.
	func rod(a: Vector3, b: Vector3, r: float, mat: Material, r2 := -1.0) -> void:
		var d := b - a
		if d.length() < 0.001:
			return
		cyl(r if r2 < 0.0 else r2, r, d.length(), (a + b) * 0.5, mat, basis_y(d), 8)

	static func basis_y(dir: Vector3) -> Basis:
		var y := dir.normalized()
		var x := y.cross(Vector3.FORWARD)
		if x.length() < 0.01:
			x = y.cross(Vector3.RIGHT)
		x = x.normalized()
		return Basis(x, y, x.cross(y))

	func commit(parent: Node3D, shadows := true) -> void:
		for mat in tools:
			var mi := MeshInstance3D.new()
			mi.mesh = (tools[mat] as SurfaceTool).commit()
			mi.material_override = mat
			if not shadows:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(mi)


# ============================================================================
# Setup
# ============================================================================

func setup(game, pane_parent: Control) -> void:
	g = game
	view_root = pane_parent
	_make_materials()
	_make_sky_and_sun()
	_make_ocean()
	ship = Node3D.new()
	add_child(ship)
	_build_hull()
	_build_fittings()
	_build_stations()
	_build_weather()
	_build_extras()
	for i in 4:
		rock_meshes.append(_rock_mesh(100 + i, false))
	for i in 3:
		ice_meshes.append(_rock_mesh(200 + i, true))
	for i in 8:
		_make_pane(i)


func to3(p: Vector2, h: float = 0.0) -> Vector3:
	return Vector3((p.y - g.SHIP_CY) * S, DECK_Y + h, -(p.x - CX) * S)


func _std(col: Color, rough := 0.7, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m


func _glow(col: Color, energy := 2.0) -> StandardMaterial3D:
	var m := _std(col, 0.5)
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	return m


func _soft(col: Color, additive := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = col
	m.albedo_texture = puff_tex
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m


func _make_materials() -> void:
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.set_color(1, Color(1, 1, 1, 0))
	grad.add_point(0.55, Color(1, 1, 1, 0.75))
	puff_tex = GradientTexture2D.new()
	puff_tex.gradient = grad
	puff_tex.fill = GradientTexture2D.FILL_RADIAL
	puff_tex.fill_from = Vector2(0.5, 0.5)
	puff_tex.fill_to = Vector2(1.0, 0.5)
	puff_tex.width = 64
	puff_tex.height = 64

	var wood := load("res://shaders/wood3d.gdshader")
	hull_mat = ShaderMaterial.new()
	hull_mat.shader = wood
	hull_mat.set_shader_parameter("mode", 1.0)
	hull_mat.set_shader_parameter("base", Color(0.5, 0.31, 0.17))
	hull_mat.set_shader_parameter("plank", 0.3)
	hull_mat.set_shader_parameter("paint_lo", DECK_Y - 0.25)
	hull_mat.set_shader_parameter("paint_hi", DECK_Y + 0.52)
	hull_mat.set_shader_parameter("trim_y", DECK_Y + RAIL_H - 0.14)
	hull_mat.set_shader_parameter("waterline", 0.1)
	deck_mat = ShaderMaterial.new()
	deck_mat.shader = wood
	deck_mat.set_shader_parameter("mode", 0.0)
	deck_mat.set_shader_parameter("base", Color(0.66, 0.47, 0.28))
	sail_mat = ShaderMaterial.new()
	sail_mat.shader = load("res://shaders/sail.gdshader")

	mats["wood"] = _std(Color(0.45, 0.29, 0.16), 0.75)
	mats["wood_dark"] = _std(Color(0.26, 0.16, 0.09), 0.8)
	mats["wood_light"] = _std(Color(0.68, 0.5, 0.3), 0.7)
	mats["iron"] = _std(Color(0.13, 0.14, 0.16), 0.42, 0.85)
	mats["brass"] = _std(Color(0.9, 0.68, 0.25), 0.28, 1.0)
	mats["rope"] = _std(Color(0.74, 0.65, 0.45), 0.95)
	mats["cloth_red"] = _std(Color(0.72, 0.13, 0.16), 0.9)
	mats["pants"] = _std(Color(0.17, 0.2, 0.3), 0.85)
	mats["boot"] = _std(Color(0.12, 0.08, 0.06), 0.55)
	mats["white"] = _std(Color(0.96, 0.96, 0.94), 0.35)
	mats["black"] = _std(Color(0.03, 0.03, 0.03), 0.3)
	mats["hole"] = _std(Color(0.02, 0.015, 0.01), 1.0)
	mats["kraken"] = _std(Color(0.52, 0.16, 0.36), 0.22)
	mats["kraken"].rim_enabled = true
	mats["kraken"].rim = 0.6
	mats["sucker"] = _std(Color(0.95, 0.74, 0.76), 0.3)
	mats["rock"] = _std(Color(1, 1, 1), 0.88)
	mats["rock"].vertex_color_use_as_albedo = true
	mats["ice"] = _std(Color(1, 1, 1), 0.12)
	mats["ice"].vertex_color_use_as_albedo = true
	mats["ice"].emission_enabled = true
	mats["ice"].emission = Color(0.25, 0.5, 0.6)
	mats["ice"].emission_energy_multiplier = 0.35
	mats["ice"].rim_enabled = true
	mats["foam"] = _std(Color(0.95, 0.98, 1.0, 0.55), 0.6)
	mats["foam"].transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mats["flood"] = _std(Color(0.08, 0.3, 0.36, 0.55), 0.2)
	mats["flood"].transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mats["gold_glow"] = _glow(Color(1.0, 0.8, 0.3), 2.5)
	mats["lantern"] = _glow(Color(1.0, 0.72, 0.35), 3.0)
	mats["parrot_red"] = _std(Color(0.88, 0.16, 0.18), 0.6)
	mats["parrot_green"] = _std(Color(0.12, 0.6, 0.42), 0.6)
	mats["parrot_blue"] = _std(Color(0.17, 0.35, 0.8), 0.6)
	mats["beak"] = _std(Color(0.95, 0.78, 0.3), 0.4)
	mats["omen"] = _std(Color(0.1, 0.02, 0.14, 0.6), 0.3)
	mats["omen"].transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mats["spray"] = _soft(Color(0.9, 0.96, 1.0, 0.85))
	mats["smoke"] = _soft(Color(0.2, 0.19, 0.18, 0.55))
	mats["flame"] = _soft(Color(1.0, 0.75, 0.35, 0.9), true)
	mats["snow"] = _soft(Color(1, 1, 1, 0.9))
	mats["rain"] = StandardMaterial3D.new()
	mats["rain"].shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mats["rain"].transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mats["rain"].albedo_color = Color(0.8, 0.87, 1.0, 0.4)


func _make_sky_and_sun() -> void:
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/sky.gdshader")
	sky = Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_64
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 42.0
	sun.shadow_bias = 0.06
	sun.shadow_blur = 1.4
	add_child(sun)
	# Low sun ahead and to port: a sparkling path on the water, backlit sails.
	sun.look_at_from_position(Vector3(-0.55, 0.62, -0.7) * 10.0, Vector3.ZERO, Vector3.UP)


func _make_env() -> Environment:
	var e := Environment.new()
	e.background_mode = Environment.BG_SKY
	e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 1.25
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_white = 5.0
	e.glow_enabled = true
	e.glow_intensity = 0.55
	e.glow_bloom = 0.08
	e.glow_hdr_threshold = 1.1
	e.adjustment_enabled = true
	e.adjustment_saturation = 1.18
	e.adjustment_contrast = 1.06
	e.fog_enabled = true
	e.fog_mode = Environment.FOG_MODE_DEPTH
	e.fog_density = 1.0
	e.fog_depth_curve = 1.0
	e.fog_depth_begin = 8.0
	e.fog_depth_end = 40.0
	e.fog_sky_affect = 0.5
	return e


func _make_ocean() -> void:
	ocean_mat = ShaderMaterial.new()
	ocean_mat.shader = load("res://shaders/ocean3d.gdshader")
	ocean_mat.set_shader_parameter("hull", Vector4(g.HULL_HALF * S + 0.25, (CX - g.STERN_X) * S, -(g.BOW_BASE_X - CX) * S, -(PROW_X - CX) * S - 0.4))
	var plane := PlaneMesh.new()
	plane.size = Vector2(640, 640)
	plane.subdivide_width = 230
	plane.subdivide_depth = 230
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.material_override = ocean_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 8.0
	add_child(mi)


# ============================================================================
# The ship
# ============================================================================

## Walkable half-width of the deck at deck-plan x (matches game._clamp_deck).
func _half(x: float) -> float:
	if x > g.BOW_BASE_X:
		return g.HULL_HALF * (g.BOW_TIP_X - x) / (g.BOW_TIP_X - g.BOW_BASE_X)
	if x < g.STERN_X + 18.0:
		return g.HULL_HALF - 18.0 + (x - g.STERN_X)
	return g.HULL_HALF


## Half-width of the hull you can see. Same as the walkable deck except at the
## bow, where a rounded prow wraps around the pointed walkable area.
func _vhalf(x: float) -> float:
	if x <= g.BOW_BASE_X:
		return _half(x)
	var f: float = clampf((x - g.BOW_BASE_X) / (PROW_X - g.BOW_BASE_X), 0.0, 1.0)
	return g.HULL_HALF * sqrt(1.0 - f * f)


func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, out: Vector3) -> void:
	# Godot's front faces wind clockwise; flip so the face looks along `out`.
	if (c - a).cross(b - a).dot(out) < 0.0:
		var tmp := b
		b = c
		c = tmp
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3) -> void:
	_tri(st, a, b, c, out)
	_tri(st, a, c, d, out)


func _build_hull() -> void:
	var xs: Array[float] = [g.STERN_X]
	var x: float = g.STERN_X + 18.0
	while x < g.BOW_BASE_X:
		xs.append(x)
		x += 50.0
	for bx in [900.0, 925.0, 950.0, 975.0, 1000.0, 1020.0, 1035.0, 1045.0, PROW_X]:
		xs.append(bx)
	var wall := 0.2
	var top := DECK_Y + RAIL_H
	var hull := SurfaceTool.new()
	hull.begin(Mesh.PRIMITIVE_TRIANGLES)
	var deck := SurfaceTool.new()
	deck.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in xs.size() - 1:
		var z0 := -(xs[i] - CX) * S
		var z1 := -(xs[i + 1] - CX) * S
		var w0 := _vhalf(xs[i]) * S
		var w1 := _vhalf(xs[i + 1]) * S
		var d0 := _half(xs[i]) * S
		var d1 := _half(xs[i + 1]) * S
		# The stem rises toward the bow for a jaunty sheer line.
		var r0 := top + maxf(0.0, xs[i] - 820.0) * 0.004
		var r1 := top + maxf(0.0, xs[i + 1] - 820.0) * 0.004
		if d0 > 0.0:
			_quad(deck, Vector3(-d0, DECK_Y, z0), Vector3(d0, DECK_Y, z0), Vector3(d1, DECK_Y, z1), Vector3(-d1, DECK_Y, z1), Vector3.UP)
		for side in [-1.0, 1.0]:
			var out := Vector3(side, 0, 0)
			if w0 - d0 > 0.01 or w1 - d1 > 0.01:
				# The raised foredeck that fills the prow around the walkable deck.
				var fy := DECK_Y + FORE_H
				_quad(deck, Vector3(side * d0, fy, z0), Vector3(side * w0, fy, z0), Vector3(side * w1, fy, z1), Vector3(side * d1, fy, z1), Vector3.UP)
				if d0 > 0.0:
					_quad(hull, Vector3(side * d0, DECK_Y - 0.01, z0), Vector3(side * d1, DECK_Y - 0.01, z1), Vector3(side * d1, fy, z1), Vector3(side * d0, fy, z0), Vector3(-side, 0, 0.4))
			var p0 := _profile(w0 + wall, r0, z0, side)
			var p1 := _profile(w1 + wall, r1, z1, side)
			for j in p0.size() - 1:
				var n := out if j < 3 else Vector3(side * 0.6, -0.8, 0)
				_quad(hull, p0[j], p1[j], p1[j + 1], p0[j + 1], n)
			# Rail cap and the inside of the bulwark.
			_quad(hull, Vector3(side * (w0 + wall), r0, z0), Vector3(side * (w1 + wall), r1, z1), Vector3(side * maxf(0.0, w1 - 0.04), r1, z1), Vector3(side * maxf(0.0, w0 - 0.04), r0, z0), Vector3.UP)
			_quad(hull, Vector3(side * w0, r0, z0), Vector3(side * w1, r1, z1), Vector3(side * w1, DECK_Y, z1), Vector3(side * w0, DECK_Y, z0), -out)
	# Transom across the stern.
	var zs := -(xs[0] - CX) * S
	var ws := _vhalf(xs[0]) * S
	var sl := _profile(ws + wall, top, zs, -1.0)
	var sr := _profile(ws + wall, top, zs, 1.0)
	for j in sl.size() - 1:
		_quad(hull, sl[j], sr[j], sr[j + 1], sl[j + 1], Vector3(0, 0, 1))
	_quad(hull, Vector3(-ws, top, zs - 0.02), Vector3(ws, top, zs - 0.02), Vector3(ws, DECK_Y, zs - 0.02), Vector3(-ws, DECK_Y, zs - 0.02), Vector3(0, 0, -1))
	_quad(hull, Vector3(-ws - wall, top, zs), Vector3(ws + wall, top, zs), Vector3(ws + wall, top, zs - 0.2), Vector3(-ws - wall, top, zs - 0.2), Vector3.UP)
	for item in [[hull, hull_mat], [deck, deck_mat]]:
		var st: SurfaceTool = item[0]
		st.index()
		st.generate_normals()
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = item[1]
		ship.add_child(mi)


## One half of a hull cross-section, rail to keel.
func _profile(w: float, top: float, z: float, side: float) -> Array[Vector3]:
	return [
		Vector3(side * w, top, z),
		Vector3(side * (w * 1.05 + 0.06), DECK_Y + 0.1, z),
		Vector3(side * (w * 1.0 + 0.02), 0.5, z),
		Vector3(side * w * 0.62, -0.7, z),
		Vector3(0.0, -1.5, z),
	]


func _build_fittings() -> void:
	var k := Kit.new()
	var main: Vector3 = to3(g.stations["sails"]["pos"])
	var fore: Vector3 = to3(g.stations["lookout"]["pos"])
	var half: float = g.HULL_HALF * S
	# Masts with brass bands.
	k.cyl(0.13, 0.24, 10.6, main + Vector3(0, 5.3, 0), mats["wood"])
	k.cyl(0.1, 0.2, 9.0, fore + Vector3(0, 4.5, 0), mats["wood"])
	for y in [0.5, 2.2, 6.0]:
		k.cyl(0.25 - y * 0.011, 0.25 - y * 0.011, 0.1, main + Vector3(0, y, 0), mats["brass"])
	k.ball(0.16, main + Vector3(0, 10.65, 0), mats["brass"])
	# Crow's nest: a tub of slats with iron hoops, and rungs up the foremast.
	var nest := fore + Vector3(0, NEST_Y, 0)
	k.cyl(0.95, 0.8, 0.1, nest, mats["wood_dark"], Basis.IDENTITY, 16)
	for i in 16:
		var a := i * TAU / 16.0
		k.box(Vector3(0.3, 0.9, 0.05), nest + Vector3(sin(a) * 0.93, 0.45, cos(a) * 0.93), mats["wood_light"] if i % 2 == 0 else mats["wood"], Basis(Vector3.UP, a))
	k.torus(0.9, 0.99, nest + Vector3(0, 0.88, 0), mats["iron"])
	k.torus(0.86, 0.95, nest + Vector3(0, 0.2, 0), mats["iron"])
	k.ball(0.13, fore + Vector3(0, 9.05, 0), mats["brass"])
	var r := 0
	while r < 17:
		k.box(Vector3(0.5, 0.05, 0.07), fore + Vector3(0, 0.45 + r * 0.4, 0.2), mats["wood_light"])
		r += 1
	# Shrouds and stays.
	for side in [-1.0, 1.0]:
		for dz in [-0.9, 0.0, 0.9]:
			k.rod(main + Vector3(0, 9.6, 0), Vector3(side * (half + 0.1), DECK_Y + RAIL_H, main.z + 1.2 + dz), 0.022, mats["rope"])
			k.rod(fore + Vector3(0, NEST_Y - 0.1, 0), Vector3(side * (half + 0.1), DECK_Y + RAIL_H, fore.z + 1.0 + dz * 0.8), 0.022, mats["rope"])
	var tip := Vector3(0, DECK_Y + 2.6, -(PROW_X - CX) * S - 3.2)
	k.rod(Vector3(0, DECK_Y + FORE_H + 0.1, -(g.BOW_TIP_X - CX) * S + 0.4), tip, 0.14, mats["wood"], 0.07)
	k.rod(fore + Vector3(0, 8.8, 0), tip, 0.02, mats["rope"])
	k.rod(main + Vector3(0, 10.2, 0), fore + Vector3(0, 8.9, 0), 0.02, mats["rope"])
	k.rod(main + Vector3(0, 10.2, 0), Vector3(0, DECK_Y + RAIL_H, (CX - g.STERN_X) * S - 0.1), 0.02, mats["rope"])
	# Rail posts.
	var x: float = g.STERN_X + 40.0
	while x < g.BOW_BASE_X:
		for side in [-1.0, 1.0]:
			k.box(Vector3(0.1, RAIL_H, 0.12), Vector3(side * (half - 0.04), DECK_Y + RAIL_H * 0.5, -(x - CX) * S), mats["wood_dark"])
		x += 55.0
	# Cargo hatch amidships.
	var hatch := to3(Vector2(390, g.SHIP_CY))
	k.box(Vector3(1.7, 0.08, 1.7), hatch + Vector3(0, 0.04, 0), mats["wood_dark"])
	for i in 6:
		k.box(Vector3(1.5, 0.03, 0.09), hatch + Vector3(0, 0.1, -0.62 + i * 0.25), mats["wood_light"])
		k.box(Vector3(0.09, 0.02, 1.5), hatch + Vector3(-0.62 + i * 0.25, 0.09, 0), mats["wood"])
	# Barrels and crates (these are the obstacles game.gd already knows about).
	for o in g.obstacles:
		var p: Vector3 = to3(o["pos"])
		match o.get("kind", ""):
			"barrel":
				k.cyl(0.3, 0.3, 0.9, p + Vector3(0, 0.45, 0), mats["wood"], Basis.IDENTITY, 14)
				k.cyl(0.36, 0.36, 0.5, p + Vector3(0, 0.45, 0), mats["wood_light"], Basis.IDENTITY, 14)
				for y in [0.18, 0.72]:
					k.cyl(0.345, 0.345, 0.06, p + Vector3(0, y, 0), mats["iron"], Basis.IDENTITY, 14)
			"crate":
				var b := Basis(Vector3.UP, 0.3)
				k.box(Vector3(0.78, 0.7, 0.78), p + Vector3(0, 0.35, 0), mats["wood_light"], b)
				for e in [-0.37, 0.37]:
					k.box(Vector3(0.84, 0.1, 0.1), p + Vector3(0, 0.35 + e * 0.85, 0) + b * Vector3(0, 0, 0.36), mats["wood"], b)
					k.box(Vector3(0.84, 0.1, 0.1), p + Vector3(0, 0.35 + e * 0.85, 0) + b * Vector3(0, 0, -0.36), mats["wood"], b)
				k.box(Vector3(0.5, 0.45, 0.5), p + Vector3(0.05, 0.92, 0.02), mats["wood"], Basis(Vector3.UP, -0.4))
	# Stern lantern.
	var post := Vector3(0, DECK_Y + RAIL_H, (CX - g.STERN_X) * S - 0.1)
	k.rod(post, post + Vector3(0, 1.3, 0), 0.04, mats["iron"])
	k.box(Vector3(0.3, 0.06, 0.3), post + Vector3(0, 1.3, 0), mats["iron"])
	k.box(Vector3(0.3, 0.06, 0.3), post + Vector3(0, 1.68, 0), mats["iron"])
	k.ball(0.14, post + Vector3(0, 1.49, 0), mats["lantern"])
	k.commit(ship)
	lantern = OmniLight3D.new()
	lantern.position = post + Vector3(0, 1.5, -0.2)
	lantern.light_color = Color(1.0, 0.72, 0.4)
	lantern.omni_range = 7.0
	lantern.light_energy = 0.6
	ship.add_child(lantern)
	# Water sloshing on deck when the hull floods.
	var fm := PlaneMesh.new()
	fm.size = Vector2(half * 2.0 - 0.05, (950.0 - g.STERN_X) * S)
	flood = MeshInstance3D.new()
	flood.mesh = fm
	flood.material_override = mats["flood"]
	flood.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ship.add_child(flood)


func _build_stations() -> void:
	# Sail: a yard that swings with the trim, canvas below it, pennant on top.
	var main: Vector3 = to3(g.stations["sails"]["pos"])
	yard = Node3D.new()
	yard.position = main + Vector3(0, 8.1, 0)
	ship.add_child(yard)
	var yk := Kit.new()
	yk.rod(Vector3(-3.0, 0, -0.26), Vector3(3.0, 0, -0.26), 0.09, mats["wood"])
	yk.rod(Vector3(-2.8, -5.05, -0.26), Vector3(2.8, -5.05, -0.26), 0.06, mats["wood"])
	for e in [-1.0, 1.0]:
		yk.ball(0.12, Vector3(e * 3.0, 0, -0.26), mats["brass"])
	yk.commit(yard)
	var sail := MeshInstance3D.new()
	sail.mesh = _grid_mesh(Vector2(5.6, 5.0), 14, 10)
	sail.material_override = sail_mat
	sail.position = Vector3(0, -5.0, -0.26)
	yard.add_child(sail)
	pennant = Node3D.new()
	pennant.position = main + Vector3(0, 10.9, 0)
	ship.add_child(pennant)
	var pk := Kit.new()
	pk.rod(Vector3(0, -0.2, 0), Vector3(0, 0.5, 0), 0.02, mats["brass"])
	var prism := PrismMesh.new()
	prism.size = Vector3(0.5, 1.5, 0.03)
	pk.add(prism, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.3, -0.75)).rotated_local(Vector3.FORWARD, PI * 0.5), mats["cloth_red"])
	pk.commit(pennant, false)

	# Helm.
	var hp: Vector3 = to3(g.stations["helm"]["pos"])
	var hk := Kit.new()
	hk.box(Vector3(0.34, 0.8, 0.3), hp + Vector3(0, 0.4, -0.05), mats["wood_dark"])
	hk.box(Vector3(0.42, 0.07, 0.38), hp + Vector3(0, 0.82, -0.05), mats["brass"])
	hk.commit(ship)
	wheel = Node3D.new()
	wheel.position = hp + Vector3(0, 0.88, 0.18)
	ship.add_child(wheel)
	var wk := Kit.new()
	var face := Basis(Vector3.RIGHT, PI * 0.5)
	wk.torus(0.33, 0.42, Vector3.ZERO, mats["wood"], face)
	wk.cyl(0.11, 0.11, 0.14, Vector3.ZERO, mats["brass"], face)
	for i in 8:
		var a := i * TAU / 8.0
		var d := Vector3(cos(a), sin(a), 0)
		wk.rod(d * 0.08, d * 0.55, 0.028, mats["wood_light"])
		wk.ball(0.045, d * 0.57, mats["wood_dark"])
	wk.ball(0.055, Vector3(0, 0.57, 0.0), mats["cloth_red"])  # the "king spoke" marker
	wk.commit(wheel)

	# Pump.
	var pp: Vector3 = to3(g.stations["pump"]["pos"])
	var k := Kit.new()
	k.cyl(0.24, 0.3, 0.9, pp + Vector3(0, 0.45, 0), mats["iron"])
	k.cyl(0.29, 0.29, 0.08, pp + Vector3(0, 0.9, 0), mats["brass"])
	var out := Vector3(g.HULL_HALF * S + 0.15, DECK_Y + RAIL_H + 0.08, pp.z)
	k.rod(pp + Vector3(0.2, 0.55, 0), Vector3(out.x - 0.5, DECK_Y + 0.55, pp.z), 0.08, mats["iron"])
	k.rod(Vector3(out.x - 0.5, DECK_Y + 0.55, pp.z), out, 0.08, mats["iron"])
	k.rod(pp + Vector3(0, 0.9, 0), pp + Vector3(0, 1.25, 0), 0.05, mats["iron"])
	k.commit(ship)
	pump_lever = Node3D.new()
	pump_lever.position = pp + Vector3(0, 1.25, 0)
	ship.add_child(pump_lever)
	var lk := Kit.new()
	lk.rod(Vector3(0, 0, -0.35), Vector3(0, 0, 0.75), 0.035, mats["iron"])
	lk.rod(Vector3(-0.2, 0, 0.75), Vector3(0.2, 0, 0.75), 0.045, mats["wood_light"])
	lk.commit(pump_lever)

	# Cannons: animated so they can kick back when fired.
	for key in ["cannon_top", "cannon_bot"]:
		var side := -1.0 if key == "cannon_top" else 1.0
		var c := Node3D.new()
		c.position = to3(g.stations[key]["pos"])
		c.rotation.y = -side * PI * 0.5  # local -Z points outboard
		ship.add_child(c)
		var ck := Kit.new()
		ck.box(Vector3(0.62, 0.22, 1.0), Vector3(0, 0.3, 0.05), mats["wood"])
		ck.box(Vector3(0.5, 0.2, 0.55), Vector3(0, 0.5, 0.25), mats["wood_dark"])
		for wx in [-0.36, 0.36]:
			for wz in [-0.28, 0.38]:
				ck.cyl(0.2, 0.2, 0.1, Vector3(wx, 0.2, wz), mats["wood_dark"], Basis(Vector3.FORWARD, PI * 0.5), 12)
				ck.cyl(0.06, 0.06, 0.12, Vector3(wx, 0.2, wz), mats["iron"], Basis(Vector3.FORWARD, PI * 0.5), 8)
		var lay := Basis(Vector3.RIGHT, -PI * 0.5)  # cylinder's +Y now points along -Z
		ck.cyl(0.15, 0.22, 1.7, Vector3(0, 0.72, -0.35), mats["iron"], lay, 14)
		ck.cyl(0.19, 0.19, 0.1, Vector3(0, 0.72, -1.2), mats["iron"], lay, 14)
		ck.cyl(0.24, 0.24, 0.1, Vector3(0, 0.72, 0.3), mats["brass"], lay, 14)
		ck.ball(0.17, Vector3(0, 0.72, 0.55), mats["iron"])
		ck.cyl(0.1, 0.1, 0.02, Vector3(0, 0.72, -1.255), mats["black"], lay, 10)
		ck.commit(c)
		cannons[key] = c

	# Chains and a padlock for sabotaged stations, plus floating name plates.
	for key in g.stations:
		var st: Dictionary = g.stations[key]
		var base: Vector3 = to3(st["pos"])
		var j := Node3D.new()
		j.position = base + Vector3(0, 1.0, 0)
		ship.add_child(j)
		var jk := Kit.new()
		for i in 9:
			var a := i * TAU / 9.0
			jk.torus(0.05, 0.1, Vector3(cos(a) * 0.5, sin(a * 2.0) * 0.12, sin(a) * 0.5), mats["iron"], Basis(Vector3.UP, -a) * Basis(Vector3.RIGHT, PI * 0.5 * (i % 2)))
			jk.torus(0.05, 0.1, Vector3(cos(a) * 0.5, 0.35 + cos(a * 2.0) * 0.12, sin(a) * 0.5), mats["iron"], Basis(Vector3.UP, -a) * Basis(Vector3.RIGHT, PI * 0.5 * ((i + 1) % 2)))
		jk.box(Vector3(0.26, 0.24, 0.12), Vector3(0, 0.12, 0.56), mats["brass"])
		jk.torus(0.07, 0.11, Vector3(0, 0.28, 0.56), mats["iron"], Basis(Vector3.RIGHT, PI * 0.5))
		jk.commit(j)
		j.visible = false
		jam_nodes[key] = j
		var lab := _label("", 30, Color.WHITE)
		lab.visibility_range_end = 11.0
		lab.position = base + Vector3(0, 1.9 if key != "sails" and key != "lookout" else 2.5, 0)
		ship.add_child(lab)
		station_labels[key] = lab


func _grid_mesh(size: Vector2, nx: int, ny: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iy in ny:
		for ix in nx:
			var quad := [Vector2(ix, iy), Vector2(ix + 1, iy), Vector2(ix + 1, iy + 1), Vector2(ix, iy), Vector2(ix + 1, iy + 1), Vector2(ix, iy + 1)]
			for q in quad:
				var uv := Vector2(q.x / nx, q.y / ny)
				st.set_uv(uv)
				st.set_normal(Vector3(0, 0, 1))
				st.add_vertex(Vector3((uv.x - 0.5) * size.x, uv.y * size.y, 0))
	return st.commit()


func _label(text: String, size: int, col: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.outline_size = 14
	l.modulate = col
	l.outline_modulate = Color(0, 0, 0, 0.85)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = true
	l.visibility_range_end = 22.0
	l.pixel_size = 0.0017
	l.render_priority = 5
	l.outline_render_priority = 4
	return l


func _particles(mat: Material, amount: int, life: float, quad: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var m := QuadMesh.new()
	m.size = Vector2(quad, quad)
	p.mesh = m
	p.material_override = mat
	p.amount = amount
	p.lifetime = life
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


func _fade(from: Color, to: Color) -> Gradient:
	var gr := Gradient.new()
	gr.set_color(0, from)
	gr.set_color(1, to)
	return gr


func _build_weather() -> void:
	rain = CPUParticles3D.new()
	var streak := BoxMesh.new()
	streak.size = Vector3(0.018, 0.55, 0.018)
	rain.mesh = streak
	rain.material_override = mats["rain"]
	rain.amount = 1500
	rain.lifetime = 0.55
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(24, 0.5, 28)
	rain.position = Vector3(0, DECK_Y + 9.5, 0)
	rain.direction = Vector3(0.12, -1, 0.05)
	rain.spread = 2.0
	rain.gravity = Vector3.ZERO
	rain.initial_velocity_min = 20.0
	rain.initial_velocity_max = 24.0
	rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rain.emitting = false
	ship.add_child(rain)
	snow = _particles(mats["snow"], 450, 5.0, 0.09)
	snow.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	snow.emission_box_extents = Vector3(10, 0.5, 17)
	snow.position = Vector3(0, DECK_Y + 8.0, 0)
	snow.direction = Vector3(0.3, -1, 0.1)
	snow.spread = 25.0
	snow.gravity = Vector3.ZERO
	snow.initial_velocity_min = 1.4
	snow.initial_velocity_max = 2.4
	snow.scale_amount_min = 0.6
	snow.scale_amount_max = 1.5
	snow.emitting = false
	ship.add_child(snow)


func _build_extras() -> void:
	# What the lookout sees before the kraken strikes: dark shapes and bubbles.
	kraken_omen = Node3D.new()
	add_child(kraken_omen)
	for side in [-1.0, 1.0]:
		var blob := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 1.0
		sm.height = 2.0
		blob.mesh = sm
		blob.scale = Vector3(2.6, 0.12, 8.5)
		blob.position = Vector3(side * 7.0, 0.15, 0.5)
		blob.material_override = mats["omen"]
		blob.layers = LAYER_LOOKOUT
		blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		kraken_omen.add_child(blob)
		var bub := _particles(mats["spray"], 40, 1.2, 0.3)
		bub.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		bub.emission_box_extents = Vector3(1.6, 0.05, 8.0)
		bub.position = Vector3(side * 6.5, 0.3, 0.5)
		bub.direction = Vector3.UP
		bub.gravity = Vector3(0, -0.6, 0)
		bub.initial_velocity_min = 0.3
		bub.initial_velocity_max = 0.9
		bub.color_ramp = _fade(Color(0.85, 0.75, 1.0, 0.9), Color(0.85, 0.75, 1.0, 0.0))
		bub.layers = LAYER_LOOKOUT
		kraken_omen.add_child(bub)
	kraken_omen.visible = false

	# Port: a little island with a lighthouse that rises out of the fog near the end.
	island = Node3D.new()
	add_child(island)
	var k := Kit.new()
	var sand := _std(Color(0.84, 0.74, 0.5), 0.9)
	var grass := _std(Color(0.3, 0.52, 0.25), 0.9)
	k.ball(1.0, Vector3(0, -1.0, 0), sand, Vector3(26, 3.0, 20))
	k.ball(1.0, Vector3(3, 0.0, -2), grass, Vector3(15, 4.2, 12))
	k.cyl(1.3, 2.0, 11.0, Vector3(-4, 7.5, 0), mats["white"], Basis.IDENTITY, 16)
	for y in [5.0, 9.0]:
		k.cyl(1.72 - (y - 5.0) * 0.065, 1.85 - (y - 5.0) * 0.065, 1.6, Vector3(-4, y, 0), mats["cloth_red"], Basis.IDENTITY, 16)
	k.cyl(1.7, 1.7, 0.25, Vector3(-4, 13.1, 0), mats["iron"], Basis.IDENTITY, 16)
	k.cyl(0.9, 0.9, 1.5, Vector3(-4, 14.0, 0), mats["gold_glow"], Basis.IDENTITY, 12)
	k.cyl(0.1, 1.4, 1.2, Vector3(-4, 15.3, 0), mats["cloth_red"], Basis.IDENTITY, 12)
	for i in 5:
		var hx := 4.0 + i * 2.6
		var wall := _std(Color.from_hsv(0.06 + i * 0.13, 0.35, 0.95), 0.8)
		k.box(Vector3(2.0, 2.2, 2.2), Vector3(hx, 3.6 + (i % 2) * 0.5, 2.0 - i * 0.6), wall)
		var roof := PrismMesh.new()
		roof.size = Vector3(2.4, 1.2, 2.5)
		k.add(roof, Transform3D(Basis.IDENTITY, Vector3(hx, 5.3 + (i % 2) * 0.5, 2.0 - i * 0.6)), mats["cloth_red"])
	k.rod(Vector3(-2, 0.6, 9), Vector3(-2, 0.6, 19), 0.9, mats["wood"])
	k.commit(island, false)
	island.visible = false

	# Training pointer: a bouncing golden arrow over the thing to do next.
	beacon = Node3D.new()
	ship.add_child(beacon)
	var bk := Kit.new()
	bk.cyl(0.0, 0.3, 0.5, Vector3(0, 0.25, 0), mats["gold_glow"], Basis(Vector3.RIGHT, PI), 10)
	bk.cyl(0.11, 0.11, 0.5, Vector3(0, 0.72, 0), mats["gold_glow"], Basis.IDENTITY, 10)
	bk.commit(beacon, false)
	beacon.visible = false

	# The drunk parrot.
	parrot_node = Node3D.new()
	ship.add_child(parrot_node)
	var pk := Kit.new()
	pk.ball(0.14, Vector3(0, 0.16, 0), mats["parrot_red"], Vector3(0.9, 1.25, 1.0))
	pk.ball(0.1, Vector3(0, 0.36, -0.04), mats["parrot_red"])
	pk.cyl(0.0, 0.05, 0.14, Vector3(0, 0.34, -0.15), mats["beak"], Basis(Vector3.RIGHT, -PI * 0.62), 8)
	for e in [-1.0, 1.0]:
		pk.ball(0.03, Vector3(e * 0.07, 0.39, -0.09), mats["white"])
		pk.ball(0.016, Vector3(e * 0.085, 0.39, -0.105), mats["black"])
	pk.box(Vector3(0.07, 0.02, 0.34), Vector3(0, 0.06, 0.2), mats["parrot_blue"], Basis(Vector3.RIGHT, 0.5))
	pk.box(Vector3(0.04, 0.02, 0.3), Vector3(0, 0.07, 0.19), mats["parrot_red"], Basis(Vector3.RIGHT, 0.42))
	# A drinker's details: a crest gone sideways, heavy eyelids, a thimble of grog.
	var crest := _std(Color(1.0, 0.82, 0.2), 0.6)
	for i in 3:
		pk.capsule(0.022, 0.16, Vector3((i - 1) * 0.035 + 0.03, 0.49, -0.02 + i * 0.02), crest, Basis(Vector3.FORWARD, -0.5 - i * 0.25))
	for e in [-1.0, 1.0]:
		pk.ball(0.033, Vector3(e * 0.07, 0.402, -0.088), mats["parrot_red"], Vector3(1, 0.55, 1), Basis(Vector3.FORWARD, e * 0.35))
	pk.cyl(0.045, 0.038, 0.08, Vector3(0.17, 0.12, -0.08), mats["wood_light"], Basis(Vector3.FORWARD, -0.5), 8)
	pk.cyl(0.047, 0.047, 0.015, Vector3(0.19, 0.155, -0.08), mats["white"], Basis(Vector3.FORWARD, -0.5), 8)
	pk.torus(0.018, 0.03, Vector3(0.21, 0.1, -0.08), mats["iron"], Basis(Vector3.RIGHT, PI * 0.5))
	pk.commit(parrot_node)
	for e in [-1.0, 1.0]:
		var wing := Node3D.new()
		wing.name = "WingL" if e < 0 else "WingR"
		wing.position = Vector3(e * 0.1, 0.24, 0)
		parrot_node.add_child(wing)
		var wkit := Kit.new()
		wkit.box(Vector3(0.3, 0.025, 0.2), Vector3(e * 0.15, 0, 0.02), mats["parrot_green"])
		wkit.box(Vector3(0.16, 0.02, 0.16), Vector3(e * 0.33, 0, 0.05), mats["parrot_blue"])
		wkit.commit(wing)
	parrot_label = _label("", 34, Color("e9ff70"))
	parrot_label.position = Vector3(0, 0.85, 0)
	parrot_node.add_child(parrot_label)
	parrot_node.visible = false

	# The kraken itself: surfaces alongside to watch its own handiwork. It is
	# wearing, as a hat, a dinghy it sank earlier.
	kraken_head = Node3D.new()
	ship.add_child(kraken_head)
	var kk := Kit.new()
	var iris := _std(Color(1.0, 0.8, 0.2), 0.25)
	iris.emission_enabled = true
	iris.emission = Color(1.0, 0.7, 0.1)
	iris.emission_energy_multiplier = 0.35
	kk.ball(1.0, Vector3(0, 1.5, 0.9), mats["kraken"], Vector3(2.3, 3.0, 2.6), Basis(Vector3.RIGHT, -0.3))
	kk.ball(1.0, Vector3(0, 0.0, 0.0), mats["kraken"], Vector3(2.5, 1.9, 2.2))
	for sp in [Vector3(-1.2, 2.6, -0.6), Vector3(0.9, 3.2, -0.3), Vector3(1.6, 1.9, -0.5), Vector3(-0.3, 3.7, 0.2), Vector3(-1.7, 1.6, 0.1)]:
		kk.ball(0.3, sp, mats["sucker"], Vector3(1, 1, 0.35), Basis(Vector3.RIGHT, -0.3))
	for e in [-1.0, 1.0]:
		kk.ball(0.7, Vector3(e * 1.0, 0.75, -1.55), iris)
		kk.box(Vector3(0.75, 0.2, 0.2), Vector3(e * 1.0, 0.72, -2.14), mats["black"])
		kk.ball(0.1, Vector3(e * 1.0 - 0.22, 1.0, -2.14), mats["white"])
		# Siphon cheeks and a small worried mouth.
		kk.cyl(0.26, 0.36, 0.5, Vector3(e * 2.2, -0.1, -0.5), mats["sucker"], Basis(Vector3.FORWARD, e * 1.2), 10)
	kk.torus(0.16, 0.3, Vector3(0, -0.35, -2.1), mats["sucker"], Basis(Vector3.RIGHT, PI * 0.5))
	# The hat.
	var hat_b := Basis(Vector3.FORWARD, 0.22) * Basis(Vector3.UP, 0.5)
	var hat_at := Vector3(0.2, 4.55, 0.7)
	kk.ball(1.0, hat_at, mats["wood"], Vector3(1.5, 0.5, 0.7), hat_b)
	kk.ball(1.0, hat_at + hat_b * Vector3(0, 0.2, 0), mats["wood_dark"], Vector3(1.3, 0.34, 0.55), hat_b)
	kk.box(Vector3(0.12, 0.08, 1.2), hat_at + hat_b * Vector3(0.2, 0.42, 0), mats["wood_light"], hat_b)
	kk.rod(hat_at + hat_b * Vector3(-0.3, 0.3, 0), hat_at + hat_b * Vector3(-0.3, 1.9, 0), 0.05, mats["wood_light"])
	kk.box(Vector3(0.6, 0.4, 0.03), hat_at + hat_b * Vector3(0.02, 1.65, 0), mats["cloth_red"], hat_b)
	kk.rod(hat_at + hat_b * Vector3(1.0, 0.3, 0.5), hat_at + hat_b * Vector3(2.2, -0.5, 0.9), 0.05, mats["wood_light"])
	kk.commit(kraken_head)
	for e in [-1.0, 1.0]:
		var lid := Node3D.new()
		lid.name = "LidL" if e < 0 else "LidR"
		lid.position = Vector3(e * 1.0, 0.75, -1.55)
		kraken_head.add_child(lid)
		var lkit := Kit.new()
		lkit.ball(0.78, Vector3(0, 0.6, 0.1), mats["kraken"], Vector3(1, 0.5, 1), Basis(Vector3.FORWARD, e * 0.3))
		lkit.commit(lid)
	kraken_head.visible = false


## A chunky faceted boulder (or iceberg): a sphere pushed around by noise, then
## flat-shaded so every facet catches the light on its own.
func _rock_mesh(seed_v: int, ice: bool) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 9 if ice else 11
	sm.rings = 5 if ice else 6
	var arr := sm.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var ph := Vector3(rng.randf() * 9.0, rng.randf() * 9.0, rng.randf() * 9.0)
	var moved := PackedVector3Array()
	for v in verts:
		var n := sin(v.x * 3.1 + ph.x) * sin(v.y * 2.7 + ph.y) * sin(v.z * 3.3 + ph.z)
		var n2 := sin(v.x * 7.0 + ph.y) * sin(v.z * 6.0 + ph.x)
		var p: Vector3 = v * (1.0 + n * 0.3 + n2 * 0.12)
		if ice:
			p.y = p.y * 1.5 + maxf(0.0, p.y) * absf(n) * 1.6  # jagged spires
			p.x *= 1.15
		else:
			p.y *= 1.25
		moved.append(p)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var i := 0
	while i < idx.size():
		var a := moved[idx[i]]
		var b := moved[idx[i + 1]]
		var c := moved[idx[i + 2]]
		var n := (c - a).cross(b - a).normalized()
		var shade := rng.randf_range(0.85, 1.1)
		var col: Color
		if ice:
			col = Color(0.62, 0.84, 0.94).lerp(Color(0.97, 0.99, 1.0), clamp(n.y * 0.7 + 0.45, 0.0, 1.0)) * shade
		else:
			col = Color(0.3, 0.29, 0.27).lerp(Color(0.5, 0.46, 0.38), clamp(n.y * 0.6 + 0.4, 0.0, 1.0)) * shade
			var low := (a.y + b.y + c.y) / 3.0
			if low < -0.15:
				col = col.lerp(Color(0.12, 0.2, 0.12), 0.6)  # weed near the waterline
		col.a = 1.0
		for v in [a, b, c]:
			st.set_color(col)
			st.set_normal(n)
			st.add_vertex(v)
		i += 3
	return st.commit()


# ============================================================================
# Split screen
# ============================================================================

func _make_pane(i: int) -> void:
	var p := Pane.new()
	p.vp = SubViewport.new()
	p.vp.size = Vector2i(640, 360)
	p.vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	p.vp.msaa_3d = Viewport.MSAA_2X
	p.vp.audio_listener_enable_3d = false
	view_root.add_child(p.vp)
	p.cam = Camera3D.new()
	p.cam.fov = 74.0
	p.cam.near = 0.07
	p.cam.far = 700.0
	p.env = _make_env()
	p.cam.environment = p.env
	p.vp.add_child(p.cam)
	p.cam.current = true
	p.rect = TextureRect.new()
	p.rect.texture = p.vp.get_texture()
	p.rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p.rect.stretch_mode = TextureRect.STRETCH_SCALE
	p.rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.rect.visible = false
	view_root.add_child(p.rect)
	views.append(p)


## Pane rectangles for n players inside `area`. Rows are filled evenly and an
## odd one out simply gets a wider pane, so no screen space is wasted.
func layout(n: int, area: Rect2) -> Array[Rect2]:
	var rows: Array = [[1], [1], [1, 1], [2, 1], [2, 2], [3, 2], [3, 3], [4, 3], [4, 4]][clampi(n, 0, 8)]
	var out: Array[Rect2] = []
	var h := area.size.y / rows.size()
	for r in rows.size():
		var w: float = area.size.x / rows[r]
		for c in rows[r]:
			out.append(Rect2(area.position + Vector2(c * w, r * h), Vector2(w, h)).grow(-1.0))
	return out


func set_shadows(on: bool) -> void:
	shadows_on = on
	if sun:
		sun.shadow_enabled = on


func _update_panes(delta: float) -> void:
	var voyage: bool = g.phase == g.Phase.VOYAGE and not cinema
	var n: int = g.sailors.size() if voyage else 1
	active_views = n
	var area := Rect2(0, 40, g.W, g.H - 40) if voyage else Rect2(0, 0, g.W, g.H)
	var rects := layout(n, area)
	var win: Vector2 = Vector2(g.get_window().size) if g.is_inside_tree() else Vector2(g.W, g.H)
	_pix_scale = clampf(minf(win.x / g.W, win.y / g.H), 0.5, 4.0)
	var xf: Transform3D = ship.global_transform
	for i in views.size():
		var p: Pane = views[i]
		var on := i < n
		p.rect.visible = on
		p.vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
		if not on:
			p.fresh = true
			continue
		p.area = rects[i]
		p.rect.position = p.area.position
		p.rect.size = p.area.size
		var px := Vector2i((p.area.size * _pix_scale).round())
		if p.vp.size != px:
			p.vp.size = px
		p.vp.msaa_3d = Viewport.MSAA_4X if n <= 2 else Viewport.MSAA_2X
		p.sailor = i if voyage else -1
		if voyage:
			_aim_sailor_cam(p, g.sailors[i], xf, delta)
		else:
			_aim_cinematic(p, delta)
		_update_env(p, delta)


func _aim_sailor_cam(p: Pane, s, xf: Transform3D, delta: float) -> void:
	var mask: int = 0xFFFFF & ~(LAYER_BODY0 << int(s.idx)) & ~LAYER_LOOKOUT
	if not s.alive:
		# Overboard: bobbing in the wake, watching the ship sail on without you.
		p.cam.cull_mask = 0xFFFFF & ~LAYER_LOOKOUT
		var a: float = g.t * 0.12 + s.idx
		var from := Vector3(sin(a) * 9.0, 0.9 + sin(g.t * 1.7 + s.idx) * 0.25, 21.0 + cos(a) * 4.0)
		p.cam.global_transform = Transform3D(Basis.IDENTITY, from).looking_at(Vector3(0, DECK_Y + 2.5, 0), Vector3.UP)
		p.fresh = true
		return
	var target := to3(s.pos, eye_of(s.idx) + sin(s.bob * 11.0) * 0.035 * s.walk)
	var tilt := 0.0
	if s.station == "lookout":
		mask |= LAYER_LOOKOUT
		target = to3(g.stations["lookout"]["pos"] + Vector2(18, 0), NEST_Y + 1.5)
	if s.stun > 0.0:
		tilt = sin(g.t * 14.0) * 0.12
		target.y -= 0.25
	if p.fresh:
		p.pos = target
		p.fresh = false
	p.pos = p.pos.lerp(target, 1.0 - exp(-delta * 10.0))
	var jolt := Vector3.ZERO
	if g.shake > 0.0 and g.settings["shake"]:
		jolt = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * g.shake * 0.006
	var basis := Basis.from_euler(Vector3(s.pitch, -(s.yaw + s.look_off), tilt))
	p.cam.cull_mask = mask
	p.cam.fov = 74.0
	p.cam.global_transform = xf * Transform3D(basis, p.pos + jolt)


func _aim_cinematic(p: Pane, _delta: float) -> void:
	p.cam.cull_mask = 0xFFFFF & ~LAYER_LOOKOUT
	p.cam.fov = 55.0
	var a: float = g.t * 0.07 + 0.6
	var from := Vector3(sin(a) * 19.0, 6.5 + sin(g.t * 0.2) * 1.0, cos(a) * 25.0)
	var at := Vector3(0, DECK_Y + 2.6, 0)
	if g.phase == g.Phase.LOBBY:
		# Crew photo: the camera drifts along the mustered line-up.
		var drift: float = sin(g.t * 0.16) * 2.2
		from = Vector3(-11.5, DECK_Y + 3.3, 2.05 + drift)
		at = Vector3(-1.3, DECK_Y + 1.5, 2.05 + drift * 0.55)
	if cinema and cinema_from != null:
		from = cinema_from
		at = cinema_at
	p.cam.global_transform = Transform3D(Basis.IDENTITY, from).looking_at(at, Vector3.UP)
	p.fresh = true


func _update_env(p: Pane, delta: float) -> void:
	var fog_col := Color(0.74, 0.82, 0.87).lerp(Color(0.84, 0.9, 0.95), north_amt).lerp(Color(0.3, 0.34, 0.39), storm_amt * (1.0 - north_amt * 0.45))
	var begin := 7.0
	var end_d := 44.0 - storm_amt * 12.0
	var sky_aff := 0.7
	if p.sailor < 0:
		begin = 50.0
		end_d = 330.0 - storm_amt * 200.0
		sky_aff = 0.1
	elif g.sailors[p.sailor].alive and g.sailors[p.sailor].station == "lookout":
		# Up the mast you are above the worst of the murk.
		begin = 30.0
		end_d = 125.0 - storm_amt * 35.0
		sky_aff = 0.3
	var k: float = clampf(delta * 2.5, 0.0, 1.0)
	p.env.fog_depth_begin = lerpf(p.env.fog_depth_begin, begin, k)
	p.env.fog_depth_end = lerpf(p.env.fog_depth_end, end_d, k)
	p.env.fog_sky_affect = lerpf(p.env.fog_sky_affect, sky_aff, k)
	p.env.fog_light_color = fog_col
	p.env.ambient_light_energy = 1.25 - storm_amt * 0.2 + north_amt * 0.3 + flash * 1.5


## Screen position (in HUD units) of a point on the ship, for one pane. Returns
## null when the point is behind that camera.
func project(p: Pane, local: Vector3):
	var world_p: Vector3 = ship.global_transform * local
	if p.cam.is_position_behind(world_p):
		return null
	return p.area.position + p.cam.unproject_position(world_p) / _pix_scale


# ============================================================================
# Per-frame sync
# ============================================================================

func update(delta: float) -> void:
	var voyage: bool = g.phase == g.Phase.VOYAGE
	var storm: float = 1.0 if g.event == "storm" and g.phase != g.Phase.LOBBY and g.phase != g.Phase.END else 0.0
	storm_amt = move_toward(storm_amt, storm, delta * 0.5)
	north_amt = move_toward(north_amt, 1.0 if g.route == "north" else 0.0, delta * 1.5)
	flash = maxf(0.0, flash - delta * 3.0)
	_update_sky()
	_update_ship_motion(delta)
	_update_stations()
	_update_sailors(delta)
	_update_parrot()
	_sync(g.rocks if g.phase != g.Phase.LOBBY else [], rock_nodes, _make_rock, _update_rock)
	_sync(g.leaks, leak_nodes, _make_leak, _update_leak)
	_sync(g.fires, fire_nodes, _make_fire, _update_fire)
	_sync(g.tentacles, tentacle_nodes, _make_tentacle, _update_tentacle)
	_sync(g.effects, effect_nodes, _make_effect, _update_effect)
	_update_extras(voyage)
	_update_panes(delta)


func _update_sky() -> void:
	var n := north_amt
	var st := storm_amt * (1.0 - n * 0.55)  # a blizzard is a white-out, not a blackout
	var top := Color(0.13, 0.36, 0.72).lerp(Color(0.33, 0.55, 0.78), n).lerp(Color(0.09, 0.1, 0.14), st)
	var hor := Color(0.86, 0.84, 0.78).lerp(Color(0.86, 0.93, 0.97), n).lerp(Color(0.3, 0.33, 0.38), st)
	var deep := Color(0.015, 0.15, 0.24).lerp(Color(0.03, 0.15, 0.25), n).lerp(Color(0.02, 0.06, 0.09), st)
	var shal := Color(0.04, 0.52, 0.5).lerp(Color(0.24, 0.58, 0.66), n).lerp(Color(0.1, 0.23, 0.27), st)
	sky_mat.set_shader_parameter("top", top)
	sky_mat.set_shader_parameter("horizon", hor)
	sky_mat.set_shader_parameter("sea", deep.lerp(shal, 0.3))
	sky_mat.set_shader_parameter("cover", lerpf(lerpf(0.42, 0.58, n), 1.0, st))
	sky_mat.set_shader_parameter("cloud_lit", Color(1.0, 0.96, 0.9).lerp(Color(0.36, 0.38, 0.43), st))
	sky_mat.set_shader_parameter("cloud_dark", Color(0.56, 0.61, 0.72).lerp(Color(0.14, 0.15, 0.19), st))
	sun.light_color = Color(1.0, 0.92, 0.78).lerp(Color(0.92, 0.96, 1.0), n)
	sun.light_energy = lerpf(lerpf(1.7, 1.35, n), 0.55, st) + flash * 5.0
	ocean_mat.set_shader_parameter("deep", deep)
	ocean_mat.set_shader_parameter("shallow", shal)
	ocean_mat.set_shader_parameter("storm", st)
	ocean_mat.set_shader_parameter("speed", g.speed if g.phase != g.Phase.LOBBY else 0.25)
	ocean_mat.set_shader_parameter("offset", Vector2(g.ship_y * S, -g.wave_scroll * S))
	ocean_mat.set_shader_parameter("sink", clampf(sink, 0.0, 1.0))
	sail_mat.set_shader_parameter("gloom", st)
	var wet: float = clamp(g.water / 70.0 + st * 0.45, 0.0, 1.0)
	deck_mat.set_shader_parameter("wet", wet)
	deck_mat.set_shader_parameter("frost", n)
	hull_mat.set_shader_parameter("wet", st * 0.5)
	hull_mat.set_shader_parameter("frost", n * 0.7)
	lantern.light_energy = 0.5 + st * 2.2 + sin(g.t * 9.0) * 0.08
	rain.emitting = st > 0.3 and n < 0.5
	snow.emitting = n > 0.5 and g.phase != g.Phase.LOBBY
	snow.amount = 450
	snow.initial_velocity_max = 2.4 + st * 6.0
	snow.direction = Vector3(0.3 + st * 1.6, -1, 0.1)


func _update_ship_motion(delta: float) -> void:
	var st := storm_amt
	var sunk: bool = g.phase == g.Phase.END and (g.end_title.contains("SANK") or g.end_title.begins_with("THE SEA WINS"))
	sink = move_toward(sink, 1.0 if sunk else 0.0, delta * (0.22 if sunk else 4.0))
	roll_kick = lerpf(roll_kick, 0.0, clampf(delta * 2.0, 0.0, 1.0))
	var water: float = g.water / 100.0 if g.phase != g.Phase.LOBBY else 0.0
	var calm := 1.0 if g.settings["shake"] else 0.35
	ship.position.y = sin(g.t * 0.9) * 0.1 * (1.0 + st * 2.2) * calm - water * 0.85 - sink * 4.2
	ship.rotation.x = sin(g.t * 0.7) * 0.014 * (1.0 + st * 3.0) * calm - sink * 0.32
	ship.rotation.z = (sin(g.t * 0.55 + 1.0) * 0.022 * (1.0 + st * 3.5) + roll_kick * 0.12) * calm - g.ship_vy / 180.0 * 0.06 + sink * 0.2
	ship.rotation.y = -g.ship_vy / 180.0 * 0.05
	# Water on deck rises from ankle to knee as the hull fills.
	flood.visible = water > 0.03
	flood.position = Vector3(0, DECK_Y + 0.02 + water * 0.55, -((g.STERN_X + 950.0) * 0.5 - CX) * S)


func _update_stations() -> void:
	yard.rotation.y = -lerpf(-0.7, 0.7, g.trim)
	var good: float = 1.0 - clamp(abs(g.trim - g.wind) / 0.45, 0.0, 1.0)
	sail_mat.set_shader_parameter("belly", -(0.25 + good * 0.75) * (1.0 + storm_amt * 0.3))
	sail_mat.set_shader_parameter("luff", 1.0 - good)
	pennant.rotation.y = -lerpf(-0.7, 0.7, g.wind) + sin(g.t * 7.0) * 0.08
	wheel.rotation.z = -g.ship_vy * 0.02
	var pumping := false
	for e in g.effects:
		if e["kind"] == "pump":
			pumping = true
	pump_lever.rotation.x = lerpf(pump_lever.rotation.x, 0.5 if pumping else -0.25, 0.4)
	for key in cannons:
		var st: Dictionary = g.stations[key]
		var since: float = g.t - st.get("fired", -99.0)
		var kick: float = maxf(0.0, 1.0 - since * 2.2)
		var c: Node3D = cannons[key]
		var side := -1.0 if key == "cannon_top" else 1.0
		c.position = to3(st["pos"]) + Vector3(-side * kick * kick * 0.45, 0, 0)
	for key in g.stations:
		var st: Dictionary = g.stations[key]
		jam_nodes[key].visible = st["jam"] > 0
		jam_nodes[key].rotation.y = sin(g.t * 2.0) * 0.05
		var lab: Label3D = station_labels[key]
		var text: String = g.STATION_INFO[key]["label"]
		var col := Color(1, 1, 1, 0.8)
		if g._station_burning(key):
			text += "\nON FIRE!"
			col = Color("ff6b6b")
		elif st["jam"] > 0:
			text += "\nJAMMED!"
			col = Color("ff6b6b")
		lab.text = text
		lab.modulate = col
		lab.visible = g.phase == g.Phase.VOYAGE and (st["manned"] < 0 or st["jam"] > 0)


# --- Sailors ---------------------------------------------------------------

func new_kit():
	return Kit.new()


func _make_sailor(idx: int) -> Node3D:
	var root: Node3D = Crew.build(self, idx)
	_set_layers(root, LAYER_BODY0 << idx)
	return root


func eye_of(idx: int) -> float:
	if sailor_nodes.has(idx):
		return sailor_nodes[idx].get_meta("eye", EYE)
	return EYE


func _set_layers(n: Node, mask: int) -> void:
	if n is VisualInstance3D:
		n.layers = mask
	for c in n.get_children():
		_set_layers(c, mask)


func _update_sailors(_delta: float) -> void:
	for idx in sailor_nodes:
		if idx >= g.sailors.size():
			sailor_nodes[idx].visible = false
	for s in g.sailors:
		if not sailor_nodes.has(s.idx):
			sailor_nodes[s.idx] = _make_sailor(s.idx)
			ship.add_child(sailor_nodes[s.idx])
		var n: Node3D = sailor_nodes[s.idx]
		n.visible = s.alive
		if not s.alive:
			continue
		var p := to3(s.pos)
		var lean := 0.0
		if s.station == "lookout":
			p = to3(g.stations["lookout"]["pos"] + Vector2(18, 0), NEST_Y + 0.05)
		if s.stun > 0.0:
			lean = 0.5
		n.position = p
		n.rotation = Vector3(lean, -(s.yaw + s.look_off * 0.6), 0)
		if g.phase == g.Phase.LOBBY:
			n.rotation.y = PI * 0.5 + sin(g.t * 0.8 + s.idx * 2.1) * 0.18
		var swing: float = sin(s.bob * 11.0) * 0.8 * s.walk
		var arm_l: Node3D = n.get_node("ArmL")
		var arm_r: Node3D = n.get_node("ArmR")
		n.get_node("LegL").rotation.x = swing
		n.get_node("LegR").rotation.x = -swing
		if s.station != "":
			# Hands on the job.
			var work := 1.25 + (sin(g.t * 14.0) * 0.3 if s.station == "pump" else 0.0)
			arm_l.rotation = Vector3(work, 0, 0.2)
			arm_r.rotation = Vector3(work, 0, -0.2)
		elif s.act_hold > 0.1:
			arm_l.rotation = Vector3(0.9 + sin(g.t * 16.0) * 0.3, 0, 0.3)
			arm_r.rotation = Vector3(0.9 - sin(g.t * 16.0) * 0.3, 0, -0.3)
		elif g.phase == g.Phase.LOBBY:
			# Mustered on deck: everyone waves at whoever is holding the camera.
			var wv: float = g.t * 5.0 + s.idx * 1.7
			arm_l.rotation = Vector3(0, 0, -0.12 - 0.05 * sin(wv * 0.4))
			arm_r.rotation = Vector3(0, 0, 2.45 + sin(wv) * 0.35)
			n.position.y += absf(sin(g.t * 3.0 + s.idx * 0.9)) * 0.05
		else:
			arm_l.rotation = Vector3(-swing, 0, -0.12)
			arm_r.rotation = Vector3(swing, 0, 0.12)
		var note: Label3D = n.get_node("Note")
		var votes := 0
		if g.mode == "mutiny" and g.phase == g.Phase.VOYAGE:
			for o in g.sailors:
				if o.alive and o.accuse == s.idx:
					votes += 1
		var text := ""
		if votes > 0:
			text = "ACCUSED x%d" % votes
		if s.stun > 0.0:
			text = "* * *"
		note.text = text
		note.visible = text != ""
		n.get_node("Tag").visible = g.phase != g.Phase.REVEAL and g.phase != g.Phase.LOBBY


func _update_parrot() -> void:
	if g.parrot.is_empty() or g.phase == g.Phase.LOBBY:
		parrot_node.visible = false
		return
	parrot_node.visible = true
	var pp: Vector2 = g.parrot["pos"]
	var perched: bool = g.parrot["state"] == "perch"
	var h := 1.84
	var face_yaw := 0.0
	if perched and g.parrot["target"] < g.sailors.size():
		var tgt = g.sailors[g.parrot["target"]]
		if sailor_nodes.has(tgt.idx):
			h = sailor_nodes[tgt.idx].get_meta("top", 1.84) + 0.02
		pp = tgt.pos
		face_yaw = -(tgt.yaw + tgt.look_off * 0.6) + sin(g.t * 2.0) * 0.5
		if tgt.station == "lookout":
			h += NEST_Y
			pp = g.stations["lookout"]["pos"] + Vector2(18, 0)
	else:
		h = 2.3 + sin(g.t * 3.0) * 0.2 + clampf(-pp.y / 60.0, 0.0, 4.0)
		face_yaw = g.t * 0.5
	parrot_node.position = to3(pp, h)
	parrot_node.rotation = Vector3(0, face_yaw, sin(g.t * 2.3) * 0.35)  # tipsy sway
	var flap: float = sin(g.t * 24.0) * 0.9 if not perched else sin(g.t * 3.0) * 0.12 - 1.1
	parrot_node.get_node("WingL").rotation.z = flap
	parrot_node.get_node("WingR").rotation.z = -flap
	parrot_label.text = g.parrot["text"]
	parrot_label.visible = g.parrot["text_t"] > 0


# --- Generic list -> node sync ---------------------------------------------

func _sync(list: Array, nodes: Dictionary, make: Callable, upd: Callable) -> void:
	var seen := {}
	for d in list:
		if not d.has("vid"):
			_vid += 1
			d["vid"] = _vid
		var id: int = d["vid"]
		if not nodes.has(id):
			nodes[id] = make.call(d)
		if nodes[id] == null:
			continue
		seen[id] = true
		upd.call(d, nodes[id])
	for id in nodes.keys():
		if not seen.has(id):
			if nodes[id] != null:
				nodes[id].queue_free()
			nodes.erase(id)


func _make_rock(rock: Dictionary) -> Node3D:
	var n := Node3D.new()
	var ice: bool = rock.get("ice", false)
	var pool: Array = ice_meshes if ice else rock_meshes
	var mi := MeshInstance3D.new()
	mi.mesh = pool[int(rock["seed"] * 97.0) % pool.size()]
	mi.material_override = mats["ice"] if ice else mats["rock"]
	var r: float = rock["r"] * S * 1.45
	mi.scale = Vector3(r, r * (1.2 + rock["seed"] * 0.5), r)
	mi.rotation.y = rock["seed"] * TAU
	mi.position.y = r * 0.35
	n.add_child(mi)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = r * 0.85
	tm.outer_radius = r * 1.35
	tm.rings = 18
	tm.ring_segments = 4
	ring.mesh = tm
	ring.scale.y = 0.12
	ring.material_override = mats["foam"]
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.name = "Foam"
	n.add_child(ring)
	add_child(n)
	return n


func _update_rock(rock: Dictionary, n: Node3D) -> void:
	n.position = Vector3((rock["wy"] - g.ship_y) * S, sin(g.t * 0.8 + rock["seed"] * 9.0) * 0.08 * (1.0 + storm_amt * 2.0), -(rock["x"] - CX) * S)
	var foam: Node3D = n.get_node("Foam")
	var pulse: float = 1.0 + sin(g.t * 2.2 + rock["seed"] * 20.0) * 0.08
	foam.scale = Vector3(pulse, 0.12, pulse)


func _make_leak(leak: Dictionary) -> Node3D:
	var n := Node3D.new()
	n.position = to3(leak["pos"])
	var k := Kit.new()
	k.cyl(0.24, 0.24, 0.03, Vector3(0, 0.02, 0), mats["hole"], Basis.IDENTITY, 9)
	for i in 6:
		var a: float = i * TAU / 6.0 + leak["pos"].x
		k.box(Vector3(0.07, 0.05, 0.3), Vector3(cos(a) * 0.3, 0.06, sin(a) * 0.3), mats["wood_light"], Basis(Vector3.UP, -a + PI * 0.5) * Basis(Vector3.RIGHT, 0.6))
	k.commit(n, false)
	# The geyser is what you spot from across the deck.
	var jet := _particles(mats["spray"], 46, 0.75, 0.22)
	jet.direction = Vector3.UP
	jet.spread = 14.0
	jet.initial_velocity_min = 3.2
	jet.initial_velocity_max = 4.6
	jet.gravity = Vector3(0, -9.0, 0)
	jet.scale_amount_min = 0.6
	jet.scale_amount_max = 1.4
	jet.color_ramp = _fade(Color(0.85, 0.95, 1.0, 0.95), Color(0.7, 0.88, 1.0, 0.0))
	jet.name = "Jet"
	n.add_child(jet)
	var patch := Node3D.new()
	patch.name = "Patch"
	n.add_child(patch)
	var pk := Kit.new()
	pk.box(Vector3(0.7, 0.05, 0.2), Vector3(0, 0.07, 0), mats["wood_light"], Basis(Vector3.UP, 0.5))
	pk.box(Vector3(0.7, 0.05, 0.2), Vector3(0, 0.11, 0), mats["wood"], Basis(Vector3.UP, -0.6))
	pk.commit(patch, false)
	ship.add_child(n)
	return n


func _update_leak(leak: Dictionary, n: Node3D) -> void:
	var f: float = clamp(leak["patch"] / g.PATCH_TIME, 0.0, 1.0)
	var patch: Node3D = n.get_node("Patch")
	patch.visible = f > 0.02
	patch.scale = Vector3(f, 1, f)
	(n.get_node("Jet") as CPUParticles3D).initial_velocity_max = 4.6 * (1.0 - f * 0.7)


func _make_fire(_fire: Dictionary) -> Node3D:
	var n := Node3D.new()
	var scorch := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.9
	cm.bottom_radius = 0.9
	cm.height = 0.02
	cm.radial_segments = 12
	scorch.mesh = cm
	scorch.material_override = mats["hole"]
	scorch.position.y = 0.015
	scorch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scorch.name = "Scorch"
	n.add_child(scorch)
	var fl := _particles(mats["flame"], 30, 0.7, 0.6)
	fl.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	fl.emission_sphere_radius = 0.4
	fl.direction = Vector3.UP
	fl.spread = 12.0
	fl.gravity = Vector3(0, 2.5, 0)
	fl.initial_velocity_min = 1.0
	fl.initial_velocity_max = 2.2
	fl.scale_amount_min = 0.6
	fl.scale_amount_max = 1.3
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.8, 0.35, 0.75))
	ramp.set_color(1, Color(0.7, 0.08, 0.02, 0.0))
	ramp.add_point(0.4, Color(1.0, 0.42, 0.08, 0.6))
	fl.color_ramp = ramp
	fl.name = "Flames"
	n.add_child(fl)
	var sm := _particles(mats["smoke"], 16, 2.4, 1.0)
	sm.position.y = 1.0
	sm.direction = Vector3(0.2, 1, 0.3)
	sm.spread = 16.0
	sm.gravity = Vector3(0, 0.6, 0)
	sm.initial_velocity_min = 1.0
	sm.initial_velocity_max = 1.8
	sm.scale_amount_min = 0.8
	sm.scale_amount_max = 2.2
	sm.color_ramp = _fade(Color(0.2, 0.19, 0.18, 0.6), Color(0.3, 0.3, 0.3, 0.0))
	sm.name = "Smoke"
	n.add_child(sm)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.55, 0.2)
	light.omni_range = 6.0
	light.position.y = 0.9
	light.name = "Light"
	n.add_child(light)
	ship.add_child(n)
	return n


func _update_fire(fire: Dictionary, n: Node3D) -> void:
	var sz: float = fire["size"]
	n.position = to3(fire["pos"])
	n.get_node("Scorch").scale = Vector3(0.5 + sz * 0.6, 1, 0.5 + sz * 0.6)
	var fl: CPUParticles3D = n.get_node("Flames")
	fl.scale = Vector3.ONE * (0.45 + sz * 0.75)
	(n.get_node("Light") as OmniLight3D).light_energy = (1.0 + sz * 2.4) * (0.85 + 0.15 * sin(g.t * 23.0 + fire["seed"] * 9.0))
	n.get_node("Smoke").scale = Vector3.ONE * (0.4 + sz * 0.7)


const TENTACLE_SEGS := 34

func _make_tentacle(_tn: Dictionary) -> Node3D:
	var n := Node3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 12
	sm.rings = 6
	var small := SphereMesh.new()
	small.radius = 1.0
	small.height = 2.0
	small.radial_segments = 8
	small.rings = 4
	for i in TENTACLE_SEGS:
		var seg := MeshInstance3D.new()
		seg.mesh = sm
		seg.material_override = mats["kraken"]
		n.add_child(seg)
		if i % 3 == 1:
			var su := MeshInstance3D.new()
			su.mesh = small
			su.material_override = mats["sucker"]
			su.scale = Vector3(0.36, 0.18, 0.36)
			su.position = Vector3(0, -0.82, 0)
			seg.add_child(su)
	ship.add_child(n)
	return n


func _update_tentacle(tn: Dictionary, n: Node3D) -> void:
	var side: float = tn["side"]
	var half: float = g.HULL_HALF * S
	var z: float = -(tn["x"] - CX) * S
	# Rears up in the last moments before it slams the deck.
	var rear: float = clamp(1.0 - tn["slam"] / 1.2, 0.0, 1.0)
	var hit: float = clamp(1.0 - tn["slam"] / 0.18, 0.0, 1.0) if tn["slam"] < 0.18 else 0.0
	var base := Vector3(side * (half + 2.3), -1.2 - ship.position.y, z)
	var mid := Vector3(side * (half + 1.0), DECK_Y + 3.4 + rear * 1.6, z)
	var tip := Vector3(side * (half - 1.5), DECK_Y + 1.5 + rear * 2.4 - hit * 3.4, z - 0.6)
	for i in TENTACLE_SEGS:
		var f := float(i) / (TENTACLE_SEGS - 1)
		var p := base.lerp(mid, f).lerp(mid.lerp(tip, f), f)
		p.z += sin(tn["phase"] * 2.6 + f * 5.0) * 0.55 * f
		p.x += cos(tn["phase"] * 1.9 + f * 4.0) * 0.25 * f
		var seg: Node3D = n.get_child(i)
		seg.position = p
		seg.scale = Vector3.ONE * lerpf(0.55, 0.13, f)


func _make_effect(e: Dictionary):
	var kind: String = e["kind"]
	var p2: Vector2 = e["pos"]
	match kind:
		"text":
			var l := _label(e["text"], 36, e["color"])
			ship.add_child(l)
			return l
		"boom":
			var n := Node3D.new()
			n.position = _effect_pos(p2, 0.9)
			var ball := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 1.0
			sm.height = 2.0
			sm.radial_segments = 12
			sm.rings = 6
			ball.mesh = sm
			var m := _glow(Color(1.0, 0.7, 0.25), 4.0)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			ball.material_override = m
			ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ball.name = "Ball"
			n.add_child(ball)
			var sm2 := _burst(mats["smoke"], 14, 1.2, 1.1, Vector3(0, 1.4, 0), 2.5)
			sm2.color_ramp = _fade(Color(0.25, 0.23, 0.2, 0.7), Color(0.4, 0.4, 0.4, 0.0))
			n.add_child(sm2)
			var light := OmniLight3D.new()
			light.light_color = Color(1.0, 0.65, 0.3)
			light.omni_range = 9.0
			light.name = "Light"
			n.add_child(light)
			ship.add_child(n)
			return n
		"spray", "splash":
			var n := Node3D.new()
			n.position = _effect_pos(p2, 0.1)
			var b := _burst(mats["spray"], 30 if kind == "spray" else 60, 0.9, 0.24, Vector3(0, -9.0, 0), 5.0 if kind == "spray" else 8.0)
			b.color_ramp = _fade(Color(0.9, 0.97, 1.0, 0.95), Color(0.8, 0.9, 1.0, 0.0))
			n.add_child(b)
			ship.add_child(n)
			return n
		"pump":
			var n := Node3D.new()
			n.position = Vector3(g.HULL_HALF * S + 0.3, DECK_Y + RAIL_H + 0.05, -(p2.x - CX) * S)
			var b := _burst(mats["spray"], 14, 0.6, 0.2, Vector3(0, -9.0, 0), 2.2)
			b.direction = Vector3(1, 0.3, 0)
			b.spread = 12.0
			b.color_ramp = _fade(Color(0.8, 0.93, 1.0, 0.95), Color(0.7, 0.88, 1.0, 0.0))
			n.add_child(b)
			ship.add_child(n)
			return n
		"shot":
			var n := Node3D.new()
			var ball := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.16
			sm.height = 0.32
			ball.mesh = sm
			ball.material_override = mats["iron"]
			ball.name = "Ball"
			n.add_child(ball)
			var puff := _burst(mats["smoke"], 18, 1.0, 0.9, Vector3(0, 0.8, 0), 3.0)
			puff.color_ramp = _fade(Color(0.85, 0.83, 0.8, 0.75), Color(0.7, 0.7, 0.7, 0.0))
			puff.position = _shot_from(p2)
			n.add_child(puff)
			var fl := OmniLight3D.new()
			fl.light_color = Color(1.0, 0.7, 0.3)
			fl.omni_range = 7.0
			fl.position = _shot_from(p2)
			fl.name = "Light"
			n.add_child(fl)
			ship.add_child(n)
			return n
	return null


func _burst(mat: Material, amount: int, life: float, quad: float, gravity: Vector3, vel: float) -> CPUParticles3D:
	var b := _particles(mat, amount, life, quad)
	b.one_shot = true
	b.explosiveness = 0.92
	b.direction = Vector3.UP
	b.spread = 55.0
	b.gravity = gravity
	b.initial_velocity_min = vel * 0.45
	b.initial_velocity_max = vel
	b.scale_amount_min = 0.6
	b.scale_amount_max = 1.5
	b.emitting = true
	return b


## Effects that happen beyond the rail sit at the waterline, the rest on deck.
func _effect_pos(p2: Vector2, h: float) -> Vector3:
	var p := to3(p2, h)
	if absf(p2.y - g.SHIP_CY) > g.HULL_HALF + 4.0:
		p.y = 0.6 - ship.position.y + h
	return p


func _shot_from(p2: Vector2) -> Vector3:
	var side := signf(p2.y - g.SHIP_CY)
	return Vector3(side * (g.HULL_HALF * S + 0.25), DECK_Y + 0.72, -(p2.x - CX) * S)


func _update_effect(e: Dictionary, n: Node) -> void:
	var f: float = e["t"] / e["life"]
	match e["kind"]:
		"text":
			var l: Label3D = n
			l.position = _effect_pos(e["pos"], 1.5 + f * 0.9)
			l.modulate = Color(e["color"], 1.0 - f * f)
			l.outline_modulate = Color(0, 0, 0, 0.85 * (1.0 - f * f))
		"boom":
			var ball: MeshInstance3D = n.get_node("Ball")
			var fire: float = clamp(1.0 - f * 2.4, 0.0, 1.0)
			ball.scale = Vector3.ONE * (0.3 + f * 2.2)
			ball.visible = fire > 0.0
			(ball.material_override as StandardMaterial3D).albedo_color.a = fire
			(n.get_node("Light") as OmniLight3D).light_energy = fire * 6.0
		"shot":
			var from := _shot_from(e["pos"])
			var to := _effect_pos(e["to"], 0.4)
			to.y = maxf(to.y, 1.2 - ship.position.y)
			var k: float = minf(1.0, f * 1.5)
			var ball: Node3D = n.get_node("Ball")
			ball.position = from.lerp(to, k) + Vector3(0, sin(k * PI) * 0.8, 0)
			ball.visible = k < 1.0
			(n.get_node("Light") as OmniLight3D).light_energy = maxf(0.0, 1.0 - f * 5.0) * 8.0


func _update_kraken_head(voyage: bool) -> void:
	var up: bool = voyage and not g.tentacles.is_empty()
	var dt: float = get_process_delta_time()
	if up and kraken_rise < 0.02:
		var bal := 0.0
		for tn in g.tentacles:
			bal += tn["side"]
		kraken_side = 1.0 if bal >= 0.0 else -1.0
	kraken_rise = move_toward(kraken_rise, 1.0 if up else 0.0, dt * (0.45 if up else 0.8))
	kraken_head.visible = kraken_rise > 0.01
	if not kraken_head.visible:
		return
	var ease_r: float = kraken_rise * kraken_rise * (3.0 - 2.0 * kraken_rise)
	var half: float = g.HULL_HALF * S
	kraken_head.position = Vector3(kraken_side * (half + 8.5), -6.2 + ease_r * 7.1 + sin(g.t * 1.1) * 0.25 - ship.position.y, -3.0)
	kraken_head.rotation = Vector3(sin(g.t * 0.7) * 0.06, kraken_side * PI * 0.5 + sin(g.t * 0.5) * 0.12, sin(g.t * 0.9) * 0.05)
	# A slow, unbothered blink every few seconds.
	var bl: float = clampf(1.0 - absf(fmod(g.t, 3.7) - 0.15) / 0.15, 0.0, 1.0)
	for nm in ["LidL", "LidR"]:
		var lid: Node3D = kraken_head.get_node(nm)
		lid.position.y = 0.75 - bl * 0.6
		lid.scale.y = 1.0 + bl * 0.5


func _update_extras(voyage: bool) -> void:
	kraken_omen.visible = voyage and g.event == "kraken" and g.kraken_warn > 0
	_update_kraken_head(voyage)
	# Port slides out of the fog over the last stretch of the voyage.
	var left: float = g.goal - g.distance
	var arrived: bool = g.phase == g.Phase.END and g.end_title.begins_with("LAND HO")
	island.visible = g.phase != g.Phase.LOBBY and not g.touring and (left < 150.0 or arrived)
	island.position = Vector3(-g.ship_y * S * 0.3 + 14.0, 0, -(42.0 + maxf(0.0, left) * 0.9))
	var tp = g.tour.target_pos() if g.touring and g.tour != null and voyage else null
	beacon.visible = tp != null
	if tp != null:
		beacon.position = to3(tp, 2.4 + absf(sin(g.t * 4.0)) * 0.35)
		beacon.rotation.y = g.t * 2.0
