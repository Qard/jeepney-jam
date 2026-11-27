class_name Town
extends RefCounted

# Living Philippine street: crowds, hailers, traffic, vendors, props, passengers,
# dive rings, drop-off pins & chevrons, angle dial, shatters & ragdoll recovery.

const SEATS := 12
const DIVE_NEAR := 1.2
const DIVE_FAR := 3.2
const DIVE_COMMIT := 4.6
const DROP_ZONE := GameRules.Planner.DROP_ZONE
const MAX_DEBRIS := 90
const BOARD_CATCH := Vector3(0.0, 0.34, -3.96)
const BOARD_STEP := Vector3(0.0, 0.58, -3.68)
const BOARD_INSIDE := Vector3(0.0, JeepneyModel.DECK, -2.95)
const BOARD_TIME := 1.9
const SWERVE_RATE := 1.5
const CROSS_LIMIT := 50.0
const SWERVE_MARGIN := 1.2


class Person:
	var id: int
	var look: Characters.Look
	var actor: Characters.RiggedActor
	var state: StringName
	var s: float
	var lateral: float
	var dir: float = 1.0
	var speed: float = 1.2
	var yaw: float = 0.0
	var time: float = 0.0
	var phase: float = 0.0
	var fare: GameRules.Fare = null
	var partner: Person = null
	var anchor := Vector3.ZERO
	var flight_from := Vector3.ZERO
	var flight_to := Vector3.ZERO
	var flight_time: float = 0.5
	var outcome: StringName = &"none"
	var throw_dir := Vector3.ZERO
	var prev_dist: float = 999.0
	var home_state: StringName = &"walk"
	var vehicle: Traffic = null
	var seat_def: Vehicles.Seat = null
	var crowd_of: StallSite = null
	var boarded_order: int = 0
	var crowd_factor: float = 0.0
	var board_from := Vector3.ZERO
	var board_yaw: float = 0.0
	var board_pitch: float = 0.0
	var board_side: int = 1
	var badge_node: Node3D = null
	var ring_node: Node3D = null
	var ring_is_full: bool = false
	var gap_opened: bool = false
	var gap_timer: float = 0.0

	func _init(p_id: int, p_look: Characters.Look, p_actor: Characters.RiggedActor, st: StringName, p_s: float, p_lat: float) -> void:
		id = p_id; look = p_look; actor = p_actor; state = st; s = p_s; lateral = p_lat


class Traffic:
	var id: int
	var design: Vehicles.Design
	var actor: MeshKit.BreakableActor
	var s: float
	var lateral: float
	var target_lateral: float
	var home_lane: float
	var pass_timer: float = 0.0
	var pass_cooldown: float = 0.0
	var pass_speed: float = 0.0
	var startled: float = 0.0
	var flee_lateral: float = 0.0
	var speed: float
	var cur_speed: float
	var direction: int
	var riders: Array[Person] = []
	var parked: bool = false
	var honked: bool = false
	var hold: float = 1.0
	var yielding: bool = false

	func _init(p_id: int, d: Vehicles.Design, a: MeshKit.BreakableActor, p_s: float, lat: float, spd: float, p_dir: int) -> void:
		id = p_id; design = d; actor = a; s = p_s; lateral = lat; target_lateral = lat; home_lane = lat; speed = spd; cur_speed = spd; direction = p_dir


class StallSite:
	var id: int
	var design: Vendors.StallDesign
	var actor: MeshKit.BreakableActor
	var s: float
	var side: int
	var people: Array[Person] = []

	func _init(p_id: int, d: Vendors.StallDesign, a: MeshKit.BreakableActor, p_s: float, p_side: int) -> void:
		id = p_id; design = d; actor = a; s = p_s; side = p_side


class Intersection:
	var s: float
	var gantry: Dictionary
	var dir: int
	var cycle_t: float
	var spawn_cd: float = 0.0
	var state: StringName = &"main_green"

	func _init(p_s: float, g: Dictionary, p_dir: int, phase: float) -> void:
		s = p_s; gantry = g; dir = p_dir; cycle_t = phase


class CrossCar:
	var id: int
	var design: Vehicles.Design
	var actor: MeshKit.BreakableActor
	var s: float
	var lateral: float
	var dir: int
	var speed: float
	var startled: float = 0.0
	var brake: bool = false
	var riders: Array[Person] = []

	func _init(p_id: int, d: Vehicles.Design, a: MeshKit.BreakableActor, p_s: float, p_lat: float, p_dir: int, p_spd: float) -> void:
		id = p_id; design = d; actor = a; s = p_s; lateral = p_lat; dir = p_dir; speed = p_spd


var root: Node3D
var shell: Node3D
var road: Road
var drive: Drive
var ledger: GameRules.Ledger
var difficulty: GameRules.Difficulty
var location: GameRules.Location = GameRules.Location.BARANGAY
var planner: GameRules.Planner
var _dice: Dice
var _next_id: int = 1

var people: Array[Person] = []
var traffic: Array[Traffic] = []
var intersections: Array[Intersection] = []
var cross_cars: Array[CrossCar] = []
var stalls: Array[StallSite] = []
var props: Array[Dictionary] = [] # {"actor": BreakableActor, "s": float}
var broken_actors: Array[Dictionary] = [] # {"actor": BreakableActor, "s": float}
var broken_people: Array[Person] = []
var aboard: Array = [] # size SEATS, Person or null
var pending_fares: Array[Dictionary] = [] # {"fare": Fare, "target_s": float, "side": int}
var happenings: Array[GameRules.Happening] = []
var segments_ref: Dictionary = {}

var dial: GameRules.Dial = null
var dial_fare: Person = null
var dial_side: int = 0
var panic: float = 0.0
var last_boarded: Person = null
var last_jumping: Person = null
var boardings_count: int = 0
var scripted: bool = false
var short_trips: bool = false
var manoeuvring: bool = false
var forced_dive: StringName = &""
var _husband: Person = null

var _door_pins := {} # Doorway -> Node3D
var _chevrons := {} # Doorway -> Node3D
var _pose_a: Array[Quaternion] = []
var _pose_b: Array[Quaternion] = []

# Shared marker meshes/materials
static var _ring_inner: ArrayMesh = null
static var _ring_band: ArrayMesh = null
static var _ring_border: ArrayMesh = null
static var _mat_red: StandardMaterial3D = null
static var _mat_green: StandardMaterial3D = null
static var _mat_grey: StandardMaterial3D = null
static var _mat_edge: StandardMaterial3D = null
static var _mat_gold: StandardMaterial3D = null
static var _mat_stripe: StandardMaterial3D = null
static var _pin_mesh: ArrayMesh = null
static var _sig_red_on: StandardMaterial3D = null
static var _sig_yel_on: StandardMaterial3D = null
static var _sig_grn_on: StandardMaterial3D = null
static var _sig_off: StandardMaterial3D = null

static func clear_caches() -> void:
	_ring_inner = null
	_ring_band = null
	_ring_border = null
	_mat_red = null
	_mat_green = null
	_mat_grey = null
	_mat_edge = null
	_mat_gold = null
	_mat_stripe = null
	_pin_mesh = null
	_sig_red_on = null
	_sig_yel_on = null
	_sig_grn_on = null
	_sig_off = null

func _init(p_root: Node3D, p_shell: Node3D, p_road: Road, p_drive: Drive, p_ledger: GameRules.Ledger, p_seed: int, p_diff: GameRules.Difficulty, p_loc: GameRules.Location = GameRules.Location.BARANGAY) -> void:
	root = p_root
	shell = p_shell
	road = p_road
	drive = p_drive
	ledger = p_ledger
	difficulty = p_diff
	location = p_loc
	_dice = Dice.new((p_seed * 31 + 5) & 0x7FFFFFFF)
	planner = GameRules.Planner.new(Dice.new((p_seed * 17 + 3) & 0x7FFFFFFF))
	aboard.resize(SEATS)
	for i in range(SEATS):
		aboard[i] = null
	_pose_a.resize(Characters.BONE_COUNT)
	_pose_b.resize(Characters.BONE_COUNT)
	_ensure_markers()

static func _ensure_markers() -> void:
	if _ring_inner != null:
		return
	_mat_red = Dice.unlit_material(Color(0.96, 0.10, 0.08, 0.56), true, true)
	_mat_green = Dice.unlit_material(Color(0.10, 0.90, 0.28, 0.52), true, true)
	_mat_grey = Dice.unlit_material(Color(0.45, 0.45, 0.48, 0.42), true, true)
	_mat_edge = Dice.unlit_material(Color(1.0, 0.96, 0.58, 0.92), true, true)
	_mat_gold = Dice.unlit_material(Dice.hex_color(0xffc81e), false, false)
	_mat_stripe = Dice.unlit_material(Color(1.0, 0.80, 0.10, 0.92), true, true)
	_sig_red_on = Dice.unlit_material(Color(3.6, 0.22, 0.18, 1.0), false, false)
	_sig_yel_on = Dice.unlit_material(Color(3.6, 2.55, 0.22, 1.0), false, false)
	_sig_grn_on = Dice.unlit_material(Color(0.22, 3.4, 0.55, 1.0), false, false)
	_sig_off = Dice.unlit_material(Color(0.11, 0.10, 0.12, 1.0), false, false)
	_mat_red.render_priority = 2
	_mat_green.render_priority = 2
	_mat_grey.render_priority = 2
	_mat_edge.render_priority = 3
	_mat_stripe.render_priority = 2
	_ring_inner = _make_ring(0.05, 1.2)
	_ring_band = _make_ring(1.2, 3.2)
	_ring_border = _make_ring(3.15, 3.32)

	var p := MeshKit.Parts.new()
	var g := Dice.paint_code(0xffc81e, Dice.Finish.PAINT, 0)
	p.wedge(Vector3(0, 0, 0), Vector3(0.9, 0.3, 0.9), g, Quaternion(Vector3.RIGHT, -PI * 0.5))
	p.box(Vector3(0, 0.85, 0), Vector3(0.36, 1.15, 0.32), g)
	_pin_mesh = p.bake()

static func _make_ring(inner: float, outer: float, sides: int = 32) -> ArrayMesh:
	var buf := MeshKit.MeshBuf.new()
	for i in range(sides):
		var a0 := float(i) * TAU / float(sides)
		var a1 := float(i + 1) * TAU / float(sides)
		var p0 := Vector3(cos(a0) * inner, 0, sin(a0) * inner)
		var p1 := Vector3(cos(a0) * outer, 0, sin(a0) * outer)
		var p2 := Vector3(cos(a1) * outer, 0, sin(a1) * outer)
		var p3 := Vector3(cos(a1) * inner, 0, sin(a1) * inner)
		var s := buf.add_vertex(p0, Vector3.UP, Vector2.ZERO)
		buf.add_vertex(p1, Vector3.UP, Vector2.RIGHT)
		buf.add_vertex(p2, Vector3.UP, Vector2.ONE)
		buf.add_vertex(p3, Vector3.UP, Vector2.DOWN)
		buf.add_tri(s, s + 1, s + 2)
		buf.add_tri(s, s + 2, s + 3)
	var mesh := ArrayMesh.new()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = buf.verts
	arr[Mesh.ARRAY_NORMAL] = buf.normals
	arr[Mesh.ARRAY_INDEX] = buf.indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh

func _alloc_id() -> int:
	_next_id += 1
	return _next_id

func seats_taken() -> int:
	var c := 0
	for p in aboard:
		if p != null:
			c += 1
	return c

func is_full() -> bool:
	return seats_taken() >= SEATS

func riders() -> Array[Person]:
	var out: Array[Person] = []
	for p in aboard:
		if p != null:
			out.append(p)
	return out

func is_slowmo() -> bool:
	return dial != null

func plan_segment(seg: StreetBuilder.SegmentData) -> void:
	planner.plan(seg.start_s(), StreetBuilder.SEG_LENGTH, seg.doorways)

func _near_intersection(s: float, margin: float = 12.0) -> bool:
	for ix in intersections:
		if absf(ix.s - s) < margin:
			return true
	return false

func _pick_vehicle() -> Vehicles.Design:
	match location:
		GameRules.Location.MAKATI:
			return LocationModels.random_makati_vehicle(_dice)
		GameRules.Location.COASTAL:
			return LocationModels.random_coastal_vehicle(_dice)
		_:
			return Vehicles.random_from_library(_dice)

