class_name JeepneyModel
extends RefCounted

# The gaudy Philippine jeepney in its local frame:
# origin on ground under body centre, +Z forward, +X driver's left, +Y up.

const FRONT_AXLE := 2.7
const REAR_AXLE := -2.1
const WHEEL_R := 0.42
const BODY_TOP := 2.4
const DECK := 0.82
const SEAT_Y := 1.17
const SEAT_X := 0.68
const BENCH_FRONT := 0.55
const BENCH_BACK := -3.28
const BENCH_LEN := BENCH_FRONT - BENCH_BACK
const PER_SIDE := 6

const ROUTES := ["BACLARAN - DIVISORIA", "QUIAPO - CUBAO", "LAWTON - PASAY", "KALAW - MABINI"]
const NAMES := ["SIR JEEPS", "DADDY'S GIRL", "BAYAD MUNA", "GOD BLESS OUR TRIP"]

static var _body_mesh: ArrayMesh = null
static var _wheel_mesh: ArrayMesh = null
static var _coin_mesh: ArrayMesh = null

static func clear_caches() -> void:
	_body_mesh = null
	_wheel_mesh = null
	_coin_mesh = null

static func _pc(hex: int, fin: int = Dice.Finish.PAINT, wear: int = 2) -> Color:
	return Dice.paint_code(hex, fin, wear)

static func _pitch(a: float) -> Quaternion:
	return Quaternion(Vector3.RIGHT, a)

static func _roll(a: float) -> Quaternion:
	return Quaternion(Vector3.BACK, a)

static func _facing_z() -> Quaternion:
	return _pitch(PI * 0.5)

static func _facing_x() -> Quaternion:
	return _roll(PI * 0.5)

static func cabin_side(seat_idx: int) -> int:
	return 1 if seat_idx < PER_SIDE else -1

static func cabin_yaw(side: int) -> float:
	return -PI * 0.5 if side > 0 else PI * 0.5

static func cabin_seat_pos(side: int, z: float, height: float) -> Vector3:
	return Vector3(float(side) * SEAT_X, SEAT_Y + 0.1 - 0.86 * height, z)

static func cabin_bench_zs(count: int) -> Array[float]:
	var out: Array[float] = []
	if count <= 0:
		return out
	var span := BENCH_LEN / float(count)
	var z := BENCH_FRONT
	for _i in range(count):
		out.append(z - span * 0.5)
		z -= span
	return out

static func wheel_positions() -> Array[Vector3]:
	return [
		Vector3(0.95, WHEEL_R, FRONT_AXLE),
		Vector3(-0.95, WHEEL_R, FRONT_AXLE),
		Vector3(0.95, WHEEL_R, REAR_AXLE),
		Vector3(-0.95, WHEEL_R, REAR_AXLE),
	]

