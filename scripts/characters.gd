class_name Characters
extends RefCounted

# Native Godot GPU-skinned GLB character system!
# Reuses the pre-baked GLB models from assets/characters/ with Godot's Skeleton3D,
# person.gdshader, hair.gdshader, ink_outline.gdshader, and instance uniforms so
# all characters sharing a GLB model batch efficiently on mobile Metal/Vulkan!

const SKINS := [0x8a5a3c, 0xa86f4c, 0xc48a62, 0x7a4c30, 0xd9a47c, 0x9c6844]
const HAIRS := [0x16110f, 0x221a16, 0x2e2420, 0x5a3a26, 0xb0aaa4]
const SHIRTS := [0xff3b5c, 0xffd23f, 0x3ec1ff, 0x2fd17a, 0xffffff, 0xff8a2a, 0xa36bff, 0x1a3c8c, 0xe8e0d0, 0x14a39a, 0xff6fb5]
const PANTS := [0x2b3a67, 0x3c3c44, 0x6b5a46, 0x1f2a3a, 0x8a7d6b, 0x203d2f, 0x4a2c2c]
const SHOES := [0x2a6fff, 0xff3355, 0x23c06a, 0x222222, 0xffffff, 0xffb020]

const BONE_NAMES := ["pelvis", "torso", "head", "arm_l", "forearm_l", "arm_r", "forearm_r", "thigh_l", "shin_l", "thigh_r", "shin_r"]
const PELVIS := 0
const TORSO := 1
const HEAD := 2
const ARM_L := 3
const FOREARM_L := 4
const ARM_R := 5
const FOREARM_R := 6
const THIGH_L := 7
const SHIN_L := 8
const THIGH_R := 9
const SHIN_R := 10
const BONE_COUNT := 11