func populate(seg: StreetBuilder.SegmentData) -> void:
	for info in seg.intersections:
		var ix_s := float(info["s"])
		var exists := false
		for old in intersections:
			if absf(old.s - ix_s) < 2.0:
				exists = true
				break
		if not exists:
			var ix := Intersection.new(ix_s, info["gantry"], int(info["dir"]), float(info["phase"]))
			_apply_intersection_lights(ix)
			intersections.append(ix)

	for spot in seg.spots:
		if spot.s < 30.0:
			continue
		if not planner.pavement_clear(spot.s, spot.side, 2.0 if spot.kind == &"vendor" else 0.0):
			continue
		var crowded := people.size() > 85
		if spot.kind == &"vendor" and _dice.chance(0.28 if crowded else 0.65):
			_spawn_stall(spot)
		elif not crowded and _dice.chance(0.45):
			_spawn_walker(spot)
		elif _dice.chance(0.45):
			_spawn_prop(spot)

	var s := seg.start_s() + _dice.rangef(3.0, 12.0)
	while s < seg.start_s() + StreetBuilder.SEG_LENGTH:
		var side := _dice.sign_i()
		var in_lot := (seg.lot_side != 0 and s > seg.lot_from - 70.0 and s < seg.lot_to + 50.0)
		var park_chance := 0.22 if location == GameRules.Location.MAKATI else 0.32
		if s > 40.0 and _dice.chance(park_chance) and planner.parking_clear(s, side, 3.8) and not in_lot and not _near_intersection(s, 14.0):
			var d := _pick_vehicle()
			var park_dir := -side if GameRules.location_oncoming(location) else 1
			spawn_traffic(s, float(side) * (road.half_width(s) - d.width * 0.5 - 0.15), park_dir, true, d)
		s += _dice.rangef(8.0, 16.0)
	assign_destinations(seg)

func depopulate(before_s: float) -> void:
	planner.forget(before_s)
	intersections = intersections.filter(func(ix: Intersection) -> bool: return ix.s >= before_s - 15.0)
	var keep_cc: Array[CrossCar] = []
	for cc in cross_cars:
		if cc.s < before_s - 15.0 or absf(cc.lateral) > 34.0 or not cc.actor.intact:
			for r in cc.riders:
				_release_person(r)
				people.erase(r)
			if cc.actor.intact:
				cc.actor.release()
		else:
			keep_cc.append(cc)
	cross_cars = keep_cc
	var keep_p: Array[Person] = []
	for p in people:
		if p.s < before_s and p.state not in [&"seated", &"board", &"dive", &"fly"] and p.vehicle == null:
			_release_person(p)
		else:
			keep_p.append(p)
	people = keep_p

	var keep_t: Array[Traffic] = []
	for t in traffic:
		if t.s < before_s - 20.0 or t.s > drive.s + 500.0:
			for r in t.riders:
				_release_person(r)
				people.erase(r)
			t.actor.release()
		else:
			keep_t.append(t)
	traffic = keep_t

	var keep_st: Array[StallSite] = []
	for st in stalls:
		if st.s < before_s:
			for r in st.people:
				_release_person(r)
				people.erase(r)
			st.actor.release()
		else:
			keep_st.append(st)
	stalls = keep_st

	var keep_pr: Array[Dictionary] = []
	for pr in props:
		if float(pr["s"]) < before_s:
			(pr["actor"] as MeshKit.BreakableActor).release()
		else:
			keep_pr.append(pr)
	props = keep_pr

	var keep_br: Array[Dictionary] = []
	for br in broken_actors:
		var a: MeshKit.BreakableActor = br["actor"]
		if float(br["s"]) < before_s or a.broken_time > 6.5:
			a.release()
		else:
			keep_br.append(br)
	broken_actors = keep_br

func clear_riders() -> void:
	dial = null
	dial_fare = null
	for r in riders():
		if r.fare != null and r.fare.seat >= 0:
			aboard[r.fare.seat] = null
		if r.fare != null and r.fare.destination != null:
			r.fare.destination.claimed = false
		_release_person(r)
		people.erase(r)

func dismiss_hailers() -> void:
	for p in people:
		if p.state == &"hail":
			p.state = &"walk"
			p.home_state = &"walk"
			p.fare = null
			p.partner = null
			_drop_badge(p)

func clear_lot(s0: float, s1: float, side: int) -> void:
	var keep_p: Array[Person] = []
	for p in people:
		if p.state not in [&"seated", &"board", &"dive", &"fly"] and p.vehicle == null and p.s > s0 and p.s < s1 and p.lateral * float(side) > road.half_width(p.s) - 2.5:
			_release_person(p)
		else:
			keep_p.append(p)
	people = keep_p

	var keep_pr: Array[Dictionary] = []
	for pr in props:
		var ps := float(pr["s"])
		var a: MeshKit.BreakableActor = pr["actor"]
		if ps > s0 and ps < s1 and a.intact:
			var proj := road.project(a.pos.x, a.pos.z, ps)
			if proj.y * float(side) > road.half_width(ps) - 2.5:
				a.release()
				continue
		keep_pr.append(pr)
	props = keep_pr

	var keep_t: Array[Traffic] = []
	for t in traffic:
		if t.s > s0 and t.s < s1 and t.actor.intact:
			for r in t.riders:
				_release_person(r)
				people.erase(r)
			t.actor.release()
		else:
			keep_t.append(t)
	traffic = keep_t

	var keep_cc: Array[CrossCar] = []
	for cc in cross_cars:
		if cc.s > s0 and cc.s < s1 and cc.actor.intact:
			for r in cc.riders:
				_release_person(r)
				people.erase(r)
			cc.actor.release()
		else:
			keep_cc.append(cc)
	cross_cars = keep_cc

# --- Tutorial rewind helpers ------------------------------------------------

func traffic_state() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for t in traffic:
		out.append({
			"t": t, "s": t.s, "lat": t.lateral, "tlat": t.target_lateral,
			"spd": t.speed, "cspd": t.cur_speed, "hold": t.hold,
		})
	return out

func restore_traffic(saved: Array[Dictionary]) -> void:
	for item in saved:
		var t: Traffic = item["t"]
		if t.parked or not t.actor.intact or t not in traffic:
			continue
		t.s = float(item["s"])
		t.lateral = float(item["lat"])
		t.target_lateral = float(item["tlat"])
		t.speed = float(item["spd"])
		t.cur_speed = float(item.get("cspd", t.speed))
		t.hold = float(item["hold"])
		t.yielding = false
		var h := road.at(t.s).heading + (0.0 if t.direction > 0 else PI)
		t.actor.move(road.point(t.s, t.lateral), h, 0.0)

func discard_person(p: Person) -> void:
	_release_person(p)
	people.erase(p)
	for i in range(SEATS):
		if aboard[i] == p:
			aboard[i] = null

func restage_hailer(old: Person, p_s: float, p_lat: float, p_yaw: float, fare: GameRules.Fare) -> Person:
	discard_person(old)
	var p := _new_person(old.look, &"hail", p_s, p_lat, p_yaw)
	p.yaw = p_yaw
	p.phase = old.phase
	p.home_state = &"hail"
	p.fare = GameRules.Fare.new(fare.tier, fare.role, null, fare.scale)
	_create_badge(p)
	return p

func reseat(p: Person, fare: GameRules.Fare, seat: int) -> void:
	dial = null
	dial_fare = null
	_release_person(p)
	p.fare = fare
	fare.seat = seat
	aboard[seat] = p
	if fare.destination != null:
		fare.destination.claimed = true
	p.state = &"seated"
	p.time = 0.0
	p.outcome = &"none"
	if p not in people:
		people.append(p)
	var spot := _seat_spot_for(p)
	var s_pos: Vector3 = spot["pos"] if not spot.is_empty() else JeepneyModel.cabin_seat_pos(JeepneyModel.cabin_side(seat), 0.0, p.look.height)
	var s_yaw: float = float(spot["yaw"]) if not spot.is_empty() else JeepneyModel.cabin_yaw(JeepneyModel.cabin_side(seat))
	p.actor = Characters.RiggedActor.new(p.look, shell, s_pos, s_yaw, p.id, false)
	p.actor.pitch = 0.0

func replan(from_s: float, p_seed: int) -> void:
	_dice = Dice.new((p_seed * 31 + 5) & 0x7FFFFFFF)
	planner.replan(from_s, Dice.new((p_seed * 17 + 3) & 0x7FFFFFFF))

func reseed(p_seed: int) -> void:
	_dice = Dice.new((p_seed * 31 + 5) & 0x7FFFFFFF)
	planner.reseed(Dice.new((p_seed * 17 + 3) & 0x7FFFFFFF))

func summon_hailer(role: GameRules.Role, value: int, ahead: float = 60.0) -> Person:
	var at_s := drive.s + ahead
	var side := 1 if _dice.chance(0.5) else -1
	var p := _spawn_hailer(at_s, side, value, GameRules.Role.HUSBAND if role == GameRules.Role.WIFE else role)
	if role == GameRules.Role.HUSBAND or role == GameRules.Role.WIFE:
		var w := _spawn_hailer(at_s + 1.1, side, value, GameRules.Role.WIFE)
		p.partner = w
		w.partner = p
		_drop_badge(w)
	return p

func hop_out(p: Person) -> void:
	var side := _dice.sign_f()
	eject(p, -drive.forward() * 0.5 + drive.left() * side, &"hop")

# --- Spawning ---------------------------------------------------------------

func _new_person(look: Characters.Look, state: StringName, s: float, lateral: float, yaw: float) -> Person:
	var pid := _alloc_id()
	var pos := road.surface(s, lateral)
	var actor := Characters.RiggedActor.new(look, root, pos, yaw, pid, true)
	var p := Person.new(pid, look, actor, state, s, lateral)
	p.yaw = yaw
	p.phase = _dice.next_float() * 10.0
	people.append(p)
	return p

func _spawn_walker(spot: GameRules.Spot) -> void:
	var look := Characters.Look.local(_dice)
	var lat := spot.lateral + float(spot.side) * _dice.rangef(0.0, 0.5)
	var st := &"walk" if _dice.chance(0.55) else (&"stand" if _dice.chance(0.5) else &"chat")
	var dir := _dice.sign_f()
	var h := road.at(spot.s).heading + (0.0 if dir > 0.0 else PI)
	var p := _new_person(look, st, spot.s, lat, h)
	p.dir = dir
	p.speed = _dice.rangef(0.9, 1.6)
	p.home_state = st
	if st != &"walk":
		p.yaw = road.at(spot.s).heading - float(spot.side) * PI * 0.5 + _dice.rangef(-0.5, 0.5)

func _spawn_stall(spot: GameRules.Spot, design: Vendors.StallDesign = null) -> void:
	if design == null:
		design = Vendors.random_stall(_dice)
	var lat := float(spot.side) * (road.half_width(spot.s) + 0.8 + design.footprint.z)
	var pos := road.surface(spot.s, lat)
	var yaw := road.at(spot.s).heading + (-PI * 0.5 if spot.side > 0 else PI * 0.5)
	var sid := _alloc_id()
	var actor := MeshKit.BreakableActor.new(design.blueprint, root, pos, yaw, &"stall", sid, false, true)
	var site := StallSite.new(sid, design, actor, spot.s, spot.side)
	stalls.append(site)

	var place_fn := func(st_seat: Vehicles.Seat, st_name: StringName) -> void:
		var world := pos + Basis(Vector3.UP, yaw) * st_seat.pos
		var proj := road.project(world.x, world.z, spot.s)
		var person := _new_person(Characters.Look.local(_dice), st_name, proj.x, proj.y, yaw + st_seat.yaw)
		person.anchor = Vector3(world.x, road.surface_height(proj.x, proj.y), world.z)
		person.crowd_of = site
		person.home_state = st_name
		site.people.append(person)

	place_fn.call(design.vendor, &"vend")
	for seat in design.crowd:
		if _dice.chance(0.75):
			place_fn.call(seat, &"chat" if _dice.chance(0.5) else &"stand")

