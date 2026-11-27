class_name DriverYard
extends RefCounted

# Faithful port of Jeepney Jam's yard.cr:
# Poured concrete slabs with cracks, patch repairs, oil drips, drainage grate,
# hollow-block walls with mortar courses, pilasters, rebar, & broken bottle glass,
# double folded steel gate leaves & lamp gateposts, driver's 2-storey sari-sari
# house with wooden bench & slippers, full neighbourhood houses & skyline,
# utility pole + transformer + wires, clothesline of laundry, stacked tyres,
# LPG tank, red wash basin + washboard, snaking hose from water drum, broom,
# bamboo coop, potted plants, two gnarled mango trees, parked tricycle/motorbike,
# slatted white monobloc lawn chair, blue folding table with Alfonso brandy bottle
# & glass, strutting/pecking rooster, dog in the jeepney's shade, and napping driver!

const SEAT := 0.45
const HIPS := 0.16
const FRONT := 8.0
const LEFT := -17.0
const RIGHT := 17.0
const PARK := Vector3(1.0, 0.0, -3.8)
const PARK_YAW := -1.05
const CHAIR := Vector3(-1.0, 0.0, 0.4)

var root: Node3D
var nap_props_root: Node3D
var origin: Vector3
var yaw: float
var street: StreetBuilder
var location: GameRules.Location = GameRules.Location.BARANGAY
var driver: Characters.RiggedActor = null
var chicken_node: Node3D = null
var dog_node: Node3D = null
var _time: float = 0.0
var _driver_look: Characters.Look

# Rooster AI state
var _chick_at := Vector3(-2.5, 0.0, 1.5)
var _chick_yaw: float = 1.2
var _chick_to: Variant = null
var _chick_peck: float = 0.0
var _chick_phase: float = 0.0
var _chick_walk: float = 0.0
var _chick_dice: Dice

func _init(parent: Node3D, p_origin: Vector3, p_yaw: float, look: Characters.Look, p_street: StreetBuilder, p_location: GameRules.Location = GameRules.Location.BARANGAY) -> void:
	origin = p_origin
	yaw = p_yaw
	_driver_look = look
	street = p_street
	location = p_location
	_chick_dice = Dice.new(78)
	root = Node3D.new()
	root.name = "DriverYard"
	root.position = origin
	root.rotation.y = yaw
	parent.add_child(root)
	_build_geometry()

func relocate(p_origin: Vector3, p_yaw: float) -> void:
	origin = p_origin
	yaw = p_yaw
	root.position = origin
	root.rotation.y = yaw

func rebuild_for_location(p_location: GameRules.Location, p_origin: Vector3, p_yaw: float) -> void:
	relocate(p_origin, p_yaw)
	if location == p_location:
		return
	location = p_location
	wake_driver()
	chicken_node = null
	nap_props_root = null
	for c in root.get_children():
		c.queue_free()
	_build_geometry()

func to_world(local: Vector3) -> Vector3:
	return origin + Basis(Vector3.UP, yaw) * local

func driver_head_world() -> Vector3:
	return to_world(CHAIR + Vector3(0.0, 1.25, 0.03))

static func finish_shot(t: float) -> Array[Vector3]:
	var eye := Vector3(1.4 - t * 0.3, 1.45 + t * 0.12, 5.6 - t * 0.8)
	var target := Vector3(2.1, 1.55, -3.0)
	return [eye, target]

# Direction toward the noon sun; rise=0.0 is tucked behind the left roofline,
# rise=1.0 peeks cleanly over the roofline in FinishScreen.shot(0).
func finish_sun_dir(rise: float = 1.0) -> Vector3:
	var y_val := lerpf(0.06, 0.36, clampf(rise, 0.0, 1.0))
	var local_dir := Vector3(-0.46, y_val, -0.81).normalized()
	return (Basis(Vector3.UP, yaw) * local_dir).normalized()

func set_nap_scene_visible(show: bool) -> void:
	if show:
		_chick_at = Vector3(-2.0, 0.0, 1.55)
		_chick_yaw = 1.15
		_chick_to = null
		_chick_peck = 0.0
		settle_driver()
		if is_instance_valid(nap_props_root):
			nap_props_root.visible = true
		update(0.0)
	else:
		wake_driver()
		if is_instance_valid(nap_props_root):
			nap_props_root.visible = false

func settle_driver() -> void:
	if driver != null:
		return
	var host := nap_props_root if is_instance_valid(nap_props_root) else root
	var nap_look := _driver_look.copy_with_hat("hat_face_cap")
	driver = Characters.RiggedActor.new(nap_look, host, CHAIR + Vector3(0.0, SEAT + HIPS - 0.86 * nap_look.height, -0.07), 0.0, -1, false)
	if dog_node == null and location != GameRules.Location.COASTAL:
		var shade_bp := Vendors.build_cat(Dice.new(9)).blueprint if location == GameRules.Location.MAKATI else Vendors.build_dog(Dice.new(5)).blueprint
		dog_node = MeshInstance3D.new()
		(dog_node as MeshInstance3D).mesh = shade_bp.intact_mesh()
		dog_node.position = PARK + Vector3(-1.2, 0.05, 0.6)
		dog_node.rotation.y = 2.4
		host.add_child(dog_node)
	update(0.0)

func wake_driver() -> void:
	if driver != null:
		driver.release()
		driver = null
	if is_instance_valid(dog_node):
		dog_node.queue_free()
		dog_node = null

func update(dt: float) -> void:
	_time += dt
	if is_instance_valid(nap_props_root) and not nap_props_root.visible:
		return
	if driver != null:
		Characters.apply_named_pose(&"lounge", _time, 1.0, driver.pose_quats)
		driver.apply_pose()
	if is_instance_valid(chicken_node):
		_update_chicken(dt)

func _update_chicken(dt: float) -> void:
	var is_cat := location == GameRules.Location.MAKATI
	var is_dog := location == GameRules.Location.COASTAL
	var peck := 0.0
	if _chick_peck > 0.0:
		_chick_peck -= dt
		_chick_walk = maxf(_chick_walk - dt * 4.0, 0.0)
		peck = fmod(maxf(_chick_peck, 0.0), 0.75 if (is_cat or is_dog) else 0.55) / (0.75 if (is_cat or is_dog) else 0.55)
	else:
		if _chick_to == null:
			_chick_to = Vector3(_chick_dice.rangef(-4.5, 0.5), 0.0, _chick_dice.rangef(0.8, 2.6))
		var target: Vector3 = _chick_to
		var d := target - _chick_at
		var dist := sqrt(d.x * d.x + d.z * d.z)
		if dist < 0.05:
			_chick_to = null
			_chick_peck = (0.75 if (is_cat or is_dog) else 0.55) * float(_chick_dice.geti(3) + 1)
		else:
			var want := atan2(d.x, d.z)
			var turn := wrapf(want - _chick_yaw, -PI, PI)
			_chick_yaw += clampf(turn, -dt * 4.0, dt * 4.0)
			_chick_walk = minf(_chick_walk + dt * 4.0, 1.0 if absf(turn) < 0.6 else 0.3)
			var move_spd := 0.72 if is_dog else (0.58 if is_cat else 0.45)
			var step := minf(move_spd * _chick_walk * dt, dist)
			_chick_at += d * (step / dist)
			_chick_phase += step / (0.22 if (is_cat or is_dog) else 0.11) * PI
	var bob := absf(sin(_chick_phase * 2.0)) * (0.022 if is_dog else (0.012 if is_cat else 0.015)) * _chick_walk
	chicken_node.position = _chick_at + Vector3(0.0, 0.05 + bob, 0.0)
	chicken_node.rotation.y = _chick_yaw
	if is_cat or is_dog:
		# Graceful sniff dip when paused & gentle side sway while trotting/prowling
		chicken_node.rotation.x = sin(peck * PI) * (0.18 if is_cat else 0.24) if peck > 0.0 else sin(_chick_phase * 2.0) * 0.04 * _chick_walk
		chicken_node.rotation.z = sin(_chick_phase) * (0.05 if is_dog else 0.03) * _chick_walk
	else:
		chicken_node.rotation.x = sin(peck * PI) * 0.45 if peck > 0.0 else sin(_chick_phase * 2.0) * 0.06 * _chick_walk
		chicken_node.rotation.z = 0.0

# --- Yard Geometry Construction ---------------------------------------------

func _build_geometry() -> void:
	match location:
		GameRules.Location.MAKATI:
			_build_makati_yard()
		GameRules.Location.COASTAL:
			_build_coastal_yard()
		_:
			_build_barangay_yard()

func _build_barangay_yard() -> void:
	var dice := Dice.new(31)
	var batch := MeshKit.MeshBatch.new()
	var parts := MeshKit.Parts.new()

	_build_ground(batch, parts)
	_build_walls(batch, dice)
	_build_gate(parts)
	_build_houses(batch)
	_build_utility_pole(parts, Vector3(1.8, 0.0, -8.6))
	_build_laundry(parts, dice, Vector3(-2.6, 0.0, -8.2), Vector3(-8.4, 0.0, -8.6))
	_build_clutter(parts, Dice.new(57))
	_build_water_drum(parts, Vector3(12.6, 0.0, -7.6))

	var mi_batch := MeshInstance3D.new()
	mi_batch.mesh = batch.build_mesh()
	mi_batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(mi_batch)

	var mi_parts := MeshInstance3D.new()
	mi_parts.mesh = parts.bake()
	mi_parts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(mi_parts)

	# Nap-scene props (chair, folding table + bottle + glass, rooster, driver, dog)
	# kept hidden until the sunrise whiteout reveals the relaxed finish tableau!
	nap_props_root = Node3D.new()
	nap_props_root.name = "NapProps"
	nap_props_root.visible = false
	root.add_child(nap_props_root)

	var nap_parts := MeshKit.Parts.new()
	_build_chair(nap_parts, CHAIR)
	_build_table(nap_parts, CHAIR + Vector3(-0.95, 0.0, 0.3))
	var mi_nap := MeshInstance3D.new()
	mi_nap.mesh = nap_parts.bake()
	mi_nap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	nap_props_root.add_child(mi_nap)

	# Translucent brandy glass sitting on the folding table
	_build_glass_node(CHAIR + Vector3(-0.95, 0.0, 0.3), nap_props_root)

	# Yard props & parked neighbour vehicles
	_place_prop(Vehicles.build_tricycle(Dice.new(12)).blueprint, Vector3(LEFT + 2.6, 0.05, 4.4), 2.6)
	_place_prop(Vehicles.build_motorbike(Dice.new(5)).blueprint, Vector3(RIGHT - 1.8, 0.05, -3.5), -0.4)
	_place_prop(Vendors.build_prop(&"table_set", Dice.new(8)).blueprint, Vector3(-8.6, 0.05, 1.4), 0.3)
	var pdice := Dice.new(61)
	var prop_list := [
		[&"hoop", Vector3(14.0, 0.05, -6.4), -0.9],
		[&"plants", Vector3(-6.6, 0.05, -6.6), 0.2],
		[&"plants", Vector3(-4.2, 0.05, -8.3), 0.0],
		[&"jugs", Vector3(11.6, 0.05, -8.3), 0.5],
		[&"crates", Vector3(14.6, 0.05, -8.2), -0.3],
		[&"bicycle", Vector3(-7.4, 0.05, -4.0), 1.2],
		[&"sari_sari", Vector3(-10.2, 0.05, -6.6), 0.0],
	]
	for entry in prop_list:
		_place_prop(Vendors.build_prop(entry[0], pdice).blueprint, entry[1], float(entry[2]))

	# Strutting & pecking rooster (revealed with the nap tableau)
	_spawn_yard_rooster()

