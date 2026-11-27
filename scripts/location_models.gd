class_name LocationModels
extends RefCounted

# Procedural 3D models for:
# - Makati / BGC: tall glass-and-steel skyscrapers, modern condos, streetlamps,
#   overhead signalized traffic gantries, upscale props, and bigger luxury cars
#   (sedans, SUVs, sports coupes, VIP vans, BGC shuttle buses).
# - El Nido / La Union: dramatic limestone karst cliffs, curved coconut palms,
#   lush tropical forest clusters, nipa/bamboo surf shacks & dive cafes,
#   floating bangka outrigger boats, coastal props, and surf vans / pickups / scooters.

const MAKATI_SHOPS := [
	"HIGH STREET", "CENTRAL TOWER", "THE PLAZA", "METRO ONE",
	"SKY LOUNGE", "CITY CAFE", "TOWER SQUARE", "PARK VIEW",
	"UPTOWN MALL", "GALLERIA", "FINANCE HUB", "BISTRO 32",
	"LUXE SUITES", "GRAND LOBBY", "TECH PARK", "ROOFTOP BAR",
]

const COASTAL_SHOPS := [
	"POINT SURF", "REEF DIVE", "BUKO SHACK", "ISLAND HOP",
	"BEACH CAFE", "TIKI GRILL", "KAYAK RENT", "SUNSET BAR",
	"ISLAND TOUR", "WAVE CLUB", "NIPA RESORT", "LAGOON BOATS",
]

const LUX_COLORS := [0xf4f6f8, 0x16181e, 0x9aa4b2, 0x1c355e, 0x6b1a28, 0x2a323c, 0xc8cdd6, 0x243b30]
const SPORT_COLORS := [0xe01e2b, 0xffc812, 0x1070e8, 0xf8f8f5, 0xff6218, 0x12b886, 0x7b2ce0]
const SURF_COLORS := [0x22b8cf, 0xff7b42, 0xf7c948, 0x38c97a, 0xff5c8a, 0x3b82f6, 0xf5efe0]
const BOARD_COLORS := [0xff3b5c, 0xffd12a, 0x18c9c9, 0xff7a1a, 0x6ce048, 0x9b5de5, 0xffffff]
const TOWER_WALLS := [0xd8e0e8, 0xe8e4dc, 0xc4ccd6, 0x3a424e, 0x4b5563, 0xd0d6de, 0xf0eee8, 0x2d3644]
const TOWER_GLASS := [0x5898b8, 0x4580a4, 0x62a8be, 0x3d6e8f, 0x5292a8, 0x6ba6c4]
const KARST_ROCKS := [0x5a5d5e, 0x6b6c68, 0x4d5052, 0x76746c]
const PALM_GREENS := [0x2e8b3c, 0x3fa34d, 0x52b043, 0x247332]

static var _makati_lib: Array[Vehicles.Design] = []
static var _coastal_lib: Array[Vehicles.Design] = []
static var _bgc_props: Array[Vendors.PropDesign] = []
static var _coastal_props: Array[Vendors.PropDesign] = []

static func clear_caches() -> void:
	_makati_lib.clear()
	_coastal_lib.clear()
	_bgc_props.clear()
	_coastal_props.clear()

static func _pc(hex: int, fin: int = Dice.Finish.PAINT, wear: int = 1) -> Color:
	return Dice.paint_code(hex, fin, wear)

static func _glow(hex: int, wear: int = 1) -> Color:
	return Dice.paint_code(hex, Dice.Finish.GLOW, wear)

static func _across() -> Quaternion:
	return Quaternion(Vector3.BACK, PI * 0.5)

static func _along() -> Quaternion:
	return Quaternion(Vector3.RIGHT, PI * 0.5)

static func _add_car_wheel(p: MeshKit.Parts, c: Vector3, r: float, w: float, rim: Color) -> void:
	var tire := _pc(0x1e1e22, Dice.Finish.PLASTIC, 2)
	var hub := _pc(0x3a3d45, Dice.Finish.METAL, 1)
	p.cylinder(c, Vector3(r * 2.0, w, r * 2.0), tire, _across())
	p.cylinder(c, Vector3(r * 1.32, w + 0.02, r * 1.32), rim, _across())
	p.cylinder(c, Vector3(r * 0.48, w + 0.04, r * 0.48), hub, _across(), false)

# ============================================================================
# 1. MAKATI / BGC NICE CARS (bigger, sleeker, glowing LED lights at night)
# ============================================================================

static func random_makati_vehicle(dice: Dice) -> Vehicles.Design:
	if _makati_lib.is_empty():
		for i in range(24):
			var d := Dice.new(3100 + i * 17)
			var kind := d.weighted([[&"sedan", 32], [&"suv", 28], [&"coupe", 18], [&"van", 14], [&"bus", 8]])
			match kind:
				&"sedan": _makati_lib.append(build_luxury_sedan(d))
				&"suv": _makati_lib.append(build_luxury_suv(d))
				&"coupe": _makati_lib.append(build_sports_coupe(d))
				&"van": _makati_lib.append(build_exec_van(d))
				_: _makati_lib.append(build_bgc_bus(d))
	return dice.pick(_makati_lib)

static func build_luxury_sedan(dice: Dice) -> Vehicles.Design:
	var bp := MeshKit.Blueprint.new()
	var body_c := _pc(dice.pick(LUX_COLORS), Dice.Finish.PAINT, 0)
	var trim_c := _pc(0x23262d, Dice.Finish.PLASTIC, 1)
	var chrome := _pc(0xe6ecf2, Dice.Finish.CHROME, 0)
	var glass := _pc(0x2c4a62, Dice.Finish.GLASS, 0)
	var head := _glow(0xfff8dc, 1)
	var tail := _glow(0xff2634, 1)

	# Lower body & bumpers
	var ch := MeshKit.Parts.new()
	ch.box(Vector3(0, 0.56, 0.0), Vector3(1.94, 0.56, 4.55), body_c)
	ch.box(Vector3(0, 0.34, 2.24), Vector3(1.90, 0.24, 0.16), trim_c)
	ch.box(Vector3(0, 0.34, -2.24), Vector3(1.90, 0.24, 0.16), trim_c)
	ch.box(Vector3(0, 0.58, 2.29), Vector3(0.92, 0.28, 0.05), chrome)
	for sx in [-0.68, 0.68]:
		ch.box(Vector3(sx, 0.64, 2.29), Vector3(0.38, 0.14, 0.05), head, Quaternion.IDENTITY, false)
		ch.box(Vector3(sx, 0.66, -2.29), Vector3(0.42, 0.13, 0.05), tail, Quaternion.IDENTITY, false)
	ch.box(Vector3(0, 0.66, -2.29), Vector3(0.92, 0.06, 0.04), tail, Quaternion.IDENTITY, false)
	ch.box(Vector3(0, 0.44, 0.0), Vector3(1.98, 0.06, 2.5), chrome, Quaternion.IDENTITY, false)
	bp.add(&"chassis", ch, Vector3.ZERO, Quaternion.IDENTITY, 4.0)

	# Hood piece (flies off dramatically on impact!)
	var hd := MeshKit.Parts.new()
	hd.box(Vector3(0, 0.04, 0.0), Vector3(1.80, 0.12, 1.32), body_c)
	bp.add(&"hood", hd, Vector3(0, 0.84, 1.50), Quaternion.IDENTITY, 1.2)

	# Cabin greenhouse
	var cab := MeshKit.Parts.new()
	cab.box(Vector3(0, 1.14, -0.18), Vector3(1.66, 0.58, 2.08), glass)
	cab.box(Vector3(0, 1.44, -0.18), Vector3(1.58, 0.09, 1.88), body_c)
	cab.box(Vector3(0, 1.12, 0.88), Vector3(1.64, 0.52, 0.16), glass, Quaternion(Vector3.RIGHT, -0.52), false)
	cab.box(Vector3(0, 1.12, -1.24), Vector3(1.64, 0.52, 0.16), glass, Quaternion(Vector3.RIGHT, 0.56), false)
	for sx in [-0.88, 0.88]:
		cab.box(Vector3(sx, 0.92, 0.68), Vector3(0.20, 0.12, 0.14), body_c)
	bp.add(&"cabin", cab, Vector3.ZERO, Quaternion.IDENTITY, 2.5)

	for wp in [Vector3(0.92, 0.36, 1.38), Vector3(-0.92, 0.36, 1.38), Vector3(0.92, 0.36, -1.36), Vector3(-0.92, 0.36, -1.36)]:
		var w := MeshKit.Parts.new()
		_add_car_wheel(w, Vector3.ZERO, 0.36, 0.24, chrome)
		bp.add(&"wheel", w, wp, Quaternion.IDENTITY, 1.0)

	var seats: Array[Vehicles.Seat] = [Vehicles.Seat.new(Vector3(0.38, 0.88, 0.05), 0.0, &"sit")]
	return Vehicles.Design.new(&"luxury_sedan", bp, seats, 4.6, 2.0, 12.0, 17.0, &"horn_jeep")

