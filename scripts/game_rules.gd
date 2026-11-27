class_name GameRules
extends RefCounted

# Pure gameplay rules: Difficulty, Role, Ledger, Fare, Dial, Planner, Replies,
# Records, Flow, Doorway, Spot, and Happening.

enum Difficulty { ONE_WAY, NO_ASSIST, TWO_WAY }

enum Location { BARANGAY, COASTAL, MAKATI }
enum TimePreset { DAWN, DAY, SUNSET, NIGHT, LIVE }

static func location_label(loc: Location) -> String:
	match loc:
		Location.COASTAL: return "ISLAND"
		Location.MAKATI: return "CITY"
		_: return "TOWN"

static func location_short(loc: Location) -> String:
	match loc:
		Location.COASTAL: return "ISLAND"
		Location.MAKATI: return "CITY"
		_: return "TOWN"

static func location_key(loc: Location) -> String:
	match loc:
		Location.COASTAL: return "Coastal"
		Location.MAKATI: return "Makati"
		_: return "Barangay"

static func location_blurb(loc: Location) -> String:
	match loc:
		Location.COASTAL: return "Karst cliffs & surf coast · Same-way · ₱1 hits"
		Location.MAKATI: return "Wide skyline ave · Two-way & signals · 2x fares & hits"
		_: return "Bustling town street · Same-way · ₱1 hits"

static func location_fare_scale(loc: Location) -> int:
	return 2 if loc == Location.MAKATI else 1

static func location_oncoming(loc: Location) -> bool:
	return loc == Location.MAKATI

static func location_road_width(loc: Location) -> float:
	match loc:
		Location.COASTAL: return 11.2
		Location.MAKATI: return 15.2
		_: return 10.5

static func location_windiness(loc: Location) -> float:
	match loc:
		Location.COASTAL: return 1.28
		Location.MAKATI: return 0.55
		_: return 1.0

static func location_hit_charge(loc: Location) -> int:
	return 2 if loc == Location.MAKATI else 1

static func location_impact_scale(loc: Location) -> float:
	return 1.75 if loc == Location.MAKATI else 1.0

static func location_has_intersections(loc: Location) -> bool:
	return loc == Location.MAKATI

static func location_road_style(loc: Location) -> int:
	match loc:
		Location.COASTAL: return 1
		Location.MAKATI: return 2
		_: return 0

static func location_road_tint(loc: Location) -> int:
	match loc:
		Location.COASTAL: return 0x76716a
		Location.MAKATI: return 0x585c66
		_: return 0x625f62

static func time_preset_label(tp: TimePreset) -> String:
	match tp:
		TimePreset.DAWN: return "DAWN"
		TimePreset.DAY: return "DAY"
		TimePreset.SUNSET: return "SUNSET"
		TimePreset.NIGHT: return "NIGHT"
		_: return "LIVE CLOCK"

static func time_preset_hour(tp: TimePreset) -> float:
	match tp:
		TimePreset.DAWN: return 6.2
		TimePreset.DAY: return 11.2
		TimePreset.SUNSET: return 17.75
		TimePreset.NIGHT: return 21.75
		_:
			var d := Time.get_time_dict_from_system()
			return float(d.get("hour", 11)) + float(d.get("minute", 0)) / 60.0 + float(d.get("second", 0)) / 3600.0

static func format_hour(hour: float) -> String:
	var h := fposmod(hour, 24.0)
	var hi := int(floor(h))
	var mi := int(floor((h - float(hi)) * 60.0))
	var ampm := "AM" if hi < 12 else "PM"
	var h12 := hi % 12
	if h12 == 0:
		h12 = 12
	return "%d:%02d %s" % [h12, mi, ampm]

