extends Node3D

# Main Jeepney Jam game controller:
# One continuous 3D world from the frozen Title crash -> Difficulty Picker ->
# Intro camera orbit -> skippable Autopilot Tutorial -> Player Run -> Outro
# ride home -> Finish nap in the driver's yard -> loop back to Play or Title!

const AHEAD := 260.0
const BEHIND := 55.0
const EYE_BACK := 8.2
const EYE_UP := 6.0
const AIM_UP := 3.4
const AIM_AHEAD := 12.0
const INTRO_DUR := 2.8
const FLICK_SLOWMO := 0.2
const FLICK_SCALE := 0.82
const DIAL_SLOWMO_SCALE := 0.68

var world_root: Node3D
var camera: Camera3D
var sun_light: DirectionalLight3D
var world_env: WorldEnvironment
var sky_mat: ShaderMaterial
var edges_quad: MeshInstance3D
var sun_disc_node: Node3D
var sun_disc_dir := Vector3.ZERO
var ground_body: StaticBody3D

var sound: Soundboard
var input_ctrl: InputController
var hud: GameHUD

var mode: GameRules.Mode = GameRules.Mode.TITLE
var mode_clock: float = 0.0
var difficulty: GameRules.Difficulty = GameRules.Difficulty.ONE_WAY
var location: GameRules.Location = GameRules.Location.BARANGAY
var time_preset: GameRules.TimePreset = GameRules.TimePreset.DAY
var display_hour: float = 11.2
var target_hour: float = 11.2
var auto_steer: bool = true
var records: GameRules.Records
var slowmo_enabled: bool = true

# Active run state
var run_seed: int = 7
var road: Road
var drive: Drive
var street: StreetBuilder
var ledger: GameRules.Ledger
var town: Town
var yard: DriverYard
var segments := {}
var populated := {}
var home_s: float = 0.0
var run_clock: float = 0.0
var time_scale: float = 1.0
var flick_scale: float = 1.0
var hitstop: float = 0.0
var bounce: float = 0.0
var bounce_rate: float = 0.0
var wheel_spin: float = 0.0
var barker_timer: float = 6.0
var replies_count: int = 0

var jeep_root: Node3D
var jeep_shell: Node3D
var jeep_wheels: Array = []
var jeep_lights: Array[Light3D] = []
var jeep_area: Area3D
var driver_look: Characters.Look
var driver_actor: Characters.RiggedActor = null

# Camera smoothing, shake, and directed side-shots (used by Tutorial)
var cam_eye := Vector3.ZERO
var cam_look := Vector3.ZERO
var cam_fov: float = 62.0
var cam_shake: float = 0.0
var shake_phase: float = 0.0
var dir_active: bool = false
var dir_eye := Vector3.ZERO
var dir_target := Vector3.ZERO
var dir_fov: float = 57.3
var dir_weight: float = 0.0

# Title / Intro / Tutorial / Outro state
var title_drift_side: int = 1
var title_hits: Array[Dictionary] = []
var title_clock: float = 0.0
var intro_start_eye := Vector3.ZERO
var intro_start_look := Vector3.ZERO
var want_tutorial_after_intro: bool = false
var tutorial: Tutorial = null
var pickup_offset: float = 0.0
var keep_from: float = -1.0
var outro_time: float = 0.0
var outro_parked: bool = false
var outro_riders: Array[Town.Person] = []
var outro_hopped: int = 0
var outro_sky_cued: bool = false
var outro_home_opened: bool = false
var outro_path: Array[Vector3] = []
var outro_lengths: PackedFloat32Array = PackedFloat32Array()
var outro_turn_dist: float = 0.0
var outro_arc_center := Vector2.ZERO
var outro_arc_center2 := Vector2.ZERO
var outro_arc_radius: float = 8.0
var outro_arc1_len: float = 0.0
var outro_cross_len: float = 0.0
var outro_arc_len: float = 0.0
var outro_gate_x: float = 13.0
var outro_z1: float = 10.0
var outro_travelled: float = 0.0
var outro_v: float = 0.0
var outro_arc_time: float = 0.0
var outro_cam_started: bool = false
var outro_cam_from_eye := Vector3.ZERO
var outro_cam_from_look := Vector3.ZERO
var outro_swapped: bool = false
var cloud_clock: float = 0.0

# Departure (AGAIN / TITLE reverse whiteout -> smooth pull-out & front-swing transitions)
var dep_to_title: bool = false
var dep_flash_time: float = 0.0
var dep_swapped: bool = false
var dep_driving: bool = false
var dep_time: float = 0.0
var dep_released: bool = false
var dep_travelled: float = 0.0
var dep_turned: float = 0.0
var dep_v: float = 0.0
var dep_drift_steps: int = -1
var dep_swing_t: float = 0.0
var dep_swing_from_eye := Vector3.ZERO
var dep_swing_from_look := Vector3.ZERO
var dep_from_eye := Vector3.ZERO
var dep_from_target := Vector3.ZERO
var dep_path: Array[Vector3] = []
var dep_lengths: PackedFloat32Array = PackedFloat32Array()

func _ready() -> void:
	records = GameRules.Records.new()

	world_root = Node3D.new()
	world_root.name = "WorldRoot"
	add_child(world_root)

	camera = Camera3D.new()
	camera.fov = 62.0
	camera.near = 0.3
	camera.far = 310.0
	camera.current = true
	add_child(camera)

	# Screen-space comic inner ink lines (contours + 50-degree creases, port of Paint::EDGES)
	edges_quad = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(2.0, 2.0)
	edges_quad.mesh = qm
	var emat := ShaderMaterial.new()
	emat.shader = load("res://shaders/edges.gdshader")
	edges_quad.material_override = emat
	edges_quad.extra_cull_margin = 16384.0
	edges_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	camera.add_child(edges_quad)

	# Physical 3D HDR Sun Disc for Finish noon (stands just past rooftops so roofs occlude it + HDR blooms!)
	sun_disc_node = Node3D.new()
	sun_disc_node.visible = false
	var core_mi := MeshInstance3D.new()
	var core_m := SphereMesh.new()
	core_m.radius = 3.5
	core_m.height = 7.0
	core_m.radial_segments = 24
	core_m.rings = 12
	core_mi.mesh = core_m
	var core_mat := StandardMaterial3D.new()
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.albedo_color = Color(4.8, 4.4, 3.4, 1.0)
	core_mat.disable_fog = true
	core_mi.material_override = core_mat
	core_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sun_disc_node.add_child(core_mi)
	var rim_mi := MeshInstance3D.new()
	var rim_m := SphereMesh.new()
	rim_m.radius = 4.6
	rim_m.height = 9.2
	rim_m.radial_segments = 24
	rim_m.rings = 12
	rim_mi.mesh = rim_m
	var rim_mat := StandardMaterial3D.new()
	rim_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rim_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rim_mat.albedo_color = Color(3.0, 2.4, 1.3, 0.38)
	rim_mat.disable_fog = true
	rim_mi.material_override = rim_mat
	rim_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sun_disc_node.add_child(rim_mi)
	add_child(sun_disc_node)

	# Directional noon/tropical sun with crisp shadows
	sun_light = DirectionalLight3D.new()
	sun_light.shadow_enabled = true
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun_light.directional_shadow_split_1 = 0.25
	sun_light.directional_shadow_max_distance = 95.0
	sun_light.shadow_bias = 0.02
	sun_light.shadow_normal_bias = 1.0
	add_child(sun_light)

	# Sky shader + tropical atmospheric haze + HDR sun bloom
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/sky.gdshader")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_energy = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 28.0
	env.fog_depth_end = 250.0
	env.fog_depth_curve = 1.75
	env.fog_density = 0.85
	env.fog_sky_affect = 0.0
	env.glow_enabled = true
	env.glow_hdr_threshold = 1.75
	env.glow_hdr_scale = 2.0
	env.glow_bloom = 0.18
	env.glow_intensity = 0.95
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.set_glow_level(0, 0.6)
	env.set_glow_level(1, 0.9)
	env.set_glow_level(2, 1.0)
	env.set_glow_level(3, 0.85)
	env.set_glow_level(4, 0.6)
	world_env = WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	# Infinite-following ground slab for debris physics
	ground_body = StaticBody3D.new()
	ground_body.collision_layer = Dice.Layers.GROUND
	ground_body.collision_mask = Dice.Layers.ALL
	var gcs := CollisionShape3D.new()
	var gbox := BoxShape3D.new()
	gbox.size = Vector3(450.0, 2.0, 450.0)
	gcs.shape = gbox
	gcs.position = Vector3(0, -1.0, 0)
	ground_body.add_child(gcs)
	add_child(ground_body)

	sound = Soundboard.new()
	add_child(sound)

	input_ctrl = InputController.new()
	input_ctrl.action_pressed.connect(_on_action)
	input_ctrl.screen_tapped.connect(_on_tap)
	input_ctrl.swiped.connect(_on_swipe)
	add_child(input_ctrl)

	location = clampi(input_ctrl.saved_location, 0, 2) as GameRules.Location
	time_preset = clampi(input_ctrl.saved_time_preset, 0, 4) as GameRules.TimePreset
	auto_steer = input_ctrl.saved_auto_steer
	target_hour = GameRules.time_preset_hour(time_preset)
	display_hour = target_hour

	hud = GameHUD.new()
	hud.records = records
	hud.input_ctrl = input_ctrl
	hud.camera = camera
	add_child(hud)
	hud.attach_cabin_world(get_world_3d())

	_apply_time_lighting(display_hour)
	_start_title_scene()

func _exit_tree() -> void:
	sound.stop_all_loops()
	segments.clear()
	populated.clear()
	driver_actor = null
	town = null
	yard = null
	street = null
	road = null
	drive = null
	ledger = null
	Dice.clear_caches()
	MeshKit.clear_caches()
	JeepneyModel.clear_caches()
	Vehicles.clear_caches()
	LocationModels.clear_caches()
	Vendors.clear_caches()
	Characters.clear_caches()
	Town.clear_caches()

