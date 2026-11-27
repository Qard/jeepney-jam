class_name MeshKit
extends RefCounted

# Procedural geometry builder, merged cel+ink ArrayMeshes, breakable blueprints,
# and dynamic shatter actors using Godot's native RigidBody3D physics.

class MeshBuf:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()

	func is_empty() -> bool:
		return indices.is_empty()

	func add_vertex(p: Vector3, n: Vector3, uv: Vector2, c: Color = Color.WHITE) -> int:
		var idx := verts.size()
		verts.append(p)
		normals.append(n)
		uvs.append(uv)
		colors.append(c)
		return idx

	func add_tri(a: int, b: int, c: int) -> void:
		indices.append(a)
		indices.append(b)
		indices.append(c)

	func add_quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color, uv0 := Vector2.ZERO, uv1 := Vector2.ONE) -> void:
		var i := add_vertex(a, n, Vector2(uv0.x, uv1.y), col)
		add_vertex(b, n, Vector2(uv1.x, uv1.y), col)
		add_vertex(c, n, Vector2(uv1.x, uv0.y), col)
		add_vertex(d, n, Vector2(uv0.x, uv0.y), col)
		add_tri(i, i + 1, i + 2)
		add_tri(i, i + 2, i + 3)

	func add_box(min_v: Vector3, max_v: Vector3, col: Color, xform: Transform3D = Transform3D.IDENTITY, uv_scale: float = 0.0) -> void:
		var x0 := min_v.x; var y0 := min_v.y; var z0 := min_v.z
		var x1 := max_v.x; var y1 := max_v.y; var z1 := max_v.z
		var corners: Array[Vector3] = [
			xform * Vector3(x0, y0, z1), xform * Vector3(x1, y0, z1),
			xform * Vector3(x1, y1, z1), xform * Vector3(x0, y1, z1),
			xform * Vector3(x1, y0, z0), xform * Vector3(x0, y0, z0),
			xform * Vector3(x0, y1, z0), xform * Vector3(x1, y1, z0)
		]
		var b := xform.basis
		var faces := [
			[[0, 1, 2, 3], Vector3(0, 0, 1), Vector2(x1 - x0, y1 - y0)],
			[[4, 5, 6, 7], Vector3(0, 0, -1), Vector2(x1 - x0, y1 - y0)],
			[[1, 4, 7, 2], Vector3(1, 0, 0), Vector2(z1 - z0, y1 - y0)],
			[[5, 0, 3, 6], Vector3(-1, 0, 0), Vector2(z1 - z0, y1 - y0)],
			[[3, 2, 7, 6], Vector3(0, 1, 0), Vector2(x1 - x0, z1 - z0)],
			[[5, 4, 1, 0], Vector3(0, -1, 0), Vector2(x1 - x0, z1 - z0)],
		]
		for f in faces:
			var fi: Array = f[0]
			var n: Vector3 = (b * f[1]).normalized()
			var sz: Vector2 = f[2]
			var uv1 := Vector2(sz.x * uv_scale, sz.y * uv_scale) if uv_scale > 0.0 else Vector2.ONE
			# Godot front faces are clockwise (CW) when viewed from outside
			add_quad(corners[fi[0]], corners[fi[3]], corners[fi[2]], corners[fi[1]], n, col, Vector2.ZERO, uv1)

	func append_unit(src: MeshBuf, center: Vector3, rot: Quaternion, size: Vector3, col: Color, frame: Transform3D = Transform3D.IDENTITY) -> void:
		var base := verts.size()
		var cnt := src.verts.size()
		var inv_sz := Vector3(1.0 / maxf(size.x, 1e-4), 1.0 / maxf(size.y, 1e-4), 1.0 / maxf(size.z, 1e-4))
		var rot_b := Basis(rot)
		var fb := frame.basis
		for i in range(cnt):
			var sp := src.verts[i]
			var sn := src.normals[i]
			var p := center + rot_b * Vector3(sp.x * size.x, sp.y * size.y, sp.z * size.z)
			var n := (rot_b * Vector3(sn.x * inv_sz.x, sn.y * inv_sz.y, sn.z * inv_sz.z)).normalized()
			if frame != Transform3D.IDENTITY:
				p = frame * p
				n = (fb * n).normalized()
			verts.append(p)
			normals.append(n)
			uvs.append(src.uvs[i])
			colors.append(col)
		for idx in src.indices:
			indices.append(base + idx)

	func add_to_array_mesh(mesh: ArrayMesh, mat: Material, welded_hull: bool = false) -> void:
		if indices.is_empty():
			return
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		if welded_hull:
			arrays[Mesh.ARRAY_NORMAL] = _welded_normals()
		else:
			arrays[Mesh.ARRAY_NORMAL] = normals
			arrays[Mesh.ARRAY_TEX_UV] = uvs
			arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_INDEX] = indices
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat)

	func _welded_normals() -> PackedVector3Array:
		var sums := {}
		var keys := Array()
		keys.resize(verts.size())
		for i in range(verts.size()):
			var p := verts[i]
			var k := Vector3i(int(round(p.x * 500.0)), int(round(p.y * 500.0)), int(round(p.z * 500.0)))
			keys[i] = k
			sums[k] = sums.get(k, Vector3.ZERO) + normals[i]
		var out := PackedVector3Array()
		out.resize(verts.size())
		for i in range(verts.size()):
			var n: Vector3 = sums[keys[i]]
			out[i] = n.normalized() if n.length_squared() > 1e-8 else Vector3.UP
		return out


