class_name StreetBuilder
extends RefCounted

# Procedural 40 m Philippine street segments: asphalt with road shader, chipped
# yellow/black curbs, sidewalks, colorful 1-3 storey shopfronts with awnings,
# shutters, balconies, laundry, roof tanks, power poles & sagging spaghetti wires,
# hinterland skyline blocks, and StaticBody3D wall colliders.

const SEG_LENGTH := 40.0
const HOME_SEED := 20261
const YARD_S := 52.0
const YARD_LOT := 17.0
const YARD_SIDE := 1
const CRASH_S := 150.0
const HOME_SEGMENTS := int(Road.HOME_LENGTH / SEG_LENGTH)

const WALLS := [0xf2c4a8, 0xa8dcc8, 0xf5e08a, 0xb9c8f0, 0xf0b4c8, 0xe9e2d0, 0xc8e6a0, 0xf7cf9a, 0x9fd6e6, 0xd9b8e8, 0xffffff, 0xe0d0b0]
const TRIM := [0x2f6f9f, 0x8a2c2c, 0x2f7a4a, 0x6b4a8a, 0xd06a1a, 0x1c1c1c, 0xb03060]
const SHOPS := [
	"SARI-SARI", "VULCANIZING", "LOAD NA DITO", "BIGASAN", "FOTOCOPY", "CARINDERIA",
	"BARBERSHOP", "LAUNDRY", "PHARMACY", "INTERNET CAFE", "BAKERY", "HARDWARE",
	"TAILOR", "WATER REFILL", "LECHON", "KARAOKE"
]
const BOARDS := [0xffe14d, 0xffffff, 0x9fe0ff, 0xffd6e8, 0xb8f08a, 0xffb36b]
const GOODS := [0xff3b30, 0xffcc00, 0x34c759, 0x007aff, 0xff9500, 0xaf52de, 0xffffff]
const LAUNDRY := [0xff5e7e, 0x5ec8ff, 0xffe066, 0xffffff, 0x7be07b, 0xc58cff]
const TARPS := [0x1e88e5, 0xe53935, 0x43a047, 0xfb8c00]
const LEAVES := [0x3fa34d, 0x2e7d32, 0x7cc242]
const WOODS := [0x8a5a3a, 0x75492c, 0x9c6b45, 0x6e4a33]
const PIPES := [0xe07a2a, 0x8d9196, 0xf2f2ec]
const LPG := [0xd03030, 0x2f6fd0, 0xe8e8e0]

class SegmentData:
	var index: int
	var node: Node3D
	var doorways: Array[GameRules.Doorway] = []
	var spots: Array[GameRules.Spot] = []
	var intersections: Array[Dictionary] = []
	var lot_from: float = -1e9
	var lot_to: float = -1e9
	var lot_side: int = 0

	func start_s() -> float:
		return float(index) * SEG_LENGTH

	func release() -> void:
		if is_instance_valid(node):
			node.queue_free()
		node = null


var road: Road
var parent_node: Node3D
var seed_val: int
var location: GameRules.Location = GameRules.Location.BARANGAY
var _homes: Array[Dictionary] = []
var _sign_font: Font

# Precomputed Paint codes
var C_CONCRETE: Color
var C_CURB_Y: Color
var C_CURB_K: Color
var C_CURB_RAW: Color
var C_GUTTER: Color
var C_JOINT: Color
var C_DARK: Color
var C_GALV: Color
var C_RUSTY: Color
var C_POLE: Color
var C_WIRE: Color
var C_TANK: Color
var C_STEEL: Color
var C_GLASS: Color
var C_LOUVRE: Color
var C_SOOT: Color
var C_AIRCON: Color
var C_TARP_W: Color
var C_BACKLOT: Color
var C_TUBE: Color
var C_ALU: Color
var C_STAIN: Color
var C_METER: Color
var C_POT: Color
var C_TYRE: Color
var C_TRIM_RED: Color
var C_HBLOCK: Color
var C_COL0: Color
var C_COL1: Color
var C_GRILLS: Array[Color] = []

func _init(r: Road, parent: Node3D, p_seed: int, p_location: GameRules.Location = GameRules.Location.BARANGAY) -> void:
	road = r
	parent_node = parent
	seed_val = p_seed
	location = p_location
	_sign_font = load("res://assets/fonts/Anton-Regular.ttf")
	C_CONCRETE = Dice.paint_code(0xc9c1b4, Dice.Finish.PLASTER, 3)
	C_CURB_Y = Dice.paint_code(0xf2d23c, Dice.Finish.PAINT, 4)
	C_CURB_K = Dice.paint_code(0x2c2a2a, Dice.Finish.PAINT, 4)
	C_CURB_RAW = Dice.paint_code(0xa49d92, Dice.Finish.PLASTER, 4)
	C_GUTTER = Dice.paint_code(0x6e6a62, Dice.Finish.PLASTER, 4)
	C_JOINT = Dice.paint_code(0x8f887c, Dice.Finish.PLASTER, 3)
	C_DARK = Dice.paint_code(0x2a2228, Dice.Finish.PLASTIC, 1)
	C_GALV = Dice.paint_code(0xa9b2b8, Dice.Finish.METAL, 3)
	C_RUSTY = Dice.paint_code(0x9c6a4a, Dice.Finish.METAL, 4)
	C_POLE = Dice.paint_code(0xa8a39a, Dice.Finish.PLASTER, 4)
	C_WIRE = Dice.paint_code(0x15151a, Dice.Finish.PLASTIC, 0)
	C_TANK = Dice.paint_code(0x2f6fd0, Dice.Finish.PLASTIC, 2)
	C_STEEL = Dice.paint_code(0xd4dade, Dice.Finish.CHROME, 2)
	C_GLASS = Dice.paint_code(0x86b9cc, Dice.Finish.GLASS, 1)
	C_LOUVRE = Dice.paint_code(0xbfe0e6, Dice.Finish.GLASS, 2)
	C_SOOT = Dice.paint_code(0x77706a, Dice.Finish.PLASTER, 4)
	C_AIRCON = Dice.paint_code(0xe8e8e0, Dice.Finish.PLASTIC, 3)
	C_TARP_W = Dice.paint_code(0xf6f4ee, Dice.Finish.CLOTH, 2)
	C_BACKLOT = Dice.paint_code(0xb5ab98, Dice.Finish.PLASTER, 3)
	C_TUBE = Dice.paint_code(0xfffdf0, Dice.Finish.GLOW, 1)
	C_ALU = Dice.paint_code(0xc9cdd1, Dice.Finish.METAL, 2)
	C_STAIN = Dice.paint_code(0x564b42, Dice.Finish.PLASTER, 4)
	C_METER = Dice.paint_code(0x9aa3a8, Dice.Finish.METAL, 3)
	C_POT = Dice.paint_code(0xb5562f, Dice.Finish.PLASTER, 3)
	C_TYRE = Dice.paint_code(0x2a2a2a, Dice.Finish.PLASTIC, 3)
	C_TRIM_RED = Dice.paint_code(0xd83a2a, Dice.Finish.PAINT, 2)
	C_HBLOCK = Dice.paint_code(0x8e8a84, Dice.Finish.PLASTER, 4)
	C_COL0 = Dice.paint_code(0xe8e2d6, Dice.Finish.PLASTER, 3)
	C_COL1 = Dice.paint_code(0xcfc6b8, Dice.Finish.PLASTER, 3)
	for gh in [0x1c1c1c, 0xf4f4f0, 0x2f7a4a, 0x8a2c2c, 0x2f6f9f]:
		C_GRILLS.append(Dice.paint_code(gh, Dice.Finish.PAINT, 3))

func add_home(start_s: float) -> void:
	var first := int(round(start_s / SEG_LENGTH))
	_homes = _homes.filter(func(h): return int(h["first"]) + HOME_SEGMENTS <= first)
	_homes.append({"first": first, "start": start_s})

func _in_yard_gap(from_s: float, to_s: float, side: int) -> bool:
	if side != YARD_SIDE:
		return false
	for h in _homes:
		var st: float = h["start"]
		var g0 := st + YARD_S - YARD_LOT
		var g1 := st + YARD_S + YARD_LOT
		if from_s < g1 and to_s > g0:
			return true
	return false

func _frame(s: float, lateral: float) -> Transform3D:
	var sample := road.at(s)
	var p := road.point(s, lateral)
	return Transform3D(Basis(Vector3.UP, sample.heading), p)

func _has_intersection(index: int, s0: float) -> bool:
	if not GameRules.location_has_intersections(location):
		return false
	if index < 4 or index % 3 != 1:
		return false
	var is_s := s0 + SEG_LENGTH * 0.5
	if absf(is_s - CRASH_S) < 28.0:
		return false
	if _in_yard_gap(is_s - 20.0, is_s + 20.0, YARD_SIDE):
		return false
	return true

func _in_intersection(from_s: float, to_s: float, is_s: float) -> bool:
	if is_s < 0.0:
		return false
	return from_s < is_s + 9.0 and to_s > is_s - 9.0