# Smooth continuous 24-hour gradient lighting model: any hour in [0, 24)
# smoothly interpolates sun/moon direction, sky dome, fog, ambient, and night glow.
class TimeOfDay:
	static func _keys() -> Array[Dictionary]:
		return [
			{
				"h": 0.0,
				"sun": Vector3(-0.35, -0.65, 0.35),
				"moon": Vector3(0.32, 0.72, 0.52),
				"sun_col": Dice.hex_color(0x98b8ff),
				"sun_pow": 0.62,
				"amb": Dice.hex_color(0x465282),
				"fill_col": Dice.hex_color(0x6e8ee0),
				"fill_pow": 0.28,
				"sky": Dice.hex_color(0x1b274b),
				"zen": Dice.hex_color(0x090d24),
				"fog_end": 195.0,
				"fog_den": 0.88,
				"night": 1.0,
				"glow": 1.0,
			},
			{
				"h": 5.0,
				"sun": Vector3(-0.78, -0.10, 0.45),
				"moon": Vector3(0.55, 0.35, 0.45),
				"sun_col": Dice.hex_color(0xc898b0),
				"sun_pow": 0.46,
				"amb": Dice.hex_color(0x424064),
				"fill_col": Dice.hex_color(0x8294d8),
				"fill_pow": 0.24,
				"sky": Dice.hex_color(0x463d68),
				"zen": Dice.hex_color(0x141a3e),
				"fog_end": 195.0,
				"fog_den": 0.88,
				"night": 0.85,
				"glow": 0.88,
			},
			{
				"h": 6.2,
				"sun": Vector3(-0.76, 0.26, 0.50),
				"moon": Vector3(0.65, -0.25, 0.40),
				"sun_col": Dice.hex_color(0xffc38c),
				"sun_pow": 0.92,
				"amb": Dice.hex_color(0x887b9c),
				"fill_col": Dice.hex_color(0x9ec0ff),
				"fill_pow": 0.22,
				"sky": Dice.hex_color(0xf7cbb0),
				"zen": Dice.hex_color(0x5c84cc),
				"fog_end": 225.0,
				"fog_den": 0.86,
				"night": 0.14,
				"glow": 0.28,
			},
			{
				"h": 9.0,
				"sun": Vector3(-0.55, 0.72, 0.40),
				"moon": Vector3(0.45, -0.60, 0.35),
				"sun_col": Dice.hex_color(0xfff0d4),
				"sun_pow": 0.96,
				"amb": Dice.hex_color(0x888492),
				"fill_col": Dice.hex_color(0x9fc8ff),
				"fill_pow": 0.18,
				"sky": Dice.hex_color(0xbce2f2),
				"zen": Dice.hex_color(0x3f8fd8),
				"fog_end": 255.0,
				"fog_den": 0.82,
				"night": 0.0,
				"glow": 0.0,
			},
			{
				"h": 12.0,
				"sun": Vector3(-0.40, 0.84, 0.34),
				"moon": Vector3(0.35, -0.78, 0.35),
				"sun_col": Dice.hex_color(0xfff3dc),
				"sun_pow": 0.98,
				"amb": Dice.hex_color(0x8c8892),
				"fill_col": Dice.hex_color(0x9fc8ff),
				"fill_pow": 0.17,
				"sky": Dice.hex_color(0xc2e6f4),
				"zen": Dice.hex_color(0x3a8cd8),
				"fog_end": 258.0,
				"fog_den": 0.82,
				"night": 0.0,
				"glow": 0.0,
			},
			{
				"h": 15.5,
				"sun": Vector3(0.38, 0.68, 0.45),
				"moon": Vector3(-0.45, -0.58, 0.40),
				"sun_col": Dice.hex_color(0xffe6be),
				"sun_pow": 1.0,
				"amb": Dice.hex_color(0x8a8090),
				"fill_col": Dice.hex_color(0x98beff),
				"fill_pow": 0.19,
				"sky": Dice.hex_color(0xd8e0e4),
				"zen": Dice.hex_color(0x4688cf),
				"fog_end": 245.0,
				"fog_den": 0.84,
				"night": 0.0,
				"glow": 0.0,
			},
			{
				"h": 17.75,
				"sun": Vector3(0.70, 0.24, 0.56),
				"moon": Vector3(-0.62, -0.10, 0.45),
				"sun_col": Dice.hex_color(0xff9f58),
				"sun_pow": 1.12,
				"amb": Dice.hex_color(0x765c82),
				"fill_col": Dice.hex_color(0x8ea4ec),
				"fill_pow": 0.23,
				"sky": Dice.hex_color(0xf49d72),
				"zen": Dice.hex_color(0x4e4a96),
				"fog_end": 212.0,
				"fog_den": 0.88,
				"night": 0.22,
				"glow": 0.55,
			},
			{
				"h": 19.2,
				"sun": Vector3(0.75, -0.18, 0.48),
				"moon": Vector3(-0.32, 0.42, 0.62),
				"sun_col": Dice.hex_color(0x989ee0),
				"sun_pow": 0.54,
				"amb": Dice.hex_color(0x3a3b64),
				"fill_col": Dice.hex_color(0x6e88da),
				"fill_pow": 0.25,
				"sky": Dice.hex_color(0x282854),
				"zen": Dice.hex_color(0x0d112a),
				"fog_end": 192.0,
				"fog_den": 0.89,
				"night": 0.88,
				"glow": 0.94,
			},
			{
				"h": 21.75,
				"sun": Vector3(0.45, -0.58, 0.40),
				"moon": Vector3(0.36, 0.66, 0.56),
				"sun_col": Dice.hex_color(0x9cbcff),
				"sun_pow": 0.64,
				"amb": Dice.hex_color(0x485586),
				"fill_col": Dice.hex_color(0x7292e4),
				"fill_pow": 0.28,
				"sky": Dice.hex_color(0x1d2950),
				"zen": Dice.hex_color(0x090f26),
				"fog_end": 198.0,
				"fog_den": 0.88,
				"night": 1.0,
				"glow": 1.0,
			},
		]

	static func sample(hour: float) -> Dictionary:
		var h := fposmod(hour, 24.0)
		var keys := _keys()
		var a: Dictionary = keys[keys.size() - 1]
		var b: Dictionary = keys[0]
		var span := (24.0 - float(a["h"])) + float(b["h"])
		var local := (h - float(a["h"])) if h >= float(a["h"]) else (24.0 - float(a["h"]) + h)
		for i in range(keys.size() - 1):
			var ha := float(keys[i]["h"])
			var hb := float(keys[i + 1]["h"])
			if h >= ha and h <= hb:
				a = keys[i]
				b = keys[i + 1]
				span = maxf(hb - ha, 0.001)
				local = h - ha
				break
		var u := clampf(local / span, 0.0, 1.0)
		var t := u * u * (3.0 - 2.0 * u)
		var sdir: Vector3 = (a["sun"] as Vector3).lerp(b["sun"] as Vector3, t).normalized()
		var mdir: Vector3 = (a["moon"] as Vector3).lerp(b["moon"] as Vector3, t).normalized()
		var night := lerpf(float(a["night"]), float(b["night"]), t)
		# Key directional light smoothly follows the sun by day and the moon by night!
		var light_dir := sdir.lerp(mdir, smoothstep(0.35, 0.72, night)).normalized()
		if light_dir.y < 0.16:
			light_dir.y = 0.16
			light_dir = light_dir.normalized()
		return {
			"sun": sdir,
			"moon": mdir,
			"light_dir": light_dir,
			"sun_col": (a["sun_col"] as Color).lerp(b["sun_col"] as Color, t),
			"sun_pow": lerpf(float(a["sun_pow"]), float(b["sun_pow"]), t),
			"amb": (a["amb"] as Color).lerp(b["amb"] as Color, t),
			"fill_col": (a["fill_col"] as Color).lerp(b["fill_col"] as Color, t),
			"fill_pow": lerpf(float(a["fill_pow"]), float(b["fill_pow"]), t),
			"sky": (a["sky"] as Color).lerp(b["sky"] as Color, t),
			"zen": (a["zen"] as Color).lerp(b["zen"] as Color, t),
			"fog_end": lerpf(float(a["fog_end"]), float(b["fog_end"]), t),
			"fog_den": lerpf(float(a["fog_den"]), float(b["fog_den"]), t),
			"night": night,
			"glow": lerpf(float(a["glow"]), float(b["glow"]), t),
		}