static var _unit_box: MeshBuf = null
static var _unit_cyl: MeshBuf = null
static var _unit_sph: MeshBuf = null
static var _unit_wdg: MeshBuf = null

static func clear_caches() -> void:
	_unit_box = null
	_unit_cyl = null
	_unit_sph = null
	_unit_wdg = null

static func unit_shape(kind: StringName) -> MeshBuf:
	if _unit_box == null:
		_build_units()
	match kind:
		&"cylinder": return _unit_cyl
		&"sphere": return _unit_sph
		&"wedge": return _unit_wdg
		_: return _unit_box

static func _build_units() -> void:
	_unit_box = MeshBuf.new()
	_unit_box.add_box(Vector3(-0.5, -0.5, -0.5), Vector3(0.5, 0.5, 0.5), Color.WHITE)

	_unit_cyl = MeshBuf.new()
	var sides := 12
	for i in range(sides):
		var a0 := float(i) * TAU / float(sides)
		var a1 := float(i + 1) * TAU / float(sides)
		var p0 := Vector3(0.5 * cos(a0), 0.0, 0.5 * sin(a0))
		var p1 := Vector3(0.5 * cos(a1), 0.0, 0.5 * sin(a1))
		var n0 := Vector3(cos(a0), 0.0, sin(a0))
		var n1 := Vector3(cos(a1), 0.0, sin(a1))
		var lo := Vector3(0, -0.5, 0)
		var hi := Vector3(0, 0.5, 0)
		var u0 := float(i) / float(sides)
		var u1 := float(i + 1) / float(sides)
		var s := _unit_cyl.add_vertex(p0 + lo, n0, Vector2(u0, 1.0))
		_unit_cyl.add_vertex(p1 + lo, n1, Vector2(u1, 1.0))
		_unit_cyl.add_vertex(p1 + hi, n1, Vector2(u1, 0.0))
		_unit_cyl.add_vertex(p0 + hi, n0, Vector2(u0, 0.0))
		_unit_cyl.add_tri(s, s + 1, s + 2)
		_unit_cyl.add_tri(s, s + 2, s + 3)
		var top := _unit_cyl.add_vertex(hi, Vector3.UP, Vector2(0.5, 0.5))
		var t1 := _unit_cyl.add_vertex(p0 + hi, Vector3.UP, Vector2(0.5 + 0.5 * cos(a0), 0.5 + 0.5 * sin(a0)))
		var t2 := _unit_cyl.add_vertex(p1 + hi, Vector3.UP, Vector2(0.5 + 0.5 * cos(a1), 0.5 + 0.5 * sin(a1)))
		_unit_cyl.add_tri(top, t1, t2)
		var bot := _unit_cyl.add_vertex(lo, Vector3.DOWN, Vector2(0.5, 0.5))
		var d1 := _unit_cyl.add_vertex(p0 + lo, Vector3.DOWN, Vector2.ZERO)
		var d2 := _unit_cyl.add_vertex(p1 + lo, Vector3.DOWN, Vector2.RIGHT)
		_unit_cyl.add_tri(bot, d2, d1)

	_unit_sph = MeshBuf.new()
	var rings := 7
	var s_sides := 10
	for r in range(rings + 1):
		var phi := PI * float(r) / float(rings)
		for s in range(s_sides + 1):
			var theta := TAU * float(s) / float(s_sides)
			var n := Vector3(sin(phi) * cos(theta), cos(phi), sin(phi) * sin(theta))
			_unit_sph.add_vertex(n * 0.5, n, Vector2(float(s) / float(s_sides), float(r) / float(rings)))
	for r in range(rings):
		for s in range(s_sides):
			var a := r * (s_sides + 1) + s
			var c := a + (s_sides + 1)
			_unit_sph.add_tri(a, c, a + 1)
			_unit_sph.add_tri(a + 1, c, c + 1)

	_unit_wdg = MeshBuf.new()
	var p: Array[Vector3] = [
		Vector3(-0.5, -0.5, -0.5), Vector3(0.5, -0.5, -0.5), Vector3(0.5, 0.5, -0.5), Vector3(-0.5, 0.5, -0.5),
		Vector3(-0.5, -0.5, 0.5), Vector3(0.5, -0.5, 0.5)
	]
	_unit_wdg.add_quad(p[1], p[2], p[3], p[0], Vector3(0, 0, -1), Color.WHITE)
	_unit_wdg.add_quad(p[4], p[0], p[1], p[5], Vector3(0, -1, 0), Color.WHITE)
	_unit_wdg.add_quad(p[4], p[3], p[2], p[5], Vector3(0, 1, 1).normalized(), Color.WHITE)
	var i0 := _unit_wdg.add_vertex(p[0], Vector3(-1, 0, 0), Vector2(0, 1))
	_unit_wdg.add_vertex(p[4], Vector3(-1, 0, 0), Vector2(1, 1))
	_unit_wdg.add_vertex(p[3], Vector3(-1, 0, 0), Vector2(0, 0))
	_unit_wdg.add_tri(i0, i0 + 2, i0 + 1)
	var i1 := _unit_wdg.add_vertex(p[1], Vector3(1, 0, 0), Vector2(0, 1))
	_unit_wdg.add_vertex(p[2], Vector3(1, 0, 0), Vector2(0, 0))
	_unit_wdg.add_vertex(p[5], Vector3(1, 0, 0), Vector2(1, 1))
	_unit_wdg.add_tri(i1, i1 + 2, i1 + 1)