static func _mood_data(mood: StringName) -> Dictionary:
	match mood:
		&"golden":
			return {
				"sun": Vector3(-0.7, 0.32, 0.55).normalized(),
				"sun_col": Dice.hex_color(0xffb46a),
				"sun_pow": 1.15,
				"amb": Dice.hex_color(0x7a6a8a),
				"fill_pow": 0.22,
				"sky": Dice.hex_color(0xf6c79a),
				"fog_end": 215.0,
				"fog_den": 0.88,
				"zen": Dice.hex_color(0x6a6fbf),
			}
		&"noon":
			return {
				"sun": Vector3(-0.18, 0.95, 0.25).normalized(),
				"sun_col": Dice.hex_color(0xfff8e0),
				"sun_pow": 1.45,
				"amb": Dice.hex_color(0xa8987a),
				"fill_pow": 0.12,
				"sky": Dice.hex_color(0xf3ecd2),
				"fog_end": 235.0,
				"fog_den": 0.85,
				"zen": Dice.hex_color(0x58ace6),
			}
		_: # &"street"
			return {
				"sun": Vector3(-0.45, 0.82, 0.36).normalized(),
				"sun_col": Dice.hex_color(0xfff1d6),
				"sun_pow": 0.95,
				"amb": Dice.hex_color(0x8a8590),
				"fill_pow": 0.18,
				"sky": Dice.hex_color(0xbfe4f2),
				"fog_end": 255.0,
				"fog_den": 0.82,
				"zen": Dice.hex_color(0x3f8fd8),
			}

func _apply_time_lighting(hour: float, noon_blend: float = 0.0, sun_override: Vector3 = Vector3.ZERO, glare: float = 0.0) -> void:
	var d := GameRules.TimeOfDay.sample(hour)
	var night_amt := float(d["night"])
	var glow_amt := float(d["glow"])
	var k := clampf(noon_blend * (1.0 - night_amt * 0.85), 0.0, 1.0)
	var noon := _mood_data(&"noon")

	var sdir: Vector3 = (d["sun"] as Vector3).lerp(noon["sun"] as Vector3, k).normalized()
	var mdir: Vector3 = (d["moon"] as Vector3).normalized()
	var ldir: Vector3 = (d["light_dir"] as Vector3).lerp(noon["sun"] as Vector3, k).normalized()
	var sun_col: Color = (d["sun_col"] as Color).lerp(noon["sun_col"] as Color, k)
	var sun_pow := lerpf(float(d["sun_pow"]), float(noon["sun_pow"]), k)
	var amb_col: Color = (d["amb"] as Color).lerp(noon["amb"] as Color, k)
	var fill_col: Color = (d["fill_col"] as Color).lerp(Dice.hex_color(0x9fc8ff), k)
	var fill_pow := lerpf(float(d["fill_pow"]), float(noon["fill_pow"]), k)
	var sky_col: Color = (d["sky"] as Color).lerp(noon["sky"] as Color, k)
	var zen_col: Color = (d["zen"] as Color).lerp(noon["zen"] as Color, k)
	var fog_end := lerpf(float(d["fog_end"]), float(noon["fog_end"]), k)
	var fog_den := lerpf(float(d["fog_den"]), float(noon["fog_den"]), k)
	var eff_night := night_amt * (1.0 - k)
	var eff_glow := glow_amt * (1.0 - k * 0.7)

	var env := world_env.environment
	sun_light.look_at_from_position(ldir * 30.0, Vector3.ZERO, Vector3.UP)
	sun_light.light_color = sun_col
	sun_light.light_energy = sun_pow
	env.ambient_light_color = amb_col
	env.fog_light_color = sky_col
	env.fog_depth_begin = 28.0
	env.fog_depth_end = fog_end
	env.fog_depth_curve = 1.75
	env.fog_density = fog_den
	sky_mat.set_shader_parameter("zenith_color", zen_col)
	sky_mat.set_shader_parameter("horizon_color", sky_col)
	sky_mat.set_shader_parameter("sun_dir", sun_override if (sun_override != Vector3.ZERO and eff_night < 0.5) else sdir)
	sky_mat.set_shader_parameter("moon_dir", mdir)
	sky_mat.set_shader_parameter("sun_radiance", sun_col)
	sky_mat.set_shader_parameter("night_amount", eff_night)
	sky_mat.set_shader_parameter("noon_glare", glare if (sun_override != Vector3.ZERO and eff_night < 0.5) else 0.0)

	Dice.set_lighting_mood(amb_col, fill_col, fill_pow, eff_glow)
	Characters.set_lighting_mood(amb_col, fill_col, fill_pow)

	# Scale jeepney headlights & warm cabin glow smoothly at dusk/night!
	for i in range(jeep_lights.size()):
		var lt := jeep_lights[i]
		if is_instance_valid(lt):
			lt.light_energy = (5.5 * eff_glow) if i == 0 else (1.35 * eff_glow)

	var show_disc := sun_override != Vector3.ZERO and eff_night < 0.5
	sun_disc_dir = sun_override
	sun_disc_node.visible = show_disc
	hud.sun_glare_strength = glare if show_disc else 0.0

func _blend_mood(_from_mood: StringName, to_mood: StringName, k: float, sun_override: Vector3 = Vector3.ZERO, glare: float = 0.0) -> void:
	var nb := clampf(k, 0.0, 1.0) if to_mood == &"noon" else (1.0 - clampf(k, 0.0, 1.0))
	_apply_time_lighting(display_hour, nb, sun_override, glare)

func _apply_mood(mood: StringName, t_noon: float = 0.0, sun_override: Vector3 = Vector3.ZERO) -> void:
	var nb := (1.0 if t_noon <= 0.0 else clampf(t_noon, 0.0, 1.0)) if mood == &"noon" else clampf(t_noon, 0.0, 1.0)
	_apply_time_lighting(display_hour, nb, sun_override, nb)

# --- Run Lifecycle ----------------------------------------------------------

func _clear_world() -> void:
	sound.stop_all_loops()
	for seg in segments.values():
		seg.release()
	segments.clear()
	populated.clear()
	for c in world_root.get_children():
		c.queue_free()
	driver_actor = null
	jeep_root = null
	jeep_shell = null
	jeep_wheels.clear()
	jeep_lights.clear()
	jeep_area = null
	town = null
	yard = null
	tutorial = null
	pickup_offset = 0.0
	keep_from = -1.0
	release_direction()

func _create_run(p_seed: int, diff: GameRules.Difficulty, start_s: float) -> void:
	_clear_world()
	run_seed = p_seed
	difficulty = diff
	home_s = 0.0
	run_clock = 0.0
	time_scale = 1.0
	flick_scale = 1.0
	hitstop = 0.0
	bounce = 0.0
	bounce_rate = 0.0
	wheel_spin = 0.0

	var r_width := GameRules.location_road_width(location)
	var r_wind := GameRules.location_windiness(location)
	Dice.set_road_appearance(GameRules.location_road_style(location), r_width * 0.5, GameRules.location_road_tint(location))

	road = Road.new(run_seed, r_wind, true, r_width)
	street = StreetBuilder.new(road, world_root, run_seed, location)
	street.add_home(0.0)
	drive = Drive.new(road, start_s)
	drive.assist = auto_steer
	ledger = GameRules.Ledger.new()
	ledger.set_scale(GameRules.location_fare_scale(location))

	var jm := JeepneyModel.spawn_jeepney(world_root, run_seed, true)
	jeep_root = jm["root"]
	jeep_shell = jm["shell"]
	jeep_wheels = jm["wheels"]
	jeep_lights = jm["lights"]
	jeep_area = jm["area"]
	jeep_area.body_entered.connect(_on_jeep_body_entered)

	driver_look = Characters.Look.special(GameRules.Role.DRIVER, Dice.new(run_seed))
	driver_actor = Characters.RiggedActor.new(driver_look, jeep_shell, Vector3(0.42, 1.24 - 0.86 * driver_look.height, 0.95), 0.0, -10, false)

	town = Town.new(world_root, jeep_shell, road, drive, ledger, run_seed, difficulty, location)
	town.segments_ref = segments
	town.replan(0.0, StreetBuilder.HOME_SEED)

	var yp := _yard_pose(0.0)
	yard = DriverYard.new(world_root, yp["pos"], yp["yaw"], driver_look, street, location)

	_stream_segments()
	_place_jeepney(0.0)
	_apply_time_lighting(display_hour)
	_follow_camera(1.0 / 60.0, true)
	_sync_hud_refs()
	hud.reset_run()

func _yard_pose(at_home: float) -> Dictionary:
	var s := at_home + StreetBuilder.YARD_S
	var lat := float(StreetBuilder.YARD_SIDE) * (road.home_width() * 0.5 + Road.SIDEWALK + 0.4 + DriverYard.FRONT)
	return {"pos": road.point(s, lat), "yaw": road.at(s).heading - PI * 0.5}