static func difficulty_label(d: Difficulty) -> String:
	match d:
		Difficulty.ONE_WAY: return "ONE-WAY"
		Difficulty.NO_ASSIST: return "NO AUTO-STEER"
		_: return "TWO-WAY"

static func difficulty_key(d: Difficulty) -> String:
	match d:
		Difficulty.ONE_WAY: return "OneWay"
		Difficulty.NO_ASSIST: return "NoAssist"
		_: return "TwoWay"

static func difficulty_assist(d: Difficulty) -> bool:
	return d != Difficulty.NO_ASSIST

static func difficulty_oncoming(d: Difficulty) -> bool:
	return d == Difficulty.TWO_WAY

static func difficulty_blurb(d: Difficulty) -> Array[String]:
	match d:
		Difficulty.ONE_WAY: return ["Same-way traffic.", "The jeepney follows", "the road for you."]
		Difficulty.NO_ASSIST: return ["Same-way traffic.", "No auto-steer: you", "steer every bend."]
		_: return ["Oncoming traffic", "on the same road.", "Good luck."]


enum Role { LOCAL, HUSBAND, WIFE, BACKPACKER, FREE_SPIRIT, VETERAN, DRIVER }


class Doorway:
	var s: float
	var side: int
	var pos: Vector3
	var facing: Vector3
	var width: float
	var shop_name: String
	var claimed: bool = false
	var is_fare: bool = false

	func _init(p_s: float, p_side: int, p_pos: Vector3, p_facing: Vector3, p_w: float, p_name: String) -> void:
		s = p_s; side = p_side; pos = p_pos; facing = p_facing; width = p_w; shop_name = p_name