static func build_body_mesh() -> ArrayMesh:
	if _body_mesh != null:
		return _body_mesh
	var p := MeshKit.Parts.new()
	var CHROME := _pc(0xdfe4ec, Dice.Finish.CHROME, 1)
	var STAINLESS := _pc(0xb4bac4, Dice.Finish.METAL, 2)
	var RUBBER := _pc(0x2a2626, Dice.Finish.PLASTIC, 3)
	var STEEL := _pc(0x3b3a40, Dice.Finish.METAL, 3)
	var GLASS := _pc(0x9ad4e8, Dice.Finish.GLASS, 1)
	var FLOOR := _pc(0x4a3a2c, Dice.Finish.WOOD, 4)
	var SHADOW := _pc(0x2b2430, Dice.Finish.PLASTIC, 2)
	var BODY := _pc(0xe3262f, Dice.Finish.PAINT, 2)
	var BODY2 := _pc(0xf7c31f, Dice.Finish.PAINT, 2)
	var BODY3 := _pc(0x1f6fe0, Dice.Finish.PAINT, 3)
	var MINT := _pc(0x28c48a, Dice.Finish.PAINT, 2)
	var PINK := _pc(0xff4fa3, Dice.Finish.PAINT, 2)
	var WHITE := _pc(0xf4efe4, Dice.Finish.PAINT, 2)
	var ORANGE := _pc(0xff7a1a, Dice.Finish.PAINT, 2)
	var LAMP := _pc(0xfff6c8, Dice.Finish.GLOW, 1)
	var RED_LAMP := _pc(0xff2a2a, Dice.Finish.GLOW, 1)
	var AMBER := _pc(0xffa21a, Dice.Finish.GLOW, 1)
	var BLUE_LAMP := _pc(0x4fc3ff, Dice.Finish.GLOW, 1)
	var VINYL := _pc(0x9a1830, Dice.Finish.PLASTIC, 2)
	var WOOD := _pc(0xb07a3c, Dice.Finish.WOOD, 2)
	var ROPE := _pc(0xf0c419, Dice.Finish.CLOTH, 2)
	var TARP := _pc(0x2a6fd6, Dice.Finish.CLOTH, 3)
	var SACK := _pc(0xd9b36c, Dice.Finish.CLOTH, 3)
	var CHAIR := _pc(0x2fb34a, Dice.Finish.PLASTIC, 2)
	var INK_BLACK := _pc(0x111111, Dice.Finish.PLASTIC, 0)
	var RIBBONS := [0xff2d55, 0xffd60a, 0x30d158, 0x0a84ff, 0xbf5af2, 0xff9f0a].map(func(h): return _pc(h, Dice.Finish.CLOTH, 1))
	var CURTAINS := [0xff4fa3, 0xf4efe4, 0x28c48a, 0xffd60a].map(func(h): return _pc(h, Dice.Finish.CLOTH, 2))
	var SKY_TOP := _pc(0x1c2a78, Dice.Finish.PAINT, 1)
	var SKY_MID := _pc(0x7b3fe4, Dice.Finish.PAINT, 1)
	var SKY_LOW := _pc(0xff4f7a, Dice.Finish.PAINT, 1)
	var SKY_GLOW := _pc(0xff9a2a, Dice.Finish.PAINT, 1)
	var SUN := _pc(0xffe14a, Dice.Finish.PAINT, 0)
	var VOLCANO := _pc(0x4a3a7a, Dice.Finish.PAINT, 1)
	var SEA := _pc(0x0f6fb8, Dice.Finish.PAINT, 1)
	var PALM := _pc(0x1f9a4a, Dice.Finish.PAINT, 1)
	var TRUNK := _pc(0x6a3e1e, Dice.Finish.PAINT, 1)

	# Chassis & running boards
	p.box(Vector3(0, 0.58, -0.1), Vector3(1.86, 0.32, 6.7), STEEL)
	for side in [-1, 1]:
		p.box(Vector3(side * 1.06, 0.52, 0.17), Vector3(0.22, 0.06, 3.5), CHROME)
		p.box(Vector3(side * 1.18, 0.50, 0.17), Vector3(0.03, 0.04, 3.4), PINK, Quaternion.IDENTITY, false)
	p.rod(Vector3(-0.6, 0.38, -2.8), Vector3(-0.6, 0.38, -3.55), 0.08, CHROME)

	# Long nose hood
	p.box(Vector3(0, 1.02, 2.55), Vector3(1.62, 0.56, 1.75), BODY)
	p.box(Vector3(0, 1.32, 2.55), Vector3(1.5, 0.06, 1.7), BODY2)
	p.box(Vector3(0, 1.362, 2.55), Vector3(0.1, 0.025, 1.7), CHROME, Quaternion.IDENTITY, false)
	for side in [-1, 1]:
		p.box(Vector3(side * 0.7, 1.358, 2.55), Vector3(0.04, 0.02, 1.68), CHROME, Quaternion.IDENTITY, false)
		p.box(Vector3(side * 0.818, 0.84, 2.55), Vector3(0.015, 0.16, 1.72), STAINLESS, Quaternion.IDENTITY, false)
		p.box(Vector3(side * 0.818, 1.10, 2.63), Vector3(0.015, 0.12, 1.5), BODY2, Quaternion.IDENTITY, false)
		p.box(Vector3(side * 0.825, 1.02, 2.75), Vector3(0.015, 0.07, 1.25), ORANGE, Quaternion.IDENTITY, false)
		# Front fenders & mudflaps
		p.box(Vector3(side * 0.92, 0.95, FRONT_AXLE), Vector3(0.32, 0.12, 1.15), BODY3)
		p.box(Vector3(side * 1.085, 0.95, FRONT_AXLE), Vector3(0.02, 0.13, 1.16), CHROME, Quaternion.IDENTITY, false)
		p.cylinder(Vector3(side * 0.93, 1.1, 3.05), Vector3(0.13, 0.24, 0.13), CHROME, _facing_z())
		p.cylinder(Vector3(side * 0.93, 1.1, 3.18), Vector3(0.1, 0.02, 0.1), AMBER, _facing_z(), false)
		_add_horse(p, Vector3(side * 0.92, 1.01, 2.55), 0.8, CHROME, false)
		p.box(Vector3(side * 0.95, 0.5, FRONT_AXLE - 0.58), Vector3(0.32, 0.42, 0.03), RUBBER)

	# Grille, headlamps, bumper, bull bar, twin trumpet horns
	p.box(Vector3(0, 0.98, 3.44), Vector3(1.4, 0.55, 0.06), SHADOW)
	for i in range(9):
		p.box(Vector3(-0.6 + i * 0.15, 0.98, 3.48), Vector3(0.05, 0.5, 0.04), CHROME, Quaternion.IDENTITY, false)
	p.box(Vector3(0, 1.28, 3.47), Vector3(1.48, 0.07, 0.08), CHROME)
	p.box(Vector3(0, 0.62, 3.6), Vector3(2.0, 0.16, 0.18), CHROME)
	for x in [-0.75, -0.45, 0.45, 0.75]:
		p.cylinder(Vector3(x, 0.82, 3.62), Vector3(0.16, 0.06, 0.16), LAMP, _facing_z())
	for x in [-0.55, 0.55]:
		p.cylinder(Vector3(x, 1.02, 3.47), Vector3(0.26, 0.06, 0.26), LAMP, _facing_z())
		p.cylinder(Vector3(x, 1.02, 3.45), Vector3(0.32, 0.05, 0.32), CHROME, _facing_z())
	for x in [-0.25, 0.25]:
		p.cylinder(Vector3(x, 0.78, 3.62), Vector3(0.08, 0.35, 0.08), CHROME, _facing_z())
	for x in [-0.6, 0.6]:
		p.rod(Vector3(x, 0.7, 3.66), Vector3(x, 1.44, 3.62), 0.055, CHROME)
	p.rod(Vector3(-0.64, 1.44, 3.62), Vector3(0.64, 1.44, 3.62), 0.055, CHROME)
	for x in [-0.32, 0.32]:
		p.cylinder(Vector3(x, 1.55, 3.62), Vector3(0.2, 0.1, 0.2), CHROME, _facing_z())
		p.cylinder(Vector3(x, 1.55, 3.675), Vector3(0.16, 0.02, 0.16), AMBER, _facing_z(), false)

	# Herd of charging chrome hood horses (winged leader!)
	var horses := [
		[0.0, 3.25, 1.35, true], [-0.5, 3.15, 1.0, false], [0.5, 3.15, 1.0, false],
		[-0.25, 2.85, 1.0, false], [0.25, 2.85, 1.0, false], [-0.55, 2.55, 0.9, false],
		[0.55, 2.55, 0.9, false], [-0.3, 2.2, 0.85, false], [0.3, 2.2, 0.85, false]
	]
	for h in horses:
		_add_horse(p, Vector3(h[0], 1.35, h[1]), h[2], CHROME, h[3])

	# Whip antennas & forest of side mirrors
	for side in [-1, 1]:
		_add_antenna(p, Vector3(side * 0.97, 0.72, 3.62), Vector3(side * 0.2, 1.9, -1.1), side + 1, 5, CHROME, RED_LAMP, RIBBONS)
		for m in [[1.75, 1.95, 0.0], [1.95, 1.75, 0.25], [1.55, 1.6, -0.2]]:
			var stalk := Vector3(side * 0.95, 1.3, m[0])
			var head := Vector3(side * (1.28 + absf(m[2]) * 0.3), m[1], m[0] + 0.08)
			var turn := Dice.yaw_quat(-side * 0.3)
			p.rod(stalk, head, 0.03, CHROME, false)
			p.box(head, Vector3(0.24, 0.17, 0.05), CHROME, turn)
			p.box(head + turn * Vector3(0, 0, -0.03), Vector3(0.2, 0.13, 0.012), GLASS, turn, false)

	# Split windscreen, visor, tassels, dashboard altar, Santo Nino, steering wheel
	p.box(Vector3(0, 1.82, 1.62), Vector3(1.9, 0.9, 0.05), GLASS, Quaternion.IDENTITY, false)
	for x in [-0.97, 0.97]:
		p.box(Vector3(x, 1.82, 1.62), Vector3(0.07, 1.0, 0.09), CHROME)
	p.box(Vector3(0, 2.32, 1.62), Vector3(2.0, 0.08, 0.1), CHROME)
	p.box(Vector3(0, 1.36, 1.62), Vector3(2.0, 0.08, 0.1), CHROME)
	p.box(Vector3(0, 1.82, 1.65), Vector3(0.05, 0.9, 0.04), CHROME, Quaternion.IDENTITY, false)
	p.box(Vector3(0, 2.42, 1.78), Vector3(2.06, 0.12, 0.38), BODY3)
	for i in range(18):
		var x := -0.95 + float(i) * (1.9 / 17.0)
		p.box(Vector3(x, 2.31, 1.95), Vector3(0.035, 0.09 + (i % 3) * 0.02, 0.012), RIBBONS[i % RIBBONS.size()], Quaternion.IDENTITY, false)
	p.box(Vector3(0, 1.4, 1.42), Vector3(1.8, 0.16, 0.3), SHADOW, Quaternion.IDENTITY, false)
	p.box(Vector3(-0.5, 1.56, 1.45), Vector3(0.16, 0.18, 0.1), BODY2)
	p.sphere(Vector3(-0.5, 1.7, 1.45), Vector3(0.09, 0.09, 0.09), WHITE, Quaternion.IDENTITY, false)
	p.box(Vector3(0.45, 1.53, 1.48), Vector3(0.12, 0.12, 0.12), PINK, Dice.yaw_quat(0.5))
	p.cylinder(Vector3(0.48, 1.55, 1.25), Vector3(0.4, 0.04, 0.4), RUBBER, _pitch(1.0))
	p.rod(Vector3(0.48, 1.55, 1.25), Vector3(0.48, 1.4, 1.43), 0.05, STEEL)
	for side in [-1, 1]:
		p.box(Vector3(side * 1.0, 1.08, 1.2), Vector3(0.06, 0.62, 0.8), BODY)
		p.rod(Vector3(side * 1.08, 1.0, 1.62), Vector3(side * 1.08, 1.9, 1.62), 0.035, CHROME, false)

	# Passenger body with airbrushed Mayon sunset mural, window posts, curtains, rain tarp
	var body_len := 5.0
	var cz := -0.9
	var back := cz - body_len * 0.5
	var face := 1.07
	for side in [-1, 1]:
		var x: float = float(side) * 1.03
		p.box(Vector3(x, 1.08, cz), Vector3(0.08, 0.66, body_len), BODY)
		# Stainless skirt + sunset sky bands + volcano + sun + sea + palms
		p.box(Vector3(side * (face + 0.008), 0.835, cz), Vector3(0.012, 0.17, body_len - 0.12), STAINLESS, Quaternion.IDENTITY, false)
		p.box(Vector3(side * (face + 0.008), 1.00, cz), Vector3(0.012, 0.09, body_len - 0.12), SKY_GLOW, Quaternion.IDENTITY, false)
		p.box(Vector3(side * (face + 0.008), 1.08, cz), Vector3(0.012, 0.08, body_len - 0.12), SKY_LOW, Quaternion.IDENTITY, false)
		p.box(Vector3(side * (face + 0.008), 1.17, cz), Vector3(0.012, 0.10, body_len - 0.12), SKY_MID, Quaternion.IDENTITY, false)
		p.box(Vector3(side * (face + 0.008), 1.28, cz), Vector3(0.012, 0.13, body_len - 0.12), SKY_TOP, Quaternion.IDENTITY, false)
		p.cylinder(Vector3(side * (face + 0.018), 1.1, cz + 0.55), Vector3(0.3, 0.012, 0.3), SUN, _facing_x(), false)
		p.wedge(Vector3(side * (face + 0.025), 1.12, cz + 0.25), Vector3(0.012, 0.33, 0.75), VOLCANO, Quaternion.IDENTITY, false)
		p.wedge(Vector3(side * (face + 0.025), 1.12, cz - 0.45), Vector3(0.012, 0.33, 0.75), VOLCANO, Dice.yaw_quat(PI), false)
		p.box(Vector3(side * (face + 0.035), 0.985, cz), Vector3(0.012, 0.06, body_len - 0.12), SEA, Quaternion.IDENTITY, false)
		for pz in [back + 0.5, cz + body_len * 0.5 - 0.55]:
			p.box(Vector3(side * (face + 0.035), 1.13, pz), Vector3(0.012, 0.32, 0.035), TRUNK, Quaternion.IDENTITY, false)
			p.box(Vector3(side * (face + 0.042), 1.28, pz), Vector3(0.012, 0.06, 0.24), PALM, Quaternion.IDENTITY, false)
		# Chrome rail, upper band, diamond accents, window posts & curtains
		p.box(Vector3(x + side * 0.03, 1.43, cz), Vector3(0.08, 0.06, body_len), CHROME)
		p.box(Vector3(x, 2.2, cz), Vector3(0.08, 0.22, body_len), BODY2)
		for i in range(14):
			var dz := back + 0.25 + float(i) * (body_len - 0.5) / 13.0
			p.box(Vector3(side * (face + 0.015), 2.205, dz), Vector3(0.012, 0.1, 0.1), PINK if i % 2 == 0 else MINT, _pitch(PI * 0.25), false)
		for i in range(9):
			var pz := back + 0.15 + float(i) * (body_len - 0.3) / 8.0
			p.box(Vector3(x, 1.8, pz), Vector3(0.07, 0.62, 0.06), CHROME)
			if i < 8:
				p.box(Vector3(side * 1.0, 1.82, pz + 0.09), Vector3(0.04, 0.46, 0.1), CURTAINS[i % CURTAINS.size()], Quaternion.IDENTITY, false)
		p.cylinder(Vector3(x + side * 0.06, 2.06, cz), Vector3(0.12, body_len - 0.3, 0.12), ORANGE, _facing_z())
		p.box(Vector3(side * 0.98, 0.95, REAR_AXLE), Vector3(0.3, 0.12, 1.1), BODY3)
		p.box(Vector3(side * 0.95, 0.5, REAR_AXLE - 0.62), Vector3(0.3, 0.42, 0.03), RUBBER)
	p.box(Vector3(0, 0.78, cz), Vector3(1.98, 0.08, body_len), FLOOR, Quaternion.IDENTITY, false)

	# Roof, marker lamps, rack, loaded cargo, front signboard, whip antennas
	p.box(Vector3(0, BODY_TOP + 0.04, -0.8), Vector3(2.2, 0.1, 5.4), WHITE)
	p.box(Vector3(0, BODY_TOP + 0.11, -0.8), Vector3(2.05, 0.04, 5.2), BODY3, Quaternion.IDENTITY, false)
	p.box(Vector3(0, BODY_TOP + 0.135, -0.8), Vector3(0.5, 0.01, 5.1), BODY, Quaternion.IDENTITY, false)
	for side in [-1, 1]:
		p.box(Vector3(side * 1.0, BODY_TOP + 0.24, -0.9), Vector3(0.05, 0.05, 4.8), CHROME)
		for i in range(11):
			var mat: Color = [LAMP, AMBER, RED_LAMP, BLUE_LAMP][i % 4]
			p.box(Vector3(side * 1.12, BODY_TOP + 0.04, -3.2 + float(i) * 0.46), Vector3(0.03, 0.05, 0.08), mat, Quaternion.IDENTITY, false)
		_add_antenna(p, Vector3(side * 1.02, BODY_TOP + 0.1, 1.4), Vector3(side * 0.15, 1.5, -0.7), side + 1, 4, CHROME, RED_LAMP, RIBBONS)
		_add_antenna(p, Vector3(side * 1.02, BODY_TOP + 0.1, -3.3), Vector3(side * 0.1, 1.0, -0.6), side + 4, 3, CHROME, RED_LAMP, RIBBONS)
	for z in [-3.3, 1.45]:
		p.box(Vector3(0, BODY_TOP + 0.24, z), Vector3(2.05, 0.05, 0.05), CHROME)

	# Cargo on roof rack
	var base := BODY_TOP + 0.26
	p.cylinder(Vector3(0.42, base + 0.11, -2.92), Vector3(0.76, 0.22, 0.76), RUBBER)
	p.cylinder(Vector3(0.42, base + 0.11, -2.92), Vector3(0.44, 0.23, 0.44), CHROME, Quaternion.IDENTITY, false)
	p.box(Vector3(-0.45, base + 0.21, -2.9), Vector3(0.6, 0.42, 0.6), WOOD)
	p.box(Vector3(0.4, base + 0.18, -2.15), Vector3(0.7, 0.36, 0.6), SACK)
	p.box(Vector3(-0.38, base + 0.15, -2.25), Vector3(0.6, 0.3, 0.5), _pc(0x3b78c4, Dice.Finish.PLASTIC, 3))
	p.box(Vector3(0, base + 0.22, -1.4), Vector3(1.3, 0.44, 0.7), TARP)
	p.cylinder(Vector3(-0.1, base + 0.2, -0.85), Vector3(0.4, 1.6, 0.4), _pc(0xe8708a, Dice.Finish.CLOTH, 3), _facing_x())
	p.box(Vector3(0.5, base + 0.24, -0.1), Vector3(0.45, 0.06, 0.45), CHAIR)
	p.box(Vector3(0.5, base + 0.49, -0.3), Vector3(0.45, 0.5, 0.05), CHAIR)
	p.box(Vector3(0, base + 0.12, 0.7), Vector3(1.4, 0.24, 0.5), _pc(0x7a3fa0, Dice.Finish.CLOTH, 3))

	# Front roof signboard & roof lamps
	p.box(Vector3(0, BODY_TOP + 0.36, 1.55), Vector3(1.9, 0.42, 0.08), WHITE)
	p.box(Vector3(0, BODY_TOP + 0.36, 1.6), Vector3(1.7, 0.3, 0.02), INK_BLACK, Quaternion.IDENTITY, false)
	for side in [-1, 1]:
		_add_horse(p, Vector3(side * 0.8, BODY_TOP + 0.57, 1.55), 0.9, CHROME, false)
	for x in [-0.7, -0.35, 0.0, 0.35, 0.7]:
		p.cylinder(Vector3(x, BODY_TOP + 0.16, 1.75), Vector3(0.12, 0.08, 0.12), RED_LAMP if absf(x) > 0.5 else LAMP)

	# Rear corner panels, tail lights, grab bars, ladder, header board & open rear steps
	var rz := -3.42
	var rface := rz - 0.04
	for side in [-1, 1]:
		var cx: float = float(side) * 0.82
		p.box(Vector3(cx, 1.5, rz), Vector3(0.46, 1.9, 0.08), BODY)
		p.box(Vector3(cx, 0.8, rface - 0.01), Vector3(0.44, 0.46, 0.015), STAINLESS, Quaternion.IDENTITY, false)
		var tx: float = float(side) * 0.93
		for lamp_row in [[1.5, RED_LAMP], [1.33, AMBER], [1.16, RED_LAMP]]:
			p.cylinder(Vector3(tx, lamp_row[0], rface - 0.03), Vector3(0.13, 0.04, 0.13), lamp_row[1], _facing_z())
		p.box(Vector3(side * 0.75, 1.65, rface - 0.01), Vector3(0.24, 0.6, 0.015), BODY3, Quaternion.IDENTITY, false)
		p.box(Vector3(side * 0.75, 1.65, rface - 0.02), Vector3(0.15, 0.15, 0.015), PINK, _roll(PI * 0.25), false)
		p.rod(Vector3(side * 0.56, 0.9, rz - 0.1), Vector3(side * 0.56, 2.2, rz - 0.1), 0.05, CHROME)
		p.box(Vector3(side * 0.8, 0.6, rz - 0.1), Vector3(0.5, 0.12, 0.12), CHROME)
	for x in [-0.64, -1.0]:
		p.rod(Vector3(x, 1.6, rz - 0.12), Vector3(x, BODY_TOP + 0.3, rz - 0.12), 0.035, CHROME)
	for i in range(6):
		p.rod(Vector3(-0.64, 1.7 + float(i) * 0.19, rz - 0.12), Vector3(-1.0, 1.7 + float(i) * 0.19, rz - 0.12), 0.025, CHROME, false)
	p.box(Vector3(0, 2.3, rz), Vector3(1.2, 0.2, 0.08), BODY2)
	p.rod(Vector3(-0.5, 2.1, rz - 0.06), Vector3(0.5, 2.1, rz - 0.06), 0.035, CHROME)
	p.box(Vector3(0, 0.55, rz - 0.25), Vector3(1.1, 0.06, 0.4), CHROME)
	p.box(Vector3(0, 0.36, rz - 0.3), Vector3(0.8, 0.05, 0.24), CHROME)

	# Interior benches, ceiling grab rails, front partition & wooden fare box
	var bmid := (BENCH_FRONT + BENCH_BACK) * 0.5
	for side in [-1, 1]:
		p.box(Vector3(side * 0.545, 0.955, bmid), Vector3(0.03, 0.27, BENCH_LEN), WHITE, Quaternion.IDENTITY, false)
		p.box(Vector3(side * 0.74, 1.13, bmid), Vector3(0.39, 0.08, BENCH_LEN), VINYL)
		p.box(Vector3(side * 0.95, 1.39, bmid), Vector3(0.07, 0.36, BENCH_LEN), VINYL)
		p.rod(Vector3(side * 0.46, 2.2, BENCH_BACK - 0.02), Vector3(side * 0.46, 2.2, 0.38), 0.04, CHROME)
		for i in range(5):
			var strap: Color = RIBBONS[(i + side + 1) % RIBBONS.size()]
			p.box(Vector3(side * 0.46, 2.1, BENCH_BACK + 0.45 + float(i) * 0.75), Vector3(0.02, 0.14, 0.06), strap, Quaternion.IDENTITY, false)
	p.box(Vector3(0, 1.12, 0.97), Vector3(1.9, 0.12, 0.48), VINYL, Quaternion.IDENTITY, false)
	p.box(Vector3(0, 1.45, 0.7), Vector3(1.94, 0.52, 0.06), VINYL)
	# Wooden fare box on top of front partition
	p.box(Vector3(0.1, 1.76, 0.7), Vector3(0.44, 0.08, 0.2), WOOD)
	p.box(Vector3(0.1, 1.77, 0.595), Vector3(0.40, 0.03, 0.01), BODY, Quaternion.IDENTITY, false)

	_body_mesh = p.bake()
	return _body_mesh