func _spawn_yard_rooster() -> void:
	var bp: MeshKit.Blueprint
	match location:
		GameRules.Location.MAKATI:
			bp = Vendors.build_cat(Dice.new(41)).blueprint
		GameRules.Location.COASTAL:
			bp = Vendors.build_dog(Dice.new(52)).blueprint
		_:
			bp = Vendors.build_chicken(Dice.new(77)).blueprint
	var cmi := MeshInstance3D.new()
	cmi.mesh = bp.intact_mesh()
	cmi.position = _chick_at + Vector3(0.0, 0.05, 0.0)
	cmi.rotation.y = _chick_yaw
	nap_props_root.add_child(cmi)
	chicken_node = cmi

# ============================================================================
# MAKATI / BGC COMPLETION AREA — Upscale High Street Courtyard & Lounge Bay
# ============================================================================

func _build_makati_yard() -> void:
	var dice := Dice.new(404)
	var batch := MeshKit.MeshBatch.new()
	var parts := MeshKit.Parts.new()
	var sign_font: Font = load("res://assets/fonts/Anton-Regular.ttf")

	var slate0 := Dice.paint_code(0x7c8390, Dice.Finish.PLASTER, 1)
	var slate1 := Dice.paint_code(0x89909e, Dice.Finish.PLASTER, 1)
	var trav0 := Dice.paint_code(0xe2dcd2, Dice.Finish.PLASTER, 1)
	var trav1 := Dice.paint_code(0xebe6dc, Dice.Finish.PLASTER, 1)
	var joint := Dice.paint_code(0x3a3f48, Dice.Finish.PLASTER, 1)
	var steel := Dice.paint_code(0x2a303a, Dice.Finish.METAL, 1)
	var chrome := Dice.paint_code(0xdbe2ea, Dice.Finish.CHROME, 1)
	var teak := Dice.paint_code(0x9a6b3c, Dice.Finish.WOOD, 1)
	var glass := Dice.paint_code(0x6aa6c2, Dice.Finish.GLASS, 0)
	var glow_warm := Dice.paint_code(0xffe09a, Dice.Finish.GLOW, 1)
	var glow_cyan := Dice.paint_code(0x52d6ff, Dice.Finish.GLOW, 1)
	var paint_w := Dice.paint_code(0xf4f5f6, Dice.Finish.PAINT, 0)
	var paint_y := Dice.paint_code(0xf5c418, Dice.Finish.PAINT, 0)
	var grass := Dice.paint_code(0x3d8b46, Dice.Finish.CLOTH, 1)

	# Polished plaza deck & surrounding city ground
	batch.box(Vector3(-60.0, -0.14, -60.0), Vector3(60.0, 0.0, -1.5), slate0, Transform3D.IDENTITY, false)
	batch.box(Vector3(LEFT - 2.0, -0.2, FRONT - 1.0), Vector3(RIGHT + 2.0, -0.03, FRONT + 3.0), slate0, Transform3D.IDENTITY, false)
	batch.box(Vector3(LEFT + 0.2, 0.0, -9.2), Vector3(RIGHT - 0.2, 0.04, FRONT - 0.3), joint, Transform3D.IDENTITY, false)

	# Alternating travertine & charcoal-slate courtyard paver tiles
	var x := LEFT + 0.3
	var col_i := 0
	while x < RIGHT - 0.3:
		var nx := minf(x + 2.8, RIGHT - 0.3)
		var z := -9.0
		var row_i := 0
		while z < FRONT - 0.3:
			var nz := minf(z + 2.8, FRONT - 0.3)
			var in_bay := (x > -5.5 and x < 11.5 and z < 3.4)
			var col := (slate0 if ((col_i + row_i) % 2 == 0) else slate1) if in_bay else (trav0 if ((col_i + row_i) % 2 == 0) else trav1)
			batch.box(Vector3(x + 0.03, 0.0, z + 0.03), Vector3(nx - 0.03, 0.056, nz - 0.03), col, Transform3D.IDENTITY, false)
			z = nz
			row_i += 1
		x = nx
		col_i += 1

	# Crisp painted parking bay frame around PARK + sleek stainless trench drain
	var bay_xf := Transform3D(Basis(Vector3.UP, PARK_YAW), PARK)
	for sx in [-1.55, 1.55]:
		batch.box(Vector3(sx - 0.08, 0.058, -3.7), Vector3(sx + 0.08, 0.066, 3.7), paint_y, bay_xf, false)
	batch.box(Vector3(-1.55, 0.058, -3.7), Vector3(1.55, 0.066, -3.54), paint_y, bay_xf, false)
	batch.box(Vector3(-1.55, 0.058, 3.54), Vector3(1.55, 0.066, 3.7), paint_w, bay_xf, false)
	# Stainless wheel-stop bumper behind PARK
	batch.box(Vector3(-1.05, 0.06, -3.35), Vector3(1.05, 0.22, -3.15), paint_y, bay_xf, true)
	# Linear trench drain across apron
	batch.box(Vector3(LEFT + 0.4, 0.03, 3.2), Vector3(RIGHT - 0.4, 0.056, 3.44), steel, Transform3D.IDENTITY, false)
	var gx := LEFT + 0.6
	while gx < RIGHT - 0.5:
		batch.box(Vector3(gx, 0.056, 3.22), Vector3(gx + 0.06, 0.062, 3.42), chrome, Transform3D.IDENTITY, false)
		gx += 0.22

	# Raised landscaped granite planter walls + horizontal teak slats & glass balustrade
	# Left side wall
	batch.box(Vector3(LEFT - 0.3, 0.0, -9.4), Vector3(LEFT + 0.45, 0.72, FRONT - 0.9), trav0, Transform3D.IDENTITY, true)
	batch.box(Vector3(LEFT - 0.18, 0.72, -9.2), Vector3(LEFT + 0.32, 0.84, FRONT - 1.1), grass, Transform3D.IDENTITY, false)
	batch.box(Vector3(LEFT - 0.25, 0.72, -9.4), Vector3(LEFT - 0.05, 2.35, FRONT - 0.9), steel, Transform3D.IDENTITY, true)
	# Right side wall with teak privacy slats
	batch.box(Vector3(RIGHT - 0.45, 0.0, -9.4), Vector3(RIGHT + 0.3, 0.72, FRONT - 0.9), trav0, Transform3D.IDENTITY, true)
	batch.box(Vector3(RIGHT - 0.32, 0.72, -9.2), Vector3(RIGHT + 0.18, 0.84, FRONT - 1.1), grass, Transform3D.IDENTITY, false)
	for sy in [1.05, 1.38, 1.71, 2.04, 2.37]:
		batch.box(Vector3(RIGHT + 0.05, sy, -9.3), Vector3(RIGHT + 0.24, sy + 0.18, FRONT - 1.0), teak, Transform3D.IDENTITY, true)
	# Back perimeter: low planter + glass railing so the Makati skyscraper skyline shines through!
	batch.box(Vector3(-6.2, 0.0, -9.6), Vector3(RIGHT + 0.2, 0.76, -8.85), trav0, Transform3D.IDENTITY, true)
	batch.box(Vector3(-6.0, 0.76, -9.48), Vector3(RIGHT, 0.88, -8.98), grass, Transform3D.IDENTITY, false)
	batch.box(Vector3(-6.2, 0.88, -9.30), Vector3(RIGHT + 0.1, 2.05, -9.22), glass, Transform3D.IDENTITY, false)
	batch.box(Vector3(-6.2, 2.04, -9.34), Vector3(RIGHT + 0.1, 2.12, -9.18), chrome, Transform3D.IDENTITY, true)
	var post_x := -6.0
	while post_x <= RIGHT:
		batch.box(Vector3(post_x - 0.06, 0.76, -9.36), Vector3(post_x + 0.06, 2.12, -9.16), steel, Transform3D.IDENTITY, true)
		post_x += 3.2

	# Modern brushed-steel entrance portal columns + raised automated barrier arm
	var front_z := FRONT - 0.7
	for xf in [LEFT, RIGHT]:
		parts.box(Vector3(xf, 1.85, front_z), Vector3(0.68, 3.7, 0.68), steel)
		parts.box(Vector3(xf, 1.9, front_z + 0.36), Vector3(0.14, 3.2, 0.06), glow_warm, Quaternion.IDENTITY, false)
		parts.box(Vector3(xf, 3.78, front_z), Vector3(0.84, 0.16, 0.84), chrome)
	# Raised yellow-and-black automated parking boom gate at right entrance pillar
	parts.box(Vector3(RIGHT - 0.95, 0.62, front_z - 0.1), Vector3(0.42, 1.24, 0.42), paint_y)
	parts.box(Vector3(RIGHT - 0.95, 1.18, front_z - 0.1), Vector3(0.46, 0.18, 0.46), steel)
	parts.rod(Vector3(RIGHT - 0.95, 1.05, front_z - 0.1), Vector3(RIGHT - 1.35, 4.45, front_z - 0.1), 0.09, paint_w)
	for k in range(4):
		var by := 1.45 + float(k) * 0.72
		parts.box(Vector3(RIGHT - 0.95 - float(k) * 0.09, by, front_z - 0.1), Vector3(0.12, 0.28, 0.12), Dice.paint_code(0xd8322a, Dice.Finish.PAINT, 0), Quaternion.IDENTITY, false)

	# Left pavilion: sleek 2-storey HIGH STREET CAFE & LOUNGE
	var pv := Transform3D(Basis.IDENTITY, Vector3(-11.4, 0.0, -7.8))
	batch.box(Vector3(-4.6, 0.0, -3.2), Vector3(4.6, 0.26, 2.2), teak, pv, true)
	batch.box(Vector3(-4.4, 0.26, -3.0), Vector3(4.4, 6.8, 1.4), trav0, pv, true)
	batch.box(Vector3(-4.0, 0.40, 1.32), Vector3(4.0, 3.30, 1.46), glow_warm, pv, false)
	batch.box(Vector3(-4.0, 3.95, 1.32), Vector3(4.0, 6.25, 1.46), glass, pv, false)
	for mx in [-4.0, -2.0, 0.0, 2.0, 4.0]:
		batch.box(Vector3(mx - 0.07, 0.26, 1.38), Vector3(mx + 0.07, 6.8, 1.50), steel, pv, false)
	# Cantilevered dark-steel awning + glowing soffit + rooftop architectural neon trim
	batch.box(Vector3(-4.8, 3.45, 1.35), Vector3(4.8, 3.68, 3.35), steel, pv, true)
	batch.box(Vector3(-4.5, 3.42, 1.50), Vector3(4.5, 3.47, 3.15), glow_warm, pv, false)
	batch.box(Vector3(-4.6, 6.8, -3.2), Vector3(4.6, 7.25, 1.7), steel, pv, true)
	batch.box(Vector3(-4.65, 6.95, 1.65), Vector3(4.65, 7.12, 1.76), glow_cyan, pv, false)
	var cafe_lbl := Label3D.new()
	cafe_lbl.text = "HIGH STREET LOUNGE"
	cafe_lbl.font = sign_font
	cafe_lbl.font_size = 44
	cafe_lbl.modulate = Color(1.0, 0.96, 0.84)
	cafe_lbl.outline_size = 6
	cafe_lbl.outline_modulate = Color(0.08, 0.09, 0.12)
	cafe_lbl.pixel_size = 0.0068
	cafe_lbl.shaded = false
	cafe_lbl.position = Vector3(-11.4, 3.92, -4.42)
	root.add_child(cafe_lbl)

	# Iconic Makati / BGC skyscraper skyline wrapping around the back & flanks
	# Spaced with clean sky gaps so glass tower crowns & sunlight read clearly behind the jeepney!
	var towers := [
		[Vector3(-26.0, 0.0, -32.0), 10.5, 10.0, PI],
		[Vector3(-12.5, 0.0, -38.0), 10.0, 10.0, PI],
		[Vector3(0.5, 0.0, -34.0), 10.5, 10.0, PI],
		[Vector3(14.0, 0.0, -30.0), 11.0, 10.0, PI],
		[Vector3(28.0, 0.0, -28.0), 10.5, 10.0, PI],
		[Vector3(28.0, 0.0, -8.0), 10.0, 9.0, PI * 0.5],
		[Vector3(-28.0, 0.0, -7.0), 10.0, 9.0, -PI * 0.5],
		[Vector3(7.5, 0.0, -52.0), 12.5, 11.0, PI],
		[Vector3(22.0, 0.0, -48.0), 12.0, 11.0, PI],
	]
	for i in range(towers.size()):
		var tw: Array = towers[i]
		var tt := Transform3D(Basis(Vector3.UP, float(tw[3])), tw[0] as Vector3)
		LocationModels.build_bgc_hinterland_tower(batch, Dice.new(7400 + i * 29), tt, float(tw[1]), float(tw[2]))

	# Ornamental palms & modern BGC boulevard lamps framing the courtyard
	for pt in [Vector3(RIGHT - 1.8, 0.05, 3.6), Vector3(RIGHT - 1.8, 0.05, -7.8), Vector3(LEFT + 2.2, 0.05, -2.0), Vector3(-5.0, 0.05, -8.3), Vector3(6.8, 0.05, -8.3)]:
		LocationModels.build_palm_tree(batch, dice, Transform3D(Basis.IDENTITY, pt), dice.rangef(6.8, 9.2))
	LocationModels.build_bgc_streetlamp(batch, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(RIGHT - 0.7, 0.05, 0.5)), 1)
	LocationModels.build_bgc_streetlamp(batch, Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(LEFT + 0.7, 0.05, 0.5)), -1)

	# Glowing path bollards along the back promenade
	for bx in [-3.5, 0.5, 4.5, 9.5, 13.0]:
		parts.cylinder(Vector3(bx, 0.52, -8.55), Vector3(0.22, 0.96, 0.22), steel)
		parts.cylinder(Vector3(bx, 0.88, -8.55), Vector3(0.24, 0.14, 0.24), glow_warm, Quaternion.IDENTITY, false)

	var mi_batch := MeshInstance3D.new()
	mi_batch.mesh = batch.build_mesh()
	mi_batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(mi_batch)

	var mi_parts := MeshInstance3D.new()
	mi_parts.mesh = parts.bake()
	mi_parts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(mi_parts)

	# Upscale parked vehicles & BGC courtyard furniture (keeping entry arc & PARK clear!)
	_place_prop(LocationModels.build_sports_coupe(Dice.new(311)).blueprint, Vector3(LEFT + 3.2, 0.05, 3.8), 2.55)
	_place_prop(LocationModels.build_luxury_suv(Dice.new(319)).blueprint, Vector3(RIGHT - 2.3, 0.05, -4.0), -0.42)
	var pd := Dice.new(712)
	_place_prop(LocationModels.build_bgc_prop(Dice.new(7101)).blueprint, Vector3(-8.8, 0.05, 1.2), 0.2)
	_place_prop(LocationModels.build_bgc_prop(Dice.new(7114)).blueprint, Vector3(-12.2, 0.05, -1.6), -0.3)
	_place_prop(LocationModels.build_bgc_prop(Dice.new(7100)).blueprint, Vector3(-7.0, 0.05, -6.4), 0.0)
	_place_prop(LocationModels.build_bgc_prop(Dice.new(7126)).blueprint, Vector3(13.6, 0.05, -7.2), 0.0)
	_place_prop(LocationModels.build_bgc_prop(pd).blueprint, Vector3(-9.6, 0.05, -3.8), 0.4)

	# Nap-scene props: sleek teak & cream BGC lounge chair + marble bistro table with iced coffee!
	nap_props_root = Node3D.new()
	nap_props_root.name = "NapProps"
	nap_props_root.visible = false
	root.add_child(nap_props_root)

	var nap_parts := MeshKit.Parts.new()
	_build_makati_lounge_chair(nap_parts, CHAIR)
	_build_makati_cafe_table(nap_parts, CHAIR + Vector3(-0.95, 0.0, 0.3))
	var mi_nap := MeshInstance3D.new()
	mi_nap.mesh = nap_parts.bake()
	mi_nap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	nap_props_root.add_child(mi_nap)

	_spawn_yard_rooster()