class PartItem:
	var shape: StringName
	var center: Vector3
	var size: Vector3
	var rot: Quaternion
	var col: Color
	var ink: bool
	var collide: bool

	func _init(sh: StringName, c: Vector3, sz: Vector3, r: Quaternion, cl: Color, i: bool, col_f: bool) -> void:
		shape = sh; center = c; size = sz; rot = r; col = cl; ink = i; collide = col_f


class Parts:
	var items: Array[PartItem] = []
	var _baked: ArrayMesh = null

	func add(shape: StringName, center: Vector3, size: Vector3, col: Color, rot: Quaternion = Quaternion.IDENTITY, ink: bool = true, collide: bool = false) -> void:
		items.append(PartItem.new(shape, center, size, rot, col, ink, collide))

	func box(center: Vector3, size: Vector3, col: Color, rot: Quaternion = Quaternion.IDENTITY, ink: bool = true, collide: bool = false) -> void:
		add(&"box", center, size, col, rot, ink, collide)

	func cylinder(center: Vector3, size: Vector3, col: Color, rot: Quaternion = Quaternion.IDENTITY, ink: bool = true, collide: bool = false) -> void:
		add(&"cylinder", center, size, col, rot, ink, collide)

	func sphere(center: Vector3, size: Vector3, col: Color, rot: Quaternion = Quaternion.IDENTITY, ink: bool = true, collide: bool = false) -> void:
		add(&"sphere", center, size, col, rot, ink, collide)

	func wedge(center: Vector3, size: Vector3, col: Color, rot: Quaternion = Quaternion.IDENTITY, ink: bool = true, collide: bool = false) -> void:
		add(&"wedge", center, size, col, rot, ink, collide)

	func rod(a: Vector3, b: Vector3, diameter: float, col: Color, ink: bool = true, collide: bool = false) -> void:
		var d := b - a
		var l := d.length()
		if l < 1e-4:
			return
		add(&"cylinder", (a + b) * 0.5, Vector3(diameter, l, diameter), col, Dice.align_quat(Vector3.UP, d), ink, collide)

	func concat(other: Parts, offset: Transform3D) -> void:
		var q := offset.basis.get_rotation_quaternion()
		for item in other.items:
			items.append(PartItem.new(item.shape, offset * item.center, item.size, q * item.rot, item.col, item.ink, item.collide))

	func bake() -> ArrayMesh:
		if _baked != null:
			return _baked
		var toon := MeshBuf.new()
		var hull := MeshBuf.new()
		for item in items:
			var src := MeshKit.unit_shape(item.shape)
			toon.append_unit(src, item.center, item.rot, item.size, item.col)
			if item.ink:
				hull.append_unit(src, item.center, item.rot, item.size, Color.BLACK)
		var mesh := ArrayMesh.new()
		toon.add_to_array_mesh(mesh, Dice.unified_material(), false)
		hull.add_to_array_mesh(mesh, Dice.ink_material(), true)
		_baked = mesh
		return mesh

	func compute_aabb() -> AABB:
		if items.is_empty():
			return AABB(Vector3(-0.1, -0.1, -0.1), Vector3(0.2, 0.2, 0.2))
		var lo := Vector3(1e9, 1e9, 1e9)
		var hi := Vector3(-1e9, -1e9, -1e9)
		for item in items:
			var h := rotated_half(item.size * 0.5, item.rot)
			lo = lo.min(item.center - h)
			hi = hi.max(item.center + h)
		return AABB(lo, (hi - lo).max(Vector3(0.08, 0.08, 0.08)))

	static func rotated_half(half: Vector3, q: Quaternion) -> Vector3:
		var b := Basis(q)
		return Vector3(
			absf(b.x.x) * half.x + absf(b.y.x) * half.y + absf(b.z.x) * half.z,
			absf(b.x.y) * half.x + absf(b.y.y) * half.y + absf(b.z.y) * half.z,
			absf(b.x.z) * half.x + absf(b.y.z) * half.y + absf(b.z.z) * half.z
		).clamp(Vector3(0.02, 0.02, 0.02), Vector3(100, 100, 100))


