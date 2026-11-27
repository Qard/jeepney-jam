class_name Tutorial
extends RefCounted

# Faithful 1-to-1 port of Jeepney Jam's tutorial.cr:
# Live autopilot tutorial on the real street with progressive HUD reveal,
# slow-mo side-on camera shots, live-sweeping drop-off dial explanation,
# and VHS-style tape rewinds showing every outcome (short/bowled/board,
# good/miss/perfect) with "REWIND" tape FX and "TAKE 2 / TAKE 3" slates!

enum Beat {
	STEER,
	WEAVE,
	HAIL,
	PICKUP,
	PIN,
	DIAL,
	FARE,
	HITS,
	SPECIAL,
	SPECIAL_RIDE,
	GOAL,
	DONE,
}

const PICKUPS: Array[StringName] = [&"short", &"bowled", &"board"]
const THROWS: Array[StringName] = [&"good", &"miss", &"perfect"]
const OFFSETS := {&"short": 1.0, &"bowled": -1.4, &"board": 0.0}
const MAX_TAKES := 5
const REWIND_MAX := 1.3
const SLATE_DUR := 1.4
const FROZEN := 0.015

var main: Node3D
var beat: Beat = Beat.STEER
var time: float = 0.0
var cards: Array[Dictionary] = []
var card_age: float = 0.0
var clock: float = 0.0
var scale_to: float = 1.0

var hailer: Town.Person = null
var rider: Town.Person = null
var tries: int = 0
var seen: Dictionary = {}

# Take / Rewind state
var want: StringName = &"short"
var outcome: StringName = &""
var outcome_at: float = 0.0
var takes: int = 0
var done_takes: Array[StringName] = []
var mark: Dictionary = {}
var track: Array[Dictionary] = []
var rewinding: bool = false
var rewind_at: float = 0.0
var rewind_count: int = 0
var slate: float = -1.0
var spot: Dictionary = {}
var seat_saved: Dictionary = {}
var explained: Dictionary = {}

# Side-on slow-mo camera shot during pickup dives
var shot_eye := Vector3.ZERO
var shot_target := Vector3.ZERO
var shot_active: bool = false
var shot_on: bool = false
var shot_weight: float = 0.0
var passes: int = 0

func _init(p_main: Node3D) -> void:
	main = p_main
	main.town.scripted = true
	main.town.short_trips = true
	main.hud.conceal_hud()

func is_done() -> bool:
	return beat == Beat.DONE

func is_waiting() -> bool:
	return not cards.is_empty()

func is_rewinding() -> bool:
	return rewinding

func current_card() -> Dictionary:
	return {} if cards.is_empty() else cards[0]

func next() -> void:
	if cards.is_empty() or card_age < 0.28:
		return
	cards.pop_front()
	card_age = 0.0
	if not cards.is_empty():
		return
	scale_to = 1.0
	_advance()

func inputs() -> Vector2:
	if rewinding:
		return Vector2.ZERO
	if beat == Beat.WEAVE:
		return Vector2(main._steer_to(sin(time * 2.6) * 1.7), 0.0)
	var inp: Vector2 = main._autopilot()
	var steer := inp.x
	var swing := inp.y
	if main.town.dial != null:
		var d: GameRules.Dial = main.town.dial
		var side: int = main.town.dial_side
		match want:
			&"perfect": d.forced = int(GameRules.Dial.Result.PERFECT)
			&"good": d.forced = int(GameRules.Dial.Result.GOOD)
			&"miss": d.forced = int(GameRules.Dial.Result.MISS)
			_: d.forced = -1
		var err := absf(d.arm - d.target)
		var release := false
		if not is_waiting():
			match want:
				&"perfect": release = (d.arm_result() == GameRules.Dial.Result.PERFECT)
				&"good": release = (d.arm_result() == GameRules.Dial.Result.GOOD and err > d.wedge * 0.55)
				_: release = (d.elapsed > 0.3 and err > d.wedge * 1.8)
		swing = 0.0 if release else float(-side)
	return Vector2(steer, swing)

func observe(events: Array[GameRules.Happening]) -> void:
	for e in events:
		seen[e.kind] = true
	if mark.is_empty() or rewinding or main.time_scale < FROZEN:
		return
	var d: Drive = main.drive
	track.append({"x": d.x, "z": d.z, "h": d.heading(), "spd": d.speed})