func _build_makati_lounge_chair(p: MeshKit.Parts, at: Vector3) -> void:
	var teak := Dice.paint_code(0x9a6b3c, Dice.Finish.WOOD, 1)
	var cushion := Dice.paint_code(0xf4efe4, Dice.Finish.CLOTH, 1)
	var frame := Dice.paint_code(0x282d36, Dice.Finish.METAL, 1)
	var base := at + Vector3(0.0, 0.05, 0.0)
	# Modern dark-steel & teak lounge chair with thick cream cushions
	p.box(base + Vector3(0, 0.38, 0.04), Vector3(0.76, 0.07, 0.50), teak)
	p.box(base + Vector3(0, 0.46, 0.04), Vector3(0.70, 0.11, 0.46), cushion)
	var back := Quaternion(Vector3.RIGHT, -0.45)
	var cen := base + Vector3(0, 0.72, -0.25)
	p.box(cen, Vector3(0.74, 0.48, 0.06), teak, back)
	p.box(cen + back * Vector3(0, 0.02, 0.06), Vector3(0.66, 0.42, 0.09), cushion, back)
	for sx in [-0.36, 0.36]:
		for sz in [-0.18, 0.24]:
			p.rod(base + Vector3(sx, 0.0, sz), base + Vector3(sx, 0.40, sz), 0.045, frame)
		p.box(base + Vector3(sx, 0.62, 0.02), Vector3(0.09, 0.05, 0.50), teak)
		p.rod(base + Vector3(sx, 0.38, 0.22), base + Vector3(sx, 0.60, 0.22), 0.04, frame)

func _build_makati_cafe_table(p: MeshKit.Parts, at: Vector3) -> void:
	var marble := Dice.paint_code(0xf2efe8, Dice.Finish.PLASTER, 0)
	var brass := Dice.paint_code(0xd4aa42, Dice.Finish.CHROME, 0)
	var cup_c := Dice.paint_code(0xeaf4f8, Dice.Finish.GLASS, 0)
	var coffee := Dice.paint_code(0x6b3e20, Dice.Finish.PLASTIC, 0)
	var cream := Dice.paint_code(0xf8f0dc, Dice.Finish.PLASTIC, 0)
	var straw := Dice.paint_code(0x20a868, Dice.Finish.PLASTIC, 0)
	var base := at + Vector3(0.0, 0.05, 0.0)
	p.cylinder(base + Vector3(0, 0.03, 0), Vector3(0.42, 0.05, 0.42), brass)
	p.cylinder(base + Vector3(0, 0.29, 0), Vector3(0.06, 0.52, 0.06), brass)
	p.cylinder(base + Vector3(0, 0.56, 0), Vector3(0.58, 0.04, 0.58), marble)
	# Iced specialty latte cup + straw + brass coaster + pastry plate
	p.cylinder(base + Vector3(0.09, 0.585, -0.04), Vector3(0.14, 0.012, 0.14), brass, Quaternion.IDENTITY, false)
	p.cylinder(base + Vector3(0.09, 0.66, -0.04), Vector3(0.09, 0.14, 0.09), coffee)
	p.cylinder(base + Vector3(0.09, 0.74, -0.04), Vector3(0.095, 0.04, 0.095), cream)
	p.sphere(base + Vector3(0.09, 0.76, -0.04), Vector3(0.095, 0.06, 0.095), cup_c, Quaternion.IDENTITY, false)
	p.rod(base + Vector3(0.09, 0.72, -0.04), base + Vector3(0.14, 0.87, 0.0), 0.014, straw, false)
	p.cylinder(base + Vector3(-0.11, 0.59, 0.08), Vector3(0.18, 0.018, 0.18), marble, Quaternion.IDENTITY, false)
	p.sphere(base + Vector3(-0.11, 0.625, 0.08), Vector3(0.11, 0.06, 0.08), Dice.paint_code(0xd99b44, Dice.Finish.PLASTER, 2), Quaternion.IDENTITY, false)

# ============================================================================
# EL NIDO / LA UNION COMPLETION AREA — Tropical Beach Cove & Surf Camp
# ============================================================================

