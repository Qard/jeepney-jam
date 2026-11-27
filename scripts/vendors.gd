class_name Vendors
extends RefCounted

# Procedural breakable street vendor stalls (Fishball, Taho, Isaw, Sorbetes,
# Fruit, Halo-halo, Balut), street props, and animals (chickens & street dogs).

class StallDesign:
	var kind: StringName
	var blueprint: MeshKit.Blueprint
	var vendor: Vehicles.Seat
	var crowd: Array[Vehicles.Seat] = []
	var footprint: Vector3
	var call_sfx: StringName

	func _init(k: StringName, bp: MeshKit.Blueprint, v: Vehicles.Seat, c: Array[Vehicles.Seat], fp: Vector3, call: StringName) -> void:
		kind = k; blueprint = bp; vendor = v; crowd = c; footprint = fp; call_sfx = call


class PropDesign:
	var kind: StringName
	var blueprint: MeshKit.Blueprint

	func _init(k: StringName, bp: MeshKit.Blueprint) -> void:
		kind = k; blueprint = bp


const GAUDY := [0xff2d55, 0xffd60a, 0x30d158, 0x0a84ff, 0xbf5af2, 0xff9f0a, 0x00c7be, 0xff4fa3, 0xe3262f, 0x1f6fe0]
const STALL_KINDS := [&"fishball", &"taho", &"isaw", &"sorbetes", &"fruit", &"halo_halo", &"balut"]
const PROP_KINDS := [&"chairs", &"jugs", &"crates", &"cone", &"sari_sari", &"bicycle"]

static var _stalls_lib: Array[StallDesign] = []
static var _props_lib: Array[PropDesign] = []
static var _critters_lib: Array[PropDesign] = []

static func clear_caches() -> void:
	_stalls_lib.clear()
	_props_lib.clear()
	_critters_lib.clear()

static func random_stall(dice: Dice) -> StallDesign:
	if _stalls_lib.is_empty():
		for i in range(14):
			_stalls_lib.append(build_stall(STALL_KINDS[i % STALL_KINDS.size()], Dice.new(2000 + i)))
	return dice.pick(_stalls_lib)

static func random_prop(dice: Dice) -> PropDesign:
	if _props_lib.is_empty():
		for i in range(18):
			_props_lib.append(build_prop(PROP_KINDS[i % PROP_KINDS.size()], Dice.new(3000 + i)))
	return dice.pick(_props_lib)

static func random_critter(dice: Dice) -> PropDesign:
	if _critters_lib.is_empty():
		for i in range(4):
			_critters_lib.append(build_chicken(Dice.new(4000 + i)))
		for i in range(3):
			_critters_lib.append(build_dog(Dice.new(4100 + i)))
	return dice.pick(_critters_lib)

static func _pc(hex: int, fin: int = Dice.Finish.PAINT, wear: int = 3) -> Color:
	return Dice.paint_code(hex, fin, wear)

static func _crowd(dice: Dice, target: Vector3, near: float, hw: float, min_n: int = 2, max_n: int = 5) -> Array[Vehicles.Seat]:
	var n := min_n + dice.geti(max_n - min_n + 1)
	var out: Array[Vehicles.Seat] = []
	for i in range(n):
		var t := 0.5 if n == 1 else float(i) / float(n - 1)
		var x := (t - 0.5) * 2.0 * (hw + 0.35) + dice.rangef(-0.1, 0.1)
		var z := near + 0.25 * (1.0 - clampf(x / (hw + 0.4), -1.0, 1.0) ** 2) + dice.rangef(-0.1, 0.1)
		var yaw := atan2(target.x - x, target.z - z)
		out.append(Vehicles.Seat.new(Vector3(x, 0, z), yaw, &"stand"))
	return out

