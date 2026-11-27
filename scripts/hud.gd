class_name GameHUD
extends CanvasLayer

# Complete comic-book 2D HUD, screens, stamps, speech bubbles, dial,
# tutorial captions, pause/finish menus, iOS touch controls, and live 3D
# comic cutaway panels (Boarding Cam bottom-left + Fare/Coin Cam bottom-right)!

const C_INK := Color(0.086, 0.063, 0.102)
const C_WHITE := Color(1.0, 1.0, 1.0)
const C_YELLOW := Color(1.0, 0.824, 0.247)
const C_GOLD := Color(1.0, 0.784, 0.118)
const C_RED := Color(1.0, 0.2, 0.282)
const C_GREEN := Color(0.243, 0.878, 0.416)
const C_PINK := Color(1.0, 0.31, 0.639)
const C_CYAN := Color(0.243, 0.757, 1.0)
const C_PAPER := Color(1.0, 0.957, 0.839)
const C_PANEL_WIN := Color(1.0, 0.878, 0.4)
const C_PANEL_LOSE := Color(0.56, 0.70, 1.0)
const C_SHADE := Color(0.05, 0.03, 0.06, 0.62)

class Stamp:
	var text: String
	var pos: Vector3
	var color: Color
	var size: float
	var age: float = 0.0
	var life: float
	var spin: float

	func _init(t: String, p: Vector3, c: Color, sz: float, lf: float, sp: float) -> void:
		text = t; pos = p; color = c; size = sz; life = lf; spin = sp


class ReplyBubble:
	var text: String
	var side: int
	var mood: GameRules.ReplyMood
	var age: float = 0.0
	const LIFE := 2.0

	func _init(t: String, s: int, m: GameRules.ReplyMood) -> void:
		text = t; side = s; mood = m


class PanelCard:
	var kind: StringName # &"board" or &"coins"
	var text: String
	var color: Color
	var amount: int
	var win: bool
	var age: float = 0.0
	var life: float
	var tilt: float

	func _init(k: StringName, t: String, c: Color, a: int, w: bool, lf: float, tl: float) -> void:
		kind = k; text = t; color = c; amount = a; win = w; life = lf; tilt = tl


var font_bold: Font
var font_heavy: Font
var _glare_canvas: Control
var _canvas: Control

# Noon sun glare / sunbeams (port of glare.cr)
var sun_world_pos := Vector3.ZERO
var sun_glare_strength: float = 0.0

# Live state references fed by Main
var mode: GameRules.Mode = GameRules.Mode.TITLE
var menu_idx: int = 0
var pause_idx: int = 0
var difficulty: GameRules.Difficulty = GameRules.Difficulty.ONE_WAY
var location: GameRules.Location = GameRules.Location.BARANGAY
var time_preset: GameRules.TimePreset = GameRules.TimePreset.DAY
var display_hour: float = 11.2
var auto_steer: bool = true
var location_flash: float = 0.0
var time_flash: float = 0.0
var records: GameRules.Records = null
var ledger: GameRules.Ledger = null
var drive: Drive = null
var town: Town = null
var camera: Camera3D = null
var input_ctrl: InputController = null
var slowmo_enabled: bool = true
var muted: bool = false
var new_best: bool = false
var title_hits: Array[Dictionary] = []
var title_clock: float = 0.0
var intro_leave: float = 0.0
var lets_go_age: float = -1.0
var outro_time: float = 0.0
var outro_flare: float = 0.0
var outro_driver_head := Vector3.ZERO
var finish_time: float = 0.0
var finish_driver_head := Vector3.ZERO
var leaving_time: float = 0.0
var tutorial_card: Dictionary = {} # {"title", "body", "age", "clock", "target_3d", "hud", "clear"}
var tutorial_rewinding: bool = false
var tutorial_rewind_at: float = 0.0
var tutorial_slate: float = -1.0
var tutorial_takes: int = 0
var hud_alpha: float = 1.0
var hud_parts := {&"seats": true, &"destinations": true, &"pesos": true, &"clock": true}

func conceal_hud() -> void:
	hud_parts = {&"seats": false, &"destinations": false, &"pesos": false, &"clock": false}
	hud_alpha = 1.0

func show_hud_part(part: StringName) -> void:
	hud_parts[part] = true

func show_all_hud() -> void:
	hud_parts = {&"seats": true, &"destinations": true, &"pesos": true, &"clock": true}
	hud_alpha = 1.0

var stamps: Array[Stamp] = []
var replies: Array[ReplyBubble] = []
var charges: Array[Dictionary] = [] # {"age": float, "amount": int}
var board_panel: PanelCard = null
var coin_panel: PanelCard = null
var shown_pesos: float = 0.0
var flash_timer: float = 0.0
var _time: float = 0.0

# Live 3D cutaway SubViewport for cabin panels (shared World3D with main scene!)
var cabin_viewport: SubViewport = null
var cabin_cam: Camera3D = null

func _ready() -> void:
	layer = 10
	var bold_res := load("res://assets/fonts/Anton-Regular.ttf") as FontFile
	var heavy_res := load("res://assets/fonts/ArchivoBlack-Regular.ttf") as FontFile
	# WebAssembly has no OS system fallback fonts; Anton-Regular includes ₱, ◀▶▲▼, ·, •, etc.
	if heavy_res != null and bold_res != null:
		heavy_res.fallbacks = [bold_res]
	font_bold = bold_res
	font_heavy = heavy_res

	# Additive sunbeams + bloom glare layer underneath the HUD card (port of glare.cr)
	_glare_canvas = Control.new()
	_glare_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_glare_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glare_canvas.material = add_mat
	_glare_canvas.draw.connect(_on_draw_glare)
	add_child(_glare_canvas)

	_canvas = Control.new()
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_on_draw)
	add_child(_canvas)

	# One lightweight SubViewport for live cabin cutaway panels (boarding & coin box!)
	cabin_viewport = SubViewport.new()
	cabin_viewport.size = Vector2i(300, 210)
	cabin_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	cabin_viewport.msaa_3d = Viewport.MSAA_DISABLED
	cabin_cam = Camera3D.new()
	cabin_cam.fov = 58.0
	cabin_cam.near = 0.08
	cabin_cam.far = 120.0
	cabin_viewport.add_child(cabin_cam)
	add_child(cabin_viewport)

func attach_cabin_world(world3d: World3D) -> void:
	if cabin_viewport:
		cabin_viewport.world_3d = world3d

func reset_run() -> void:
	stamps.clear()
	replies.clear()
	charges.clear()
	board_panel = null
	coin_panel = null
	shown_pesos = 0.0
	flash_timer = 0.0

func add_stamp(text: String, pos: Vector3, color: Color, size: float = 34.0, life: float = 0.9) -> void:
	for s in stamps:
		if s.age < 0.35 and s.pos.distance_squared_to(pos) < 9.0 and size < 44.0:
			return
	if stamps.size() > 8:
		stamps.pop_front()
	stamps.append(Stamp.new(text, pos, color, size, life, sin(_time * 13.0 + pos.x) * 0.22))

func add_reply(text: String, side: int, mood: GameRules.ReplyMood) -> void:
	replies = replies.filter(func(r: ReplyBubble) -> bool: return r.side != side)
	replies.append(ReplyBubble.new(text, side, mood))

func add_charge(amount: int = 1) -> void:
	charges.append({"age": 0.0, "amount": maxi(amount, 1)})
	if charges.size() > 10:
		charges.pop_front()

func show_board_panel(role: GameRules.Role, fare_val: int, aboard_count: int) -> void:
	var txt := "SAKAY NA!"
	var col := C_RED
	match role:
		GameRules.Role.HUSBAND, GameRules.Role.WIFE: txt = "THE COUPLE!"; col = C_PINK
		GameRules.Role.BACKPACKER: txt = "BACKPACKER!"; col = C_CYAN
		GameRules.Role.FREE_SPIRIT: txt = "FREE SPIRIT!"; col = C_GREEN
		GameRules.Role.VETERAN: txt = "THE VETERAN!"; col = C_YELLOW
		_:
			txt = "USOG PO!" if aboard_count >= 9 else ("SAKAY NA!" if aboard_count % 2 == 0 else "PARA! SAKAY!")
	board_panel = PanelCard.new(&"board", txt, col, fare_val, true, 2.8, 0.05)

func show_coin_panel(win: bool, amount: int) -> void:
	coin_panel = PanelCard.new(&"coins", "KA-CHING!" if win else "TOINK!", C_YELLOW if win else C_RED, amount, win, 2.2, -0.05)

