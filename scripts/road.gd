class_name Road
extends RefCounted

# Endless seeded road centreline, sampled every metre.
# Heading 0 runs toward +Z; positive lateral offsets are on the driver's left (+X at heading 0).

class Sample:
	var s: float
	var x: float
	var z: float
	var heading: float
	var width: float
	var curvature: float

	func _init(p_s: float, p_x: float, p_z: float, p_h: float, p_w: float, p_c: float) -> void:
		s = p_s; x = p_x; z = p_z; heading = p_h; width = p_w; curvature = p_c

const STEP := 1.0
const MAX_CURVATURE := 1.0 / 24.0
const SIDEWALK := 2.2
const SIDEWALK_HEIGHT := 0.165
const HOME_WIDTH := 10.5
const HOME_LENGTH := 560.0
const LEAD := 20.0

var mood_windy: bool = false
var base_width: float = HOME_WIDTH
var _samples: Array[Sample] = []
var _first: int = 0
var _dice: Dice
var _windiness: float = 1.0
var _mood_left: float = 120.0
var _curvature: float = 0.0
var _target: float = 0.0
var _target_left: float = 0.0
var _width_target: float = 10.5
var _home_left: float = 0.0
var _lead_left: float = 0.0
var _lead_curvature: float = 0.0
var _lead_width: float = 0.0
var _base: float = 0.0

func _init(seed_val: int, windiness: float = 1.0, home: bool = false, p_base_width: float = HOME_WIDTH) -> void:
	_windiness = windiness
	base_width = p_base_width
	_width_target = base_width
	_dice = Dice.new(seed_val)
	_samples.append(Sample.new(0.0, 0.0, 0.0, 0.0, base_width, 0.0))
	if home:
		_home_left = HOME_LENGTH
		_base = HOME_LENGTH

func home_width() -> float:
	return base_width

func first_s() -> float:
	return float(_first) * STEP

func last_s() -> float:
	return float(_first + _samples.size() - 1) * STEP

func grow(s: float) -> void:
	while last_s() < s:
		_advance()

func trim(s: float) -> void:
	var drop := clampi(int(floor((s - first_s()) / STEP)), 0, maxi(_samples.size() - 2, 0))
	if drop <= 0:
		return
	_samples = _samples.slice(drop)
	_first += drop

func splice_home(at_s: float) -> void:
	var keep := int(round((at_s - LEAD - first_s()) / STEP))
	if keep < 1:
		keep = 1
	grow(at_s)
	if _samples.size() > keep + 1:
		_samples.resize(keep + 1)
	var last := _samples[_samples.size() - 1]
	_curvature = last.curvature
	var steps := roundf(LEAD / STEP)
	_lead_left = LEAD
	_lead_curvature = _curvature / steps
	_lead_width = (last.width - base_width) / steps
	_home_left = HOME_LENGTH
	_base = at_s + HOME_LENGTH

func at(s: float) -> Sample:
	grow(s + 1.0)
	var f := clampf((s - first_s()) / STEP, 0.0, float(_samples.size()) - 1.001)
	var i := int(floor(f))
	var t := f - float(i)
	var a := _samples[i]
	var b := _samples[i + 1]
	return Sample.new(
		s,
		lerpf(a.x, b.x, t),
		lerpf(a.z, b.z, t),
		lerpf(a.heading, b.heading, t),
		lerpf(a.width, b.width, t),
		lerpf(a.curvature, b.curvature, t)
	)

func point(s: float, lateral: float = 0.0, height: float = 0.0) -> Vector3:
	var sample := at(s)
	return Vector3(sample.x + cos(sample.heading) * lateral, height, sample.z - sin(sample.heading) * lateral)

func surface_height(s: float, lateral: float) -> float:
	var d := absf(lateral) - half_width(s)
	if d <= 0.0:
		return 0.0
	if d >= 0.12:
		return SIDEWALK_HEIGHT
	return SIDEWALK_HEIGHT * (d / 0.12)

func surface(s: float, lateral: float, height: float = 0.0) -> Vector3:
	return point(s, lateral, surface_height(s, lateral) + height)

