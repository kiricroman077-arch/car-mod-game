class_name Geo
extends RefCounted
## Small helpers for building meshes from code.

const CAR_LAYER := 2

static func add(parent: Node3D, mesh: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	if mat:
		mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	mi.layers = CAR_LAYER
	parent.add_child(mi)
	return mi

static func box(parent: Node3D, size: Vector3, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	return add(parent, m, mat, pos, rot)

static func cyl(parent: Node3D, r_top: float, r_bot: float, h: float, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, segs := 32, caps := true) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.top_radius = r_top
	m.bottom_radius = r_bot
	m.height = h
	m.radial_segments = segs
	m.rings = 1
	m.cap_top = caps
	m.cap_bottom = caps
	return add(parent, m, mat, pos, rot)

static func sphere(parent: Node3D, r: float, mat: Material, pos := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 24
	m.rings = 12
	return add(parent, m, mat, pos, Vector3.ZERO, scl)

static func torus(parent: Node3D, r: float, thick: float, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, segs := 48) -> MeshInstance3D:
	var m := TorusMesh.new()
	m.inner_radius = r - thick
	m.outer_radius = r + thick
	m.rings = segs
	m.ring_segments = 10
	return add(parent, m, mat, pos, rot)

## Cylinder (tube) from point a to point b
static func tube(parent: Node3D, a: Vector3, b: Vector3, r: float, mat: Material, segs := 12) -> MeshInstance3D:
	var mi := cyl(parent, r, r, a.distance_to(b), mat, (a + b) * 0.5, Vector3.ZERO, segs)
	var dir := (b - a).normalized()
	var up := Vector3.UP
	if abs(dir.dot(up)) > 0.999:
		return mi
	var axis := up.cross(dir).normalized()
	var ang := acos(clamp(up.dot(dir), -1.0, 1.0))
	mi.basis = Basis(axis, ang)
	return mi

## Box from a to b (2D in the XY plane) at depth z, with a given thickness/depth
static func strut(parent: Node3D, a: Vector2, b: Vector2, thick: float, depth: float, z: float, mat: Material) -> MeshInstance3D:
	var len := a.distance_to(b)
	var mi := box(parent, Vector3(len, thick, depth), mat, Vector3((a.x + b.x) * 0.5, (a.y + b.y) * 0.5, z))
	mi.rotation.z = atan2(b.y - a.y, b.x - a.x)
	return mi

## Revolve a 2D profile (radius, z) around the Z axis
static func lathe(profile: PackedVector2Array, segs: int, u_repeat := 1.0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := profile.size()
	var pn := []
	for i in n:
		var a := profile[maxi(i - 1, 0)]
		var b := profile[mini(i + 1, n - 1)]
		var t := (b - a).normalized()
		pn.append(Vector2(t.y, -t.x))   # outward for a profile going -z -> +z on the outside
	for s in segs:
		var a0 := TAU * s / segs
		var a1 := TAU * (s + 1) / segs
		for i in n - 1:
			var quad := [[a0, i], [a1, i], [a1, i + 1], [a0, i + 1]]
			var verts := []
			for q in quad:
				var ang: float = q[0]
				var k: int = q[1]
				var p := profile[k]
				var nn: Vector2 = pn[k]
				verts.append([Vector3(p.x * cos(ang), p.x * sin(ang), p.y), Vector3(nn.x * cos(ang), nn.x * sin(ang), nn.y), Vector2(ang / TAU * u_repeat, float(k) / (n - 1))])
			for tri in [[0, 2, 1], [0, 3, 2]]:
				for idx in tri:
					var v = verts[idx]
					st.set_normal(v[1])
					st.set_uv(v[2])
					st.add_vertex(v[0])
	st.generate_tangents()
	return st.commit()

## Extrude a closed 2D shape (in XY) along Z, centred
static func extrude(shape: PackedVector2Array, depth: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := shape.size()
	var hz := depth * 0.5
	var tris := Geometry2D.triangulate_polygon(shape)
	# caps
	for side in [1.0, -1.0]:
		var z: float = hz * side
		st.set_normal(Vector3(0, 0, side))
		for t in range(0, tris.size(), 3):
			var order := [tris[t], tris[t + 1], tris[t + 2]] if side < 0.0 else [tris[t], tris[t + 2], tris[t + 1]]
			for idx in order:
				var p := shape[idx]
				st.set_uv(p)
				st.add_vertex(Vector3(p.x, p.y, z))
	# sides
	var cw := _is_clockwise(shape)
	for i in n:
		var a := shape[i]
		var b := shape[(i + 1) % n]
		var e := (b - a).normalized()
		var nrm := Vector3(e.y, -e.x, 0) if not cw else Vector3(-e.y, e.x, 0)
		var q := [Vector3(a.x, a.y, -hz), Vector3(b.x, b.y, -hz), Vector3(b.x, b.y, hz), Vector3(a.x, a.y, hz)]
		var tri_list := [[0, 1, 2], [0, 2, 3]] if cw else [[0, 2, 1], [0, 3, 2]]
		for tri in tri_list:
			for idx in tri:
				st.set_normal(nrm)
				st.set_uv(Vector2(float(i) / n, q[idx].z))
				st.add_vertex(q[idx])
	st.generate_tangents()
	return st.commit()

static func _is_clockwise(shape: PackedVector2Array) -> bool:
	var s := 0.0
	for i in shape.size():
		var a := shape[i]
		var b := shape[(i + 1) % shape.size()]
		s += (b.x - a.x) * (b.y + a.y)
	return s > 0.0

## A rectangular-section band that follows a list of 3D points (fender flares, trims)
static func band(points: Array, normals: Array, width: float, thick: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := points.size()
	var ring := []
	for i in n:
		var p: Vector3 = points[i]
		var out: Vector3 = normals[i]
		var t: Vector3 = (points[mini(i + 1, n - 1)] - points[maxi(i - 1, 0)]).normalized()
		var side := t.cross(out).normalized()
		ring.append([p - side * width * 0.5, p + side * width * 0.5, p + side * width * 0.5 + out * thick, p - side * width * 0.5 + out * thick])
	for i in n - 1:
		for k in 4:
			var a: Vector3 = ring[i][k]
			var b: Vector3 = ring[i][(k + 1) % 4]
			var c: Vector3 = ring[i + 1][(k + 1) % 4]
			var d: Vector3 = ring[i + 1][k]
			# both windings, so it looks right from either side
			for tri in [[a, b, c], [a, c, d], [a, c, b], [a, d, c]]:
				var nrm: Vector3 = (tri[2] - tri[0]).cross(tri[1] - tri[0]).normalized()
				for v in tri:
					st.set_normal(nrm)
					st.add_vertex(v)
	return st.commit()


## Merge all the small static meshes under `root` into one mesh per material (far fewer draw calls)
static func merge_static(root: Node3D) -> void:
	var groups := {}
	var originals := []
	_gather(root, root, Transform3D.IDENTITY, groups, originals, true)
	for key in groups:
		var g: Dictionary = groups[key]
		var st := SurfaceTool.new()
		for item in g.items:
			st.append_from(item[0], item[1], item[2])
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = g.mat
		mi.cast_shadow = g.shadow
		mi.layers = CAR_LAYER
		root.add_child(mi)
	for o in originals:
		o.get_parent().remove_child(o)
		o.free()

static func _gather(n: Node, root: Node3D, xf: Transform3D, groups: Dictionary, originals: Array, is_root: bool) -> void:
	for c in n.get_children():
		var cx := xf
		if c is Node3D:
			cx = xf * (c as Node3D).transform
		if c is MeshInstance3D:
			var mi: MeshInstance3D = c
			if mi.mesh != null and mi.material_override != null and mi.visible:
				for s in mi.mesh.get_surface_count():
					var fmt := (mi.mesh as ArrayMesh).surface_get_format(s) & 0xFF if mi.mesh is ArrayMesh else -1
					var key := "%d_%d_%d" % [mi.material_override.get_instance_id(), int(mi.cast_shadow), fmt]
					if not groups.has(key):
						groups[key] = {"mat": mi.material_override, "shadow": mi.cast_shadow, "items": []}
					groups[key].items.append([mi.mesh, s, cx])
				if mi.get_child_count() == 0:
					originals.append(mi)
					continue
		if c is Node3D and not (c is MeshInstance3D) and not (c is Light3D) and not (c is Label3D):
			_gather(c, root, cx, groups, originals, false)
			if _only_meshes(c):
				originals.append(c)

static func _only_meshes(n: Node) -> bool:
	for c in n.get_children():
		if not (c is MeshInstance3D) and not (_only_meshes(c) and c is Node3D and not (c is Light3D) and not (c is Label3D)):
			return false
	return true