func _build_coastal_yard() -> void:
	var dice := Dice.new(808)
	var batch := MeshKit.MeshBatch.new()
	var parts := MeshKit.Parts.new()
	var sign_font: Font = load("res://assets/fonts/Anton-Regular.ttf")

	var sand0 := Dice.paint_code(0xe6d2a2, Dice.Finish.PLASTER, 2)
	var sand1 := Dice.paint_code(0xdcc48e, Dice.Finish.PLASTER, 2)
	var wet_sand := Dice.paint_code(0xc8aa74, Dice.Finish.PLASTER, 2)
	var lagoon := Dice.paint_code(0x1fb6c8, Dice.Finish.GLASS, 0)
	var deep_sea := Dice.paint_code(0x0d7fa0, Dice.Finish.GLASS, 0)
	var foam := Dice.paint_code(0xf4fbfc, Dice.Finish.PAINT, 0)
	var bamboo := Dice.paint_code(0xc49a5a, Dice.Finish.WOOD, 2)
	var dark_wood := Dice.paint_code(0x6d4a2a, Dice.Finish.WOOD, 3)
	var thatch := Dice.paint_code(0xc8a464, Dice.Finish.CLOTH, 3)
	var rope := Dice.paint_code(0xd8c290, Dice.Finish.CLOTH, 2)
	var glow_warm := Dice.paint_code(0xffe99c, Dice.Finish.GLOW, 1)
	var rock_c := Dice.paint_code(0x686e70, Dice.Finish.PLASTER, 4)

	# Golden sand beachfront cove + packed sand apron
	batch.box(Vector3(LEFT - 2.0, -0.2, FRONT - 1.0), Vector3(RIGHT + 2.0, -0.03, FRONT + 3.0), sand1, Transform3D.IDENTITY, false)
	batch.box(Vector3(-42.0, -0.14, -10.8), Vector3(42.0, 0.04, FRONT - 0.3), sand0, Transform3D.IDENTITY, false)
	batch.box(Vector3(-42.0, -0.12, -12.6), Vector3(42.0, 0.025, -10.5), wet_sand, Transform3D.IDENTITY, false)

	# Sparkling turquoise El Nido lagoon stretching behind the beach cove!
	batch.box(Vector3(-110.0, -0.20, -48.0), Vector3(110.0, 0.015, -12.0), lagoon, Transform3D.IDENTITY, false)
	batch.box(Vector3(-130.0, -0.22, -110.0), Vector3(130.0, 0.005, -47.5), deep_sea, Transform3D.IDENTITY, false)
	# Gentle shoreline white foam ribbons
	for fz in [-12.1, -12.7, -13.5]:
		var fx := -38.0
		while fx < 38.0:
			var fw := dice.rangef(2.4, 5.2)
			batch.box(Vector3(fx, 0.018, fz - 0.14), Vector3(fx + fw, 0.028, fz + 0.14), foam, Transform3D.IDENTITY, false)
			fx += fw + dice.rangef(0.8, 2.2)

	# Timber boardwalk planks leading from parked jeepney & chair toward the surf shack & beach
	for i in range(14):
		var bx := -7.8 + float(i) * 0.56
		batch.box(Vector3(bx, 0.04, -5.6), Vector3(bx + 0.44, 0.075, -3.4), dark_wood if i % 2 == 0 else bamboo, Transform3D.IDENTITY, false)
	# Driftwood logs & coral stones along the beach edge
	parts.rod(Vector3(3.0, 0.18, -9.8), Vector3(6.6, 0.16, -9.4), 0.34, dark_wood)
	parts.rod(Vector3(-4.6, 0.16, -10.2), Vector3(-1.4, 0.18, -9.7), 0.30, bamboo)
	for _i in range(28):
		var px := dice.rangef(LEFT + 1.0, RIGHT - 1.0)
		var pz := dice.rangef(-11.2, FRONT - 1.0)
		if px > -4.0 and px < 11.0 and pz > -6.0 and pz < 5.0:
			continue
		parts.sphere(Vector3(px, 0.05, pz), Vector3(dice.rangef(0.08, 0.24), 0.06, dice.rangef(0.08, 0.22)),
			rock_c if dice.chance(0.7) else foam, Quaternion.IDENTITY, false)

	# Rustic bamboo picket fencing along left & right edges + tiki lantern entrance arch!
	for side_x in [LEFT, RIGHT]:
		var fz := -10.0
		while fz <= FRONT - 1.2:
			parts.cylinder(Vector3(side_x, 0.68, fz), Vector3(0.11, 1.36, 0.11), bamboo)
			fz += 1.8
		parts.rod(Vector3(side_x, 0.95, -10.0), Vector3(side_x, 0.95, FRONT - 1.2), 0.06, rope, false)
		parts.rod(Vector3(side_x, 0.48, -10.0), Vector3(side_x, 0.48, FRONT - 1.2), 0.06, rope, false)

	# Twin carved tiki bamboo entrance posts + high festoon string lights draped overhead!
	var front_z := FRONT - 0.7
	for xf in [LEFT, RIGHT]:
		parts.cylinder(Vector3(xf, 2.5, front_z), Vector3(0.32, 5.0, 0.32), dark_wood)
		parts.box(Vector3(xf, 4.95, front_z), Vector3(0.85, 0.26, 0.85), thatch)
		parts.sphere(Vector3(xf, 4.45, front_z + 0.35), Vector3(0.32, 0.38, 0.32), glow_warm, Quaternion.IDENTITY, false)
	# Overhead glowing festoon bulbs safely high at y = 4.6..5.0m
	var p_a := Vector3(LEFT, 4.9, front_z)
	var p_b := Vector3(RIGHT, 4.9, front_z)
	parts.rod(p_a, p_b, 0.025, rope, false)
	for k in range(13):
		var u := float(k + 1) / 14.0
		var bp := p_a.lerp(p_b, u) - Vector3(0.0, sin(u * PI) * 0.42, 0.0)
		parts.sphere(bp - Vector3(0.0, 0.12, 0.0), Vector3(0.18, 0.22, 0.18), glow_warm, Quaternion.IDENTITY, false)

	# Left beachfront hub: Nipa & Bamboo SURFER'S COVE shack!
	var sh := Transform3D(Basis.IDENTITY, Vector3(-11.4, 0.0, -7.8))
	batch.box(Vector3(-4.4, 0.0, -2.6), Vector3(4.4, 0.38, 2.2), dark_wood, sh, true)
	batch.box(Vector3(-4.0, 0.38, -2.4), Vector3(4.0, 3.35, 1.0), bamboo, sh, true)
	batch.box(Vector3(-1.0, 0.38, 0.92), Vector3(1.0, 2.65, 1.15), Dice.paint_code(0x221814, Dice.Finish.PLASTIC, 1), sh, false)
	for px in [-3.9, -1.9, 1.9, 3.9]:
		batch.add_shape(&"cylinder", sh, Vector3(px, 1.85, 2.0), Vector3(0.18, 3.2, 0.18), bamboo, Quaternion.IDENTITY, true)
	# Steep pitched nipa/cogon thatched roof
	var rt_f := sh * Transform3D(Basis(Vector3.RIGHT, 0.42), Vector3(0.0, 4.05, 1.25))
	batch.box(Vector3(-4.9, -0.16, -2.4), Vector3(4.9, 0.16, 2.4), thatch, rt_f, true)
	var rt_b := sh * Transform3D(Basis(Vector3.RIGHT, -0.42), Vector3(0.0, 4.05, -1.65))
	batch.box(Vector3(-4.9, -0.16, -2.4), Vector3(4.9, 0.16, 2.4), thatch, rt_b, true)
	batch.add_shape(&"cylinder", sh, Vector3(0.0, 4.95, -0.2), Vector3(0.24, 10.0, 0.24), bamboo, Quaternion(Vector3.BACK, PI * 0.5), true)
	# Glowing string lights under the shack veranda eaves
	for k in range(7):
		var lx := lerpf(-4.1, 4.1, float(k) / 6.0)
		batch.add_shape(&"sphere", sh, Vector3(lx, 3.22, 2.18), Vector3(0.18, 0.18, 0.18), glow_warm, Quaternion.IDENTITY, false)
	# Leaning colorful surfboards on the veranda
	var bcols := [0xff4b4b, 0x22b8cf, 0xffd43b, 0xff7b42]
	for k in range(3):
		var bt := sh * Transform3D(Basis(Quaternion(Vector3.RIGHT, -0.16) * Quaternion(Vector3.UP, 0.12)), Vector3(2.2 + float(k) * 0.55, 1.32, 1.35))
		batch.box(Vector3(-0.22, -0.95, -0.04), Vector3(0.22, 0.95, 0.04), Dice.paint_code(bcols[k], Dice.Finish.PAINT, 1), bt, true)
	# Hand-painted driftwood sign
	batch.box(Vector3(-2.5, 3.45, 2.12), Vector3(2.5, 4.15, 2.28), Dice.paint_code(0xffe066, Dice.Finish.WOOD, 2), sh, true)
	var cove_lbl := Label3D.new()
	cove_lbl.text = "SURFER'S COVE"
	cove_lbl.font = sign_font
	cove_lbl.font_size = 44
	cove_lbl.modulate = Color(0.10, 0.08, 0.12)
	cove_lbl.outline_size = 0
	cove_lbl.pixel_size = 0.0068
	cove_lbl.position = Vector3(-11.4, 3.80, -5.49)
	root.add_child(cove_lbl)

	# Iconic El Nido lagoon bangka outrigger boats moored right behind the cove!
	LocationModels.build_bangka_boat(batch, Dice.new(901), Transform3D(Basis(Vector3.UP, 1.15), Vector3(7.6, 0.02, -15.2)))
	LocationModels.build_bangka_boat(batch, Dice.new(907), Transform3D(Basis(Vector3.UP, -1.28), Vector3(-2.5, 0.02, -23.0)))

	# Majestic El Nido limestone karst islands rising across the turquoise bay!
	LocationModels.build_karst_cliff(batch, Dice.new(921), Transform3D(Basis(Vector3.UP, 0.15), Vector3(-26.0, -0.1, -44.0)), 18.0, 12.0, 15.0)
	LocationModels.build_karst_cliff(batch, Dice.new(925), Transform3D(Basis(Vector3.UP, -0.2), Vector3(6.5, -0.1, -56.0)), 22.0, 14.0, 21.0)
	LocationModels.build_karst_cliff(batch, Dice.new(929), Transform3D(Basis(Vector3.UP, 0.25), Vector3(34.0, -0.1, -42.0)), 20.0, 13.0, 17.0)

	# Lush jungle flanks & curving coconut palm trees around the cove
	LocationModels.build_tropical_forest(batch, Dice.new(940), Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(LEFT - 4.5, 0.0, -4.0)), 14.0, 8.0)
	LocationModels.build_tropical_forest(batch, Dice.new(944), Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(RIGHT + 4.5, 0.0, -4.0)), 14.0, 8.0)
	for pt in [
		Vector3(RIGHT - 1.8, 0.04, 3.4),
		Vector3(RIGHT - 2.0, 0.04, -8.2),
		Vector3(11.6, 0.04, -9.2),
		Vector3(LEFT + 2.4, 0.04, -2.2),
		Vector3(-5.8, 0.04, -9.4),
	]:
		LocationModels.build_palm_tree(batch, dice, Transform3D(Basis.IDENTITY, pt), dice.rangef(7.5, 11.0))

	# Beach stone bonfire ring with glowing embers & wooden logs (right back corner)
	var fire_c := Vector3(8.4, 0.05, -8.2)
	for k in range(10):
		var a := float(k) * TAU / 10.0
		parts.sphere(fire_c + Vector3(cos(a) * 0.65, 0.10, sin(a) * 0.65), Vector3(0.28, 0.20, 0.26), rock_c, Quaternion.IDENTITY, false)
	parts.rod(fire_c + Vector3(-0.35, 0.10, -0.25), fire_c + Vector3(0.35, 0.28, 0.25), 0.11, dark_wood)
	parts.rod(fire_c + Vector3(-0.32, 0.26, 0.28), fire_c + Vector3(0.32, 0.10, -0.28), 0.11, dark_wood)
	parts.sphere(fire_c + Vector3(0.0, 0.18, 0.0), Vector3(0.45, 0.22, 0.45), Dice.paint_code(0xff6b24, Dice.Finish.GLOW, 0), Quaternion.IDENTITY, false)

	# Rope hammock strung between the two back-right palms
	var h_a := Vector3(11.7, 1.35, -9.1)
	var h_b := Vector3(RIGHT - 2.1, 1.35, -8.3)
	parts.rod(h_a, h_b, 0.03, rope, false)
	var h_mid := h_a.lerp(h_b, 0.5) - Vector3(0.0, 0.42, 0.0)
	var h_yaw := atan2(h_b.x - h_a.x, h_b.z - h_a.z) + PI * 0.5
	parts.box(h_mid, Vector3(2.1, 0.08, 0.88), Dice.paint_code(0x22b8cf, Dice.Finish.CLOTH, 1), Dice.yaw_quat(h_yaw))

	var mi_batch := MeshInstance3D.new()
	mi_batch.mesh = batch.build_mesh()
	mi_batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(mi_batch)

	var mi_parts := MeshInstance3D.new()
	mi_parts.mesh = parts.bake()
	mi_parts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(mi_parts)

	# Coastal vehicles & beach camp props (keeping entry arc & PARK completely clear!)
	_place_prop(LocationModels.build_surf_van(Dice.new(521)).blueprint, Vector3(LEFT + 3.2, 0.05, 3.8), 2.55)
	_place_prop(LocationModels.build_island_scooter(Dice.new(529)).blueprint, Vector3(RIGHT - 1.9, 0.05, -3.5), -0.45)
	_place_prop(LocationModels.build_coastal_prop(Dice.new(8200)).blueprint, Vector3(-8.4, 0.05, 1.2), 0.35)
	_place_prop(LocationModels.build_coastal_prop(Dice.new(8217)).blueprint, Vector3(-6.8, 0.05, -6.5), 0.15)
	_place_prop(LocationModels.build_coastal_prop(Dice.new(8234)).blueprint, Vector3(13.2, 0.05, -6.8), -0.4)
	_place_prop(LocationModels.build_coastal_prop(Dice.new(8251)).blueprint, Vector3(-12.0, 0.05, -1.8), 0.25)

	# Nap-scene props: tropical wooden striped beach chair + bamboo table with fresh buko coconut drink!
	nap_props_root = Node3D.new()
	nap_props_root.name = "NapProps"
	nap_props_root.visible = false
	root.add_child(nap_props_root)

	var nap_parts := MeshKit.Parts.new()
	_build_coastal_beach_chair(nap_parts, CHAIR)
	_build_coastal_buko_table(nap_parts, CHAIR + Vector3(-0.95, 0.0, 0.3))
	var mi_nap := MeshInstance3D.new()
	mi_nap.mesh = nap_parts.bake()
	mi_nap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	nap_props_root.add_child(mi_nap)

	_spawn_yard_rooster()