class MeshBatch:
	var toon := MeshBuf.new()
	var hull := MeshBuf.new()
	var road := MeshBuf.new()

	func box(min_v: Vector3, max_v: Vector3, col: Color, xform: Transform3D = Transform3D.IDENTITY, ink: bool = true, uv: float = 0.9) -> void:
		toon.add_box(min_v, max_v, col, xform, uv)
		if ink:
			hull.add_box(min_v, max_v, Color.BLACK, xform, 0.0)

	func add_shape(kind: StringName, xform: Transform3D, center: Vector3, size: Vector3, col: Color, rot: Quaternion = Quaternion.IDENTITY, ink: bool = false) -> void:
		var src := MeshKit.unit_shape(kind)
		toon.append_unit(src, center, rot, size, col, xform)
		if ink:
			hull.append_unit(src, center, rot, size, Color.BLACK, xform)

	func build_mesh() -> ArrayMesh:
		var mesh := ArrayMesh.new()
		toon.add_to_array_mesh(mesh, Dice.unified_material(), false)
		hull.add_to_array_mesh(mesh, Dice.ink_material(), true)
		road.add_to_array_mesh(mesh, Dice.road_material(), false)
		return mesh


# A single breakable piece in a Blueprint (used for vehicles, stalls, props).
class Piece:
	var name: StringName
	var parts: Parts
	var offset: Vector3
	var rot: Quaternion
	var density: float
	var aabb: AABB

	func _init(n: StringName, p: Parts, o: Vector3, r: Quaternion, d: float) -> void:
		name = n; parts = p; offset = o; rot = r; density = d
		aabb = p.compute_aabb()


class Blueprint:
	var pieces: Array[Piece] = []
	var _intact_mesh: ArrayMesh = null
	var _compound_aabb: AABB = AABB()

	func add(name: StringName, parts: Parts, offset: Vector3 = Vector3.ZERO, rot: Quaternion = Quaternion.IDENTITY, density: float = 1.0) -> int:
		pieces.append(Piece.new(name, parts, offset, rot, density))
		return pieces.size() - 1

	func intact_mesh() -> ArrayMesh:
		if _intact_mesh != null:
			return _intact_mesh
		var toon := MeshBuf.new()
		var hull := MeshBuf.new()
		var lo := Vector3(1e9, 1e9, 1e9)
		var hi := Vector3(-1e9, -1e9, -1e9)
		for piece in pieces:
			var xf := Transform3D(Basis(piece.rot), piece.offset)
			for item in piece.parts.items:
				var src := MeshKit.unit_shape(item.shape)
				toon.append_unit(src, item.center, item.rot, item.size, item.col, xf)
				if item.ink:
					hull.append_unit(src, item.center, item.rot, item.size, Color.BLACK, xf)
			var pa := piece.aabb
			lo = lo.min(piece.offset + pa.position)
			hi = hi.max(piece.offset + pa.end)
		_compound_aabb = AABB(lo, (hi - lo).max(Vector3(0.2, 0.2, 0.2)))
		_intact_mesh = ArrayMesh.new()
		toon.add_to_array_mesh(_intact_mesh, Dice.unified_material(), false)
		hull.add_to_array_mesh(_intact_mesh, Dice.ink_material(), true)
		return _intact_mesh

	func compound_aabb() -> AABB:
		if _intact_mesh == null:
			intact_mesh()
		return _compound_aabb