func update(dt: float) -> void:
	clock += dt
	if cards.is_empty():
		time += dt
	card_age += dt
	if slate > 0.0:
		slate -= dt
	_film(dt)
	if rewinding:
		_step_rewind(rewind_at + dt)
		return
	_ease_time_scale(dt)
	# Keep the drop-off dial arm sweeping live while its caption is on screen!
	if is_waiting() and current_card().get("clear", &"") == &"dial" and main.town.dial != null:
		main.town.dial.idle(dt)
	if not cards.is_empty():
		return

	match beat:
		Beat.STEER:
			if time > 0.6:
				_pause([_card_steer()])
		Beat.WEAVE:
			if hailer == null:
				_summon_hailer()
			var near := hailer != null and _horiz(hailer.actor.pos, main.drive.rear()) < 40.0
			if (time > 1.2 and near) or time > 2.4:
				_enter(Beat.HAIL)
		Beat.HAIL:
			_beat_hail()
		Beat.PICKUP:
			_beat_pickup()
		Beat.PIN:
			_beat_pin()
		Beat.DIAL:
			_beat_dial()
		Beat.FARE:
			_beat_fare()
		Beat.HITS:
			_beat_hits()
		Beat.SPECIAL:
			_beat_special()
		Beat.SPECIAL_RIDE:
			_beat_special_ride()
		Beat.GOAL:
			main.hud.show_hud_part(&"clock")
			main.hud.show_hud_part(&"pesos")
			_pause([{
				"title": "REACH ₱%d!" % main.ledger.goal,
				"body": [
					"As fast as you can: the clock starts when you go.",
					"Every second counts. Under 2:30 is GOLD.",
				],
				"hud": &"clock",
			}])

func hud_state() -> Dictionary:
	var c := current_card()
	var card_out: Dictionary = {}
	if not c.is_empty():
		card_out = {
			"title": c["title"],
			"body": c["body"],
			"age": card_age,
			"clock": clock,
			"clear": c.get("clear", &""),
			"hud": c.get("hud", &""),
		}
		if c.has("at") and c["at"] is Callable:
			var pt: Variant = (c["at"] as Callable).call()
			if pt is Vector3:
				card_out["target_3d"] = pt
	return {
		"card": card_out,
		"rewinding": rewinding,
		"rewind_at": rewind_at,
		"slate": slate,
		"takes": takes,
	}

# --- Helpers ----------------------------------------------------------------

func _ease_time_scale(dt: float) -> void:
	var ts: float = main.time_scale
	var rate := 7.0 if scale_to < ts else 3.5
	ts += (scale_to - ts) * (1.0 - exp(-dt * rate))
	if scale_to == 0.0 and ts < FROZEN * 1.5:
		ts = 0.0
	if scale_to == 1.0 and ts > 0.995:
		ts = 1.0
	main.time_scale = ts

func _pause(new_cards: Array[Dictionary]) -> void:
	for c in new_cards:
		cards.append(c)
	card_age = 0.0
	scale_to = 0.0

func _enter(next_beat: Beat) -> void:
	beat = next_beat
	time = 0.0
	seen.clear()

func _advance() -> void:
	match beat:
		Beat.STEER: _enter(Beat.WEAVE)
		Beat.PICKUP:
			if outcome != &"":
				_after_pickup()
		Beat.FARE:
			if outcome != &"":
				_after_throw()
		Beat.HITS: _enter(Beat.SPECIAL)
		Beat.GOAL: _enter(Beat.DONE)

func _card_steer() -> Dictionary:
	var mobile: bool = main.input_ctrl.is_mobile
	var steer_hint := "Tilt your phone (or drag the slider) to steer." if mobile else "A / D or the arrow keys steer."
	var lines: Array[String] = [steer_hint]
	if main.auto_steer:
		lines.append("The jeepney follows the road by itself and drifts back to the middle, where traffic keeps clear. Hands off, you hit nothing... and earn nothing.")
	else:
		lines.append("NO AUTO-STEER: the jeepney won't follow the road. Steer it round every bend yourself.")
	var m := main
	return {
		"title": "STEER",
		"body": lines,
		"at": func() -> Variant: return m.drive.center() + Vector3(0, 2.8, 0),
	}

func _horiz(a: Vector3, b: Vector3) -> float:
	var dx := a.x - b.x
	var dz := a.z - b.z
	return sqrt(dx * dx + dz * dz)

# --- Takes & VHS Rewind -----------------------------------------------------

func _mark() -> void:
	mark = {
		"drive": main.drive.snapshot(),
		"ledger": main.ledger.snapshot(),
		"traffic": main.town.traffic_state(),
	}
	main.keep_from = main.drive.s
	track.clear()

