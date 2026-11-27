class_name Dice
extends RefCounted

# Deterministic seeded PRNG + shared Paint/Finish/Layers helpers.
var _rng := RandomNumberGenerator.new()

func _init(seed_val: int = 1) -> void:
	_rng.seed = seed_val

func next_float() -> float:
	return _rng.randf()

func rangef(a: float, b: float) -> float:
	return a + (b - a) * _rng.randf()

func geti(n: int) -> int:
	if n <= 0:
		return 0
	return _rng.randi() % n

func chance(p: float) -> bool:
	return _rng.randf() < p

func pick(items: Array) -> Variant:
	return items[_rng.randi() % items.size()]

func sign_f() -> float:
	return 1.0 if (_rng.randi() & 1) == 0 else -1.0

func sign_i() -> int:
	return 1 if (_rng.randi() & 1) == 0 else -1

func weighted(table: Array) -> StringName:
	var total := 0
	for entry in table:
		total += int(entry[1])
	var roll := geti(total)
	for entry in table:
		var w: int = int(entry[1])
		if roll < w:
			return entry[0]
		roll -= w
	return table[table.size() - 1][0]


class Noise2D:
	var seed_val: int

	func _init(s: int) -> void:
		seed_val = s

	func h(x: int, y: int) -> float:
		var v: int = ((x * 374761393) + (y * 668265263) + (seed_val * 982451653)) & 0x7FFFFFFF
		v = ((v ^ (v >> 13)) * 1274126177) & 0x7FFFFFFF
		return float((v ^ (v >> 16)) & 0xFFFF) / 65535.0

	func value(x: float, y: float) -> float:
		var xi := int(floor(x))
		var yi := int(floor(y))
		var fx := x - float(xi)
		var fy := y - float(yi)
		var sx := fx * fx * (3.0 - 2.0 * fx)
		var sy := fy * fy * (3.0 - 2.0 * fy)
		var a := h(xi, yi) + (h(xi + 1, yi) - h(xi, yi)) * sx
		var b := h(xi, yi + 1) + (h(xi + 1, yi + 1) - h(xi, yi + 1)) * sx
		return a + (b - a) * sy

	func fbm(x: float, y: float, octaves: int) -> float:
		var total := 0.0
		var amp := 0.5
		var sc := 1.0
		var norm := 0.0
		for _i in range(octaves):
			total += value(x * sc, y * sc) * amp
			norm += amp
			amp *= 0.5
			sc *= 2.0
		return total / norm


class Finish:
	const PAINT := 0
	const METAL := 1
	const CHROME := 2
	const CLOTH := 3
	const SKIN := 4
	const WOOD := 5
	const PLASTER := 6
	const GLASS := 7
	const PLASTIC := 8
	const HAIR := 9
	const GLOW := 10


class Layers:
	const WORLD := 1
	const JEEPNEY := 2
	const TRAFFIC := 4
	const PEOPLE := 8
	const DEBRIS := 16
	const FLYING := 32
	const SENSORS := 64
	const GROUND := 128
	const ALL := 0xFF


static var _wear_tex: ImageTexture = null
static var _toon_shader: Shader = null
static var _ink_shader: Shader = null
static var _road_shader: Shader = null
static var _unified_mat: ShaderMaterial = null
static var _ink_mat: ShaderMaterial = null
static var _road_mat: ShaderMaterial = null
static var _cur_ambient := Color(0.541, 0.522, 0.565, 1.0)
static var _cur_fill_col := Color(0.624, 0.784, 1.0, 1.0)
static var _cur_fill_pow: float = 0.18
static var _cur_night_glow: float = 0.0
static var _cur_road_style: int = 0
static var _cur_road_hw: float = 5.25

static func set_lighting_mood(amb: Color, fill_col: Color, fill_pow: float, night_glow: float = 0.0) -> void:
	_cur_ambient = amb
	_cur_fill_col = fill_col
	_cur_fill_pow = fill_pow
	_cur_night_glow = night_glow
	for m in [_unified_mat, _road_mat]:
		if m != null:
			m.set_shader_parameter("ambient_color", amb)
			m.set_shader_parameter("fill_color", fill_col)
			m.set_shader_parameter("fill_power", fill_pow)
	if _unified_mat != null:
		_unified_mat.set_shader_parameter("night_glow", night_glow)
	if _road_mat != null:
		_road_mat.set_shader_parameter("night_glow", night_glow)

static func set_road_appearance(style: int, half_w: float, tint_hex: int = 0x5d5a5c) -> void:
	_cur_road_style = style
	_cur_road_hw = half_w
	if _road_mat != null:
		_road_mat.set_shader_parameter("road_style", style)
		_road_mat.set_shader_parameter("road_half_width", half_w)
		_road_mat.set_shader_parameter("tint", hex_color(tint_hex))

static func clear_caches() -> void:
	_wear_tex = null
	_toon_shader = null
	_ink_shader = null
	_road_shader = null
	_unified_mat = null
	_ink_mat = null
	_road_mat = null