func _spawn_prop(spot: GameRules.Spot, design: Vendors.PropDesign = null, lat_override: float = NAN) -> void:
	if design == null:
		if location == GameRules.Location.MAKATI:
			design = LocationModels.random_bgc_prop(_dice)
		elif location == GameRules.Location.COASTAL:
			design = Vendors.random_critter(_dice) if _dice.chance(0.18) else LocationModels.random_coastal_prop(_dice)
		else:
			design = Vendors.random_critter(_dice) if _dice.chance(0.22) else Vendors.random_prop(_dice)
	var lat := float(spot.side) * (road.half_width(spot.s) + 1.4) if is_nan(lat_override) else lat_override
	var pos := road.surface(spot.s, lat)
	var yaw := _dice.rangef(-PI, PI)
	var pid := _alloc_id()
	var actor := MeshKit.BreakableActor.new(design.blueprint, root, pos, yaw, &"prop", pid, false, true)
	props.append({"actor": actor, "s": spot.s, "id": pid})

func spawn_traffic(s: float, lat: float, dir: int, parked: bool = false, design: Vehicles.Design = null) -> Traffic:
	if design == null:
		design = _pick_vehicle()
	var h := road.at(s).heading + (PI if dir < 0 else 0.0)
	var pos := road.point(s, lat)
	var tid := _alloc_id()
	var actor := MeshKit.BreakableActor.new(design.blueprint, root, pos, h, &"traffic", tid, not parked, true)
	var spd := 0.0 if parked else _dice.rangef(design.speed_min, design.speed_max)
	var t := Traffic.new(tid, design, actor, s, lat, spd, dir)
	t.parked = parked
	traffic.append(t)

	for i in range(design.seats.size()):
		if parked and (i > 0 or _dice.chance(0.65)):
			continue
		if i > 0 and _dice.chance(0.3):
			continue
		var seat := design.seats[i]
		var look := Characters.Look.local(_dice)
		var p := _new_person(look, &"ride", s, lat, h + seat.yaw)
		p.vehicle = t
		p.seat_def = seat
		p.home_state = seat.pose
		t.riders.append(p)
	return t

func _spawn_hailer(s: float, side: int, value: int, role: GameRules.Role) -> Person:
	var lat := float(side) * (road.half_width(s) + 0.45)
	var look := Characters.Look.local(_dice) if role == GameRules.Role.LOCAL else Characters.Look.special(role, _dice)
	var facing := road.at(s).heading + (-PI * 0.5 if side > 0 else PI * 0.5)
	var p := _new_person(look, &"hail", s, lat, facing)
	p.fare = GameRules.Fare.new(value, role, null, GameRules.location_fare_scale(location))
	p.home_state = &"hail"
	_create_badge(p)
	return p

func _create_badge(p: Person) -> void:
	if p.fare == null:
		return
	var b := Node3D.new()
	var cnt := p.fare.coins()
	var w := float(cnt - 1) * 0.36
	var coin_mesh := JeepneyModel.build_coin_mesh()
	for i in range(cnt):
		var cmi := MeshInstance3D.new()
		cmi.mesh = coin_mesh
		cmi.position = Vector3(-w * 0.5 + float(i) * 0.36, 0, 0)
		cmi.rotation.x = PI * 0.5
		cmi.scale = Vector3(5.0, 5.0, 5.0)
		b.add_child(cmi)
	var lbl := Label3D.new()
	lbl.text = "₱%d" % p.fare.value
	lbl.font = load("res://assets/fonts/Anton-Regular.ttf")
	lbl.font_size = 72
	lbl.outline_size = 22
	lbl.outline_modulate = Color(0.08, 0.06, 0.1)
	lbl.modulate = Color(1.0, 0.86, 0.22)
	lbl.pixel_size = 0.0055
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.shaded = false
	lbl.no_depth_test = false
	lbl.position = Vector3(0.0, 0.42, 0.0)
	b.add_child(lbl)
	if p.fare.is_special():
		var col := Color(1.0, 0.31, 0.56)
		match p.fare.role:
			GameRules.Role.BACKPACKER: col = Color(0.18, 0.82, 0.63)
			GameRules.Role.FREE_SPIRIT: col = Color(0.18, 0.85, 0.35)
			GameRules.Role.VETERAN: col = Color(0.42, 0.48, 0.23)
		var smi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.19
		sm.height = 0.38
		smi.mesh = sm
		smi.material_override = Dice.unlit_material(col)
		smi.position = Vector3(w * 0.5 + 0.42, 0.02, 0)
		b.add_child(smi)
	root.add_child(b)
	p.badge_node = b

	var r := Node3D.new()
	r.visible = false
	var mi_in := MeshInstance3D.new()
	mi_in.name = "Inner"
	mi_in.mesh = _ring_inner
	mi_in.material_override = _mat_red
	r.add_child(mi_in)
	var mi_band := MeshInstance3D.new()
	mi_band.name = "Band"
	mi_band.mesh = _ring_band
	mi_band.material_override = _mat_green
	r.add_child(mi_band)
	var mi_edge := MeshInstance3D.new()
	mi_edge.mesh = _ring_border
	mi_edge.material_override = _mat_edge
	r.add_child(mi_edge)
	root.add_child(r)
	p.ring_node = r

func _drop_badge(p: Person) -> void:
	if is_instance_valid(p.badge_node):
		p.badge_node.queue_free()
	p.badge_node = null
	if is_instance_valid(p.ring_node):
		p.ring_node.queue_free()
	p.ring_node = null

func _release_person(p: Person) -> void:
	_drop_badge(p)
	if p.fare != null:
		pending_fares = pending_fares.filter(func(d): return d["fare"] != p.fare)
	broken_people.erase(p)
	p.actor.release()

# --- Destinations -----------------------------------------------------------

func assign_destinations(seg: StreetBuilder.SegmentData) -> void:
	var keep: Array[Dictionary] = []
	for item in pending_fares:
		var fare: GameRules.Fare = item["fare"]
		var target_s: float = item["target_s"]
		var side: int = item["side"]
		if target_s >= seg.start_s() + StreetBuilder.SEG_LENGTH:
			keep.append(item)
			continue
		var best: GameRules.Doorway = null
		var best_d := 1e9
		for d in seg.doorways:
			if d.claimed:
				continue
			var bonus := 0.0 if (d.is_fare and d.side == side) else (40.0 if d.is_fare else 100.0)
			var dist := absf(d.s - target_s) + bonus
			if dist < best_d:
				best_d = dist
				best = d
		if best != null:
			best.claimed = true
			fare.destination = best
			if fare.partner != null and fare.partner.destination == null:
				fare.partner.destination = best
		else:
			keep.append(item)
	pending_fares = keep

func _choose_destination(fare: GameRules.Fare) -> void:
	if fare.partner != null and fare.partner.destination != null:
		fare.destination = fare.partner.destination
		return
	var target := drive.s + (_dice.rangef(85.0, 115.0) if short_trips else GameRules.Fare.distance(fare.tier, _dice))
	var side := _dice.sign_i()
	pending_fares.append({"fare": fare, "target_s": target, "side": side})
	for seg in segments_ref.values():
		if seg.start_s() + StreetBuilder.SEG_LENGTH > target:
			assign_destinations(seg)

# --- Simulation Step --------------------------------------------------------

func step(dt: float, t: float, cam_pos: Vector3, real_dt: float = -1.0) -> void:
	happenings.clear()
	_vendor_calls()
	_maybe_spawn_hailers()
	_maybe_spawn_traffic()
	_update_panic(dt)
	_update_traffic(dt)
	_update_intersections(dt)
	_update_people(dt, t)
	_update_seating(dt)
	_update_dial(real_dt if real_dt >= 0.0 else dt)
	_update_broken(dt)
	_update_markers(t, cam_pos)
	_update_pins(t)

func _vendor_calls() -> void:
	if not _dice.chance(0.005):
		return
	for st in stalls:
		if st.actor.intact and st.design.call_sfx != &"none" and absf(st.s - drive.s) < 35.0:
			happenings.append(GameRules.Happening.new(&"call", st.actor.pos, 0, String(st.design.call_sfx)))
			return

func _maybe_spawn_hailers() -> void:
	while not planner.hails.is_empty() and planner.hails[0].s < drive.s + 140.0:
		var hail := planner.hails[0]
		if scripted and hail.s > drive.s + 60.0:
			break
		planner.hails.remove_at(0)
		if hail.s < drive.s + 60.0 or scripted:
			continue
		var p := _spawn_hailer(hail.s, hail.side, hail.value, hail.role)
		if hail.role == GameRules.Role.HUSBAND:
			_husband = p
		elif hail.role == GameRules.Role.WIFE and _husband != null:
			_husband.partner = p
			p.partner = _husband
			_drop_badge(p)
			_husband = null

func _maybe_spawn_traffic() -> void:
	if manoeuvring:
		return
	var moving := 0
	for t in traffic:
		if not t.parked and t.actor.intact:
			moving += 1
	var max_moving := 16 if location == GameRules.Location.MAKATI else 14
	if moving > max_moving:
		return
	var ahead := drive.s + _dice.rangef(110.0, 185.0)
	var hw := road.half_width(ahead)
	var oncoming := GameRules.location_oncoming(location)
	if location == GameRules.Location.MAKATI:
		var dir := -1 if _dice.chance(0.5) else 1
		var spawn_s := ahead + (60.0 if dir < 0 else 0.0)
		var lane_sign := -1.0 if dir > 0 else 1.0
		var outer_lat := lane_sign * clampf(hw * 0.72 + _dice.rangef(-0.35, 0.35), 4.4, hw - 1.35)
		var start_passing := _dice.chance(0.10)
		var spawn_lat := (lane_sign * clampf(hw * 0.28 + _dice.rangef(-0.25, 0.25), 1.6, 2.5)) if start_passing else outer_lat
		for o in traffic:
			if o.actor.intact and absf(o.s - spawn_s) < 16.0 and absf(o.lateral - spawn_lat) < 2.2:
				return
		var t := spawn_traffic(spawn_s, spawn_lat, dir, false)
		t.home_lane = outer_lat
		if start_passing:
			t.pass_timer = _dice.rangef(1.2, 1.8)
			t.pass_speed = clampf(t.design.speed_max * 1.65, 22.0, 29.0)
		else:
			t.pass_cooldown = _dice.rangef(1.5, 4.5)
	elif oncoming and _dice.chance(0.5):
		spawn_traffic(ahead + 60.0, _dice.rangef(1.4, hw - 1.3), -1, false)
	else:
		var lane := _dice.rangef(-hw + 1.3, -1.2) if oncoming else _dice.rangef(-hw + 1.1, hw - 1.1)
		spawn_traffic(ahead, lane, 1, false)

func _update_panic(dt: float) -> void:
	var force := absf(drive.slip_rate) * 0.25 + absf(drive.slip) * 0.9 + absf(drive.steer) * 0.25 + (0.35 if drive.drifting else 0.0)
	if drive.scraped:
		force += 1.2
	panic += (clampf(force, 0.0, 1.0) - panic) * (1.0 - exp(-dt * (8.0 if force > panic else 1.6)))

# --- Collisions (called from Jeepney Area3D.body_entered) -------------------