func _swap_title_location(delta: int) -> void:
	if mode != GameRules.Mode.TITLE:
		return
	location = ((int(location) + delta + 3) % 3) as GameRules.Location
	input_ctrl.save_prefs(int(location), int(time_preset), auto_steer)
	hud.location_flash = 1.0
	sound.play(&"pop", 0.55)
	if road == null or street == null or town == null:
		return
	# Keep the crashed jeepney & its flying wreckage frozen in place while swapping the entire
	# surrounding environment (road width/markings, buildings/skyscrapers/cliffs/ocean, & street furniture)!
	var new_w := GameRules.location_road_width(location)
	road.base_width = new_w
	road._width_target = new_w
	road._windiness = GameRules.location_windiness(location)
	for smp in road._samples:
		smp.width = new_w
	Dice.set_road_appearance(GameRules.location_road_style(location), new_w * 0.5, GameRules.location_road_tint(location))
	street.location = location
	town.location = location
	if ledger != null:
		ledger.set_scale(GameRules.location_fare_scale(location))

	# Clear intact background roadside stalls/props/intersections (leave frozen crash debris untouched!)
	for st in town.stalls:
		if st.actor.intact:
			for r in st.people:
				town._release_person(r)
				town.people.erase(r)
			st.actor.release()
	town.stalls = town.stalls.filter(func(st: Town.StallSite) -> bool: return not st.actor.intact)
	for pr in town.props:
		var a: MeshKit.BreakableActor = pr["actor"]
		if a.intact:
			a.release()
	town.props = town.props.filter(func(pr: Dictionary) -> bool: return not (pr["actor"] as MeshKit.BreakableActor).intact)
	for t in town.traffic:
		if t.actor.intact:
			for r in t.riders:
				town._release_person(r)
				town.people.erase(r)
			t.actor.release()
	town.traffic = town.traffic.filter(func(t: Town.Traffic) -> bool: return not t.actor.intact)
	for cc in town.cross_cars:
		if cc.actor.intact:
			cc.actor.release()
	town.cross_cars.clear()
	town.intersections.clear()

	# Rebuild all streamed road & architecture segments around the frozen jeepney!
	for seg in segments.values():
		seg.release()
	segments.clear()
	populated.clear()
	var yp := _yard_pose(home_s)
	if yard != null:
		yard.rebuild_for_location(location, yp["pos"], yp["yaw"])
	_stream_segments()
	_apply_time_lighting(display_hour)

func _cycle_time_preset(delta: int) -> void:
	time_preset = ((int(time_preset) + delta + 5) % 5) as GameRules.TimePreset
	target_hour = GameRules.time_preset_hour(time_preset)
	input_ctrl.save_prefs(int(location), int(time_preset), auto_steer)
	hud.time_flash = 1.0
	sound.play(&"pop", 0.5)

func _toggle_auto_steer() -> void:
	auto_steer = not auto_steer
	if drive != null:
		drive.assist = auto_steer
	input_ctrl.save_prefs(int(location), int(time_preset), auto_steer)
	sound.play(&"pop", 0.5)

func _start_title_scene() -> void:
	_apply_mood(&"street", 0.0)
	_create_run(randi() % 100000 + 1, GameRules.Difficulty.TWO_WAY, StreetBuilder.CRASH_S - 22.0)
	town.scripted = true
	title_drift_side = 1 if (randi() & 1) == 0 else -1
	town.stage_title_crash(StreetBuilder.CRASH_S, title_drift_side)
	# Drive unseen up to the crash spot & initiate dramatic drift burst!
	var safety := 0
	while drive.s < StreetBuilder.CRASH_S - 9.0 and safety < 240:
		var inp := _autopilot()
		_step_sim(1.0 / 60.0, inp.x, inp.y)
		safety += 1
	for _i in range(32):
		var inp := _autopilot()
		_step_sim(1.0 / 60.0, inp.x, float(-title_drift_side))
	title_hits = town.burst_title_tableau(drive.center(), 20.0)
	title_clock = 0.0
	mode = GameRules.Mode.TITLE
	mode_clock = 0.0
	hud.menu_idx = 0
	hud.title_hits = title_hits
	hud.title_clock = 0.0
	sound.play_music(&"title")

func _start_direct_run(diff: GameRules.Difficulty) -> void:
	_apply_mood(&"street", 0.0)
	_create_run(randi() % 100000 + 1, diff, StreetBuilder.CRASH_S)
	town.scripted = false
	mode = GameRules.Mode.RUNNING
	mode_clock = 0.0
	hud.show_all_hud()
	hud.lets_go_age = 0.0
	input_ctrl.recalibrate_tilt()
	sound.play_music(&"main")
	sound.set_music_tempo(1.0)
	_start_run_loops()
	sound.play(&"horn_jeep_tune", 0.85)

func _start_run_loops() -> void:
	sound.start_loop(&"engine", 0.42)
	sound.start_loop(&"skid", 0.0)
	sound.start_loop(&"crowd", 0.30)

func _begin_intro(want_tutorial: bool) -> void:
	town.difficulty = difficulty
	town.location = location
	ledger.set_scale(GameRules.location_fare_scale(location))
	drive.assist = auto_steer
	town.clear_riders()
	town.dismiss_hailers()
	town.scripted = want_tutorial
	town.short_trips = want_tutorial
	town.forced_dive = &""
	pickup_offset = 0.0
	keep_from = -1.0
	release_direction()
	tutorial = null
	intro_start_eye = camera.global_position
	intro_start_look = cam_look
	mode = GameRules.Mode.INTRO
	mode_clock = 0.0
	want_tutorial_after_intro = want_tutorial
	if want_tutorial:
		hud.conceal_hud()
	else:
		hud.show_all_hud()
	sound.play_music(&"main")
	sound.set_music_tempo(1.0)
	_start_run_loops()

func _begin_player_control() -> void:
	_apply_mood(&"street", 0.0)
	mode = GameRules.Mode.RUNNING
	mode_clock = 0.0
	tutorial = null
	pickup_offset = 0.0
	keep_from = -1.0
	release_direction()
	ledger.reset()
	town.clear_riders()
	town.dismiss_hailers()
	town.scripted = false
	town.short_trips = false
	town.manoeuvring = false
	town.forced_dive = &""
	town.reseed(run_seed * 7 + 13)
	time_scale = 1.0
	hud.tutorial_card = {}
	hud.tutorial_rewinding = false
	hud.tutorial_slate = -1.0
	hud.show_all_hud()
	hud.lets_go_age = 0.0
	hud.shown_pesos = 0.0
	input_ctrl.recalibrate_tilt()
	sound.play(&"horn_jeep_tune", 0.85)

func _begin_outro() -> void:
	hud.new_best = records.submit_for(location, auto_steer, ledger.elapsed)
	mode = GameRules.Mode.OUTRO
	mode_clock = 0.0
	outro_time = 0.0
	outro_parked = false
	outro_hopped = 0
	outro_sky_cued = false
	outro_home_opened = false
	outro_travelled = 0.0
	outro_v = clampf(drive.speed, 11.0, 17.0)
	outro_arc_time = 0.0
	outro_cam_started = false
	outro_swapped = false
	outro_riders = town.riders()
	town.scripted = true
	town.manoeuvring = true
	hud.hud_alpha = 0.0
	hud.outro_flare = 0.0
	home_s = ceilf((drive.s + 22.0) / StreetBuilder.SEG_LENGTH) * StreetBuilder.SEG_LENGTH
	road.splice_home(home_s)
	street.add_home(home_s)
	# Rebuild any already-streamed segments from home_s onward so the yard gap replaces shopfronts
	var home_idx := int(round(home_s / StreetBuilder.SEG_LENGTH))
	for idx in segments.keys():
		if idx >= home_idx:
			segments[idx].release()
			segments.erase(idx)
			populated.erase(idx)
	_stream_segments()
	var yp := _yard_pose(home_s)
	yard.relocate(yp["pos"], yp["yaw"])
	yard.set_nap_scene_visible(false)
	outro_home_opened = true
	town.clear_lot(home_s - 45.0, home_s + StreetBuilder.YARD_S + 145.0, StreetBuilder.YARD_SIDE)
	_build_outro_entry_path()
	sound.set_music_tempo(1.0)
	sound.play_music(&"finish")

# --- Input Handlers ---------------------------------------------------------

func _on_action(act: StringName) -> void:
	if act == &"mute":
		sound.toggle_mute()
		hud.muted = sound.muted
		return
	if mode in [GameRules.Mode.TITLE, GameRules.Mode.PICKER, GameRules.Mode.PAUSED] and act in [&"up", &"down", &"left", &"right", &"confirm"]:
		sound.play(&"pop", 0.5)

	match mode:
		GameRules.Mode.TITLE:
			var n := hud.title_items().size()
			match act:
				&"up": hud.menu_idx = (hud.menu_idx + n - 1) % n
				&"down": hud.menu_idx = (hud.menu_idx + 1) % n
				&"left": _swap_title_location(-1)
				&"right": _swap_title_location(1)
				&"confirm": _choose_title_item(hud.menu_idx)
				&"back":
					if not input_ctrl.is_mobile and not OS.has_feature("web"):
						get_tree().quit()
		GameRules.Mode.INTRO:
			if act == &"back":
				_begin_player_control()
		GameRules.Mode.TUTORIAL:
			if act == &"confirm" and tutorial != null and tutorial.is_waiting():
				sound.play(&"pop", 0.45)
				tutorial.next()
			elif act == &"back":
				_begin_player_control()
		GameRules.Mode.RUNNING:
			match act:
				&"back":
					mode = GameRules.Mode.PAUSED
					hud.pause_idx = 0
				&"restart": _start_direct_run(difficulty)
				&"honk": _honk()
		GameRules.Mode.PAUSED:
			var items := hud.pause_items()
			var n := items.size()
			match act:
				&"up": hud.pause_idx = (hud.pause_idx + n - 2) % n if n > 2 else (hud.pause_idx + n - 1) % n
				&"down": hud.pause_idx = (hud.pause_idx + 2) % n if n > 2 else (hud.pause_idx + 1) % n
				&"left": hud.pause_idx = (hud.pause_idx + n - 1) % n
				&"right": hud.pause_idx = (hud.pause_idx + 1) % n
				&"back":
					mode = GameRules.Mode.RUNNING
					input_ctrl.recalibrate_tilt()
				&"confirm": _choose_pause_item(hud.pause_idx)
		GameRules.Mode.FINISH:
			if hud.finish_time > 1.5:
				if act == &"confirm":
					_begin_departure(false)
				elif act == &"back":
					_begin_departure(true)

func _choose_title_item(idx: int) -> void:
	var items := hud.title_items()
	if idx < 0 or idx >= items.size():
		return
	match items[idx]:
		"PLAY":
			want_tutorial_after_intro = true
			_begin_intro(true)
		"QUIT":
			get_tree().quit()