func step(dt: float, pesos: int, shell_node: Node3D) -> void:
	_time += dt
	for s in stamps: s.age += dt
	stamps = stamps.filter(func(s: Stamp) -> bool: return s.age < s.life)
	for r in replies: r.age += dt
	replies = replies.filter(func(r: ReplyBubble) -> bool: return r.age < ReplyBubble.LIFE)
	for c in charges: c["age"] = float(c["age"]) + dt
	charges = charges.filter(func(c: Dictionary) -> bool: return float(c["age"]) < 0.85)
	location_flash = maxf(0.0, location_flash - dt * 2.5)
	time_flash = maxf(0.0, time_flash - dt * 2.5)

	if board_panel != null:
		board_panel.age += dt
		if board_panel.age > board_panel.life:
			board_panel = null
	if coin_panel != null:
		coin_panel.age += dt
		if coin_panel.age > coin_panel.life:
			coin_panel = null

	# Update live 3D cutaway camera only while a comic panel is actually on screen!
	var active_panel := coin_panel != null or board_panel != null
	if active_panel and is_instance_valid(shell_node) and mode == GameRules.Mode.RUNNING:
		cabin_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		if coin_panel != null:
			var eye_l := Vector3(-0.08, 2.08, -1.6).lerp(Vector3(-0.04, 2.15, 0.15), clampf(coin_panel.age * 1.2, 0.0, 1.0))
			var tgt_l := Vector3(0.1, 1.65, 0.7)
			cabin_cam.global_position = shell_node.to_global(eye_l)
			cabin_cam.look_at(shell_node.to_global(tgt_l), shell_node.global_transform.basis.y)
		else:
			var eye_l := Vector3(0.06, 1.98, -0.8)
			var tgt_l := Vector3(0.0, 1.45, -3.5)
			cabin_cam.global_position = shell_node.to_global(eye_l)
			cabin_cam.look_at(shell_node.to_global(tgt_l), shell_node.global_transform.basis.y)
	else:
		cabin_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED

	var before := shown_pesos
	shown_pesos += (float(pesos) - shown_pesos) * (1.0 - exp(-dt * 9.0))
	if absf(float(pesos) - shown_pesos) < 0.5:
		shown_pesos = float(pesos)
	if float(pesos) > before + 2.0:
		flash_timer = 0.35
	flash_timer = maxf(0.0, flash_timer - dt)
	_glare_canvas.queue_redraw()
	_canvas.queue_redraw()

# --- Safe Area & Hit Testing for Touch / Mouse ------------------------------

func _layout() -> Dictionary:
	var vp := _canvas.get_viewport_rect().size
	var inset_l := 0.0; var inset_t := 0.0; var inset_r := 0.0; var inset_b := 0.0
	if (OS.has_feature("ios") or OS.has_feature("android")) and _canvas.get_viewport() == get_tree().root:
		var sa := Rect2(DisplayServer.get_display_safe_area())
		var ws := Vector2(DisplayServer.window_get_size())
		if ws.x > 1.0 and ws.y > 1.0 and sa.size.x > 1.0:
			var sx := vp.x / ws.x
			var sy := vp.y / ws.y
			inset_l = maxf(0.0, sa.position.x * sx)
			inset_t = maxf(0.0, sa.position.y * sy)
			inset_r = maxf(0.0, (ws.x - sa.end.x) * sx)
			inset_b = maxf(0.0, (ws.y - sa.end.y) * sy)
	var rect := Rect2(inset_l, inset_t, maxf(vp.x - inset_l - inset_r, 320.0), maxf(vp.y - inset_t - inset_b, 200.0))
	var s := minf(rect.size.x / 1280.0, rect.size.y / 800.0)
	return {"vp": vp, "rect": rect, "s": s}

func pause_items() -> Array[String]:
	var items: Array[String] = [
		"RESUME",
		"RESTART",
		"SLOW-MO: %s" % ("ON" if slowmo_enabled else "OFF"),
		"AUDIO: %s" % ("MUTED" if muted else "ON"),
	]
	if input_ctrl != null and input_ctrl.is_mobile:
		items.append("STEERING: %s" % ("SLIDER" if input_ctrl.show_slider() else "TILT"))
		items.append("TILT SENSITIVITY: %s" % input_ctrl.sensitivity_label())
	items.append("QUIT TO TITLE")
	return items

func title_items() -> Array[String]:
	if (input_ctrl != null and input_ctrl.is_mobile) or OS.has_feature("web"):
		return ["PLAY"]
	return ["PLAY", "QUIT"]

func _title_bar_rects(w: float, h: float, s: float) -> Dictionary:
	var bar_h := 74.0 * s
	var bar_y := h - bar_h - 36.0 * s
	var loc_w := 395.0 * s
	var time_w := 270.0 * s
	var sw_w := 330.0 * s
	var gap := 16.0 * s
	var total := loc_w + time_w + sw_w + gap * 2.0
	var x0 := (w - total) * 0.5
	var loc_r := Rect2(x0, bar_y, loc_w, bar_h)
	var time_r := Rect2(loc_r.end.x + gap, bar_y, time_w, bar_h)
	var sw_r := Rect2(time_r.end.x + gap, bar_y, sw_w, bar_h)
	return {"loc": loc_r, "time": time_r, "auto_steer": sw_r}

func _pause_item_rects(w: float, h: float, s: float) -> Array[Rect2]:
	var items := pause_items()
	var n := items.size()
	var rects: Array[Rect2] = []
	if n == 0:
		return rects
	# 2-column comic button grid filling the safe area comfortably (last item centered if odd)
	var rows := int(ceili(float(n) / 2.0))
	var grid_w := minf(w * 0.86, 1520.0 * s)
	var x0 := (w - grid_w) * 0.5
	var top_y := h * 0.26
	var bot_y := h * 0.94
	var gap_x := 28.0 * s
	var gap_y := 22.0 * s
	var col_w := (grid_w - gap_x) * 0.5
	var row_h := clampf((bot_y - top_y - gap_y * float(maxi(rows - 1, 0))) / float(rows), 76.0 * s, 144.0 * s)
	var total_h := row_h * float(rows) + gap_y * float(maxi(rows - 1, 0))
	var y0 := top_y + maxf(0.0, (bot_y - top_y - total_h) * 0.5)

	for i in range(n):
		var r := i / 2
		var c := i % 2
		var ry := y0 + float(r) * (row_h + gap_y)
		if i == n - 1 and (n % 2) == 1:
			var full_w := minf(grid_w * 0.62, col_w * 1.28)
			rects.append(Rect2((w - full_w) * 0.5, ry, full_w, row_h))
		else:
			var rx := x0 + float(c) * (col_w + gap_x)
			rects.append(Rect2(rx, ry, col_w, row_h))
	return rects

func hit_test_tap(pos: Vector2) -> Dictionary:
	var lay := _layout()
	var rect: Rect2 = lay["rect"]
	var s: float = lay["s"]
	var lx := pos.x - rect.position.x
	var ly := pos.y - rect.position.y
	var w := rect.size.x
	var h := rect.size.y
	var pt := Vector2(lx, ly)

	match mode:
		GameRules.Mode.TITLE:
			var bars := _title_bar_rects(w, h, s)
			var loc_r: Rect2 = bars["loc"]
			if loc_r.grow(8.0 * s).has_point(pt):
				return {"kind": &"loc_prev" if lx < loc_r.position.x + loc_r.size.x * 0.5 else &"loc_next"}
			var time_r: Rect2 = bars["time"]
			if time_r.grow(8.0 * s).has_point(pt):
				return {"kind": &"time_next"}
			var sw_r: Rect2 = bars["auto_steer"]
			if sw_r.grow(8.0 * s).has_point(pt):
				return {"kind": &"toggle_auto_steer"}
			if lx < w * 0.58 and ly < loc_r.position.y - 16.0 * s:
				var items := title_items()
				for i in range(items.size()):
					var by := 420.0 * s if i == 0 else (452.0 + float(i) * 56.0) * s
					if ly >= by - 55.0 * s and ly <= by + 18.0 * s:
						return {"kind": &"title_item", "index": i}
		GameRules.Mode.INTRO, GameRules.Mode.TUTORIAL:
			var skip_r := Rect2(w - 205.0 * s, 20.0 * s, 185.0 * s, 64.0 * s)
			if skip_r.has_point(Vector2(lx, ly)):
				return {"kind": &"skip"}
			if mode == GameRules.Mode.TUTORIAL:
				return {"kind": &"confirm"}
		GameRules.Mode.RUNNING:
			var pause_c := Vector2(274.0 * s, 46.0 * s)
			if Vector2(lx, ly).distance_to(pause_c) <= 36.0 * s:
				return {"kind": &"pause"}
			return {"kind": &"honk"}
		GameRules.Mode.PAUSED:
			var prects := _pause_item_rects(w, h, s)
			for i in range(prects.size()):
				if prects[i].grow(6.0 * s).has_point(pt):
					return {"kind": &"pause_item", "index": i}
		GameRules.Mode.FINISH:
			if finish_time > 1.5:
				var again_r := Rect2(30.0 * s, h - 78.0 * s, 175.0 * s, 56.0 * s)
				var title_r := Rect2(225.0 * s, h - 78.0 * s, 175.0 * s, 56.0 * s)
				if again_r.has_point(Vector2(lx, ly)):
					return {"kind": &"again"}
				if title_r.has_point(Vector2(lx, ly)):
					return {"kind": &"to_title"}
	return {"kind": &"none"}

func _picker_rect(i: int, w: float, s: float) -> Rect2:
	var pw := 330.0 * s
	var ph := 290.0 * s
	var gap := 34.0 * s
	var left := (w - (pw * 3.0 + gap * 2.0)) * 0.5
	return Rect2(left + float(i) * (pw + gap), 330.0 * s, pw, ph)

# --- Comic Drawing Helpers --------------------------------------------------