static func _add_umbrella(bp: MeshKit.Blueprint, dice: Dice, offset: Vector3, h: float, r: float) -> void:
	var a := _pc(dice.pick(GAUDY), Dice.Finish.CLOTH, 3)
	var b := _pc(dice.pick(GAUDY), Dice.Finish.CLOTH, 3)
	var steel := _pc(0xb9c2ca, Dice.Finish.METAL, 3)
	var u := MeshKit.Parts.new()
	u.rod(Vector3.ZERO, Vector3(0, h + 0.12, 0), 0.045, steel)
	var chord := 2.0 * r * sin(PI / 8.0) * 1.05
	for i in range(8):
		var ang := float(i) * PI * 0.25
		u.wedge(Vector3(cos(ang) * r * 0.5, h + 0.17, sin(ang) * r * 0.5), Vector3(chord, 0.34, r),
			a if i % 2 == 0 else b, Dice.yaw_quat(PI * 0.5 - ang))
	bp.add(&"umbrella", u, offset, Quaternion.IDENTITY, 0.5)

static func build_stall(kind: StringName, dice: Dice) -> StallDesign:
	var bp := MeshKit.Blueprint.new()
	var body := _pc(dice.pick(GAUDY), Dice.Finish.PAINT, 3)
	var trim := _pc(dice.pick(GAUDY), Dice.Finish.PAINT, 2)
	var steel := _pc(0xb9c2ca, Dice.Finish.METAL, 3)
	var dark := _pc(0x3b3a40, Dice.Finish.METAL, 3)
	var wood := _pc(0xa8743f, Dice.Finish.WOOD, 3)
	var cream := _pc(0xf4efe4, Dice.Finish.PAINT, 3)
	var rubber := _pc(0x2a2626, Dice.Finish.PLASTIC, 3)
	var call_sfx := &"none"

	match kind:
		&"fishball":
			var cart := MeshKit.Parts.new()
			cart.box(Vector3(0, 0.62, 0), Vector3(1.3, 0.5, 0.74), body)
			cart.box(Vector3(0, 0.885, 0), Vector3(1.42, 0.05, 0.84), steel)
			cart.box(Vector3(0, 0.64, 0.385), Vector3(1.06, 0.28, 0.04), cream)
			for s in [-1, 1]:
				cart.cylinder(Vector3(s * 0.72, 0.3, -0.05), Vector3(0.6, 0.08, 0.6), rubber, Quaternion(Vector3.BACK, PI * 0.5))
			bp.add(&"cart", cart, Vector3.ZERO, Quaternion.IDENTITY, 1.5)
			var wok := MeshKit.Parts.new()
			wok.sphere(Vector3(0, 0.08, 0), Vector3(0.56, 0.18, 0.56), dark)
			wok.cylinder(Vector3(0, 0.14, 0), Vector3(0.52, 0.03, 0.52), _pc(0xe0a020, Dice.Finish.GLASS, 1), Quaternion.IDENTITY, false)
			bp.add(&"wok", wok, Vector3(0.24, 0.94, 0.02), Quaternion.IDENTITY, 0.8)
			for i in range(3):
				var jar := MeshKit.Parts.new()
				jar.cylinder(Vector3(0, 0.12, 0), Vector3(0.14, 0.24, 0.14), _pc([0x7a3a1a, 0xd83a22, 0xf2e4c0][i], Dice.Finish.GLASS, 1))
				bp.add(&"jar", jar, Vector3(-0.35 + float(i) * 0.18, 0.91, 0.18), Quaternion.IDENTITY, 0.3)
			_add_umbrella(bp, dice, Vector3(-0.45, 0.88, -0.25), 1.55, 1.15)
		&"taho":
			call_sfx = &"tahoo"
			var pole := MeshKit.Parts.new()
			pole.rod(Vector3(-0.7, 0.85, 0), Vector3(0.7, 0.85, 0), 0.05, _pc(0xd9b56a, Dice.Finish.WOOD, 3))
			bp.add(&"pole", pole, Vector3.ZERO, Quaternion.IDENTITY, 0.6)
			for s in [-1, 1]:
				var bkt := MeshKit.Parts.new()
				bkt.cylinder(Vector3(0, 0.28, 0), Vector3(0.42, 0.56, 0.42), _pc(0xd8dee4, Dice.Finish.METAL, 2))
				bkt.cylinder(Vector3(0, 0.57, 0), Vector3(0.45, 0.04, 0.45), trim)
				bp.add(&"bucket", bkt, Vector3(s * 0.58, 0.02, 0), Quaternion.IDENTITY, 1.0)
		&"isaw":
			var grill := MeshKit.Parts.new()
			grill.box(Vector3(0, 0.78, 0), Vector3(1.3, 0.22, 0.55), dark)
			grill.box(Vector3(0, 0.90, 0), Vector3(1.2, 0.04, 0.48), _pc(0xff6a1a, Dice.Finish.GLASS, 0), Quaternion.IDENTITY, false)
			for sx in [-0.55, 0.55]:
				for sz in [-0.22, 0.22]:
					grill.rod(Vector3(sx, 0, sz), Vector3(sx, 0.72, sz), 0.04, steel)
			bp.add(&"grill", grill, Vector3.ZERO, Quaternion.IDENTITY, 1.4)
			for i in range(4):
				var sk := MeshKit.Parts.new()
				sk.box(Vector3(0, 0.04, 0), Vector3(0.08, 0.04, 0.34), _pc(0xb84a22, Dice.Finish.PLASTIC, 2))
				bp.add(&"skewer", sk, Vector3(-0.42 + float(i) * 0.28, 0.94, 0.0), Quaternion.IDENTITY, 0.2)
			_add_umbrella(bp, dice, Vector3(0.55, 0.75, -0.25), 1.6, 1.1)
		&"sorbetes":
			call_sfx = &"bell"
			var cart := MeshKit.Parts.new()
			cart.box(Vector3(0, 0.65, 0), Vector3(1.15, 0.65, 0.7), body)
			cart.box(Vector3(0, 0.98, 0), Vector3(1.22, 0.08, 0.76), trim)
			cart.box(Vector3(0, 0.66, 0.365), Vector3(0.95, 0.32, 0.03), cream)
			for s in [-1, 1]:
				cart.cylinder(Vector3(s * 0.65, 0.35, 0), Vector3(0.7, 0.06, 0.7), rubber, Quaternion(Vector3.BACK, PI * 0.5))
			bp.add(&"cart", cart, Vector3.ZERO, Quaternion.IDENTITY, 1.6)
			for i in range(3):
				var tub := MeshKit.Parts.new()
				tub.cylinder(Vector3(0, 0.05, 0), Vector3(0.24, 0.08, 0.24), _pc([0xffe066, 0xff80b5, 0x9b59b6][i], Dice.Finish.PLASTIC, 1))
				bp.add(&"tub", tub, Vector3(-0.32 + float(i) * 0.32, 1.02, 0), Quaternion.IDENTITY, 0.3)
			_add_umbrella(bp, dice, Vector3(0, 1.0, -0.28), 1.45, 1.1)
		&"fruit":
			var table := MeshKit.Parts.new()
			table.box(Vector3(0, 0.75, 0), Vector3(1.5, 0.08, 0.85), wood)
			for sx in [-0.65, 0.65]:
				for sz in [-0.35, 0.35]:
					table.rod(Vector3(sx, 0, sz), Vector3(sx, 0.75, sz), 0.05, wood)
			bp.add(&"table", table, Vector3.ZERO, Quaternion.IDENTITY, 1.3)
			var fruits := [0xffcc00, 0xff7a1a, 0x34c759, 0xe3262f]
			for i in range(6):
				var fr := MeshKit.Parts.new()
				var col := _pc(fruits[i % fruits.size()], Dice.Finish.PLASTIC, 1)
				fr.sphere(Vector3(0, 0.1, 0), Vector3(0.2, 0.18, 0.2), col)
				bp.add(&"fruit", fr, Vector3(-0.5 + float(i % 3) * 0.5, 0.82 + float(i / 3) * 0.14, -0.15 + float(i / 3) * 0.3), Quaternion.IDENTITY, 0.25)
			_add_umbrella(bp, dice, Vector3(0.55, 0.75, -0.35), 1.65, 1.2)
		&"halo_halo":
			var stand := MeshKit.Parts.new()
			stand.box(Vector3(0, 0.52, 0), Vector3(1.35, 0.9, 0.72), body)
			stand.box(Vector3(0, 1.0, 0), Vector3(1.42, 0.06, 0.78), cream)
			bp.add(&"stand", stand, Vector3.ZERO, Quaternion.IDENTITY, 1.5)
			for i in range(3):
				var cup := MeshKit.Parts.new()
				cup.cylinder(Vector3(0, 0.12, 0), Vector3(0.14, 0.24, 0.14), _pc([0xa55eea, 0xffd23f, 0xff5e7e][i], Dice.Finish.GLASS, 1))
				bp.add(&"cup", cup, Vector3(-0.35 + float(i) * 0.35, 1.04, 0.12), Quaternion.IDENTITY, 0.25)
			_add_umbrella(bp, dice, Vector3(-0.4, 1.0, -0.25), 1.5, 1.15)
		_: # balut
			call_sfx = &"balut"
			var basket := MeshKit.Parts.new()
			basket.cylinder(Vector3(0, 0.34, 0), Vector3(0.65, 0.68, 0.65), _pc(0xd9b56a, Dice.Finish.WOOD, 3))
			basket.cylinder(Vector3(0, 0.7, 0), Vector3(0.68, 0.08, 0.68), trim)
			bp.add(&"basket", basket, Vector3.ZERO, Quaternion.IDENTITY, 1.0)
			for i in range(4):
				var egg := MeshKit.Parts.new()
				egg.sphere(Vector3(0, 0.06, 0), Vector3(0.11, 0.14, 0.11), cream)
				bp.add(&"egg", egg, Vector3(-0.15 + float(i % 2) * 0.3, 0.74, -0.15 + float(i / 2) * 0.3), Quaternion.IDENTITY, 0.15)

	var vendor_seat := Vehicles.Seat.new(Vector3(0.0, 0.0, -0.82), 0.0, &"vend")
	var crowd_seats := _crowd(dice, Vector3(0, 0, 0.2), 0.85, 0.75, 2, 4)
	return StallDesign.new(kind, bp, vendor_seat, crowd_seats, Vector3(0.75, 0.5, 0.5), call_sfx)