func _on_swipe(dir: Vector2i) -> void:
	if mode != GameRules.Mode.TITLE:
		return
	if dir.x != 0:
		# Swipe left advances to next location (intuitive carousel), swipe right goes previous!
		_swap_title_location(1 if dir.x < 0 else -1)
	elif dir.y != 0:
		# Swipe up advances time-of-day (brighter/later), swipe down steps earlier!
		_cycle_time_preset(1 if dir.y < 0 else -1)

func _choose_pause_item(idx: int) -> void:
	var items := hud.pause_items()
	var label := items[idx]
	if label == "RESUME":
		mode = GameRules.Mode.RUNNING
		input_ctrl.recalibrate_tilt()
	elif label == "RESTART":
		_start_direct_run(difficulty)
	elif label.begins_with("SLOW-MO"):
		slowmo_enabled = not slowmo_enabled
		hud.slowmo_enabled = slowmo_enabled
	elif label.begins_with("AUDIO"):
		sound.toggle_mute()
		hud.muted = sound.muted
	elif label.begins_with("STEERING"):
		input_ctrl.toggle_slider()
	elif label.begins_with("TILT SENSITIVITY"):
		input_ctrl.cycle_sensitivity()
	elif label == "QUIT TO TITLE":
		_start_title_scene()

func _on_tap(pos: Vector2) -> void:
	var hit := hud.hit_test_tap(pos)
	match hit["kind"]:
		&"title_item":
			sound.play(&"pop", 0.5)
			hud.menu_idx = int(hit["index"])
			_choose_title_item(hud.menu_idx)
		&"loc_prev":
			_swap_title_location(-1)
		&"loc_next":
			_swap_title_location(1)
		&"time_next":
			_cycle_time_preset(1)
		&"toggle_auto_steer":
			_toggle_auto_steer()
		&"skip":
			_begin_player_control()
		&"confirm":
			_on_action(&"confirm")
		&"pause":
			mode = GameRules.Mode.PAUSED
			hud.pause_idx = 0
		&"honk":
			_honk()
		&"pause_item":
			sound.play(&"pop", 0.5)
			_choose_pause_item(int(hit["index"]))
		&"again":
			_begin_departure(false)
		&"to_title":
			_begin_departure(true)

func _honk() -> void:
	sound.play(&"horn_jeep_tune" if fmod(run_clock, 7.0) < 1.0 else &"horn_jeep", 0.9)
	if town != null and drive != null and mode == GameRules.Mode.RUNNING:
		var res := town.on_honk()
		var moved := int(res.get("moved", 0))
		var reply_horn: StringName = res.get("horn", &"")
		if reply_horn != &"":
			sound.play(reply_horn, 0.45)
		hud.add_stamp("BEEP!" if moved > 0 else "HONK!", drive.center() + drive.forward() * 2.2 + Vector3(0, 2.3, 0), GameHUD.C_YELLOW, 30.0, 0.55)

func _on_jeep_body_entered(body: Node3D) -> void:
	if town != null and mode in [GameRules.Mode.RUNNING, GameRules.Mode.TUTORIAL, GameRules.Mode.INTRO]:
		town.on_jeep_hit_body(body)

# --- Main Loop --------------------------------------------------------------

func _physics_process(delta: float) -> void:
	var dt := minf(delta / maxf(Engine.time_scale, 0.001), 0.05)
	mode_clock += dt
	cloud_clock = fmod(cloud_clock + dt, 2000.0)
	sky_mat.set_shader_parameter("cloud_time", cloud_clock)

	# Smoothly glide display_hour along the continuous 24-hour lighting gradient!
	if time_preset == GameRules.TimePreset.LIVE:
		target_hour = GameRules.time_preset_hour(GameRules.TimePreset.LIVE)
	var h_diff := fposmod(target_hour - display_hour + 12.0, 24.0) - 12.0
	if absf(h_diff) > 0.002:
		var step_h := clampf(h_diff, -14.0 * dt, 14.0 * dt)
		display_hour = fposmod(display_hour + step_h, 24.0)
		if mode not in [GameRules.Mode.OUTRO, GameRules.Mode.FINISH, GameRules.Mode.LEAVING]:
			_apply_time_lighting(display_hour)
	elif time_preset == GameRules.TimePreset.LIVE and mode not in [GameRules.Mode.OUTRO, GameRules.Mode.FINISH, GameRules.Mode.LEAVING]:
		_apply_time_lighting(display_hour)

	var want_phys := mode != GameRules.Mode.PAUSED
	PhysicsServer3D.set_active(want_phys)
	input_ctrl.driving_active = (mode == GameRules.Mode.RUNNING)

	match mode:
		GameRules.Mode.TITLE, GameRules.Mode.PICKER:
			title_clock += dt
			Engine.time_scale = clampf(0.22 * pow(maxf(0.0, 1.0 - title_clock / 4.5), 2.0), 0.01, 1.0)
			_update_title_camera()
		GameRules.Mode.INTRO:
			var k := Characters.smooth(mode_clock / INTRO_DUR)
			Engine.time_scale = 1.0
			time_scale = lerpf(0.08, 1.0, k * k)
			var inp := _autopilot()
			_step_sim(dt, inp.x, inp.y)
			_update_intro_camera(k)
			hud.intro_leave = Characters.smooth(mode_clock / 0.7)
			if mode_clock >= INTRO_DUR:
				if want_tutorial_after_intro:
					mode = GameRules.Mode.TUTORIAL
					mode_clock = 0.0
					tutorial = Tutorial.new(self)
				else:
					_begin_player_control()
		GameRules.Mode.TUTORIAL:
			Engine.time_scale = 1.0
			_update_tutorial(dt)
		GameRules.Mode.RUNNING:
			Engine.time_scale = 1.0
			if hud.lets_go_age >= 0.0:
				hud.lets_go_age += dt
				if hud.lets_go_age > 1.7:
					hud.lets_go_age = -1.0
			input_ctrl.refresh_steer()
			_step_sim(dt, input_ctrl.steer_axis, input_ctrl.swing_axis)
			if ledger.is_finished():
				_begin_outro()
		GameRules.Mode.PAUSED:
			Engine.time_scale = 1.0
			sound.adjust_loop(&"engine", 0.0)
			sound.adjust_loop(&"skid", 0.0)
		GameRules.Mode.OUTRO:
			Engine.time_scale = 1.0
			_update_outro(dt)
		GameRules.Mode.FINISH:
			Engine.time_scale = 1.0
			hud.finish_time += dt
			yard.update(dt)
			var shot := DriverYard.finish_shot(minf(hud.finish_time / 8.0, 1.0))
			cam_eye = yard.to_world(shot[0])
			cam_look = yard.to_world(shot[1])
			camera.global_position = cam_eye
			camera.look_at(cam_look, Vector3.UP)
			camera.fov = 58.0
			hud.finish_driver_head = yard.driver_head_world()
		GameRules.Mode.LEAVING:
			Engine.time_scale = 1.0
			_update_departure(dt)

	if sun_disc_node.visible:
		sun_disc_node.global_position = camera.global_position + sun_disc_dir * 66.0
		hud.sun_world_pos = sun_disc_node.global_position

	_sync_hud_refs()
	hud.step(dt, ledger.pesos if ledger != null else 0, jeep_shell)

func _sync_hud_refs() -> void:
	hud.mode = mode
	hud.difficulty = difficulty
	hud.location = location
	hud.time_preset = time_preset
	hud.display_hour = display_hour
	hud.auto_steer = auto_steer
	hud.ledger = ledger
	hud.drive = drive
	hud.town = town
	hud.title_clock = title_clock
	hud.slowmo_enabled = slowmo_enabled
	hud.muted = sound.muted

func _step_sim(dt: float, steer_in: float, swing_in: float) -> void:
	if hitstop > 0.0:
		hitstop -= dt
		_follow_camera(dt, false)
		return
	var is_flick := drive.is_swinging() and drive.swing_time < FLICK_SLOWMO
	var want_sc := 1.0
	if slowmo_enabled:
		if town.is_slowmo():
			want_sc = DIAL_SLOWMO_SCALE
		elif is_flick:
			want_sc = FLICK_SCALE
	flick_scale += (want_sc - flick_scale) * (1.0 - exp(-dt * (16.0 if want_sc < flick_scale else 12.0)))
	var sc := flick_scale * time_scale
	var sdt := dt * sc
	run_clock += sdt
	if mode == GameRules.Mode.RUNNING:
		ledger.tick(dt)

	drive.steer = steer_in
	drive.swing = swing_in
	drive.step(sdt, road)
	if drive.scraped:
		cam_shake = minf(cam_shake + 0.35, 1.2)
		bounce_rate -= 1.5
		sound.play(&"scrape", 0.7)

	_stream_segments()
	var c := drive.center()
	if absf(c.x - ground_body.position.x) > 100.0 or absf(c.z - ground_body.position.z) > 100.0:
		ground_body.position = Vector3(c.x, 0.0, c.z)

	town.step(sdt, run_clock, camera.global_position, dt * time_scale)
	_react_happenings()
	_update_audio(dt)
	_place_jeepney(sdt)
	_follow_camera(dt, false)