static func build_luxury_suv(dice: Dice) -> Vehicles.Design:
	var bp := MeshKit.Blueprint.new()
	var body_c := _pc(dice.pick(LUX_COLORS), Dice.Finish.PAINT, 0)
	var cladding := _pc(0x202228, Dice.Finish.PLASTIC, 1)
	var chrome := _pc(0xe6ecf2, Dice.Finish.CHROME, 0)
	var glass := _pc(0x223b50, Dice.Finish.GLASS, 0)
	var head := _glow(0xfffbe6, 1)
	var tail := _glow(0xff2030, 1)

	var ch := MeshKit.Parts.new()
	ch.box(Vector3(0, 0.72, 0.0), Vector3(2.12, 0.74, 4.85), body_c)
	ch.box(Vector3(0, 0.38, 0.0), Vector3(2.18, 0.24, 4.92), cladding)
	ch.box(Vector3(0, 0.74, 2.45), Vector3(1.18, 0.44, 0.06), chrome)
	for sx in [-0.78, 0.78]:
		ch.box(Vector3(sx, 0.84, 2.45), Vector3(0.42, 0.16, 0.06), head, Quaternion.IDENTITY, false)
		ch.box(Vector3(sx, 0.88, -2.45), Vector3(0.46, 0.18, 0.06), tail, Quaternion.IDENTITY, false)
	for sx in [-1.10, 1.10]:
		ch.box(Vector3(sx, 0.34, 0.0), Vector3(0.14, 0.07, 2.7), chrome)
	bp.add(&"chassis", ch, Vector3.ZERO, Quaternion.IDENTITY, 5.2)

	var cab := MeshKit.Parts.new()
	cab.box(Vector3(0, 1.44, -0.35), Vector3(1.96, 0.74, 3.15), glass)
	cab.box(Vector3(0, 1.84, -0.35), Vector3(1.90, 0.12, 3.05), body_c)
	for sx in [-0.82, 0.82]:
		cab.box(Vector3(sx, 1.94, -0.35), Vector3(0.08, 0.09, 2.65), chrome)
	cab.box(Vector3(0, 1.42, 1.24), Vector3(1.92, 0.68, 0.16), glass, Quaternion(Vector3.RIGHT, -0.38), false)
	bp.add(&"cabin", cab, Vector3.ZERO, Quaternion.IDENTITY, 3.2)

	for wp in [Vector3(1.00, 0.44, 1.50), Vector3(-1.00, 0.44, 1.50), Vector3(1.00, 0.44, -1.48), Vector3(-1.00, 0.44, -1.48)]:
		var w := MeshKit.Parts.new()
		_add_car_wheel(w, Vector3.ZERO, 0.44, 0.28, chrome)
		bp.add(&"wheel", w, wp, Quaternion.IDENTITY, 1.3)

	var seats: Array[Vehicles.Seat] = [Vehicles.Seat.new(Vector3(0.44, 1.08, 0.15), 0.0, &"sit")]
	return Vehicles.Design.new(&"luxury_suv", bp, seats, 5.0, 2.2, 11.0, 16.0, &"horn_jeep")

static func build_sports_coupe(dice: Dice) -> Vehicles.Design:
	var bp := MeshKit.Blueprint.new()
	var body_c := _pc(dice.pick(SPORT_COLORS), Dice.Finish.PAINT, 0)
	var stripe_c := _pc(0x16181e if dice.chance(0.5) else 0xffffff, Dice.Finish.PAINT, 0)
	var carbon := _pc(0x1a1c22, Dice.Finish.PLASTIC, 1)
	var chrome := _pc(0xe8eef5, Dice.Finish.CHROME, 0)
	var glass := _pc(0x1c2c3d, Dice.Finish.GLASS, 0)
	var head := _glow(0xfff8e8, 1)
	var tail := _glow(0xff1e2d, 1)

	var ch := MeshKit.Parts.new()
	ch.box(Vector3(0, 0.46, 0.0), Vector3(2.02, 0.44, 4.35), body_c)
	ch.box(Vector3(0, 0.69, 0.1), Vector3(0.32, 0.03, 4.25), stripe_c, Quaternion.IDENTITY, false)
	ch.box(Vector3(0, 0.26, 2.16), Vector3(2.04, 0.14, 0.24), carbon)
	ch.box(Vector3(0, 0.28, -2.14), Vector3(1.98, 0.20, 0.22), carbon)
	for sx in [-0.72, 0.72]:
		ch.box(Vector3(sx, 0.54, 2.18), Vector3(0.42, 0.11, 0.05), head, Quaternion.IDENTITY, false)
		ch.box(Vector3(sx, 0.56, -2.18), Vector3(0.46, 0.11, 0.05), tail, Quaternion.IDENTITY, false)
	bp.add(&"chassis", ch, Vector3.ZERO, Quaternion.IDENTITY, 3.6)

	var cab := MeshKit.Parts.new()
	cab.box(Vector3(0, 0.94, -0.22), Vector3(1.62, 0.48, 1.85), glass)
	cab.box(Vector3(0, 1.18, -0.22), Vector3(1.52, 0.08, 1.62), body_c)
	cab.box(Vector3(0, 0.92, 0.74), Vector3(1.58, 0.44, 0.16), glass, Quaternion(Vector3.RIGHT, -0.66), false)
	cab.box(Vector3(0, 0.90, -1.24), Vector3(1.58, 0.44, 0.16), glass, Quaternion(Vector3.RIGHT, 0.72), false)
	bp.add(&"cabin", cab, Vector3.ZERO, Quaternion.IDENTITY, 2.0)

	# Breakable rear wing spoiler
	var wing := MeshKit.Parts.new()
	wing.box(Vector3(0, 0.22, 0.0), Vector3(1.92, 0.06, 0.34), carbon)
	for sx in [-0.62, 0.62]:
		wing.box(Vector3(sx, 0.10, 0.0), Vector3(0.06, 0.22, 0.22), carbon)
	bp.add(&"spoiler", wing, Vector3(0, 0.70, -1.96), Quaternion.IDENTITY, 0.6)

	for wp in [Vector3(0.95, 0.34, 1.32), Vector3(-0.95, 0.34, 1.32), Vector3(0.95, 0.34, -1.30), Vector3(-0.95, 0.34, -1.30)]:
		var w := MeshKit.Parts.new()
		_add_car_wheel(w, Vector3.ZERO, 0.34, 0.26, chrome)
		bp.add(&"wheel", w, wp, Quaternion.IDENTITY, 1.0)

	var seats: Array[Vehicles.Seat] = [Vehicles.Seat.new(Vector3(0.36, 0.72, -0.05), 0.0, &"sit")]
	return Vehicles.Design.new(&"sports_coupe", bp, seats, 4.4, 2.05, 14.0, 19.0, &"horn_beep")

static func build_exec_van(dice: Dice) -> Vehicles.Design:
	var bp := MeshKit.Blueprint.new()
	var body_c := _pc(dice.pick([0xf4f5f7, 0x16181f, 0x2c3442, 0xc9ced6]), Dice.Finish.PAINT, 0)
	var chrome := _pc(0xe8eef5, Dice.Finish.CHROME, 0)
	var glass := _pc(0x1a2634, Dice.Finish.GLASS, 0)
	var head := _glow(0xfff8dc, 1)
	var tail := _glow(0xff2230, 1)

	var body := MeshKit.Parts.new()
	body.box(Vector3(0, 0.72, 0.0), Vector3(2.04, 0.78, 5.05), body_c)
	body.box(Vector3(0, 0.76, 2.54), Vector3(1.24, 0.62, 0.06), chrome)
	for sx in [-0.76, 0.76]:
		body.box(Vector3(sx, 0.90, 2.54), Vector3(0.38, 0.16, 0.06), head, Quaternion.IDENTITY, false)
		body.box(Vector3(sx, 0.92, -2.54), Vector3(0.42, 0.24, 0.06), tail, Quaternion.IDENTITY, false)
	bp.add(&"chassis", body, Vector3.ZERO, Quaternion.IDENTITY, 5.0)

	var top := MeshKit.Parts.new()
	top.box(Vector3(0, 1.54, -0.18), Vector3(1.98, 0.84, 4.25), glass)
	top.box(Vector3(0, 1.98, -0.18), Vector3(1.94, 0.12, 4.18), body_c)
	top.box(Vector3(0, 1.52, 2.02), Vector3(1.94, 0.78, 0.16), glass, Quaternion(Vector3.RIGHT, -0.34), false)
	bp.add(&"cabin", top, Vector3.ZERO, Quaternion.IDENTITY, 3.2)

	for wp in [Vector3(0.96, 0.38, 1.56), Vector3(-0.96, 0.38, 1.56), Vector3(0.96, 0.38, -1.52), Vector3(-0.96, 0.38, -1.52)]:
		var w := MeshKit.Parts.new()
		_add_car_wheel(w, Vector3.ZERO, 0.38, 0.25, chrome)
		bp.add(&"wheel", w, wp, Quaternion.IDENTITY, 1.2)

	var seats: Array[Vehicles.Seat] = [Vehicles.Seat.new(Vector3(0.42, 1.10, 0.85), 0.0, &"sit")]
	return Vehicles.Design.new(&"exec_van", bp, seats, 5.1, 2.1, 10.0, 15.0, &"horn_jeep")

