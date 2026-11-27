class_name Drive
extends RefCounted

# The jeepney's arcade handling: front axle tracks the road; swinging pivots
# the body so the open rear sweeps sideways. First 0.35s is the flick window;
# holding longer bends the velocity into a drift turn.

const TOP_SPEED := 20.0
const DRIFT_SPEED := 17.5
const MIN_SPEED := 11.0
const STEER_RATE := 1.9
const NO_ASSIST_STEER_RATE := 2.45
const DRIFT_RATE := 1.75
const MAX_SLIP := 0.72
const FLICK := 0.35
const DRIFT_RAMP := 0.45
const LENGTH := 7.0
const WIDTH := 2.1
const TO_CENTER := 2.7
const TO_REAR := 6.1
const CURB_LIMIT := 1.45
const ASSIST_RANGE := 0.25

var x: float = 0.0
var z: float = 0.0
var travel: float = 0.0
var slip: float = 0.0
var slip_rate: float = 0.0
var speed: float = TOP_SPEED
var swing_time: float = 0.0
var roll: float = 0.0
var s: float = 0.0
var lateral: float = -1.8
var steer: float = 0.0
var swing: float = 0.0
var assist: bool = true
var scraped: bool = false
var scrape_side: float = 0.0
var drifting: bool = false
var _turn_rate: float = 0.0

func _init(road: Road, start_s: float = 12.0) -> void:
	s = start_s
	lateral = -1.8
	var p := road.point(s, lateral)
	x = p.x
	z = p.z
	travel = road.at(s).heading

func heading() -> float:
	return travel + slip

func is_swinging() -> bool:
	return absf(swing) > 0.2

func forward() -> Vector3:
	var h := heading()
	return Vector3(sin(h), 0.0, cos(h))

func left() -> Vector3:
	var h := heading()
	return Vector3(cos(h), 0.0, -sin(h))

func front() -> Vector3:
	return Vector3(x, 0.0, z)

func center() -> Vector3:
	return front() - forward() * TO_CENTER

func rear() -> Vector3:
	return front() - forward() * TO_REAR

func velocity() -> Vector3:
	return Vector3(sin(travel), 0.0, cos(travel)) * speed

func rear_velocity() -> Vector3:
	var along := Vector3(sin(travel), 0.0, cos(travel)) * speed
	return along - left() * ((slip_rate + _turn_rate) * TO_REAR)

func step(dt: float, road: Road) -> void:
	scraped = false
	if is_swinging():
		swing_time += dt
	else:
		swing_time = 0.0

	var mag := clampf(absf(swing), 0.0, 1.0)
	var target := clampf(swing, -1.0, 1.0) * MAX_SLIP
	var stiffness := lerpf(115.0, 175.0, mag)
	var damp_ratio := lerpf(0.46, 0.85, mag)
	var damping := 2.0 * sqrt(stiffness) * damp_ratio
	var accel := stiffness * (target - slip) - damping * slip_rate
	slip_rate += accel * dt
	slip += slip_rate * dt

	var sample := road.at(s)
	var steer_rate := STEER_RATE if assist else NO_ASSIST_STEER_RATE
	var turn := -clampf(steer, -1.0, 1.0) * steer_rate + (sample.curvature * speed if assist else 0.0)
	var a_weight := 0.0 if (is_swinging() or not assist) else clampf(1.0 - absf(steer) / ASSIST_RANGE, 0.0, 1.0)
	var wanted_h := sample.heading + clampf(-lateral * 0.1, -0.16, 0.16)
	turn += (wanted_h - travel) * 3.2 * a_weight

	drifting = is_swinging() and swing_time > FLICK
	if drifting:
		var drift_blend := Characters.smooth(clampf((swing_time - FLICK) / DRIFT_RAMP, 0.0, 1.0))
		turn += slip * DRIFT_RATE * drift_blend
	_turn_rate = turn
	travel += turn * dt

	var wanted_spd := lerpf(TOP_SPEED, DRIFT_SPEED, Characters.smooth(clampf((swing_time - FLICK) / DRIFT_RAMP, 0.0, 1.0))) if drifting else TOP_SPEED
	var rate := 7.0 if speed < wanted_spd else 3.0
	speed += clampf(wanted_spd - speed, -rate * dt, rate * dt)
	x += sin(travel) * speed * dt
	z += cos(travel) * speed * dt
	roll += (clampf(turn * speed * 0.012, -0.26, 0.26) - roll) * (1.0 - exp(-dt * 6.0))

	var proj := road.project(x, z, s)
	s = proj.x
	lateral = proj.y
	_keep_on_road(road)

func place(px: float, pz: float, h: float, spd: float, road: Road) -> void:
	scraped = false
	x = px
	z = pz
	travel = h
	speed = spd
	slip += (0.0 - slip) * 0.2
	slip_rate = 0.0
	swing = 0.0
	steer = 0.0
	drifting = false
	roll *= 0.9
	var proj := road.project(x, z, s)
	s = proj.x
	lateral = proj.y

func snapshot() -> Dictionary:
	return {
		"x": x, "z": z, "travel": travel, "slip": slip, "slip_rate": slip_rate,
		"speed": speed, "swing_time": swing_time, "roll": roll, "s": s,
		"lateral": lateral, "steer": steer, "swing": swing, "drifting": drifting,
		"turn_rate": _turn_rate,
	}

func restore(st: Dictionary) -> void:
	x = float(st["x"]); z = float(st["z"]); travel = float(st["travel"])
	slip = float(st["slip"]); slip_rate = float(st["slip_rate"])
	speed = float(st["speed"]); swing_time = float(st["swing_time"])
	roll = float(st["roll"]); s = float(st["s"]); lateral = float(st["lateral"])
	steer = float(st["steer"]); swing = float(st["swing"])
	drifting = bool(st["drifting"]); _turn_rate = float(st["turn_rate"])
	scraped = false; scrape_side = 0.0

func _keep_on_road(road: Road) -> void:
	scrape_side = 0.0
	var lim := road.half_width(s) + CURB_LIMIT
	var l := left()
	var hw := WIDTH * 0.5
	var corners := [front() + l * hw, front() - l * hw, rear() + l * hw, rear() - l * hw]
	var worst := 0.0
	for c in corners:
		var lat := road.project(c.x, c.z, s).y
		var over := absf(lat) - lim
		if over > absf(worst):
			worst = over if lat >= 0.0 else -over
	if worst != 0.0:
		var side := 1.0 if worst > 0.0 else -1.0
		var normal := road.left(s) * side
		x -= normal.x * (absf(worst) + 0.05)
		z -= normal.z * (absf(worst) + 0.05)
		var road_h := road.at(s).heading
		travel += (road_h - travel) * 0.55
		slip_rate += -side * 2.5
		speed = maxf(speed * 0.82, MIN_SPEED)
		scrape_side = side
		scraped = true
		var proj := road.project(x, z, s)
		s = proj.x
		lateral = proj.y
	var rh := road.at(s).heading
	travel = rh + clampf(travel - rh, -1.15, 1.15)