class Look:
	var role: GameRules.Role
	var model_name: String
	var female: bool
	var skin: Color
	var hair: Color
	var shirt: Color
	var pants: Color
	var shoes: Color
	var accent: Color
	var height: float
	var girth: float
	var hair_style: String
	var shirt_style: String
	var pants_style: String
	var hat: String
	var prop: String

	func copy_with_hat(new_hat: String) -> Look:
		var l := Look.new()
		l.role = role; l.model_name = model_name; l.female = female
		l.skin = skin; l.hair = hair; l.shirt = shirt; l.pants = pants
		l.shoes = shoes; l.accent = accent; l.height = height; l.girth = girth
		l.hair_style = hair_style; l.shirt_style = shirt_style; l.pants_style = pants_style
		l.hat = new_hat; l.prop = prop
		return l

	static func local(dice: Dice) -> Look:
		var l := Look.new()
		l.role = GameRules.Role.LOCAL
		l.female = dice.chance(0.5)
		var idx := dice.geti(5)
		l.model_name = ("crowd_f%d" if l.female else "crowd_m%d") % idx
		l.skin = Dice.hex_color(dice.pick(SKINS))
		l.hair = Dice.hex_color(0xb8b2aa if dice.next_float() > 0.85 else dice.pick(HAIRS))
		l.shirt = Dice.hex_color(dice.pick(SHIRTS))
		l.pants = Dice.hex_color(dice.pick(PANTS))
		l.shoes = Dice.hex_color(dice.pick(SHOES))
		l.accent = Dice.hex_color(dice.pick(SHIRTS))
		l.height = dice.rangef(0.90, 1.06)
		l.girth = dice.rangef(0.90, 1.15)
		l.hair_style = dice.pick(["hair_long", "hair_bun", "hair_bob", "hair_ponytail"]) if l.female else dice.pick(["hair_short", "hair_buzz", "hair_spiky"])
		l.shirt_style = dice.pick(["top_tee", "top_polo", "top_jersey", "top_sando"])
		l.pants_style = dice.pick(["bottom_skirt", "bottom_jeans", "bottom_shorts"]) if l.female else dice.pick(["bottom_jeans", "bottom_shorts"])
		l.hat = dice.pick(["", "", "", "", "hat_cap", "hat_salakot"])
		l.prop = dice.pick(["", "", "", "prop_bag", "prop_umbrella"])
		return l

	static func special(role: GameRules.Role, dice: Dice) -> Look:
		var l := Look.new()
		l.role = role
		match role:
			GameRules.Role.HUSBAND:
				l.model_name = "husband"; l.female = false
				l.skin = Dice.hex_color(0xf0a890); l.hair = Dice.hex_color(0xd8cfc0)
				l.shirt = Dice.hex_color(0x2ec4b6); l.pants = Dice.hex_color(0xc8b68a)
				l.shoes = Dice.hex_color(0xffffff); l.accent = Dice.hex_color(0xff5d8f)
				l.height = 1.08; l.girth = 1.12
				l.hair_style = "hair_bald"; l.shirt_style = "top_floral"; l.pants_style = "bottom_cargo"; l.hat = ""; l.prop = ""
			GameRules.Role.WIFE:
				l.model_name = "female_slim"; l.female = true
				l.skin = Dice.hex_color(0xb07850); l.hair = Dice.hex_color(0x140f0c)
				l.shirt = Dice.hex_color(0xff4fa3); l.pants = Dice.hex_color(0xffffff)
				l.shoes = Dice.hex_color(0xffd23f); l.accent = Dice.hex_color(0xffd23f)
				l.height = 0.94; l.girth = 0.96
				l.hair_style = "hair_long"; l.shirt_style = "top_blouse"; l.pants_style = "bottom_jeans"; l.hat = ""; l.prop = "prop_umbrella"
			GameRules.Role.BACKPACKER:
				l.model_name = "male_slim"; l.female = false
				l.skin = Dice.hex_color(0xf2c4a8); l.hair = Dice.hex_color(0x8a6a3a)
				l.shirt = Dice.hex_color(0xe9dcc0); l.pants = Dice.hex_color(0x6a3fb5)
				l.shoes = Dice.hex_color(0x7a5a3a); l.accent = Dice.hex_color(0x2fd17a)
				l.height = 1.06; l.girth = 0.96
				l.hair_style = "hair_messy"; l.shirt_style = "top_linen"; l.pants_style = "bottom_elephant"; l.hat = ""; l.prop = "prop_backpack"
			GameRules.Role.FREE_SPIRIT:
				l.model_name = "female_slim"; l.female = true
				l.skin = Dice.hex_color(0xf5d0b5); l.hair = Dice.hex_color(0x9a6a3a)
				l.shirt = Dice.hex_color(0x6b7a4a); l.pants = Dice.hex_color(0x5a4a6a)
				l.shoes = Dice.hex_color(0x4a3a2a); l.accent = Dice.hex_color(0xd16b2a)
				l.height = 1.0; l.girth = 0.95
				l.hair_style = "hair_dreads"; l.shirt_style = "top_layers"; l.pants_style = "bottom_skirt"; l.hat = ""; l.prop = "prop_hammock"
			GameRules.Role.VETERAN:
				l.model_name = "male_heavy"; l.female = false
				l.skin = Dice.hex_color(0xf0b89a); l.hair = Dice.hex_color(0xc8c0b8)
				l.shirt = Dice.hex_color(0x55603a); l.pants = Dice.hex_color(0xc4b48c)
				l.shoes = Dice.hex_color(0x3a2a1a); l.accent = Dice.hex_color(0x1a2a4a)
				l.height = 1.05; l.girth = 1.08
				l.hair_style = "hair_buzz"; l.shirt_style = "top_polo"; l.pants_style = "bottom_cargo"; l.hat = "hat_cap"; l.prop = ""
			GameRules.Role.DRIVER:
				l.model_name = "driver"; l.female = false
				l.skin = Dice.hex_color(0x8a5a3c); l.hair = Dice.hex_color(0x16110f)
				l.shirt = Dice.hex_color(0xf4f0e6); l.pants = Dice.hex_color(0x3a3a44)
				l.shoes = Dice.hex_color(0x2a6fff); l.accent = Dice.hex_color(0xe3262f)
				l.height = 0.98; l.girth = 1.02
				l.hair_style = "hair_buzz"; l.shirt_style = "top_rolled"; l.pants_style = "bottom_shorts"; l.hat = "hat_cap"; l.prop = "acc_towel"
			_:
				return local(dice)
		return l


static var _scenes := {}
static var _mat_cache := {}
static var _person_shader: Shader = null
static var _hair_shader: Shader = null
static var _ink_mat: ShaderMaterial = null
static var _strands_tex: Texture2D = null
static var _cur_ambient := Color(0.541, 0.522, 0.565, 1.0)
static var _cur_fill_col := Color(0.624, 0.784, 1.0, 1.0)
static var _cur_fill_pow: float = 0.18