func _build_coastal_beach_chair(p: MeshKit.Parts, at: Vector3) -> void:
	var wood := Dice.paint_code(0xb28246, Dice.Finish.WOOD, 2)
	var stripe_a := Dice.paint_code(0x22b8cf, Dice.Finish.CLOTH, 1)
	var stripe_b := Dice.paint_code(0xf7f2e4, Dice.Finish.CLOTH, 1)
	var base := at + Vector3(0.0, 0.05, 0.0)
	# Striped tropical beach sling chair
	for k in range(5):
		var kx := -0.24 + float(k) * 0.12
		var sc := stripe_a if k % 2 == 0 else stripe_b
		p.box(base + Vector3(kx, 0.42, 0.04), Vector3(0.115, 0.05, 0.48), sc, Quaternion.IDENTITY, false)
	var back := Quaternion(Vector3.RIGHT, -0.52)
	var cen := base + Vector3(0, 0.72, -0.26)
	for k in range(5):
		var kx := -0.24 + float(k) * 0.12
		var sc := stripe_a if k % 2 == 0 else stripe_b
		p.box(cen + back * Vector3(kx, 0.0, 0.0), Vector3(0.115, 0.50, 0.045), sc, back, false)
	for sx in [-0.34, 0.34]:
		p.rod(base + Vector3(sx, 0.0, -0.24), base + Vector3(sx, 0.42, 0.26), 0.055, wood)
		p.rod(base + Vector3(sx, 0.0, 0.26), base + Vector3(sx, 0.94, -0.40), 0.055, wood)
		p.box(base + Vector3(sx, 0.62, 0.02), Vector3(0.08, 0.045, 0.46), wood)

func _build_coastal_buko_table(p: MeshKit.Parts, at: Vector3) -> void:
	var bamboo := Dice.paint_code(0xc49a5a, Dice.Finish.WOOD, 2)
	var buko := Dice.paint_code(0x4ea832, Dice.Finish.CLOTH, 1)
	var buko_meat := Dice.paint_code(0xf6f4ea, Dice.Finish.PLASTER, 0)
	var straw := Dice.paint_code(0xff4f8b, Dice.Finish.PLASTIC, 0)
	var flower := Dice.paint_code(0xffcc22, Dice.Finish.CLOTH, 1)
	var base := at + Vector3(0.0, 0.05, 0.0)
	var rot := Dice.yaw_quat(-0.35)
	var t_pt := func(v: Vector3) -> Vector3: return base + rot * v
	p.box(t_pt.call(Vector3(0, 0.54, 0)), Vector3(0.54, 0.05, 0.50), bamboo, rot)
	for sx in [-0.20, 0.20]:
		for sz in [-0.18, 0.18]:
			p.cylinder(t_pt.call(Vector3(sx, 0.27, sz)), Vector3(0.06, 0.54, 0.06), bamboo, rot)
	# Fresh green buko (young coconut) with lopped top & bright pink bendy straw!
	p.sphere(t_pt.call(Vector3(0.06, 0.68, -0.04)), Vector3(0.22, 0.24, 0.22), buko, rot)
	p.cylinder(t_pt.call(Vector3(0.06, 0.78, -0.04)), Vector3(0.14, 0.03, 0.14), buko_meat, rot, false)
	p.rod(t_pt.call(Vector3(0.06, 0.76, -0.04)), t_pt.call(Vector3(0.11, 0.94, 0.02)), 0.016, straw, false)
	p.rod(t_pt.call(Vector3(0.11, 0.94, 0.02)), t_pt.call(Vector3(0.18, 0.96, 0.05)), 0.015, straw, false)
	# Tropical hibiscus flower resting on the bamboo table
	p.sphere(t_pt.call(Vector3(-0.12, 0.59, 0.09)), Vector3(0.10, 0.04, 0.10), flower, rot, false)