static func build_bgc_bus(dice: Dice) -> Vehicles.Design:
	var bp := MeshKit.Blueprint.new()
	var livery := _pc(dice.pick([0x1464b8, 0x1e8e68, 0xd8422a, 0x2a4580]), Dice.Finish.PAINT, 0)
	var white := _pc(0xf4f5f8, Dice.Finish.PAINT, 0)
	var glass := _pc(0x203a4e, Dice.Finish.GLASS, 0)
	var chrome := _pc(0xdde4ec, Dice.Finish.CHROME, 0)
	var head := _glow(0xfff8dc, 1)
	var tail := _glow(0xff2430, 1)
	var led := _glow(0xffb824, 0)

	var lower := MeshKit.Parts.new()
	lower.box(Vector3(0, 0.82, 0.0), Vector3(2.30, 0.94, 6.45), white)
	lower.box(Vector3(0, 0.72, 0.0), Vector3(2.34, 0.36, 6.38), livery)
	for sx in [-0.88, 0.88]:
		lower.box(Vector3(sx, 0.78, 3.24), Vector3(0.38, 0.16, 0.05), head, Quaternion.IDENTITY, false)
		lower.box(Vector3(sx, 0.84, -3.24), Vector3(0.36, 0.24, 0.05), tail, Quaternion.IDENTITY, false)
	bp.add(&"chassis", lower, Vector3.ZERO, Quaternion.IDENTITY, 6.5)

	var upper := MeshKit.Parts.new()
	upper.box(Vector3(0, 1.88, 0.0), Vector3(2.26, 1.18, 6.35), glass)
	upper.box(Vector3(0, 2.52, 0.0), Vector3(2.24, 0.16, 6.30), white)
	upper.box(Vector3(0, 2.70, 0.4), Vector3(1.45, 0.22, 2.2), livery)
	upper.box(Vector3(0, 2.34, 3.19), Vector3(1.25, 0.18, 0.04), led, Quaternion.IDENTITY, false)
	bp.add(&"cabin", upper, Vector3.ZERO, Quaternion.IDENTITY, 4.5)

	for wp in [Vector3(1.08, 0.46, 2.05), Vector3(-1.08, 0.46, 2.05), Vector3(1.08, 0.46, -1.95), Vector3(-1.08, 0.46, -1.95)]:
		var w := MeshKit.Parts.new()
		_add_car_wheel(w, Vector3.ZERO, 0.46, 0.28, chrome)
		bp.add(&"wheel", w, wp, Quaternion.IDENTITY, 1.4)

	var seats: Array[Vehicles.Seat] = [Vehicles.Seat.new(Vector3(0.55, 1.25, 2.15), 0.0, &"sit")]
	return Vehicles.Design.new(&"bgc_bus", bp, seats, 6.5, 2.35, 9.0, 13.0, &"horn_jeep")

# ============================================================================
# 2. EL NIDO / LA UNION COASTAL VEHICLES (surf vans, pickups, island scooters)
# ============================================================================

static func random_coastal_vehicle(dice: Dice) -> Vehicles.Design:
	if _coastal_lib.is_empty():
		for i in range(20):
			var d := Dice.new(5200 + i * 19)
			var kind := d.weighted([[&"surf_van", 30], [&"pickup", 26], [&"scooter", 26], [&"tricycle", 18]])
			match kind:
				&"surf_van": _coastal_lib.append(build_surf_van(d))
				&"pickup": _coastal_lib.append(build_beach_pickup(d))
				&"scooter": _coastal_lib.append(build_island_scooter(d))
				_: _coastal_lib.append(Vehicles.build_tricycle(d))
	return dice.pick(_coastal_lib)

static func build_surf_van(dice: Dice) -> Vehicles.Design:
	var bp := MeshKit.Blueprint.new()
	var lower_c := _pc(dice.pick(SURF_COLORS), Dice.Finish.PAINT, 2)
	var upper_c := _pc(0xf6f1e3, Dice.Finish.PAINT, 2)
	var chrome := _pc(0xe2e6ec, Dice.Finish.CHROME, 1)
	var glass := _pc(0x88c8dc, Dice.Finish.GLASS, 1)
	var head := _glow(0xfff4c2, 1)
	var tail := _glow(0xff2c38, 1)

	var ch := MeshKit.Parts.new()
	ch.box(Vector3(0, 0.68, 0.0), Vector3(1.88, 0.72, 4.35), lower_c)
	ch.box(Vector3(0, 0.34, 2.18), Vector3(1.94, 0.18, 0.14), chrome)
	ch.box(Vector3(0, 0.34, -2.18), Vector3(1.94, 0.18, 0.14), chrome)
	for sx in [-0.62, 0.62]:
		ch.cylinder(Vector3(sx, 0.76, 2.20), Vector3(0.24, 0.05, 0.24), head, _along(), false)
		ch.box(Vector3(sx, 0.72, -2.20), Vector3(0.24, 0.16, 0.05), tail, Quaternion.IDENTITY, false)
	bp.add(&"chassis", ch, Vector3.ZERO, Quaternion.IDENTITY, 3.6)

	var top := MeshKit.Parts.new()
	top.box(Vector3(0, 1.44, -0.05), Vector3(1.82, 0.78, 4.10), upper_c)
	top.box(Vector3(0, 1.44, 0.0), Vector3(1.86, 0.56, 3.65), glass)
	top.box(Vector3(0, 1.44, 2.02), Vector3(1.68, 0.58, 0.08), glass)
	bp.add(&"cabin", top, Vector3.ZERO, Quaternion.IDENTITY, 2.4)

	# Roof rack with 2 colorful surfboards!
	var rack := MeshKit.Parts.new()
	rack.box(Vector3(0, 0.04, 0.0), Vector3(1.56, 0.06, 2.1), chrome)
	for idx in range(2):
		var bx := -0.34 + float(idx) * 0.68
		var bc := _pc(dice.pick(BOARD_COLORS), Dice.Finish.PAINT, 1)
		var sc := _pc(dice.pick(BOARD_COLORS), Dice.Finish.PAINT, 0)
		rack.box(Vector3(bx, 0.12, 0.0), Vector3(0.52, 0.07, 2.45), bc)
		rack.wedge(Vector3(bx, 0.12, 1.45), Vector3(0.48, 0.07, 0.48), bc, Quaternion(Vector3.RIGHT, PI * 0.5))
		rack.box(Vector3(bx, 0.16, 0.0), Vector3(0.14, 0.02, 2.2), sc, Quaternion.IDENTITY, false)
	bp.add(&"surfboards", rack, Vector3(0, 1.86, -0.15), Quaternion.IDENTITY, 0.8)

	for wp in [Vector3(0.88, 0.36, 1.32), Vector3(-0.88, 0.36, 1.32), Vector3(0.88, 0.36, -1.32), Vector3(-0.88, 0.36, -1.32)]:
		var w := MeshKit.Parts.new()
		_add_car_wheel(w, Vector3.ZERO, 0.36, 0.22, chrome)
		bp.add(&"wheel", w, wp, Quaternion.IDENTITY, 1.0)

	var seats: Array[Vehicles.Seat] = [Vehicles.Seat.new(Vector3(0.42, 1.05, 1.15), 0.0, &"sit")]
	return Vehicles.Design.new(&"surf_van", bp, seats, 4.45, 1.92, 10.0, 15.0, &"horn_beep")