func build(index: int) -> SegmentData:
	var seg := SegmentData.new()
	seg.index = index
	var s0 := seg.start_s()
	var s1 := s0 + SEG_LENGTH

	var seg_seed := (seed_val * 7919 + index) & 0x7FFFFFFF
	for h in _homes:
		var first: int = h["first"]
		if index >= first and index < first + HOME_SEGMENTS:
			seg_seed = (HOME_SEED * 7919 + (index - first)) & 0x7FFFFFFF
			seg.lot_from = float(h["start"]) + YARD_S - YARD_LOT
			seg.lot_to = float(h["start"]) + YARD_S + YARD_LOT
			seg.lot_side = YARD_SIDE
			break

	var dice := Dice.new(seg_seed)
	var batch := MeshKit.MeshBatch.new()
	var node := Node3D.new()
	node.name = "Seg_%d" % index
	parent_node.add_child(node)
	seg.node = node

	var wall_body := StaticBody3D.new()
	wall_body.collision_layer = Dice.Layers.WORLD
	wall_body.collision_mask = Dice.Layers.ALL
	node.add_child(wall_body)

	var is_s := (s0 + SEG_LENGTH * 0.5) if _has_intersection(index, s0) else -1.0

	_build_surface(batch, s0, s1, is_s)
	if is_s >= 0.0:
		_build_intersection_details(batch, seg, node, dice, is_s)
	for side in [1, -1]:
		_build_frontage(batch, seg, node, wall_body, dice, side, s0, s1, is_s)
	_build_poles(batch, dice, s0, s1, is_s)
	_build_backlot(batch, s0, s1, is_s)
	_build_hinterland(batch, index, s0, s1, is_s)

	var mi := MeshInstance3D.new()
	mi.mesh = batch.build_mesh()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	node.add_child(mi)
	return seg

func _build_intersection_details(batch: MeshKit.MeshBatch, seg: SegmentData, node: Node3D, dice: Dice, is_s: float) -> void:
	var hw := road.half_width(is_s)
	var xf := _frame(is_s, 0.0)
	var asphalt := Dice.paint_code(0x454750, Dice.Finish.PLASTER, 1)
	var stripe_w := Dice.paint_code(0xf4f5f6, Dice.Finish.PAINT, 0)
	var yellow_l := Dice.paint_code(0xf5c418, Dice.Finish.PAINT, 0)
	# Cross-street dark asphalt extending +-42m across both sides
	batch.box(Vector3(-hw - 38.0, -0.02, -6.2), Vector3(-hw - 0.05, 0.015, 6.2), asphalt, xf, false)
	batch.box(Vector3(hw + 0.05, -0.02, -6.2), Vector3(hw + 38.0, 0.015, 6.2), asphalt, xf, false)
	# Center yellow line on cross-street approaches
	batch.box(Vector3(-hw - 36.0, 0.02, -0.14), Vector3(-hw - 2.0, 0.03, 0.14), yellow_l, xf, false)
	batch.box(Vector3(hw + 2.0, 0.02, -0.14), Vector3(hw + 36.0, 0.03, 0.14), yellow_l, xf, false)
	# Crisp white zebra crosswalk stripes on approach & exit of main avenue
	for z_off in [-7.6, 7.6]:
		var x := -hw + 0.7
		while x < hw - 0.7:
			batch.box(Vector3(x, 0.018, z_off - 1.25), Vector3(x + 0.58, 0.032, z_off + 1.25), stripe_w, xf, false)
			x += 1.25
	# Stop line before approach crosswalk
	batch.box(Vector3(-hw + 0.3, 0.018, -9.5), Vector3(-0.3, 0.032, -9.15), stripe_w, xf, false)

	# Overhead traffic signal gantry positioned right above the approach stop line
	var g_xf := _frame(is_s - 6.8, 0.0)
	var gantry := LocationModels.build_traffic_gantry(node, g_xf, hw)
	seg.intersections.append({
		"s": is_s,
		"gantry": gantry,
		"phase": dice.rangef(0.0, 12.0),
		"dir": dice.sign_i(),
	})

func _build_surface(batch: MeshKit.MeshBatch, s0: float, s1: float, is_s: float = -1.0) -> void:
	var dice := Dice.new((seed_val * 31337 + int(s0)) & 0x7FFFFFFF)
	var step := 2.0
	var s := s0
	var sw_col := C_CONCRETE
	if location == GameRules.Location.MAKATI:
		sw_col = Dice.paint_code(0xd9dde2, Dice.Finish.PLASTER, 1)
	elif location == GameRules.Location.COASTAL:
		sw_col = Dice.paint_code(0xe6d4a8, Dice.Finish.PLASTER, 2)
	var makati_curb := Dice.paint_code(0xb8bec6, Dice.Finish.PLASTER, 1)
	var coastal_curb := Dice.paint_code(0x9a7448, Dice.Finish.WOOD, 3)

	while s < s1 - 1e-4:
		var a := s
		var b := minf(s + step, s1)
		var mid := (a + b) * 0.5
		var hwa := road.half_width(a)
		var hwb := road.half_width(b)
		_quad_strip(batch.road, a, b, -hwa, hwa, -hwb, hwb, 0.0, Color.WHITE, true)
		var in_cross := is_s >= 0.0 and mid > is_s - 6.2 and mid < is_s + 6.2
		for side in [1, -1]:
			if in_cross:
				continue
			_quad_strip(batch.toon, a, b, side * (hwa - 0.35), side * hwa, side * (hwb - 0.35), side * hwb, 0.005, C_GUTTER, false)
			var oa := hwa + Road.SIDEWALK + 0.4
			var ob := hwb + Road.SIDEWALK + 0.4
			var side_c := sw_col
			if location == GameRules.Location.COASTAL and side > 0:
				side_c = Dice.paint_code(0x6c9c4c, Dice.Finish.CLOTH, 2) # lush grass verge on forest side
			_quad_strip(batch.toon, a, b, side * (hwa + 0.22), side * oa, side * (hwb + 0.22), side * ob, 0.16, side_c, false)
			if location != GameRules.Location.COASTAL:
				_quad_strip(batch.toon, a, a + 0.05, side * (hwa + 0.22), side * oa, side * (hwa + 0.22), side * oa, 0.163, C_JOINT, false)
			var curb_xf := _frame(mid, side * (road.half_width(mid) + 0.11))
			if location == GameRules.Location.MAKATI:
				var ccol := makati_curb if (int(floor(mid / 2.0)) % 2 == 0) else C_CURB_Y
				batch.box(Vector3(-0.11, 0.0, -(b - a) * 0.5), Vector3(0.11, 0.17, (b - a) * 0.5), ccol, curb_xf, false)
			elif location == GameRules.Location.COASTAL:
				batch.box(Vector3(-0.10, 0.0, -(b - a) * 0.5), Vector3(0.10, 0.14, (b - a) * 0.5), coastal_curb, curb_xf, false)
			else:
				var curb_c := C_CURB_Y if (int(floor(mid / 2.0)) % 2 == 0) else C_CURB_K
				batch.box(Vector3(-0.11, 0.0, -(b - a) * 0.5), Vector3(0.11, 0.17, (b - a) * 0.5), curb_c, curb_xf, false)
				if dice.chance(0.4):
					var z0 := dice.rangef(-0.7, 0.5)
					batch.box(Vector3(-0.115, 0.08, z0), Vector3(0.115, 0.175, z0 + 0.22), C_CURB_RAW, curb_xf, false)
		s += step

func _quad_strip(buf: MeshKit.MeshBuf, sa: float, sb: float, la0: float, la1: float, lb0: float, lb1: float, h: float, col: Color, road_uv: bool) -> void:
	var p0 := road.point(sa, la0, h)
	var p1 := road.point(sa, la1, h)
	var p2 := road.point(sb, lb1, h)
	var p3 := road.point(sb, lb0, h)
	# Order clockwise from above so +Y normal faces camera in Godot
	var corners: Array[Vector3]
	var lats: Array[float]
	var dists: Array[float]
	if la0 < la1:
		corners = [p1, p2, p3, p0]
		lats = [la1, lb1, lb0, la0]
		dists = [sa, sb, sb, sa]
	else:
		corners = [p0, p3, p2, p1]
		lats = [la0, lb0, lb1, la1]
		dists = [sa, sb, sb, sa]
	var base := buf.verts.size()
	for k in range(4):
		var c := corners[k]
		var uv := Vector2(lats[k], dists[k]) if road_uv else Vector2(c.x * 0.5, c.z * 0.5)
		buf.add_vertex(c, Vector3.UP, uv, col)
	buf.add_tri(base, base + 1, base + 2)
	buf.add_tri(base, base + 2, base + 3)

func _build_backlot(batch: MeshKit.MeshBatch, s0: float, s1: float, is_s: float = -1.0) -> void:
	var s := s0
	var grass_c := Dice.paint_code(0x4a8a3e, Dice.Finish.CLOTH, 2)
	var sand_c := Dice.paint_code(0xf0dca8, Dice.Finish.PLASTER, 2)
	var foam_c := Dice.paint_code(0xf2fafc, Dice.Finish.CLOTH, 1)
	var shallow_c := Dice.paint_code(0x2cd4cc, Dice.Finish.GLASS, 0)
	var deep_c := Dice.paint_code(0x0d7da8, Dice.Finish.GLASS, 0)
	var makati_lot := Dice.paint_code(0x9ea5ae, Dice.Finish.PLASTER, 1)

	while s < s1 - 1e-4:
		var a := s
		var b := minf(s + 5.0, s1)
		var mid := (a + b) * 0.5
		for side in [1, -1]:
			if _in_yard_gap(a, b, side):
				continue
			if is_s >= 0.0 and mid > is_s - 6.5 and mid < is_s + 6.5:
				continue
			var ina := road.half_width(a) + Road.SIDEWALK + 0.4
			var inb := road.half_width(b) + Road.SIDEWALK + 0.4
			var reach_a := _reach(a, side, ina)
			var reach_b := _reach(b, side, inb)
			if location == GameRules.Location.COASTAL and side < 0:
				# Ocean side (El Nido / La Union): sandy beach -> white foam -> turquoise lagoon -> deep sea!
				var sand_a := ina + minf(11.0, reach_a)
				var sand_b := inb + minf(11.0, reach_b)
				var foam_a := ina + minf(13.2, reach_a)
				var foam_b := inb + minf(13.2, reach_b)
				var shal_a := ina + minf(26.0, reach_a)
				var shal_b := inb + minf(26.0, reach_b)
				var deep_a := ina + maxf(reach_a, 44.0)
				var deep_b := inb + maxf(reach_b, 44.0)
				_quad_strip(batch.toon, a, b, side * ina, side * sand_a, side * inb, side * sand_b, -0.05, sand_c, false)
				_quad_strip(batch.toon, a, b, side * sand_a, side * foam_a, side * sand_b, side * foam_b, -0.18, foam_c, false)
				_quad_strip(batch.toon, a, b, side * foam_a, side * shal_a, side * foam_b, side * shal_b, -0.22, shallow_c, false)
				_quad_strip(batch.toon, a, b, side * shal_a, side * deep_a, side * shal_b, side * deep_b, -0.24, deep_c, false)
			else:
				var outa := ina + reach_a
				var outb := inb + reach_b
				var lot_c := grass_c if location == GameRules.Location.COASTAL else (makati_lot if location == GameRules.Location.MAKATI else C_BACKLOT)
				_quad_strip(batch.toon, a, b, side * ina, side * outa, side * inb, side * outb, -0.05, lot_c, false)
		s += 5.0