func on_jeep_hit_body(body: Node3D) -> void:
	if not body.has_meta("owner_kind"):
		return
	var kind: StringName = body.get_meta("owner_kind")
	var id: int = int(body.get_meta("owner_id"))
	var vel := drive.velocity()

	match kind:
		&"person":
			for p in people:
				if p.id == id:
					if p.state in [&"dive", &"fly", &"seated", &"board", &"ragdoll", &"getup"]:
						return
					if p.state == &"hail":
						ledger.missed_dives += 1
					hit_person(p, vel * 0.9 + Vector3(0, 9.5, 0) + _side_kick(p.actor.pos) * 3.0, true)
					return
		&"traffic":
			var imp_tag := 2 if GameRules.location_impact_scale(location) > 1.2 else 1
			for t in traffic:
				if t.id == id and t.actor.intact:
					_charge(t.id, false, t.actor.pos)
					_smash_breakable(t.actor, vel * 0.95 + Vector3(0, 7.5, 0) + _side_kick(t.actor.pos) * 4.0,
						Vector3(_dice.rangef(-6, 6), _dice.rangef(-8, 8), _dice.rangef(-6, 6)))
					for r in t.riders:
						hit_person(r, vel * 1.05 + Vector3(0, 11.0, 0) + _side_kick(r.actor.pos) * 3.0, true)
						r.vehicle = null
					t.riders.clear()
					happenings.append(GameRules.Happening.new(&"crash", t.actor.pos, imp_tag, "KRASH!"))
					return
			for cc in cross_cars:
				if cc.id == id and cc.actor.intact:
					_charge(cc.id, false, cc.actor.pos)
					_smash_breakable(cc.actor, vel * 0.95 + Vector3(0, 8.0, 0) + _side_kick(cc.actor.pos) * 4.5,
						Vector3(_dice.rangef(-6, 6), _dice.rangef(-8, 8), _dice.rangef(-6, 6)))
					for r in cc.riders:
						hit_person(r, vel * 1.05 + Vector3(0, 11.0, 0) + _side_kick(r.actor.pos) * 3.0, true)
						r.vehicle = null
					cc.riders.clear()
					happenings.append(GameRules.Happening.new(&"crash", cc.actor.pos, imp_tag, "KRASH!"))
					return
		&"stall":
			for st in stalls:
				if st.id == id and st.actor.intact:
					_charge(st.id, false, st.actor.pos)
					_smash_breakable(st.actor, vel * 0.8 + Vector3(0, 8.0, 0) + _side_kick(st.actor.pos) * 3.0,
						Vector3(_dice.rangef(-8, 8), _dice.rangef(-8, 8), _dice.rangef(-8, 8)))
					happenings.append(GameRules.Happening.new(&"smash", st.actor.pos, 2 if GameRules.location_impact_scale(location) > 1.2 else 1, "BLAG!"))
					for r in st.people:
						r.crowd_of = null
						if r.state in [&"vend", &"chat", &"stand"]:
							r.state = &"walk"
							r.home_state = &"walk"
					return
		&"prop":
			for pr in props:
				if int(pr["id"]) == id:
					var a: MeshKit.BreakableActor = pr["actor"]
					if a.intact:
						_charge(id, false, a.pos)
						_smash_breakable(a, vel * 0.85 + Vector3(0, 6.0, 0) + _side_kick(a.pos) * 3.0,
							Vector3(_dice.rangef(-9, 9), _dice.rangef(-9, 9), _dice.rangef(-9, 9)))
						happenings.append(GameRules.Happening.new(&"bonk", a.pos, 2 if GameRules.location_impact_scale(location) > 1.2 else 1, "BONK!"))
					return

func _side_kick(pos: Vector3) -> Vector3:
	var d := pos - drive.center()
	var l := drive.left()
	var lat := d.x * l.x + d.z * l.z
	return l * (1.0 if lat >= 0.0 else -1.0)

func _charge(obj_id: int, is_person: bool, pos: Vector3) -> void:
	var amt := GameRules.location_hit_charge(location)
	var charged := ledger.hit(obj_id, amt)
	if charged > 0:
		for r in riders():
			if r.fare == null:
				continue
			var was_p := r.fare.peaceful
			r.fare.witness(is_person)
			if was_p and not r.fare.peaceful:
				happenings.append(GameRules.Happening.new(&"gasp", drive.rear()))
			if r.fare.role == GameRules.Role.VETERAN and r.fare.carnage % 4 == 1:
				happenings.append(GameRules.Happening.new(&"oorah", drive.rear()))
		happenings.append(GameRules.Happening.new(&"charge", pos, -charged))

func hit_person(p: Person, kick: Vector3, do_charge: bool) -> void:
	p.state = &"ragdoll"
	p.time = 0.0
	_drop_badge(p)
	if do_charge:
		_charge(p.id, true, p.actor.pos)
		if p.fare != null:
			ledger.bowled += 1
	p.actor.shatter(root, kick, Vector3(_dice.rangef(-9, 9), _dice.rangef(-5, 5), _dice.rangef(-9, 9)))
	if p not in broken_people:
		broken_people.append(p)
	happenings.append(GameRules.Happening.new(&"ouch", p.actor.pos, 0, _dice.pick(["ARAY!", "WAAH!", "OOF!", "ARAY KO!"])))

func _smash_breakable(actor: MeshKit.BreakableActor, kick: Vector3, spin: Vector3) -> void:
	actor.shatter(root, kick, spin)
	broken_actors.append({"actor": actor, "s": drive.s})
	_enforce_debris_budget()

func _enforce_debris_budget() -> void:
	var total := 0
	for br in broken_actors:
		total += (br["actor"] as MeshKit.BreakableActor).bodies.size()
	while total > MAX_DEBRIS and not broken_actors.is_empty():
		var old: Dictionary = broken_actors.pop_front()
		var a: MeshKit.BreakableActor = old["actor"]
		total -= a.bodies.size()
		a.release()

# --- Traffic AI -------------------------------------------------------------

func _jeep_span() -> Vector2:
	var rear := drive.rear()
	var rear_lat := road.project(rear.x, rear.z, drive.s - Drive.TO_REAR).y
	return Vector2(minf(drive.lateral, rear_lat) - Drive.WIDTH * 0.5, maxf(drive.lateral, rear_lat) + Drive.WIDTH * 0.5)

func _clamp_makati_side(t: Traffic, lat: float, hw: float) -> float:
	var half := t.design.width * 0.5
	var outer_lim := maxf(hw - half - 0.3, 1.8)
	var inner_lim := half + 0.35
	if t.direction > 0:
		return clampf(lat, -outer_lim, -inner_lim)
	return clampf(lat, inner_lim, outer_lim)

func _swing_bands(s: float, hw: float) -> Array[Vector2]:
	var bands: Array[Vector2] = []
	for p in people:
		if p.state == &"hail" and s > p.s + GameRules.Planner.PICKUP_CURB_LO and s < p.s + GameRules.Planner.PICKUP_CURB_HI:
			# Makati hailer clearance is handled predictively by _rider_gap_directive!
			if location == GameRules.Location.MAKATI:
				continue
			var side := 1 if p.lateral > 0.0 else -1
			var inner := float(side) * (hw - GameRules.Planner.SWING_BAND)
			bands.append(Vector2(inner, hw + 1.0) if side > 0 else Vector2(-hw - 1.0, inner))
	for r in riders():
		if r.fare != null and r.fare.destination != null:
			var door := r.fare.destination
			if s > door.s - DROP_ZONE - 2.0 and s < door.s + GameRules.Planner.DROP_AFTER:
				var inner := float(door.side) * (hw - GameRules.Planner.SWING_BAND)
				bands.append(Vector2(inner, hw + 1.0) if door.side > 0 else Vector2(-hw - 1.0, inner))
	return bands

func on_honk() -> Dictionary:
	if drive == null or road == null:
		return {"moved": 0, "horn": &""}
	var moved := 0
	var reply_horn: StringName = &""
	var jlat := drive.lateral
	var two_way := GameRules.location_oncoming(location)
	for t in traffic:
		if not t.actor.intact or t.parked:
			continue
		var ahead := t.s - drive.s
		if ahead < -6.0 or ahead > 72.0:
			continue
		var hw := road.half_width(t.s)
		var half := t.design.width * 0.5
		var lim := maxf(hw - half - 0.25, 0.5)
		var flee_lat := 0.0
		if two_way:
			# Stay strictly on this car's legal side of the centerline: pick outer or inner lane farthest from jeepney!
			var side_sign := -1.0 if t.direction > 0 else 1.0
			var outer_opt := side_sign * lim
			var inner_opt := side_sign * (half + 0.4)
			flee_lat = outer_opt if absf(outer_opt - jlat) >= absf(inner_opt - jlat) else inner_opt
		else:
			var flee_side := 1.0
			if t.lateral > jlat + 0.35:
				flee_side = 1.0
			elif t.lateral < jlat - 0.35:
				flee_side = -1.0
			else:
				flee_side = 1.0 if (lim - jlat) >= (jlat + lim) else -1.0
			flee_lat = flee_side * lim
		t.flee_lateral = flee_lat
		t.target_lateral = t.flee_lateral
		t.startled = 2.6
		t.pass_timer = 0.0
		t.pass_speed = 0.0
		t.pass_cooldown = maxf(t.pass_cooldown, 4.0)
		moved += 1
		if reply_horn == &"" and ahead > 4.0 and ahead < 48.0 and absf(t.lateral - jlat) < 3.6:
			reply_horn = t.design.horn

	for cc in cross_cars:
		if not cc.actor.intact:
			continue
		var ahead := cc.s - drive.s
		if ahead < -4.0 or ahead > 58.0:
			continue
		var to_jeep := (jlat - cc.lateral) * float(cc.dir)
		if to_jeep > 2.2 and to_jeep < 16.0:
			# Approaching the jeepney's path: brake to yield!
			cc.startled = 1.65
			cc.brake = true
			moved += 1
		elif to_jeep <= 2.2 and to_jeep > -5.5:
			# Already crossing in front: hurry out of the way!
			cc.startled = 1.35
			cc.brake = false
			cc.speed = maxf(cc.speed, 17.5)
			moved += 1
	return {"moved": moved, "horn": reply_horn}

func _update_traffic(dt: float) -> void:
	var jspan := _jeep_span()
	var is_makati := location == GameRules.Location.MAKATI
	var two_way := GameRules.location_oncoming(location)

	# Process moving vehicles FRONT-TO-BACK in each direction so braking, speeding up,
	# and lane changes chain cleanly through trailing traffic on the same frame!
	var fwd_cars: Array[Traffic] = []
	var rev_cars: Array[Traffic] = []
	for t in traffic:
		if not t.actor.intact or t.parked:
			continue
		if t.direction > 0:
			fwd_cars.append(t)
		else:
			rev_cars.append(t)
	fwd_cars.sort_custom(func(a: Traffic, b: Traffic) -> bool: return a.s > b.s)
	rev_cars.sort_custom(func(a: Traffic, b: Traffic) -> bool: return a.s < b.s)

	var ordered: Array[Traffic] = []
	ordered.append_array(fwd_cars)
	ordered.append_array(rev_cars)

	for t in ordered:
		_step_traffic_car(t, dt, jspan, is_makati, two_way)

	for t in traffic:
		if not t.actor.intact:
			continue
		var q := Basis(Vector3.UP, t.actor.yaw)
		for r in t.riders:
			var seat := r.seat_def
			var drop := 0.0 if seat.pose == &"stand" else (0.86 * r.look.height - 0.12)
			r.actor.move(t.actor.pos + q * seat.pos - Vector3(0, drop, 0), t.actor.yaw + seat.yaw, dt)
			r.s = t.s

func _car_front_state(t: Traffic, test_lat: float, jspan: Vector2, is_makati: bool) -> Dictionary:
	# Returns nearest vehicle/cross-car/jeepney gap & speed ahead in `test_lat`.
	var half := t.design.width * 0.5
	var len_half := t.design.length * 0.5
	var best_gap := 999.0
	var best_spd := 999.0
	var best_is_parked := false
	var side_blocked := false

	for o in traffic:
		if o == t or not o.actor.intact:
			continue
		var o_half := o.design.width * 0.5
		var o_len_half := o.design.length * 0.5
		var min_lat_sep := half + o_half + 0.35
		# Respect both current lateral and target lateral of vehicles ahead (chained decisions!)
		var lat_near := absf(o.lateral - test_lat) < min_lat_sep or absf(o.target_lateral - test_lat) < min_lat_sep
		var ds_center := (o.s - t.s) * float(t.direction)
		var bumper_gap := ds_center - (len_half + o_len_half)
		if lat_near:
			if bumper_gap > -1.5 and bumper_gap < best_gap:
				best_gap = maxf(bumper_gap, 0.0)
				best_spd = 0.0 if o.parked else (o.cur_speed if o.direction == t.direction else -o.cur_speed)
				best_is_parked = o.parked
			if absf(ds_center) < (len_half + o_len_half + 2.8):
				side_blocked = true
		# Check swept path if changing lanes laterally across `o`
		elif absf(test_lat - t.lateral) > 0.45 and absf(ds_center) < (len_half + o_len_half + 2.4):
			var lo := minf(t.lateral, test_lat) - half - 0.3
			var hi := maxf(t.lateral, test_lat) + half + 0.3
			if o.lateral + o_half > lo and o.lateral - o_half < hi:
				side_blocked = true

	# Yield to Makati intersection cross-traffic cars currently crossing our path ahead!
	if is_makati:
		for cc in cross_cars:
			if not cc.actor.intact:
				continue
			var ds_cc := (cc.s - t.s) * float(t.direction) - len_half - 1.5
			if ds_cc > 0.0 and ds_cc < 26.0 and absf(cc.lateral - test_lat) < half + 3.2:
				if ds_cc < best_gap:
					best_gap = ds_cc
					best_spd = 0.0

	# Same-way jeepney ahead in `test_lat` (prevents rear-ending the player!)
	if t.direction > 0:
		var overlaps_j := (test_lat + half + 0.55 > jspan.x and test_lat - half - 0.55 < jspan.y)
		var j_gap := (drive.s - Drive.TO_REAR) - (t.s + len_half)
		if overlaps_j and j_gap > -2.5 and j_gap < best_gap:
			best_gap = maxf(j_gap, 0.0)
			best_spd = drive.speed

	return {
		"gap": best_gap,
		"spd": best_spd,
		"parked": best_is_parked,
		"side_blocked": side_blocked,
	}

