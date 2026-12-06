extends RefCounted
## The crew of the Hull of a Time: eight sailors who should never have been
## allowed on a boat. Each player slot is its own character with its own
## silhouette, so you can tell who just ran past you without reading a name
## tag. Everything is built from primitives in code and tinted with the
## player's color, which stays the dominant color of the outfit.
##
## Model conventions: feet at the origin, facing -Z. Every character has the
## nodes ArmL, ArmR, LegL, LegR (animated by world3d.gd) plus Tag and Note
## labels, and carries "eye" and "top" metadata for the camera and the parrot.

const CREW := [
	{"name": "Cap'n Bluster", "blurb": "self-appointed captain", "leg": 0.62, "torso_r": 0.3, "torso_h": 0.86, "head_r": 0.27},
	{"name": "Deep-Sea Dot", "blurb": "never takes the helmet off", "leg": 0.55, "torso_r": 0.33, "torso_h": 0.8, "head_r": 0.3},
	{"name": "Old Squall", "blurb": "has seen worse. says so", "leg": 0.55, "torso_r": 0.31, "torso_h": 0.8, "head_r": 0.27},
	{"name": "Fern", "blurb": "botanist. brought the garden", "leg": 0.64, "torso_r": 0.25, "torso_h": 0.72, "head_r": 0.26},
	{"name": "Granny Gale", "blurb": "knits. shoves. knits", "leg": 0.36, "torso_r": 0.31, "torso_h": 0.68, "head_r": 0.26},
	{"name": "Maestro Wheeze", "blurb": "one shanty, forty verses", "leg": 0.8, "torso_r": 0.23, "torso_h": 0.74, "head_r": 0.24},
	{"name": "Definitely A Barrel", "blurb": "stowaway. nobody noticed", "leg": 0.36, "torso_r": 0.36, "torso_h": 0.92, "head_r": 0.25},
	{"name": "Cookie", "blurb": "the soup is also leaking", "leg": 0.5, "torso_r": 0.37, "torso_h": 0.8, "head_r": 0.28},
]

const SKIN_TONES := [
	Color("e8b98e"), Color("8d5a3b"), Color("f0c9a0"), Color("c99066"),
	Color("f3d2b3"), Color("6b4430"), Color("d7a57a"), Color("a86f4c"),
]

const UP := Vector3.UP
const RIGHT := Vector3.RIGHT
const FWD := Vector3.FORWARD


static func name_of(idx: int) -> String:
	return CREW[idx % CREW.size()]["name"]