static func build_prop(kind: StringName, dice: Dice) -> PropDesign:
	var bp := MeshKit.Blueprint.new()
	var col := _pc(dice.pick(GAUDY), Dice.Finish.PLASTIC, 2)
	match kind:
		&"chairs":
			for i in range(2):
				var ch := MeshKit.Parts.new()
				ch.box(Vector3(0, 0.44, 0), Vector3(0.46, 0.05, 0.44), col)
				ch.box(Vector3(0, 0.7, -0.21), Vector3(0.44, 0.42, 0.04), col)
				for sx in [-0.2, 0.2]:
					for sz in [-0.18, 0.18]:
						ch.rod(Vector3(sx, 0, sz), Vector3(sx, 0.44, sz), 0.045, col)
				bp.add(&"chair", ch, Vector3(float(i) * 0.65 - 0.3, 0, 0), Dice.yaw_quat(dice.rangef(-0.4, 0.4)), 0.4)
		&"jugs":
			var jc := _pc(0x2f8fe8, Dice.Finish.GLASS, 1)
			for i in range(3):
				var j := MeshKit.Parts.new()
				j.cylinder(Vector3(0, 0.25, 0), Vector3(0.3, 0.5, 0.3), jc)
				j.cylinder(Vector3(0, 0.52, 0), Vector3(0.12, 0.08, 0.12), _pc(0xffffff, Dice.Finish.PLASTIC, 1))
				bp.add(&"jug", j, Vector3(float(i - 1) * 0.36, 0, dice.rangef(-0.1, 0.1)), Quaternion.IDENTITY, 0.6)
		&"crates":
			for i in range(3):
				var cr := MeshKit.Parts.new()
				cr.box(Vector3(0, 0.18, 0), Vector3(0.48, 0.36, 0.36), _pc(dice.pick(GAUDY), Dice.Finish.PLASTIC, 3))
				bp.add(&"crate", cr, Vector3(0, float(i) * 0.36, 0), Dice.yaw_quat(float(i) * 0.12), 0.5)
		&"cone":
			var cn := MeshKit.Parts.new()
			cn.box(Vector3(0, 0.03, 0), Vector3(0.4, 0.06, 0.4), _pc(0xff6a1a, Dice.Finish.PLASTIC, 2))
			cn.cylinder(Vector3(0, 0.32, 0), Vector3(0.24, 0.56, 0.24), _pc(0xff6a1a, Dice.Finish.PLASTIC, 2))
			cn.cylinder(Vector3(0, 0.38, 0), Vector3(0.25, 0.1, 0.25), _pc(0xffffff, Dice.Finish.PLASTIC, 1), Quaternion.IDENTITY, false)
			bp.add(&"cone", cn, Vector3.ZERO, Quaternion.IDENTITY, 0.3)
		&"bicycle":
			var b := MeshKit.Parts.new()
			var steel := _pc(0x3b3a40, Dice.Finish.METAL, 3)
			b.rod(Vector3(0, 0.34, -0.5), Vector3(0, 0.78, 0.0), 0.04, col)
			b.rod(Vector3(0, 0.78, 0.0), Vector3(0, 0.88, 0.48), 0.04, col)
			b.cylinder(Vector3(0, 0.34, 0.55), Vector3(0.68, 0.06, 0.68), steel, Quaternion(Vector3.BACK, PI * 0.5))
			b.cylinder(Vector3(0, 0.34, -0.55), Vector3(0.68, 0.06, 0.68), steel, Quaternion(Vector3.BACK, PI * 0.5))
			bp.add(&"bicycle", b, Vector3.ZERO, Quaternion.IDENTITY, 0.7)
		&"hoop":
			var h := MeshKit.Parts.new()
			var pole_c := _pc(0x7c766d, Dice.Finish.METAL, 4)
			var board_c := _pc(0xe8dfc8, Dice.Finish.WOOD, 4)
			var rim_c := _pc(0xe84a1a, Dice.Finish.PAINT, 3)
			h.rod(Vector3(0, 0, -0.25), Vector3(0, 3.25, -0.25), 0.1, pole_c)
			h.box(Vector3(0, 3.1, 0), Vector3(1.1, 0.75, 0.06), board_c)
			h.box(Vector3(0, 2.95, 0.04), Vector3(0.42, 0.32, 0.015), rim_c, Quaternion.IDENTITY, false)
			h.cylinder(Vector3(0, 2.8, 0.28), Vector3(0.46, 0.04, 0.46), rim_c)
			h.cylinder(Vector3(0, 2.6, 0.28), Vector3(0.36, 0.36, 0.36), _pc(0xf4f0e6, Dice.Finish.CLOTH, 2), Quaternion.IDENTITY, false)
			bp.add(&"hoop", h, Vector3.ZERO, Quaternion.IDENTITY, 2.0)
		&"plants":
			var pl := MeshKit.Parts.new()
			var pot_c := _pc(0xb85a32, Dice.Finish.PLASTER, 3)
			var leaf_c := _pc(0x2f8a3a, Dice.Finish.CLOTH, 1)
			for i in range(3):
				var ox := (float(i) - 1.0) * 0.42
				var oz := sin(float(i) * 2.1) * 0.14
				pl.cylinder(Vector3(ox, 0.18, oz), Vector3(0.32, 0.36, 0.32), pot_c)
				for k in range(4):
					pl.box(Vector3(ox + cos(float(k) * 1.5) * 0.08, 0.48, oz + sin(float(k) * 1.5) * 0.08),
						Vector3(0.05, 0.36, 0.18), leaf_c, Dice.yaw_quat(float(k) * 0.85) * Quaternion(Vector3.RIGHT, 0.35), false)
			bp.add(&"plants", pl, Vector3.ZERO, Quaternion.IDENTITY, 0.7)
		&"table_set":
			var ts := MeshKit.Parts.new()
			var tbl_c := _pc(0xf2f0ea, Dice.Finish.PLASTIC, 3)
			var st_c := _pc(0x2f6fd0, Dice.Finish.PLASTIC, 3)
			ts.box(Vector3(0, 0.74, 0), Vector3(1.1, 0.05, 0.75), tbl_c)
			for sx in [-0.46, 0.46]:
				for sz in [-0.3, 0.3]:
					ts.rod(Vector3(sx, 0, sz), Vector3(sx, 0.74, sz), 0.045, tbl_c)
			for sx in [-0.72, 0.72]:
				ts.box(Vector3(sx, 0.44, 0), Vector3(0.34, 0.05, 0.34), st_c)
				for dx in [-0.12, 0.12]:
					for dz in [-0.12, 0.12]:
						ts.rod(Vector3(sx + dx, 0, dz), Vector3(sx + dx, 0.44, dz), 0.035, st_c)
			bp.add(&"table_set", ts, Vector3.ZERO, Quaternion.IDENTITY, 1.2)
		_: # sari_sari rack
			var r := MeshKit.Parts.new()
			r.box(Vector3(0, 0.5, 0), Vector3(0.8, 1.0, 0.4), _pc(0xa8743f, Dice.Finish.WOOD, 3))
			bp.add(&"rack", r, Vector3.ZERO, Quaternion.IDENTITY, 0.9)
	return PropDesign.new(kind, bp)