func _react_happenings() -> void:
	for e in town.happenings:
		match e.kind:
			&"honk":
				sound.play(StringName(e.text) if e.text != "" else &"horn_beep", 0.55)
			&"call":
				sound.play(StringName(e.text), 0.65)
			&"gasp": sound.play(&"gasp", 0.8)
			&"oorah": sound.play(&"oorah", 0.85)
			&"dive":
				sound.play(&"dive", 0.7)
				if e.value > 0 and town.last_jumping != null and town.last_jumping.fare != null:
					hud.show_board_panel(town.last_jumping.look.role, town.last_jumping.fare.value, town.seats_taken() + 1)
			&"launch": sound.play(&"whoosh", 0.75)
			&"dial": sound.play(&"tick", 0.5)
			&"charge": hud.add_charge(absi(e.value))
			&"crash", &"smash", &"bonk":
				var heavy := e.value >= 2
				hitstop = maxf(hitstop, (0.064 if e.kind == &"crash" else 0.042) if heavy else (0.02 if e.kind == &"bonk" else 0.042))
				sound.play(&"crash_metal" if e.kind == &"crash" else (&"crash_wood" if e.kind == &"smash" else &"crash_plastic"), 0.95 if heavy else 0.85)
				if e.kind == &"smash": sound.play(&"splat", 0.6)
				hud.add_stamp(e.text, e.pos, GameHUD.C_RED, 48.0 if heavy else 40.0)
				cam_shake = minf(cam_shake + (0.92 if (heavy and e.kind == &"crash") else (0.65 if heavy else 0.5)), 1.45)
				bounce_rate -= (3.8 if (heavy and e.kind == &"crash") else (2.6 if heavy else 2.0))
				if heavy and drive != null:
					# Heavier Makati/BGC vehicle collision impact: noticeable slowdown & chassis jolt,
					# while never stopping the jeepney from continuing forward!
					drive.speed = maxf(drive.speed * (0.68 if e.kind == &"crash" else 0.82), Drive.MIN_SPEED)
					var push_dir := -1.0 if drive.lateral >= 0.0 else 1.0
					drive.slip_rate += push_dir * (2.6 if e.kind == &"crash" else 1.3)
			&"ouch":
				sound.play(&"thud", 0.8)
				if fmod(run_clock, 1.3) < 0.5: sound.play(&"aray", 0.75)
				hud.add_stamp(e.text, e.pos, GameHUD.C_YELLOW, 30.0)
				cam_shake = minf(cam_shake + 0.25, 1.2)
			&"board":
				sound.play(&"bayad", 0.8)
				hud.add_stamp(e.text, e.pos, GameHUD.C_GREEN, 30.0, 1.0)
			&"full":
				sound.play(&"puno", 0.85)
				hud.add_stamp(e.text, e.pos, GameHUD.C_RED, 44.0)
			&"para":
				sound.play(&"para", 0.85)
				hud.add_stamp(e.text, e.pos, GameHUD.C_RED, 40.0)
			&"splat", &"miss":
				sound.play(&"clang" if e.kind == &"miss" else &"splat", 0.8)
				if e.kind == &"miss": sound.play(&"fail", 0.6)
				hud.add_stamp(e.text, e.pos, GameHUD.C_CYAN, 36.0)
			&"perfect":
				sound.play(&"perfect", 0.85)
				hud.add_stamp("PERFECT!", e.pos, GameHUD.C_YELLOW, 48.0, 1.3)
			&"delivered":
				hud.add_stamp(("+₱%d" % e.value) if e.value > 0 else "LIBRE?!", e.pos, GameHUD.C_GREEN if e.value > 0 else GameHUD.C_RED, 38.0, 1.1)
			&"reply":
				var parts := e.text.split(":")
				var mood := int(parts[0]) as GameRules.ReplyMood
				var role := int(parts[1]) as GameRules.Role
				replies_count += 1
				hud.add_reply(GameRules.reply_line(mood, role, replies_count), e.value, mood)
				sound.play(GameRules.reply_voice(mood, role), 0.9)
			&"coins":
				var won := e.text == "win"
				hud.show_coin_panel(won, e.value)
				sound.play(&"kaching" if won else &"toink", 0.85)

func _update_audio(dt: float) -> void:
	var ratio := drive.speed / Drive.TOP_SPEED
	var lvl := clampf(time_scale * 1.5, 0.0, 1.0)
	sound.adjust_loop(&"engine", (0.36 + ratio * 0.14) * lvl, (0.85 + ratio * 0.25 + absf(drive.slip) * 0.15) * (0.6 + 0.4 * lvl))
	var sq := 0.48 if drive.drifting else (0.25 if absf(drive.slip) > 0.35 else 0.0)
	sound.adjust_loop(&"skid", sq * lvl, 0.9 + absf(drive.slip) * 0.3)
	if not ledger.is_finished():
		var prog := clampf(float(ledger.pesos) / float(maxf(float(ledger.goal), 1.0)), 0.0, 1.0)
		sound.set_music_tempo(1.0 + maxf(prog - 0.6, 0.0) * 0.5)
	barker_timer -= dt
	if barker_timer <= 0.0 and mode == GameRules.Mode.RUNNING:
		barker_timer = 9.0 + fmod(run_clock, 5.0)
		if not town.is_full():
			sound.play(&"barker", 0.5)

func _stream_segments() -> void:
	var floor_s := minf(drive.s, keep_from) if keep_from >= 0.0 else drive.s
	var behind := floor_s - BEHIND
	var first := int(floor(behind / StreetBuilder.SEG_LENGTH))
	var last := int(floor((drive.s + AHEAD) / StreetBuilder.SEG_LENGTH))
	road.grow(drive.s + AHEAD + StreetBuilder.SEG_LENGTH * 2.0)

	for idx in range(maxi(first, 0), last + 2):
		if not segments.has(idx):
			var seg := street.build(idx)
			segments[idx] = seg
			town.plan_segment(seg)
	for idx in range(maxi(first, 0), last + 1):
		if not populated.has(idx):
			populated[idx] = true
			town.populate(segments[idx])

	town.depopulate(behind)
	for idx in segments.keys():
		if idx < first:
			segments[idx].release()
			segments.erase(idx)
			populated.erase(idx)
	road.trim(floor_s - BEHIND - StreetBuilder.SEG_LENGTH * 2.0)

func _place_jeepney(dt: float) -> void:
	jeep_root.position = drive.center()
	jeep_root.rotation.y = drive.heading()
	bounce_rate += (-bounce * 140.0 - bounce_rate * 9.0) * dt
	bounce += bounce_rate * dt
	jeep_shell.position = Vector3(0.0, bounce, 0.0)
	jeep_shell.rotation = Vector3(-absf(drive.slip) * 0.04, 0.0, clampf(-drive.roll - drive.slip_rate * 0.012, -0.2, 0.2))
	if driver_actor != null:
		Characters.apply_named_pose(&"drive", run_clock, drive.steer, driver_actor.pose_quats)
		driver_actor.apply_pose()
	wheel_spin += (drive.speed / JeepneyModel.WHEEL_R) * dt
	for w in jeep_wheels:
		(w as Node3D).rotation.x = wheel_spin

# --- Cameras & Cutscenes ----------------------------------------------------

func direct_camera(eye: Vector3, target: Vector3, fov: float, weight: float) -> void:
	dir_active = true
	dir_eye = eye
	dir_target = target
	dir_fov = fov
	dir_weight = clampf(weight, 0.0, 1.0)

func release_direction() -> void:
	dir_active = false
	dir_weight = 0.0

func scrub(px: float, pz: float, heading: float, spd: float) -> void:
	drive.place(px, pz, heading, spd, road)
	drive.slip = 0.0
	drive.roll = 0.0
	_place_jeepney(0.0)
	_follow_camera(1.0 / 60.0, false)

func rewind_to(drive_st: Dictionary) -> void:
	drive.restore(drive_st)
	_place_jeepney(0.0)
	_follow_camera(1.0 / 60.0, true)

func _follow_camera(dt: float, snap: bool) -> void:
	var h := drive.travel + drive.slip * 0.35
	var back := Vector3(sin(h), 0, cos(h))
	var center := drive.center()
	var ahead := road.forward(drive.s + 14.0)
	var eye := center - back * EYE_BACK + Vector3(0, EYE_UP, 0)
	var proj := road.project(eye.x, eye.z, drive.s - 8.0)
	var lim := road.half_width(proj.x) + 1.2
	if absf(proj.y) > lim:
		eye -= road.left(proj.x) * (proj.y - clampf(proj.y, -lim, lim))
	var drop := (EYE_UP - AIM_UP) / EYE_BACK
	var look := center + (back * 0.55 + ahead * 0.45) * AIM_AHEAD + Vector3(0, AIM_UP - drop * AIM_AHEAD, 0)
	cam_eye = eye if snap else cam_eye.lerp(eye, 1.0 - exp(-dt * 7.0))
	cam_look = look if snap else cam_look.lerp(look, 1.0 - exp(-dt * 9.0))
	cam_shake = maxf(0.0, cam_shake - dt * 2.4)
	shake_phase += dt * 47.0
	var wob := Vector3(sin(shake_phase * 1.3), sin(shake_phase * 1.7 + 1.0), sin(shake_phase * 0.9 + 2.0)) * (cam_shake * 0.35)
	var straight := (1.0 - clampf(absf(drive.slip) / 0.7, 0.0, 1.0)) * (drive.speed / Drive.TOP_SPEED)
	cam_fov = lerpf(cam_fov, 62.0 + 8.0 * straight, 1.0 - exp(-dt * 2.0))
	var out_eye := cam_eye + wob
	var out_look := cam_look + wob * 0.5
	var out_fov := cam_fov
	if dir_active and dir_weight > 0.0:
		out_eye = out_eye.lerp(dir_eye, dir_weight)
		out_look = out_look.lerp(dir_target, dir_weight)
		out_fov = lerpf(out_fov, dir_fov, dir_weight)
	camera.fov = out_fov
	camera.global_position = out_eye
	camera.look_at(out_look, Vector3.UP)

func _update_title_camera() -> void:
	var t := title_clock
	var s0 := drive.s + 4.1 + sin(t * 0.2) * 0.5
	var hw := road.half_width(s0)
	var lat := clampf(drive.lateral - float(title_drift_side) * 2.3 + sin(t * 0.15) * 0.7, -hw + 0.8, hw - 0.8)
	var eye := road.point(s0, lat, 2.1)
	var center := drive.center() + Vector3(0, 1.3, 0)
	var target := center - road.left(drive.s) * (0.9 * float(title_drift_side)) - drive.forward() * 0.8
	cam_eye = eye
	cam_look = target
	camera.fov = 66.0
	camera.global_position = eye
	camera.look_at(target, Vector3.UP)

