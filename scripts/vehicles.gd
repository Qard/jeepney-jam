class_name Vehicles
extends RefCounted

# Procedural Philippine traffic vehicles: motorbikes, tricycles (motorbike + sidecar),
# scooters, e-trikes, and pedicabs. Each is a breakable MeshKit.Blueprint with
# rider seat positions and poses, cached in a reusable library for zero runtime stutter.

class Seat:
	var pos: Vector3
	var yaw: float
	var pose: StringName

	func _init(p: Vector3, y: float = 0.0, ps: StringName = &"sit") -> void:
		pos = p; yaw = y; pose = ps


class Design:
	var kind: StringName
	var blueprint: MeshKit.Blueprint
	var seats: Array[Seat] = []
	var length: float
	var width: float
	var speed_min: float
	var speed_max: float
	var horn: StringName

	func _init(k: StringName, bp: MeshKit.Blueprint, sts: Array[Seat], l: float, w: float, s0: float, s1: float, h: StringName) -> void:
		kind = k; blueprint = bp; seats = sts; length = l; width = w; speed_min = s0; speed_max = s1; horn = h


const BODIES := [0xe3262f, 0x1f6fe0, 0xf7c31f, 0x28c48a, 0xff4fa3, 0xff7a1a, 0x7b3fe4, 0x1b1b22, 0xf4efe4, 0x18a8c8]
const ACCENTS := [0xffd60a, 0xf4efe4, 0xff2d55, 0x30d158, 0x0a84ff, 0xbf5af2, 0xff9f0a]
const VINYLS := [0x1d1a1c, 0x8a1c2b, 0x2b3f8a, 0x5a3a22]
const CARGO := [0xd9b36c, 0x3b78c4, 0xe8708a, 0x2fb34a, 0xe3262f, 0xf7c31f, 0xb48cde]

static var _library: Array[Design] = []

static func clear_caches() -> void:
	_library.clear()

static func random_from_library(dice: Dice) -> Design:
	if _library.is_empty():
		for i in range(24):
			_library.append(build_random(Dice.new(1000 + i)))
	return dice.pick(_library)

static func build_random(dice: Dice) -> Design:
	var kind := dice.weighted([[&"motorbike", 34], [&"tricycle", 30], [&"scooter", 16], [&"etrike", 10], [&"pedicab", 10]])
	match kind:
		&"motorbike": return build_motorbike(dice)
		&"tricycle": return build_tricycle(dice)
		&"scooter": return build_scooter(dice)
		&"etrike": return build_etrike(dice)
		_: return build_pedicab(dice)

static func _pc(hex: int, fin: int = Dice.Finish.PAINT, wear: int = 2) -> Color:
	return Dice.paint_code(hex, fin, wear)

static func _across() -> Quaternion:
	return Quaternion(Vector3.BACK, PI * 0.5)

static func _along() -> Quaternion:
	return Quaternion(Vector3.RIGHT, PI * 0.5)

static func _add_wheel(p: MeshKit.Parts, c: Vector3, r: float, w: float, rim: Color) -> void:
	var rubber := _pc(0x2a2626, Dice.Finish.PLASTIC, 3)
	var steel := _pc(0x3b3a40, Dice.Finish.METAL, 3)
	p.cylinder(c, Vector3(r * 2.0, w, r * 2.0), rubber, _across())
	p.cylinder(c, Vector3(r * 1.3, w + 0.02, r * 1.3), rim, _across())
	p.cylinder(c, Vector3(r * 0.45, w + 0.05, r * 0.45), steel, _across(), false)