static func build_chicken(dice: Dice) -> PropDesign:
	var bp := MeshKit.Blueprint.new()
	var feather := _pc(dice.pick([0xf4efe4, 0xb5642a, 0xd8a85a, 0x2a2420]), Dice.Finish.CLOTH, 2)
	var comb := _pc(0xe3262f, Dice.Finish.PLASTIC, 1)
	var beak := _pc(0xffc81e, Dice.Finish.PLASTIC, 1)
	var c := MeshKit.Parts.new()
	c.sphere(Vector3(0, 0.24, 0), Vector3(0.24, 0.22, 0.32), feather)
	c.sphere(Vector3(0, 0.42, 0.14), Vector3(0.14, 0.14, 0.14), feather)
	c.box(Vector3(0, 0.51, 0.14), Vector3(0.03, 0.07, 0.09), comb, Quaternion.IDENTITY, false)
	c.wedge(Vector3(0, 0.42, 0.24), Vector3(0.05, 0.05, 0.09), beak, Quaternion.IDENTITY, false)
	c.box(Vector3(0, 0.34, -0.18), Vector3(0.08, 0.18, 0.14), feather, Quaternion(Vector3.RIGHT, -0.4))
	for s in [-1, 1]:
		c.rod(Vector3(s * 0.05, 0.0, 0.0), Vector3(s * 0.05, 0.16, 0.0), 0.025, beak, false)
	bp.add(&"chicken", c, Vector3.ZERO, Quaternion.IDENTITY, 0.25)
	return PropDesign.new(&"chicken", bp)