static func set_lighting_mood(amb: Color, fill_col: Color, fill_pow: float) -> void:
	_cur_ambient = amb
	_cur_fill_col = fill_col
	_cur_fill_pow = fill_pow
	for m in _mat_cache.values():
		var sm := m as ShaderMaterial
		if sm != null:
			sm.set_shader_parameter("ambient_color", amb)
			sm.set_shader_parameter("fill_color", fill_col)
			sm.set_shader_parameter("fill_power", fill_pow)

static func clear_caches() -> void:
	_scenes.clear()
	_mat_cache.clear()
	_person_shader = null
	_hair_shader = null
	_ink_mat = null
	_strands_tex = null

static func _ensure_shaders() -> void:
	if _person_shader != null:
		return
	_person_shader = load("res://shaders/person.gdshader")
	_hair_shader = load("res://shaders/hair.gdshader")
	_ink_mat = ShaderMaterial.new()
	_ink_mat.shader = load("res://shaders/ink_outline.gdshader")
	_ink_mat.set_shader_parameter("ink_pixels", 2.2)
	_ink_mat.set_shader_parameter("ink_distance", 24.0)
	if ResourceLoader.exists("res://assets/characters/hair_strands.png"):
		_strands_tex = load("res://assets/characters/hair_strands.png")

static func _get_material(model_name: String, mat_name: String, detail_tex: Texture2D, no_ink: bool, look: Look) -> ShaderMaterial:
	_ensure_shaders()
	if mat_name == "hair_card":
		var hkey := "hc|%06x" % (look.hair.to_rgba32() >> 8)
		if _mat_cache.has(hkey):
			return _mat_cache[hkey]
		var hm := ShaderMaterial.new()
		hm.shader = _hair_shader
		hm.set_shader_parameter("ambient_color", _cur_ambient)
		hm.set_shader_parameter("fill_color", _cur_fill_col)
		hm.set_shader_parameter("fill_power", _cur_fill_pow)
		hm.set_shader_parameter("hair_color", look.hair)
		if _strands_tex:
			hm.set_shader_parameter("strands_tex", _strands_tex)
			hm.set_shader_parameter("tex_height", float(_strands_tex.get_height()))
		_mat_cache[hkey] = hm
		return hm

	var slot := 6
	var fin := Dice.Finish.CLOTH
	var fixed := Color.WHITE
	var skip_ink := no_ink
	match mat_name:
		"skin": slot = 0; fixed = look.skin; fin = Dice.Finish.SKIN
		"shirt", "shirt2": slot = 1; fixed = look.shirt; fin = Dice.Finish.CLOTH
		"pants": slot = 2; fixed = look.pants; fin = Dice.Finish.CLOTH
		"shoes": slot = 3; fixed = look.shoes; fin = Dice.Finish.PLASTIC
		"hair": slot = 4; fixed = look.hair; fin = Dice.Finish.HAIR
		"accent": slot = 5; fixed = look.accent; fin = Dice.Finish.CLOTH
		"eyes_white": slot = 6; fixed = Dice.hex_color(0xf4f2ee); fin = Dice.Finish.PLASTIC; skip_ink = true
		"eyes_dark": slot = 6; fixed = Dice.hex_color(0x161214); fin = Dice.Finish.PLASTIC; skip_ink = true
		"iris": slot = 6; fixed = Dice.hex_color(0x3a2418); fin = Dice.Finish.PLASTIC; skip_ink = true
		"mouth": slot = 6; fixed = Dice.hex_color(0x8a3a3a); fin = Dice.Finish.SKIN; skip_ink = true
		_:
			if mat_name.begins_with("fixed_"):
				var parts := mat_name.split("_")
				if parts.size() >= 2:
					fixed = Dice.hex_color(("0x" + parts[1]).hex_to_int())
				if parts.size() >= 3:
					match parts[2]:
						"metal": fin = Dice.Finish.METAL
						"chrome": fin = Dice.Finish.CHROME
						"plastic": fin = Dice.Finish.PLASTIC
						"wood": fin = Dice.Finish.WOOD
						"glass": fin = Dice.Finish.GLASS
						_: fin = Dice.Finish.CLOTH

	var key := "%s|%s|%s|%06x" % [model_name, mat_name, "ni" if skip_ink else "ik", fixed.to_rgba32() >> 8]
	if _mat_cache.has(key):
		return _mat_cache[key]

	var m := ShaderMaterial.new()
	m.shader = _person_shader
	m.set_shader_parameter("ambient_color", _cur_ambient)
	m.set_shader_parameter("fill_color", _cur_fill_col)
	m.set_shader_parameter("fill_power", _cur_fill_pow)
	if detail_tex:
		m.set_shader_parameter("detail_tex", detail_tex)
		m.set_shader_parameter("atlas_width", float(detail_tex.get_width()))
	m.set_shader_parameter("color_slot", slot)
	m.set_shader_parameter("finish_code", fin)
	m.set_shader_parameter("fixed_color", fixed)
	if not skip_ink:
		m.next_pass = _ink_mat
	_mat_cache[key] = m
	return m