func _rider_gap_directive(t: Traffic, outer_front: Dictionary) -> Dictionary:
	# Predictive ETA-based clearance for hailing riders on Makati / BGC:
	# - Cars that can clear past the rider BEFORE the jeepney arrives speed up early
	#   (staying in the outer lane if clear ahead, or pulling into the inner passing lane if blocked).
	# - Cars that would otherwise arrive right as you reach the rider yield smoothly until
	#   you pass `p.s + 2.5`, then immediately resume so the gap closes right after you pass!
	var mode := &"none"
	var want_spd := t.speed
	var prefer_pass := false
	var p_side := -t.direction
	var j_spd := maxf(drive.speed, 8.0)

	for p in people:
		if p.state != &"hail":
			continue
		if (1 if p.lateral > 0.0 else -1) != p_side:
			continue
		var j_to_p := p.s - drive.s
		if j_to_p < -3.0 or j_to_p > 78.0:
			continue
		var ds_to_p := (p.s - t.s) * float(t.direction)
		# Already well past the hailer
		if ds_to_p < -10.0:
			continue
		var t_jeep := maxf(j_to_p, 0.0) / j_spd
		var pred_ds := ds_to_p - t.speed * t_jeep # predicted remaining distance to hailer at jeepney arrival (negative = past hailer)
		# Will this car land inside the hailer pickup pocket [-12m, +13m] around when the jeepney arrives?
		if pred_ds > -12.0 and pred_ds < 14.0:
			var need_dist := ds_to_p + 13.0
			var req_spd := need_dist / maxf(t_jeep, 0.35)
			var max_sprint := clampf(t.design.speed_max * 1.72, 23.0, 30.0)
			if req_spd <= max_sprint and ds_to_p < 46.0 and t_jeep > 0.55:
				# Can clear cleanly BEFORE the jeepney gets there -> sprint early!
				mode = &"clear"
				want_spd = clampf(maxf(req_spd + 3.5, t.design.speed_max * 1.50), 20.0, 30.0)
				if float(outer_front["gap"]) < 24.0:
					prefer_pass = true
					want_spd = clampf(maxf(want_spd, float(outer_front["spd"]) + 11.0), 22.0, 30.0)
				break
			elif ds_to_p > 3.5:
				# Cannot beat the jeepney past the rider -> yield smoothly so gap stays open until jeepney passes!
				mode = &"yield"
				var hold_dist := maxf(ds_to_p - 12.5, 0.0)
				want_spd = clampf(hold_dist / maxf(t_jeep + 0.35, 0.45), 0.5, t.speed * 0.72)
				break
		elif ds_to_p > 3.0 and ds_to_p < 14.0 and j_to_p > -2.5 and j_to_p < 22.0:
			# Right behind the hailer as jeepney arrives: stay polite until jeepney clears
			mode = &"yield"
			want_spd = minf(want_spd, 2.0)
			break

	return {"mode": mode, "spd": want_spd, "prefer_pass": prefer_pass}

func _safe_follow_speed(free_spd: float, cur_spd: float, gap: float, lead_spd: float) -> float:
	if gap >= 900.0:
		return free_spd
	var safe_gap := 3.4 + maxf(cur_spd, 0.0) * 0.52
	if gap <= 2.2:
		return 0.0 if lead_spd <= 0.5 else minf(free_spd, maxf(lead_spd * 0.4, 0.0))
	if gap < safe_gap:
		var k := clampf((gap - 2.2) / maxf(safe_gap - 2.2, 0.5), 0.0, 1.0)
		var target := lerpf(maxf(lead_spd - 2.5, 0.0), maxf(lead_spd, 0.0), k)
		return minf(free_spd, target)
	if gap < safe_gap * 2.1 and lead_spd < free_spd:
		var k2 := clampf((gap - safe_gap) / maxf(safe_gap * 1.1, 1.0), 0.0, 1.0)
		return minf(free_spd, lerpf(maxf(lead_spd, 0.0), free_spd, k2))
	return free_spd

func _step_traffic_car(t: Traffic, dt: float, jspan: Vector2, is_makati: bool, two_way: bool) -> void:
	var hw := road.half_width(t.s)
	var half := t.design.width * 0.5
	var outer_lim := maxf(hw - half - 0.3, 1.6)
	var inner_lim := half + 0.35
	var lane_sign := -1.0 if t.direction > 0 else 1.0
	var min_lat := (-outer_lim) if (two_way and t.direction > 0) else (inner_lim if two_way else -outer_lim)
	var max_lat := (-inner_lim) if (two_way and t.direction > 0) else outer_lim

	t.pass_cooldown = maxf(t.pass_cooldown - dt, 0.0)
	if t.startled > 0.0:
		t.startled = maxf(t.startled - dt, 0.0)
	if t.pass_timer > 0.0:
		t.pass_timer = maxf(t.pass_timer - dt, 0.0)

	# Preferred home/outer lane & passing lane
	var outer_lat := clampf(t.home_lane, min_lat, max_lat)
	if is_makati and absf(outer_lat) < 3.6:
		outer_lat = clampf(lane_sign * clampf(hw * 0.72, 4.4, outer_lim), min_lat, max_lat)
		t.home_lane = outer_lat
	var pass_lat := clampf(lane_sign * clampf(hw * 0.28, 1.75, 2.35), min_lat, max_lat)

	# Evaluate outer lane state & predictive Makati rider-gap directive
	var outer_state := _car_front_state(t, outer_lat, jspan, is_makati)
	var gap_dir := _rider_gap_directive(t, outer_state) if (is_makati and t.startled <= 0.0) else {"mode": &"none", "spd": t.speed, "prefer_pass": false}

	# Build candidate lateral options inside legal bounds [min_lat, max_lat]
	var cands: Array[float] = []
	if is_makati:
		cands.append(outer_lat)
		cands.append(pass_lat)
		cands.append(clampf(lane_sign * outer_lim, min_lat, max_lat))
		cands.append(clampf(lane_sign * inner_lim, min_lat, max_lat))
	else:
		cands.append(clampf(t.target_lateral, min_lat, max_lat))
		cands.append(clampf(t.lateral, min_lat, max_lat))
		cands.append(clampf(t.lateral - 2.3, min_lat, max_lat))
		cands.append(clampf(t.lateral + 2.3, min_lat, max_lat))
		cands.append(min_lat)
		cands.append(max_lat)

	var ahead_j := t.s - drive.s
	var jmid := (jspan.x + jspan.y) * 0.5
	var bands := _swing_bands(t.s, hw)

	var best_lat := clampf(t.target_lateral, min_lat, max_lat)
	var best_spd := t.speed
	var best_score := -1e9
	var best_is_pass := false

	for cand in cands:
		var st := outer_state if (is_makati and absf(cand - outer_lat) < 0.05) else _car_front_state(t, cand, jspan, is_makati)
		var fgap: float = st["gap"]
		var fspd: float = st["spd"]
		var side_blk: bool = st["side_blocked"]
		var is_pass_cand := is_makati and absf(cand - pass_lat) < 0.55

		# Free-road target speed in this candidate lane
		var v_free := t.speed
		if is_pass_cand:
			var lead_ref := float(outer_state["spd"]) if float(outer_state["gap"]) < 26.0 else t.speed
			v_free = clampf(maxf(t.design.speed_max * 1.65, maxf(lead_ref, 0.0) + 11.0), 22.0, 30.0)
			if t.pass_speed > v_free:
				v_free = t.pass_speed
		if gap_dir["mode"] == &"clear":
			if bool(gap_dir["prefer_pass"]) and is_pass_cand:
				v_free = maxf(v_free, float(gap_dir["spd"]))
			elif not bool(gap_dir["prefer_pass"]) and not is_pass_cand:
				v_free = maxf(v_free, float(gap_dir["spd"]))
		elif gap_dir["mode"] == &"yield" and not is_pass_cand:
			v_free = minf(v_free, float(gap_dir["spd"]))
		elif t.startled > 0.0 and t.direction > 0:
			v_free = maxf(v_free, t.design.speed_max * 1.22)
		elif t.direction > 0 and ahead_j > 2.0 and ahead_j < 20.0 and (cand + half + 0.6 > jspan.x and cand - half - 0.6 < jspan.y) and drive.speed > v_free:
			# Jeepney closing right behind us in this lane -> speed up if clear ahead!
			v_free = clampf(maxf(v_free, drive.speed + 2.0), t.speed, t.design.speed_max * 1.35)

		var cand_spd := _safe_follow_speed(v_free, t.cur_speed, fgap, fspd)
		var score := 0.0

		# 1. Reward achievable speed & clear lane ahead
		score += cand_spd * 2.2
		score += minf(fgap, 28.0) * 0.45

		# 2. Avoid side-swiping adjacent cars or the jeepney!
		var changing := absf(cand - t.lateral) > 0.45
		if changing and side_blk:
			score -= 95.0
		if changing and _lane_change_hits_jeep(t, cand, jspan):
			score -= 130.0

		# 3. Avoid overlapping the jeepney's path!
		var j_margin := 0.65 if is_makati else SWERVE_MARGIN
		var hits_j_lat := (cand + half + j_margin > jspan.x and cand - half - j_margin < jspan.y)
		var j_near := (ahead_j > -12.0 and ahead_j < (54.0 if t.direction < 0 else 28.0)) if is_makati else (ahead_j > -12.0 and ahead_j < 75.0)
		if hits_j_lat and j_near:
			var urgency := 1.0 - clampf(absf(ahead_j) / 56.0, 0.0, 0.8)
			score -= (140.0 if t.direction < 0 else 85.0) * urgency
		# Never cross through the jeepney's body when close!
		if j_near and ahead_j < (28.0 if is_makati else CROSS_LIMIT) and (t.lateral - jmid) * (cand - jmid) < 0.0:
			score -= 160.0

		# 4. Honk startle: strongly push away from the jeepney's lateral!
		if t.startled > 0.0:
			score += minf(absf(cand - drive.lateral), 7.0) * 14.0
			score -= absf(cand - t.flee_lateral) * 4.0

		# 5. Pickup/drop-off swing bands (Barangay/Coastal pickups + all drop-offs)
		for b in bands:
			if cand + half + 0.5 > b.x and cand - half - 0.5 < b.y:
				score -= 42.0

		# 6. Makati lane discipline: prefer outer lane unless passing, dodging, or clearing a rider!
		if is_makati:
			var outer_blocked := float(outer_state["gap"]) < 20.0 and (bool(outer_state["parked"]) or float(outer_state["spd"]) < t.speed - 0.8)
			if absf(cand - outer_lat) < 0.25:
				score += 18.0
				if gap_dir["mode"] == &"clear" and bool(gap_dir["prefer_pass"]):
					score -= 28.0
			elif is_pass_cand:
				if gap_dir["mode"] == &"clear" and bool(gap_dir["prefer_pass"]):
					score += 24.0
				elif outer_blocked and (t.pass_timer > 0.0 or t.pass_cooldown <= 0.0):
					score += 8.0
				elif t.pass_timer > 0.0:
					# Stay in passing lane briefly until clear to merge back, don't linger!
					score += 2.0
				else:
					# Unnecessary middle-lane cruising penalty
					score -= 24.0
			else:
				# Emergency shoulder edges: only used when both main lane centers are threatened
				score -= 12.0

		# 7. Mild hysteresis to prevent jittery lane flipping
		score -= absf(cand - t.target_lateral) * 0.9

		if score > best_score:
			best_score = score
			best_lat = cand
			best_spd = cand_spd
			best_is_pass = is_pass_cand

	# Track Makati passing state cleanly so cars burst past and vacate the middle lane quickly!
	if is_makati:
		if best_is_pass and t.pass_timer <= 0.0:
			t.pass_timer = 1.35
			t.pass_speed = maxf(best_spd, 23.0)
		elif not best_is_pass and absf(t.lateral - pass_lat) < 0.8 and t.pass_timer <= 0.0:
			t.pass_cooldown = _dice.rangef(3.0, 6.0)
			t.pass_speed = 0.0

	t.target_lateral = clampf(best_lat, min_lat, max_lat)

	# Honk warning from oncoming cars directly ahead
	if t.direction < 0 and ahead_j > 0.0 and ahead_j < 22.0 and absf(t.lateral - drive.lateral) < 2.2 and not t.honked:
		happenings.append(GameRules.Happening.new(&"honk", t.actor.pos, 0, String(t.design.horn)))
		t.honked = true

	# Smooth acceleration & strong emergency braking (prevents rear-ends and pileups!)
	t.hold += ((0.0 if (manoeuvring and absf(t.s - drive.s) < 35.0) else 1.0) - t.hold) * (1.0 - exp(-dt * 3.0))
	var final_want := maxf(best_spd * t.hold, 0.0)
	if final_want > t.cur_speed:
		var accel := 16.0 if (best_is_pass or gap_dir["mode"] == &"clear") else 9.5
		t.cur_speed = minf(t.cur_speed + accel * dt, final_want)
	else:
		var decel := 28.0 if (final_want < t.cur_speed - 5.0) else 16.0
		t.cur_speed = maxf(t.cur_speed - decel * dt, final_want)

	t.s += float(t.direction) * t.cur_speed * dt

	# Crisp lateral steering, always strictly clamped to legal side of the road
	var active_avoid := absf(t.target_lateral - t.lateral) > 0.3
	var lat_rate := SWERVE_RATE * (3.2 if t.startled > 0.0 else (2.5 if (is_makati and active_avoid) else (1.5 if active_avoid else 1.0)))
	var lat_k := 7.5 if t.startled > 0.0 else (5.5 if (is_makati and active_avoid) else 3.2)
	var lstep := (t.target_lateral - t.lateral) * (1.0 - exp(-dt * lat_k))
	t.lateral += clampf(lstep, -lat_rate * dt, lat_rate * dt)
	if two_way:
		t.lateral = _clamp_makati_side(t, t.lateral, hw)

	var wobble := sin(t.s * 0.37 + float(t.id)) * 0.09
	var h := road.at(t.s).heading + (PI if t.direction < 0 else 0.0)
	var pos := road.point(t.s, t.lateral + wobble)
	var lean := (t.target_lateral - t.lateral) * 0.12
	t.actor.move(pos, h - lean * float(t.direction), dt)