# A live breakable object in the world: intact = 1 MeshInstance3D + 1 collider body;
# broken = dynamic RigidBody3D pieces flying with exaggerated impulses!
class BreakableActor:
	var blueprint: Blueprint
	var root: Node3D
	var intact: bool = true
	var released: bool = false
	var pos: Vector3
	var yaw: float
	var velocity := Vector3.ZERO
	var broken_time: float = 0.0
	var bodies: Array[RigidBody3D] = []
	var body_node: PhysicsBody3D = null
	var owner_kind: StringName = &""
	var owner_id: int = 0
	var movable: bool = true

	func _init(bp: Blueprint, parent: Node3D, at: Vector3, heading: float, kind: StringName, id: int, is_movable: bool = true, solid: bool = true) -> void:
		blueprint = bp
		pos = at
		yaw = heading
		owner_kind = kind
		owner_id = id
		movable = is_movable

		root = Node3D.new()
		root.position = pos
		root.rotation.y = yaw
		parent.add_child(root)

		var mi := MeshInstance3D.new()
		mi.mesh = bp.intact_mesh()
		root.add_child(mi)

		if solid:
			var aabb := bp.compound_aabb()
			var col_shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = aabb.size
			col_shape.shape = box
			col_shape.position = aabb.get_center()

			if is_movable:
				var ab := AnimatableBody3D.new()
				ab.sync_to_physics = false
				body_node = ab
			else:
				body_node = StaticBody3D.new()

			var layer := Dice.Layers.WORLD
			if kind == &"traffic":
				layer = Dice.Layers.TRAFFIC
			elif kind == &"person":
				layer = Dice.Layers.PEOPLE
			body_node.collision_layer = layer
			body_node.collision_mask = Dice.Layers.ALL
			body_node.set_meta("owner_kind", kind)
			body_node.set_meta("owner_id", id)
			body_node.add_child(col_shape)
			root.add_child(body_node)

	func move(new_pos: Vector3, new_yaw: float, dt: float) -> void:
		if not intact or released:
			return
		if dt > 0.0001:
			velocity = (new_pos - pos) / dt
		pos = new_pos
		yaw = new_yaw
		root.position = pos
		root.rotation.y = yaw

	func teleport(new_pos: Vector3, new_yaw: float) -> void:
		if not intact or released:
			return
		velocity = Vector3.ZERO
		pos = new_pos
		yaw = new_yaw
		root.position = pos
		root.rotation.y = yaw

	func shatter(parent: Node3D, kick: Vector3, spin: Vector3) -> void:
		if not intact or released:
			return
		intact = false
		broken_time = 0.0
		var origin_xf := Transform3D(Basis(Vector3.UP, yaw), pos)
		if is_instance_valid(root):
			root.queue_free()
		root = Node3D.new()
		parent.add_child(root)
		body_node = null

		var idx := 0
		for piece in blueprint.pieces:
			var p_xf := origin_xf * Transform3D(Basis(piece.rot), piece.offset)
			if p_xf.origin.y < 0.12:
				p_xf.origin.y = 0.12
			var rb := RigidBody3D.new()
			rb.transform = p_xf
			rb.mass = clampf(piece.density * maxf(piece.aabb.get_volume() * 120.0, 1.5), 1.0, 45.0)
			rb.linear_damp = 0.08
			rb.angular_damp = 0.35
			rb.collision_layer = Dice.Layers.DEBRIS
			rb.collision_mask = Dice.Layers.WORLD | Dice.Layers.GROUND | Dice.Layers.TRAFFIC | Dice.Layers.PEOPLE | Dice.Layers.DEBRIS
			rb.contact_monitor = false
			rb.set_meta("is_debris", true)

			var mi := MeshInstance3D.new()
			mi.mesh = piece.parts.bake()
			rb.add_child(mi)

			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = piece.aabb.size.max(Vector3(0.12, 0.12, 0.12))
			cs.shape = bs
			cs.position = piece.aabb.get_center()
			rb.add_child(cs)

			var jitter := Vector3(sin(float(idx) * 12.9898) * 0.25, cos(float(idx) * 4.1414) * 0.2, sin(float(idx) * 7.31) * 0.25)
			rb.linear_velocity = velocity + kick * (1.0 + jitter.y) + jitter * (absf(kick.y) * 0.6)
			rb.angular_velocity = spin + jitter * 6.0
			root.add_child(rb)
			bodies.append(rb)
			idx += 1

	func release() -> void:
		if released:
			return
		released = true
		bodies.clear()
		body_node = null
		if is_instance_valid(root):
			root.queue_free()
		root = null