class Spot:
	var s: float
	var side: int
	var lateral: float
	var kind: StringName

	func _init(p_s: float, p_side: int, p_lat: float, p_kind: StringName) -> void:
		s = p_s; side = p_side; lateral = p_lat; kind = p_kind


class Happening:
	var kind: StringName
	var pos: Vector3
	var value: int
	var text: String

	func _init(k: StringName, p: Vector3, v: int = 0, t: String = "") -> void:
		kind = k; pos = p; value = v; text = t


class Fare:
	var value: int
	var tier: int
	var scale: int = 1
	var role: Role
	var destination: Doorway = null
	var seat: int = -1
	var peaceful: bool = true
	var carnage: int = 0
	var partner_aboard: bool = false
	var partner: Fare = null

	func _init(v: int, r: Role, dest: Doorway = null, p_scale: int = 1) -> void:
		tier = v
		scale = maxi(p_scale, 1)
		value = tier * scale
		role = r
		destination = dest

	func is_special() -> bool:
		return role != Role.LOCAL and role != Role.DRIVER

	func coins() -> int:
		return tier / 10

	# Returns -1 when unpaid (solo Couple), else percentage tip >= 0.
	func tip_percent() -> int:
		match role:
			Role.HUSBAND, Role.WIFE:
				return 50 if partner_aboard else -1
			Role.BACKPACKER:
				return 25
			Role.FREE_SPIRIT:
				return 100 if peaceful else 0
			Role.VETERAN:
				return 5 * carnage
			_:
				return 0

	func witness(is_person: bool) -> void:
		if is_person and role == Role.FREE_SPIRIT:
			peaceful = false
		if role == Role.VETERAN:
			carnage += 1

	static func distance(v: int, dice: Dice) -> float:
		if v == 10:
			return dice.rangef(250.0, 400.0)
		if v == 20:
			return dice.rangef(500.0, 750.0)
		return dice.rangef(900.0, 1300.0)