static func _add_horse(p: MeshKit.Parts, base: Vector3, scale: float, mat: Color, wings: bool) -> void:
	var s := scale * 0.55
	p.box(base + Vector3(0, 0.02, 0.02) * s, Vector3(0.1, 0.04, 0.34) * s, mat, Quaternion.IDENTITY, false)
	p.box(base + Vector3(0, 0.24, 0) * s, Vector3(0.11, 0.12, 0.3) * s, mat)
	p.box(base + Vector3(0, 0.39, 0.18) * s, Vector3(0.08, 0.22, 0.09) * s, mat, _pitch(-0.6))
	p.box(base + Vector3(0, 0.48, 0.26) * s, Vector3(0.07, 0.08, 0.16) * s, mat)
	p.box(base + Vector3(0, 0.24, -0.19) * s, Vector3(0.03, 0.03, 0.18) * s, mat, _pitch(0.7), false)
	for side in [-1, 1]:
		p.box(base + Vector3(side * 0.04, 0.25, 0.22) * s, Vector3(0.03, 0.16, 0.03) * s, mat, _pitch(-1.0), false)
		p.box(base + Vector3(side * 0.04, 0.12, -0.11) * s, Vector3(0.035, 0.2, 0.035) * s, mat, _pitch(0.15), false)
	if wings:
		for side in [-1, 1]:
			p.box(base + Vector3(side * 0.12, 0.38, -0.02) * s, Vector3(0.2, 0.02, 0.14) * s, mat, _roll(side * 0.6))
			p.box(base + Vector3(side * 0.2, 0.5, -0.06) * s, Vector3(0.14, 0.02, 0.1) * s, mat, _roll(side * 0.9), false)