func _place_prop(bp: MeshKit.Blueprint, at: Vector3, prop_yaw: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = bp.intact_mesh()
	mi.position = at
	mi.rotation.y = prop_yaw
	root.add_child(mi)

func _build_ground(b: MeshKit.MeshBatch, p: MeshKit.Parts) -> void:
	var dice := Dice.new(3)
	var dirt := Dice.paint_code(0xc9a878, Dice.Finish.PLASTER, 3)
	var mortar := Dice.paint_code(0x8f887c, Dice.Finish.PLASTER, 4)
	var oil := Dice.paint_code(0x4a4440, Dice.Finish.PLASTER, 4)
	var pebble := Dice.paint_code(0x9a8f80, Dice.Finish.PLASTER, 4)
	var gutter := Dice.paint_code(0x6e6a62, Dice.Finish.PLASTER, 4)
	var dark := Dice.paint_code(0x2a2228, Dice.Finish.PLASTIC, 1)
	var slabs := [
		Dice.paint_code(0xd6cfbe, Dice.Finish.PLASTER, 4),
		Dice.paint_code(0xe2dccb, Dice.Finish.PLASTER, 4),
		Dice.paint_code(0xcfc7b6, Dice.Finish.PLASTER, 4),
		Dice.paint_code(0xdad2c0, Dice.Finish.PLASTER, 4),
	]
	var patches := [
		Dice.paint_code(0xb5aea0, Dice.Finish.PLASTER, 4),
		Dice.paint_code(0xc8c1b2, Dice.Finish.PLASTER, 4),
	]

	# Baked dirt around/under yard (stopping cleanly before the road kerb)
	b.box(Vector3(LEFT, -0.1, -30.0), Vector3(RIGHT, 0.02, FRONT - 0.3), dirt, Transform3D.IDENTITY, false)
	b.box(Vector3(LEFT - 2.0, -0.2, FRONT - 1.0), Vector3(RIGHT + 2.0, -0.03, FRONT + 3.0), dirt, Transform3D.IDENTITY, false)
	b.box(Vector3(-55.0, -0.1, -55.0), Vector3(55.0, 0.0, -1.5), dirt, Transform3D.IDENTITY, false)

	# Concrete apron from pavement into yard + worn tyre tracks
	b.box(Vector3(LEFT + 0.3, 0.0, 3.1), Vector3(RIGHT - 0.3, 0.05, FRONT - 0.3), Dice.paint_code(0xd6cfbe, Dice.Finish.PLASTER, 3), Transform3D.IDENTITY, false)
	for off in [-1.0, 1.0]:
		b.box(Vector3(-6.0, 0.05, 3.3 + off), Vector3(10.0, 0.054, 3.7 + off), Dice.paint_code(0xc2b9a7, Dice.Finish.PLASTER, 4), Transform3D.IDENTITY, false)

	# 3m x 3m poured concrete slabs over mortar joints
	var x0 := LEFT + 0.3
	var x1 := RIGHT - 0.3
	var z0 := -9.0
	var z1 := 3.2
	b.box(Vector3(x0, 0.0, z0), Vector3(x1, 0.04, z1), mortar, Transform3D.IDENTITY, false)
	var x := x0
	while x < x1:
		var nx := minf(x + 3.0, x1)
		var z := z0
		while z < z1:
			var nz := minf(z + 3.0, z1)
			var lift := dice.rangef(0.045, 0.06)
			b.box(Vector3(x + 0.02, 0.0, z + 0.02), Vector3(nx - 0.02, lift, nz - 0.02), dice.pick(slabs), Transform3D.IDENTITY, false)
			z = nz
		x = nx

	# 18 jagged crack chains
	for _i in range(18):
		var cx := dice.rangef(x0 + 1.0, x1 - 1.0)
		var cz := dice.rangef(z0 + 0.5, z1 - 0.5)
		var a := dice.rangef(0.0, 3.1)
		for _j in range(dice.geti(4) + 2):
			var l := dice.rangef(0.25, 0.7)
			var t := Transform3D(Basis(Vector3.UP, a), Vector3(cx, 0.062, cz))
			b.box(Vector3(0, 0, -0.012), Vector3(l, 0.004, 0.012), mortar, t, false)
			cx += cos(a) * l
			cz -= sin(a) * l
			a += dice.rangef(-0.7, 0.7)

	# 6 patch repairs & 10 oil drips where the jeepney parks
	for _i in range(6):
		var px := dice.rangef(x0 + 1.0, x1 - 2.0)
		var pz := dice.rangef(z0 + 1.0, z1 - 1.0)
		b.box(Vector3(px, 0.0, pz), Vector3(px + dice.rangef(0.5, 1.4), 0.064, pz + dice.rangef(0.4, 1.0)), dice.pick(patches), Transform3D.IDENTITY, false)
	for _i in range(10):
		var at := PARK + Vector3(dice.rangef(-2.5, 2.5), 0.063, dice.rangef(-1.2, 1.2))
		var sz := dice.rangef(0.2, 0.7)
		p.cylinder(at, Vector3(sz, 0.004, sz * dice.rangef(0.6, 1.0)), oil, Dice.yaw_quat(dice.rangef(0.0, 3.0)), false)

	# 40 wall-foot grass tufts & 25 apron pebbles
	for _i in range(40):
		var along_back := dice.chance(0.5)
		var wx := dice.rangef(-6.0, x1) if along_back else (LEFT + 0.35 if dice.chance(0.5) else RIGHT - 0.35)
		var wz := -8.85 + dice.rangef(0.0, 0.15) if along_back else dice.rangef(z0, 6.0)
		var g := dice.rangef(0.08, 0.22)
		var leaf := Dice.paint_code(dice.pick(StreetBuilder.LEAVES), Dice.Finish.CLOTH, 1)
		for k in range(3):
			p.box(Vector3(wx + dice.rangef(-0.06, 0.06), 0.05 + g * 0.5, wz + dice.rangef(-0.06, 0.06)),
				Vector3(0.03, g, 0.1), leaf, Dice.yaw_quat(float(k) * 1.05) * Quaternion(Vector3.RIGHT, dice.rangef(-0.4, 0.4)), false)
	for _i in range(25):
		p.sphere(Vector3(dice.rangef(x0, x1), 0.06, dice.rangef(z1, FRONT - 0.5)),
			Vector3(dice.rangef(0.05, 0.14), 0.05, dice.rangef(0.05, 0.14)), pebble, Quaternion.IDENTITY, false)

	# Drainage gutter with steel grates across the front of the slab
	b.box(Vector3(x0, -0.02, z1), Vector3(x1, 0.03, z1 + 0.3), gutter, Transform3D.IDENTITY, false)
	var gx := x0 + 0.1
	while gx < x1:
		b.box(Vector3(gx, 0.03, z1 + 0.02), Vector3(gx + 0.03, 0.048, z1 + 0.28), dark, Transform3D.IDENTITY, false)
		gx += 0.12

func _block_wall(b: MeshKit.MeshBatch, dice: Dice, x0: float, z0: float, x1: float, z1: float, paint_col: Variant = null) -> void:
	var dx := x1 - x0
	var dz := z1 - z0
	var length := sqrt(dx * dx + dz * dz)
	var t := Transform3D(Basis(Vector3.UP, atan2(dx, dz) - PI * 0.5), Vector3(x0, 0.0, z0))
	var block := Dice.paint_code(0xb8b0a4, Dice.Finish.PLASTER, 4)
	var mortar := Dice.paint_code(0x8f887c, Dice.Finish.PLASTER, 4)
	var soot := Dice.paint_code(0x77706a, Dice.Finish.PLASTER, 4)
	var stain := Dice.paint_code(0x6e6258, Dice.Finish.PLASTER, 4)
	var moss := Dice.paint_code(0x6d7a3a, Dice.Finish.PLASTER, 4)
	var col_c := Dice.paint_code(0xd4cdc0, Dice.Finish.PLASTER, 3)
	var conc := Dice.paint_code(0xc9c1b4, Dice.Finish.PLASTER, 3)
	var rusty := Dice.paint_code(0x9c6a4a, Dice.Finish.METAL, 4)

	b.box(Vector3(0, 0, -0.1), Vector3(length, 2.3, 0.1), block, t, true)
	var painted_to := dice.rangef(length * 0.3, length * 0.7) if paint_col != null else 0.0

	for face in [-1, 1]:
		var z := float(face) * 0.102
		var lo := z - 0.006 if face < 0 else z
		var hi := z if face < 0 else z + 0.006
		for course in range(1, 11):
			var y := float(course) * 0.2
			b.box(Vector3(0, y - 0.012, lo), Vector3(length, y + 0.012, hi), mortar, t, false)
		for course in range(11):
			var vx := 0.2 if (course % 2 == 1) else 0.4
			while vx < length:
				if vx > painted_to or face > 0:
					b.box(Vector3(vx - 0.012, float(course) * 0.2, lo), Vector3(vx + 0.012, float(course) * 0.2 + 0.2, hi), mortar, t, false)
				vx += 0.4
		b.box(Vector3(0, 0, lo - 0.002), Vector3(length, dice.rangef(0.18, 0.35), hi + 0.002), soot, t, false)
		for _m in range(3):
			var mx := dice.rangef(0.0, maxf(length - 1.0, 0.5))
			b.box(Vector3(mx, 0, lo - 0.004), Vector3(mx + dice.rangef(0.4, 1.2), dice.rangef(0.1, 0.5), hi + 0.004), moss, t, false)
		for _s in range(dice.geti(4) + 2):
			var sx := dice.rangef(0.2, maxf(length - 0.4, 0.5))
			b.box(Vector3(sx, dice.rangef(0.8, 1.7), lo - 0.006), Vector3(sx + dice.rangef(0.08, 0.3), 2.3, hi + 0.006), stain, t, false)

	if paint_col != null:
		b.box(Vector3(0, 0.25, -0.112), Vector3(painted_to, 2.05, -0.1), paint_col as Color, t, false)
		b.box(Vector3(painted_to - dice.rangef(0.3, 0.8), 0.25, -0.114), Vector3(painted_to, dice.rangef(0.8, 1.6), -0.108), block, t, false)

	# Pilasters every 3m with rebar sticking out + cap + broken bottle glass shards
	var px := 0.0
	while px <= length + 0.01:
		b.box(Vector3(px - 0.15, 0, -0.16), Vector3(px + 0.15, 2.45, 0.16), col_c, t, true)
		for k in range(2):
			b.box(Vector3(px - 0.06 + float(k) * 0.1, 2.45, -0.02), Vector3(px - 0.04 + float(k) * 0.1, 2.45 + dice.rangef(0.2, 0.6), 0.0), rusty, t, false)
		px += 3.0
	b.box(Vector3(0, 2.3, -0.12), Vector3(length, 2.36, 0.12), conc, t, true)
	var shards := [
		Dice.paint_code(0x2f8a3a, Dice.Finish.GLASS, 0),
		Dice.paint_code(0x7a3a12, Dice.Finish.GLASS, 0),
		Dice.paint_code(0xe8f4f0, Dice.Finish.GLASS, 0),
	]
	var gx := 0.15
	while gx < length - 0.1:
		var sh := dice.rangef(0.06, 0.16)
		var g := t * Transform3D(Basis(Vector3.BACK, dice.rangef(-0.3, 0.3)), Vector3(gx, 2.36, dice.rangef(-0.06, 0.06)))
		b.box(Vector3(-0.04, 0, -0.01), Vector3(0.04, sh, 0.01), shards[dice.geti(3)], g, false)
		gx += dice.rangef(0.12, 0.26)

func _build_walls(b: MeshKit.MeshBatch, dice: Dice) -> void:
	_block_wall(b, dice, LEFT, -9.2, LEFT, FRONT - 0.9, Dice.paint_code(0xf0b4c8, Dice.Finish.PAINT, 4))
	_block_wall(b, dice, RIGHT, FRONT - 0.9, RIGHT, -9.2, null)
	_block_wall(b, dice, RIGHT - 0.2, -9.2, -6.5, -9.2, Dice.paint_code(0xf5e08a, Dice.Finish.PAINT, 4))

func _build_gate(p: MeshKit.Parts) -> void:
	var col_c := Dice.paint_code(0xd9d2c5, Dice.Finish.PLASTER, 3)
	var conc := Dice.paint_code(0xc9c1b4, Dice.Finish.PLASTER, 3)
	var globe := Dice.paint_code(0xfff6d8, Dice.Finish.GLASS, 1)
	var dark := Dice.paint_code(0x2a2228, Dice.Finish.PLASTIC, 1)
	var gate_c := Dice.paint_code(0x2f7a4a, Dice.Finish.PAINT, 4)
	var rusty := Dice.paint_code(0x9c6a4a, Dice.Finish.METAL, 4)
	var front_z := FRONT - 0.7

	for x in [LEFT, RIGHT]:
		var xf: float = float(x)
		var side := 1.0 if xf < 0.0 else -1.0
		p.box(Vector3(xf, 1.4, front_z), Vector3(0.5, 2.8, 0.5), col_c)
		p.box(Vector3(xf, 2.86, front_z), Vector3(0.62, 0.12, 0.62), conc)
		p.sphere(Vector3(xf, 3.1, front_z), Vector3(0.32, 0.36, 0.32), globe)
		p.cylinder(Vector3(xf, 2.95, front_z), Vector3(0.2, 0.08, 0.2), dark)
		for leaf in range(2):
			var z0 := front_z - 0.4 - float(leaf) * 2.05
			var gx := xf + side * (0.3 + float(leaf) * 0.08)
			var rot := Dice.yaw_quat(PI * 0.5)
			p.box(Vector3(gx, 1.0, z0 - 1.0), Vector3(2.0, 0.08, 0.06), gate_c, rot)
			p.box(Vector3(gx, 2.1, z0 - 1.0), Vector3(2.0, 0.08, 0.06), gate_c, rot)
			p.box(Vector3(gx, 0.15, z0 - 1.0), Vector3(2.0, 0.08, 0.06), gate_c, rot)
			p.box(Vector3(gx, 0.58, z0 - 1.0), Vector3(1.96, 0.82, 0.02), gate_c, rot, false)
			if leaf == 0:
				p.box(Vector3(gx + side * 0.012, 0.58, z0 - 1.0), Vector3(1.2, 0.3, 0.01), rusty, rot, false)
			for k in range(9):
				var bz := z0 - 0.1 - float(k) * 0.225
				p.box(Vector3(gx, 1.62, bz), Vector3(0.03, 1.2, 0.03), gate_c, Quaternion.IDENTITY, false)
				p.wedge(Vector3(gx, 2.28, bz), Vector3(0.06, 0.12, 0.06), gate_c, Quaternion.IDENTITY, false)
			for o in [0.0, 2.0]:
				p.box(Vector3(gx, 1.15, z0 - o), Vector3(0.07, 2.3, 0.07), gate_c)

func _build_houses(b: MeshKit.MeshBatch) -> void:
	# Driver's own 2-storey house with SARI-SARI window, wooden bench & slippers
	var ht := Transform3D(Basis(Vector3.UP, PI), Vector3(-10.75, 0.0, -7.4))
	street.build_house(b, root, ht, 8.5, 4242, 2, 5.0, "SARI-SARI")
	var bench_c := Dice.paint_code(0x75492c, Dice.Finish.WOOD, 4)
	b.box(Vector3(-13.8, 0.42, -6.9), Vector3(-11.6, 0.48, -6.5), bench_c, Transform3D.IDENTITY, true)
	for bx in [-13.6, -11.8]:
		b.box(Vector3(bx - 0.04, 0.0, -6.85), Vector3(bx + 0.04, 0.42, -6.55), bench_c, Transform3D.IDENTITY, true)
	var slipper := Dice.paint_code(0x1f6fe0, Dice.Finish.PLASTIC, 3)
	for sl in [[-8.4, -6.8, 0.2], [-8.15, -6.7, -0.3], [-7.7, -6.9, 0.6]]:
		var gt := Transform3D(Basis(Vector3.UP, float(sl[2])), Vector3(float(sl[0]), 0.06, float(sl[1])))
		b.box(Vector3(-0.05, 0.0, -0.13), Vector3(0.05, 0.02, 0.13), slipper, gt, true)

	# Neighbour rows around the yard & skyline behind
	_build_neighbour_row(b, -6.0, RIGHT + 10.0, -10.6, PI, true, -1, 900, true)
	_build_neighbour_row(b, LEFT - 10.0, -15.2, -9.6, PI, true, -1, 1900, false)
	_build_neighbour_row(b, -10.0, -0.8, RIGHT + 0.5, PI * 0.5, false, -1, 2900, false)
	_build_neighbour_row(b, -10.0, -0.8, LEFT - 0.5, -PI * 0.5, false, -1, 3900, false)
	_build_neighbour_row(b, LEFT - 14.0, RIGHT + 14.0, -18.5, PI, true, 3, 4900, false)

func _build_neighbour_row(b: MeshKit.MeshBatch, from_v: float, to_v: float, at: float, h_yaw: float, along_x: bool, floors_ov: int, seed0: int, low_left: bool) -> void:
	var s := seed0
	var x := from_v
	while x < to_v - 3.0:
		var width := minf(Dice.new(s).rangef(5.0, 7.5), to_v - x)
		var c := x + width * 0.5
		var spot := Vector3(c, 0.0, at) if along_x else Vector3(at, 0.0, c)
		var t := Transform3D(Basis(Vector3.UP, h_yaw), spot)
		var fl := (1 + (s % 2)) if (low_left and c < 3.0) else floors_ov
		street.build_house(b, root, t, width, s, fl, 6.0, "")
		x += width + 0.1
		s += 13

func _build_utility_pole(p: MeshKit.Parts, at: Vector3) -> void:
	var pole := Dice.paint_code(0xa8a39a, Dice.Finish.PLASTER, 4)
	var wood := Dice.paint_code(0x6a4a32, Dice.Finish.WOOD, 4)
	var metal := Dice.paint_code(0x7a8288, Dice.Finish.METAL, 3)
	var wire := Dice.paint_code(0x15151a, Dice.Finish.PLASTIC, 0)
	p.rod(at, at + Vector3(0.3, 9.0, 0.0), 0.32, pole)
	p.box(at + Vector3(0.28, 8.2, 0.0), Vector3(2.6, 0.14, 0.14), wood)
	p.cylinder(at + Vector3(0.75, 6.8, 0.2), Vector3(0.6, 0.9, 0.6), metal)
	var offs := [-0.9, 0.3, 1.2]
	for i in range(offs.size()):
		var off: float = offs[i]
		p.rod(at + Vector3(off + 0.28, 8.25, 0.0), at + Vector3(off + 16.0, 6.4 - float(i) * 0.4, -3.0 + float(i)), 0.025, wire, false)
		p.rod(at + Vector3(off + 0.28, 8.25, 0.0), at + Vector3(off - 14.0, 6.8 - float(i) * 0.3, 2.0 + float(i)), 0.025, wire, false)

func _build_laundry(p: MeshKit.Parts, dice: Dice, from_p: Vector3, to_p: Vector3) -> void:
	var wood := Dice.paint_code(0x8a6a4a, Dice.Finish.WOOD, 4)
	var rope := Dice.paint_code(0xf4efe4, Dice.Finish.PLASTIC, 2)
	p.rod(from_p, from_p + Vector3(0, 2.4, 0), 0.08, wood)
	p.rod(to_p, to_p + Vector3(0, 2.4, 0), 0.08, wood)
	var a := from_p + Vector3(0, 2.3, 0)
	var b := to_p + Vector3(0, 2.3, 0)
	p.rod(a, b, 0.015, rope, false)
	var cols := [0xff5e7e, 0x5ec8ff, 0xffe066, 0xffffff, 0x7be07b, 0xc58cff, 0xff9f43]
	var dir := (b - a).normalized()
	var lyaw := atan2(dir.x, dir.z) + PI * 0.5
	for i in range(9):
		var t := (float(i) + 0.7) / 9.6
		var at := a.lerp(b, t) - Vector3(0.0, 0.12 + sin(t * PI) * 0.18, 0.0)
		var gw := dice.rangef(0.35, 0.7)
		var gh := dice.rangef(0.4, 0.8)
		p.box(at - Vector3(0, gh * 0.5, 0), Vector3(gw, gh, 0.03), Dice.paint_code(cols[i % cols.size()], Dice.Finish.CLOTH, 2), Dice.yaw_quat(lyaw))

func _build_clutter(p: MeshKit.Parts, dice: Dice) -> void:
	var tyre := Dice.paint_code(0x262426, Dice.Finish.PLASTIC, 4)
	var dirt := Dice.paint_code(0xc9a878, Dice.Finish.PLASTER, 3)
	var galv := Dice.paint_code(0xa9b2b8, Dice.Finish.METAL, 3)
	var wire := Dice.paint_code(0x15151a, Dice.Finish.PLASTIC, 0)
	var basin := Dice.paint_code(0xd8262f, Dice.Finish.PLASTIC, 3)
	var water := Dice.paint_code(0xbfe0e6, Dice.Finish.GLASS, 2)
	var wood0 := Dice.paint_code(0x8a5a3a, Dice.Finish.WOOD, 4)
	var wood2 := Dice.paint_code(0x9c6b45, Dice.Finish.WOOD, 3)
	var hose := Dice.paint_code(0x2fb34a, Dice.Finish.PLASTIC, 2)
	var cane := Dice.paint_code(0xc9a35a, Dice.Finish.WOOD, 3)
	var pot_clay := Dice.paint_code(0xb85a32, Dice.Finish.PLASTER, 3)

	# Stack of 4 old tyres with herb planter + leaning tyre
	for k in range(4):
		p.cylinder(Vector3(RIGHT - 1.0, 0.13 + float(k) * 0.24, -5.0 + dice.rangef(-0.05, 0.05)), Vector3(0.75, 0.24, 0.75), tyre)
	p.cylinder(Vector3(RIGHT - 1.0, 1.0, -5.0), Vector3(0.5, 0.05, 0.5), dirt, Quaternion.IDENTITY, false)
	for k in range(5):
		p.box(Vector3(RIGHT - 1.0 + dice.rangef(-0.15, 0.15), 1.12, -5.0 + dice.rangef(-0.15, 0.15)),
			Vector3(0.04, 0.28, 0.16), Dice.paint_code(dice.pick(StreetBuilder.LEAVES), Dice.Finish.CLOTH, 1), Dice.yaw_quat(float(k)), false)
	p.cylinder(Vector3(RIGHT - 1.9, 0.38, -3.8), Vector3(0.75, 0.24, 0.75), tyre, Quaternion(Vector3.RIGHT, 1.45))

	# Red LPG tank, wash basin + washboard, blue bucket
	p.cylinder(Vector3(-6.0, 0.36, -6.7), Vector3(0.36, 0.62, 0.36), Dice.paint_code(0xd03030, Dice.Finish.PAINT, 3))
	p.cylinder(Vector3(-6.0, 0.72, -6.7), Vector3(0.18, 0.1, 0.18), galv)
	p.rod(Vector3(-6.0, 0.7, -6.7), Vector3(-6.6, 1.0, -7.3), 0.02, wire, false)
	p.cylinder(Vector3(-2.4, 0.14, -6.9), Vector3(0.8, 0.22, 0.8), basin)
	p.cylinder(Vector3(-2.4, 0.2, -6.9), Vector3(0.7, 0.02, 0.7), water, Quaternion.IDENTITY, false)
	p.box(Vector3(-2.05, 0.4, -7.2), Vector3(0.36, 0.6, 0.03), wood2, Quaternion(Vector3.RIGHT, 0.35))
	p.cylinder(Vector3(5.0, 0.12, -7.4), Vector3(0.5, 0.2, 0.5), Dice.paint_code(0x1f6fe0, Dice.Finish.PLASTIC, 3))

	# Snaking green garden hose from drum to jeepney wash spot
	var pts := [
		Vector3(12.3, 0.2, -7.3), Vector3(10.6, 0.08, -6.6), Vector3(8.4, 0.08, -7.0),
		Vector3(6.6, 0.08, -6.1), Vector3(5.4, 0.08, -4.6), Vector3(4.6, 0.08, -3.2),
	]
	for i in range(pts.size() - 1):
		p.rod(pts[i], pts[i + 1], 0.04, hose, false)

	# Stick broom & dustpan leaning against the house
	p.rod(Vector3(-6.7, 0.05, -7.1), Vector3(-6.55, 1.5, -7.3), 0.03, wood0)
	p.wedge(Vector3(-6.72, 0.25, -7.05), Vector3(0.3, 0.5, 0.08), cane)

	# Conical bamboo rooster coop
	var cx := -4.6
	var cz := -7.8
	for k in range(10):
		var a := float(k) * PI / 5.0
		var bx := cx + cos(a) * 0.4
		var bz := cz + sin(a) * 0.4
		p.rod(Vector3(bx, 0.05, bz), Vector3(cx + (bx - cx) * 0.3, 0.72, cz + (bz - cz) * 0.3), 0.025, cane, false)
	p.cylinder(Vector3(cx, 0.1, cz), Vector3(0.84, 0.04, 0.84), cane, Quaternion.IDENTITY, false)
	p.cylinder(Vector3(cx, 0.36, cz), Vector3(0.62, 0.03, 0.62), cane, Quaternion.IDENTITY, false)

	# Potted plants in old paint cans & pots along the back wall
	var x := -5.6
	while x < 0.6:
		var pot := pot_clay if dice.chance(0.5) else Dice.paint_code(dice.pick([0xd4dade, 0xf2c21a, 0x1f6fe0]), Dice.Finish.METAL, 4)
		var ph := dice.rangef(0.2, 0.35)
		p.cylinder(Vector3(x, ph * 0.5 + 0.05, -8.75), Vector3(0.3, ph, 0.3), pot)
		for k in range(dice.geti(3) + 3):
			p.box(Vector3(x + dice.rangef(-0.08, 0.08), ph + 0.2, -8.75 + dice.rangef(-0.08, 0.08)),
				Vector3(0.05, dice.rangef(0.25, 0.45), 0.18),
				Dice.paint_code(dice.pick(StreetBuilder.LEAVES), Dice.Finish.CLOTH, 1),
				Dice.yaw_quat(float(k) * 0.9) * Quaternion(Vector3.RIGHT, dice.rangef(-0.5, 0.5)), false)
		x += dice.rangef(0.45, 0.8)

	# Two gnarled old mango trees casting shade on the slab
	_build_tree(p, dice, Vector3(RIGHT - 1.7, 0.05, 3.4), 1.0)
	_build_tree(p, dice, Vector3(LEFT + 3.0, 0.05, -2.5), 0.85)

	# Yellow plastic crate stool by the store
	p.box(Vector3(-5.4, 0.24, -5.6), Vector3(0.5, 0.4, 0.36), Dice.paint_code(0xf2c21a, Dice.Finish.PLASTIC, 3))

func _build_tree(p: MeshKit.Parts, dice: Dice, at: Vector3, scale: float) -> void:
	var bark := Dice.paint_code(0x6e4a33, Dice.Finish.WOOD, 4)
	var fork := at + Vector3(0.3, 2.4, 0.1) * scale
	p.rod(at, fork, 0.42 * scale, bark)
	p.cylinder(at + Vector3(0, 0.1, 0) * scale, Vector3(0.75, 0.2, 0.75) * scale, bark)
	var crown := fork + Vector3(0, 1.6, 0) * scale
	for i in range(4):
		var a := float(i) * PI * 0.5 + dice.rangef(-0.4, 0.4)
		var tip := fork + Vector3(cos(a) * 1.8, 1.4 + dice.rangef(0.0, 0.8), sin(a) * 1.8) * scale
		p.rod(fork, tip, 0.2 * scale, bark)
	for _i in range(12):
		var off := Vector3(dice.rangef(-2.4, 2.4), dice.rangef(-0.6, 1.4), dice.rangef(-2.4, 2.4)) * scale
		var r := dice.rangef(1.4, 2.4) * scale
		p.sphere(crown + off, Vector3(r, r * 0.8, r), Dice.paint_code(dice.pick(StreetBuilder.LEAVES), Dice.Finish.CLOTH, 1))
	p.cylinder(Vector3(at.x + 0.5 * scale, 0.066, at.z + 0.4 * scale), Vector3(5.0, 0.004, 4.2) * scale,
		Dice.paint_code(0xa59d8c, Dice.Finish.PLASTER, 4), Quaternion.IDENTITY, false)

func _build_water_drum(p: MeshKit.Parts, at: Vector3) -> void:
	var blue := Dice.paint_code(0x1f6fd0, Dice.Finish.PLASTIC, 3)
	var rib := Dice.paint_code(0x1a5aa8, Dice.Finish.PLASTIC, 3)
	var cap := Dice.paint_code(0xe8e8e8, Dice.Finish.PLASTIC, 2)
	p.cylinder(at + Vector3(0, 0.48, 0), Vector3(0.6, 0.9, 0.6), blue)
	for ry in [0.28, 0.68]:
		p.cylinder(at + Vector3(0, ry, 0), Vector3(0.63, 0.04, 0.63), rib, Quaternion.IDENTITY, false)
	p.cylinder(at + Vector3(0.15, 0.94, 0.1), Vector3(0.12, 0.02, 0.12), cap, Quaternion.IDENTITY, false)

func _build_chair(p: MeshKit.Parts, at: Vector3) -> void:
	var white := Dice.paint_code(0xf2f0ea, Dice.Finish.PLASTIC, 3)
	var shade := Dice.paint_code(0xd9d6cc, Dice.Finish.PLASTIC, 3)
	var base := at + Vector3(0.0, 0.05, 0.0)
	p.box(base + Vector3(0, 0.42, 0.04), Vector3(0.72, 0.05, 0.44), white)
	p.cylinder(base + Vector3(0, 0.415, 0.26), Vector3(0.06, 0.72, 0.06), white, Quaternion(Vector3.BACK, PI * 0.5))
	p.box(base + Vector3(0, 0.446, 0.04), Vector3(0.56, 0.006, 0.34), shade, Quaternion.IDENTITY, false)
	var back := Quaternion(Vector3.RIGHT, -0.5)
	var cen := base + Vector3(0, 0.7, -0.26)
	p.box(cen + back * Vector3(0, 0.22, 0), Vector3(0.7, 0.08, 0.06), white, back)
	p.box(cen + back * Vector3(0, -0.2, 0), Vector3(0.7, 0.06, 0.05), white, back)
	for sx in [-0.32, 0.32]:
		p.box(cen + back * Vector3(sx, 0, 0), Vector3(0.06, 0.5, 0.06), white, back)
	for k in range(5):
		var kx := -0.24 + float(k) * 0.12
		p.box(cen + back * Vector3(kx, 0.01, 0), Vector3(0.07, 0.36, 0.035), white, back, false)
	for sx in [-0.33, 0.33]:
		for sz in [-0.17, 0.24]:
			p.rod(base + Vector3(sx * 1.08, 0, sz * 1.15), base + Vector3(sx, 0.42, sz), 0.065, white)
			p.cylinder(base + Vector3(sx * 1.08, 0.01, sz * 1.15), Vector3(0.08, 0.02, 0.08), shade, Quaternion.IDENTITY, false)
		p.box(base + Vector3(sx, 0.62, 0.02), Vector3(0.08, 0.04, 0.44), white)
		p.cylinder(base + Vector3(sx, 0.62, 0.24), Vector3(0.09, 0.08, 0.09), white, Quaternion(Vector3.BACK, PI * 0.5))
		p.rod(base + Vector3(sx, 0.44, 0.2), base + Vector3(sx, 0.6, 0.22), 0.05, white)

func _build_table(p: MeshKit.Parts, at: Vector3) -> void:
	var top := Dice.paint_code(0x3a6fa8, Dice.Finish.PAINT, 3)
	var leg := Dice.paint_code(0x9aa2a8, Dice.Finish.METAL, 3)
	var amber := Dice.paint_code(0x7a3a12, Dice.Finish.GLASS, 0)
	var cap_gold := Dice.paint_code(0xc8a040, Dice.Finish.CHROME, 0)
	var cream := Dice.paint_code(0xf1e6c8, Dice.Finish.PAINT, 1)
	var red := Dice.paint_code(0xb0182a, Dice.Finish.PAINT, 0)
	var gold := Dice.paint_code(0xd8a830, Dice.Finish.CHROME, 0)
	var base := at + Vector3(0.0, 0.05, 0.0)
	var rot := Dice.yaw_quat(-0.4)

	var t_pt := func(v: Vector3) -> Vector3: return base + rot * v
	p.box(t_pt.call(Vector3(0, 0.55, 0)), Vector3(0.5, 0.04, 0.5), top, rot)
	p.rod(t_pt.call(Vector3(-0.2, 0, -0.2)), t_pt.call(Vector3(0.2, 0.54, 0.2)), 0.03, leg)
	p.rod(t_pt.call(Vector3(0.2, 0, -0.2)), t_pt.call(Vector3(-0.2, 0.54, 0.2)), 0.03, leg)

	# Alfonso brandy bottle with peeking cream/red/gold label crest
	p.cylinder(t_pt.call(Vector3(0.08, 0.72, -0.05)), Vector3(0.13, 0.3, 0.13), amber, rot)
	p.cylinder(t_pt.call(Vector3(0.08, 0.9, -0.05)), Vector3(0.06, 0.08, 0.06), amber, rot)
	p.cylinder(t_pt.call(Vector3(0.08, 0.97, -0.05)), Vector3(0.065, 0.05, 0.065), cap_gold, rot)
	var label_yaw := 1.9
	for i in range(3):
		var a := label_yaw + float(i - 1) * 0.42
		var off := Vector3(sin(a) * 0.066, 0.0, cos(a) * 0.066)
		p.box(t_pt.call(Vector3(0.08, 0.71, -0.05) + off), Vector3(0.055, 0.15, 0.006), cream, rot * Dice.yaw_quat(a), false)
	var edge := label_yaw - 0.55
	var crest := Vector3(0.08 + sin(edge) * 0.068, 0.75, -0.05 + cos(edge) * 0.068)
	p.box(t_pt.call(crest), Vector3(0.03, 0.04, 0.004), red, rot * Dice.yaw_quat(edge), false)
	p.box(t_pt.call(crest - Vector3(0, 0.05, 0)), Vector3(0.028, 0.012, 0.004), gold, rot * Dice.yaw_quat(edge), false)
	p.box(t_pt.call(crest - Vector3(0, 0.07, 0)), Vector3(0.02, 0.008, 0.004), gold, rot * Dice.yaw_quat(edge), false)
	# Last swallow at the bottom of the glass
	p.cylinder(t_pt.call(Vector3(-0.12, 0.585, 0.1)), Vector3(0.08, 0.025, 0.08), Dice.paint_code(0x9a4a1a, Dice.Finish.GLASS, 0), rot, false)

func _build_glass_node(at: Vector3, parent_node: Node3D) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.045
	cm.bottom_radius = 0.042
	cm.height = 0.14
	cm.radial_segments = 12
	mi.mesh = cm
	mi.material_override = Dice.unlit_material(Color(0.8, 0.9, 0.95, 0.36), true, true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rot := Dice.yaw_quat(-0.4)
	mi.position = at + Vector3(0.0, 0.05, 0.0) + rot * Vector3(-0.12, 0.64, 0.1)
	parent_node.add_child(mi)