class Ledger:
	const GOAL := 500
	const PERFECT := 5
	const HIT_CHARGE := 1

	var fare_scale: int = 1
	var goal: int = GOAL
	var pesos: int = 0
	var deliveries: int = 0
	var perfects: int = 0
	var missed_dives: int = 0
	var bowled: int = 0
	var smashed: int = 0
	var damage: int = 0
	var failed_throws: int = 0
	var specials: int = 0
	var tips: int = 0
	var elapsed: float = 0.0
	var _charged := {}

	func set_scale(sc: int) -> void:
		fare_scale = maxi(sc, 1)
		goal = GOAL

	func reset() -> void:
		pesos = 0; deliveries = 0; perfects = 0; missed_dives = 0; bowled = 0
		smashed = 0; damage = 0; failed_throws = 0; specials = 0; tips = 0
		elapsed = 0.0
		_charged.clear()

	func snapshot() -> Dictionary:
		return {
			"fare_scale": fare_scale, "goal": goal,
			"pesos": pesos, "deliveries": deliveries, "perfects": perfects,
			"missed_dives": missed_dives, "bowled": bowled, "smashed": smashed,
			"damage": damage, "failed_throws": failed_throws, "specials": specials,
			"tips": tips, "elapsed": elapsed, "charged": _charged.duplicate(),
		}

	func restore(st: Dictionary) -> void:
		fare_scale = int(st.get("fare_scale", fare_scale))
		goal = int(st.get("goal", GOAL))
		pesos = int(st["pesos"]); deliveries = int(st["deliveries"])
		perfects = int(st["perfects"]); missed_dives = int(st["missed_dives"])
		bowled = int(st["bowled"]); smashed = int(st["smashed"])
		damage = int(st["damage"]); failed_throws = int(st["failed_throws"])
		specials = int(st["specials"]); tips = int(st["tips"])
		elapsed = float(st["elapsed"]); _charged = (st["charged"] as Dictionary).duplicate()

	func is_finished() -> bool:
		return pesos >= goal

	func is_debt() -> bool:
		return pesos < 0

	func tick(dt: float) -> void:
		if not is_finished():
			elapsed += dt

	func hit(obj_id: int, charge: int = HIT_CHARGE) -> int:
		if is_finished() or _charged.has(obj_id):
			return 0
		_charged[obj_id] = true
		var amt := maxi(charge, 1)
		pesos -= amt
		damage += amt
		smashed += 1
		return amt

	func deliver(fare_val: int, tip_pct: int, is_perfect: bool, is_special: bool) -> int:
		var tip := ((fare_val * tip_pct + 50) / 100) + (PERFECT * fare_scale if is_perfect else 0)
		var paid := fare_val + tip
		pesos += paid
		tips += tip
		deliveries += 1
		if is_perfect:
			perfects += 1
		if is_special:
			specials += 1
		return paid

	func medal() -> String:
		if elapsed <= 150.0: return "GOLD"
		if elapsed <= 210.0: return "SILVER"
		if elapsed <= 300.0: return "BRONZE"
		return "PASADO"


class Dial:
	const RANGE := 1.05
	const REAL_TIME := 1.2
	enum Result { PERFECT, GOOD, MISS }

	var arm: float = -RANGE
	var target: float = 0.0
	var wedge: float = 0.36
	var elapsed: float = 0.0
	var forced: int = -1
	var _dir: float = 1.0
	var _speed: float = 3.0

	func _init(fare_value: int, swing_depth: float) -> void:
		wedge = 0.36 if fare_value == 10 else (0.28 if fare_value == 20 else 0.21)
		_speed = 3.0 + float(fare_value - 10) * 0.05 + absf(swing_depth) * 0.6

	func set_target(angle: float) -> void:
		target = clampf(angle, -RANGE, RANGE)

	func advance(dt: float) -> bool:
		elapsed += dt
		arm += _dir * _speed * dt
		if arm > RANGE:
			arm = RANGE - (arm - RANGE)
			_dir = -1.0
		elif arm < -RANGE:
			arm = -RANGE + (-RANGE - arm)
			_dir = 1.0
		return elapsed >= REAL_TIME

	func idle(dt: float) -> void:
		var saved := elapsed
		advance(dt)
		elapsed = saved

	func arm_result() -> Result:
		var err := absf(arm - target)
		if err <= wedge * 0.3:
			return Result.PERFECT
		if err <= wedge:
			return Result.GOOD
		return Result.MISS

	func result() -> Result:
		if forced >= 0:
			return forced as Result
		return arm_result()


class PlannerZone:
	var kind: StringName
	var side: int
	var s: float
	var curb_lo: float
	var curb_hi: float
	var walk_lo: float
	var walk_hi: float

	func _init(k: StringName, sd: int, p_s: float, cl: float, ch: float, wl: float, wh: float) -> void:
		kind = k; side = sd; s = p_s; curb_lo = cl; curb_hi = ch; walk_lo = wl; walk_hi = wh


class PlannedHail:
	var s: float
	var side: int
	var value: int
	var role: Role

	func _init(p_s: float, sd: int, v: int, r: Role) -> void:
		s = p_s; side = sd; value = v; role = r