class RiggedActor:
	var root: Node3D
	var model_root: Node3D
	var skel: Skeleton3D = null
	var bone_ids: PackedInt32Array
	var rest_rots: Array[Quaternion] = []
	var body_node: PhysicsBody3D = null
	var ragdoll_body: RigidBody3D = null
	var look: Look
	var pos: Vector3
	var yaw: float
	var pitch: float = 0.0
	var velocity := Vector3.ZERO
	var intact: bool = true
	var released: bool = false
	var broken_time: float = 0.0
	var pose_quats: Array[Quaternion] = []

	func _init(p_look: Look, parent: Node3D, at: Vector3, heading: float, person_id: int, solid: bool = true) -> void:
		look = p_look
		pos = at
		yaw = heading
		pose_quats.resize(BONE_COUNT)
		for i in range(BONE_COUNT):
			pose_quats[i] = Quaternion.IDENTITY

		root = Node3D.new()
		root.position = pos
		root.rotation.y = yaw
		parent.add_child(root)

		model_root = Characters._instantiate_model(look)
		root.add_child(model_root)
		skel = _find_skeleton(model_root)
		bone_ids = PackedInt32Array()
		bone_ids.resize(BONE_COUNT)
		rest_rots.resize(BONE_COUNT)
		for i in range(BONE_COUNT):
			if skel != null:
				var bid := skel.find_bone(BONE_NAMES[i])
				bone_ids[i] = bid
				rest_rots[i] = skel.get_bone_rest(bid).basis.get_rotation_quaternion() if bid >= 0 else Quaternion.IDENTITY
			else:
				bone_ids[i] = -1
				rest_rots[i] = Quaternion.IDENTITY

		if solid:
			var ab := AnimatableBody3D.new()
			ab.sync_to_physics = false
			ab.collision_layer = Dice.Layers.PEOPLE
			ab.collision_mask = Dice.Layers.ALL
			ab.set_meta("owner_kind", &"person")
			ab.set_meta("owner_id", person_id)
			var cs := CollisionShape3D.new()
			var cap := CapsuleShape3D.new()
			cap.radius = 0.28
			cap.height = 1.65
			cs.shape = cap
			cs.position = Vector3(0, 0.85, 0)
			ab.add_child(cs)
			root.add_child(ab)
			body_node = ab

	static func _find_skeleton(n: Node) -> Skeleton3D:
		if n is Skeleton3D:
			return n
		for c in n.get_children():
			var found := _find_skeleton(c)
			if found != null:
				return found
		return null

	func move(new_pos: Vector3, new_yaw: float, dt: float) -> void:
		if not intact or released:
			return
		if dt > 0.0001:
			velocity = (new_pos - pos) / dt
		pos = new_pos
		yaw = new_yaw
		root.position = pos
		root.rotation = Vector3(pitch, yaw, 0.0)

	func teleport(new_pos: Vector3, new_yaw: float) -> void:
		if not intact or released:
			return
		velocity = Vector3.ZERO
		pos = new_pos
		yaw = new_yaw
		root.position = pos
		root.rotation = Vector3(pitch, yaw, 0.0)

	func apply_pose() -> void:
		if released or skel == null:
			return
		for i in range(BONE_COUNT):
			var bid := bone_ids[i]
			if bid >= 0:
				skel.set_bone_pose_rotation(bid, rest_rots[i] * pose_quats[i])

	func shatter(parent: Node3D, kick: Vector3, spin: Vector3) -> void:
		if not intact or released:
			return
		intact = false
		broken_time = 0.0
		if is_instance_valid(body_node):
			body_node.queue_free()
			body_node = null

		# Reparent visual into a tumbling RigidBody3D capsule (super fast on iOS, great comedic flips!)
		var rb := RigidBody3D.new()
		rb.position = pos + Vector3(0, 0.9, 0)
		rb.rotation.y = yaw
		rb.mass = 12.0
		rb.linear_damp = 0.1
		rb.angular_damp = 0.35
		rb.collision_layer = Dice.Layers.DEBRIS
		rb.collision_mask = Dice.Layers.WORLD | Dice.Layers.GROUND | Dice.Layers.TRAFFIC | Dice.Layers.DEBRIS
		rb.set_meta("is_debris", true)

		var cs := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.28
		cap.height = 1.45
		cs.shape = cap
		rb.add_child(cs)

		parent.add_child(rb)
		model_root.reparent(rb, false)
		model_root.position = Vector3(0, -0.85, 0)
		if is_instance_valid(root):
			root.queue_free()
		root = rb
		ragdoll_body = rb

		# Flailing ragdoll pose while airborne!
		Characters.apply_named_pose(&"flail", randf() * 10.0, 1.0, pose_quats)
		apply_pose()

		rb.linear_velocity = velocity + kick
		rb.angular_velocity = spin

	func world_pos() -> Vector3:
		if not intact and is_instance_valid(ragdoll_body):
			return ragdoll_body.global_position
		return pos

	func is_settled() -> bool:
		if intact or not is_instance_valid(ragdoll_body):
			return true
		return ragdoll_body.sleeping or ragdoll_body.linear_velocity.length() < 0.7

	func release() -> void:
		if released:
			return
		released = true
		body_node = null
		ragdoll_body = null
		skel = null
		if is_instance_valid(root):
			root.queue_free()
		root = null