static func build_dog(dice: Dice) -> PropDesign:
	var bp := MeshKit.Blueprint.new()
	var fur := _pc(dice.pick([0xc89a5a, 0xd9a86c, 0x8a5a32, 0xe8d8b8]), Dice.Finish.CLOTH, 2)
	var ear_c := _pc(0x6b4222, Dice.Finish.CLOTH, 2)
	var nose_c := _pc(0x1c181a, Dice.Finish.PLASTIC, 0)
	var collar := _pc(dice.pick([0xe53935, 0x22b8cf, 0xffb300]), Dice.Finish.CLOTH, 1)
	var d := MeshKit.Parts.new()
	d.box(Vector3(0, 0.42, 0), Vector3(0.28, 0.28, 0.68), fur)
	d.box(Vector3(0, 0.62, 0.38), Vector3(0.22, 0.22, 0.28), fur)
	d.box(Vector3(0, 0.57, 0.56), Vector3(0.14, 0.12, 0.14), fur)
	d.sphere(Vector3(0, 0.61, 0.63), Vector3(0.05, 0.045, 0.045), nose_c, Quaternion.IDENTITY, false)
	# Floppy beach-aspin ears & colorful collar
	for sx in [-0.12, 0.12]:
		d.box(Vector3(sx, 0.62, 0.36), Vector3(0.05, 0.15, 0.10), ear_c, Quaternion(Vector3.BACK, sx * 2.2), false)
	d.cylinder(Vector3(0, 0.53, 0.30), Vector3(0.23, 0.06, 0.23), collar, Quaternion(Vector3.RIGHT, 0.45), false)
	d.rod(Vector3(0, 0.5, -0.34), Vector3(0, 0.74, -0.52), 0.06, fur)
	for sx in [-0.1, 0.1]:
		for sz in [-0.26, 0.26]:
			d.rod(Vector3(sx, 0, sz), Vector3(sx, 0.34, sz), 0.07, fur)
	bp.add(&"dog", d, Vector3.ZERO, Quaternion.IDENTITY, 0.5)
	return PropDesign.new(&"dog", bp)