func _on_draw_glare() -> void:
	if sun_glare_strength <= 0.01 or camera == null:
		return
	var pr := _project(sun_world_pos)
	if not pr["ok"]:
		return
	var lay := _layout()
	var s: float = lay["s"]
	var center: Vector2 = pr["pos"]
	if not is_finite(center.x) or not is_finite(center.y) or absf(center.x) > 4000.0 or absf(center.y) > 4000.0:
		return
	var str_v := clampf(sun_glare_strength, 0.0, 1.0)

	# 14 slowly rotating golden volumetric sunbeams (matching glare.cr Glare#fan)
	var rot0 := _time * 0.03
	var unit := 58.0 * s
	var bands := 10
	for i in range(14):
		var odd := (i % 2) == 1
		var a := float(i) * TAU / 14.0 + (0.11 if odd else 0.0) + rot0
		var w_ang := 0.055 if odd else 0.095
		var reach := (9.5 if odd else 16.5) * unit
		var r_start := 0.85 * unit
		for b in range(bands):
			var f0 := float(b) / float(bands)
			var f1 := float(b + 1) / float(bands)
			var r0 := lerpf(r_start, reach, f0)
			var r1 := lerpf(r_start, reach, f1)
			var w0 := lerpf(w_ang, w_ang * 0.55, f0)
			var w1 := lerpf(w_ang, w_ang * 0.55, f1)
			var k := 0.20 * pow(1.0 - (f0 + f1) * 0.5, 1.35) * (0.7 if odd else 1.0) * str_v
			var poly := PackedVector2Array([
				center + Vector2(cos(a - w0), sin(a - w0)) * r0,
				center + Vector2(cos(a - w1), sin(a - w1)) * r1,
				center + Vector2(cos(a + w1), sin(a + w1)) * r1,
				center + Vector2(cos(a + w0), sin(a + w0)) * r0,
			])
			_glare_canvas.draw_colored_polygon(poly, Color(k, 0.92 * k, 0.66 * k, k))

	# Multi-layered radial bloom halo + hot blown-out white sun core (matching Glare::BLOOM)
	var rings := [
		[440.0, Color(0.16, 0.13, 0.07, 0.16)],
		[270.0, Color(0.24, 0.20, 0.11, 0.24)],
		[155.0, Color(0.36, 0.30, 0.18, 0.36)],
		[85.0, Color(0.55, 0.48, 0.34, 0.55)],
		[48.0, Color(0.85, 0.80, 0.66, 0.82)],
	]
	for rg in rings:
		var rad := float(rg[0]) * s
		var c: Color = rg[1]
		_glare_canvas.draw_circle(center, rad, Color(c.r * str_v, c.g * str_v, c.b * str_v, c.a * str_v))

func _draw_text(text: String, pos: Vector2, size: float, col: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, heavy: bool = false, outline_ratio: float = 0.12) -> void:
	var f := font_heavy if heavy else font_bold
	var sz := maxi(int(round(size)), 10)
	var tw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	var x := pos.x
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		x -= tw * 0.5
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		x -= tw
	if outline_ratio > 0.0:
		# Godot's outline_size is centered (half inside, half outside); 2.3x matches Garnet's thick outward 0.09*size ink stamp!
		var osz := maxi(int(round(size * outline_ratio * 2.35)), 4)
		var ink_c := Color(C_INK.r, C_INK.g, C_INK.b, col.a)
		if heavy and size >= 44.0:
			var drop := maxf(size * 0.045, 2.0)
			_canvas.draw_string_outline(f, Vector2(x + drop, pos.y + drop), text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, osz, Color(0.04, 0.02, 0.06, col.a * 0.55))
		_canvas.draw_string_outline(f, Vector2(x, pos.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, osz, ink_c)
	_canvas.draw_string(f, Vector2(x, pos.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)

func _draw_burst(center: Vector2, rx: float, ry: float, points: int, fill: Color, stroke: Color, width: float, rot: float = 0.0) -> void:
	var pts := PackedVector2Array()
	for i in range(points):
		var r := (1.0 if i % 2 == 0 else 0.64) + float(i % 3) * 0.05
		var a := float(i) * TAU / float(points) + rot
		pts.append(center + Vector2(cos(a) * rx * r, sin(a) * ry * r))
	_canvas.draw_colored_polygon(pts, fill)
	pts.append(pts[0])
	_canvas.draw_polyline(pts, stroke, width, true)

func _project(world_pt: Vector3) -> Dictionary:
	if camera == null or camera.is_position_behind(world_pt):
		return {"ok": false, "pos": Vector2.ZERO}
	return {"ok": true, "pos": camera.unproject_position(world_pt)}

# --- Main _draw -------------------------------------------------------------

func _on_draw() -> void:
	var lay := _layout()
	var vp: Vector2 = lay["vp"]
	var rect: Rect2 = lay["rect"]
	var s: float = lay["s"]
	var o := rect.position
	var w := rect.size.x
	var h := rect.size.y

	match mode:
		GameRules.Mode.TITLE, GameRules.Mode.PICKER:
			_draw_title(o, w, h, s, false, 0.0)
		GameRules.Mode.INTRO:
			_draw_title(o, w, h, s, false, intro_leave)
			_draw_skip_button(o, w, s, intro_leave)
		GameRules.Mode.TUTORIAL:
			_draw_gameplay_hud(o, w, h, s)
			if tutorial_rewinding:
				_draw_rewind_tape(vp, o, w, h, s, tutorial_rewind_at)
			elif tutorial_slate > 0.0:
				_draw_take_slate(o, s, tutorial_slate, tutorial_takes)
			if not tutorial_card.is_empty():
				_draw_tutorial_card(o, w, h, s)
			_draw_skip_button(o, w, s, 1.0)
		GameRules.Mode.RUNNING, GameRules.Mode.PAUSED:
			if mode == GameRules.Mode.PAUSED:
				_canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.05, 0.02, 0.08, 0.72))
				_draw_pause(o, w, h, s)
			else:
				_draw_gameplay_hud(o, w, h, s)
				if lets_go_age >= 0.0 and lets_go_age < 1.6:
					_draw_lets_go(o, w, h, s, lets_go_age)
				_draw_touch_controls(o, w, h, s)
		GameRules.Mode.OUTRO:
			_draw_outro(vp, o, w, h, s)
		GameRules.Mode.FINISH:
			_draw_finish(o, w, h, s, 0.0)
		GameRules.Mode.LEAVING:
			if leaving_time < 0.45:
				_draw_finish(o, w, h, s, clampf(leaving_time / 0.45, 0.0, 1.0))
			if outro_flare > 0.01:
				_canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(1.0, 0.985, 0.93, clampf(outro_flare, 0.0, 1.0)))