func _lane_change_hits_jeep(t: Traffic, dest_lat: float, jspan: Vector2) -> bool:
	var ahead := t.s - drive.s
	if t.direction > 0:
		if ahead < -16.0 or ahead > 14.0:
			return false
	else:
		if ahead < -10.0 or ahead > 42.0:
			return false
	var half := t.design.width * 0.5
	var margin := 0.55
	var lo := minf(t.lateral, dest_lat) - half - margin
	var hi := maxf(t.lateral, dest_lat) + half + margin
	if hi <= jspan.x or lo >= jspan.y:
		return false
	var jmid := (jspan.x + jspan.y) * 0.5
	return absf(dest_lat - jmid) <= absf(t.lateral - jmid) + 0.5 or (t.lateral - jmid) * (dest_lat - jmid) <= 0.0

func _apply_intersection_lights(ix: Intersection) -> void:
	var g: Dictionary = ix.gantry
	if g.is_empty():
		return
	var is_grn := ix.state == &"main_green"
	var is_yel := ix.state == &"main_yellow"
	var is_red := ix.state == &"cross_green"
	for mi in (g["main_red"] as Array):
		if is_instance_valid(mi): (mi as MeshInstance3D).material_override = _sig_red_on if is_red else _sig_off
	for mi in (g["main_yellow"] as Array):
		if is_instance_valid(mi): (mi as MeshInstance3D).material_override = _sig_yel_on if is_yel else _sig_off
	for mi in (g["main_green"] as Array):
		if is_instance_valid(mi): (mi as MeshInstance3D).material_override = _sig_grn_on if is_grn else _sig_off
	for mi in (g["cross_red"] as Array):
		if is_instance_valid(mi): (mi as MeshInstance3D).material_override = _sig_red_on if not is_red else _sig_off
	for mi in (g["cross_green"] as Array):
		if is_instance_valid(mi): (mi as MeshInstance3D).material_override = _sig_grn_on if is_red else _sig_off

func _spawn_cross_car(ix: Intersection) -> void:
	var design := LocationModels.random_makati_vehicle(_dice)
	var start_lat := float(-ix.dir) * 26.0
	var lane_s := ix.s + (2.6 if ix.dir > 0 else -2.6)
	# Ensure a clean dodgeable gap between consecutive cross-traffic cars!
	for o in cross_cars:
		if absf(o.s - lane_s) < 2.0 and absf(o.lateral - start_lat) < 12.5:
			return
	var road_h := road.at(lane_s).heading
	var h := road_h + (PI * 0.5 if ix.dir > 0 else -PI * 0.5)
	var pos := road.point(lane_s, start_lat)
	var cid := _alloc_id()
	var actor := MeshKit.BreakableActor.new(design.blueprint, root, pos, h, &"traffic", cid, true, true)
	var spd := _dice.rangef(10.5, 13.2)
	var cc := CrossCar.new(cid, design, actor, lane_s, start_lat, ix.dir, spd)
	cross_cars.append(cc)

func _update_intersections(dt: float) -> void:
	for ix in intersections:
		ix.cycle_t = fmod(ix.cycle_t + dt, 12.0)
		var next_state := &"main_green" if ix.cycle_t < 4.2 else (&"main_yellow" if ix.cycle_t < 5.4 else &"cross_green")
		if next_state != ix.state:
			ix.state = next_state
			_apply_intersection_lights(ix)
		if ix.state == &"cross_green" and not scripted and not manoeuvring:
			var ahead := ix.s - drive.s
			if ahead > -10.0 and ahead < 165.0:
				ix.spawn_cd -= dt
				if ix.spawn_cd <= 0.0:
					_spawn_cross_car(ix)
					ix.spawn_cd = _dice.rangef(1.35, 1.85)
		else:
			ix.spawn_cd = 0.2

	for cc in cross_cars:
		if not cc.actor.intact:
			continue
		var spd := cc.speed
		if cc.startled > 0.0:
			cc.startled = maxf(cc.startled - dt, 0.0)
			if cc.brake:
				spd = 0.0
		cc.lateral += float(cc.dir) * spd * dt
		var road_h := road.at(cc.s).heading
		var h := road_h + (PI * 0.5 if cc.dir > 0 else -PI * 0.5)
		var pos := road.point(cc.s, cc.lateral)
		cc.actor.move(pos, h, dt)

# --- People & Boarding & Flight ---------------------------------------------

func _horiz(a: Vector3, b: Vector3) -> float:
	var dx := a.x - b.x
	var dz := a.z - b.z
	return sqrt(dx * dx + dz * dz)

func _update_people(dt: float, t: float) -> void:
	var rear := drive.rear()
	for p in people:
		p.time += dt
		match p.state:
			&"walk":
				p.s += p.dir * p.speed * dt
				var h := road.at(p.s).heading + (0.0 if p.dir > 0.0 else PI)
				p.actor.move(road.surface(p.s, p.lateral), h, dt)
				Characters.apply_named_pose(&"walk", t + p.phase, 1.0, p.actor.pose_quats)
			&"stand", &"chat", &"vend":
				var pos := p.anchor if p.crowd_of != null else road.surface(p.s, p.lateral)
				p.actor.move(pos, p.yaw, dt)
				Characters.apply_named_pose(p.state, t + p.phase, 0.0, p.actor.pose_quats)
			&"ride":
				Characters.apply_named_pose(p.home_state, t + p.phase, 1.0, p.actor.pose_quats)
			&"hail":
				_update_hailer(p, rear, dt, t)
			&"dive":
				_update_dive(p, dt, t)
			&"board":
				_update_boarding(p, dt, t)
			&"seated":
				_update_seated(p, dt, t)
			&"fly":
				_update_flight(p, dt, t)
			&"getup":
				var k := clampf(p.time / 0.7, 0.0, 1.0)
				p.actor.pitch = -1.5 * (1.0 - k) * (1.0 - k)
				p.actor.move(p.actor.pos, p.yaw, dt)
				Characters.apply_named_pose(&"stand", t, 0.0, p.actor.pose_quats)
				if p.time > 0.7:
					p.state = &"fist"
					p.time = 0.0
					p.actor.pitch = 0.0
			&"fist":
				p.yaw = atan2(drive.center().x - p.actor.pos.x, drive.center().z - p.actor.pos.z)
				p.actor.move(p.actor.pos, p.yaw, dt)
				Characters.apply_named_pose(&"fist", t, 1.0, p.actor.pose_quats)
				if p.time > 1.5:
					p.state = &"walk"
					var proj := road.project(p.actor.pos.x, p.actor.pos.z, p.s)
					var hw := road.half_width(proj.x)
					p.s = proj.x
					p.lateral = (hw + 0.8 if proj.y >= 0.0 else -(hw + 0.8)) if absf(proj.y) < hw + 0.3 else proj.y
					p.dir = _dice.sign_f()
					p.speed = _dice.rangef(1.0, 1.6)
		if p.actor.intact:
			p.actor.apply_pose()

func _update_hailer(p: Person, rear: Vector3, dt: float, t: float) -> void:
	var d := _horiz(p.actor.pos, rear)
	var approach := 1.0 - clampf(d / 40.0, 0.0, 1.0)
	Characters.apply_named_pose(&"hail", t + p.phase, approach, p.actor.pose_quats)
	if d < 30.0:
		p.yaw = atan2(drive.center().x - p.actor.pos.x, drive.center().z - p.actor.pos.z)
	p.actor.move(road.surface(p.s, p.lateral), p.yaw, dt)
	var toward := p.actor.pos - rear
	var rv := drive.rear_velocity()
	var lat_toward := (toward.x * rv.x + toward.z * rv.z) / maxf(sqrt(toward.x * toward.x + toward.z * toward.z), 0.01)
	var swinging := drive.is_swinging() and absf(drive.slip) > 0.2
	var prev := p.prev_dist
	p.prev_dist = d
	var closest := d >= prev or lat_toward < 2.5 or d < 2.4
	var staged := forced_dive != &"" and d < DIVE_COMMIT + 1.5 and d >= prev
	if staged or (d < DIVE_COMMIT and swinging and closest and lat_toward > -4.0):
		_launch_dive(p, d)
	elif d < DIVE_NEAR - 0.2:
		ledger.missed_dives += 1
		hit_person(p, drive.velocity() * 0.9 + Vector3(0, 9.0, 0) + _side_kick(p.actor.pos) * 3.0, true)
	elif p.s < drive.s - 25.0:
		p.state = &"walk"
		p.home_state = &"walk"
		_drop_badge(p)
		p.dir = 1.0
		if p.partner != null:
			p.partner.partner = null

func _launch_dive(p: Person, dist: float) -> void:
	var forced := forced_dive
	forced_dive = &""
	var diving_in := 0
	for q in people:
		if q.state == &"dive" and q.outcome == &"board":
			diving_in += 1
	var no_room := seats_taken() + diving_in >= SEATS
	if forced != &"":
		p.outcome = &"bounce" if (forced == &"board" and no_room) else forced
	elif dist < DIVE_NEAR:
		p.outcome = &"bowled"
	elif dist > DIVE_FAR:
		p.outcome = &"short"
	elif no_room:
		p.outcome = &"bounce"
	else:
		p.outcome = &"board"
	p.state = &"dive"
	p.time = 0.0
	var off := p.actor.pos - drive.rear()
	var l := drive.left()
	p.board_side = 1 if (off.x * l.x + off.z * l.z) >= 0.0 else -1
	p.flight_from = p.actor.pos + Vector3(0, 0.86 * p.look.height, 0)
	p.flight_time = 0.36 + dist * 0.04
	_drop_badge(p)
	if p.outcome == &"board":
		last_jumping = p
		happenings.append(GameRules.Happening.new(&"dive", p.actor.pos, 1, "board"))
	else:
		happenings.append(GameRules.Happening.new(&"dive", p.actor.pos, 0, ""))
	if p.outcome == &"bowled":
		ledger.missed_dives += 1
		hit_person(p, drive.velocity() * 0.9 + Vector3(0, 10.0, 0) + _side_kick(p.actor.pos) * 2.0, true)