func _reach(s: float, side: int, inner: float) -> float:
	var k := road.at(s).curvature
	if k * float(side) <= 0.0:
		return 48.0
	return clampf(minf(48.0, 0.95 / absf(k) - inner), 0.0, 48.0)

func _build_hinterland(batch: MeshKit.MeshBatch, index: int, s0: float, s1: float, is_s: float = -1.0) -> void:
	var dice := Dice.new((seed_val * 104729 + index * 7703 + 4241) & 0x7FFFFFFF)
	if location == GameRules.Location.MAKATI:
		var rows := [[15.0, 10.0], [29.0, 12.0]]
		for side in [1, -1]:
			for r_idx in range(rows.size()):
				var row: Array = rows[r_idx]
				var s := s0 + dice.rangef(0.0, 5.0)
				while s < s1 - 4.0:
					var width := minf(dice.rangef(9.0, 15.0), s1 - s)
					var mid := s + width * 0.5
					var back: float = float(row[0]) + dice.rangef(0.0, 3.0)
					var depth: float = float(row[1])
					s += width + dice.rangef(2.0, 5.0)
					if width < 5.0 or _in_yard_gap(mid - width * 0.5 - 6.0, mid + width * 0.5 + 6.0, side):
						continue
					if _in_intersection(mid - width * 0.5, mid + width * 0.5, is_s):
						continue
					var setback := road.half_width(mid) + Road.SIDEWALK + 0.4
					var t := _frame(mid, side * (setback + back)) * Transform3D(Basis(Vector3.UP, PI * 0.5 if side > 0 else -PI * 0.5), Vector3.ZERO)
					LocationModels.build_bgc_hinterland_tower(batch, dice, t, width, depth)
		return

	if location == GameRules.Location.COASTAL:
		# Inland (+1): lush tropical forest wall + dramatic El Nido limestone karst cliffs!
		var s := s0 + dice.rangef(0.0, 3.0)
		while s < s1 - 4.0:
			var width := minf(dice.rangef(9.0, 15.0), s1 - s)
			var mid := s + width * 0.5
			s += width + dice.rangef(0.5, 2.5)
			if not _in_yard_gap(mid - width * 0.5 - 6.0, mid + width * 0.5 + 6.0, 1):
				var sb := road.half_width(mid) + Road.SIDEWALK + 0.4
				var ft := _frame(mid, sb + 10.0) * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO)
				LocationModels.build_tropical_forest(batch, dice, ft, width, 9.0)
				var kt := _frame(mid, sb + 22.0) * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO)
				LocationModels.build_karst_cliff(batch, dice, kt, width + 3.0, 13.0, dice.rangef(16.0, 30.0))
		# Ocean side (-1): floating Philippine bangka boats & distant El Nido karst sea stacks!
		if dice.chance(0.7):
			var bs := s0 + dice.rangef(8.0, 32.0)
			var sb := road.half_width(bs) + Road.SIDEWALK + 0.4
			var bt := _frame(bs, -(sb + dice.rangef(18.0, 27.0))) * Transform3D(Basis(Vector3.UP, dice.rangef(-0.4, 0.4)), Vector3(0, -0.2, 0))
			LocationModels.build_bangka_boat(batch, dice, bt)
		if dice.chance(0.55):
			var ks := s0 + dice.rangef(6.0, 34.0)
			var sb := road.half_width(ks) + Road.SIDEWALK + 0.4
			var kt := _frame(ks, -(sb + dice.rangef(34.0, 44.0))) * Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(0, -0.3, 0))
			LocationModels.build_karst_cliff(batch, dice, kt, dice.rangef(10.0, 16.0), 10.0, dice.rangef(14.0, 26.0))
		return

	var rows := [[13.0, 6.0, 2, 4], [23.0, 6.5, 3, 5]]
	for side in [1, -1]:
		for r_idx in range(rows.size()):
			var row: Array = rows[r_idx]
			var s := s0 + dice.rangef(0.0, 4.0)
			while s < s1 - 3.0:
				var width := minf(dice.rangef(6.0, 10.5), s1 - s)
				var mid := s + width * 0.5
				var back: float = row[0] + dice.rangef(0.0, 2.0)
				var depth: float = row[1]
				var roll := dice.next_float()
				s += width + (dice.rangef(1.0, 3.0) if dice.chance(0.18) else 0.4)
				if width < 3.0 or roll < 0.12:
					continue
				if _in_yard_gap(mid - width * 0.5 - 6.0, mid + width * 0.5 + 6.0, side):
					continue
				var setback := road.half_width(mid) + Road.SIDEWALK + 0.4
				var t := _frame(mid, side * (setback + back)) * Transform3D(Basis(Vector3.UP, PI * 0.5 if side > 0 else -PI * 0.5), Vector3.ZERO)
				var w := width * 0.5 - 0.1
				if r_idx == 0 and roll < 0.24:
					var h := dice.rangef(4.5, 7.0)
					var sz := dice.rangef(3.5, 5.0)
					batch.box(Vector3(-0.2, 0, depth * 0.5 - 0.2), Vector3(0.2, h, depth * 0.5 + 0.2), Dice.paint_code(dice.pick(WOODS), Dice.Finish.WOOD, 3), t, false)
					batch.add_shape(&"sphere", t, Vector3(0, h + sz * 0.15, depth * 0.5), Vector3(sz, sz * 0.75, sz), Dice.paint_code(dice.pick(LEAVES), Dice.Finish.CLOTH, 1), Quaternion.IDENTITY, false)
				else:
					var floors := int(row[2]) + dice.geti(int(row[3]) - int(row[2]) + 1)
					var h := float(floors) * 3.0
					var wc := Dice.paint_code(dice.pick(WALLS), Dice.Finish.PLASTER, 3)
					batch.box(Vector3(-w, 0, 0), Vector3(w, h, depth), wc, t, false)
					if dice.chance(0.5):
						batch.add_shape(&"cylinder", t, Vector3(0, h + 0.85, depth * 0.4), Vector3(1.1, 1.3, 1.1), C_TANK if dice.chance(0.6) else C_STEEL, Quaternion.IDENTITY, false)

func _build_frontage(batch: MeshKit.MeshBatch, seg: SegmentData, seg_node: Node3D, wall_body: StaticBody3D, dice: Dice, side: int, s0: float, s1: float, is_s: float = -1.0) -> void:
	var s := s0 + dice.rangef(0.0, 2.0)
	while s < s1 - 2.0:
		var min_w := 7.8 if location == GameRules.Location.MAKATI else (6.2 if location == GameRules.Location.COASTAL else 4.8)
		var max_w := 12.2 if location == GameRules.Location.MAKATI else (9.2 if location == GameRules.Location.COASTAL else 8.5)
		var width := minf(dice.rangef(min_w, max_w), s1 - s)
		if width < 3.4:
			break
		var mid := s + width * 0.5
		var skip := _in_yard_gap(s, s + width, side) or _in_intersection(s, s + width, is_s)
		if not skip:
			if location == GameRules.Location.MAKATI:
				var hw := road.half_width(mid)
				var t := _frame(mid, float(side) * (hw + Road.SIDEWALK + 0.5)) * Transform3D(Basis(Vector3.UP, PI * 0.5 if side > 0 else -PI * 0.5), Vector3.ZERO)
				var door := LocationModels.build_bgc_building(batch, seg_node, wall_body, dice, t, width, dice.rangef(9.0, 12.0), mid, side, _sign_font)
				seg.doorways.append(door)
			elif location == GameRules.Location.COASTAL:
				var hw := road.half_width(mid)
				var t := _frame(mid, float(side) * (hw + Road.SIDEWALK + 0.6)) * Transform3D(Basis(Vector3.UP, PI * 0.5 if side > 0 else -PI * 0.5), Vector3.ZERO)
				# Mix beachfront nipa/surf shacks (for passenger drop-offs) with wide open ocean/palm & forest views!
				var want_shack := dice.chance(0.28 if side < 0 else 0.50)
				if want_shack:
					var door := LocationModels.build_coastal_building(batch, seg_node, wall_body, dice, t, width, dice.rangef(5.5, 7.2), mid, side, _sign_font)
					seg.doorways.append(door)
				elif side < 0:
					# Open sandy beach gap with 1–2 picturesque leaning coconut palms framing the ocean!
					LocationModels.build_palm_tree(batch, dice, t * Transform3D(Basis.IDENTITY, Vector3(dice.rangef(-width * 0.25, width * 0.25), 0.0, dice.rangef(1.5, 4.5))))
				else:
					LocationModels.build_tropical_forest(batch, dice, t, width, 7.5)
			else:
				_build_building(batch, seg, seg_node, wall_body, dice, side, mid, width)
		var gap := dice.rangef(1.8, 3.6) if location == GameRules.Location.COASTAL else (dice.rangef(1.2, 2.4) if location == GameRules.Location.MAKATI else (dice.rangef(1.2, 2.2) if dice.chance(0.12) else 0.0))
		s += width + gap

	var spot_s := s0 + dice.rangef(2.0, 6.0)
	while spot_s < s1:
		var kind := &"vendor" if (location == GameRules.Location.BARANGAY and dice.chance(0.18)) else (&"vendor" if (location == GameRules.Location.COASTAL and dice.chance(0.10)) else &"walk")
		var lat := float(side) * (road.half_width(spot_s) + dice.rangef(0.7, 1.6))
		if not _in_yard_gap(spot_s - 2.0, spot_s + 2.0, side) and not _in_intersection(spot_s - 1.5, spot_s + 1.5, is_s):
			seg.spots.append(GameRules.Spot.new(spot_s, side, lat, kind))
		spot_s += dice.rangef(4.2, 7.6) if location == GameRules.Location.COASTAL else dice.rangef(3.5, 7.0)