func _draw_title(o: Vector2, w: float, h: float, s: float, picking: bool, leave: float) -> void:
	var fade := clampf(1.0 - leave, 0.0, 1.0)
	if title_clock < 0.25:
		_canvas.draw_rect(Rect2(Vector2.ZERO, _canvas.get_viewport_rect().size), Color(1, 1, 1, (1.0 - title_clock / 0.25) * 0.75))

	# Comic stamps over the frozen wreckage
	for i in range(mini(title_hits.size(), 5)):
		var appear := title_clock - float(i) * 0.07
		if appear < 0.0 or fade <= 0.05:
			continue
		var pr := _project((title_hits[i]["pos"] as Vector3) + Vector3(0, 1.6, 0))
		if not pr["ok"]:
			continue
		var txt: String = title_hits[i]["text"]
		var pop := appear / 0.12 * 1.25 if appear < 0.12 else 1.25 - 0.25 * minf((appear - 0.12) / 0.2, 1.0)
		var sz := (44.0 if txt == "KRASH!" else 34.0) * s * pop * (0.4 + 0.6 * fade)
		var p: Vector2 = pr["pos"]
		_draw_burst(p, sz * 1.85, sz * 1.15, 14, Color(1, 1, 1, fade), Color(C_INK.r, C_INK.g, C_INK.b, fade), 4.0 * s, float(i) * 0.2)
		var c := C_RED if txt == "KRASH!" else C_YELLOW
		_draw_text(txt, p + Vector2(0, sz * 0.34), sz, Color(c.r, c.g, c.b, fade), HORIZONTAL_ALIGNMENT_CENTER, true)

	# Bouncing JEEPNEY JAM! logo
	var bounce := sin(_time * 3.0) * 5.0 * s
	var lift := leave * leave * 520.0 * s
	var logo_c := o + Vector2(w * (0.5 if picking else 0.30), (112.0 if picking else 155.0) * s + bounce - lift)
	var j_sz := (92.0 if picking else 112.0) * s
	var jam_sz := (104.0 if picking else 126.0) * s
	_draw_text("JEEPNEY", logo_c, j_sz, C_YELLOW, HORIZONTAL_ALIGNMENT_CENTER, true, 0.14)
	_draw_text("JAM!", logo_c + Vector2(34.0 * s, (88.0 if picking else 108.0) * s), jam_sz, C_RED, HORIZONTAL_ALIGNMENT_CENTER, true, 0.14)

	if leave >= 1.0:
		return
	var items := title_items()
	var slide := leave * leave * 700.0 * s
	for i in range(items.size()):
		var by := 420.0 * s if i == 0 else (452.0 + float(i) * 56.0) * s
		var sel := i == menu_idx
		var sz := (60.0 if i == 0 else 38.0) * s * (1.1 if sel else 1.0)
		_draw_text(("> " + items[i]) if sel else items[i], o + Vector2(w * 0.10 - slide, by), sz, C_YELLOW if sel else C_WHITE, HORIZONTAL_ALIGNMENT_LEFT, i == 0)

	# Bottom independent configuration strip (Location swipe L/R, Time swipe U/D, Auto-Steer switch)
	var drop := leave * leave * 280.0 * s
	var bars := _title_bar_rects(w, h, s)

	# 1) Location selector card (left/right swipeable)
	var loc_r: Rect2 = bars["loc"]
	loc_r.position += o + Vector2(0.0, drop)
	_canvas.draw_rect(Rect2(loc_r.position + Vector2(5.0 * s, 6.0 * s), loc_r.size), Color(0.05, 0.02, 0.08, 0.58))
	var loc_bg := C_PAPER.lerp(C_PANEL_WIN, location_flash * 0.7)
	_canvas.draw_rect(loc_r, loc_bg)
	_canvas.draw_rect(loc_r, C_INK, false, 4.5 * s)
	var loc_cx := loc_r.position.x + loc_r.size.x * 0.5
	_draw_text("◀", Vector2(loc_r.position.x + 22.0 * s, loc_r.position.y + 42.0 * s), 26.0 * s, C_RED, HORIZONTAL_ALIGNMENT_CENTER, true, 0.0)
	_draw_text("▶", Vector2(loc_r.end.x - 22.0 * s, loc_r.position.y + 42.0 * s), 26.0 * s, C_RED, HORIZONTAL_ALIGNMENT_CENTER, true, 0.0)
	_draw_text(GameRules.location_label(location), Vector2(loc_cx, loc_r.position.y + 34.0 * s), 28.0 * s, C_RED, HORIZONTAL_ALIGNMENT_CENTER, true, 0.08)
	_draw_text(GameRules.location_blurb(location), Vector2(loc_cx, loc_r.position.y + 58.0 * s), 16.0 * s, C_INK, HORIZONTAL_ALIGNMENT_CENTER, false, 0.0)
	# 3 location pip dots right above card
	for i in range(3):
		var pc := Vector2(loc_cx + float(i - 1) * 18.0 * s, loc_r.position.y - 12.0 * s)
		_canvas.draw_circle(pc, (6.5 if i == int(location) else 4.5) * s, C_YELLOW if i == int(location) else Color(1, 1, 1, 0.55))
		_canvas.draw_arc(pc, (6.5 if i == int(location) else 4.5) * s, 0.0, TAU, 12, C_INK, 2.0 * s)

	# 2) Time-of-day selector card (up/down swipeable, smooth 24h lighting!)
	var time_r: Rect2 = bars["time"]
	time_r.position += o + Vector2(0.0, drop)
	_canvas.draw_rect(Rect2(time_r.position + Vector2(5.0 * s, 6.0 * s), time_r.size), Color(0.05, 0.02, 0.08, 0.58))
	var is_night := display_hour < 5.5 or display_hour > 18.8
	var time_bg := (Color(0.14, 0.18, 0.34) if is_night else C_PAPER).lerp(C_PANEL_WIN, time_flash * 0.55)
	_canvas.draw_rect(time_r, time_bg)
	_canvas.draw_rect(time_r, C_INK, false, 4.5 * s)
	var time_cx := time_r.position.x + time_r.size.x * 0.5
	var t_fg := C_YELLOW if is_night else C_CYAN
	var t_sub := C_WHITE if is_night else C_INK
	_draw_text("▲▼", Vector2(time_r.position.x + 28.0 * s, time_r.position.y + 44.0 * s), 20.0 * s, t_fg, HORIZONTAL_ALIGNMENT_CENTER, true, 0.0)
	_draw_text(GameRules.time_preset_label(time_preset), Vector2(time_cx + 12.0 * s, time_r.position.y + 34.0 * s), 27.0 * s, t_fg, HORIZONTAL_ALIGNMENT_CENTER, true, 0.08)
	_draw_text(GameRules.format_hour(display_hour), Vector2(time_cx + 12.0 * s, time_r.position.y + 58.0 * s), 17.0 * s, t_sub, HORIZONTAL_ALIGNMENT_CENTER, false, 0.0)

	# 3) Auto-Steer toggle switch at bottom-right
	var sw_r: Rect2 = bars["auto_steer"]
	sw_r.position += o + Vector2(0.0, drop)
	_canvas.draw_rect(Rect2(sw_r.position + Vector2(5.0 * s, 6.0 * s), sw_r.size), Color(0.05, 0.02, 0.08, 0.58))
	_canvas.draw_rect(sw_r, C_PAPER)
	_canvas.draw_rect(sw_r, C_INK, false, 4.5 * s)
	_draw_text("AUTO-STEER", Vector2(sw_r.position.x + 18.0 * s, sw_r.position.y + 34.0 * s), 21.0 * s, C_INK, HORIZONTAL_ALIGNMENT_LEFT, true, 0.0)
	var best := records.best_for(location, auto_steer) if records != null else -1.0
	var btxt := ("BEST %d:%04.1f" % [int(best / 60.0), fmod(best, 60.0)]) if best > 0.0 else "NO RECORD"
	_draw_text(btxt, Vector2(sw_r.position.x + 18.0 * s, sw_r.position.y + 58.0 * s), 16.0 * s, C_GREEN if best > 0.0 else Color(0.45, 0.39, 0.48), HORIZONTAL_ALIGNMENT_LEFT, false, 0.0)
	# Tactile sliding toggle pill
	var track_w := 88.0 * s
	var track_h := 36.0 * s
	var track_r := Rect2(sw_r.end.x - track_w - 16.0 * s, sw_r.position.y + (sw_r.size.y - track_h) * 0.5, track_w, track_h)
	_canvas.draw_rect(track_r, C_GREEN if auto_steer else Color(0.75, 0.25, 0.30))
	_canvas.draw_rect(track_r, C_INK, false, 3.5 * s)
	var knob_x := (track_r.end.x - 18.0 * s) if auto_steer else (track_r.position.x + 18.0 * s)
	_canvas.draw_circle(Vector2(knob_x, track_r.get_center().y), 13.0 * s, C_WHITE)
	_canvas.draw_arc(Vector2(knob_x, track_r.get_center().y), 13.0 * s, 0.0, TAU, 16, C_INK, 3.0 * s)
	var st_x := (track_r.position.x + 28.0 * s) if auto_steer else (track_r.end.x - 28.0 * s)
	_draw_text("ON" if auto_steer else "OFF", Vector2(st_x, track_r.get_center().y + 7.0 * s), 18.0 * s, C_WHITE, HORIZONTAL_ALIGNMENT_CENTER, true, 0.08)

	# Bottom gesture hint
	var hint := "SWIPE ◀ ▶ LOCATION  ·  SWIPE ▲ ▼ LIGHTING  ·  TAP AUTO-STEER"
	_draw_text(hint, o + Vector2(w * 0.5, h - 10.0 * s + drop), 18.0 * s, Color(1, 1, 1, 0.92 * fade), HORIZONTAL_ALIGNMENT_CENTER)

func _draw_picker(o: Vector2, w: float, h: float, s: float, leave: float) -> void:
	var drop := leave * leave * 600.0 * s
	_draw_text("PICK YOUR ROUTE!", o + Vector2(w * 0.5, 312.0 * s + drop), 46.0 * s, C_WHITE, HORIZONTAL_ALIGNMENT_CENTER, true)
	var diffs := [GameRules.Difficulty.ONE_WAY, GameRules.Difficulty.NO_ASSIST, GameRules.Difficulty.TWO_WAY]
	for i in range(3):
		var d: GameRules.Difficulty = diffs[i]
		var chosen := d == difficulty
		var pr := _picker_rect(i, w, s)
		pr.position += o + Vector2(0, (-14.0 * s - sin(_time * 4.0) * 3.0 * s if chosen else 0.0) + drop * (1.0 + float(i) * 0.25))
		_canvas.draw_rect(Rect2(pr.position + Vector2(8.0 * s, 10.0 * s), pr.size), Color(0.05, 0.02, 0.08, 0.55))
		_canvas.draw_rect(pr, C_PANEL_WIN if chosen else C_PAPER)
		_canvas.draw_rect(pr, C_INK, false, (7.0 if chosen else 5.0) * s)
		var cx := pr.position.x + pr.size.x * 0.5
		var lbl := GameRules.difficulty_label(d)
		_draw_text(lbl, Vector2(cx, pr.position.y + 64.0 * s), (32.0 if lbl.length() > 10 else 42.0) * s, C_RED if chosen else C_CYAN, HORIZONTAL_ALIGNMENT_CENTER, true)
		var lines := GameRules.difficulty_blurb(d)
		for k in range(lines.size()):
			_draw_text(lines[k], Vector2(cx, pr.position.y + (122.0 + float(k) * 30.0) * s), 22.0 * s, C_INK, HORIZONTAL_ALIGNMENT_CENTER, false, 0.0)
		var best := records.best(d) if records != null else -1.0
		var btxt := ("BEST  %d:%04.1f" % [int(best / 60.0), fmod(best, 60.0)]) if best > 0.0 else "NO RECORD YET"
		_draw_text(btxt, Vector2(cx, pr.end.y - 58.0 * s), 23.0 * s, C_GREEN if best > 0.0 else Color(0.42, 0.36, 0.44), HORIZONTAL_ALIGNMENT_CENTER, false, 0.0)
		if chosen:
			_draw_text("GO!", Vector2(cx, pr.end.y - 16.0 * s), 34.0 * s, C_YELLOW, HORIZONTAL_ALIGNMENT_CENTER, true)
	var hint := "tap a route to go" if (input_ctrl != null and input_ctrl.is_mobile) else "< > choose  ·  ENTER go  ·  ESC back"
	_draw_text(hint, o + Vector2(w * 0.5, h - 32.0 * s + drop), 22.0 * s, C_WHITE, HORIZONTAL_ALIGNMENT_CENTER)