class Planner:
	const PICKUP_CURB_LO := -12.0
	const PICKUP_CURB_HI := 8.0
	const PICKUP_WALK_LO := -5.0
	const PICKUP_WALK_HI := 4.0
	const DROP_ZONE := 25.0
	const DROP_AFTER := 5.0
	const DROP_WALK_LO := -6.0
	const DROP_WALK_HI := 3.0
	const PASS_GAP := 3.6
	const SWING_BAND := 3.2

	var zones: Array[PlannerZone] = []
	var hails: Array[PlannedHail] = []
	var _dice: Dice
	var _next_hail: float = 40.0
	var _next_special: float = 300.0
	var _next_door := {-1: 30.0, 1: 30.0}

	func _init(d: Dice) -> void:
		_dice = d

	func plan(start_s: float, length: float, doorways: Array[Doorway]) -> void:
		var sorted := doorways.duplicate()
		sorted.sort_custom(func(a: Doorway, b: Doorway) -> bool: return a.s < b.s)
		for door in sorted:
			if door.s < _next_door[door.side] or door.s - DROP_ZONE < 30.0:
				continue
			door.is_fare = true
			_next_door[door.side] = door.s + _dice.rangef(55.0, 110.0)
			zones.append(PlannerZone.new(&"drop", door.side, door.s,
				door.s - DROP_ZONE - 2.0, door.s + DROP_AFTER,
				door.s + DROP_WALK_LO, door.s + DROP_WALK_HI))
		var finish := start_s + length
		while _next_hail < finish:
			var s := _next_hail
			_next_hail += _dice.rangef(22.0, 48.0)
			var side := _dice.sign_i()
			var value: int = _dice.pick([10, 10, 10, 20, 20, 30])
			var role := Role.LOCAL
			if s > _next_special:
				_next_special = s + _dice.rangef(400.0, 700.0)
				role = _dice.pick([Role.HUSBAND, Role.BACKPACKER, Role.FREE_SPIRIT, Role.VETERAN])
			hails.append(PlannedHail.new(s, side, value, role))
			if role == Role.HUSBAND:
				hails.append(PlannedHail.new(s + 1.1, side, value, Role.WIFE))
			zones.append(PlannerZone.new(&"pickup", side, s,
				s + PICKUP_CURB_LO, s + PICKUP_CURB_HI + (1.1 if role == Role.HUSBAND else 0.0),
				s + PICKUP_WALK_LO, s + PICKUP_WALK_HI))

	func parking_clear(s: float, side: int, half_len: float) -> bool:
		for z in zones:
			if z.side == side and z.curb_lo < s + half_len and s - half_len < z.curb_hi:
				return false
		return true

	func pavement_clear(s: float, side: int, reach: float = 0.0) -> bool:
		for z in zones:
			if z.side == side and z.walk_lo - reach < s and s < z.walk_hi + reach:
				return false
		return true

	func forget(before: float) -> void:
		zones = zones.filter(func(z: PlannerZone) -> bool: return z.curb_hi >= before)

	func reseed(d: Dice) -> void:
		_dice = d

	func replan(from_s: float, d: Dice) -> void:
		_dice = d
		zones = zones.filter(func(z: PlannerZone) -> bool: return z.s < from_s)
		hails = hails.filter(func(h: PlannedHail) -> bool: return h.s < from_s)
		if _next_hail > from_s:
			_next_hail = from_s + 20.0
		_next_door = {-1: from_s + 30.0, 1: from_s + 30.0}

	static func has_gap(hw: float, spans: Array[Vector2], need: float = PASS_GAP) -> bool:
		var sorted := spans.duplicate()
		sorted.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
		var edge := -hw
		for sp in sorted:
			if sp.x - edge >= need:
				return true
			edge = maxf(edge, sp.y)
		return hw - edge >= need

	static func free_point(wanted: float, lim: float, spans: Array[Vector2], clearance: float) -> float:
		var blocked: Array[Vector2] = []
		for sp in spans:
			blocked.append(Vector2(sp.x - clearance, sp.y + clearance))
		blocked.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
		var best := NAN
		var edge := -lim
		for b in blocked:
			var hi := minf(b.x, lim)
			if hi >= edge:
				var pt := clampf(wanted, edge, hi)
				if is_nan(best) or absf(pt - wanted) < absf(best - wanted):
					best = pt
			edge = maxf(edge, b.y)
		if lim >= edge:
			var pt := clampf(wanted, edge, lim)
			if is_nan(best) or absf(pt - wanted) < absf(best - wanted):
				best = pt
		return best