func _build_building(batch: MeshKit.MeshBatch, seg: SegmentData, seg_node: Node3D, wall_body: StaticBody3D, dice: Dice, side: int, mid: float, width: float) -> void:
	var hw := road.half_width(mid)
	var setback := hw + Road.SIDEWALK + 0.4
	var t := _frame(mid, float(side) * setback) * Transform3D(Basis(Vector3.UP, PI * 0.5 if side > 0 else -PI * 0.5), Vector3.ZERO)
	var w := width * 0.5 - 0.05
	var floors := 1 if dice.chance(0.15) else (2 if dice.chance(0.55) else 3)
	var h := float(floors) * 3.0
	var depth := dice.rangef(6.0, 8.5)
	var wall := Dice.paint_code(dice.pick(WALLS), Dice.Finish.PLASTER if dice.chance(0.5) else Dice.Finish.PAINT, 2 + dice.geti(3))
	var trim := Dice.paint_code(dice.pick(TRIM), Dice.Finish.PAINT, 3)
	var cant := dice.rangef(0.45, 0.75) if (floors > 1 and dice.chance(0.3)) else 0.0

	# Main building box + StaticBody3D collider
	batch.box(Vector3(-w, 0, 0), Vector3(w, h, depth), wall, t, true)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(w * 2.0, h, depth)
	cs.shape = bs
	cs.transform = t * Transform3D(Basis.IDENTITY, Vector3(0, h * 0.5, depth * 0.5))
	wall_body.add_child(cs)

	if cant > 0.0:
		batch.box(Vector3(-w, 3.0, -cant), Vector3(w, h, 0.0), wall, t, true)
	# Base grime & floor bands
	batch.box(Vector3(-w - 0.02, 0.0, -0.03), Vector3(w + 0.02, 0.5, 0.05), C_SOOT, t, false)
	for f in range(1, floors):
		batch.box(Vector3(-w - 0.04, float(f) * 3.0 - 0.12, -0.12 - cant), Vector3(w + 0.04, float(f) * 3.0 + 0.05, 0.05), trim, t, true)

	# Doorway + ground floor shop / roll-up shutter
	var door_x := dice.rangef(-w + 1.0, w - 1.0)
	var door_w := 1.1
	var shop_l := -w + 0.4
	var shop_r := w - 0.4
	if door_x > 0.0:
		shop_r = door_x - door_w * 0.5 - 0.3
	else:
		shop_l = door_x + door_w * 0.5 + 0.3

	if shop_r - shop_l > 1.2:
		if dice.chance(0.7):
			# Sari-sari open counter with colorful goods
			batch.box(Vector3(shop_l, 0.15, -0.02), Vector3(shop_r, 2.3, 0.55), C_DARK, t, false)
			batch.box(Vector3(shop_l, 0.15, -0.3), Vector3(shop_r, 1.0, 0.0), Dice.paint_code(dice.pick(TRIM), Dice.Finish.WOOD, 4), t, true)
			var gx := shop_l + 0.2
			while gx < shop_r - 0.25:
				batch.box(Vector3(gx, 1.0, -0.25), Vector3(gx + 0.22, 1.24, -0.05), Dice.paint_code(dice.pick(GOODS), Dice.Finish.PLASTIC, 1), t, false)
				gx += 0.38
			batch.box(Vector3((shop_l + shop_r) * 0.5 - 0.5, 2.18, 0.2), Vector3((shop_l + shop_r) * 0.5 + 0.5, 2.24, 0.26), C_TUBE, t, false)
			if dice.chance(0.35):
				batch.add_shape(&"cylinder", t, Vector3(shop_l + 0.35, 0.62, -0.6), Vector3(0.32, 0.6, 0.32), Dice.paint_code(dice.pick(LPG), Dice.Finish.PAINT, 3), Quaternion.IDENTITY, true)
		else:
			# Corrugated roll-up shutter
			var open_h := dice.rangef(0.6, 1.9)
			var metal := C_GALV if dice.chance(0.5) else C_RUSTY
			batch.box(Vector3(shop_l, 0.15, -0.02), Vector3(shop_r, open_h, 0.45), C_DARK, t, false)
			batch.box(Vector3(shop_l, open_h, -0.08), Vector3(shop_r, 2.4, 0.0), metal, t, true)
			batch.box(Vector3(shop_l - 0.08, 2.4, -0.28), Vector3(shop_r + 0.08, 2.7, 0.0), metal, t, true)

	# Doorway frame
	batch.box(Vector3(door_x - door_w * 0.5, 0.15, -0.02), Vector3(door_x + door_w * 0.5, 2.3, 0.4), C_DARK, t, false)
	batch.box(Vector3(door_x - door_w * 0.5 - 0.12, 0.15, -0.08), Vector3(door_x - door_w * 0.5, 2.42, 0.02), trim, t, true)
	batch.box(Vector3(door_x + door_w * 0.5, 0.15, -0.08), Vector3(door_x + door_w * 0.5 + 0.12, 2.42, 0.02), trim, t, true)
	batch.box(Vector3(door_x - door_w * 0.5 - 0.12, 2.3, -0.08), Vector3(door_x + door_w * 0.5 + 0.12, 2.42, 0.02), trim, t, true)

	# Hand-painted shop signboard + crisp Label3D
	var shop_name: String = dice.pick(SHOPS)
	var board_c := Dice.paint_code(dice.pick(BOARDS), Dice.Finish.PAINT, 3)
	var board_w := minf(w * 2.0 - 0.6, 4.6)
	batch.box(Vector3(-board_w * 0.5, 3.15, -0.22 - cant), Vector3(board_w * 0.5, 3.75, -0.04 - cant), board_c, t, true)

	var lbl := Label3D.new()
	lbl.text = shop_name
	lbl.font = _sign_font
	lbl.font_size = 42
	lbl.modulate = Color(0.08, 0.06, 0.1)
	lbl.outline_size = 0
	lbl.pixel_size = 0.0068
	lbl.transform = t * Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 3.45, -0.24 - cant))
	seg_node.add_child(lbl)

	# Striped awning or metal canopy
	if dice.chance(0.75):
		var a_depth := dice.rangef(1.3, 1.9)
		var is_tarp := dice.chance(0.55)
		var amat := Dice.paint_code(dice.pick(TARPS), Dice.Finish.CLOTH, 3) if is_tarp else (C_GALV if dice.chance(0.5) else C_RUSTY)
		var tilt := t * Transform3D(Basis(Vector3.RIGHT, -0.26), Vector3(0, 3.05, -cant))
		batch.box(Vector3(-w, -0.03, -a_depth), Vector3(w, 0.03, 0), amat, tilt, true)
		if is_tarp:
			var sx := -w + 0.3
			while sx < w - 0.25:
				batch.box(Vector3(sx, 0.03, -a_depth), Vector3(minf(sx + 0.35, w), 0.042, 0), C_TARP_W, tilt, false)
				sx += 0.7
			batch.box(Vector3(-w, -0.28, -a_depth - 0.02), Vector3(w, 0.03, -a_depth + 0.02), amat, tilt, true)

	# Upper floors: balconies with laundry, windows, aircon units
	for f in range(1, floors):
		var fy := float(f) * 3.0
		var count := maxi(int(w * 2.0 / 2.4), 1)
		var bay := w * 2.0 / float(count)
		for i in range(count):
			var cx := -w + (float(i) + 0.5) * bay
			if dice.chance(0.22) and cant == 0.0:
				# Balcony + laundry
				batch.box(Vector3(cx - 0.85, fy, -0.85), Vector3(cx + 0.85, fy + 0.12, 0), C_CONCRETE, t, true)
				batch.box(Vector3(cx - 0.85, fy + 0.12, -0.88), Vector3(cx + 0.85, fy + 0.6, -0.82), trim, t, true)
				batch.box(Vector3(cx - 0.55, fy + 0.12, -0.02), Vector3(cx + 0.55, fy + 2.2, 0.25), C_DARK, t, false)
				for k in range(3):
					batch.box(Vector3(cx - 0.65 + float(k) * 0.45, fy + 1.25, -0.74), Vector3(cx - 0.32 + float(k) * 0.45, fy + 1.75, -0.71),
						Dice.paint_code(dice.pick(LAUNDRY), Dice.Finish.CLOTH, 2), t, false)
			else:
				# Window + sill + occasional aircon (some glow warmly at dusk/night!)
				var zf := -cant
				var win_c := Dice.paint_code(0xffe6a0, Dice.Finish.GLOW, 2) if dice.chance(0.42) else (C_LOUVRE if dice.chance(0.5) else C_GLASS)
				batch.box(Vector3(cx - 0.52, fy + 0.9, zf - 0.04), Vector3(cx + 0.52, fy + 2.1, zf + 0.04), win_c, t, false)
				batch.box(Vector3(cx - 0.6, fy + 2.1, zf - 0.12), Vector3(cx + 0.6, fy + 2.22, zf), trim, t, true)
				batch.box(Vector3(cx - 0.58, fy + 0.8, zf - 0.16), Vector3(cx + 0.58, fy + 0.9, zf), C_CONCRETE, t, true)
				if dice.chance(0.28):
					batch.box(Vector3(cx - 0.34, fy + 0.32, zf - 0.52), Vector3(cx + 0.34, fy + 0.74, zf + 0.02), C_AIRCON, t, true)

	# Roof: corrugated lean-to or parapet + water tank / TV antenna
	var zf := -cant
	if dice.chance(0.4):
		var sheet := C_RUSTY if dice.chance(0.6) else C_GALV
		var r_tilt := t * Transform3D(Basis(Vector3.RIGHT, 0.16), Vector3(0, h, depth * 0.5))
		batch.box(Vector3(-w - 0.2, 0, -depth * 0.5 - 0.45 + zf), Vector3(w + 0.2, 0.08, depth * 0.5), sheet, r_tilt, true)
	else:
		batch.box(Vector3(-w - 0.05, h, zf - 0.05), Vector3(w + 0.05, h + 0.45, zf + 0.15), C_CONCRETE, t, true)
		if dice.chance(0.55):
			var tx := dice.sign_f() * maxf(w - 1.0, 0.5)
			batch.add_shape(&"cylinder", t, Vector3(tx, h + 1.4, depth * 0.55), Vector3(1.0, 1.3, 1.0), C_TANK if dice.chance(0.6) else C_STEEL, Quaternion.IDENTITY, true)

	# Register doorway in world coordinates
	var door_world := t * Vector3(door_x, 0.0, -0.1)
	var door_facing := (t.basis * Vector3(0, 0, -1)).normalized()
	seg.doorways.append(GameRules.Doorway.new(mid, side, door_world, Vector3(door_facing.x, 0.0, door_facing.z).normalized(), door_w, shop_name))