func _next_want(order: Array[StringName]) -> StringName:
	for o in order:
		if o not in done_takes:
			return o
	return order[order.size() - 1]

func _start_rewind() -> void:
	shot_on = false
	rewinding = true
	rewind_at = 0.0
	rewind_count += 1
	cards.clear()
	scale_to = 0.0
	main.time_scale = 0.0
	if beat == Beat.PICKUP or beat == Beat.HAIL:
		if hailer != null and not spot.is_empty():
			hailer = main.town.restage_hailer(hailer, float(spot["s"]), float(spot["lat"]), float(spot["yaw"]), spot["fare"])
	elif rider != null and not seat_saved.is_empty():
		main.town.reseat(rider, seat_saved["fare"], int(seat_saved["seat"]))

func _step_rewind(at: float) -> void:
	rewind_at = at
	var dur := clampf(float(track.size()) * (1.0 / 60.0) / 4.0, 0.7, REWIND_MAX)
	var k := Characters.smooth(at / dur)
	if not track.is_empty():
		var idx := clampi(int(round(float(track.size() - 1) * (1.0 - k))), 0, track.size() - 1)
		var fr: Dictionary = track[idx]
		main.scrub(float(fr["x"]), float(fr["z"]), float(fr["h"]), 0.0)
	if at < dur + 0.15:
		return
	main.rewind_to(mark["drive"])
	main.ledger.restore(mark["ledger"])
	main.town.restore_traffic(mark["traffic"])
	track.clear()
	rewinding = false
	slate = SLATE_DUR
	outcome = &""
	seen.clear()
	time = 0.0
	scale_to = 1.0
	main.time_scale = 0.25
	if beat == Beat.PICKUP or beat == Beat.HAIL:
		main.pickup_offset = float(OFFSETS[want]) * pow(0.5, float(passes))
		beat = Beat.PICKUP
	else:
		beat = Beat.DIAL

# --- Pick Up (Short -> Bowled -> Board) -------------------------------------

func _summon_hailer() -> void:
	tries += 1
	want = _next_want(PICKUPS)
	main.pickup_offset = float(OFFSETS[want])
	hailer = main.town.summon_hailer(GameRules.Role.LOCAL, 20, 52.0)

func _beat_hail() -> void:
	if hailer == null:
		_summon_hailer()
	if hailer == null or hailer.state != &"hail":
		_enter(Beat.HITS)
		return
	var p := hailer
	var d := _horiz(p.actor.pos, main.drive.rear())
	if mark.is_empty() and d < 36.0:
		spot = {"s": p.s, "lat": p.lateral, "yaw": p.yaw, "fare": p.fare}
		_mark()
	if d >= 15.5:
		return
	var mobile: bool = main.input_ctrl.is_mobile
	var swing_hint := "Swipe left or right to swing the open back out." if mobile else "Q / E (or J / L) swing the open back out, left or right."
	_enter(Beat.PICKUP)
	takes = 1
	_pause([
		{
			"title": "SOMEONE'S HAILING!",
			"body": ["A raised hand and a floating badge: they want a ride. Each coin on the badge is ₱%d of fare." % (10 * main.ledger.fare_scale)],
			"at": func() -> Variant: return p.actor.pos + Vector3(0, 2.35, 0),
		},
		{
			"title": "SWING THE BACK",
			"body": [swing_hint, "Sweep the open back past them while they're in the GREEN ring, and they dive in."],
			"at": func() -> Variant: return p.actor.pos + Vector3(0, 0.22, 0),
		},
	])

func _beat_pickup() -> void:
	if hailer != null and hailer.state == &"hail":
		main.town.forced_dive = want
	if hailer != null and hailer.state == &"dive":
		scale_to = 0.25
		if not shot_on and want != &"board":
			_side_shot(hailer)
	if outcome == &"":
		outcome = _pickup_outcome()
		outcome_at = time
		if outcome != &"" and outcome != &"passed":
			scale_to = 0.25
			if hailer != null and not shot_on and outcome != &"board":
				_side_shot(hailer)
		return
	if time - outcome_at < 0.3:
		return
	var h_ref := hailer
	var h_at := func() -> Variant:
		return (h_ref.actor.world_pos() + Vector3(0, 1.0, 0)) if (h_ref != null and not h_ref.actor.released) else null
	var m := main
	match outcome:
		&"board":
			main.hud.show_hud_part(&"seats")
			_pause([{
				"title": "BAYAD PO!",
				"body": ["Aboard! There are twelve seats. When they're full, nobody else fits."],
				"at": func() -> Variant: return m.drive.rear() + Vector3(0, 1.8, 0),
			}])
		&"short":
			_pause([{
				"title": "TOO FAR!",
				"body": ["Swing past from too far out and they belly-flop short of the door. Get a little closer."],
				"at": h_at,
			}])
		&"bowled":
			_pause([{
				"title": "TOO CLOSE!",
				"body": ["Right on top of them, in the RED, and you bowl them over. That costs ₱%d. Aim between the two." % GameRules.location_hit_charge(main.location)],
				"at": h_at,
			}])
		_:
			_after_pickup()