static func _add_antenna(p: MeshKit.Parts, base: Vector3, reach: Vector3, color_idx: int, count: int, chrome: Color, tip_c: Color, ribbons: Array) -> void:
	var tip := base + reach
	p.rod(base, tip, 0.025, chrome, false)
	p.box(tip, Vector3(0.05, 0.05, 0.05), tip_c, Quaternion.IDENTITY, false)
	for i in range(count):
		var t := 0.3 + float(i) * (0.65 / float(count))
		var at := base + reach * t
		p.box(at + Vector3(0, -0.05, -0.2), Vector3(0.015, 0.06, 0.4 - float(i) * 0.03),
			ribbons[(i + color_idx) % ribbons.size()], _pitch(0.25 + float(i) * 0.08), false)

static func build_wheel_mesh() -> ArrayMesh:
	if _wheel_mesh != null:
		return _wheel_mesh
	var p := MeshKit.Parts.new()
	var RUBBER := _pc(0x2a2626, Dice.Finish.PLASTIC, 3)
	var CHROME := _pc(0xdfe4ec, Dice.Finish.CHROME, 1)
	var BODY := _pc(0xe3262f, Dice.Finish.PAINT, 2)
	var side := _facing_x()
	p.cylinder(Vector3.ZERO, Vector3(WHEEL_R * 2.0, 0.3, WHEEL_R * 2.0), RUBBER, side)
	for i in range(10):
		var a := float(i) * TAU / 10.0
		p.box(Vector3(0, cos(a) * (WHEEL_R - 0.005), sin(a) * (WHEEL_R - 0.005)), Vector3(0.26, 0.05, 0.1), RUBBER, _pitch(a))
	p.cylinder(Vector3.ZERO, Vector3(0.56, 0.31, 0.56), CHROME, side)
	p.cylinder(Vector3.ZERO, Vector3(0.42, 0.316, 0.42), BODY, side, false)
	p.cylinder(Vector3.ZERO, Vector3(0.22, 0.37, 0.22), CHROME, side, false)
	_wheel_mesh = p.bake()
	return _wheel_mesh