static func build(w, idx: int) -> Node3D:
	var c: Dictionary = CREW[idx % CREW.size()]
	var root := Node3D.new()
	var col: Color = w.g.PLAYER_COLORS[idx]
	var m := {
		"main": w._std(col.lerp(Color(0.5, 0.5, 0.5), 0.1), 0.78),
		"dark": w._std(col.darkened(0.3), 0.8),
		"light": w._std(col.lightened(0.35), 0.75),
		"skin": w._std(SKIN_TONES[idx % SKIN_TONES.size()], 0.6),
		"hair": w._std(Color("2b1d14"), 0.85),
		"grey": w._std(Color(0.86, 0.86, 0.84), 0.85),
		"straw": w._std(Color(0.87, 0.74, 0.42), 0.9),
		"leaf": w._std(Color(0.25, 0.62, 0.2), 0.7),
		"clay": w._std(Color(0.72, 0.36, 0.22), 0.85),
		"glass": w._std(Color(0.05, 0.12, 0.18), 0.08),
		"rubber": w._std(Color(0.1, 0.1, 0.11), 0.6),
		"blush": w._std(Color(0.95, 0.55, 0.55), 0.7),
		"silver": w._std(Color(0.75, 0.8, 0.85), 0.25, 0.7),
	}
	var leg: float = c["leg"]
	var tr: float = c["torso_r"]
	var th: float = c["torso_h"]
	var hr: float = c["head_r"]
	var hip := leg + 0.04
	var tc := Vector3(0, hip + th * 0.5 - 0.08, 0)        # torso centre
	var neck := hip + th - 0.16
	var hc := Vector3(0, neck + hr * 0.85, 0)              # head centre
	var shoulder := Vector3(tr + 0.07, neck - 0.12, 0)
	var top := hc.y + hr
	var k = w.new_kit()
	var arm_k: Array = [w.new_kit(), w.new_kit()]         # left, right
	var leg_k: Array = [w.new_kit(), w.new_kit()]
	var sleeve: Material = m["main"]
	var hand: Material = m["skin"]
	var trouser: Material = w.mats["pants"]
	var boot: Material = w.mats["boot"]
	var boot_size := Vector3(0.2, 0.15, 0.32)
	var face := true
	var torso := true

	match idx % CREW.size():
		0:  # Cap'n Bluster: enormous hat, enormous moustache, modest competence.
			k.cyl(tr + 0.01, tr + 0.13, 0.44, Vector3(0, hip + 0.1, 0), m["main"])
			for s in [-1.0, 1.0]:
				k.ball(0.13, shoulder * Vector3(s, 1, 1) + Vector3(0, 0.12, 0), w.mats["brass"], Vector3(1.25, 0.45, 1.25))
				for i in 3:
					k.ball(0.035, Vector3(s * 0.09, tc.y + 0.22 - i * 0.16, -tr * 0.97), w.mats["brass"])
				k.capsule(0.05, 0.3, hc + Vector3(s * 0.14, -hr * 0.3, -hr * 0.9), m["hair"], Basis(FWD, s * 1.15))
				k.box(Vector3(0.13, 0.04, 0.04), hc + Vector3(s * 0.11, hr * 0.42, -hr * 0.86), m["hair"], Basis(FWD, s * -0.35))
			k.box(Vector3(0.1, 0.5, 0.03), tc + Vector3(0, 0.05, -tr * 0.96), w.mats["white"], Basis(FWD, 0.5))
			var brim := hc.y + hr * 0.62
			k.cyl(0.45, 0.45, 0.05, Vector3(0, brim, 0), w.mats["black"], Basis.IDENTITY, 3)
			k.ball(0.26, Vector3(0, brim + 0.05, 0), w.mats["black"], Vector3(1, 0.75, 1))
			for a in [0.0, TAU / 3.0, -TAU / 3.0]:
				var b := Basis(UP, a + PI)
				k.box(Vector3(0.62, 0.2, 0.04), Vector3(0, brim + 0.1, 0) + b * Vector3(0, 0, 0.2), w.mats["black"], b * Basis(RIGHT, 0.35))
				k.box(Vector3(0.62, 0.035, 0.05), Vector3(0, brim + 0.2, 0) + b * Vector3(0, 0, 0.165), w.mats["brass"], b * Basis(RIGHT, 0.35))
			k.capsule(0.07, 0.6, Vector3(0.22, brim + 0.3, 0.12), w.mats["white"], Basis(FWD, -0.5) * Basis(RIGHT, -0.5))
			k.ball(0.06, Vector3(0, brim + 0.12, -0.3), m["main"])
			top = brim + 0.5
		1:  # Deep-Sea Dot: lives inside a brass diving helmet.
			face = false
			hand = m["rubber"]
			boot = w.mats["brass"]
			boot_size = Vector3(0.26, 0.2, 0.38)
			trouser = m["dark"]
			k.ball(0.37, hc, w.mats["brass"])
			k.cyl(0.21, 0.21, 0.1, hc + Vector3(0, 0, -0.32), w.mats["brass"], Basis(RIGHT, PI * 0.5), 16)
			k.cyl(0.165, 0.165, 0.11, hc + Vector3(0, 0, -0.325), m["glass"], Basis(RIGHT, PI * 0.5), 16)
			for s in [-1.0, 1.0]:
				k.ball(0.055, hc + Vector3(s * 0.07, 0.01, -0.37), w.mats["white"], Vector3(1, 1.15, 0.5))
				k.ball(0.026, hc + Vector3(s * 0.07, 0.0, -0.395), w.mats["black"])
				k.cyl(0.11, 0.11, 0.08, hc + Vector3(s * 0.34, 0.03, 0), w.mats["brass"], Basis(FWD, PI * 0.5), 12)
				k.cyl(0.08, 0.08, 0.09, hc + Vector3(s * 0.345, 0.03, 0), m["glass"], Basis(FWD, PI * 0.5), 12)
			k.cyl(0.09, 0.09, 0.08, hc + Vector3(0, 0.36, 0), w.mats["brass"], Basis.IDENTITY, 10)
			k.cyl(0.34, 0.43, 0.16, Vector3(0, neck + 0.04, 0), w.mats["brass"], Basis.IDENTITY, 16)
			for i in 8:
				var a := i * TAU / 8.0
				k.ball(0.035, Vector3(sin(a) * 0.4, neck + 0.02, cos(a) * 0.4), w.mats["iron"])
			k.box(Vector3(0.3, 0.26, 0.08), tc + Vector3(0, 0.08, -tr * 0.95), w.mats["iron"])
			k.cyl(tr + 0.02, tr + 0.02, 0.08, Vector3(0, hip + 0.12, 0), w.mats["boot"])
			for i in 6:
				var a2 := i * TAU / 6.0 + 0.5
				k.box(Vector3(0.11, 0.14, 0.07), Vector3(sin(a2) * (tr + 0.03), hip + 0.12, cos(a2) * (tr + 0.03)), w.mats["iron"], Basis(UP, a2))
			# Air hose looping from the helmet to a coil on the back.
			k.torus(0.1, 0.17, tc + Vector3(0, 0.05, tr + 0.03), w.mats["rope"], Basis(RIGHT, PI * 0.5))
			k.rod(hc + Vector3(0, 0.1, 0.34), tc + Vector3(0.1, 0.2, tr + 0.05), 0.035, w.mats["rope"])
			top = hc.y + 0.42
		2:  # Old Squall: sou'wester, oilskins, a beard with its own weather.
			k.cyl(tr + 0.01, tr + 0.12, 0.5, Vector3(0, hip + 0.06, 0), m["main"])
			k.box(Vector3(0.05, 0.6, 0.03), tc + Vector3(0, 0, -tr * 0.97), m["dark"])
			for i in 3:
				k.ball(0.03, tc + Vector3(0.06, 0.2 - i * 0.2, -tr * 0.98), w.mats["brass"])
			k.ball(0.3, hc + Vector3(0, hr * 0.42, 0.02), m["main"], Vector3(1, 0.78, 1))
			k.ball(0.44, hc + Vector3(0, hr * 0.4, 0.12), m["main"], Vector3(0.95, 0.12, 1.3), Basis(RIGHT, -0.28))
			k.ball(0.27, hc + Vector3(0, -hr * 0.7, -hr * 0.42), m["grey"], Vector3(1.08, 1.25, 0.85))
			for s in [-1.0, 1.0]:
				k.ball(0.1, hc + Vector3(s * 0.11, -hr * 0.28, -hr * 0.9), m["grey"], Vector3(1.2, 0.7, 0.8))
				k.box(Vector3(0.14, 0.06, 0.06), hc + Vector3(s * 0.11, hr * 0.3, -hr * 0.9), m["grey"], Basis(FWD, s * 0.3))
			# Today's catch, kept where any sensible person keeps a fish.
			k.ball(0.11, Vector3(tr + 0.06, hip + 0.3, -0.1), m["silver"], Vector3(0.45, 1.3, 0.8), Basis(FWD, -0.3))
			k.box(Vector3(0.02, 0.12, 0.14), Vector3(tr + 0.1, hip + 0.47, -0.1), m["silver"], Basis(FWD, -0.3))
			k.ball(0.02, Vector3(tr + 0.1, hip + 0.22, -0.16), w.mats["black"])
			boot = m["dark"]
			top = hc.y + hr * 0.42 + 0.26
		3:  # Fern: brought more plants than clothes.
			trouser = m["straw"]
			k.box(Vector3(0.32, 0.36, 0.04), tc + Vector3(0, -0.1, -tr * 0.95), m["straw"])
			for s in [-1.0, 1.0]:
				k.box(Vector3(0.05, 0.5, 0.03), tc + Vector3(s * 0.12, 0.16, -tr * 0.9), m["straw"])
				k.torus(0.05, 0.075, hc + Vector3(s * 0.1, hr * 0.12, -hr * 0.9), w.mats["brass"], Basis(RIGHT, PI * 0.5))
				k.ball(0.11, hc + Vector3(s * hr * 0.95, -hr * 0.15, 0.06), m["hair"])
				k.ball(0.022, hc + Vector3(s * 0.15, -hr * 0.15, -hr * 0.88), m["blush"])
			k.box(Vector3(0.06, 0.015, 0.02), hc + Vector3(0, hr * 0.12, -hr * 0.98), w.mats["brass"])
			var hat := hc.y + hr * 0.7
			k.cyl(0.5, 0.5, 0.035, Vector3(0, hat, 0), m["straw"], Basis(RIGHT, 0.08), 18)
			k.cyl(0.22, 0.26, 0.2, Vector3(0, hat + 0.1, 0), m["straw"], Basis.IDENTITY, 14)
			k.cyl(0.265, 0.265, 0.06, Vector3(0, hat + 0.04, 0), m["dark"], Basis.IDENTITY, 14)
			k.rod(Vector3(0, hat + 0.2, 0), Vector3(0.03, hat + 0.46, 0), 0.02, m["leaf"])
			for s in [-1.0, 1.0]:
				k.ball(0.1, Vector3(0.03 + s * 0.1, hat + 0.47, 0), m["leaf"], Vector3(1.3, 0.22, 0.7), Basis(FWD, s * 0.5))
			# Backpack planter: the real passenger.
			var pack := tc + Vector3(0, 0.02, tr + 0.13)
			k.box(Vector3(0.4, 0.42, 0.22), pack, w.mats["wood_light"])
			k.cyl(0.15, 0.11, 0.2, pack + Vector3(0, 0.31, 0), m["clay"])
			k.ball(0.17, pack + Vector3(0, 0.52, 0), m["leaf"], Vector3(1.1, 0.9, 1.1))
			k.ball(0.13, pack + Vector3(0.13, 0.66, 0.03), m["leaf"])
			k.ball(0.12, pack + Vector3(-0.12, 0.62, -0.03), m["leaf"])
			k.ball(0.055, pack + Vector3(-0.05, 0.78, 0), w._std(Color(0.95, 0.3, 0.4), 0.6))
			k.ball(0.03, pack + Vector3(-0.05, 0.8, -0.04), w.mats["brass"])
			top = hat + 0.55
		4:  # Granny Gale: tiny, armed with a handbag.
			k.cyl(tr, tr + 0.16, leg + 0.08, Vector3(0, hip - (leg + 0.08) * 0.5 + 0.12, 0), m["dark"])
			k.cyl(0.14, tr + 0.12, 0.32, Vector3(0, neck - 0.14, 0), m["light"])
			for i in 10:
				var a3 := i * TAU / 10.0
				k.ball(0.035, Vector3(sin(a3) * (tr + 0.11), neck - 0.31, cos(a3) * (tr + 0.11)), m["light"])
			k.ball(0.05, Vector3(0, neck - 0.06, -0.17), w.mats["brass"])
			k.ball(hr * 1.03, hc + Vector3(0, hr * 0.14, 0.05), m["grey"], Vector3(1, 0.9, 1))
			var bun := hc + Vector3(0, hr * 1.02, 0.08)
			k.ball(0.14, bun, m["grey"])
			k.rod(bun + Vector3(-0.26, -0.08, 0.02), bun + Vector3(0.24, 0.12, -0.02), 0.014, w.mats["wood_light"])
			k.rod(bun + Vector3(0.26, -0.08, 0.02), bun + Vector3(-0.24, 0.12, -0.02), 0.014, w.mats["wood_light"])
			k.ball(0.07, bun + Vector3(0.15, 0.02, 0.06), m["main"])
			for s in [-1.0, 1.0]:
				k.torus(0.045, 0.065, hc + Vector3(s * 0.095, -hr * 0.02, -hr * 0.93), w.mats["white"], Basis(RIGHT, PI * 0.5))
				k.ball(0.05, hc + Vector3(s * 0.16, -hr * 0.32, -hr * 0.78), m["blush"], Vector3(1, 0.7, 0.5))
			arm_k[1].box(Vector3(0.09, 0.2, 0.26), Vector3(0, -0.74, 0), w.mats["cloth_red"])
			arm_k[1].torus(0.07, 0.09, Vector3(0, -0.6, 0), w.mats["boot"], Basis(FWD, PI * 0.5))
			arm_k[1].ball(0.03, Vector3(0, -0.64, -0.13), w.mats["brass"])
			top = bun.y + 0.16
		5:  # Maestro Wheeze: all leg, all feather, one concertina.
			trouser = m["light"]
			for s in [-1.0, 1.0]:
				k.ball(0.14, shoulder * Vector3(s, 1, 1) + Vector3(-s * 0.03, 0.04, 0), m["light"])
				k.capsule(0.02, 0.2, hc + Vector3(s * 0.1, -hr * 0.3, -hr * 0.93), m["hair"], Basis(FWD, s * 1.9))
			k.box(Vector3(0.52, 0.75, 0.04), tc + Vector3(0, -0.02, tr + 0.07), m["dark"], Basis(RIGHT, -0.16))
			k.cyl(0.0, 0.06, 0.2, hc + Vector3(0, -hr * 1.0, -hr * 0.6), m["hair"], Basis(RIGHT, PI), 8)
			var hy := hc.y + hr * 0.62
			var tilt := Basis(FWD, 0.28)
			k.cyl(0.52, 0.52, 0.03, Vector3(0, hy, 0), m["dark"], tilt, 18)
			k.ball(0.23, Vector3(0, hy + 0.05, 0), m["main"], Vector3(1, 0.62, 1), tilt)
			k.capsule(0.045, 0.85, Vector3(-0.3, hy + 0.3, 0.2), w._std(Color(1.0, 0.85, 0.25), 0.6), Basis(FWD, 0.6) * Basis(RIGHT, -0.7))
			# The concertina, worn ready at all times. Nobody asked.
			var sq := tc + Vector3(0, -0.12, -(tr + 0.12))
			var lay := Basis(FWD, PI * 0.5)
			k.cyl(0.11, 0.11, 0.26, sq, w.mats["boot"], lay, 6)
			for i in 4:
				k.cyl(0.125, 0.125, 0.02, sq + Vector3(-0.09 + i * 0.06, 0, 0), m["light"], lay, 6)
			for s in [-1.0, 1.0]:
				k.cyl(0.14, 0.14, 0.05, sq + Vector3(s * 0.155, 0, 0), w.mats["wood"], lay, 6)
				k.ball(0.03, sq + Vector3(s * 0.185, 0, 0), w.mats["brass"])
			k.rod(sq + Vector3(-0.15, 0.1, 0.05), Vector3(0.1, neck, 0.1), 0.015, w.mats["boot"])
			top = hy + 0.6
		6:  # Definitely A Barrel: a stowaway with total commitment to the bit.
			torso = false
			hc.y = hip + th - 0.02
			shoulder = Vector3(tr + 0.06, hip + th - 0.3, 0)
			k.cyl(0.31, 0.31, th, Vector3(0, hip + th * 0.5 - 0.05, 0), w.mats["wood"], Basis.IDENTITY, 16)
			k.cyl(0.38, 0.38, th * 0.5, Vector3(0, hip + th * 0.5 - 0.05, 0), w.mats["wood_light"], Basis.IDENTITY, 16)
			k.cyl(0.35, 0.35, th * 0.78, Vector3(0, hip + th * 0.5 - 0.05, 0), w.mats["wood"], Basis.IDENTITY, 16)
			for f in [0.1, 0.36, 0.64, 0.9]:
				var rr := 0.325 + 0.065 * sin(f * PI)
				k.cyl(rr, rr, 0.06, Vector3(0, hip - 0.05 + th * f, 0), m["main"], Basis.IDENTITY, 16)
			k.cyl(0.27, 0.27, 0.02, Vector3(0, hip + th - 0.06, 0), w.mats["hole"], Basis.IDENTITY, 14)
			# The lid, worn as a hat and occasionally as a disguise.
			var lid := Basis(RIGHT, 0.3)
			k.cyl(0.36, 0.36, 0.05, hc + Vector3(0, hr * 0.78, 0.06), w.mats["wood_dark"], lid, 16)
			k.cyl(0.365, 0.365, 0.02, hc + Vector3(0, hr * 0.78, 0.06), m["main"], lid, 16)
			k.ball(0.05, hc + Vector3(0, hr * 0.78 + 0.05, 0.05), w.mats["brass"])
			k.box(Vector3(0.2, 0.12, 0.02), Vector3(0, hip + th * 0.5, -0.385), w.mats["white"])
			k.box(Vector3(0.14, 0.02, 0.025), Vector3(0, hip + th * 0.5 + 0.02, -0.39), w.mats["black"])
			k.box(Vector3(0.1, 0.02, 0.025), Vector3(-0.02, hip + th * 0.5 - 0.02, -0.39), w.mats["black"])
			top = hc.y + hr * 0.78 + 0.16
		7:  # Cookie: the galley is wherever Cookie happens to be standing.
			k.box(Vector3(0.5, 0.62, 0.04), tc + Vector3(0, -0.12, -tr * 0.93), w.mats["white"])
			k.ball(0.07, tc + Vector3(0.1, -0.2, -tr * 0.95 - 0.02), w._std(Color(0.55, 0.3, 0.12), 0.9), Vector3(1.2, 0.8, 0.2))
			k.ball(0.05, tc + Vector3(-0.12, -0.02, -tr * 0.95 - 0.02), w._std(Color(0.5, 0.6, 0.2), 0.9), Vector3(1, 1.3, 0.2))
			k.ball(0.04, tc + Vector3(-0.05, -0.3, -tr * 0.95 - 0.02), w._std(Color(0.75, 0.2, 0.15), 0.9), Vector3(1.4, 1, 0.2))
			k.cyl(tr + 0.012, tr + 0.012, 0.05, Vector3(0, hip + 0.3, 0), w.mats["white"])
			k.ball(0.17, Vector3(0, neck + 0.0, -0.06), w.mats["cloth_red"], Vector3(1.5, 0.5, 1.4))
			k.ball(0.06, Vector3(0.05, neck - 0.04, -0.27), w.mats["cloth_red"])
			var ty := hc.y + hr * 0.7
			k.cyl(0.25, 0.22, 0.1, Vector3(0, ty + 0.02, 0), m["dark"], Basis.IDENTITY, 14)
			k.cyl(0.24, 0.2, 0.34, Vector3(0, ty + 0.2, 0), w.mats["white"], Basis.IDENTITY, 14)
			for i in 6:
				var a4 := i * TAU / 6.0
				k.ball(0.15, Vector3(sin(a4) * 0.17, ty + 0.4, cos(a4) * 0.17), w.mats["white"])
			k.ball(0.18, Vector3(0, ty + 0.46, 0), w.mats["white"])
			for s in [-1.0, 1.0]:
				k.ball(0.06, hc + Vector3(s * 0.17, -hr * 0.25, -hr * 0.8), m["blush"], Vector3(1, 0.8, 0.5))
				k.capsule(0.03, 0.2, hc + Vector3(s * 0.09, -hr * 0.33, -hr * 0.93), m["hair"], Basis(FWD, s * 1.3))
				k.ball(0.035, hc + Vector3(s * 0.19, -hr * 0.22, -hr * 0.88), m["hair"])
			# Never puts the spoon down. Not for the kraken, not for anyone.
			arm_k[1].rod(Vector3(0, -0.5, 0), Vector3(0, -0.72, -0.5), 0.025, w.mats["wood_light"])
			arm_k[1].ball(0.1, Vector3(0, -0.74, -0.56), w.mats["wood_light"], Vector3(1, 0.4, 1.3))
			top = ty + 0.64

	if torso:
		k.capsule(tr, th, tc, m["main"])
		k.cyl(tr + 0.012, tr + 0.012, 0.09, Vector3(0, hip + 0.1, 0), w.mats["boot"], Basis.IDENTITY, 14)
		k.box(Vector3(0.1, 0.11, 0.04), Vector3(0, hip + 0.1, -tr - 0.005), w.mats["brass"])
	if face:
		k.ball(hr, hc, m["skin"])
		k.ball(hr * 0.2, hc + Vector3(0, -hr * 0.12, -hr * 0.98), m["skin"])
		var big := 1.25 if idx % CREW.size() == 6 else 1.0  # the barrel is nervous
		for s in [-1.0, 1.0]:
			k.ball(hr * 0.23 * big, hc + Vector3(s * hr * 0.37, hr * 0.14, -hr * 0.8), w.mats["white"])
			k.ball(hr * 0.12 * big, hc + Vector3(s * hr * 0.37, hr * 0.14, -hr * (0.8 + 0.19 * big)), w.mats["black"])
		k.box(Vector3(hr * 0.42, 0.025, 0.03), hc + Vector3(0, -hr * 0.5, -hr * 0.9), w.mats["boot"])
	k.commit(root)

	var arm_len := clampf(th * 0.72, 0.42, 0.62)
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		var arm := Node3D.new()
		arm.name = "ArmL" if i == 0 else "ArmR"
		arm.position = shoulder * Vector3(s, 1, 1)
		root.add_child(arm)
		arm_k[i].capsule(0.09, arm_len, Vector3(0, -arm_len * 0.5 + 0.06, 0), sleeve)
		arm_k[i].ball(0.1, Vector3(0, -arm_len + 0.02, 0), hand)
		arm_k[i].commit(arm)
		var lg := Node3D.new()
		lg.name = "LegL" if i == 0 else "LegR"
		lg.position = Vector3(s * 0.14, hip, 0)
		root.add_child(lg)
		leg_k[i].capsule(0.115, leg, Vector3(0, -leg * 0.5, 0), trouser)
		leg_k[i].box(boot_size, Vector3(0, -leg + 0.05, -0.05), boot)
		leg_k[i].commit(lg)

	var tag: Label3D = w._label("P%d" % (idx + 1), 40, col)
	tag.name = "Tag"
	tag.position = Vector3(0, top + 0.28, 0)
	root.add_child(tag)
	var note: Label3D = w._label("", 32, Color("ff6b6b"))
	note.name = "Note"
	note.position = Vector3(0, top + 0.56, 0)
	root.add_child(note)
	root.set_meta("eye", clampf(hc.y + 0.02, 1.3, 1.72))
	root.set_meta("top", top)
	return root