static func build_beach_pickup(dice: Dice) -> Vehicles.Design:
	var bp := MeshKit.Blueprint.new()
	var body_c := _pc(dice.pick(SURF_COLORS), Dice.Finish.PAINT, 2)
	var wood_c := _pc(0xa87442, Dice.Finish.WOOD, 3)
	var chrome := _pc(0xdde2ea, Dice.Finish.CHROME, 1)
	var glass := _pc(0x7ac0d4, Dice.Finish.GLASS, 1)
	var head := _glow(0xfff6cc, 1)
	var tail := _glow(0xff2a32, 1)

	var ch := MeshKit.Parts.new()
	ch.box(Vector3(0, 0.66, 0.0), Vector3(1.92, 0.62, 4.55), body_c)
	ch.box(Vector3(0, 0.72, 2.29), Vector3(1.10, 0.32, 0.05), chrome)
	for sx in [-0.70, 0.70]:
		ch.box(Vector3(sx, 0.76, 2.29), Vector3(0.32, 0.16, 0.05), head, Quaternion.IDENTITY, false)
		ch.box(Vector3(sx, 0.76, -2.29), Vector3(0.32, 0.18, 0.05), tail, Quaternion.IDENTITY, false)
	# Wooden truck-bed rails
	for sx in [-0.90, 0.90]:
		ch.box(Vector3(sx, 1.18, -1.15), Vector3(0.08, 0.42, 2.05), wood_c)
	bp.add(&"chassis", ch, Vector3.ZERO, Quaternion.IDENTITY, 4.0)

	var cab := MeshKit.Parts.new()
	cab.box(Vector3(0, 1.32, 0.55), Vector3(1.78, 0.72, 1.55), body_c)
	cab.box(Vector3(0, 1.36, 0.58), Vector3(1.82, 0.50, 1.36), glass)
	bp.add(&"cabin", cab, Vector3.ZERO, Quaternion.IDENTITY, 2.4)

	# Breakable surfboards + dive gear in bed
	var cargo := MeshKit.Parts.new()
	var b1 := _pc(dice.pick(BOARD_COLORS), Dice.Finish.PAINT, 1)
	var b2 := _pc(dice.pick(BOARD_COLORS), Dice.Finish.PAINT, 1)
	cargo.box(Vector3(-0.32, 0.32, 0.1), Vector3(0.48, 0.08, 2.35), b1, Quaternion(Vector3.RIGHT, 0.22))
	cargo.box(Vector3(0.30, 0.30, 0.0), Vector3(0.48, 0.08, 2.25), b2, Quaternion(Vector3.RIGHT, 0.20))
	cargo.cylinder(Vector3(0.0, 0.24, -0.55), Vector3(0.24, 0.75, 0.24), _pc(0xffcc00, Dice.Finish.METAL, 1), _along())
	bp.add(&"cargo", cargo, Vector3(0, 0.96, -1.15), Quaternion.IDENTITY, 0.7)

	for wp in [Vector3(0.92, 0.40, 1.42), Vector3(-0.92, 0.40, 1.42), Vector3(0.92, 0.40, -1.36), Vector3(-0.92, 0.40, -1.36)]:
		var w := MeshKit.Parts.new()
		_add_car_wheel(w, Vector3.ZERO, 0.40, 0.24, chrome)
		bp.add(&"wheel", w, wp, Quaternion.IDENTITY, 1.1)

	var seats: Array[Vehicles.Seat] = [Vehicles.Seat.new(Vector3(0.40, 1.02, 0.55), 0.0, &"sit")]
	return Vehicles.Design.new(&"beach_pickup", bp, seats, 4.65, 1.98, 11.0, 16.0, &"horn_jeep")

static func build_island_scooter(dice: Dice) -> Vehicles.Design:
	var bp := MeshKit.Blueprint.new()
	var body_c := _pc(dice.pick(SURF_COLORS), Dice.Finish.PAINT, 1)
	var board_c := _pc(dice.pick(BOARD_COLORS), Dice.Finish.PAINT, 1)
	var vinyl := _pc(0x6e4427, Dice.Finish.PLASTIC, 2)
	var chrome := _pc(0xe2e6ec, Dice.Finish.CHROME, 1)
	var head := _glow(0xfff6c8, 1)
	var tail := _glow(0xff2a32, 1)

	var sc := MeshKit.Parts.new()
	sc.box(Vector3(0, 0.42, 0.05), Vector3(0.46, 0.12, 0.88), body_c)
	sc.box(Vector3(0, 0.78, 0.46), Vector3(0.48, 0.66, 0.24), body_c)
	sc.box(Vector3(0, 0.65, -0.35), Vector3(0.46, 0.36, 0.76), body_c)
	sc.box(Vector3(0, 0.85, -0.25), Vector3(0.36, 0.12, 0.72), vinyl)
	sc.cylinder(Vector3(0, 1.0, 0.60), Vector3(0.18, 0.04, 0.18), head, _along(), false)
	sc.box(Vector3(0, 0.74, -0.76), Vector3(0.18, 0.09, 0.04), tail, Quaternion.IDENTITY, false)
	sc.rod(Vector3(0.38, 1.08, 0.38), Vector3(-0.38, 1.08, 0.38), 0.035, chrome)
	bp.add(&"scooter", sc, Vector3.ZERO, Quaternion.IDENTITY, 1.5)

	# Side-mounted surfboard!
	var sb := MeshKit.Parts.new()
	sb.box(Vector3(0.0, 0.0, 0.0), Vector3(0.08, 0.46, 1.95), board_c)
	bp.add(&"board", sb, Vector3(-0.36, 0.72, -0.1), Quaternion.IDENTITY, 0.4)

	for wp in [Vector3(0, 0.23, 0.58), Vector3(0, 0.23, -0.56)]:
		var w := MeshKit.Parts.new()
		_add_car_wheel(w, Vector3.ZERO, 0.23, 0.12, chrome)
		bp.add(&"wheel", w, wp, Quaternion.IDENTITY, 0.8)

	var seats: Array[Vehicles.Seat] = [Vehicles.Seat.new(Vector3(0, 0.86, -0.15), 0.0, &"sit")]
	return Vehicles.Design.new(&"island_scooter", bp, seats, 1.95, 1.0, 11.0, 16.0, &"horn_tiny")

# ============================================================================
# 3. MAKATI / BGC TALL BUILDINGS, SKYLINE, STREETLAMPS & TRAFFIC GANTRY
# ============================================================================