func _update_dive(p: Person, dt: float, t: float) -> void:
	var k := clampf(p.time / p.flight_time, 0.0, 1.0)
	var door := drive.rear() + Vector3(0, 1.0, 0)
	if p.outcome == &"board":
		var local := Vector3(float(p.board_side) * 0.14, BOARD_CATCH.y, BOARD_CATCH.z)
		var catch_w := drive.center() + Basis(Vector3.UP, drive.heading()) * local
		var start_f := p.flight_from - Vector3(0, 0.86 * p.look.height, 0)
		var feet := start_f.lerp(catch_w, k) + Vector3(0, sin(k * PI) * 0.72, 0)
		var jump_y := atan2(catch_w.x - start_f.x, catch_w.z - start_f.z)
		var end_y := drive.heading() - float(p.board_side) * 0.28
		var yaw := lerp_angle(jump_y, end_y, Characters.smooth((k - 0.2) / 0.8))
		p.actor.pitch = 0.42 * sin(k * PI) + 0.28 * k
		p.actor.move(feet, yaw, dt)
		Characters.apply_named_pose(&"dive" if k < 0.5 else &"catch", t, clampf((k - 0.5) * 2.0, 0.0, 1.0), p.actor.pose_quats)
		if k >= 1.0:
			_board_person(p, local)
		return

	var target := door
	if p.outcome == &"short":
		var sh := p.flight_from.lerp(door, 0.55)
		target = Vector3(sh.x, 0.1 + 0.86 * p.look.height, sh.z)
	var pos := p.flight_from.lerp(target, k) + Vector3(0, sin(k * PI) * 1.4, 0)
	var yaw := atan2(target.x - p.flight_from.x, target.z - p.flight_from.z)
	p.actor.pitch = 1.35 * sin(k * PI * 0.5)
	p.actor.move(pos - Vector3(0, 0.86 * p.look.height, 0), yaw, dt)
	Characters.apply_named_pose(&"dive", t, 1.0, p.actor.pose_quats)
	if k < 1.0:
		return
	p.actor.pitch = 0.0
	if p.outcome == &"bounce":
		happenings.append(GameRules.Happening.new(&"full", door, 0, "PUNO!"))
		hit_person(p, drive.velocity() * 0.4 - drive.forward() * 6.0 + Vector3(0, 6.0, 0), false)
		ledger.missed_dives += 1
	else:
		happenings.append(GameRules.Happening.new(&"splat", p.actor.pos, 0, "SPLAT!"))
		hit_person(p, drive.velocity() * 0.15 + Vector3(0, 2.5, 0), false)
		ledger.missed_dives += 1

func _free_seat(p: Person) -> int:
	var c_l := 0
	var c_r := 0
	for i in range(SEATS):
		if aboard[i] != null:
			if i < JeepneyModel.PER_SIDE: c_l += 1
			else: c_r += 1
	var side := 1 if c_l <= c_r else -1
	if p.partner != null:
		for i in range(SEATS):
			if aboard[i] == p.partner:
				var ps := JeepneyModel.cabin_side(i)
				if (c_l if ps > 0 else c_r) < JeepneyModel.PER_SIDE:
					side = ps
				break
	if (c_l if side > 0 else c_r) >= JeepneyModel.PER_SIDE:
		side = -side
	var start_i := 0 if side > 0 else JeepneyModel.PER_SIDE
	for i in range(start_i, start_i + JeepneyModel.PER_SIDE):
		if aboard[i] == null:
			return i
	return -1

func _board_person(p: Person, start_local: Vector3) -> void:
	var seat := _free_seat(p)
	if seat < 0 or p.fare == null:
		return
	p.fare.seat = seat
	aboard[seat] = p
	boardings_count += 1
	p.boarded_order = boardings_count
	last_boarded = p
	p.actor.release()
	p.state = &"board"
	p.board_from = start_local
	p.board_yaw = -float(p.board_side) * 0.28
	p.board_pitch = 0.28
	p.actor = Characters.RiggedActor.new(p.look, shell, p.board_from, p.board_yaw, p.id, false)
	p.actor.pitch = p.board_pitch
	p.time = 0.0

	if p.partner != null and p.partner.state in [&"seated", &"board"] and p.partner.fare != null:
		p.fare.partner_aboard = true
		p.partner.fare.partner_aboard = true
		p.fare.partner = p.partner.fare
		p.partner.fare.partner = p.fare

	_choose_destination(p.fare)
	happenings.append(GameRules.Happening.new(&"board", drive.rear(), p.fare.value, "BAYAD PO!"))

func _seat_spot_for(p: Person) -> Dictionary:
	if p.fare == null or p.fare.seat < 0:
		return {}
	var side := JeepneyModel.cabin_side(p.fare.seat)
	var bench: Array[Person] = []
	for i in range(SEATS):
		var q = aboard[i]
		if q != null and JeepneyModel.cabin_side(i) == side and q.state in [&"seated", &"board"]:
			bench.append(q)
	bench.sort_custom(func(a: Person, b: Person) -> bool: return a.boarded_order < b.boarded_order)
	var zs := JeepneyModel.cabin_bench_zs(bench.size())
	var idx := bench.find(p)
	if idx < 0:
		return {}
	return {
		"pos": JeepneyModel.cabin_seat_pos(side, zs[idx], p.look.height),
		"yaw": JeepneyModel.cabin_yaw(side),
		"side": side,
		"crowd": float(bench.size()) / float(JeepneyModel.PER_SIDE),
	}

func _update_boarding(p: Person, dt: float, t: float) -> void:
	var spot := _seat_spot_for(p)
	if spot.is_empty():
		p.state = &"seated"
		p.actor.pitch = 0.0
		return
	var bt := p.time
	var h := p.look.height
	var step_p := BOARD_STEP - Vector3(0, 0.14 * h, 0)
	var stoop := 0.22 * h
	var inside := BOARD_INSIDE - Vector3(0, stoop, 0)
	var s_pos: Vector3 = spot["pos"]
	var s_yaw: float = spot["yaw"]
	var aisle_z := lerpf(BOARD_INSIDE.z, s_pos.z, 0.72)

	if bt < 0.45:
		var k := Characters.smooth(bt / 0.45)
		p.actor.pitch = p.board_pitch * (1.0 - k)
		p.actor.move(p.board_from.lerp(step_p, k), p.board_yaw * (1.0 - k), dt)
		Characters.apply_named_pose(&"catch", t, k, p.actor.pose_quats)
	elif bt < 0.95:
		var k := Characters.smooth((bt - 0.45) / 0.5)
		p.actor.pitch = 0.0
		p.actor.move(step_p.lerp(inside, k) - Vector3(0, sin(k * PI) * 0.1 * h, 0), 0.0, dt)
		Characters.apply_named_pose(&"stoop", t, k, p.actor.pose_quats)
	elif bt < 1.4:
		var k := Characters.smooth((bt - 0.95) / 0.45)
		p.actor.pitch = 0.0
		p.actor.move(Vector3(0, JeepneyModel.DECK - stoop, lerpf(BOARD_INSIDE.z, aisle_z, k)), 0.0, dt)
		Characters.apply_named_pose(&"stoop", t, 1.0, p.actor.pose_quats)
	elif bt < BOARD_TIME:
		var k := Characters.smooth((bt - 1.4) / (BOARD_TIME - 1.4))
		var from := Vector3(0, JeepneyModel.DECK - stoop, aisle_z)
		p.actor.pitch = 0.0
		p.actor.move(from.lerp(s_pos, k), s_yaw * k, dt)
		Characters.apply_named_pose(&"stoop", t, 1.0, _pose_a)
		Characters.apply_named_pose(&"sit", t + p.phase, spot["crowd"], _pose_b)
		Characters.blend_poses(_pose_a, _pose_b, k, p.actor.pose_quats)
	else:
		p.actor.pitch = 0.0
		p.actor.move(s_pos, s_yaw, dt)
		p.state = &"seated"
		p.time = 0.0

func _update_seating(dt: float) -> void:
	var rate := 1.0 - exp(-dt * 4.0)
	for r in riders():
		var spot := _seat_spot_for(r)
		if spot.is_empty():
			continue
		r.crowd_factor = spot["crowd"]
		if r.state == &"seated":
			var target_p: Vector3 = spot["pos"]
			r.actor.move(r.actor.pos.lerp(target_p, rate), spot["yaw"], dt)

func _update_seated(p: Person, _dt: float, t: float) -> void:
	if panic > 0.15:
		Characters.apply_named_pose(&"panic", t + p.phase, panic, p.actor.pose_quats)
	else:
		Characters.apply_named_pose(&"sit", t + p.phase, p.crowd_factor, p.actor.pose_quats)
	if p.fare == null or p.fare.destination == null:
		return
	var door := p.fare.destination
	if drive.s > door.s + GameRules.Planner.DROP_AFTER and dial_fare != p:
		happenings.append(GameRules.Happening.new(&"para", drive.rear(), 0, "PARA!"))
		_emit_reply(p, GameRules.ReplyMood.MISSED, door)
		eject(p, -drive.forward() + drive.left() * _dice.rangef(-0.5, 0.5), &"bail")

# --- Drop-Off Dial & Ejection -----------------------------------------------

func target_angle(door: GameRules.Doorway) -> float:
	var out := drive.left() * float(door.side)
	var fwd := drive.forward()
	var to := door.pos - drive.rear()
	var x := to.x * out.x + to.z * out.z
	var z := to.x * fwd.x + to.z * fwd.z
	return atan2(z, x)

func _update_dial(dt: float) -> void:
	if dial != null:
		var p := dial_fare
		var door := p.fare.destination
		dial.set_target(target_angle(door))
		var expired := dial.advance(dt)
		var held := drive.swing * float(-dial_side) > 0.2
		if expired or not held:
			_release_dial(dial, p, door)
		return
	if not drive.is_swinging():
		return
	var best: Person = null
	var best_d := 1e9
	for r in riders():
		if r.fare == null or r.fare.destination == null:
			continue
		var door := r.fare.destination
		if drive.s > door.s - DROP_ZONE and drive.s < door.s + 4.0 and drive.swing * float(-door.side) > 0.2:
			var dist := absf(door.s - drive.s)
			if dist < best_d:
				best_d = dist
				best = r
	if best != null:
		var door := best.fare.destination
		dial = GameRules.Dial.new(best.fare.tier, drive.swing)
		dial_fare = best
		dial_side = door.side
		happenings.append(GameRules.Happening.new(&"dial", door.pos))

func _release_dial(d: GameRules.Dial, p: Person, door: GameRules.Doorway) -> void:
	var res := d.result()
	dial = null
	dial_fare = null
	var out := drive.left() * float(door.side)
	var fwd := drive.forward()
	var direction := (out * cos(d.arm) + fwd * sin(d.arm)).normalized()
	var outcome := &"miss" if res == GameRules.Dial.Result.MISS else (&"perfect" if res == GameRules.Dial.Result.PERFECT else &"good")
	var group: Array[Person] = [p]
	if p.fare != null and p.fare.partner != null:
		for r in riders():
			if r != p and r.fare == p.fare.partner:
				group.append(r)
	for r in group:
		eject(r, direction, outcome, door)