# Builds a full-detail Philippine house/shopfront matching street.cr (pilasters,
# cantilevered joists/braces, corrugated tin or timber clapboard cladding, 3 window
# styles incl. jalousie & wrought-iron cages with scrollwork, detailed AC units,
# wrought-iron balconies, electric meters, PVC downspouts, rain stains, flank
# vents/hollow-block patches, and detailed roofs with tyres/rebar/tanks/aerials/dishes).
func build_house(batch: MeshKit.MeshBatch, host_node: Node3D, t: Transform3D, width: float, house_seed: int, floors_override: int = -1, depth: float = 6.0, sign_override: String = "") -> float:
	var dice := Dice.new(house_seed)
	var w := width * 0.5 - 0.05
	var floors := floors_override if floors_override > 0 else (1 if dice.chance(0.22) else (2 if dice.chance(0.65) else 3))
	var h := float(floors) * 3.0
	var wall := Dice.paint_code(dice.pick(WALLS), Dice.Finish.PLASTER if dice.chance(0.55) else Dice.Finish.PAINT, 2 + dice.geti(3))
	var trim := Dice.paint_code(dice.pick(TRIM), Dice.Finish.PAINT, 3)
	var col_mat := C_COL0 if dice.chance(0.5) else C_COL1
	var grill_mat: Color = dice.pick(C_GRILLS)
	var cant := dice.rangef(0.42, 0.72) if (floors > 1 and dice.chance(0.32)) else 0.0
	var clad := &"plaster" if dice.chance(0.58) else (&"tin" if dice.chance(0.55) else &"wood")
	var win_style := &"jalousie" if dice.chance(0.4) else (&"grill" if dice.chance(0.55) else &"slide")

	# Main volume + cantilevered upper storeys with timber joists & rusty braces
	batch.box(Vector3(-w, 0, 0), Vector3(w, h, depth), wall, t, true)
	if cant > 0.0:
		batch.box(Vector3(-w, 3.0, -cant), Vector3(w, h, 0.0), wall, t, true)
		var joists := maxi(int(w * 2.0 / 1.2), 2)
		for k in range(joists):
			var jx := -w + 0.15 + float(k) * (w * 2.0 - 0.3) / float(joists - 1)
			batch.box(Vector3(jx - 0.07, 2.84, -cant), Vector3(jx + 0.07, 3.0, 0.0), Dice.paint_code(dice.pick(WOODS), Dice.Finish.WOOD, 3), t, false)
		var brace := sqrt(cant * cant + 0.49)
		var b_ang := atan2(-cant, 0.7)
		for bx in [-w + 0.12, w - 0.12]:
			var bt := t * Transform3D(Basis(Vector3.RIGHT, b_ang), Vector3(bx, 2.6, -cant * 0.5))
			batch.box(Vector3(-0.05, -brace * 0.5, -0.05), Vector3(0.05, brace * 0.5, 0.05), C_RUSTY, bt, false)

	# Corner pilasters, base soot grime band & floor slab bands
	var col_top := 3.0 if cant > 0.0 else h
	for e in [-1.0, 1.0]:
		var cx: float = e * w
		batch.box(Vector3(cx - 0.17, 0.0, -0.14), Vector3(cx + 0.17, col_top, 0.02), col_mat, t, true)
		if cant > 0.0:
			batch.box(Vector3(cx - 0.17, 3.0, -cant - 0.14), Vector3(cx + 0.17, h, -cant + 0.02), col_mat, t, true)
	batch.box(Vector3(-w - 0.02, 0.0, -0.03), Vector3(w + 0.02, 0.5, 0.05), C_SOOT, t, false)
	for f in range(1, floors):
		batch.box(Vector3(-w - 0.04, float(f) * 3.0 - 0.12, -0.12 - cant), Vector3(w + 0.04, float(f) * 3.0 + 0.05, 0.05), trim, t, true)

	# Ground-floor doorway, sari-sari counter or corrugated roll-up shutter, & concrete step
	var door_x := dice.rangef(-w + 1.0, w - 1.0)
	var door_w := 1.1
	var shop_l := -w + 0.4
	var shop_r := w - 0.4
	if door_x > 0.0:
		shop_r = door_x - door_w * 0.5 - 0.3
	else:
		shop_l = door_x + door_w * 0.5 + 0.3
	if shop_r - shop_l > 1.2:
		if sign_override != "" or dice.chance(0.65):
			batch.box(Vector3(shop_l, 0.15, -0.02), Vector3(shop_r, 2.3, 0.58), C_DARK, t, false)
			batch.box(Vector3(shop_l, 0.15, -0.3), Vector3(shop_r, 1.0, 0.0), Dice.paint_code(dice.pick(TRIM), Dice.Finish.WOOD, 4), t, true)
			batch.box(Vector3(shop_l - 0.04, 1.0, -0.36), Vector3(shop_r + 0.04, 1.05, 0.02), Dice.paint_code(dice.pick(WOODS), Dice.Finish.WOOD, 3), t, false)
			var gx := shop_l + 0.15
			while gx < shop_r - 0.25:
				batch.box(Vector3(gx, 1.0, -0.25), Vector3(gx + 0.22, 1.0 + dice.rangef(0.16, 0.32), -0.05), Dice.paint_code(dice.pick(GOODS), Dice.Finish.PLASTIC, 1), t, false)
				if dice.chance(0.5):
					batch.box(Vector3(gx, dice.rangef(1.4, 1.8), -0.12), Vector3(gx + 0.1, 2.25, -0.1), Dice.paint_code(dice.pick(GOODS), Dice.Finish.PLASTIC, 1), t, false)
				gx += dice.rangef(0.26, 0.4)
			batch.box(Vector3((shop_l + shop_r) * 0.5 - 0.55, 2.18, 0.2), Vector3((shop_l + shop_r) * 0.5 + 0.55, 2.24, 0.26), C_TUBE, t, false)
			var bars := maxi(int((shop_r - shop_l) / 0.35), 1)
			for i in range(bars):
				var bx := shop_l + (float(i) + 0.5) * (shop_r - shop_l) / float(bars)
				if dice.chance(0.65):
					batch.box(Vector3(bx - 0.015, 1.0, -0.1), Vector3(bx + 0.015, 2.3, -0.07), C_GALV, t, false)
		else:
			var open_h := dice.rangef(0.6, 1.9)
			var metal := C_GALV if dice.chance(0.5) else C_RUSTY
			batch.box(Vector3(shop_l, 0.15, -0.02), Vector3(shop_r, open_h, 0.45), C_DARK, t, false)
			batch.box(Vector3(shop_l, open_h, -0.08), Vector3(shop_r, 2.4, 0.0), metal, t, true)
			var sy := open_h + 0.12
			while sy < 2.4:
				batch.box(Vector3(shop_l, sy, -0.1), Vector3(shop_r, sy + 0.03, -0.08), metal, t, false)
				sy += 0.15
			batch.box(Vector3(shop_l - 0.08, 2.4, -0.3), Vector3(shop_r + 0.08, 2.72, 0.0), metal, t, true)
		batch.box(Vector3(shop_l - 0.05, 0.0, -0.38), Vector3(shop_r + 0.05, 0.28, 0.0), C_CONCRETE, t, false)

	batch.box(Vector3(door_x - door_w * 0.5, 0.15, -0.02), Vector3(door_x + door_w * 0.5, 2.3, 0.38), C_DARK, t, false)
	batch.box(Vector3(door_x - door_w * 0.5 - 0.12, 0.15, -0.08), Vector3(door_x - door_w * 0.5, 2.42, 0.02), trim, t, true)
	batch.box(Vector3(door_x + door_w * 0.5, 0.15, -0.08), Vector3(door_x + door_w * 0.5 + 0.12, 2.42, 0.02), trim, t, true)
	batch.box(Vector3(door_x - door_w * 0.5 - 0.12, 2.3, -0.08), Vector3(door_x + door_w * 0.5 + 0.12, 2.42, 0.02), trim, t, true)
	batch.box(Vector3(door_x - door_w * 0.5 - 0.1, 0.0, -0.3), Vector3(door_x + door_w * 0.5 + 0.1, 0.25, 0.0), C_CONCRETE, t, false)

	# Services: electric meter + conduit wires, PVC downspout with brackets, roofline rain stains
	var mx := door_x + (-1.0 if door_x > 0.0 else 1.0) * (door_w * 0.5 + 0.32)
	if absf(mx) < w - 0.35:
		batch.box(Vector3(mx - 0.17, 2.45, -0.16), Vector3(mx + 0.17, 2.9, 0.0), C_METER, t, true)
		batch.box(Vector3(mx - 0.09, 2.62, -0.17), Vector3(mx + 0.09, 2.8, -0.16), C_LOUVRE, t, false)
		var wtop := 2.84 if cant > 0.0 else (h - 0.25)
		batch.box(Vector3(mx + 0.04, 2.9, -0.06), Vector3(mx + 0.08, wtop, -0.02), C_WIRE, t, false)
	var px := dice.sign_f() * (w - 0.42)
	var pipe := Dice.paint_code(dice.pick(PIPES), Dice.Finish.PLASTIC, 3)
	if cant > 0.0:
		batch.box(Vector3(px - 0.06, 3.0, -cant - 0.2), Vector3(px + 0.06, h - 0.1, -cant - 0.08), pipe, t, true)
		batch.box(Vector3(px - 0.06, 0.16, -0.2), Vector3(px + 0.06, 2.87, -0.08), pipe, t, true)
	else:
		batch.box(Vector3(px - 0.06, 0.16, -0.2), Vector3(px + 0.06, h - 0.1, -0.08), pipe, t, true)
	for py in [1.4, 4.4, 7.4]:
		if py < h - 0.3:
			batch.box(Vector3(px - 0.08, py, -0.22), Vector3(px + 0.08, py + 0.06, -0.06), C_GALV, t, false)
	var face_z := -cant
	for _s in range(dice.geti(4) + 1):
		var sx := dice.rangef(-w + 0.3, w - 0.5)
		batch.box(Vector3(sx, h - dice.rangef(0.8, 2.2), face_z - 0.012), Vector3(sx + dice.rangef(0.15, 0.5), h - 0.05, face_z - 0.002), C_STAIN, t, false)

	if sign_override != "":
		var board_c := Dice.paint_code(dice.pick(BOARDS), Dice.Finish.PAINT, 3)
		var board_w := minf(w * 2.0 - 0.8, 4.2)
		batch.box(Vector3(-board_w * 0.5, 3.15, -0.22 - cant), Vector3(board_w * 0.5, 3.75, -0.04 - cant), board_c, t, true)
		batch.box(Vector3(-board_w * 0.5 - 0.05, 3.1, -0.25 - cant), Vector3(board_w * 0.5 + 0.05, 3.17, -0.04 - cant), trim, t, false)
		batch.box(Vector3(-board_w * 0.5 - 0.05, 3.73, -0.25 - cant), Vector3(board_w * 0.5 + 0.05, 3.8, -0.04 - cant), trim, t, false)
		var lbl := Label3D.new()
		lbl.text = sign_override
		lbl.font = _sign_font
		lbl.font_size = 42
		lbl.modulate = Color(0.08, 0.06, 0.1)
		lbl.outline_size = 0
		lbl.pixel_size = 0.0068
		lbl.transform = t * Transform3D(Basis(Vector3.UP, PI), Vector3(0.0, 3.45, -0.24 - cant))
		host_node.add_child(lbl)

	if sign_override != "" or dice.chance(0.65):
		var a_depth := dice.rangef(1.2, 1.8)
		var is_tarp := dice.chance(0.5)
		var amat := Dice.paint_code(dice.pick(TARPS), Dice.Finish.CLOTH, 3) if is_tarp else (C_GALV if dice.chance(0.5) else C_RUSTY)
		var tilt := t * Transform3D(Basis(Vector3.RIGHT, -0.26), Vector3(0, 3.05, -cant))
		batch.box(Vector3(-w, -0.03, -a_depth), Vector3(w, 0.03, 0), amat, tilt, true)
		if is_tarp:
			var sx := -w + 0.25
			while sx < w - 0.2:
				batch.box(Vector3(sx, 0.03, -a_depth), Vector3(minf(sx + 0.35, w), 0.042, 0), C_TARP_W, tilt, false)
				sx += 0.7
			batch.box(Vector3(-w, -0.28, -a_depth - 0.02), Vector3(w, 0.03, -a_depth + 0.02), amat, tilt, true)
		else:
			var rx := -w + 0.2
			while rx < w:
				batch.box(Vector3(rx, 0.03, -a_depth), Vector3(rx + 0.04, 0.06, 0), amat, tilt, false)
				rx += 0.35
		for ax in [-w + 0.25, w - 0.25]:
			var br := t * Transform3D(Basis(Vector3.RIGHT, -0.95), Vector3(ax, 2.65, -cant - 0.45))
			batch.box(Vector3(-0.03, -0.55, -0.03), Vector3(0.03, 0.55, 0.03), C_RUSTY, br, false)

	# Upper floors: tin/wood cladding, wrought-iron balconies, 3 window styles, AC units, plants
	for f in range(1, floors):
		var fy := float(f) * 3.0
		var zf := -cant
		if clad == &"tin":
			var sheet := C_RUSTY if dice.chance(0.5) else C_GALV
			var other := C_GALV if sheet == C_RUSTY else C_RUSTY
			batch.box(Vector3(-w, fy + 0.06, zf - 0.05), Vector3(w, fy + 3.0, zf), sheet, t, false)
			var rx := -w + 0.1
			while rx < w - 0.05:
				batch.box(Vector3(rx, fy + 0.06, zf - 0.09), Vector3(rx + 0.06, fy + 3.0, zf - 0.05), sheet, t, false)
				rx += 0.32
			for _p in range(2):
				var ppx := dice.rangef(-w, maxf(w - 1.0, -w + 0.2))
				var ppy := fy + dice.rangef(0.1, 1.5)
				batch.box(Vector3(ppx, ppy, zf - 0.10), Vector3(ppx + dice.rangef(0.6, 1.0), ppy + dice.rangef(0.6, 1.2), zf - 0.092), other, t, false)
			zf -= 0.09
		elif clad == &"wood":
			var yy := fy + 0.06
			var k := 0
			while yy < fy + 3.0:
				var wcol := Dice.paint_code(dice.pick(WOODS), Dice.Finish.WOOD, 3)
				batch.box(Vector3(-w, yy, zf - 0.05 - float(k % 2) * 0.03), Vector3(w, minf(yy + 0.24, fy + 3.0), zf), wcol, t, false)
				yy += 0.24
				k += 1
			for bx in [-w + 0.05, w - 0.15]:
				batch.box(Vector3(bx, fy + 0.06, zf - 0.11), Vector3(bx + 0.1, fy + 3.0, zf - 0.05), Dice.paint_code(WOODS[3], Dice.Finish.WOOD, 4), t, false)
			zf -= 0.09

		var count := maxi(int(w * 2.0 / 2.2), 1)
		var bay := w * 2.0 / float(count)
		for i in range(count):
			var cx := -w + (float(i) + 0.5) * bay
			if dice.chance(0.22) and cant == 0.0 and clad == &"plaster":
				# Balcony with wrought-iron balusters, laundry & potted plants
				batch.box(Vector3(cx - 0.9, fy, -0.9), Vector3(cx + 0.9, fy + 0.12, 0), C_CONCRETE, t, true)
				batch.box(Vector3(cx - 0.9, fy + 0.12, -0.92), Vector3(cx + 0.9, fy + 0.5, -0.86), trim, t, true)
				batch.box(Vector3(cx - 0.92, fy + 1.0, -0.94), Vector3(cx + 0.92, fy + 1.06, -0.84), grill_mat, t, true)
				for k in range(7):
					var bx := cx - 0.8 + float(k) * 0.267
					batch.box(Vector3(bx - 0.015, fy + 0.5, -0.91), Vector3(bx + 0.015, fy + 1.0, -0.88), grill_mat, t, false)
				batch.box(Vector3(cx - 0.6, fy + 0.12, -0.02), Vector3(cx + 0.6, fy + 2.3, 0.28), C_DARK, t, false)
				batch.box(Vector3(cx - 0.68, fy + 2.3, -0.06), Vector3(cx + 0.68, fy + 2.38, 0.0), trim, t, false)
				for k in range(4):
					var lx := cx - 0.75 + float(k) * 0.42
					batch.box(Vector3(lx, fy + 1.25, -0.75), Vector3(lx + 0.34, fy + 1.8 - dice.rangef(0.0, 0.3), -0.72), Dice.paint_code(dice.pick(LAUNDRY), Dice.Finish.CLOTH, 2), t, false)
				batch.box(Vector3(cx - 0.9, fy + 1.8, -0.76), Vector3(cx + 0.9, fy + 1.82, -0.74), C_WIRE, t, false)
			else:
				_build_window(batch, dice, t, cx, fy, zf, win_style, trim, grill_mat)

	# Side walls (flanks) showing above lower neighbours: vents, hollow-block patches, stains
	if floors > 1:
		for e in [-1.0, 1.0]:
			var wt := t * Transform3D(Basis(Vector3.UP, -e * PI * 0.5), Vector3(e * w, 0.0, depth * 0.5))
			var half_d := depth * 0.5
			if dice.chance(0.5):
				var span := minf(depth - 1.2, 4.4)
				var y0 := h - 2.9
				batch.box(Vector3(-span * 0.5, y0, -0.012), Vector3(span * 0.5, y0 + 2.2, -0.002), Dice.paint_code(dice.pick(BOARDS), Dice.Finish.PLASTER, 4), wt, false)
				batch.box(Vector3(-span * 0.5, y0, -0.016), Vector3(span * 0.5, y0 + 0.2, -0.008), C_TRIM_RED, wt, false)
				batch.box(Vector3(-span * 0.5, y0 + 2.0, -0.016), Vector3(span * 0.5, y0 + 2.2, -0.008), C_TRIM_RED, wt, false)
			else:
				var vx := dice.rangef(-half_d + 0.8, half_d - 0.8)
				var vy := h - dice.rangef(1.6, 2.4)
				batch.box(Vector3(vx - 0.3, vy, -0.012), Vector3(vx + 0.3, vy + 0.5, -0.002), C_DARK, wt, false)
				batch.box(Vector3(vx - 0.38, vy - 0.08, -0.14), Vector3(vx + 0.38, vy, 0.0), C_CONCRETE, wt, false)
				for k in range(4):
					batch.box(Vector3(vx - 0.3, vy + 0.06 + float(k) * 0.11, -0.05), Vector3(vx + 0.3, vy + 0.09 + float(k) * 0.11, -0.01), C_LOUVRE, wt, false)
				var hpx := dice.rangef(-half_d + 0.5, maxf(half_d - 2.0, -half_d + 0.6))
				var hpy := dice.rangef(3.2, maxf(h - 1.5, 3.3))
				batch.box(Vector3(hpx, hpy, -0.008), Vector3(hpx + dice.rangef(0.8, 1.8), hpy + dice.rangef(0.5, 1.2), -0.001), C_HBLOCK, wt, false)
			for _s in range(dice.geti(3) + 1):
				var stx := dice.rangef(-half_d + 0.3, half_d - 0.5)
				batch.box(Vector3(stx, h - dice.rangef(1.0, 3.0), -0.014), Vector3(stx + dice.rangef(0.15, 0.45), h - 0.05, -0.004), C_STAIN, wt, false)

	# Roof: corrugated lean-to weighed with tyres & rocks, OR parapet with rebar/tank/antenna/dish/shanty/laundry
	var rzf := -cant
	if dice.chance(0.4):
		var sheet := C_RUSTY if dice.chance(0.6) else C_GALV
		var r_tilt := t * Transform3D(Basis(Vector3.RIGHT, 0.18), Vector3(0, h, depth * 0.5))
		var rfront := -depth * 0.5 - 0.5 + rzf
		batch.box(Vector3(-w - 0.2, 0, rfront), Vector3(w + 0.2, 0.06, depth * 0.5), sheet, r_tilt, true)
		var rx := -w
		while rx < w:
			batch.box(Vector3(rx, 0.06, rfront), Vector3(rx + 0.06, 0.1, depth * 0.5), sheet, r_tilt, false)
			rx += 0.45
		batch.box(Vector3(-w - 0.22, -0.25, rfront - 0.05), Vector3(w + 0.22, 0.08, rfront + 0.02), Dice.paint_code(dice.pick(WOODS), Dice.Finish.WOOD, 3), r_tilt, false)
		for _t in range(dice.geti(2) + 1):
			batch.add_shape(&"cylinder", r_tilt, Vector3(dice.rangef(-w + 0.4, w - 0.4), 0.15, dice.rangef(rfront + 0.6, 0.0)), Vector3(0.6, 0.18, 0.6), C_TYRE, Quaternion.IDENTITY, true)
	else:
		batch.box(Vector3(-w - 0.05, h, rzf - 0.05), Vector3(w + 0.05, h + 0.45, rzf + 0.15), C_CONCRETE, t, true)
		batch.box(Vector3(-w - 0.1, h + 0.45, rzf - 0.12), Vector3(w + 0.1, h + 0.53, rzf + 0.2), C_COL0, t, false)
		for e in [-1.0, 1.0]:
			batch.box(Vector3(e * w - 0.08, h, rzf + 0.15), Vector3(e * w + 0.08, h + 0.4, depth), C_CONCRETE, t, true)
		for rx in [-w + 0.1, w - 0.1]:
			batch.box(Vector3(rx - 0.17, h + 0.53, rzf - 0.08), Vector3(rx + 0.17, h + 0.9, rzf + 0.22), C_CONCRETE, t, true)
			for k in range(4):
				batch.box(Vector3(rx + float(k % 2) * 0.12 - 0.06, h + 0.9, rzf + 0.02 + float(k / 2) * 0.12),
					Vector3(rx + float(k % 2) * 0.12 - 0.04, h + 0.9 + dice.rangef(0.4, 1.0), rzf + 0.04 + float(k / 2) * 0.12), C_RUSTY, t, false)
		var tside := dice.sign_f()
		if dice.chance(0.65):
			var tx := tside * maxf(w - 1.0, 0.5)
			var tz := depth * 0.6
			for ox in [-0.4, 0.4]:
				for oz in [-0.4, 0.4]:
					batch.box(Vector3(tx + ox - 0.03, h, tz + oz - 0.03), Vector3(tx + ox + 0.03, h + 0.8, tz + oz + 0.03), C_RUSTY, t, false)
			batch.box(Vector3(tx - 0.5, h + 0.8, tz - 0.5), Vector3(tx + 0.5, h + 0.86, tz + 0.5), C_RUSTY, t, false)
			batch.add_shape(&"cylinder", t, Vector3(tx, h + 1.5, tz), Vector3(1.0, 1.3, 1.0), C_TANK if dice.chance(0.6) else C_STEEL, Quaternion.IDENTITY, true)
		if dice.chance(0.45):
			var ax := -tside * maxf(w - 0.6, 0.4)
			var az := depth - 0.8
			batch.box(Vector3(ax - 0.03, h, az - 0.03), Vector3(ax + 0.03, h + 3.2, az + 0.03), C_GALV, t, true)
			var yt := t * Transform3D(Basis(Vector3.UP, dice.rangef(-0.8, 0.8)), Vector3(ax, 0.0, az))
			for k in range(5):
				var hf := 0.65 - float(k) * 0.1
				batch.box(Vector3(-hf, h + 2.2 + float(k) * 0.22, -0.015), Vector3(hf, h + 2.23 + float(k) * 0.22, 0.015), C_GALV, yt, false)
		if dice.chance(0.32):
			var sx := tside * maxf(w - 0.45, 0.4)
			batch.box(Vector3(sx - 0.04, h + 0.53, rzf + 0.15), Vector3(sx + 0.04, h + 1.15, rzf + 0.25), C_GALV, t, false)
			var dish_q := Quaternion(Vector3.RIGHT, 1.1) * Quaternion(Vector3.BACK, dice.rangef(-0.4, 0.4))
			batch.add_shape(&"cylinder", t, Vector3(sx, h + 1.25, rzf + 0.12), Vector3(0.75, 0.07, 0.75), C_AIRCON, dish_q, true)
		if w > 2.6 and dice.chance(0.32):
			var rx := -tside * (w - 1.3)
			var rz := depth * 0.45
			batch.box(Vector3(rx - 1.1, h, rz - 1.0), Vector3(rx + 1.1, h + 2.1, rz + 1.0), Dice.paint_code(dice.pick(WOODS), Dice.Finish.WOOD, 4), t, true)
			batch.box(Vector3(rx - 1.25, h + 2.1, rz - 1.2), Vector3(rx + 1.25, h + 2.18, rz + 1.15), C_RUSTY if dice.chance(0.5) else C_GALV, t, true)
			batch.box(Vector3(rx - 0.35, h + 0.05, rz - 1.02), Vector3(rx + 0.35, h + 1.8, rz - 0.98), C_DARK, t, false)
		elif dice.chance(0.45):
			var lz := depth * 0.35
			for lx_p in [-w + 0.4, w - 0.4]:
				batch.box(Vector3(lx_p - 0.03, h, lz - 0.03), Vector3(lx_p + 0.03, h + 1.8, lz + 0.03), C_GALV, t, false)
			batch.box(Vector3(-w + 0.4, h + 1.76, lz - 0.01), Vector3(w - 0.4, h + 1.78, lz + 0.01), C_WIRE, t, false)
			var lx := -w + 0.7
			while lx < w - 0.8:
				batch.box(Vector3(lx, h + 1.76 - dice.rangef(0.4, 0.75), lz - 0.015), Vector3(lx + dice.rangef(0.3, 0.55), h + 1.76, lz + 0.015), Dice.paint_code(dice.pick(LAUNDRY), Dice.Finish.CLOTH, 2), t, false)
				lx += dice.rangef(0.5, 0.8)
	return h