static func build_bgc_building(batch: MeshKit.MeshBatch, seg_node: Node3D, wall_body: StaticBody3D, dice: Dice, t: Transform3D, width: float, depth: float, mid: float, side: int, sign_font: Font) -> GameRules.Doorway:
	var w := width * 0.5 - 0.12
	var floors := dice.geti(6) + 5 # 5 to 10 storeys (17m–34m tall!)
	var floor_h := 3.3
	var podium_h := 4.4
	var h := podium_h + float(floors - 1) * floor_h
	var wall_c := _pc(dice.pick(TOWER_WALLS), Dice.Finish.PLASTER, 1)
	var trim_c := _pc(dice.pick([0x222730, 0x353c48, 0xd8dee6, 0x8f7a5a]), Dice.Finish.METAL, 1)
	var glass_c := _pc(dice.pick(TOWER_GLASS), Dice.Finish.GLASS, 0)
	var lit_warm := _glow(0xffda8a, 2)
	var lit_cool := _glow(0xaedcff, 2)
	var lobby_glow := _glow(0xffdda0, 2)
	var crown_glow := _glow(dice.pick([0x4fd4ff, 0xffcc44, 0xff5a8a, 0xffffff]), 1)
	var style := dice.geti(3) # 0 = curtain-wall glass, 1 = luxury condo balconies, 2 = stepped corporate tower

	# Podium + collider
	batch.box(Vector3(-w, 0.0, 0.0), Vector3(w, podium_h, depth), wall_c, t, true)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(w * 2.0, h, depth)
	cs.shape = bs
	cs.transform = t * Transform3D(Basis.IDENTITY, Vector3(0.0, h * 0.5, depth * 0.5))
	wall_body.add_child(cs)

	# Upper tower shaft (optionally slightly set back on style 2)
	var setback := 0.7 if style == 2 else 0.0
	var tw := w * (0.92 if style == 2 else 1.0)
	batch.box(Vector3(-tw, podium_h, setback), Vector3(tw, h, depth), wall_c, t, true)

	# Ground-floor upscale glass lobby / cafe + wide modern canopy
	var door_x := dice.rangef(-w * 0.45, w * 0.45)
	var door_w := 1.6
	batch.box(Vector3(-w + 0.35, 0.16, -0.05), Vector3(w - 0.35, 3.35, 0.25), lobby_glow, t, false)
	# Sleek vertical lobby mullions
	var cols := maxi(int((w * 2.0) / 1.8), 2)
	for i in range(cols + 1):
		var mx := -w + 0.35 + float(i) * (w * 2.0 - 0.7) / float(cols)
		batch.box(Vector3(mx - 0.06, 0.16, -0.10), Vector3(mx + 0.06, 3.40, 0.02), trim_c, t, false)
	# Entrance framing & overhanging glass/metal marquee
	batch.box(Vector3(door_x - door_w * 0.5, 0.16, -0.08), Vector3(door_x + door_w * 0.5, 2.75, 0.30), _pc(0x141820, Dice.Finish.PLASTIC, 0), t, false)
	batch.box(Vector3(-w + 0.1, 3.55, -1.65), Vector3(w - 0.1, 3.74, 0.0), trim_c, t, true)
	batch.box(Vector3(-w + 0.2, 3.52, -1.55), Vector3(w - 0.2, 3.56, -0.1), lobby_glow, t, false)

	# Crisp backlit modern signboard
	var shop_name: String = dice.pick(MAKATI_SHOPS)
	var bw := minf(w * 2.0 - 0.6, 5.4)
	batch.box(Vector3(-bw * 0.5, 3.82, -0.24), Vector3(bw * 0.5, 4.46, -0.02), trim_c, t, true)
	var lbl := Label3D.new()
	lbl.text = shop_name
	lbl.font = sign_font
	lbl.font_size = 44
	lbl.modulate = Color(1.0, 0.96, 0.82)
	lbl.outline_size = 6
	lbl.outline_modulate = Color(0.06, 0.07, 0.10)
	lbl.pixel_size = 0.0068
	lbl.shaded = false
	lbl.transform = t * Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 4.14, -0.27))
	seg_node.add_child(lbl)

	# Upper floors: glass curtain-wall bands, condo balconies, & scattered glowing night windows!
	var bays := maxi(int((tw * 2.0) / 2.2), 2)
	var bay_w := (tw * 2.0 - 0.4) / float(bays)
	for f in range(floors - 1):
		var fy := podium_h + float(f) * floor_h
		# Horizontal spandrel slab
		batch.box(Vector3(-tw - 0.06, fy - 0.12, setback - 0.10), Vector3(tw + 0.06, fy + 0.28, setback + 0.04), trim_c, t, false)
		for i in range(bays):
			var bx0 := -tw + 0.2 + float(i) * bay_w + 0.10
			var bx1 := bx0 + bay_w - 0.20
			var lit := dice.chance(0.44)
			var wcol := (lit_warm if dice.chance(0.72) else lit_cool) if lit else glass_c
			batch.box(Vector3(bx0, fy + 0.34, setback - 0.04), Vector3(bx1, fy + floor_h - 0.24, setback + 0.04), wcol, t, false)
			if style == 1 and (i % 2 == f % 2):
				# Luxury condo recessed glass balcony
				batch.box(Vector3(bx0 - 0.06, fy + 0.20, setback - 0.72), Vector3(bx1 + 0.06, fy + 0.32, setback), wall_c, t, true)
				batch.box(Vector3(bx0 - 0.06, fy + 0.32, setback - 0.74), Vector3(bx1 + 0.06, fy + 1.15, setback - 0.68), glass_c, t, false)

	# Vertical architectural fins on facade
	for i in range(bays + 1):
		var fx := -tw + 0.2 + float(i) * bay_w
		batch.box(Vector3(fx - 0.07, podium_h, setback - 0.14), Vector3(fx + 0.07, h, setback + 0.02), trim_c, t, false)

	# Rooftop crown, glowing architectural accent strip, and spire / helipad!
	batch.box(Vector3(-tw - 0.12, h, setback - 0.14), Vector3(tw + 0.12, h + 0.85, depth), trim_c, t, true)
	batch.box(Vector3(-tw - 0.15, h + 0.36, setback - 0.18), Vector3(tw + 0.15, h + 0.56, setback - 0.10), crown_glow, t, false)
	if dice.chance(0.55):
		batch.box(Vector3(-tw * 0.55, h + 0.85, setback + 0.8), Vector3(tw * 0.55, h + 2.8, depth - 0.8), wall_c, t, true)
		if dice.chance(0.55):
			batch.box(Vector3(-0.14, h + 2.8, depth * 0.45), Vector3(0.14, h + 7.2, depth * 0.45 + 0.28), trim_c, t, true)
			batch.add_shape(&"sphere", t, Vector3(0.0, h + 7.35, depth * 0.45 + 0.14), Vector3(0.32, 0.32, 0.32), _glow(0xff2a38, 0), Quaternion.IDENTITY, false)

	var door_world := t * Vector3(door_x, 0.0, -0.1)
	var door_facing := (t.basis * Vector3(0, 0, -1)).normalized()
	return GameRules.Doorway.new(mid, side, door_world, Vector3(door_facing.x, 0.0, door_facing.z).normalized(), door_w, shop_name)

static func build_bgc_hinterland_tower(batch: MeshKit.MeshBatch, dice: Dice, t: Transform3D, width: float, depth: float) -> void:
	var w := width * 0.5 - 0.15
	var floors := dice.geti(8) + 9 # 9–16 storeys (30–54m skyline!)
	var h := float(floors) * 3.4
	var wall_c := _pc(dice.pick(TOWER_WALLS), Dice.Finish.PLASTER, 1)
	var glass_c := _pc(dice.pick(TOWER_GLASS), Dice.Finish.GLASS, 0)
	var lit_c := _glow(dice.pick([0xffe5a0, 0xcceeff]), 2)
	var crown_c := _glow(dice.pick([0x4fd4ff, 0xffcc44, 0xff5a8a]), 1)

	batch.box(Vector3(-w, 0.0, 0.0), Vector3(w, h, depth), wall_c, t, false)
	# Horizontal glass & glowing window strips (fast, low-poly, reads cleanly at skyline distance!)
	var y := 4.0
	while y < h - 2.0:
		var wc := lit_c if dice.chance(0.45) else glass_c
		batch.box(Vector3(-w - 0.05, y, -0.05), Vector3(w + 0.05, y + 1.5, 0.06), wc, t, false)
		y += 3.4
	batch.box(Vector3(-w * 0.72, h, depth * 0.15), Vector3(w * 0.72, h + 3.8, depth * 0.85), wall_c, t, false)
	batch.box(Vector3(-w * 0.74, h + 3.4, depth * 0.12), Vector3(w * 0.74, h + 3.72, depth * 0.18), crown_c, t, false)
	if dice.chance(0.4):
		batch.box(Vector3(-0.16, h + 3.8, depth * 0.5 - 0.16), Vector3(0.16, h + 11.0, depth * 0.5 + 0.16), _pc(0x3a424e, Dice.Finish.METAL, 1), t, false)

static func build_bgc_streetlamp(batch: MeshKit.MeshBatch, t: Transform3D, side: int) -> void:
	var pole_c := _pc(0x2c323c, Dice.Finish.METAL, 1)
	var arm_dir := -1.0 if side > 0 else 1.0 # reach toward road center!
	var lamp_c := _glow(0xfff4d0, 1)
	# Sleek tapered pole + base plinth
	batch.box(Vector3(-0.22, 0.0, -0.22), Vector3(0.22, 0.65, 0.22), pole_c, t, true)
	batch.box(Vector3(-0.10, 0.65, -0.10), Vector3(0.10, 8.4, 0.10), pole_c, t, true)
	# Cantilever arm reaching over the avenue
	var x0 := minf(0.0, arm_dir * 2.4)
	var x1 := maxf(0.0, arm_dir * 2.4)
	batch.box(Vector3(x0, 8.25, -0.08), Vector3(x1, 8.42, 0.08), pole_c, t, true)
	# Luminaire housing + glowing LED face
	var lx := arm_dir * 2.25
	batch.box(Vector3(lx - 0.35, 8.18, -0.22), Vector3(lx + 0.35, 8.34, 0.22), pole_c, t, false)
	batch.box(Vector3(lx - 0.30, 8.10, -0.18), Vector3(lx + 0.30, 8.20, 0.18), lamp_c, t, false)