func _pickup_outcome() -> StringName:
	if hailer == null:
		return &"passed"
	match hailer.state:
		&"seated", &"board": return &"board"
		&"hail": return &"passed" if time > 12.0 else &""
		&"dive": return &""
		&"ragdoll", &"getup", &"fist":
			return &"short" if hailer.outcome == &"short" else &"bowled"
		_: return &"passed"

func _side_shot(p: Town.Person) -> void:
	var road: Road = main.road
	var out := road.left(p.s) * (1.0 if p.lateral > 0.0 else -1.0)
	var fwd := road.forward(p.s)
	shot_target = p.actor.pos + fwd * 1.5 + Vector3(0, 0.9, 0) - out * 1.5
	shot_eye = shot_target - out * 10.0 - fwd * 5.0 + Vector3(0, 4.2, 0)
	shot_active = true
	shot_on = true

func _film(dt: float) -> void:
	if not shot_active:
		return
	var goal := 1.0 if shot_on else 0.0
	shot_weight += clampf(goal - shot_weight, -dt / 0.45, dt / 0.35)
	if shot_weight <= 0.0 and not shot_on:
		shot_active = false
		main.release_direction()
		return
	main.direct_camera(shot_eye, shot_target, 57.3, Characters.smooth(shot_weight))

func _after_pickup() -> void:
	shot_on = false
	var oc := outcome
	outcome = &""
	if oc == &"board":
		rider = hailer
		hailer = null
		mark.clear()
		main.keep_from = -1.0
		track.clear()
		main.pickup_offset = 0.0
		main.town.forced_dive = &""
		done_takes.clear()
		takes = 0
		_enter(Beat.PIN)
		return
	if oc != &"" and oc != &"passed":
		done_takes.append(oc)
	passes = passes + 1 if oc == &"passed" else 0
	if takes >= MAX_TAKES or mark.is_empty():
		main.pickup_offset = 0.0
		main.town.forced_dive = &""
		hailer = null
		mark.clear()
		main.keep_from = -1.0
		_enter(Beat.HITS)
		return
	takes += 1
	want = _next_want(PICKUPS)
	_start_rewind()

# --- Drop Off (Good -> Miss -> Perfect) -------------------------------------

func _door() -> GameRules.Doorway:
	if rider != null and rider.fare != null:
		return rider.fare.destination
	return null

func _beat_pin() -> void:
	main.hud.show_hud_part(&"destinations")
	if rider == null or rider.state not in [&"seated", &"board"]:
		_enter(Beat.HITS)
		return
	var d := _door()
	if d == null:
		if time > 8.0:
			_enter(Beat.HITS)
		return
	var ahead: float = d.s - float(main.drive.s)
	if mark.is_empty() and ahead < Town.DROP_ZONE + 34.0:
		seat_saved = {"fare": rider.fare, "seat": rider.fare.seat}
		want = _next_want(THROWS)
		takes = 1
		_mark()
	if ahead >= Town.DROP_ZONE + 22.0:
		return
	var road: Road = main.road
	var mobile: bool = main.input_ctrl.is_mobile
	var hold_hint := "swipe & hold toward the door" if mobile else "hold the swing toward the door"
	_enter(Beat.DIAL)
	_pause([
		{
			"title": "DROP OFF",
			"body": ["Their stop has a bobbing GOLD PIN over the door. The list at the top left counts down the metres."],
			"at": func() -> Variant: return d.pos + Vector3(0, 3.4, 0),
		},
		{
			"title": "THE DROP ZONE",
			"body": ["Yellow chevrons on the road lead up to the door. Inside them, %s: time slows and the dial opens." % hold_hint],
			"at": func() -> Variant: return road.point(d.s - Town.DROP_ZONE * 0.55, float(d.side) * (road.half_width(d.s) - 1.0), 0.15),
		},
	])