func _update_intro_camera(k: float) -> void:
	var eye := intro_start_eye.lerp(cam_eye, k) + Vector3(0, sin(k * PI) * 3.0, 0)
	var look := intro_start_look.lerp(cam_look, k)
	camera.fov = lerpf(66.0, 64.0, k)
	camera.global_position = eye
	camera.look_at(look, Vector3.UP)

func _update_tutorial(dt: float) -> void:
	if tutorial == null:
		_begin_player_control()
		return
	tutorial.update(dt)
	if tutorial.is_done():
		_begin_player_control()
		return
	if not tutorial.is_rewinding():
		if time_scale >= Tutorial.FROZEN:
			var inp := tutorial.inputs()
			_step_sim(dt, inp.x, inp.y)
			tutorial.observe(town.happenings)
		else:
			_follow_camera(dt, false)
			sound.adjust_loop(&"engine", 0.0)
			sound.adjust_loop(&"skid", 0.0)
	else:
		sound.adjust_loop(&"engine", 0.0)
		sound.adjust_loop(&"skid", 0.0)
	var st := tutorial.hud_state()
	hud.tutorial_card = st["card"]
	hud.tutorial_rewinding = bool(st["rewinding"])
	hud.tutorial_rewind_at = float(st["rewind_at"])
	hud.tutorial_slate = float(st["slate"])
	hud.tutorial_takes = int(st["takes"])

func _resample_path(raw: Array[Vector3], step: float = 0.35) -> Dictionary:
	var pts: Array[Vector3] = [raw[0]]
	var carry := 0.0
	for i in range(raw.size() - 1):
		var a := raw[i]
		var b := raw[i + 1]
		var span := Vector2(b.x - a.x, b.z - a.z).length()
		if span < 1e-5:
			continue
		var at := step - carry
		while at <= span:
			pts.append(a.lerp(b, at / span))
			at += step
		carry = span - (at - step)
	var last := raw[raw.size() - 1]
	if Vector2(last.x - pts[pts.size() - 1].x, last.z - pts[pts.size() - 1].z).length() > 0.02:
		pts.append(last)
	var lens := PackedFloat32Array([0.0])
	for i in range(pts.size() - 1):
		var a := pts[i]
		var b := pts[i + 1]
		lens.append(lens[lens.size() - 1] + Vector2(b.x - a.x, b.z - a.z).length())
	return {"pts": pts, "lens": lens}

func _sample_curve(pts: Array[Vector3], lens: PackedFloat32Array, dist: float, wheelbase: float = 4.2) -> Dictionary:
	var pt_at := func(d: float) -> Vector3:
		if d <= 0.0:
			var dir := pts[1] - pts[0]
			dir.y = 0.0
			return pts[0] + dir.normalized() * d
		var total := lens[lens.size() - 1]
		if d >= total:
			var dir := pts[pts.size() - 1] - pts[pts.size() - 2]
			dir.y = 0.0
			return pts[pts.size() - 1] + dir.normalized() * (d - total)
		var lo := 1
		var hi := lens.size() - 1
		while lo < hi:
			var mid := (lo + hi) >> 1
			if lens[mid] < d:
				lo = mid + 1
			else:
				hi = mid
		var span := maxf(lens[lo] - lens[lo - 1], 1e-6)
		return pts[lo - 1].lerp(pts[lo], clampf((d - lens[lo - 1]) / span, 0.0, 1.0))
	var f: Vector3 = pt_at.call(dist)
	var r: Vector3 = pt_at.call(dist - wheelbase)
	return {"front": f, "heading": atan2(f.x - r.x, f.z - r.z)}