static func build_traffic_gantry(parent: Node3D, road_xform: Transform3D, half_width: float) -> Dictionary:
	var root := Node3D.new()
	root.name = "TrafficGantry"
	root.transform = road_xform
	parent.add_child(root)

	var parts := MeshKit.Parts.new()
	var steel := _pc(0x363d48, Dice.Finish.METAL, 1)
	var housing := _pc(0x181a20, Dice.Finish.PLASTIC, 1)
	var yellow := _pc(0xf5c418, Dice.Finish.PAINT, 1)
	var span := half_width + 1.15
	var top_y := 6.4

	# Vertical gantry pillars on both sidewalks
	for sx in [-span, span]:
		parts.box(Vector3(sx, 0.5, 0.0), Vector3(0.55, 1.0, 0.55), yellow)
		parts.box(Vector3(sx, top_y * 0.5, 0.0), Vector3(0.32, top_y, 0.32), steel)
	# Overhead steel truss beam
	parts.box(Vector3(0.0, top_y, 0.0), Vector3(span * 2.0 + 0.4, 0.34, 0.34), steel)
	parts.box(Vector3(0.0, top_y - 0.55, 0.0), Vector3(span * 2.0 + 0.2, 0.16, 0.24), steel)

	# 3 overhead signal housings over the lanes facing oncoming approach (-Z)
	var lens_xs := [-half_width * 0.52, 0.0, half_width * 0.52]
	for lx in lens_xs:
		parts.box(Vector3(lx, top_y - 0.85, -0.28), Vector3(0.68, 1.55, 0.36), housing)
		parts.box(Vector3(lx, top_y - 0.05, -0.28), Vector3(0.74, 0.10, 0.44), yellow)
	# Cross-street signal heads mounted on the side posts facing ±X
	for sx in [-span, span]:
		parts.box(Vector3(sx, 4.3, 0.0), Vector3(0.44, 1.22, 0.56), housing)

	var mi := MeshInstance3D.new()
	mi.mesh = parts.bake()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(mi)

	# Dynamic switchable glowing signal lenses (Red / Yellow / Green)
	var lens_mesh := SphereMesh.new()
	lens_mesh.radius = 0.22
	lens_mesh.height = 0.44
	lens_mesh.radial_segments = 12
	lens_mesh.rings = 6

	var main_red: Array[MeshInstance3D] = []
	var main_yellow: Array[MeshInstance3D] = []
	var main_green: Array[MeshInstance3D] = []
	var cross_red: Array[MeshInstance3D] = []
	var cross_green: Array[MeshInstance3D] = []

	for lx in lens_xs:
		var r_mi := MeshInstance3D.new()
		r_mi.mesh = lens_mesh
		r_mi.position = Vector3(lx, top_y - 0.42, -0.46)
		r_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(r_mi)
		main_red.append(r_mi)

		var y_mi := MeshInstance3D.new()
		y_mi.mesh = lens_mesh
		y_mi.position = Vector3(lx, top_y - 0.85, -0.46)
		y_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(y_mi)
		main_yellow.append(y_mi)

		var g_mi := MeshInstance3D.new()
		g_mi.mesh = lens_mesh
		g_mi.position = Vector3(lx, top_y - 1.28, -0.46)
		g_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(g_mi)
		main_green.append(g_mi)

	for sx in [-span, span]:
		var cr := MeshInstance3D.new()
		cr.mesh = lens_mesh
		cr.position = Vector3(sx + (-0.25 if sx > 0.0 else 0.25), 4.62, 0.0)
		cr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(cr)
		cross_red.append(cr)

		var cg := MeshInstance3D.new()
		cg.mesh = lens_mesh
		cg.position = Vector3(sx + (-0.25 if sx > 0.0 else 0.25), 4.02, 0.0)
		cg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(cg)
		cross_green.append(cg)

	return {
		"node": root,
		"main_red": main_red,
		"main_yellow": main_yellow,
		"main_green": main_green,
		"cross_red": cross_red,
		"cross_green": cross_green,
	}

static func random_bgc_prop(dice: Dice) -> Vendors.PropDesign:
	if _bgc_props.is_empty():
		for i in range(6):
			_bgc_props.append(build_bgc_prop(Dice.new(7100 + i * 13)))
	return dice.pick(_bgc_props)

static func build_bgc_prop(dice: Dice) -> Vendors.PropDesign:
	var bp := MeshKit.Blueprint.new()
	var kind := dice.geti(3)
	if kind == 0:
		# Manicured BGC concrete planter box + ornamental shrub/palm
		var box_p := MeshKit.Parts.new()
		box_p.box(Vector3(0, 0.42, 0), Vector3(1.25, 0.84, 1.25), _pc(0xd8d6d0, Dice.Finish.PLASTER, 1))
		box_p.box(Vector3(0, 0.85, 0), Vector3(1.10, 0.08, 1.10), _pc(0x4a3828, Dice.Finish.WOOD, 3))
		bp.add(&"planter", box_p, Vector3.ZERO, Quaternion.IDENTITY, 2.5)
		var bush := MeshKit.Parts.new()
		bush.sphere(Vector3(0, 0.45, 0), Vector3(1.05, 0.95, 1.05), _pc(dice.pick(PALM_GREENS), Dice.Finish.CLOTH, 1))
		bp.add(&"bush", bush, Vector3(0, 0.85, 0), Quaternion.IDENTITY, 0.6)
		return Vendors.PropDesign.new(&"planter", bp)
	elif kind == 1:
		# Upscale cafe bistro table + cream umbrella
		var tbl := MeshKit.Parts.new()
		var metal := _pc(0x282c34, Dice.Finish.METAL, 1)
		tbl.cylinder(Vector3(0, 0.42, 0), Vector3(0.12, 0.84, 0.12), metal)
		tbl.cylinder(Vector3(0, 0.86, 0), Vector3(1.05, 0.08, 1.05), _pc(0xf2efe8, Dice.Finish.PLASTER, 0))
		bp.add(&"table", tbl, Vector3.ZERO, Quaternion.IDENTITY, 1.4)
		var umb := MeshKit.Parts.new()
		umb.cylinder(Vector3(0, 0.72, 0), Vector3(0.06, 1.44, 0.06), metal)
		umb.cylinder(Vector3(0, 1.48, 0), Vector3(2.1, 0.18, 2.1), _pc(dice.pick([0xf5f0e2, 0x245a46, 0x1e3c68]), Dice.Finish.CLOTH, 1))
		bp.add(&"umbrella", umb, Vector3(0, 0.88, 0), Quaternion.IDENTITY, 0.7)
		return Vendors.PropDesign.new(&"cafe_table", bp)
	else:
		# Modern illuminated bollard + stainless bin
		var b := MeshKit.Parts.new()
		b.cylinder(Vector3(-0.35, 0.55, 0), Vector3(0.24, 1.1, 0.24), _pc(0x2a303a, Dice.Finish.METAL, 1))
		b.cylinder(Vector3(-0.35, 0.98, 0), Vector3(0.26, 0.14, 0.26), _glow(0xfff0c0, 1), Quaternion.IDENTITY, false)
		b.box(Vector3(0.35, 0.52, 0), Vector3(0.58, 1.04, 0.58), _pc(0xc0c8d2, Dice.Finish.CHROME, 1))
		bp.add(&"bollard", b, Vector3.ZERO, Quaternion.IDENTITY, 1.5)
		return Vendors.PropDesign.new(&"bollard", bp)

# ============================================================================
# 4. EL NIDO / LA UNION TROPICAL ISLAND & COASTAL FOREST SCENERY
# ============================================================================

static func build_palm_tree(batch: MeshKit.MeshBatch, dice: Dice, t: Transform3D, height: float = 0.0) -> void:
	var h := height if height > 0.5 else dice.rangef(7.5, 12.5)
	var lean_dir := dice.rangef(-PI, PI)
	var lean_amt := dice.rangef(0.18, 0.42)
	var trunk_c := _pc(dice.pick([0x8a6544, 0x7a5738, 0x987250]), Dice.Finish.WOOD, 3)
	var leaf_c := _pc(dice.pick(PALM_GREENS), Dice.Finish.CLOTH, 1)
	var coco_c := _pc(0x5c3c1e, Dice.Finish.WOOD, 2)

	var segs := 6
	var pos := Vector3.ZERO
	var step_h := h / float(segs)
	for i in range(segs):
		var frac := float(i + 1) / float(segs)
		var dx := cos(lean_dir) * lean_amt * frac * step_h * 1.4
		var dz := sin(lean_dir) * lean_amt * frac * step_h * 1.4
		var nxt := pos + Vector3(dx, step_h, dz)
		var dir := nxt - pos
		var rad := lerpf(0.26, 0.13, frac)
		var seg_t := t * Transform3D(Basis(Dice.align_quat(Vector3.UP, dir)), (pos + nxt) * 0.5)
		batch.add_shape(&"cylinder", seg_t, Vector3.ZERO, Vector3(rad * 2.0, dir.length() * 1.08, rad * 2.0), trunk_c, Quaternion.IDENTITY, false)
		pos = nxt

	# Coconuts under crown
	for k in range(3):
		var ca := float(k) * TAU / 3.0 + lean_dir
		batch.add_shape(&"sphere", t, pos + Vector3(cos(ca) * 0.24, -0.22, sin(ca) * 0.24), Vector3(0.28, 0.30, 0.28), coco_c, Quaternion.IDENTITY, false)

	# 8 gracefully arching palm fronds!
	var fronds := 8
	for k in range(fronds):
		var ang := float(k) * TAU / float(fronds) + dice.rangef(-0.18, 0.18)
		var flen := dice.rangef(2.6, 3.8)
		var pitch0 := dice.rangef(0.22, 0.55)
		var fy := Quaternion(Vector3.UP, ang)
		var q1 := fy * Quaternion(Vector3.RIGHT, pitch0)
		var p1 := pos + q1 * Vector3(0.0, 0.0, flen * 0.32)
		batch.box(Vector3(-0.36, -0.04, -flen * 0.32), Vector3(0.36, 0.04, flen * 0.32), leaf_c, t * Transform3D(Basis(q1), p1), false)
		var q2 := fy * Quaternion(Vector3.RIGHT, pitch0 + 0.52)
		var p2 := pos + q1 * Vector3(0.0, 0.0, flen * 0.60) + q2 * Vector3(0.0, 0.0, flen * 0.26)
		batch.box(Vector3(-0.28, -0.03, -flen * 0.26), Vector3(0.28, 0.03, flen * 0.26), leaf_c, t * Transform3D(Basis(q2), p2), false)