func eject(p: Person, direction: Vector3, outcome: StringName, door: GameRules.Doorway = null) -> void:
	var fare := p.fare
	if fare != null and fare.seat >= 0:
		aboard[fare.seat] = null
		fare.seat = -1
	p.actor.release()
	var start := drive.rear() + Vector3(0, 1.3, 0)
	p.actor = Characters.RiggedActor.new(p.look, root, start, 0.0, p.id, false)
	p.state = &"fly"
	p.time = 0.0
	p.outcome = outcome
	p.flight_from = start
	p.throw_dir = Vector3(direction.x, 0.0, direction.z).normalized()

	if door != null and outcome != &"miss" and outcome != &"bail" and outcome != &"hop":
		p.flight_to = door.pos + Vector3(0, 0.9, 0) - door.facing * 0.6
		var dist := _horiz(start, p.flight_to)
		p.flight_time = clampf(0.35 + dist * 0.045, 0.4, 0.92)
	else:
		var reach := 5.5 if outcome == &"bail" else (2.6 if outcome == &"hop" else 8.0)
		p.flight_to = start + p.throw_dir * reach + Vector3(0, -1.3 if outcome == &"bail" else -0.2, 0)
		if outcome == &"hop":
			var proj := road.project(p.flight_to.x, p.flight_to.z, drive.s)
			p.flight_to.y = road.surface_height(proj.x, proj.y) + 0.86 * p.look.height
		p.flight_time = clampf(0.3 + reach * 0.05, 0.3, 0.78)

	if fare != null:
		happenings.append(GameRules.Happening.new(&"launch", start, fare.value))
		if outcome != &"bail" and outcome != &"hop":
			happenings.append(GameRules.Happening.new(&"coins", start, fare.value, "win" if (outcome == &"good" or outcome == &"perfect") else "lose"))

func _update_flight(p: Person, dt: float, t: float) -> void:
	var k := clampf(p.time / p.flight_time, 0.0, 1.0)
	var pos := p.flight_from.lerp(p.flight_to, k) + Vector3(0, sin(k * PI) * 1.6, 0)
	var yaw := atan2(p.throw_dir.x, p.throw_dir.z)
	var is_hop := p.outcome == &"hop"
	p.actor.pitch = 0.0 if is_hop else k * 6.5
	p.actor.move(pos - Vector3(0, 0.86 * p.look.height, 0), yaw, dt)
	Characters.apply_named_pose(&"cheer" if is_hop else &"flail", t, 1.0, p.actor.pose_quats)
	if k < 1.0:
		return
	var fare := p.fare
	if p.outcome == &"perfect" or p.outcome == &"good":
		var is_perf := p.outcome == &"perfect"
		var pct := fare.tip_percent() if fare != null else 0
		var paid := ledger.deliver(fare.value, pct, is_perf, fare.is_special()) if (fare != null and pct >= 0) else 0
		happenings.append(GameRules.Happening.new(&"perfect" if is_perf else &"delivered", p.flight_to, paid, "PERFECT!" if is_perf else "SALAMAT!"))
		if fare != null and fare.destination != null:
			_emit_reply(p, GameRules.ReplyMood.DELIGHT if is_perf else GameRules.ReplyMood.THANKS, fare.destination)
			fare.destination.claimed = false
		p.state = &"gone"
		_release_person(p)
	elif p.outcome == &"bail":
		hit_person(p, -drive.forward() * 3.0 + Vector3(0, 3.0, 0), false)
	elif is_hop:
		var land := p.actor.pos
		p.actor.release()
		var proj := road.project(land.x, land.z, drive.s)
		p.s = proj.x
		p.lateral = proj.y
		p.actor = Characters.RiggedActor.new(p.look, root, road.surface(proj.x, proj.y), p.yaw, p.id, false)
		p.state = &"walk"
		p.home_state = &"walk"
		p.dir = _dice.sign_f()
		p.speed = _dice.rangef(1.0, 1.5)
	else:
		ledger.failed_throws += 1
		happenings.append(GameRules.Happening.new(&"miss", p.flight_to, 0, "BLAM!"))
		if fare != null and fare.destination != null:
			_emit_reply(p, GameRules.ReplyMood.ANGRY, fare.destination)
		hit_person(p, -p.throw_dir * 3.0 + Vector3(0, 1.5, 0), false)
	if p.state != &"gone":
		p.fare = null

func _emit_reply(p: Person, mood: GameRules.ReplyMood, door: GameRules.Doorway) -> void:
	happenings.append(GameRules.Happening.new(&"reply", door.pos, door.side, "%d:%d" % [int(mood), int(p.look.role)]))

func _update_broken(dt: float) -> void:
	people = people.filter(func(p: Person) -> bool: return p.state != &"gone")
	for br in broken_actors:
		(br["actor"] as MeshKit.BreakableActor).broken_time += dt

	var keep_bp: Array[Person] = []
	for p in broken_people:
		if p.actor.released:
			continue
		p.actor.broken_time += dt
		if p.actor.broken_time > 2.6 and (p.actor.is_settled() or p.actor.broken_time > 4.8):
			var wpos := p.actor.world_pos()
			p.actor.release()
			if _horiz(wpos, drive.center()) > 85.0:
				people.erase(p)
				continue
			var proj := road.project(wpos.x, wpos.z, p.s)
			p.s = proj.x
			p.lateral = proj.y
			p.yaw = _dice.rangef(-PI, PI)
			p.actor = Characters.RiggedActor.new(p.look, root, road.surface(proj.x, proj.y), p.yaw, p.id, true)
			p.state = &"getup"
			p.time = 0.0
			p.fare = null
		else:
			keep_bp.append(p)
	broken_people = keep_bp

# --- 3D Markers & Pins ------------------------------------------------------

func _update_markers(t: float, cam_pos: Vector3) -> void:
	var full := is_full()
	for p in people:
		if not is_instance_valid(p.badge_node):
			continue
		if p.state != &"hail":
			_drop_badge(p)
			continue
		p.badge_node.position = p.actor.pos + Vector3(0, 2.35 + sin(t * 4.0 + p.phase) * 0.12, 0)
		var to_cam := cam_pos - p.badge_node.position
		p.badge_node.rotation.y = atan2(to_cam.x, to_cam.z)

		var d := _horiz(p.actor.pos, drive.rear())
		if d < 62.0:
			p.ring_node.visible = true
			p.ring_node.position = Vector3(p.actor.pos.x, road.surface_height(p.s, p.lateral) + 0.025, p.actor.pos.z)
			if p.ring_is_full != full:
				p.ring_is_full = full
				(p.ring_node.get_node("Inner") as MeshInstance3D).material_override = _mat_grey if full else _mat_red
				(p.ring_node.get_node("Band") as MeshInstance3D).material_override = _mat_grey if full else _mat_green
		else:
			p.ring_node.visible = false

func _update_pins(t: float) -> void:
	var wanted := {}
	for r in riders():
		if r.fare != null and r.fare.destination != null:
			wanted[r.fare.destination] = true
	for door in _door_pins.keys():
		if not wanted.has(door):
			if is_instance_valid(_door_pins[door]):
				_door_pins[door].queue_free()
			_door_pins.erase(door)
	for door in _chevrons.keys():
		if not wanted.has(door):
			if is_instance_valid(_chevrons[door]):
				_chevrons[door].queue_free()
			_chevrons.erase(door)
	for door in wanted.keys():
		var d: GameRules.Doorway = door
		if not _door_pins.has(d):
			var pin := MeshInstance3D.new()
			pin.mesh = _pin_mesh
			root.add_child(pin)
			_door_pins[d] = pin
		var pin_n: Node3D = _door_pins[d]
		pin_n.position = d.pos + Vector3(0, 3.4 + sin(t * 5.0) * 0.25, 0)
		pin_n.rotation.y = t * 2.2
		if not _chevrons.has(d):
			_chevrons[d] = _build_chevrons(d)

func _build_chevrons(door: GameRules.Doorway) -> Node3D:
	var holder := Node3D.new()
	var buf := MeshKit.MeshBuf.new()
	var s := door.s - DROP_ZONE
	while s < door.s + 1.0:
		var hw := road.half_width(s)
		var pos := road.point(s, float(door.side) * (hw - 1.0), 0.03)
		var h := road.at(s).heading
		for k in [-1, 1]:
			var q := Dice.yaw_quat(h + float(k) * 0.6)
			var off := Basis(Vector3.UP, h) * Vector3(float(k) * 0.32, 0, 0)
			buf.append_unit(MeshKit.unit_shape(&"box"), pos + off, q, Vector3(0.24, 0.015, 0.92), Color.WHITE)
		s += 2.5
	var mesh := ArrayMesh.new()
	buf.add_to_array_mesh(mesh, _mat_stripe, false)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	holder.add_child(mi)
	root.add_child(holder)
	return holder

# --- Title Crash Staging & Burst -------------------------------------------

func stage_title_crash(crash_s: float, side: int) -> void:
	var hw := road.half_width(crash_s)
	var heading := road.at(crash_s).heading
	for i in range(10):
		var at := crash_s + _dice.rangef(-7.0, 1.0)
		var which := side if _dice.chance(0.75) else -side
		var lat := clampf(float(which) * _dice.rangef(2.0, 4.4), -hw - 1.4, hw + 1.4)
		var p := _new_person(Characters.Look.local(_dice), &"stand", at, lat, heading + _dice.rangef(-3.1, 3.1))
		p.home_state = &"stand"
	for i in range(4):
		var k: StringName = Vendors.STALL_KINDS[i % Vendors.STALL_KINDS.size()]
		_spawn_stall(GameRules.Spot.new(crash_s + 1.2 - float(i) * 3.2, side, 0.0, &"vendor"), Vendors.build_stall(k, _dice))
	if location == GameRules.Location.MAKATI:
		spawn_traffic(crash_s - 0.5, clampf(float(side) * 2.5, -hw + 1.4, hw - 1.4), 1, true, LocationModels.build_sports_coupe(_dice))
		spawn_traffic(crash_s + 0.8, clampf(float(side) * 4.5, -hw + 1.4, hw - 1.4), 1, true, LocationModels.build_luxury_suv(_dice))
	elif location == GameRules.Location.COASTAL:
		spawn_traffic(crash_s - 0.5, clampf(float(side) * 2.5, -hw + 1.2, hw - 1.2), 1, true, LocationModels.build_island_scooter(_dice))
		spawn_traffic(crash_s + 0.8, clampf(float(side) * 4.5, -hw + 1.2, hw - 1.2), 1, true, LocationModels.build_surf_van(_dice))
	else:
		spawn_traffic(crash_s - 0.5, clampf(float(side) * 2.5, -hw + 1.0, hw - 1.0), 1, true, Vehicles.build_motorbike(_dice))
		spawn_traffic(crash_s + 0.8, clampf(float(side) * 4.5, -hw + 1.0, hw - 1.0), 1, true, Vehicles.build_etrike(_dice))

func burst_title_tableau(center: Vector3, radius: float) -> Array[Dictionary]:
	var hits: Array[Dictionary] = []
	var carry := drive.velocity() * 0.16
	var make_kick := func(at: Vector3, power: float, outward: float) -> Vector3:
		var away := at - center
		away.y = 0.0
		away = away.normalized() if away.length_squared() > 0.01 else drive.left()
		return carry + away * (power * outward * _dice.rangef(0.6, 1.1)) + Vector3(0, power * _dice.rangef(1.2, 1.8), 0)
	var make_spin := func() -> Vector3:
		return Vector3(_dice.rangef(-8, 8), _dice.rangef(-8, 8), _dice.rangef(-8, 8))

	for t in traffic:
		if t.actor.intact and _horiz(t.actor.pos, center) < radius:
			var at := t.actor.pos
			_smash_breakable(t.actor, make_kick.call(at, 5.5, 0.35), make_spin.call())
			for r in t.riders:
				hit_person(r, make_kick.call(r.actor.pos, 9.0, 0.5), false)
				r.vehicle = null
			t.riders.clear()
			hits.append({"pos": at, "text": "KRASH!"})
	for st in stalls:
		if st.actor.intact and _horiz(st.actor.pos, center) < radius:
			_smash_breakable(st.actor, make_kick.call(st.actor.pos, 6.2, 1.0), make_spin.call())
			hits.append({"pos": st.actor.pos, "text": "BLAG!"})
	for pr in props:
		var a: MeshKit.BreakableActor = pr["actor"]
		if a.intact and _horiz(a.pos, center) < radius:
			_smash_breakable(a, make_kick.call(a.pos, 6.0, 1.0), make_spin.call())
	for p in people:
		if p.actor.intact and p.state not in [&"seated", &"board", &"dive", &"fly", &"ragdoll"] and _horiz(p.actor.pos, center) < radius:
			hit_person(p, make_kick.call(p.actor.pos, 8.2, 1.0), false)
			if _dice.chance(0.35):
				hits.append({"pos": p.actor.pos, "text": _dice.pick(["ARAY!", "WAAH!", "OOF!"])})
	happenings.clear()
	return hits