func _build_window(batch: MeshKit.MeshBatch, dice: Dice, t: Transform3D, cx: float, y: float, z: float, style: StringName, trim: Color, grill: Color) -> void:
	var x0 := cx - 0.55
	var x1 := cx + 0.55
	var y0 := y + 0.9
	var y1 := y + 2.1
	batch.box(Vector3(x0, y0, z - 0.01), Vector3(x1, y1, z), C_DARK, t, false)
	var curtain := Dice.paint_code(dice.pick(LAUNDRY), Dice.Finish.CLOTH, 2)
	if style == &"jalousie":
		var broken := dice.geti(7) if dice.chance(0.35) else -1
		for k in range(7):
			var slat_t := t * Transform3D(Basis(Vector3.RIGHT, 0.55), Vector3(cx, y0 + 0.1 + float(k) * 0.165, z - 0.05))
			var mat := Dice.paint_code(WOODS[0], Dice.Finish.WOOD, 3) if k == broken else C_LOUVRE
			batch.box(Vector3(-0.52, -0.075, -0.006), Vector3(0.52, 0.075, 0.006), mat, slat_t, false)
		batch.box(Vector3(x0, y0, z - 0.08), Vector3(x0 + 0.05, y1, z), C_ALU, t, false)
		batch.box(Vector3(x1 - 0.05, y0, z - 0.08), Vector3(x1, y1, z), C_ALU, t, false)
	elif style == &"grill":
		batch.box(Vector3(x0, y0, z - 0.016), Vector3(cx + dice.rangef(-0.2, 0.4), y1, z - 0.006), curtain, t, false)
		var g := 0.24
		batch.box(Vector3(x0 - 0.04, y0, z - g), Vector3(x1 + 0.04, y0 + 0.04, z), grill, t, false)
		batch.box(Vector3(x0 - 0.04, y1 - 0.04, z - g), Vector3(x1 + 0.04, y1, z), grill, t, false)
		for gx in [x0 - 0.04, x1]:
			batch.box(Vector3(gx, y0, z - g), Vector3(gx + 0.04, y1, z - g + 0.04), grill, t, false)
		for k in range(4):
			var bx := x0 + float(k + 1) * 0.22
			batch.box(Vector3(bx - 0.012, y0, z - g), Vector3(bx + 0.012, y1, z - g + 0.024), grill, t, false)
		var my := (y0 + y1) * 0.5
		for ox in [-0.275, 0.275]:
			for ang in [0.78, -0.78]:
				var bt := t * Transform3D(Basis(Vector3.BACK, ang), Vector3(cx + ox, my, z - g + 0.012))
				batch.box(Vector3(-0.3, -0.014, -0.012), Vector3(0.3, 0.014, 0.012), grill, bt, false)
	else:
		batch.box(Vector3(x0, y0, z - 0.018), Vector3(x1, y1, z - 0.008), C_GLASS, t, false)
		if dice.chance(0.7):
			batch.box(Vector3(cx, y0 + 0.05, z - 0.022), Vector3(x1 - 0.05, y1 - 0.05, z - 0.014), curtain, t, false)
		batch.box(Vector3(cx - 0.03, y0, z - 0.07), Vector3(cx + 0.03, y1, z), C_ALU, t, false)
		batch.box(Vector3(x0, y1 - 0.35, z - 0.06), Vector3(x1, y1 - 0.31, z), C_ALU, t, false)

	batch.box(Vector3(x0 - 0.1, y0, z - 0.08), Vector3(x0, y1, z), trim, t, false)
	batch.box(Vector3(x1, y0, z - 0.08), Vector3(x1 + 0.1, y1, z), trim, t, false)
	batch.box(Vector3(x0 - 0.16, y1, z - 0.14), Vector3(x1 + 0.16, y1 + 0.13, z), trim, t, true)
	batch.box(Vector3(x0 - 0.14, y0 - 0.1, z - 0.2), Vector3(x1 + 0.14, y0, z), C_CONCRETE, t, true)

	if dice.chance(0.32):
		var acx := cx + dice.rangef(-0.15, 0.15)
		batch.box(Vector3(acx - 0.36, y + 0.3, z - 0.55), Vector3(acx + 0.36, y + 0.76, z + 0.02), C_AIRCON, t, true)
		for k in range(4):
			var vy := y + 0.38 + float(k) * 0.08
			batch.box(Vector3(acx - 0.3, vy, z - 0.57), Vector3(acx + 0.12, vy + 0.035, z - 0.54), C_GALV, t, false)
		batch.box(Vector3(acx + 0.17, y + 0.38, z - 0.57), Vector3(acx + 0.31, y + 0.68, z - 0.54), C_DARK, t, false)
		for ox in [-0.26, 0.26]:
			batch.box(Vector3(acx + ox - 0.025, y + 0.25, z - 0.5), Vector3(acx + ox + 0.025, y + 0.3, z), C_RUSTY, t, false)
			var st := t * Transform3D(Basis(Vector3.RIGHT, -0.75), Vector3(acx + ox, y + 0.06, z - 0.22))
			batch.box(Vector3(-0.02, -0.3, -0.02), Vector3(0.02, 0.3, 0.02), C_RUSTY, st, false)
		batch.box(Vector3(acx - 0.3, y + 0.05, z - 0.3), Vector3(acx - 0.27, y + 0.3, z - 0.27), C_WIRE, t, false)
		batch.box(Vector3(acx - 0.36, y - dice.rangef(0.5, 1.4), z - 0.01), Vector3(acx - 0.18, y + 0.3, z - 0.002), C_STAIN, t, false)
	elif style != &"grill" and dice.chance(0.32):
		for k in range(3):
			var px := x0 + 0.15 + float(k) * 0.3
			batch.box(Vector3(px - 0.09, y0, z - 0.18), Vector3(px + 0.09, y0 + 0.16, z - 0.02), C_POT, t, false)
			batch.box(Vector3(px - 0.12, y0 + 0.16, z - 0.16), Vector3(px + 0.12, y0 + 0.36, z - 0.04), Dice.paint_code(dice.pick(LEAVES), Dice.Finish.CLOTH, 1), t, false)
	if dice.chance(0.45):
		batch.box(Vector3(x0 + 0.1, y0 - dice.rangef(0.4, 0.9), z - 0.01), Vector3(x0 + 0.3, y0 - 0.1, z - 0.002), C_STAIN, t, false)