static func build_karst_cliff(batch: MeshKit.MeshBatch, dice: Dice, t: Transform3D, width: float, depth: float, height: float) -> void:
	# Iconic El Nido jagged limestone crags draped in emerald tropical greenery
	var rock_c := _pc(dice.pick(KARST_ROCKS), Dice.Finish.PLASTER, 4)
	var rock_dark := _pc(0x3f4346, Dice.Finish.PLASTER, 4)
	var moss_c := _pc(dice.pick(PALM_GREENS), Dice.Finish.CLOTH, 1)
	var w := width * 0.5

	var peaks := maxi(int(width / 4.5), 2)
	for i in range(peaks):
		var px := lerpf(-w * 0.72, w * 0.72, (float(i) + 0.5) / float(peaks)) + dice.rangef(-0.8, 0.8)
		var pw := dice.rangef(2.6, 4.8)
		var pd := dice.rangef(depth * 0.55, depth)
		var ph := height * dice.rangef(0.68, 1.12)
		var pz := dice.rangef(0.0, depth * 0.35)
		var tilt := Quaternion(Vector3.BACK, dice.rangef(-0.12, 0.12))
		var pt := t * Transform3D(Basis(tilt), Vector3(px, 0.0, pz))
		batch.box(Vector3(-pw * 0.5, 0.0, 0.0), Vector3(pw * 0.5, ph, pd), rock_c if i % 2 == 0 else rock_dark, pt, false)
		batch.add_shape(&"wedge", pt, Vector3(0.0, ph + 1.8, pd * 0.45), Vector3(pw * 0.92, 4.2, pd * 0.85), rock_c, Quaternion(Vector3.UP, dice.rangef(-0.4, 0.4)), false)
		# Lush jungle canopy cap & mid-cliff foliage ledge
		batch.add_shape(&"sphere", pt, Vector3(0.0, ph + 0.8, pd * 0.35), Vector3(pw * 1.15, 3.2, pd * 0.9), moss_c, Quaternion.IDENTITY, false)
		if ph > 10.0:
			batch.add_shape(&"sphere", pt, Vector3(dice.rangef(-pw * 0.3, pw * 0.3), ph * 0.48, -0.3), Vector3(pw * 0.85, 2.2, 2.2), moss_c, Quaternion.IDENTITY, false)

static func build_tropical_forest(batch: MeshKit.MeshBatch, dice: Dice, t: Transform3D, width: float, depth: float) -> void:
	var w := width * 0.5
	var wood_c := _pc(0x6e4a2e, Dice.Finish.WOOD, 3)
	var rock_c := _pc(dice.pick(KARST_ROCKS), Dice.Finish.PLASTER, 4)

	# 2–3 lush jungle canopy trees + 1–2 curving coconut palms + boulders + tropical blooms
	var trees := dice.geti(2) + 2
	for _i in range(trees):
		var tx := dice.rangef(-w + 1.0, w - 1.0)
		var tz := dice.rangef(1.0, maxf(depth - 1.0, 2.5))
		var th := dice.rangef(5.0, 9.0)
		var csz := dice.rangef(3.8, 6.2)
		var leaf_c := _pc(dice.pick(PALM_GREENS), Dice.Finish.CLOTH, 1)
		batch.box(Vector3(tx - 0.24, 0.0, tz - 0.24), Vector3(tx + 0.24, th, tz + 0.24), wood_c, t, false)
		batch.add_shape(&"sphere", t, Vector3(tx, th + csz * 0.12, tz), Vector3(csz, csz * 0.72, csz), leaf_c, Quaternion.IDENTITY, false)
		batch.add_shape(&"sphere", t, Vector3(tx + csz * 0.25, th - 0.3, tz - csz * 0.18), Vector3(csz * 0.72, csz * 0.58, csz * 0.72), _pc(dice.pick(PALM_GREENS), Dice.Finish.CLOTH, 1), Quaternion.IDENTITY, false)

	if dice.chance(0.75):
		var px := dice.rangef(-w * 0.65, w * 0.65)
		build_palm_tree(batch, dice, t * Transform3D(Basis.IDENTITY, Vector3(px, 0.0, dice.rangef(0.4, 2.4))))

	# Mossy boulder + bright bougainvillea / hibiscus bush
	if dice.chance(0.6):
		var rx := dice.rangef(-w * 0.7, w * 0.7)
		batch.add_shape(&"sphere", t, Vector3(rx, 0.65, 0.9), Vector3(dice.rangef(1.4, 2.6), dice.rangef(1.1, 1.8), dice.rangef(1.3, 2.2)), rock_c, Quaternion.IDENTITY, false)
	if dice.chance(0.5):
		var fx := dice.rangef(-w * 0.7, w * 0.7)
		batch.add_shape(&"sphere", t, Vector3(fx, 0.85, 0.6), Vector3(1.5, 1.2, 1.4), _pc(dice.pick([0xff4f8b, 0xff8a2a, 0xffe042]), Dice.Finish.CLOTH, 1), Quaternion.IDENTITY, false)