static func _instantiate_model(look: Look) -> Node3D:
	var path := "res://assets/characters/%s.glb" % look.model_name
	if not _scenes.has(path):
		if ResourceLoader.exists(path):
			_scenes[path] = load(path)
		else:
			_scenes[path] = load("res://assets/characters/crowd_m0.glb")
	var packed: PackedScene = _scenes[path]
	var inst: Node3D = packed.instantiate()

	var tex_path := "res://assets/characters/%s.png" % look.model_name
	var detail_tex: Texture2D = load(tex_path) if ResourceLoader.exists(tex_path) else null

	# Choose which clothing / hair / accessory meshes to show
	var chosen := {}
	chosen["head"] = true
	if look.hair_style != "":
		chosen[look.hair_style] = true
	if look.shirt_style != "":
		chosen[look.shirt_style] = true
	if look.pants_style != "":
		chosen[look.pants_style] = true
	if look.hat != "":
		chosen[look.hat] = true
	if look.prop != "":
		chosen[look.prop] = true
	chosen["feet_sneakers"] = true
	chosen["feet_slippers"] = true
	chosen["feet_socks_sandals"] = true

	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(inst, meshes)

	# Ensure at least one top, bottom, feet, and hair piece matches what's inside this GLB
	var avail_names := {}
	for m in meshes:
		avail_names[m.name.split("#")[0]] = true
	var fallbacks := [
		[look.shirt_style, ["top_tee", "top_polo", "top_rolled", "top_floral", "top_blouse", "top_linen", "top_layers", "top_jersey", "top_sando"]],
		[look.pants_style, ["bottom_jeans", "bottom_shorts", "bottom_cargo", "bottom_skirt", "bottom_elephant"]],
		[look.hair_style, ["hair_short", "hair_long", "hair_buzz", "hair_bald", "hair_bun", "hair_bob", "hair_ponytail", "hair_spiky", "hair_messy", "hair_dreads"]],
		["feet_sneakers", ["feet_sneakers", "feet_slippers", "feet_socks_sandals", "feet_boots"]],
	]
	for fb in fallbacks:
		var want: String = fb[0]
		if want == "" or not avail_names.has(want):
			for cand in fb[1]:
				if avail_names.has(cand):
					chosen[cand] = true
					break

	# Keep only ONE feet piece
	var kept_feet := false
	for m in meshes:
		var base := m.name.split("#")[0]
		if base.begins_with("feet_"):
			if chosen.has(base) and not kept_feet:
				kept_feet = true
			else:
				chosen.erase(base)

	for m in meshes:
		var mname := String(m.name)
		var visible := false
		if mname.begins_with("body~"):
			var covers := mname.substr(5).split(",", false)
			visible = true
			for c in covers:
				if chosen.has(c):
					visible = false
					break
		else:
			var base := mname.split("#")[0]
			visible = chosen.has(base)
		m.visible = visible
		if not visible:
			continue
		var no_ink := mname.contains("#noink")
		var mesh := m.mesh
		if mesh != null:
			for s_idx in range(mesh.get_surface_count()):
				var orig_mat := mesh.surface_get_material(s_idx)
				var mat_name := orig_mat.resource_name if orig_mat != null else "skin"
				var sm := _get_material(look.model_name, mat_name, detail_tex, no_ink, look)
				m.set_surface_override_material(s_idx, sm)

	inst.scale = Vector3(look.girth, look.height, look.girth)
	return inst