func _beat_dial() -> void:
	if main.town.dial != null and main.town.dial.elapsed > 0.12 and not explained.has(Beat.DIAL):
		explained[Beat.DIAL] = true
		_pause([{
			"title": "LET GO ON THE GREEN!",
			"body": [
				"The red arm swings back and forth across the dial. Let go while it's over the GREEN and they fly through their door.",
				"The YELLOW middle is a PERFECT throw.",
			],
			"clear": &"dial",
		}])
		return
	var oc := _throw_outcome()
	if oc != &"":
		outcome = oc
		outcome_at = time
		_enter(Beat.FARE)
		return
	if time > 10.0:
		outcome = &"passed"
		_enter(Beat.FARE)

func _throw_outcome() -> StringName:
	if seen.has(&"perfect"): return &"perfect"
	if seen.has(&"delivered"): return &"good"
	if seen.has(&"miss"): return &"miss"
	if seen.has(&"para"): return &"passed"
	return &""

func _beat_fare() -> void:
	var oc := outcome if outcome != &"" else &"passed"
	if oc == &"passed":
		_after_throw()
		return
	if oc != &"miss":
		scale_to = 0.35
	if time < 0.7:
		return
	match oc:
		&"good":
			main.hud.show_hud_part(&"pesos")
			_pause([{
				"title": "KA-CHING!",
				"body": ["Through the door, and the fare goes in the box. Fares are only paid at their door: drive past it and they jump out without paying."],
				"hud": &"coins",
			}])
		&"miss":
			_pause([{
				"title": "BLAM!",
				"body": ["Off the green they hit the wall, and pay nothing. Best of all is the YELLOW..."],
			}])
		&"perfect":
			main.hud.show_hud_part(&"pesos")
			_pause([{
				"title": "PERFECT!",
				"body": ["Dead centre: they tip you a little extra on top of the fare."],
				"hud": &"pesos",
			}])

func _after_throw() -> void:
	var oc := outcome
	outcome = &""
	if oc != &"" and oc != &"passed":
		done_takes.append(oc)
	if oc == &"perfect" or takes >= MAX_TAKES or mark.is_empty() or seat_saved.is_empty():
		mark.clear()
		main.keep_from = -1.0
		track.clear()
		rider = null
		seat_saved.clear()
		_enter(Beat.HITS)
		return
	takes += 1
	want = _next_want(THROWS)
	_start_rewind()

# --- Hits & Specials --------------------------------------------------------

func _beat_hits() -> void:
	if time < 0.8:
		return
	var d: Drive = main.drive
	var veh: Town.Traffic = null
	for t in main.town.traffic:
		var ds: float = t.s - d.s
		if t.actor.intact and not t.parked and ds > 16.0 and ds < 45.0:
			veh = t
			break
	if veh == null and time > 3.0:
		for t in main.town.traffic:
			var ds: float = t.s - d.s
			if t.actor.intact and ds > 12.0 and ds < 45.0:
				veh = t
				break
	if veh == null and time <= 5.0:
		return
	var c := {
		"title": "EVERY HIT COSTS",
		"body": [
			"Every car, cart, stall or person you hit costs ₱%d. You'll hit plenty on the way: just keep it to as few as you can." % GameRules.location_hit_charge(main.location),
			"Traffic edges out of your way, so give it room.",
		],
	}
	if veh != null:
		var v_ref := veh
		c["at"] = func() -> Variant: return v_ref.actor.pos + Vector3(0, 1.6, 0)
	_pause([c])

func _beat_special() -> void:
	if hailer == null:
		hailer = main.town.summon_hailer(GameRules.Role.BACKPACKER, 10, 60.0)
		if hailer == null:
			_enter(Beat.GOAL)
			return
	var p := hailer
	if p.state != &"hail":
		_enter(Beat.SPECIAL_RIDE)
		return
	if _horiz(p.actor.pos, main.drive.rear()) >= 15.5:
		return
	_enter(Beat.SPECIAL_RIDE)
	_pause([{
		"title": "SPECIAL RIDERS",
		"body": ["A coloured badge marks someone special. Some riders tip better than others: keep an eye out for them."],
		"at": func() -> Variant: return p.actor.pos + Vector3(0, 2.35, 0),
	}])

func _beat_special_ride() -> void:
	var settled := hailer == null or (hailer.state != &"hail" and hailer.state != &"dive")
	if (time > 1.2 and settled) or time > 2.5:
		hailer = null
		_enter(Beat.GOAL)