enum ReplyMood { THANKS, DELIGHT, ANGRY, MISSED }

const THANKS_LINES := ["SALAMAT PO!", "INGAT, KUYA!", "AYOS!", "SALAMAT, BOSSING!", "SAKTO!", "SALAMAT, DRIVER!"]
const DELIGHT_LINES := ["GALING MO!", "ASTIG!", "PANALO!", "LODI!", "SHOOT!", "WOW, SAKTO!"]
const ANGRY_LINES := ["ARAY KO!", "BWISIT!", "ANO BA YAN?!", "HOY! DAHAN-DAHAN!", "SUSMARYOSEP!", "WALANG BAYAD!"]
const MISSED_LINES := ["LAMPAS NA!", "PARA PO! PARA!", "SAYANG!", "DITO NA LANG!", "HOY, LAMPAS!"]

static func reply_line(mood: ReplyMood, role: Role, n: int) -> String:
	var happy := mood == ReplyMood.THANKS or mood == ReplyMood.DELIGHT
	if role == Role.VETERAN and happy and n % 2 == 0:
		return "OORAH! SALAMAT!"
	if role == Role.BACKPACKER and happy and n % 3 == 0:
		return "SALAMAT! THANKS!"
	if role == Role.FREE_SPIRIT:
		if mood == ReplyMood.DELIGHT and n % 2 == 0:
			return "GOOD VIBES!"
		if mood == ReplyMood.ANGRY and n % 2 == 0:
			return "NOT COOL, MAN!"
	if (role == Role.HUSBAND or role == Role.WIFE) and happy and n % 3 == 0:
		return "SALAMAT PO, KUYA!"
	match mood:
		ReplyMood.THANKS: return THANKS_LINES[n % THANKS_LINES.size()]
		ReplyMood.DELIGHT: return DELIGHT_LINES[n % DELIGHT_LINES.size()]
		ReplyMood.ANGRY: return ANGRY_LINES[n % ANGRY_LINES.size()]
		_: return MISSED_LINES[n % MISSED_LINES.size()]

static func reply_voice(mood: ReplyMood, role: Role) -> StringName:
	match mood:
		ReplyMood.THANKS: return &"oorah" if role == Role.VETERAN else &"salamat"
		ReplyMood.DELIGHT: return &"galing"
		ReplyMood.ANGRY: return &"hoy"
		_: return &"lampas"


class Records:
	const PATH := "user://records.json"
	var data := {}

	func _init() -> void:
		load_records()

	func load_records() -> void:
		if not FileAccess.file_exists(PATH):
			return
		var txt := FileAccess.get_file_as_string(PATH)
		var parsed: Variant = JSON.parse_string(txt)
		if typeof(parsed) == TYPE_DICTIONARY:
			data = parsed

	func save_records() -> void:
		var f := FileAccess.open(PATH, FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(data))

	func best(d: Difficulty) -> float:
		var k := "%s-%d" % [GameRules.difficulty_key(d), Ledger.GOAL]
		return float(data.get(k, -1.0))

	func submit(d: Difficulty, t: float) -> bool:
		var k := "%s-%d" % [GameRules.difficulty_key(d), Ledger.GOAL]
		var prev := float(data.get(k, -1.0))
		if prev > 0.0 and prev <= t:
			return false
		data[k] = t
		save_records()
		return true

	func best_for(loc: Location, assist: bool) -> float:
		var k := "%s-%s-%d" % [GameRules.location_key(loc), "Assist" if assist else "Manual", Ledger.GOAL]
		return float(data.get(k, -1.0))

	func submit_for(loc: Location, assist: bool, t: float) -> bool:
		var k := "%s-%s-%d" % [GameRules.location_key(loc), "Assist" if assist else "Manual", Ledger.GOAL]
		var prev := float(data.get(k, -1.0))
		if prev > 0.0 and prev <= t:
			return false
		data[k] = t
		save_records()
		return true


enum Mode { TITLE, PICKER, INTRO, TUTORIAL, RUNNING, PAUSED, OUTRO, FINISH, LEAVING }