static func build_motorbike(dice: Dice) -> Design:
	var bp := MeshKit.Blueprint.new()
	var body_c := _pc(dice.pick(BODIES), Dice.Finish.PAINT, 2 + dice.geti(3))
	var alt_c := _pc(dice.pick(BODIES), Dice.Finish.PAINT, 3)
	var acc_c := _pc(dice.pick(ACCENTS), Dice.Finish.PAINT, 2)
	var vinyl := _pc(dice.pick(VINYLS), Dice.Finish.PLASTIC, 3)
	var steel := _pc(0x3b3a40, Dice.Finish.METAL, 3)
	var chrome := _pc(0xdfe4ec, Dice.Finish.CHROME, 1)
	var lamp := _pc(0xfff6c8, Dice.Finish.GLASS, 0)
	var red := _pc(0xff2a2a, Dice.Finish.GLASS, 0)
	var variant: StringName = dice.pick([&"plain", &"chickens", &"family", &"delivery", &"habal"])

	# Frame piece
	var f := MeshKit.Parts.new()
	f.rod(Vector3(0, 0.98, 0.42), Vector3(0, 0.5, 0.02), 0.1, steel)
	f.box(Vector3(0, 0.72, 0.33), Vector3(0.46, 0.62, 0.1), body_c, Quaternion(Vector3.RIGHT, 0.38))
	f.box(Vector3(0, 0.32, -0.04), Vector3(0.28, 0.26, 0.38), steel)
	f.box(Vector3(0, 0.64, -0.32), Vector3(0.32, 0.26, 0.62), body_c)
	f.box(Vector3(0, 0.75, -0.85), Vector3(0.2, 0.09, 0.04), red)
	f.cylinder(Vector3(-0.17, 0.32, -0.55), Vector3(0.12, 0.62, 0.12), chrome, _along())
	f.box(Vector3(0, 0.82, -0.25), Vector3(0.3, 0.12, 0.85), vinyl)
	bp.add(&"frame", f, Vector3.ZERO, Quaternion.IDENTITY, 2.0)

	# Fork & bars piece
	var fk := MeshKit.Parts.new()
	for s in [-1, 1]:
		fk.rod(Vector3(s * 0.075, 0.3, 0.64), Vector3(s * 0.075, 0.98, 0.44), 0.055, chrome)
	fk.box(Vector3(0, 1.02, 0.5), Vector3(0.32, 0.22, 0.24), body_c)
	fk.cylinder(Vector3(0, 1.01, 0.63), Vector3(0.18, 0.04, 0.18), lamp, _along())
	fk.rod(Vector3(0.4, 1.1, 0.38), Vector3(-0.4, 1.1, 0.38), 0.035, chrome)
	bp.add(&"fork", fk, Vector3.ZERO, Quaternion.IDENTITY, 1.0)

	# Wheels as separate breakable pieces
	var wf := MeshKit.Parts.new()
	_add_wheel(wf, Vector3.ZERO, 0.3, 0.11, chrome)
	bp.add(&"wheel_f", wf, Vector3(0, 0.3, 0.64), Quaternion.IDENTITY, 1.0)
	var wr := MeshKit.Parts.new()
	_add_wheel(wr, Vector3.ZERO, 0.3, 0.12, chrome)
	bp.add(&"wheel_r", wr, Vector3(0, 0.3, -0.62), Quaternion.IDENTITY, 1.0)

	var seats: Array[Seat] = [Seat.new(Vector3(0, 0.86, -0.08), 0.0, &"straddle")]
	if variant == &"family":
		seats.append(Seat.new(Vector3(0, 0.88, -0.48), 0.0, &"straddle"))
		seats.append(Seat.new(Vector3(0, 0.88, 0.2), 0.0, &"straddle"))
	elif variant == &"delivery":
		var box := MeshKit.Parts.new()
		box.box(Vector3(0, 0.28, 0), Vector3(0.56, 0.56, 0.56), acc_c)
		box.box(Vector3(0, 0.57, 0), Vector3(0.58, 0.04, 0.58), alt_c)
		bp.add(&"cargo", box, Vector3(0, 0.88, -0.68), Quaternion.IDENTITY, 0.6)
	elif variant == &"chickens":
		var crate := MeshKit.Parts.new()
		crate.box(Vector3(0, 0.2, 0), Vector3(0.65, 0.4, 0.5), _pc(0xc08a50, Dice.Finish.WOOD, 3))
		for i in range(3):
			crate.sphere(Vector3(-0.18 + float(i) * 0.18, 0.44, 0.05), Vector3(0.16, 0.14, 0.18), _pc(0xf4efe4, Dice.Finish.CLOTH, 2))
		bp.add(&"cargo", crate, Vector3(0, 0.88, -0.68), Quaternion.IDENTITY, 0.5)
	elif variant == &"habal":
		var plank := MeshKit.Parts.new()
		plank.box(Vector3(0, 0, 0), Vector3(1.5, 0.07, 0.3), _pc(0xc08a50, Dice.Finish.WOOD, 3))
		bp.add(&"plank", plank, Vector3(0, 0.86, -0.5), Quaternion.IDENTITY, 0.5)
		seats.append(Seat.new(Vector3(-0.55, 0.9, -0.5), 0.0, &"sit"))
		seats.append(Seat.new(Vector3(0.55, 0.9, -0.5), 0.0, &"sit"))
	else:
		seats.append(Seat.new(Vector3(0, 0.88, -0.45), 0.0, &"straddle"))

	return Design.new(&"motorbike", bp, seats, 2.0, 0.9 if variant != &"habal" else 1.5, 9.0, 14.0, &"horn_beep")