static func build_coastal_building(batch: MeshKit.MeshBatch, seg_node: Node3D, wall_body: StaticBody3D, dice: Dice, t: Transform3D, width: float, depth: float, mid: float, side: int, sign_font: Font) -> GameRules.Doorway:
	# Charming La Union / El Nido bamboo & nipa surf shack, dive shop, or beachfront cafe
	var w := minf(width * 0.5 - 0.2, 4.0)
	var bamboo := _pc(dice.pick([0xc49a5a, 0xb28748, 0x9e733b]), Dice.Finish.WOOD, 2)
	var dark_wood := _pc(0x6d4a2a, Dice.Finish.WOOD, 3)
	var thatch := _pc(dice.pick([0xc8a464, 0xb8904e, 0xd4b270]), Dice.Finish.CLOTH, 3)
	var plaster := _pc(dice.pick([0xf6efe0, 0xa8e0dc, 0xffe0a8, 0xffcbb8]), Dice.Finish.PLASTER, 2)
	var string_light := _glow(0xffe99c, 1)
	var wall_h := 3.1

	# Elevated timber deck + open-air bamboo hut + StaticBody3D collider
	batch.box(Vector3(-w - 0.2, 0.0, -0.8), Vector3(w + 0.2, 0.35, depth), dark_wood, t, true)
	batch.box(Vector3(-w, 0.35, 0.2), Vector3(w, wall_h, depth), plaster if dice.chance(0.45) else bamboo, t, true)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(w * 2.0, wall_h + 1.8, depth)
	cs.shape = bs
	cs.transform = t * Transform3D(Basis.IDENTITY, Vector3(0.0, (wall_h + 1.8) * 0.5, depth * 0.5))
	wall_body.add_child(cs)

	# Bamboo veranda posts & counter
	var door_x := dice.rangef(-w * 0.45, w * 0.45)
	var door_w := 1.4
	for px in [-w + 0.12, 0.0, w - 0.12]:
		batch.add_shape(&"cylinder", t, Vector3(px, wall_h * 0.5 + 0.2, -0.65), Vector3(0.18, wall_h, 0.18), bamboo, Quaternion.IDENTITY, true)
	batch.box(Vector3(door_x - door_w * 0.5, 0.35, 0.15), Vector3(door_x + door_w * 0.5, 2.55, 0.55), _pc(0x201818, Dice.Finish.PLASTIC, 1), t, false)

	# Steep tropical pitched nipa/cogon thatched roof!
	var r_over := w + 0.75
	var r_front := -1.35
	var r_back := depth + 0.65
	var r_mid := (r_front + r_back) * 0.5
	var r_span := (r_back - r_front) * 0.5
	var front_t := t * Transform3D(Basis(Vector3.RIGHT, -0.44), Vector3(0.0, wall_h + 0.65, r_mid - r_span * 0.42))
	batch.box(Vector3(-r_over, -0.14, -r_span * 0.58), Vector3(r_over, 0.14, r_span * 0.58), thatch, front_t, true)
	var back_t := t * Transform3D(Basis(Vector3.RIGHT, 0.44), Vector3(0.0, wall_h + 0.65, r_mid + r_span * 0.42))
	batch.box(Vector3(-r_over, -0.14, -r_span * 0.58), Vector3(r_over, 0.14, r_span * 0.58), thatch, back_t, true)
	# Ridge pole
	batch.add_shape(&"cylinder", t, Vector3(0.0, wall_h + 1.48, r_mid), Vector3(0.24, r_over * 2.05, 0.24), bamboo, _across(), true)

	# Warm glowing festival string lights along the eaves (gorgeous at sunset/night!)
	for k in range(5):
		var lx := lerpf(-w + 0.3, w - 0.3, float(k) / 4.0)
		batch.add_shape(&"sphere", t, Vector3(lx, wall_h - 0.18, -0.78), Vector3(0.18, 0.18, 0.18), string_light, Quaternion.IDENTITY, false)

	# Leaning colorful surfboards outside the shack!
	for k in range(2):
		var sx := (-w + 0.55 + float(k) * 0.52) if door_x >= 0.0 else (w - 0.55 - float(k) * 0.52)
		var bc := _pc(dice.pick(BOARD_COLORS), Dice.Finish.PAINT, 1)
		var bt := t * Transform3D(Basis(Quaternion(Vector3.RIGHT, 0.18) * Quaternion(Vector3.UP, dice.rangef(-0.2, 0.2))), Vector3(sx, 1.25, -0.42))
		batch.box(Vector3(-0.22, -0.95, -0.04), Vector3(0.22, 0.95, 0.04), bc, bt, true)

	# Hand-painted driftwood signboard
	var shop_name: String = dice.pick(COASTAL_SHOPS)
	var bw := minf(w * 2.0 - 0.4, 4.4)
	batch.box(Vector3(-bw * 0.5, wall_h + 0.15, -1.15), Vector3(bw * 0.5, wall_h + 0.78, -0.98), _pc(dice.pick([0xffe066, 0x9ef0f0, 0xffffff, 0xffbe76]), Dice.Finish.WOOD, 2), t, true)
	var lbl := Label3D.new()
	lbl.text = shop_name
	lbl.font = sign_font
	lbl.font_size = 42
	lbl.modulate = Color(0.10, 0.08, 0.12)
	lbl.outline_size = 0
	lbl.pixel_size = 0.0066
	lbl.transform = t * Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, wall_h + 0.46, -1.18))
	seg_node.add_child(lbl)

	# Flanking palm tree beside the shack
	if dice.chance(0.7):
		var ps := 1.0 if dice.chance(0.5) else -1.0
		build_palm_tree(batch, dice, t * Transform3D(Basis.IDENTITY, Vector3(ps * (w + 0.8), 0.0, 1.2)), dice.rangef(7.5, 11.0))

	var door_world := t * Vector3(door_x, 0.0, -0.25)
	var door_facing := (t.basis * Vector3(0, 0, -1)).normalized()
	return GameRules.Doorway.new(mid, side, door_world, Vector3(door_facing.x, 0.0, door_facing.z).normalized(), door_w, shop_name)

static func build_bangka_boat(batch: MeshKit.MeshBatch, dice: Dice, t: Transform3D) -> void:
	# Iconic Philippine bangka outrigger boat moored in the turquoise El Nido lagoon
	var hull_c := _pc(dice.pick([0xf4f0e6, 0x1e88e5, 0xe53935, 0xffb300]), Dice.Finish.PAINT, 2)
	var trim_c := _pc(dice.pick(BOARD_COLORS), Dice.Finish.PAINT, 1)
	var bamboo := _pc(0xb88c4a, Dice.Finish.WOOD, 2)
	var canopy := _pc(dice.pick([0x1565c0, 0x2e7d32, 0xf4f4f0]), Dice.Finish.CLOTH, 2)

	batch.box(Vector3(-0.65, 0.0, -3.2), Vector3(0.65, 0.65, 3.2), hull_c, t, false)
	batch.box(Vector3(-0.68, 0.42, -3.1), Vector3(0.68, 0.56, 3.1), trim_c, t, false)
	batch.add_shape(&"wedge", t, Vector3(0.0, 0.36, 4.1), Vector3(1.2, 0.72, 1.85), hull_c, Quaternion(Vector3.RIGHT, PI * 0.5), false)
	# Twin bamboo outriggers (katig)
	for oz in [-1.6, 1.4]:
		batch.box(Vector3(-3.0, 0.45, oz - 0.06), Vector3(3.0, 0.57, oz + 0.06), bamboo, t, false)
	for ox in [-2.95, 2.95]:
		batch.box(Vector3(ox - 0.09, 0.05, -2.8), Vector3(ox + 0.09, 0.22, 2.8), bamboo, t, false)
	# Sunshade canopy
	batch.box(Vector3(-0.78, 1.72, -1.8), Vector3(0.78, 1.82, 1.4), canopy, t, false)
	for px in [-0.62, 0.62]:
		for pz in [-1.6, 1.2]:
			batch.box(Vector3(px - 0.04, 0.65, pz - 0.04), Vector3(px + 0.04, 1.72, pz + 0.04), bamboo, t, false)

static func random_coastal_prop(dice: Dice) -> Vendors.PropDesign:
	if _coastal_props.is_empty():
		for i in range(6):
			_coastal_props.append(build_coastal_prop(Dice.new(8200 + i * 17)))
	return dice.pick(_coastal_props)

static func build_coastal_prop(dice: Dice) -> Vendors.PropDesign:
	var bp := MeshKit.Blueprint.new()
	var kind := dice.geti(3)
	if kind == 0:
		# Colorful surfboard rack
		var frame := MeshKit.Parts.new()
		var wood := _pc(0xa0703e, Dice.Finish.WOOD, 2)
		frame.box(Vector3(0, 0.06, 0), Vector3(1.4, 0.12, 0.6), wood)
		frame.box(Vector3(0, 0.95, -0.22), Vector3(1.4, 0.10, 0.10), wood)
		for sx in [-0.65, 0.65]:
			frame.box(Vector3(sx, 0.55, -0.22), Vector3(0.10, 1.1, 0.10), wood)
		bp.add(&"rack", frame, Vector3.ZERO, Quaternion.IDENTITY, 1.2)
		for k in range(3):
			var sb := MeshKit.Parts.new()
			sb.box(Vector3(0, 0.92, 0), Vector3(0.36, 1.84, 0.07), _pc(dice.pick(BOARD_COLORS), Dice.Finish.PAINT, 1), Quaternion(Vector3.RIGHT, -0.14))
			bp.add(&"board", sb, Vector3(-0.42 + float(k) * 0.42, 0.12, 0.05), Quaternion.IDENTITY, 0.4)
		return Vendors.PropDesign.new(&"surf_rack", bp)
	elif kind == 1:
		# Bamboo buko coconut table
		var tbl := MeshKit.Parts.new()
		var wood := _pc(0xb28246, Dice.Finish.WOOD, 3)
		tbl.box(Vector3(0, 0.78, 0), Vector3(1.3, 0.10, 0.75), wood)
		for sx in [-0.55, 0.55]:
			for sz in [-0.28, 0.28]:
				tbl.box(Vector3(sx, 0.39, sz), Vector3(0.09, 0.78, 0.09), wood)
		bp.add(&"table", tbl, Vector3.ZERO, Quaternion.IDENTITY, 1.2)
		var nuts := MeshKit.Parts.new()
		for k in range(5):
			nuts.sphere(Vector3(-0.4 + float(k % 3) * 0.38, 0.14 + float(k / 3) * 0.20, -0.12 + float(k / 3) * 0.24), Vector3(0.26, 0.26, 0.26), _pc(0x4ea832, Dice.Finish.CLOTH, 1))
		bp.add(&"buko", nuts, Vector3(0, 0.84, 0), Quaternion.IDENTITY, 0.5)
		return Vendors.PropDesign.new(&"buko_table", bp)
	else:
		# Woven beach umbrella
		var umb := MeshKit.Parts.new()
		umb.cylinder(Vector3(0, 1.1, 0), Vector3(0.08, 2.2, 0.08), _pc(0x986838, Dice.Finish.WOOD, 2))
		umb.cylinder(Vector3(0, 2.15, 0), Vector3(2.2, 0.24, 2.2), _pc(dice.pick([0xd4b068, 0x22b8cf, 0xff7b42]), Dice.Finish.CLOTH, 2))
		bp.add(&"umbrella", umb, Vector3.ZERO, Quaternion.IDENTITY, 0.9)
		return Vendors.PropDesign.new(&"beach_umbrella", bp)