static func build_cat(dice: Dice) -> PropDesign:
	# Iconic BGC community stray cat (puspin): sleek body, pointed ears, white paws & upright curved tail!
	var bp := MeshKit.Blueprint.new()
	var fur := _pc(dice.pick([0xe08a3c, 0x2a2c32, 0x7c828c, 0xd8a868]), Dice.Finish.CLOTH, 1)
	var white := _pc(0xf6f3ec, Dice.Finish.CLOTH, 1)
	var ear_in := _pc(0xf2a6b2, Dice.Finish.CLOTH, 1)
	var eye_c := _pc(0x8be044, Dice.Finish.GLOW, 0)
	var nose_c := _pc(0xe87a8c, Dice.Finish.PLASTIC, 0)
	var c := MeshKit.Parts.new()
	# Sleek torso + white chest patch
	c.sphere(Vector3(0, 0.26, 0.0), Vector3(0.20, 0.19, 0.48), fur)
	c.sphere(Vector3(0, 0.25, 0.20), Vector3(0.15, 0.14, 0.14), white, Quaternion.IDENTITY, false)
	# Round cat head + muzzle + glowing eyes + pink nose
	c.sphere(Vector3(0, 0.40, 0.25), Vector3(0.18, 0.16, 0.18), fur)
	c.sphere(Vector3(0, 0.37, 0.33), Vector3(0.09, 0.06, 0.07), white, Quaternion.IDENTITY, false)
	c.sphere(Vector3(0, 0.385, 0.365), Vector3(0.032, 0.025, 0.025), nose_c, Quaternion.IDENTITY, false)
	for sx in [-0.048, 0.048]:
		c.sphere(Vector3(sx, 0.415, 0.335), Vector3(0.032, 0.032, 0.022), eye_c, Quaternion.IDENTITY, false)
	# Pointed triangular ears
	for sx in [-0.065, 0.065]:
		c.wedge(Vector3(sx, 0.50, 0.24), Vector3(0.065, 0.10, 0.055), fur, Quaternion(Vector3.BACK, -sx * 2.5), false)
		c.wedge(Vector3(sx, 0.495, 0.26), Vector3(0.038, 0.065, 0.025), ear_in, Quaternion(Vector3.BACK, -sx * 2.5), false)
	# Slender legs + white socks
	for sx in [-0.065, 0.065]:
		for sz in [-0.16, 0.16]:
			c.rod(Vector3(sx, 0.04, sz), Vector3(sx, 0.22, sz), 0.048, fur)
			c.sphere(Vector3(sx, 0.03, sz + 0.01), Vector3(0.055, 0.045, 0.065), white, Quaternion.IDENTITY, false)
	# Tall curved upright cat tail (signature happy BGC puspin silhouette!)
	c.rod(Vector3(0, 0.29, -0.22), Vector3(0, 0.48, -0.30), 0.042, fur)
	c.rod(Vector3(0, 0.48, -0.30), Vector3(0, 0.62, -0.24), 0.036, white)
	bp.add(&"cat", c, Vector3.ZERO, Quaternion.IDENTITY, 0.3)
	return PropDesign.new(&"cat", bp)