static func build_tricycle(dice: Dice) -> Design:
	var bp := MeshKit.Blueprint.new()
	var body_c := _pc(dice.pick(BODIES), Dice.Finish.PAINT, 2 + dice.geti(3))
	var alt_c := _pc(dice.pick(BODIES), Dice.Finish.PAINT, 3)
	var acc_c := _pc(dice.pick(ACCENTS), Dice.Finish.PAINT, 2)
	var vinyl := _pc(dice.pick(VINYLS), Dice.Finish.PLASTIC, 3)
	var steel := _pc(0x3b3a40, Dice.Finish.METAL, 3)
	var chrome := _pc(0xdfe4ec, Dice.Finish.CHROME, 1)
	var glass := _pc(0x9ad4e8, Dice.Finish.GLASS, 1)
	var lamp := _pc(0xfff6c8, Dice.Finish.GLASS, 0)
	var variant: StringName = dice.pick([&"plain", &"cargo", &"roof_riders", &"school_run"])

	# Left half: motorbike at x = +0.42
	var bx := 0.42
	var bike := MeshKit.Parts.new()
	bike.box(Vector3(bx, 0.65, 0.0), Vector3(0.36, 0.52, 1.35), body_c)
	bike.box(Vector3(bx, 0.95, 0.45), Vector3(0.3, 0.22, 0.25), body_c)
	bike.cylinder(Vector3(bx, 0.95, 0.59), Vector3(0.18, 0.04, 0.18), lamp, _along())
	bike.rod(Vector3(bx + 0.35, 1.08, 0.35), Vector3(bx - 0.35, 1.08, 0.35), 0.035, chrome)
	bike.box(Vector3(bx, 0.85, -0.2), Vector3(0.3, 0.12, 0.8), vinyl)
	_add_wheel(bike, Vector3(bx, 0.3, 0.64), 0.3, 0.11, chrome)
	_add_wheel(bike, Vector3(bx, 0.3, -0.62), 0.3, 0.12, chrome)
	bp.add(&"bike", bike, Vector3.ZERO, Quaternion.IDENTITY, 2.2)

	# Right half: sidecar cab at x = -0.42
	var sx := -0.42
	var cab := MeshKit.Parts.new()
	cab.box(Vector3(sx, 0.55, -0.05), Vector3(0.95, 0.52, 1.5), body_c)
	cab.box(Vector3(sx, 0.85, 0.62), Vector3(0.92, 0.32, 0.28), alt_c)
	cab.box(Vector3(sx, 1.18, 0.58), Vector3(0.88, 0.42, 0.05), glass, Quaternion(Vector3.RIGHT, -0.2), false)
	cab.box(Vector3(sx, 0.62, -0.35), Vector3(0.84, 0.14, 0.52), vinyl)
	cab.box(Vector3(sx, 0.95, -0.68), Vector3(0.84, 0.55, 0.1), vinyl)
	# Frame bars connecting bike & sidecar
	cab.rod(Vector3(bx, 0.35, 0.3), Vector3(sx - 0.4, 0.35, 0.3), 0.06, steel)
	cab.rod(Vector3(bx, 0.35, -0.5), Vector3(sx - 0.4, 0.35, -0.5), 0.06, steel)
	_add_wheel(cab, Vector3(sx - 0.55, 0.28, -0.25), 0.28, 0.11, chrome)
	bp.add(&"sidecar", cab, Vector3.ZERO, Quaternion.IDENTITY, 2.0)

	# Roof canopy over both bike & sidecar
	var roof := MeshKit.Parts.new()
	roof.box(Vector3(0.0, 1.65, -0.05), Vector3(1.75, 0.08, 1.65), alt_c)
	roof.box(Vector3(0.0, 1.71, -0.05), Vector3(1.65, 0.04, 1.55), acc_c, Quaternion.IDENTITY, false)
	for px in [-0.82, 0.05, 0.72]:
		for pz in [-0.72, 0.55]:
			roof.rod(Vector3(px, 0.85, pz), Vector3(px, 1.65, pz), 0.035, chrome)
	bp.add(&"roof", roof, Vector3.ZERO, Quaternion.IDENTITY, 0.9)

	var seats: Array[Seat] = [
		Seat.new(Vector3(bx, 0.86, -0.1), 0.0, &"straddle"),
		Seat.new(Vector3(sx, 0.72, -0.28), 0.0, &"sit"),
	]
	if variant == &"roof_riders":
		seats.append(Seat.new(Vector3(-0.2, 1.72, -0.1), 0.0, &"perch"))
	elif variant == &"cargo":
		var cargo := MeshKit.Parts.new()
		cargo.box(Vector3(0, 0.22, 0), Vector3(0.9, 0.44, 0.7), _pc(dice.pick(CARGO), Dice.Finish.CLOTH, 3))
		bp.add(&"cargo", cargo, Vector3(-0.2, 1.72, -0.1), Quaternion.IDENTITY, 0.5)
	elif variant == &"school_run":
		seats.append(Seat.new(Vector3(bx, 0.88, -0.45), 0.0, &"straddle"))
		seats.append(Seat.new(Vector3(sx, 0.72, 0.18), PI, &"sit"))

	return Design.new(&"tricycle", bp, seats, 2.2, 1.85, 6.0, 10.0, &"horn_trike")