func _cubic_bezier(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var u := 1.0 - t
	return p0 * (u * u * u) + p1 * (3.0 * u * u * t) + p2 * (3.0 * u * t * t) + p3 * (t * t * t)

func _build_outro_entry_path() -> void:
	# Stay on the RIGHT (correct) side of the road all the way until approaching the far end of the
	# completion zone (x ~ +5.0m), then make a uniform constant-radius 90° left turn (R = 8.0m) across
	# the road, glide straight through the open gate at x = +12.98m (4m inside the right gatepost!),
	# and complete a matching constant-radius 120° arc (R = 8.0m) into DriverYard.PARK at PARK_YAW!
	var hw := road.home_width() * 0.5
	var near_lat := -clampf(hw * 0.45, 2.2, 3.6)
	var road_z := (hw + Road.SIDEWALK + 0.4 + DriverYard.FRONT) - near_lat
	var radius := 8.0
	var c2x := DriverYard.PARK.x + radius * cos(DriverYard.PARK_YAW)
	var c2z := DriverYard.PARK.z - radius * sin(DriverYard.PARK_YAW)
	var x_gate := c2x + radius
	var z1 := road_z - radius
	var z2 := c2z

	outro_arc_radius = radius
	outro_arc_center = Vector2(x_gate - radius, z1)
	outro_arc_center2 = Vector2(c2x, c2z)
	outro_gate_x = x_gate
	outro_z1 = z1
	outro_arc1_len = radius * (PI * 0.5)
	outro_cross_len = maxf(z1 - z2, 0.0)
	var arc2_len := radius * ((TAU + DriverYard.PARK_YAW) - PI)
	outro_arc_len = outro_arc1_len + outro_cross_len + arc2_len

	# Road approach for the jeepney CENTER, staying on the right side (lat = near_lat) up to x0 = c1.x
	var start_c := drive.center()
	var start_proj := road.project(start_c.x, start_c.z, drive.s)
	var start_s := start_proj.x
	var start_lat := start_proj.y
	var x0 := outro_arc_center.x
	var turn_start_s := home_s + StreetBuilder.YARD_S + x0
	var align_end_s := maxf(turn_start_s - 12.0, start_s + 1.0)

	var raw: Array[Vector3] = []
	var s := start_s
	while s < turn_start_s - 0.5:
		var k := clampf((s - start_s) / maxf(align_end_s - start_s, 1.0), 0.0, 1.0)
		var lat := lerpf(start_lat, near_lat, Characters.smooth(k))
		raw.append(road.point(s, lat))
		s += 1.0
	raw.append(yard.to_world(Vector3(x0, 0.0, road_z)))

	var res := _resample_path(raw, 0.25)
	outro_path = res["pts"]
	outro_lengths = res["lens"]
	outro_turn_dist = outro_lengths[outro_lengths.size() - 1]

func _sample_outro_pose(dist: float) -> Dictionary:
	if dist <= outro_turn_dist:
		var samp := _sample_curve(outro_path, outro_lengths, dist, 1.0)
		var c: Vector3 = samp["front"]
		var h: float = float(samp["heading"])
		return {"front": c + Vector3(sin(h), 0.0, cos(h)) * Drive.TO_CENTER, "heading": h}
	var d := clampf(dist - outro_turn_dist, 0.0, outro_arc_len)
	var c_local: Vector3
	var phi: float
	if d <= outro_arc1_len:
		phi = PI * 0.5 + d / outro_arc_radius
		c_local = Vector3(
			outro_arc_center.x - outro_arc_radius * cos(phi),
			0.0,
			outro_arc_center.y + outro_arc_radius * sin(phi)
		)
	elif d <= outro_arc1_len + outro_cross_len:
		var dc := d - outro_arc1_len
		phi = PI
		c_local = Vector3(outro_gate_x, 0.0, outro_z1 - dc)
	else:
		var d2 := d - outro_arc1_len - outro_cross_len
		phi = PI + d2 / outro_arc_radius
		c_local = Vector3(
			outro_arc_center2.x - outro_arc_radius * cos(phi),
			0.0,
			outro_arc_center2.y + outro_arc_radius * sin(phi)
		)
	var h := yard.yaw + phi
	var f := yard.to_world(c_local) + Vector3(sin(h), 0.0, cos(h)) * Drive.TO_CENTER
	return {"front": f, "heading": h}

func _update_outro(dt: float) -> void:
	outro_time += dt
	hud.outro_time = outro_time
	if outro_time >= 0.2 and outro_time - dt < 0.2:
		sound.play(&"baba", 1.0)
	if outro_time > 0.5:
		var due := int((outro_time - 0.5) / 0.16) + 1
		while not outro_riders.is_empty() and outro_hopped < due:
			var p: Town.Person = outro_riders.pop_front()
			if p.state in [&"seated", &"board"]:
				town.hop_out(p)
			outro_hopped += 1

	yard.update(dt)
	var total_len := outro_turn_dist + outro_arc_len
	var shot0 := DriverYard.finish_shot(0.0)
	var final_eye := yard.to_world(shot0[0])
	var final_tgt := yard.to_world(shot0[1])

	if not outro_parked:
		var rem := maxf(total_len - outro_travelled, 0.0)
		var to_turn := maxf(outro_turn_dist - outro_travelled, 0.0)
		var wanted: float
		if to_turn > 0.0:
			var slow_k := clampf(1.0 - to_turn / 34.0, 0.0, 1.0)
			wanted = lerpf(17.5, 6.8, Characters.smooth(slow_k))
		else:
			var brake_v := sqrt(2.0 * 2.2 * rem)
			wanted = minf(6.8, maxf(brake_v, 0.85 if rem > 0.04 else 0.0))
		outro_v += clampf(wanted - outro_v, -5.0 * dt, 3.0 * dt)
		outro_travelled = minf(outro_travelled + outro_v * dt, total_len)

		var samp := _sample_outro_pose(outro_travelled)
		var f: Vector3 = samp["front"]
		drive.place(f.x, f.z, float(samp["heading"]), outro_v, road)
		if outro_travelled >= outro_turn_dist:
			drive.slip = 0.0
		_stream_segments()
		var c := drive.center()
		if absf(c.x - ground_body.position.x) > 100.0 or absf(c.z - ground_body.position.z) > 100.0:
			ground_body.position = Vector3(c.x, 0.0, c.z)
		town.step(dt, run_clock, camera.global_position)
		run_clock += dt
		_place_jeepney(dt)
		_update_audio(dt)
		hud.outro_driver_head = drive.center() + Vector3(0, 2.0, 0)

		# Relaxed, non-aggressive camera: gently follows along the road, then smoothly
		# glides across the open gate into the final Finish framing pointed at the driver!
		var cam_start := maxf(outro_turn_dist - 14.0, 0.0)
		if outro_travelled < cam_start:
			var road_fwd := road.forward(drive.s)
			var follow_eye := c - road_fwd * 9.5 + Vector3(0.0, 5.4, 0.0)
			var follow_look := c + road_fwd * 3.5 + Vector3(0.0, 1.5, 0.0)
			cam_eye = cam_eye.lerp(follow_eye, 1.0 - exp(-dt * 2.8))
			cam_look = cam_look.lerp(follow_look, 1.0 - exp(-dt * 3.8))
			cam_fov = lerpf(cam_fov, 61.0, 1.0 - exp(-dt * 2.5))
		else:
			if not outro_cam_started:
				outro_cam_started = true
				outro_cam_from_eye = cam_eye
				outro_cam_from_look = cam_look
			var u := clampf((outro_travelled - cam_start) / maxf(total_len - cam_start, 1.0), 0.0, 1.0)
			var k := Characters.smooth(u)
			var mid_eye := yard.to_world(Vector3(-2.0, 3.0, 11.4))
			var p01 := outro_cam_from_eye.lerp(mid_eye, k)
			var p12 := mid_eye.lerp(final_eye, k)
			var want_eye := p01.lerp(p12, k)
			var jeep_focus := c + Vector3(0.0, 1.45, 0.0)
			var track_look := outro_cam_from_look.lerp(jeep_focus, Characters.smooth(minf(u * 2.0, 1.0)))
			var want_look := track_look.lerp(final_tgt, Characters.smooth(clampf((u - 0.25) / 0.75, 0.0, 1.0)))
			cam_eye = cam_eye.lerp(want_eye, 1.0 - exp(-dt * 4.5))
			cam_look = cam_look.lerp(want_look, 1.0 - exp(-dt * 4.8))
			cam_fov = lerpf(cam_fov, lerpf(61.0, 58.0, k), 1.0 - exp(-dt * 3.5))

		camera.global_position = cam_eye
		camera.look_at(cam_look, Vector3.UP)
		camera.fov = cam_fov

		# Begin rising the sun over the left rooftop during the final curve into PARK,
		# reaching full warm-white BEFORE the jeepney comes to a full stop!
		var rem_after := maxf(total_len - outro_travelled, 0.0)
		if rem_after < 16.0:
			var rise := Characters.smooth(clampf((16.0 - rem_after) / 15.2, 0.0, 1.0))
			var glare := Characters.smooth((rise - 0.18) / 0.72)
			_blend_mood(&"street", &"noon", rise, yard.finish_sun_dir(rise), glare)
			var flare_u := clampf((6.2 - rem_after) / 5.6, 0.0, 1.0)
			hud.outro_flare = Characters.smooth(flare_u)
			var eng_fade := clampf(rem_after / 6.2, 0.0, 1.0)
			sound.adjust_loop(&"engine", 0.36 * eng_fade, 0.84)
			sound.adjust_loop(&"skid", 0.0)
			sound.adjust_loop(&"crowd", 0.26 * eng_fade)
		else:
			hud.outro_flare = 0.0

		if outro_travelled >= total_len - 0.02:
			# The instant it stops (already fully faded to warm-white), immediately
			# reveal the napping driver, chair, table, bottle, glass & rooster and fade back in!
			outro_parked = true
			outro_arc_time = 0.0
			outro_swapped = true
			outro_v = 0.0
			hud.outro_flare = 1.0
			var park_h := yard.yaw + DriverYard.PARK_YAW
			var park_f := yard.to_world(DriverYard.PARK) + Vector3(sin(park_h), 0.0, cos(park_h)) * Drive.TO_CENTER
			drive.place(park_f.x, park_f.z, park_h, 0.0, road)
			drive.slip = 0.0
			drive.roll = 0.0
			jeep_root.position = yard.to_world(DriverYard.PARK)
			jeep_root.rotation.y = park_h
			jeep_shell.position = Vector3.ZERO
			jeep_shell.rotation = Vector3.ZERO
			cam_eye = final_eye
			cam_look = final_tgt
			cam_fov = 58.0
			camera.global_position = cam_eye
			camera.look_at(cam_look, Vector3.UP)
			camera.fov = cam_fov
			_blend_mood(&"street", &"noon", 1.0, yard.finish_sun_dir(1.0), 1.0)
			sound.stop_loop(&"engine")
			sound.stop_loop(&"skid")
			sound.stop_loop(&"crowd")
			sound.start_loop(&"cicadas", 0.55)
			sound.start_loop(&"snore", 0.65)
			if driver_actor != null:
				driver_actor.release()
				driver_actor = null
			yard.set_nap_scene_visible(true)
			hud.finish_driver_head = yard.driver_head_world()
		return

	# Already swapped at full white the instant the jeepney stopped -> immediately fade back in!
	const FADE_IN_HOLD := 0.06
	const FADE_IN_DUR := 0.74
	outro_arc_time += dt
	cam_eye = final_eye
	cam_look = final_tgt
	cam_fov = 58.0
	camera.global_position = cam_eye
	camera.look_at(cam_look, Vector3.UP)
	camera.fov = cam_fov
	_blend_mood(&"street", &"noon", 1.0, yard.finish_sun_dir(1.0), 1.0)

	if outro_arc_time < FADE_IN_HOLD:
		hud.outro_flare = 1.0
	else:
		hud.outro_flare = 1.0 - Characters.smooth((outro_arc_time - FADE_IN_HOLD) / (FADE_IN_DUR - FADE_IN_HOLD))

	hud.finish_driver_head = yard.driver_head_world()

	if outro_arc_time >= FADE_IN_DUR:
		hud.outro_flare = 0.0
		mode = GameRules.Mode.FINISH
		hud.finish_time = 0.0

# --- Departure: reverse sun whiteout -> nap props vanish -> jeepney pulls out ---

const DEP_CRAWL := 6.5
const DEP_CRUISE := 18.5
const DEP_ACCEL := 4.8

func _begin_departure(to_title: bool) -> void:
	dep_to_title = to_title
	dep_flash_time = 0.0
	dep_swapped = false
	dep_driving = false
	dep_time = 0.0
	dep_released = false
	dep_travelled = 0.0
	dep_v = 0.0
	dep_drift_steps = -1
	dep_swing_t = 0.0
	dep_from_eye = cam_eye
	dep_from_target = cam_look

	sound.play(&"pop", 0.5)
	hud.outro_flare = 0.0
	mode = GameRules.Mode.LEAVING
	mode_clock = 0.0
	hud.leaving_time = 0.0

func _swap_yard_for_departure() -> void:
	sound.stop_loop(&"cicadas")
	sound.stop_loop(&"snore")
	yard.set_nap_scene_visible(false)
	if driver_actor == null:
		driver_actor = Characters.RiggedActor.new(driver_look, jeep_shell, Vector3(0.42, 1.24 - 0.86 * driver_look.height, 0.95), 0.0, -10, false)
	town.clear_riders()
	town.dismiss_hailers()
	town.manoeuvring = true
	town.scripted = dep_to_title
	town.clear_lot(home_s - 35.0, home_s + StreetBuilder.YARD_S + 120.0, StreetBuilder.YARD_SIDE)
	if dep_to_title:
		title_drift_side = 1 if (randi() & 1) == 0 else -1
		town.stage_title_crash(home_s + StreetBuilder.YARD_S + 72.0, title_drift_side)
		sound.play_music(&"title")
	else:
		sound.play_music(&"main")
		sound.set_music_tempo(1.0)
	_start_run_loops()

	_build_departure_path()
	var park_h := yard.yaw + DriverYard.PARK_YAW
	var park_f := yard.to_world(DriverYard.PARK) + Vector3(sin(park_h), 0.0, cos(park_h)) * Drive.TO_CENTER
	drive.place(park_f.x, park_f.z, park_h, 0.0, road)
	drive.slip = 0.0
	drive.roll = 0.0
	_place_jeepney(0.0)
	_stream_segments()

func _build_departure_path() -> void:
	# Wide, smooth 2-segment pull-out from DriverYard.PARK starting tangent to PARK_YAW
	# (zero heading snap!), sweeping out the open gate onto the road lane!
	var park_fwd := Vector3(sin(DriverYard.PARK_YAW), 0.0, cos(DriverYard.PARK_YAW))
	var park_local_f := DriverYard.PARK + park_fwd * Drive.TO_CENTER
	var d0 := yard.to_world(park_local_f)
	var d1 := yard.to_world(park_local_f + park_fwd * 4.5)
	var d2 := yard.to_world(Vector3(-5.5, 0.0, 6.5))
	var d3 := yard.to_world(Vector3(-2.0, 0.0, 11.2))

	var merge_lat := -2.4 if GameRules.location_oncoming(location) else 1.8
	var merge_s := home_s + StreetBuilder.YARD_S + 18.0
	var e0 := d3
	var e1 := yard.to_world(Vector3(1.5, 0.0, 15.9))
	var e2 := yard.to_world(Vector3(9.0, 0.0, 13.0))
	var e3 := road.point(merge_s, merge_lat)

	var raw: Array[Vector3] = [d0]
	for i in range(1, 25):
		raw.append(_cubic_bezier(d0, d1, d2, d3, float(i) / 24.0))
	for i in range(1, 25):
		raw.append(_cubic_bezier(e0, e1, e2, e3, float(i) / 24.0))
	var turn_res := _resample_path(raw, 0.25)
	dep_turned = turn_res["lens"][turn_res["lens"].size() - 1]

	# Continue straight down the road lane
	var s := merge_s + 1.0
	while s <= merge_s + 26.0:
		raw.append(road.point(s, merge_lat))
		s += 1.0
	var full := _resample_path(raw, 0.25)
	dep_path = full["pts"]
	dep_lengths = full["lens"]

func _title_camera_pose() -> Dictionary:
	var s0 := drive.s + 4.1
	var hw := road.half_width(s0)
	var lat := clampf(drive.lateral - float(title_drift_side) * 2.3, -hw + 0.8, hw - 0.8)
	var eye := road.point(s0, lat, 2.1)
	var center := drive.center() + Vector3(0, 1.3, 0)
	var target := center - road.left(drive.s) * (0.9 * float(title_drift_side)) - drive.forward() * 0.8
	return {"eye": eye, "target": target}

func _update_departure(dt: float) -> void:
	dep_flash_time += dt
	hud.leaving_time = dep_flash_time
	yard.update(dt)

	# Reverse sun whiteout: flash to white -> nap props/driver/chicken vanish ->
	# sun drops behind the left rooftop -> fade back out -> jeepney drives away!
	const FLASH_IN := 0.48
	const FLASH_HOLD := 0.62
	const FLASH_OUT := 1.18
	if dep_flash_time <= FLASH_OUT + 0.05:
		var rise := 1.0 - Characters.smooth(clampf(dep_flash_time / FLASH_OUT, 0.0, 1.0))
		var glare := Characters.smooth((rise - 0.20) / 0.75)
		var sun_v := yard.finish_sun_dir(rise) if dep_flash_time < FLASH_OUT else Vector3.ZERO
		_blend_mood(&"noon", &"street", 1.0 - rise, sun_v, glare if sun_v != Vector3.ZERO else 0.0)

		if dep_flash_time < FLASH_IN:
			hud.outro_flare = Characters.smooth(dep_flash_time / FLASH_IN)
		elif dep_flash_time < FLASH_HOLD:
			hud.outro_flare = 1.0
			if not dep_swapped:
				dep_swapped = true
				_swap_yard_for_departure()
		elif dep_flash_time < FLASH_OUT:
			hud.outro_flare = 1.0 - Characters.smooth((dep_flash_time - FLASH_HOLD) / (FLASH_OUT - FLASH_HOLD))
		else:
			hud.outro_flare = 0.0
	else:
		hud.outro_flare = 0.0

	if not dep_driving:
		camera.global_position = cam_eye
		camera.look_at(cam_look, Vector3.UP)
		camera.fov = 58.0
		if dep_flash_time >= 0.96 and dep_swapped:
			dep_driving = true
			dep_time = 0.0
			dep_from_eye = cam_eye
			dep_from_target = cam_look
		return

	dep_time += dt
	var total_len := dep_lengths[dep_lengths.size() - 1]
	if not dep_released:
		var wanted := DEP_CRAWL if dep_travelled < dep_turned * 0.7 else DEP_CRUISE
		dep_v += clampf(wanted - dep_v, -4.0 * dt, DEP_ACCEL * dt)
		dep_travelled = minf(dep_travelled + dep_v * dt, total_len)

		var samp := _sample_curve(dep_path, dep_lengths, dep_travelled)
		var f: Vector3 = samp["front"]
		drive.place(f.x, f.z, float(samp["heading"]), dep_v, road)
		_stream_segments()
		var c := drive.center()
		if absf(c.x - ground_body.position.x) > 100.0 or absf(c.z - ground_body.position.z) > 100.0:
			ground_body.position = Vector3(c.x, 0.0, c.z)
		town.step(dt, run_clock, camera.global_position)
		run_clock += dt
		_place_jeepney(dt)
		_update_audio(dt)

		# Back away out through the open gate (spinning the opposite way, NEVER around
		# the back of the park!) so the camera smoothly backs into a follow position
		# behind the jeepney as it turns out onto the road!
		var h := drive.travel + drive.slip * 0.35
		var back := Vector3(sin(h), 0, cos(h))
		var chase_eye := drive.center() - back * EYE_BACK + Vector3(0, EYE_UP, 0)
		var chase_look := drive.center() + back * AIM_AHEAD + Vector3(0, 1.8, 0)
		var u := clampf(dep_travelled / maxf(dep_turned + 6.0, 1.0), 0.0, 1.0)
		var blend := Characters.smooth(u)
		var p_gate := yard.to_world(Vector3(-3.5, 3.0, 11.8))
		var p_road := yard.to_world(Vector3(-9.5, 5.2, 14.2))
		var back_eye := _cubic_bezier(dep_from_eye, p_gate, p_road, chase_eye, blend)
		var jeep_mid := drive.center() + Vector3(0.0, 1.4, 0.0)
		var track_look := dep_from_target.lerp(jeep_mid, Characters.smooth(minf(u * 2.2, 1.0)))
		var want_look := track_look.lerp(chase_look, Characters.smooth(clampf((u - 0.35) / 0.65, 0.0, 1.0)))
		cam_eye = cam_eye.lerp(back_eye if blend < 0.99 else chase_eye, 1.0 - exp(-dt * 4.8))
		cam_look = cam_look.lerp(want_look if blend < 0.99 else chase_look, 1.0 - exp(-dt * 5.5))
		camera.global_position = cam_eye
		camera.look_at(cam_look, Vector3.UP)
		camera.fov = lerpf(58.0, 62.0, blend)

		if dep_travelled >= dep_turned + 10.0:
			dep_released = true
			if not dep_to_title:
				_begin_player_control()
				return
		return

	# Bound for TITLE: follow the jeepney down to the crash spot in normal daytime sun,
	# then quickly swing around the front as it starts colliding with the obstacles!
	var inp := _autopilot()
	var crash_s := home_s + StreetBuilder.YARD_S + 72.0

	if dep_drift_steps < 0 and drive.s >= crash_s - 10.0:
		dep_drift_steps = 0
		dep_swing_t = 0.0
		dep_swing_from_eye = cam_eye
		dep_swing_from_look = cam_look

	if dep_drift_steps >= 0:
		dep_drift_steps += 1
		dep_swing_t += dt
		_step_sim(dt, inp.x, float(-title_drift_side))
		# Quick dramatic front-swing arc INSIDE the open street corridor (never clipping awnings!)
		var sw := Characters.smooth(dep_swing_t / 0.52)
		var tp := _title_camera_pose()
		var t_eye: Vector3 = tp["eye"]
		var t_look: Vector3 = tp["target"]
		var mid_s := drive.s + 0.5
		var hw_mid := road.half_width(mid_s)
		var swing_side := -float(title_drift_side)
		var mid_lat := clampf(drive.lateral + swing_side * 2.6, -hw_mid + 0.9, hw_mid - 0.9)
		var mid_eye := road.point(mid_s, mid_lat, 4.4)
		var e01 := dep_swing_from_eye.lerp(mid_eye, sw)
		var e12 := mid_eye.lerp(t_eye, sw)
		cam_eye = e01.lerp(e12, sw)
		var eproj := road.project(cam_eye.x, cam_eye.z, drive.s)
		var elim := road.half_width(eproj.x) - 0.75
		if absf(eproj.y) > elim:
			cam_eye -= road.left(eproj.x) * (eproj.y - clampf(eproj.y, -elim, elim))
		cam_look = dep_swing_from_look.lerp(t_look, sw)
		camera.global_position = cam_eye
		camera.look_at(cam_look, Vector3.UP)
		camera.fov = lerpf(62.0, 66.0, sw)
		if dep_drift_steps >= 32:
			_apply_mood(&"street", 0.0)
			title_hits = town.burst_title_tableau(drive.center(), 20.0)
			title_clock = 0.0
			mode = GameRules.Mode.TITLE
			mode_clock = 0.0
			hud.menu_idx = 0
			hud.title_hits = title_hits
			hud.title_clock = 0.0
			sound.stop_all_loops()
			return
	else:
		_step_sim(dt, inp.x, inp.y)

# --- Autopilot (for Intro, Tutorial, Title run-up) -------------------------

func _autopilot() -> Vector2:
	var target := 0.0
	var swing := 0.0
	var rear_s := drive.s - Drive.TO_REAR
	var hw := road.half_width(drive.s)
	var rear_reach := Drive.TO_REAR * sin(Drive.MAX_SLIP)
	var corner_reach := rear_reach + Drive.WIDTH * 0.5 * cos(Drive.MAX_SLIP)

	if town.dial != null:
		var side := town.dial_side
		swing = 0.0 if (town.dial.result() == GameRules.Dial.Result.PERFECT and town.dial.elapsed > 0.15) else float(-side)
		return Vector2(_steer_to(float(side) * (hw + 0.1 - corner_reach)), swing)

	for p in town.people:
		if p.state == &"hail" and p.s > rear_s - 2.0 and p.s < drive.s + 30.0 and p.fare != null:
			var side := 1.0 if p.lateral > 0.0 else -1.0
			target = p.lateral - side * ((Town.DIVE_NEAR + Town.DIVE_FAR) * 0.5 + rear_reach + pickup_offset)
			if absf(p.s - rear_s) < 7.0 and not town.is_full():
				swing = -side
			break
	for r in town.riders():
		if r.fare != null and r.fare.destination != null:
			var door := r.fare.destination
			if drive.s > door.s - Town.DROP_ZONE - 6.0 and drive.s < door.s:
				target = float(door.side) * (hw + 0.1 - corner_reach)
				if drive.s > door.s - Town.DROP_ZONE + 4.0:
					swing = float(-door.side)
	target = clampf(target, -hw + 1.3, hw - 1.3)
	return Vector2(_steer_to(target), swing)

func _steer_to(lat: float) -> float:
	var sample := road.at(drive.s + 6.0)
	var err := lat - drive.lateral
	var h_err := drive.travel - sample.heading
	var bend := 0.0 if drive.assist else (-sample.curvature * drive.speed / Drive.NO_ASSIST_STEER_RATE)
	return clampf(-err * 0.3 + h_err * 2.2 + bend, -1.0, 1.0)