func forward(s: float) -> Vector3:
	var h := at(s).heading
	return Vector3(sin(h), 0.0, cos(h))

func left(s: float) -> Vector3:
	var h := at(s).heading
	return Vector3(cos(h), 0.0, -sin(h))

func half_width(s: float) -> float:
	return at(s).width * 0.5

# Returns Vector2(s, lateral)
func project(x: float, z: float, near: float) -> Vector2:
	var best_s := near
	var best_d := 1e30
	var start := clampf(near - 40.0, first_s(), last_s())
	var stop := clampf(near + 40.0, first_s(), last_s())
	grow(stop + 1.0)
	var s := start
	while s <= stop:
		var sample := at(s)
		var dx := sample.x - x
		var dz := sample.z - z
		var d := dx * dx + dz * dz
		if d < best_d:
			best_d = d
			best_s = s
		s += STEP
	var s0 := at(best_s)
	var h := s0.heading
	var along := clampf((x - s0.x) * sin(h) + (z - s0.z) * cos(h), -STEP, STEP)
	s = clampf(best_s + along, first_s(), last_s())
	var s1 := at(s)
	h = s1.heading
	var lat := (x - s1.x) * cos(h) - (z - s1.z) * sin(h)
	return Vector2(s, lat)

func _advance() -> void:
	var last := _samples[_samples.size() - 1]
	var s := last.s + STEP
	if _lead_left > 0.0 or _home_left > 0.0:
		var width := base_width
		if _lead_left > 0.0:
			_lead_left -= STEP
			_curvature = 0.0 if _lead_left <= 0.0 else _curvature - _lead_curvature
			width = base_width if _lead_left <= 0.0 else last.width - _lead_width
		else:
			_home_left -= STEP
			_curvature = 0.0
			if _home_left <= 0.0:
				_finish_home()
		var heading := last.heading + _curvature * STEP
		var mid := (last.heading + heading) * 0.5
		_samples.append(Sample.new(s, last.x + sin(mid) * STEP, last.z + cos(mid) * STEP, heading, width, _curvature))
		return

	var progress := clampf((s - _base) / 2500.0, 0.0, 1.0)
	_mood_left -= STEP
	if _mood_left <= 0.0:
		mood_windy = not mood_windy
		_mood_left = _dice.rangef(60.0, 160.0 + 60.0 * progress) if mood_windy else _dice.rangef(80.0, 250.0)
		_width_target = _dice.rangef(base_width - 0.3, base_width + 1.4) if mood_windy else _dice.rangef(base_width - 1.2, base_width + 1.0)
		_target_left = 0.0
	_target_left -= STEP
	if _target_left <= 0.0:
		if mood_windy:
			var lim := MAX_CURVATURE * (0.55 + 0.45 * progress) * _windiness
			var sgn := _dice.sign_f() if _target == 0.0 else (-1.0 if _target > 0.0 else 1.0)
			if _dice.chance(0.25):
				sgn = -sgn
			_target = sgn * _dice.rangef(0.35, 1.0) * lim
			_target_left = _dice.rangef(14.0, 36.0)
		else:
			_target = _dice.rangef(-0.004, 0.004)
			_target_left = _dice.rangef(30.0, 70.0)

	var restore := -last.heading * (0.004 if mood_windy else 0.012)
	var wanted := clampf(_target + restore, -MAX_CURVATURE, MAX_CURVATURE)
	_curvature += clampf(wanted - _curvature, -0.004, 0.004)
	if absf(last.heading) > 1.1 and _curvature * last.heading > 0.0:
		_curvature *= 0.5
	var heading := last.heading + _curvature * STEP
	var width := last.width + clampf(_width_target - last.width, -0.03, 0.03)
	var mid := (last.heading + heading) * 0.5
	_samples.append(Sample.new(s, last.x + sin(mid) * STEP, last.z + cos(mid) * STEP, heading, width, _curvature))

func _finish_home() -> void:
	mood_windy = false
	_mood_left = _dice.rangef(60.0, 120.0)
	_width_target = base_width
	_target = 0.0
	_target_left = 0.0
	_curvature = 0.0