static func build_scooter(dice: Dice) -> Design:
	var bp := MeshKit.Blueprint.new()
	var body_c := _pc(dice.pick(BODIES), Dice.Finish.PAINT, 2)
	var acc_c := _pc(dice.pick(ACCENTS), Dice.Finish.PAINT, 1)
	var vinyl := _pc(dice.pick(VINYLS), Dice.Finish.PLASTIC, 2)
	var chrome := _pc(0xdfe4ec, Dice.Finish.CHROME, 1)
	var lamp := _pc(0xfff6c8, Dice.Finish.GLASS, 0)

	var sc := MeshKit.Parts.new()
	sc.box(Vector3(0, 0.42, 0.05), Vector3(0.46, 0.12, 0.85), body_c)
	sc.box(Vector3(0, 0.78, 0.45), Vector3(0.48, 0.65, 0.22), body_c)
	sc.box(Vector3(0, 0.65, -0.35), Vector3(0.46, 0.36, 0.75), body_c)
	sc.box(Vector3(0, 0.85, -0.25), Vector3(0.36, 0.12, 0.72), vinyl)
	sc.cylinder(Vector3(0, 1.0, 0.58), Vector3(0.16, 0.04, 0.16), lamp, _along())
	sc.rod(Vector3(0.36, 1.08, 0.38), Vector3(-0.36, 1.08, 0.38), 0.035, chrome)
	bp.add(&"scooter", sc, Vector3.ZERO, Quaternion.IDENTITY, 1.5)

	var wf := MeshKit.Parts.new()
	_add_wheel(wf, Vector3.ZERO, 0.22, 0.11, acc_c)
	bp.add(&"wheel_f", wf, Vector3(0, 0.22, 0.56), Quaternion.IDENTITY, 0.8)
	var wr := MeshKit.Parts.new()
	_add_wheel(wr, Vector3.ZERO, 0.22, 0.12, acc_c)
	bp.add(&"wheel_r", wr, Vector3(0, 0.22, -0.54), Quaternion.IDENTITY, 0.8)

	var seats: Array[Seat] = [Seat.new(Vector3(0, 0.86, -0.15), 0.0, &"sit")]
	return Design.new(&"scooter", bp, seats, 1.7, 0.85, 10.0, 15.0, &"horn_tiny")