func _build_poles(batch: MeshKit.MeshBatch, dice: Dice, s0: float, s1: float, is_s: float = -1.0) -> void:
	var spacing := 20.0
	var s := ceilf(s0 / spacing) * spacing
	var lamp_glow := Dice.paint_code(0xfff0c0, Dice.Finish.GLOW, 1)
	while s < s1:
		for side in [1, -1]:
			if location == GameRules.Location.BARANGAY and (int(round(s / spacing)) % 2) != (0 if side > 0 else 1):
				continue
			if _in_yard_gap(s - 22.0, s + 22.0, side):
				continue
			if _in_intersection(s - 2.0, s + 2.0, is_s):
				continue
			var lat := float(side) * (road.half_width(s) + Road.SIDEWALK - 0.1)
			var t := _frame(s, lat)
			if location == GameRules.Location.MAKATI:
				LocationModels.build_bgc_streetlamp(batch, t, side)
			elif location == GameRules.Location.COASTAL:
				if (int(round(s / spacing)) % 2) != (0 if side > 0 else 1):
					continue
				# Wooden coastal lantern post with warm glowing bulb
				var post_c := Dice.paint_code(0x7c5432, Dice.Finish.WOOD, 3)
				batch.box(Vector3(-0.10, 0.0, -0.10), Vector3(0.10, 5.4, 0.10), post_c, t, true)
				var arm := -0.85 if side > 0 else 0.85
				batch.box(Vector3(minf(0.0, arm), 5.2, -0.06), Vector3(maxf(0.0, arm), 5.34, 0.06), post_c, t, false)
				batch.add_shape(&"sphere", t, Vector3(arm, 5.02, 0.0), Vector3(0.32, 0.36, 0.32), lamp_glow, Quaternion.IDENTITY, false)
			else:
				batch.box(Vector3(-0.13, 0, -0.13), Vector3(0.13, 8.2, 0.13), C_POLE, t, true)
				batch.box(Vector3(-0.14, 0, -0.14), Vector3(0.14, 0.9, 0.14), C_CURB_Y, t, false)
				batch.box(Vector3(-0.145, 0.3, -0.145), Vector3(0.145, 0.6, 0.145), C_CURB_K, t, false)
				batch.box(Vector3(-0.06, 7.6, -1.0), Vector3(0.06, 7.72, 1.0), C_POLE, t, true)
				batch.add_shape(&"cylinder", t, Vector3(0, 6.95, -0.42), Vector3(0.55, 0.8, 0.55), C_GALV, Quaternion.IDENTITY, true)
				# Warm streetlight lamp arm on Barangay poles too so nights glow!
				var arm := -1.2 if side > 0 else 1.2
				batch.box(Vector3(minf(0.0, arm), 7.85, -0.05), Vector3(maxf(0.0, arm), 7.95, 0.05), C_GALV, t, false)
				batch.box(Vector3(arm - 0.22, 7.76, -0.14), Vector3(arm + 0.22, 7.86, 0.14), lamp_glow, t, false)
				# Sagging spaghetti wires along road and across
				var target_s := s + spacing * 2.0
				var other_lat := float(side) * (road.half_width(target_s) + Road.SIDEWALK - 0.1)
				_add_wires(batch, dice, road.point(s, lat, 7.4), road.point(target_s, other_lat, 7.4), 3)
				if dice.chance(0.55):
					var across := road.point(s + spacing, -float(side) * (road.half_width(s + spacing) + Road.SIDEWALK - 0.1), 7.2)
					_add_wires(batch, dice, road.point(s, lat, 7.2), across, 2)
		s += spacing

func _add_wires(batch: MeshKit.MeshBatch, dice: Dice, a: Vector3, b: Vector3, count: int) -> void:
	for k in range(count):
		var sag := dice.rangef(0.6, 1.7)
		var off := Vector3(0, -float(k) * 0.14, 0)
		var steps := 6
		for i in range(steps):
			var t0 := float(i) / float(steps)
			var t1 := float(i + 1) / float(steps)
			var p0 := a.lerp(b, t0) + off - Vector3(0, sag * 4.0 * t0 * (1.0 - t0), 0)
			var p1 := a.lerp(b, t1) + off - Vector3(0, sag * 4.0 * t1 * (1.0 - t1), 0)
			var d := p1 - p0
			var l := d.length()
			if l > 0.01:
				var xf := Transform3D(Basis(Dice.align_quat(Vector3.UP, d)), (p0 + p1) * 0.5)
				batch.box(Vector3(-0.025, -l * 0.5, -0.025), Vector3(0.025, l * 0.5, 0.025), C_WIRE, xf, false)