static func _collect_meshes(n: Node, out: Array[MeshInstance3D]) -> void:
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		_collect_meshes(c, out)

# --- Procedural 11-bone pose library (exact port of people.cr) ---------------

static func _rx(a: float) -> Quaternion:
	return Quaternion(Vector3.RIGHT, a)

static func _ry(a: float) -> Quaternion:
	return Quaternion(Vector3.UP, a)

static func _rz(a: float) -> Quaternion:
	return Quaternion(Vector3.BACK, a)

static func smooth(k: float) -> float:
	var t := clampf(k, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

static func blend_poses(a: Array[Quaternion], b: Array[Quaternion], k: float, out: Array[Quaternion]) -> void:
	var t := clampf(k, 0.0, 1.0)
	for i in range(BONE_COUNT):
		out[i] = a[i].slerp(b[i], t)

static func apply_named_pose(pose_name: StringName, t: float, amount: float, q: Array[Quaternion]) -> void:
	for i in range(BONE_COUNT):
		q[i] = Quaternion.IDENTITY
	match pose_name:
		&"walk":
			var ph := t * 7.5
			var sw := sin(ph) * 0.55
			q[THIGH_L] = _rx(-sw)
			q[THIGH_R] = _rx(sw)
			q[SHIN_L] = _rx(maxf(cos(ph) * 0.6, 0.0))
			q[SHIN_R] = _rx(maxf(-cos(ph) * 0.6, 0.0))
			q[ARM_L] = _rx(sw * 0.8) * _rz(0.12)
			q[ARM_R] = _rx(-sw * 0.8) * _rz(-0.12)
			q[FOREARM_L] = _rx(-0.3)
			q[FOREARM_R] = _rx(-0.3)
			q[TORSO] = _ry(sw * 0.15)
		&"stand":
			var br := sin(t * 2.0) * 0.03
			q[ARM_L] = _rz(0.12 + br)
			q[ARM_R] = _rz(-0.12 - br)
			q[FOREARM_L] = _rx(-0.15)
			q[FOREARM_R] = _rx(-0.15 - amount * 1.25)
			q[HEAD] = _ry(sin(t * 0.7) * 0.4)
		&"chat":
			q[ARM_L] = _rx(-0.4) * _rz(0.2)
			q[FOREARM_L] = _rx(-1.2 - sin(t * 5.0) * 0.4)
			q[ARM_R] = _rz(-0.12)
			q[HEAD] = _rx(sin(t * 3.0) * 0.15) * _ry(-0.3)
		&"hail":
			var wave := sin(t * (6.0 + amount * 10.0)) * (0.25 + amount * 0.45)
			q[ARM_R] = _rz(-2.7 - amount * 0.25) * _rx(-0.2)
			q[FOREARM_R] = _rz(wave) * _rx(-0.2)
			q[ARM_L] = _rz(0.2 + amount * 0.3)
			q[TORSO] = _rz(wave * 0.1 * amount) * _rx(-0.05 * amount)
			q[HEAD] = _rx(-0.15 * amount)
			var bounce := absf(sin(t * 14.0)) * 0.25 * amount if amount > 0.6 else 0.0
			q[THIGH_L] = _rx(-bounce)
			q[SHIN_L] = _rx(bounce * 1.5)
		&"dive":
			q[ARM_L] = _rx(-2.9) * _rz(0.25)
			q[ARM_R] = _rx(-2.9) * _rz(-0.25)
			q[THIGH_L] = _rx(0.2 + sin(t * 20.0) * 0.3)
			q[THIGH_R] = _rx(0.2 - sin(t * 20.0) * 0.3)
			q[SHIN_L] = _rx(0.5)
			q[SHIN_R] = _rx(0.7)
			q[HEAD] = _rx(-0.4)
		&"flail":
			q[ARM_L] = _rx(-2.0 + sin(t * 17.0) * 1.1) * _rz(0.6 + sin(t * 13.0) * 0.5)
			q[ARM_R] = _rx(-1.4 + cos(t * 15.0) * 1.1) * _rz(-0.6 - cos(t * 11.0) * 0.5)
			q[FOREARM_L] = _rx(-0.8 + sin(t * 21.0) * 0.6)
			q[FOREARM_R] = _rx(-0.8 + cos(t * 19.0) * 0.6)
			q[THIGH_L] = _rx(-0.6 + sin(t * 16.0) * 0.8)
			q[THIGH_R] = _rx(-0.6 + cos(t * 14.0) * 0.8)
			q[SHIN_L] = _rx(0.8 + sin(t * 18.0) * 0.5)
			q[SHIN_R] = _rx(0.8 + cos(t * 17.0) * 0.5)
			q[HEAD] = _rx(sin(t * 9.0) * 0.4)
		&"sit":
			_pose_sit(q, t, 0.0, amount)
		&"panic":
			_pose_sit(q, t, amount, 0.5)
		&"catch":
			var k := clampf(amount, 0.0, 1.0)
			q[ARM_L] = _ry(0.48 + 0.38 * k) * _rx(-1.72 + 0.52 * k)
			q[ARM_R] = _ry(-0.48 - 0.38 * k) * _rx(-1.72 + 0.52 * k)
			q[FOREARM_L] = _rx(-0.45 - 0.65 * k)
			q[FOREARM_R] = _rx(-0.45 - 0.65 * k)
			q[THIGH_L] = _rx(0.45 - 1.55 * k)
			q[SHIN_L] = _rx(0.7 + 0.65 * k)
			q[THIGH_R] = _rx(0.3 - 0.55 * k)
			q[SHIN_R] = _rx(0.55 + 0.15 * k)
			q[TORSO] = _rx(0.18 + 0.34 * k)
			q[HEAD] = _rx(-0.22 - 0.18 * k)
		&"stoop":
			var k := clampf(amount, 0.0, 1.0)
			q[TORSO] = _rx(0.84 * k)
			q[HEAD] = _rx(-0.62 * k)
			q[THIGH_L] = _rx(-0.52 * k)
			q[THIGH_R] = _rx(-0.44 * k)
			q[SHIN_L] = _rx(0.76 * k)
			q[SHIN_R] = _rx(0.66 * k)
			q[ARM_R] = _rz(0.22 * k) * _rx(-3.35 * k)
			q[FOREARM_R] = _rx(-0.45 * k)
			q[ARM_L] = _rx(-0.55 * k) * _rz(0.18)
			q[FOREARM_L] = _rx(-0.85 * k)
		&"straddle":
			q[THIGH_L] = _rx(-1.25) * _rz(0.25); q[THIGH_R] = _rx(-1.25) * _rz(-0.25)
			q[SHIN_L] = _rx(1.0); q[SHIN_R] = _rx(1.0)
			q[ARM_L] = _rx(-1.0) * _rz(0.25); q[ARM_R] = _rx(-1.0) * _rz(-0.25)
			q[FOREARM_L] = _rx(-0.4); q[FOREARM_R] = _rx(-0.4)
			q[TORSO] = _rx(0.12)
		&"pedal":
			var ph := t * 6.0
			q[THIGH_L] = _rx(-1.2 - sin(ph) * 0.35); q[THIGH_R] = _rx(-1.2 + sin(ph) * 0.35)
			q[SHIN_L] = _rx(1.1 + cos(ph) * 0.35); q[SHIN_R] = _rx(1.1 - cos(ph) * 0.35)
			q[ARM_L] = _rx(-1.1) * _rz(0.2); q[ARM_R] = _rx(-1.1) * _rz(-0.2)
			q[TORSO] = _rx(0.3)
		&"perch":
			q[THIGH_L] = _rx(-1.5); q[THIGH_R] = _rx(-1.45)
			q[SHIN_L] = _rx(1.3 + sin(t * 3.0) * 0.3); q[SHIN_R] = _rx(1.3 + cos(t * 3.0) * 0.3)
			q[ARM_L] = _rz(0.5) * _rx(0.4); q[ARM_R] = _rz(-0.5) * _rx(0.4)
		&"fist":
			var sh := sin(t * 22.0) * 0.35
			q[ARM_R] = _rx(-2.2) * _rz(-0.4); q[FOREARM_R] = _rx(-1.0 + sh)
			q[ARM_L] = _rz(0.5); q[FOREARM_L] = _rx(-1.6)
			q[TORSO] = _rx(-0.1 + sh * 0.1); q[HEAD] = _rx(-0.2) * _ry(sh * 0.3)
		&"cheer":
			var b := sin(t * 12.0)
			q[ARM_L] = _rz(2.6 + b * 0.2); q[ARM_R] = _rz(-2.6 - b * 0.2)
		&"vend":
			q[ARM_L] = _rx(-0.9) * _rz(0.2)
			q[ARM_R] = _rx(-0.7 - sin(t * 4.0) * 0.3) * _rz(-0.2)
			q[FOREARM_L] = _rx(-0.6); q[FOREARM_R] = _rx(-0.9 + sin(t * 8.0) * 0.3)
			q[TORSO] = _rx(0.15)
		&"drive":
			q[THIGH_L] = _rx(-1.5); q[THIGH_R] = _rx(-1.5)
			q[SHIN_L] = _rx(1.45); q[SHIN_R] = _rx(1.45)
			var turn := amount * 0.6
			q[ARM_R] = _rx(-1.0) * _rz(-0.15); q[FOREARM_R] = _rx(-0.6 + turn * 0.3)
			q[ARM_L] = _rz(1.1) * _rx(-0.2); q[FOREARM_L] = _rx(-1.9)
			q[TORSO] = _rz(-turn * 0.15) * _rx(-0.1)
			q[HEAD] = _ry(sin(t * 0.8) * 0.3 - turn * 0.4)
		&"lounge":
			var br := sin(t * 1.3) * 0.04
			q[TORSO] = _rx(-0.62 + br)
			q[HEAD] = _rx(-0.18 - br * 0.5) * _rz(0.28)
			q[THIGH_L] = _rx(-1.35) * _rz(0.25); q[THIGH_R] = _rx(-1.3) * _rz(-0.25)
			q[SHIN_L] = _rx(0.6); q[SHIN_R] = _rx(0.75)
			q[ARM_L] = _rz(0.22) * _rx(0.45); q[ARM_R] = _rz(-0.22) * _rx(0.45)
			q[FOREARM_L] = _rx(-1.35); q[FOREARM_R] = _rx(-1.35)

static func _pose_sit(q: Array[Quaternion], t: float, panic: float, crowd: float) -> void:
	var level := clampf(panic * 4.0, 0.0, 4.0)
	var jitter := sin(t * (9.0 + level * 4.0)) * 0.1 * level
	q[THIGH_L] = _rx(-1.5 + (sin(t * 16.0) * 0.9 * (level - 3.0) if level > 3.0 else 0.0))
	q[THIGH_R] = _rx(-1.5 + (cos(t * 15.0) * 0.9 * (level - 3.0) if level > 3.0 else 0.0))
	q[SHIN_L] = _rx(1.5 - (0.8 if level > 3.0 else 0.0))
	q[SHIN_R] = _rx(1.5 - (0.6 if level > 3.0 else 0.0))
	if level < 1.0:
		var tuck := clampf(crowd, 0.0, 1.0)
		q[ARM_L] = _rx(-0.5 - 0.1 * tuck) * _rz(0.1 - 0.12 * tuck)
		q[ARM_R] = _rx(-0.5 - 0.1 * tuck) * _rz(-0.1 + 0.12 * tuck)
		q[FOREARM_L] = _rx(-0.9 - 0.25 * tuck)
		q[FOREARM_R] = _rx(-0.9 - 0.25 * tuck)
		var sway := sin(t * 1.9) * 0.035 + sin(t * 4.3) * 0.012
		q[TORSO] = _rz(sway) * _rx(sin(t * 1.3) * 0.02)
		q[HEAD] = _rx(0.25) * _rz(-sway * 0.8)
	else:
		q[ARM_L] = _rz(2.4 + jitter) * _rx(-0.3)
		q[ARM_R] = _rz(-1.4 + jitter) * _rx(-0.5) if level > 2.0 else _rz(-2.4 - jitter) * _rx(-0.3)
		q[FOREARM_L] = _rx(-0.3 + jitter)
		q[FOREARM_R] = _rx(-0.8 - jitter)
		q[TORSO] = _rz(jitter * 1.5) * _rx(-0.35 if level > 2.0 else 0.0)
		q[HEAD] = _rx(-0.3 * level / 4.0) * _ry(sin(t * 11.0) * 0.3 * level / 4.0)