static func build_etrike(dice: Dice) -> Design:
	var bp := MeshKit.Blueprint.new()
	var body_c := _pc(dice.pick(BODIES), Dice.Finish.PAINT, 2)
	var alt_c := _pc(dice.pick(BODIES), Dice.Finish.PAINT, 2)
	var vinyl := _pc(dice.pick(VINYLS), Dice.Finish.PLASTIC, 2)
	var chrome := _pc(0xdfe4ec, Dice.Finish.CHROME, 1)
	var glass := _pc(0x9ad4e8, Dice.Finish.GLASS, 1)
	var variant: StringName = dice.pick([&"passengers", &"jugs"])

	var base := MeshKit.Parts.new()
	base.box(Vector3(0, 0.42, 0), Vector3(1.28, 0.22, 2.2), body_c)
	base.box(Vector3(0, 0.85, 0.92), Vector3(1.22, 0.65, 0.35), body_c)
	base.box(Vector3(0, 1.32, 0.88), Vector3(1.16, 0.48, 0.06), glass, Quaternion(Vector3.RIGHT, -0.15), false)
	base.box(Vector3(0, 0.72, 0.35), Vector3(1.1, 0.12, 0.42), vinyl)
	base.box(Vector3(0, 0.72, -0.55), Vector3(1.1, 0.12, 0.6), vinyl)
	_add_wheel(base, Vector3(0, 0.25, 0.95), 0.25, 0.13, chrome)
	_add_wheel(base, Vector3(0.64, 0.25, -0.75), 0.25, 0.13, chrome)
	_add_wheel(base, Vector3(-0.64, 0.25, -0.75), 0.25, 0.13, chrome)
	bp.add(&"chassis", base, Vector3.ZERO, Quaternion.IDENTITY, 2.5)

	var canopy := MeshKit.Parts.new()
	canopy.box(Vector3(0, 1.72, -0.1), Vector3(1.32, 0.08, 2.15), alt_c)
	for sx in [-0.6, 0.6]:
		for sz in [-0.95, 0.75]:
			canopy.rod(Vector3(sx, 0.55, sz), Vector3(sx, 1.72, sz), 0.04, chrome)
	bp.add(&"canopy", canopy, Vector3.ZERO, Quaternion.IDENTITY, 0.9)

	var seats: Array[Seat] = [Seat.new(Vector3(0, 0.78, 0.35), 0.0, &"sit")]
	if variant == &"jugs":
		var jug_c := _pc(0x2f8fe8, Dice.Finish.GLASS, 1)
		for i in range(4):
			var j := MeshKit.Parts.new()
			j.cylinder(Vector3(0, 0.24, 0), Vector3(0.28, 0.48, 0.28), jug_c)
			bp.add(&"jug", j, Vector3(-0.32 + float(i % 2) * 0.64, 0.78, -0.35 - float(i / 2) * 0.4), Quaternion.IDENTITY, 0.4)
	else:
		seats.append(Seat.new(Vector3(-0.28, 0.78, -0.55), 0.0, &"sit"))
		seats.append(Seat.new(Vector3(0.28, 0.78, -0.55), 0.0, &"sit"))

	return Design.new(&"etrike", bp, seats, 2.4, 1.45, 5.5, 9.0, &"horn_tiny")

static func build_pedicab(dice: Dice) -> Design:
	var bp := MeshKit.Blueprint.new()
	var body_c := _pc(dice.pick(BODIES), Dice.Finish.PAINT, 3)
	var acc_c := _pc(dice.pick(ACCENTS), Dice.Finish.PAINT, 2)
	var vinyl := _pc(dice.pick(VINYLS), Dice.Finish.PLASTIC, 3)
	var chrome := _pc(0xdfe4ec, Dice.Finish.CHROME, 2)
	var steel := _pc(0x3b3a40, Dice.Finish.METAL, 3)

	var bike := MeshKit.Parts.new()
	var bx := 0.45
	bike.rod(Vector3(bx, 0.4, -0.55), Vector3(bx, 0.85, 0.0), 0.04, steel)
	bike.rod(Vector3(bx, 0.85, 0.0), Vector3(bx, 0.95, 0.52), 0.04, steel)
	bike.rod(Vector3(bx + 0.32, 1.05, 0.48), Vector3(bx - 0.32, 1.05, 0.48), 0.03, chrome)
	bike.box(Vector3(bx, 0.9, -0.1), Vector3(0.18, 0.08, 0.28), vinyl)
	_add_wheel(bike, Vector3(bx, 0.34, 0.6), 0.34, 0.06, chrome)
	_add_wheel(bike, Vector3(bx, 0.34, -0.58), 0.34, 0.06, chrome)
	bp.add(&"bicycle", bike, Vector3.ZERO, Quaternion.IDENTITY, 1.0)

	var cab := MeshKit.Parts.new()
	var sx := -0.38
	cab.box(Vector3(sx, 0.55, -0.05), Vector3(0.86, 0.46, 1.25), body_c)
	cab.box(Vector3(sx, 0.62, -0.25), Vector3(0.78, 0.12, 0.48), vinyl)
	cab.box(Vector3(sx, 1.56, -0.08), Vector3(1.05, 0.06, 1.3), acc_c)
	for px in [sx - 0.42, sx + 0.42]:
		for pz in [-0.62, 0.45]:
			cab.rod(Vector3(px, 0.78, pz), Vector3(px, 1.56, pz), 0.03, chrome)
	_add_wheel(cab, Vector3(sx - 0.5, 0.32, -0.18), 0.32, 0.06, chrome)
	bp.add(&"sidecar", cab, Vector3.ZERO, Quaternion.IDENTITY, 1.2)

	var seats: Array[Seat] = [
		Seat.new(Vector3(bx, 0.92, -0.1), 0.0, &"pedal"),
		Seat.new(Vector3(sx, 0.68, -0.22), 0.0, &"sit"),
	]
	return Design.new(&"pedicab", bp, seats, 2.0, 1.7, 3.5, 6.0, &"bell")