func _draw_gameplay_hud(o: Vector2, w: float, h: float, s: float) -> void:
	if drive == null or town == null or ledger == null:
		return
	# Action speed lines during drift / slow-mo
	if drive.drifting or town.is_slowmo():
		var variant := int(_time * 24.0) % 6
		var c := o + Vector2(w * 0.5, h * 0.5)
		var m := maxf(w, h)
		for i in range(22):
			var a := float(i) * TAU / 22.0 + sin(float(variant * 31 + i)) * 0.05
			var r0 := m * (0.42 + 0.05 * sin(float(variant * 47 + i * 3)))
			var r1 := m * 0.82
			_canvas.draw_line(c + Vector2(cos(a) * r0, sin(a) * r0 * 0.7), c + Vector2(cos(a) * r1, sin(a) * r1 * 0.7), Color(1, 1, 1, 0.3), 3.0 * s)

	# World-projected comic impact stamps
	for st in stamps:
		var pr := _project(st.pos + Vector3(0, 1.2 + st.age * 1.4, 0))
		if not pr["ok"]:
			continue
		var k := st.age / st.life
		var pop := st.age / 0.12 * 1.3 if st.age < 0.12 else 1.3 - 0.3 * minf((st.age - 0.12) / 0.2, 1.0)
		var alpha := 1.0 - clampf((k - 0.7) / 0.3, 0.0, 1.0)
		var sz := st.size * s * pop
		var p: Vector2 = pr["pos"]
		_draw_burst(p, sz * 1.7, sz * 1.05, 12, Color(1, 1, 1, alpha), Color(C_INK.r, C_INK.g, C_INK.b, alpha), 3.5 * s, st.spin)
		_draw_text(st.text, p + Vector2(0, sz * 0.34), sz, Color(st.color.r, st.color.g, st.color.b, alpha), HORIZONTAL_ALIGNMENT_CENTER, true)

	# Rider shouted speech bubbles
	for r in replies:
		var sz := 30.0 * s
		var tw := font_bold.get_string_size(r.text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(sz)).x
		var hw := tw * 0.5 + 24.0 * s
		var hh := sz * 0.9
		var outward := -1.0 if r.side > 0 else 1.0
		var alpha := 1.0 - clampf((r.age - (ReplyBubble.LIFE - 0.35)) / 0.35, 0.0, 1.0)
		var shake := sin(r.age * 70.0) * 4.0 * s * maxf(1.0 - r.age * 2.0, 0.0) if r.mood == GameRules.ReplyMood.ANGRY else 0.0
		var bc := o + Vector2(w * 0.5 + outward * w * 0.19 + shake, h * 0.21 - r.age * 6.0 * s)
		var fill := C_PANEL_WIN if r.mood == GameRules.ReplyMood.DELIGHT else C_WHITE
		var tcol := C_GREEN
		match r.mood:
			GameRules.ReplyMood.DELIGHT: tcol = C_PINK
			GameRules.ReplyMood.ANGRY: tcol = C_RED
			GameRules.ReplyMood.MISSED: tcol = C_CYAN
		if r.mood == GameRules.ReplyMood.ANGRY:
			_draw_burst(bc, hw * 1.25, hh * 1.35, 18, Color(fill.r, fill.g, fill.b, alpha), Color(C_INK.r, C_INK.g, C_INK.b, alpha), 4.0 * s)
		else:
			var rr := Rect2(bc.x - hw, bc.y - hh, hw * 2.0, hh * 2.0)
			_canvas.draw_rect(rr, Color(fill.r, fill.g, fill.b, alpha))
			_canvas.draw_rect(rr, Color(C_INK.r, C_INK.g, C_INK.b, alpha), false, 4.0 * s)
		_draw_text(r.text, bc + Vector2(0, sz * 0.35), sz, Color(tcol.r, tcol.g, tcol.b, alpha), HORIZONTAL_ALIGNMENT_CENTER)

	if hud_alpha > 0.05:
		if hud_parts.get(&"pesos", true):
			# Top-centre Pesos
			var val := int(round(shown_pesos))
			var debt := val < 0
			var ptxt := ("-₱%d" % absi(val)) if debt else ("₱%d" % val)
			var psz := (60.0 + flash_timer * 38.0) * s
			var pcol := C_RED if debt else (C_GREEN if flash_timer > 0.0 else C_YELLOW)
			_draw_text(ptxt, o + Vector2(w * 0.5, 74.0 * s), psz, pcol, HORIZONTAL_ALIGNMENT_CENTER, true)
			_draw_text("UTANG!" if debt else ("/ ₱%d" % ledger.goal), o + Vector2(w * 0.5, 102.0 * s), 20.0 * s, C_RED if debt else C_WHITE, HORIZONTAL_ALIGNMENT_CENTER)
			for i in range(charges.size()):
				var age := float(charges[i]["age"])
				var amt := int(charges[i]["amount"])
				var a := clampf(1.0 - age / 0.85, 0.0, 1.0)
				var csz := (28.0 if amt >= 2 else 24.0) * s
				_draw_text("-₱%d" % amt, o + Vector2(w * 0.5 + (125.0 + float(i % 4) * 14.0) * s, (42.0 + float(i % 4) * 16.0 - age * 64.0) * s), csz, Color(C_RED.r, C_RED.g, C_RED.b, a), HORIZONTAL_ALIGNMENT_LEFT, amt >= 2)

		if hud_parts.get(&"clock", true):
			# Top-right Timer & Location / Auto-Steer badge
			var el := ledger.elapsed
			_draw_text("%d:%04.1f" % [int(el / 60.0), fmod(el, 60.0)], o + Vector2(w - 28.0 * s, 56.0 * s), 40.0 * s, C_WHITE, HORIZONTAL_ALIGNMENT_RIGHT, true)
			var badge := "%s · %s" % [GameRules.location_short(location), "AUTO" if auto_steer else "MANUAL"]
			_draw_text(badge, o + Vector2(w - 28.0 * s, 82.0 * s), 18.0 * s, C_CYAN, HORIZONTAL_ALIGNMENT_RIGHT)

		if hud_parts.get(&"seats", true):
			# Top-left 12 Seat Pips
			var taken := town.seats_taken()
			_draw_text("PUNO NA!" if taken >= Town.SEATS else "SEATS %d/%d" % [taken, Town.SEATS], o + Vector2(26.0 * s, 34.0 * s), 22.0 * s, C_RED if taken >= Town.SEATS else C_WHITE)
			for i in range(12):
				var pc := o + Vector2((38.0 + float(i % 6) * 26.0) * s, (56.0 + float(i / 6) * 26.0) * s)
				_canvas.draw_circle(pc, 10.0 * s, C_YELLOW if i < taken else Color(0.2, 0.2, 0.25, 0.6))
				_canvas.draw_arc(pc, 10.0 * s, 0.0, TAU, 16, C_INK, 2.5 * s)

		if hud_parts.get(&"destinations", true):
			# Upcoming destinations list
			var riders_list := town.riders()
			riders_list.sort_custom(func(a: Town.Person, b: Town.Person) -> bool:
				var sa := a.fare.destination.s if (a.fare != null and a.fare.destination != null) else 1e9
				var sb := b.fare.destination.s if (b.fare != null and b.fare.destination != null) else 1e9
				return sa < sb
			)
			var dy := 130.0 * s
			for idx in range(mini(riders_list.size(), 6)):
				var r := riders_list[idx]
				if r.fare == null:
					continue
				_canvas.draw_rect(Rect2(o + Vector2(20.0 * s, dy - 22.0 * s), Vector2(252.0 * s, 34.0 * s)), C_SHADE)
				for c in range(r.fare.coins()):
					var cc := o + Vector2((36.0 + float(c) * 16.0) * s, dy - 5.0 * s)
					_canvas.draw_circle(cc, 7.5 * s, C_GOLD)
					_canvas.draw_arc(cc, 7.5 * s, 0.0, TAU, 12, C_INK, 2.0 * s)
				var tx := (38.0 + float(r.fare.coins()) * 16.0 + 4.0) * s
				var tag := _special_tag(r.fare)
				if not tag.is_empty():
					_draw_text(tag["text"], o + Vector2(tx, dy + 2.0 * s), 15.0 * s, tag["col"])
				var d_lbl := "..."
				var in_zone := false
				if r.fare.destination != null:
					var dist := r.fare.destination.s - drive.s
					var arrow := "<" if r.fare.destination.side > 0 else ">"
					if dist < -3.0: d_lbl = "PARA!"
					elif dist < Town.DROP_ZONE: d_lbl = "NOW! %s" % arrow; in_zone = true
					else: d_lbl = "%dm %s" % [int(round(dist)), arrow]
				_draw_text(d_lbl, o + Vector2(264.0 * s, dy + 2.0 * s), 19.0 * s, C_GREEN if in_zone else C_WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
				dy += 39.0 * s

	# Drop-Off Angle Dial
	if town.dial != null:
		_draw_dial(o, w, h, s)

	# Live 3D Comic Cutaway Panels (bottom-left Boarding, bottom-right Coin Box)
	if board_panel != null:
		_draw_comic_panel(board_panel, o + Vector2(180.0 * s, h - 128.0 * s), s, -1.0)
	if coin_panel != null:
		_draw_comic_panel(coin_panel, o + Vector2(w - 180.0 * s, h - 128.0 * s), s, 1.0)

func _special_tag(f: GameRules.Fare) -> Dictionary:
	match f.role:
		GameRules.Role.HUSBAND, GameRules.Role.WIFE:
			return {"text": "COUPLE +50%" if f.partner_aboard else "COUPLE ₱0", "col": C_PINK if f.partner_aboard else C_RED}
		GameRules.Role.BACKPACKER:
			return {"text": "+25%", "col": C_CYAN}
		GameRules.Role.FREE_SPIRIT:
			return {"text": "PEACE +100%" if f.peaceful else "PEACE LOST", "col": C_GREEN if f.peaceful else C_RED}
		GameRules.Role.VETERAN:
			return {"text": "VET +%d%%" % (f.carnage * 5), "col": C_YELLOW}
	return {}

func _draw_dial(o: Vector2, w: float, h: float, s: float) -> void:
	var d := town.dial
	var pr := _project(drive.rear() + Vector3(0, 2.6, 0))
	var center: Vector2 = pr["pos"] if pr["ok"] else (o + Vector2(w * 0.5, h * 0.42))
	var side := town.dial_side
	var radius := 120.0 * s
	var base := PI if side > 0 else 0.0
	var flip := 1.0 if side > 0 else -1.0
	var to_ang := func(a: float) -> float: return base - a * flip - PI * 0.5

	_draw_wedge(center, radius + 10.0 * s, to_ang.call(-GameRules.Dial.RANGE - 0.15), to_ang.call(GameRules.Dial.RANGE + 0.15), Color(1.0, 0.97, 0.85, 0.92), C_INK, 5.0 * s)
	_draw_wedge(center, radius, to_ang.call(d.target - d.wedge), to_ang.call(d.target + d.wedge), C_GREEN, Color.TRANSPARENT, 0.0)
	_draw_wedge(center, radius, to_ang.call(d.target - d.wedge * 0.3), to_ang.call(d.target + d.wedge * 0.3), C_YELLOW, Color.TRANSPARENT, 0.0)
	var arm_a: float = to_ang.call(d.arm)
	var tip := center + Vector2(cos(arm_a), sin(arm_a)) * (radius * 1.08)
	_canvas.draw_line(center, tip, C_INK, 9.0 * s, true)
	_canvas.draw_line(center, tip, C_RED, 5.0 * s, true)
	_canvas.draw_circle(center, 10.0 * s, C_INK)
	_draw_text("LET GO!", center + Vector2(0, 48.0 * s), 28.0 * s, C_YELLOW, HORIZONTAL_ALIGNMENT_CENTER, true)

func _draw_wedge(c: Vector2, r: float, a0: float, a1: float, fill: Color, stroke: Color, sw: float) -> void:
	var pts := PackedVector2Array([c])
	var steps := 24
	for i in range(steps + 1):
		var a := lerpf(a0, a1, float(i) / float(steps))
		pts.append(c + Vector2(cos(a) * r, sin(a) * r))
	_canvas.draw_colored_polygon(pts, fill)
	if sw > 0.0:
		pts.append(c)
		_canvas.draw_polyline(pts, stroke, sw, true)

func _draw_comic_panel(panel: PanelCard, center: Vector2, s: float, away: float) -> void:
	var appear := clampf(panel.age / 0.18, 0.0, 1.0)
	var leave := clampf((panel.age - (panel.life - 0.28)) / 0.28, 0.0, 1.0)
	var sc := s * (0.6 + 0.4 * appear)
	var pw := 300.0 * sc
	var ph := 210.0 * sc
	var pos := center + Vector2(away * leave * 420.0 * s - pw * 0.5, -ph * 0.5)
	var r := Rect2(pos, Vector2(pw, ph))
	_canvas.draw_rect(Rect2(pos + Vector2(6.0 * s, 8.0 * s), Vector2(pw, ph)), Color(0.05, 0.02, 0.08, 0.55))
	_canvas.draw_rect(r, C_PANEL_WIN if panel.win else C_PANEL_LOSE)
	if cabin_viewport != null and cabin_viewport.get_texture() != null:
		_canvas.draw_texture_rect(cabin_viewport.get_texture(), r.grow(-4.0 * s), false)
	_canvas.draw_rect(r, C_INK, false, 6.0 * s)
	_canvas.draw_rect(Rect2(pos + Vector2(10.0 * s, 10.0 * s), Vector2(165.0 * s, 34.0 * s)), C_WHITE)
	_canvas.draw_rect(Rect2(pos + Vector2(10.0 * s, 10.0 * s), Vector2(165.0 * s, 34.0 * s)), C_INK, false, 3.0 * s)
	_draw_text(panel.text, pos + Vector2(18.0 * s, 35.0 * s), 23.0 * s, panel.color)
	if panel.amount > 0 or panel.kind == &"coins":
		var amt_txt := ("+₱%d" % panel.amount) if (panel.kind == &"coins" and panel.win) else (("₱0") if panel.kind == &"coins" else ("₱%d" % panel.amount))
		_draw_text(amt_txt, pos + Vector2(pw - 14.0 * s, ph - 14.0 * s), 30.0 * s, C_GREEN if panel.win else C_WHITE, HORIZONTAL_ALIGNMENT_RIGHT, true)

func _draw_skip_button(o: Vector2, w: float, s: float, alpha: float) -> void:
	if alpha <= 0.05:
		return
	var r := Rect2(o + Vector2(w - 196.0 * s, 24.0 * s), Vector2(172.0 * s, 52.0 * s))
	_canvas.draw_rect(r, Color(0.05, 0.03, 0.08, 0.72 * alpha))
	_canvas.draw_rect(r, Color(1, 1, 1, alpha), false, 3.0 * s)
	_draw_text("SKIP >>", r.position + Vector2(r.size.x * 0.5, 36.0 * s), 26.0 * s, Color(1, 1, 1, alpha), HORIZONTAL_ALIGNMENT_CENTER)

func _wrap_lines(paragraphs: Array, f: Font, sz: int, max_w: float) -> Array[String]:
	var out: Array[String] = []
	for para in paragraphs:
		var words := String(para).split(" ")
		var cur := ""
		for wd in words:
			var test := wd if cur == "" else (cur + " " + wd)
			if f.get_string_size(test, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > max_w and cur != "":
				out.append(cur)
				cur = wd
			else:
				cur = test
		if cur != "":
			out.append(cur)
	return out

func _draw_rewind_tape(vp: Vector2, o: Vector2, _w: float, _h: float, s: float, at: float) -> void:
	_canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(0.1, 0.2, 0.45, 0.22))
	var band := clampf(round(8.0 * s), 4.0, 40.0)
	var scroll := fmod(at * 90.0 * s, band)
	var y := -band
	while y < vp.y + band:
		_canvas.draw_rect(Rect2(0.0, y - scroll, vp.x, band * 0.35), Color(1.0, 1.0, 1.0, 0.07))
		y += band
	var gy := vp.y - fmod(at * 0.9, 1.0) * (vp.y + 80.0 * s)
	_canvas.draw_rect(Rect2(0.0, gy, vp.x, 26.0 * s), Color(1.0, 1.0, 1.0, 0.13))
	if int(at * 2.5) % 2 == 1 and at > 0.4:
		return
	var x := o.x + 60.0 * s
	var cy := o.y + 120.0 * s
	for i in range(2):
		var ox := x + float(i) * 30.0 * s
		var tri := PackedVector2Array([
			Vector2(ox + 30.0 * s, cy - 20.0 * s),
			Vector2(ox, cy),
			Vector2(ox + 30.0 * s, cy + 20.0 * s),
		])
		_canvas.draw_colored_polygon(tri, C_WHITE)
		tri.append(tri[0])
		_canvas.draw_polyline(tri, C_INK, 4.0 * s, true)
	_draw_text("REWIND", Vector2(x + 76.0 * s, cy + 15.0 * s), 44.0 * s, C_WHITE, HORIZONTAL_ALIGNMENT_LEFT, true)

func _draw_take_slate(o: Vector2, s: float, rem: float, take_n: int) -> void:
	var alpha := minf(rem / 0.3, 1.0)
	var x := o.x + 60.0 * s
	var cy := o.y + 120.0 * s
	var tri := PackedVector2Array([
		Vector2(x, cy - 20.0 * s),
		Vector2(x + 32.0 * s, cy),
		Vector2(x, cy + 20.0 * s),
	])
	_canvas.draw_colored_polygon(tri, Color(C_YELLOW.r, C_YELLOW.g, C_YELLOW.b, alpha))
	tri.append(tri[0])
	_canvas.draw_polyline(tri, Color(C_INK.r, C_INK.g, C_INK.b, alpha), 4.0 * s, true)
	_draw_text("TAKE %d" % take_n, Vector2(x + 48.0 * s, cy + 15.0 * s), 44.0 * s, Color(C_YELLOW.r, C_YELLOW.g, C_YELLOW.b, alpha), HORIZONTAL_ALIGNMENT_LEFT, true)

func _draw_tutorial_card(o: Vector2, w: float, h: float, s: float) -> void:
	var title: String = tutorial_card.get("title", "")
	var raw_body: Array = tutorial_card.get("body", [])
	var body_sz := maxi(int(round(23.0 * s)), 12)
	var bw := 540.0 * s
	var lines := _wrap_lines(raw_body, font_bold, body_sz, bw - 48.0 * s)
	var bh := (84.0 + float(lines.size()) * 31.0 + 44.0) * s

	var has_tp := false
	var tp := Vector2.ZERO
	if tutorial_card.has("target_3d"):
		var pr := _project(tutorial_card["target_3d"])
		if pr["ok"]:
			var p: Vector2 = pr["pos"]
			if p.x > o.x - 40.0 and p.x < o.x + w + 40.0 and p.y > o.y - 40.0 and p.y < o.y + h + 40.0:
				has_tp = true
				tp = p
	elif tutorial_card.get("hud", &"") != &"":
		has_tp = true
		match tutorial_card["hud"]:
			&"pesos": tp = o + Vector2(w * 0.5 + 75.0 * s, 72.0 * s)
			&"clock": tp = o + Vector2(w - 115.0 * s, 68.0 * s)
			&"coins": tp = o + Vector2(w - 185.0 * s, h - 140.0 * s)
			_: has_tp = false

	# Choose clean placement clear of the dial & target point
	var rx := o.x + (w - bw) * 0.5
	var ry := o.y + 105.0 * s
	if tutorial_card.get("clear", &"") == &"dial":
		var dpr := _project(drive.rear() + Vector3(0, 2.6, 0)) if drive != null else {"ok": false}
		var dc: Vector2 = dpr["pos"] if dpr["ok"] else (o + Vector2(w * 0.5, h * 0.42))
		if dc.x > o.x + w * 0.48:
			rx = o.x + 36.0 * s
		else:
			rx = o.x + w - bw - 36.0 * s
		ry = o.y + h - bh - 44.0 * s
	elif has_tp:
		if tp.y < o.y + h * 0.42:
			ry = o.y + h - bh - 44.0 * s
		else:
			ry = o.y + 100.0 * s
		if tp.x > o.x + w * 0.55:
			rx = o.x + 48.0 * s
		elif tp.x < o.x + w * 0.45:
			rx = o.x + w - bw - 48.0 * s

	var r := Rect2(Vector2(rx, ry), Vector2(bw, bh))
	if has_tp:
		var from := Vector2(clampf(tp.x, r.position.x + 32.0 * s, r.end.x - 32.0 * s),
			r.end.y if tp.y > r.get_center().y else r.position.y)
		var dir := (tp - from)
		var dist := dir.length()
		if dist > 26.0 * s:
			var u := dir / dist
			var tip := tp - u * 12.0 * s
			var perp := Vector2(-u.y, u.x)
			_canvas.draw_line(from, tip - u * 10.0 * s, C_INK, 14.0 * s, true)
			_canvas.draw_line(from, tip - u * 10.0 * s, C_YELLOW, 7.0 * s, true)
			var head := PackedVector2Array([
				tip,
				tip - u * 24.0 * s + perp * 15.0 * s,
				tip - u * 24.0 * s - perp * 15.0 * s,
			])
			_canvas.draw_colored_polygon(head, C_YELLOW)
			head.append(head[0])
			_canvas.draw_polyline(head, C_INK, 4.0 * s, true)

	_canvas.draw_rect(Rect2(r.position + Vector2(8.0 * s, 10.0 * s), r.size), Color(0.05, 0.02, 0.08, 0.52))
	_canvas.draw_rect(r, C_PAPER)
	_canvas.draw_rect(r, C_INK, false, 6.0 * s)
	_draw_text(title, r.position + Vector2(24.0 * s, 48.0 * s), 38.0 * s, C_RED, HORIZONTAL_ALIGNMENT_LEFT, true)
	for i in range(lines.size()):
		_draw_text(lines[i], r.position + Vector2(24.0 * s, (84.0 + float(i) * 31.0) * s), float(body_sz), C_INK, HORIZONTAL_ALIGNMENT_LEFT, false, 0.0)
	var prompt := "TAP >" if (input_ctrl != null and input_ctrl.is_mobile) else "ENTER >"
	var blink := 0.55 + 0.45 * (sin(_time * 5.0) * 0.5 + 0.5)
	_draw_text(prompt, r.end - Vector2(22.0 * s, 16.0 * s), 22.0 * s, Color(1, 1, 1, blink), HORIZONTAL_ALIGNMENT_RIGHT)

func _draw_lets_go(o: Vector2, w: float, h: float, s: float, age: float) -> void:
	var pop := 0.3 + age / 0.14 * 1.0 if age < 0.14 else (1.3 - (age - 0.14) / 0.16 * 0.3 if age < 0.3 else 1.0)
	var out := Characters.smooth((age - 1.15) / 0.45)
	var alpha := 1.0 - out
	var c := o + Vector2(w * 0.5, h * 0.42 - out * 240.0 * s)
	_draw_burst(c, 320.0 * s * pop, 145.0 * s * pop, 20, Color(C_YELLOW.r, C_YELLOW.g, C_YELLOW.b, alpha), Color(C_INK.r, C_INK.g, C_INK.b, alpha), 7.0 * s, -0.06)
	_draw_text("LET'S GO!", c + Vector2(0, 38.0 * s * pop), 104.0 * s * pop, Color(C_RED.r, C_RED.g, C_RED.b, alpha), HORIZONTAL_ALIGNMENT_CENTER, true, 0.13)

func _draw_pause(o: Vector2, w: float, h: float, s: float) -> void:
	_draw_text("TIGIL MUNA!", o + Vector2(w * 0.5, h * 0.145), 92.0 * s, C_YELLOW, HORIZONTAL_ALIGNMENT_CENTER, true, 0.12)
	_draw_text("(paused)", o + Vector2(w * 0.5, h * 0.145 + 42.0 * s), 28.0 * s, C_WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	var items := pause_items()
	var prects := _pause_item_rects(w, h, s)
	var mobile := input_ctrl != null and input_ctrl.is_mobile
	for i in range(items.size()):
		var sel := (i == pause_idx) and not mobile
		var r := prects[i]
		r.position += o
		var label := items[i]
		var is_quit := label == "QUIT TO TITLE"
		var is_resume := label == "RESUME"
		var bg := C_YELLOW if (sel or (mobile and is_resume)) else (Color(0.98, 0.89, 0.87) if is_quit else (C_PANEL_WIN if is_resume else C_PAPER))
		var fg := C_RED if is_quit else C_INK
		# Crisp comic card shadow + fill + ink border
		var sh := Vector2(6.0 * s, 7.0 * s)
		_canvas.draw_rect(Rect2(r.position + sh, r.size), Color(0.03, 0.01, 0.06, 0.72))
		_canvas.draw_rect(r, bg)
		_canvas.draw_rect(r, C_YELLOW if sel else C_INK, false, (6.0 if sel else 4.5) * s)
		if sel:
			_canvas.draw_rect(r.grow(-5.0 * s), C_INK, false, 3.0 * s)
		var base_sz := clampf(r.size.y * 0.40, 32.0 * s, 48.0 * s)
		var txt := ("> %s <" % label) if sel else label
		var tw := font_heavy.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, int(base_sz)).x
		var max_tw := r.size.x - 40.0 * s
		var draw_sz := base_sz * minf(1.0, max_tw / maxf(tw, 1.0))
		var center := r.position + r.size * 0.5
		_draw_text(txt, center + Vector2(0.0, draw_sz * 0.35), draw_sz, fg, HORIZONTAL_ALIGNMENT_CENTER, true, 0.0)

func _draw_touch_controls(o: Vector2, _w: float, h: float, s: float) -> void:
	if input_ctrl == null:
		return
	# Pause II button (always clickable/tappable on top-left next to seat pips)
	var bc := o + Vector2(274.0 * s, 46.0 * s)
	var r := 24.0 * s
	_canvas.draw_circle(bc, r, Color(0.05, 0.03, 0.08, 0.55))
	_canvas.draw_arc(bc, r, 0.0, TAU, 20, C_WHITE, 2.5 * s)
	_canvas.draw_rect(Rect2(bc + Vector2(-9.0 * s, -10.0 * s), Vector2(6.0 * s, 20.0 * s)), C_WHITE)
	_canvas.draw_rect(Rect2(bc + Vector2(3.0 * s, -10.0 * s), Vector2(6.0 * s, 20.0 * s)), C_WHITE)

	# On-screen steering slider when enabled or without motion sensors
	if input_ctrl.show_slider():
		var geo := input_ctrl.slider_geometry()
		var tr: Rect2 = geo["track_rect"]
		var cx: float = geo["center_x"]
		var cy: float = geo["center_y"]
		var half_travel: float = geo["half_travel"]
		var kr: float = geo["knob_r"]
		var val := input_ctrl.slider_value()
		var active := input_ctrl.slider_active()
		var kx := cx + val * half_travel

		# Track shadow + dark backing + fine guide ticks
		_canvas.draw_rect(Rect2(tr.position + Vector2(3.0 * s, 4.0 * s), tr.size), Color(0.03, 0.01, 0.06, 0.55))
		_canvas.draw_rect(tr, Color(0.06, 0.04, 0.10, 0.72))
		# Active fill from center to knob
		if absf(val) > 0.01:
			var fx0 := minf(cx, kx)
			var fw := absf(kx - cx)
			_canvas.draw_rect(Rect2(fx0, tr.position.y + 3.0 * s, fw, tr.size.y - 6.0 * s), Color(C_YELLOW.r, C_YELLOW.g, C_YELLOW.b, 0.55))
		# Subtle tick marks at -50%, 0%, +50% for fine steering reference
		for frac in [-0.5, 0.0, 0.5]:
			var tx := cx + float(frac) * half_travel
			var tick_h := (tr.size.y * 0.85) if frac == 0.0 else (tr.size.y * 0.45)
			var tick_col := Color(1.0, 1.0, 1.0, 0.85 if frac == 0.0 else 0.40)
			_canvas.draw_line(Vector2(tx, cy - tick_h * 0.5), Vector2(tx, cy + tick_h * 0.5), tick_col, (3.0 if frac == 0.0 else 2.0) * s)
		_canvas.draw_rect(tr, C_WHITE, false, 2.5 * s)

		# Thumb marker centered 1:1 on touch X
		var draw_r := kr * (1.08 if active else 1.0)
		_canvas.draw_circle(Vector2(kx + 2.0 * s, cy + 3.0 * s), draw_r, Color(0.03, 0.01, 0.06, 0.50))
		_canvas.draw_circle(Vector2(kx, cy), draw_r, C_YELLOW if active else C_PAPER)
		_canvas.draw_arc(Vector2(kx, cy), draw_r, 0.0, TAU, 24, C_INK, 3.5 * s)
		_canvas.draw_circle(Vector2(kx, cy), draw_r * 0.30, C_INK)

func _draw_outro(vp: Vector2, _o: Vector2, _w: float, _h: float, s: float) -> void:
	if outro_time > 0.15 and outro_time < 2.3 and outro_flare <= 0.05:
		var pr := _project(outro_driver_head)
		if pr["ok"]:
			var p: Vector2 = pr["pos"] + Vector2(0, -85.0 * s)
			_draw_burst(p, 210.0 * s, 68.0 * s, 20, C_WHITE, C_INK, 5.0 * s)
			_draw_text("BABA NA LAHAT!", p + Vector2(0, 14.0 * s), 42.0 * s, C_RED, HORIZONTAL_ALIGNMENT_CENTER, true)
	if outro_flare > 0.01:
		_canvas.draw_rect(Rect2(Vector2.ZERO, vp), Color(1.0, 0.985, 0.93, clampf(outro_flare, 0.0, 1.0)))

func _draw_finish(o: Vector2, w: float, h: float, s: float, leave: float = 0.0) -> void:
	if ledger == null:
		return
	var fade := clampf(1.0 - leave, 0.0, 1.0)
	# Heat shimmer lines rising in the noon sun
	for i in range(6):
		var k := fmod(_time * 0.35 + float(i) / 6.0, 1.0)
		var y := o.y + h * (0.78 - k * 0.3)
		var x0 := o.x + w * (0.05 + fmod(float(i) * 0.13, 0.45))
		var alpha := sin(k * PI) * 0.35 * fade
		var pts := PackedVector2Array()
		for j in range(8):
			pts.append(Vector2(x0 + float(j) * 14.0 * s, y + sin(float(j) * 1.3 + _time * 5.0 + float(i)) * 4.0 * s))
		_canvas.draw_polyline(pts, Color(1, 1, 1, alpha), 2.5 * s, true)

	# Drifting Zzz & sweat drops over the napping driver
	if fade > 0.05:
		var pr := _project(finish_driver_head)
		if pr["ok"]:
			var hp: Vector2 = pr["pos"]
			for i in range(3):
				var k := fmod(_time * 0.5 + float(i) / 3.0, 1.0)
				var a := (1.0 - k) * fade
				_draw_text("Z", hp + Vector2((k * 55.0 + float(i) * 12.0 + 25.0) * s, -(k * 140.0 + 25.0) * s), (24.0 + k * 28.0) * s, Color(1, 1, 1, a), HORIZONTAL_ALIGNMENT_CENTER, true)
				var sk := fmod(_time * 0.6 + float(i) * 0.37, 1.0)
				_canvas.draw_circle(hp + Vector2(float(i - 1) * 22.0 * s, (sk * 38.0 - 16.0) * s), 5.0 * s, Color(0.55, 0.85, 1.0, (1.0 - sk) * fade))

	# Tilted results card sliding in on the right (and sliding back out on AGAIN/TITLE)
	var slide := clampf((finish_time - 0.5) / 0.5, 0.0, 1.0) * (1.0 - leave * leave)
	if slide > 0.0:
		var cw := 480.0 * s
		var ch := 555.0 * s
		var r := Rect2(o + Vector2(w - slide * 515.0 * s, 75.0 * s), Vector2(cw, ch))
		_canvas.draw_rect(Rect2(r.position + Vector2(8.0 * s, 10.0 * s), r.size), Color(0.05, 0.02, 0.08, 0.55))
		_canvas.draw_rect(r, C_PAPER)
		_canvas.draw_rect(r, C_INK, false, 7.0 * s)
		var cx := r.position.x + cw * 0.5
		_draw_text("PASADA DONE!", Vector2(cx, r.position.y + 62.0 * s), 50.0 * s, C_RED, HORIZONTAL_ALIGNMENT_CENTER, true)
		var el := ledger.elapsed
		_draw_text("%d:%04.1f" % [int(el / 60.0), fmod(el, 60.0)], Vector2(cx, r.position.y + 138.0 * s), 72.0 * s, C_YELLOW, HORIZONTAL_ALIGNMENT_CENTER, true)
		var med := ledger.medal()
		var mcol := C_YELLOW if med == "GOLD" else (C_WHITE if med == "SILVER" else (Color(0.82, 0.54, 0.29) if med == "BRONZE" else C_CYAN))
		_draw_text(med, Vector2(cx, r.position.y + 190.0 * s), 38.0 * s, mcol, HORIZONTAL_ALIGNMENT_CENTER, true)

		var best := records.best_for(location, auto_steer) if records != null else -1.0
		var btxt := ("%d:%04.1f" % [int(best / 60.0), fmod(best, 60.0)]) if best > 0.0 else "-"
		var lines := [
			"Deliveries  %d" % ledger.deliveries,
			"Perfect throws  %d" % ledger.perfects,
			"Special fares  %d   Tips ₱%d" % [ledger.specials, ledger.tips],
			"Dives missed  %d" % ledger.missed_dives,
			"Bowled over  %d" % ledger.bowled,
			"Things smashed  %d  (-₱%d)" % [ledger.smashed, ledger.damage],
			"%s (%s)  best %s" % [GameRules.location_short(location), "AUTO" if auto_steer else "MANUAL", btxt],
		]
		for i in range(lines.size()):
			_draw_text(lines[i], Vector2(r.position.x + 36.0 * s, r.position.y + (246.0 + float(i) * 35.0) * s), 23.0 * s, C_INK, HORIZONTAL_ALIGNMENT_LEFT, false, 0.0)
		if new_best:
			_draw_text("NEW BEST!", Vector2(r.position.x + 350.0 * s, r.position.y + 492.0 * s), 34.0 * s, C_GREEN, HORIZONTAL_ALIGNMENT_CENTER, true)
		var prompt := "tap AGAIN or TITLE" if (input_ctrl != null and input_ctrl.is_mobile) else "ENTER again  ·  ESC title"
		_draw_text(prompt, Vector2(cx, r.position.y + 536.0 * s), 20.0 * s, C_INK, HORIZONTAL_ALIGNMENT_CENTER, false, 0.0)

	# Touch/Click AGAIN & TITLE buttons at bottom-left once ready
	if finish_time > 1.5 and leave <= 0.01:
		var again_r := Rect2(o + Vector2(30.0 * s, h - 76.0 * s), Vector2(172.0 * s, 54.0 * s))
		var title_r := Rect2(o + Vector2(222.0 * s, h - 76.0 * s), Vector2(172.0 * s, 54.0 * s))
		_canvas.draw_rect(again_r, C_YELLOW)
		_canvas.draw_rect(again_r, C_INK, false, 4.0 * s)
		_draw_text("AGAIN", again_r.position + Vector2(again_r.size.x * 0.5, 37.0 * s), 28.0 * s, C_INK, HORIZONTAL_ALIGNMENT_CENTER, true, 0.0)
		_canvas.draw_rect(title_r, Color(0.05, 0.03, 0.08, 0.72))
		_canvas.draw_rect(title_r, C_INK, false, 4.0 * s)
		_draw_text("TITLE", title_r.position + Vector2(title_r.size.x * 0.5, 37.0 * s), 28.0 * s, C_WHITE, HORIZONTAL_ALIGNMENT_CENTER, true)