static func build_coin_mesh() -> ArrayMesh:
	if _coin_mesh != null:
		return _coin_mesh
	var p := MeshKit.Parts.new()
	var BRASS := _pc(0xe2b23a, Dice.Finish.METAL, 1)
	var SILVER := _pc(0xd4d8de, Dice.Finish.METAL, 1)
	p.cylinder(Vector3.ZERO, Vector3(0.08, 0.015, 0.08), BRASS)
	p.cylinder(Vector3.ZERO, Vector3(0.048, 0.017, 0.048), SILVER, Quaternion.IDENTITY, false)
	_coin_mesh = p.bake()
	return _coin_mesh

# Builds a complete jeepney Node3D hierarchy with shell, spinning wheels, signboards, and collider.
static func spawn_jeepney(parent: Node3D, seed_val: int, with_collider: bool = true) -> Dictionary:
	var root := Node3D.new()
	root.name = "Jeepney"
	parent.add_child(root)

	var shell := Node3D.new()
	shell.name = "Shell"
	root.add_child(shell)

	var body_mi := MeshInstance3D.new()
	body_mi.mesh = build_body_mesh()
	shell.add_child(body_mi)

	# Route signboard & rear nickname via Label3D (crisp, zero extra atlas code!)
	var font: Font = load("res://assets/fonts/Anton-Regular.ttf")
	var route_lbl := Label3D.new()
	route_lbl.text = ROUTES[absi(seed_val) % ROUTES.size()]
	route_lbl.font = font
	route_lbl.font_size = 38
	route_lbl.modulate = Color(1.0, 0.95, 0.25)
	route_lbl.outline_size = 8
	route_lbl.outline_modulate = Color(0.08, 0.06, 0.1)
	route_lbl.pixel_size = 0.0042
	route_lbl.position = Vector3(0.0, BODY_TOP + 0.36, 1.62)
	shell.add_child(route_lbl)

	var nick_lbl := Label3D.new()
	nick_lbl.text = NAMES[absi(seed_val) % NAMES.size()]
	nick_lbl.font = font
	nick_lbl.font_size = 34
	nick_lbl.modulate = Color(0.1, 0.08, 0.12)
	nick_lbl.outline_size = 0
	nick_lbl.pixel_size = 0.0038
	nick_lbl.position = Vector3(0.0, 2.30, -3.48)
	nick_lbl.rotation.y = PI
	shell.add_child(nick_lbl)

	var wheels: Array[Node3D] = []
	var wm := build_wheel_mesh()
	for wp in wheel_positions():
		var w_pivot := Node3D.new()
		w_pivot.position = wp
		root.add_child(w_pivot)
		var w_mi := MeshInstance3D.new()
		w_mi.mesh = wm
		w_pivot.add_child(w_mi)
		wheels.append(w_pivot)

	var area: Area3D = null
	if with_collider:
		# Area3D for fast, reliable overlap hits with traffic/people/stalls/props
		area = Area3D.new()
		area.collision_layer = Dice.Layers.JEEPNEY
		area.collision_mask = Dice.Layers.TRAFFIC | Dice.Layers.PEOPLE | Dice.Layers.WORLD
		area.monitoring = true
		area.monitorable = true
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(2.08, 2.1, 6.9)
		cs.shape = bs
		cs.position = Vector3(0.0, 1.25, 0.0)
		area.add_child(cs)
		root.add_child(area)

		# Kinematic pusher body so flying debris bounces realistically off the jeepney
		var body := AnimatableBody3D.new()
		body.sync_to_physics = false
		body.collision_layer = Dice.Layers.JEEPNEY
		body.collision_mask = Dice.Layers.DEBRIS
		var cs2 := CollisionShape3D.new()
		cs2.shape = bs
		cs2.position = Vector3(0.0, 1.25, 0.0)
		body.add_child(cs2)
		root.add_child(body)

	# Headlight SpotLight3D + warm cabin OmniLight3D (scaled smoothly with night_glow!)
	var lights: Array[Light3D] = []
	var headlight := SpotLight3D.new()
	headlight.position = Vector3(0.0, 1.12, 3.45)
	headlight.rotation_degrees = Vector3(-8.0, 180.0, 0.0) # +Z is forward on JeepneyModel!
	headlight.light_color = Color(1.0, 0.95, 0.80)
	headlight.light_energy = 0.0
	headlight.spot_range = 42.0
	headlight.spot_angle = 36.0
	headlight.spot_attenuation = 1.2
	headlight.shadow_enabled = false
	shell.add_child(headlight)
	lights.append(headlight)

	var cabin_light := OmniLight3D.new()
	cabin_light.position = Vector3(0.0, 2.05, -0.8)
	cabin_light.light_color = Color(1.0, 0.88, 0.62)
	cabin_light.light_energy = 0.0
	cabin_light.omni_range = 5.5
	cabin_light.shadow_enabled = false
	shell.add_child(cabin_light)
	lights.append(cabin_light)

	return {"root": root, "shell": shell, "wheels": wheels, "area": area, "lights": lights}