static func hex_color(hex: int) -> Color:
	var r := float((hex >> 16) & 255) / 255.0
	var g := float((hex >> 8) & 255) / 255.0
	var b := float(hex & 255) / 255.0
	return Color(r, g, b, 1.0)

static func srgb_to_linear(c: float) -> float:
	if c <= 0.04045:
		return c / 12.92
	return pow((c + 0.055) / 1.055, 2.4)

# Encodes sRGB hex + finish + wear into vertex color (linear RGB + packed alpha code)
static func paint_code(hex: int, finish: int = Finish.PAINT, wear: int = 2) -> Color:
	var lvl := clampi(wear, 0, 4)
	var r := srgb_to_linear(float((hex >> 16) & 255) / 255.0)
	var g := srgb_to_linear(float((hex >> 8) & 255) / 255.0)
	var b := srgb_to_linear(float(hex & 255) / 255.0)
	var a := (float(finish * 5 + lvl) + 0.5) / 64.0
	return Color(r, g, b, a)

static func wear_texture() -> ImageTexture:
	if _wear_tex != null:
		return _wear_tex
	var size := 256
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var noise := Noise2D.new(7)
	for y in range(size):
		var w := float(y) / float(size)
		for x in range(size):
			var u := float(x) / float(size)
			var edge := minf(minf(u, 1.0 - u), minf(w, 1.0 - w))
			var chips := noise.fbm(u * 9.0, w * 9.0, 4) + clampf(0.16 - edge, 0.0, 0.16) * 3.2
			var rust := noise.fbm(u * 5.0 + 17.0, w * 5.0 + 3.0, 3) * (0.6 + 0.8 * w)
			var grime := pow(w, 3.0) * 0.8 + noise.fbm(u * 3.0 + 40.0, w * 14.0, 2) * 0.35
			var scratch := noise.fbm(u * 40.0 + 3.0, w * 2.5, 2)
			img.set_pixel(x, y, Color(clampf(chips, 0.0, 1.0), clampf(rust, 0.0, 1.0), clampf(grime, 0.0, 1.0), clampf(scratch, 0.0, 1.0)))
	img.generate_mipmaps()
	_wear_tex = ImageTexture.create_from_image(img)
	return _wear_tex

static func unified_material() -> ShaderMaterial:
	if _unified_mat != null:
		return _unified_mat
	_toon_shader = load("res://shaders/toon.gdshader")
	_unified_mat = ShaderMaterial.new()
	_unified_mat.shader = _toon_shader
	_unified_mat.set_shader_parameter("wear_tex", wear_texture())
	_unified_mat.set_shader_parameter("use_vertex_code", true)
	_unified_mat.set_shader_parameter("ambient_color", _cur_ambient)
	_unified_mat.set_shader_parameter("fill_color", _cur_fill_col)
	_unified_mat.set_shader_parameter("fill_power", _cur_fill_pow)
	_unified_mat.set_shader_parameter("night_glow", _cur_night_glow)
	return _unified_mat

static func ink_material() -> ShaderMaterial:
	if _ink_mat != null:
		return _ink_mat
	_ink_shader = load("res://shaders/ink_outline.gdshader")
	_ink_mat = ShaderMaterial.new()
	_ink_mat.shader = _ink_shader
	_ink_mat.set_shader_parameter("ink_pixels", 2.6)
	_ink_mat.set_shader_parameter("ink_distance", 30.0)
	return _ink_mat

static func road_material() -> ShaderMaterial:
	if _road_mat != null:
		return _road_mat
	_road_shader = load("res://shaders/road.gdshader")
	_road_mat = ShaderMaterial.new()
	_road_mat.shader = _road_shader
	_road_mat.set_shader_parameter("tint", hex_color(0x5d5a5c))
	_road_mat.set_shader_parameter("ambient_color", _cur_ambient)
	_road_mat.set_shader_parameter("fill_color", _cur_fill_col)
	_road_mat.set_shader_parameter("fill_power", _cur_fill_pow)
	_road_mat.set_shader_parameter("night_glow", _cur_night_glow)
	_road_mat.set_shader_parameter("road_style", _cur_road_style)
	_road_mat.set_shader_parameter("road_half_width", _cur_road_hw)
	return _road_mat

static func unlit_material(col: Color, transparent: bool = false, double_sided: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = col
	if transparent:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if double_sided:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

static func yaw_quat(angle: float) -> Quaternion:
	return Quaternion(Vector3.UP, angle)

static func align_quat(from_dir: Vector3, to_dir: Vector3) -> Quaternion:
	var d := to_dir.normalized()
	var dot_val := clampf(from_dir.dot(d), -1.0, 1.0)
	if dot_val > 0.99999:
		return Quaternion.IDENTITY
	if dot_val < -0.99999:
		return Quaternion(Vector3.RIGHT, PI)
	var axis := from_dir.cross(d).normalized()
	return Quaternion(axis, acos(dot_val))
