class_name CarBody
extends RefCounted
## Builds a smooth car body by lofting cross-sections along the car's length.
## Coordinates: x = length (rear negative, front positive), y = up (ground = 0), z = width.

const STATIONS := 220
const HALF := 19          # points in half a cross-section (bottom centre -> roof centre)
const CHAR_ROW := 7       # door character line
const BELT := 10          # shoulder / belt line
const GH_TOP := 14        # top of the side windows (roof edge)
const CREASES := [7, 10]

# material slots
enum { PAINT, GLASS, TRIM, HEAD_LENS, TAIL_LENS, GRILLE, UNDER, INTAKE }
const SLOT_COUNT := 8

var spec: Dictionary
var flare := 0.0
var ducktail := 0.0
var xs: PackedFloat32Array = PackedFloat32Array()
var rings: Array = []
var normals: Array = []
var slots: Array = []
var L: float

func _init(car_spec: Dictionary, flare_amount := 0.0, ducktail_amount := 0.0) -> void:
	spec = car_spec
	flare = flare_amount
	ducktail = ducktail_amount
	L = spec.length
	for i in STATIONS:
		var u := float(i) / (STATIONS - 1)
		var x := -L / 2.0 + L * (0.5 - 0.5 * cos(PI * u))  # denser near the ends
		xs.append(x)
		rings.append(section(x))
	normals = _normals()
	var cols := 2 * HALF - 1
	for i in STATIONS - 1:
		var row := PackedInt32Array()
		for j in cols - 1:
			row.append(_compute_slot(i, j))
		slots.append(row)

# ---------- curves ----------

static func curve(keys: Array, x: float) -> float:
	var n := keys.size()
	if x <= keys[0][0]:
		return keys[0][1]
	if x >= keys[n - 1][0]:
		return keys[n - 1][1]
	var i := 0
	while i < n - 2 and x > keys[i + 1][0]:
		i += 1
	var x0: float = keys[max(i - 1, 0)][0]; var y0: float = keys[max(i - 1, 0)][1]
	var x1: float = keys[i][0]; var y1: float = keys[i][1]
	var x2: float = keys[i + 1][0]; var y2: float = keys[i + 1][1]
	var x3: float = keys[min(i + 2, n - 1)][0]; var y3: float = keys[min(i + 2, n - 1)][1]
	var t := (x - x1) / maxf(x2 - x1, 0.0001)
	var m1 := (y2 - y0) / maxf(x2 - x0, 0.0001) * (x2 - x1)
	var m2 := (y3 - y1) / maxf(x3 - x1, 0.0001) * (x2 - x1)
	if i == 0: m1 = (y2 - y1)
	if i == n - 2: m2 = (y2 - y1)
	var t2 := t * t
	var t3 := t2 * t
	return (2 * t3 - 3 * t2 + 1) * y1 + (t3 - 2 * t2 + t) * m1 + (-2 * t3 + 3 * t2) * y2 + (t3 - t2) * m2

func wheel_xs() -> Array:
	return [spec.wheelbase / 2.0 + spec.get("wheel_shift", 0.0), -spec.wheelbase / 2.0 + spec.get("wheel_shift", 0.0)]

func arch_bump(x: float) -> float:
	var b := 0.0
	for xw in wheel_xs():
		var d: float = abs(x - xw) / (spec.wheel_r + 0.28)
		if d < 1.0:
			b = maxf(b, 0.5 + 0.5 * cos(PI * d))
	return b

func plan_factor(x: float) -> float:
	var f := 1.0
	var fr: float = spec.nose_r
	var tr: float = spec.tail_r
	if x > L / 2.0 - fr:
		var d: float = clamp((x - (L / 2.0 - fr)) / fr, 0.0, 1.0)
		f = pow(maxf(1.0 - pow(d, spec.nose_p), 0.0), 1.0 / spec.nose_p)
	elif x < -L / 2.0 + tr:
		var d: float = clamp(((-L / 2.0 + tr) - x) / tr, 0.0, 1.0)
		f = pow(maxf(1.0 - pow(d, spec.tail_p), 0.0), 1.0 / spec.tail_p)
	return f

func section(x: float) -> PackedVector2Array:
	var yb := curve(spec.bottom, x)
	var belt := curve(spec.belt, x)
	var top := curve(spec.top, x)
	var hw := curve(spec.hw, x)
	var hwt := curve(spec.hwt, x)
	var crown: float = spec.crown
	if ducktail > 0.0 and x < spec.cabin.rw_base:
		var k: float = clamp((spec.cabin.rw_base - x) / (spec.cabin.rw_base + L / 2.0), 0.0, 1.0)
		top += ducktail * k * k
		belt += ducktail * k * k * 0.85
	var wr: float = spec.wheel_r + 0.05
	for xw in wheel_xs():
		var dx: float = x - xw
		if abs(dx) < wr:
			yb = maxf(yb, float(spec.wheel_r) + sqrt(wr * wr - dx * dx) * 0.985)
	yb = minf(yb, belt - 0.1)
	top = maxf(top, belt + 0.02)
	var h := belt - yb
	var bump := arch_bump(x)
	var hl: float = hw + (flare + float(spec.get("flare", 0.0))) * bump
	var gh := maxf(top - crown, belt + 0.006)
	var p := PackedVector2Array()
	p.append(Vector2(0.0, yb))                                   # 0 underside centre
	p.append(Vector2(hl * 0.80, yb))                             # 1
	p.append(Vector2(hl * 0.925, yb + 0.012))                    # 2 rocker bottom edge
	p.append(Vector2(hl * 0.958, yb + 0.06 * h))                 # 3 rocker
	p.append(Vector2(hl * 0.962, yb + 0.15 * h))                 # 4 rocker top (door bottom)
	p.append(Vector2(hl * 0.99, yb + 0.22 * h))                  # 5
	p.append(Vector2(hl, yb + 0.45 * h))                         # 6 widest point
	p.append(Vector2(hl * 0.998, yb + 0.62 * h))                 # 7 character line
	p.append(Vector2(lerp(hl, hw, 0.6) * 0.99, yb + 0.8 * h))    # 8
	p.append(Vector2(hw, belt - 0.022))                          # 9
	p.append(Vector2(hw * 0.986, belt))                          # 10 shoulder crease
	for k in range(1, 5):                                        # 11..14 side glass / hood edge
		var t := k / 4.0
		var bulge := sin(t * PI) * 0.01
		p.append(Vector2(lerp(hw * 0.955, hwt, t) + bulge, lerp(belt + 0.004, gh, t)))
	p.append(Vector2(hwt * 0.84, top - crown * 0.55))            # 15
	p.append(Vector2(hwt * 0.58, top - crown * 0.2))             # 16
	p.append(Vector2(hwt * 0.28, top - crown * 0.04))            # 17
	p.append(Vector2(0.0, top))                                  # 18 roof centre
	var f := plan_factor(x)
	for i in p.size():
		p[i].x *= f
	return p

# ---------- queries used to place parts ----------

func side_z(x: float, y: float) -> float:
	var r: PackedVector2Array = section(x)
	for i in range(1, BELT + 1):
		var a := r[i - 1]; var b := r[i]
		if (y >= a.y and y <= b.y) or (y <= a.y and y >= b.y):
			var t := (y - a.y) / maxf(b.y - a.y, 0.0001)
			return lerp(a.x, b.x, t)
	return r[6].x

func top_y(x: float) -> float:
	return section(x)[HALF - 1].y

func belt_y(x: float) -> float:
	return section(x)[BELT].y

func bottom_y(x: float) -> float:
	return section(x)[0].y

func front_x(y: float, z: float) -> float:
	var x := L / 2.0
	while x > 0.0:
		var r := section(x)
		if y >= r[0].y and y <= r[BELT].y and side_z(x, y) >= abs(z):
			return x
		x -= 0.004
	return 0.0

func rear_x(y: float, z: float) -> float:
	var x := -L / 2.0
	while x < 0.0:
		var r := section(x)
		if y >= r[0].y and y <= r[BELT].y and side_z(x, y) >= abs(z):
			return x
		x += 0.004
	return 0.0

# ---------- mesh building ----------

func _ring_point(i: int, j: int) -> Vector3:
	var r: PackedVector2Array = rings[i]
	if j < HALF:
		return Vector3(xs[i], r[j].y, r[j].x)
	var k := 2 * HALF - 2 - j
	return Vector3(xs[i], r[k].y, -r[k].x)

func _half_row(j: int) -> int:
	return j if j < HALF else 2 * HALF - 2 - j

func _in_box(p: Vector3, b: Array) -> bool:
	return p.x >= b[0] and p.x <= b[1] and p.y >= b[2] and p.y <= b[3] and abs(p.z) >= b[4] and abs(p.z) <= b[5]

func quad_slot(i: int, j: int) -> int:
	return slots[i][j]

func _compute_slot(i: int, j: int) -> int:
	var x := (xs[i] + xs[i + 1]) * 0.5
	var r := mini(_half_row(j), _half_row(j + 1))
	var c: Dictionary = spec.cabin
	var center := (_ring_point(i, j) + _ring_point(i + 1, j + 1)) * 0.5
	for reg in spec.get("regions", []):
		if _in_box(center, reg.box):
			return reg.slot
	if r == 0:
		return UNDER
	var in_side: bool = x > c.rw_base + c.get("c_pillar", 0.10) and x < c.ws_base - c.get("a_pillar", 0.07)
	if r >= BELT + 1 and r <= GH_TOP - 1 and in_side:
		if abs(x - c.b_pillar) < 0.05:
			return TRIM
		return GLASS
	if r == BELT and in_side:
		return TRIM
	if r >= GH_TOP + 1:
		if x > c.ws_top + 0.025 and x < c.ws_base - 0.06:
			return GLASS
		if x > c.rw_base + 0.06 and x < c.roof_end - 0.025:
			return GLASS
	return PAINT

func _add_tri(st: SurfaceTool, p: Array, n: Array, outward: Vector3, uv_scale: float) -> void:
	var p0: Vector3 = p[0]; var p1: Vector3 = p[1]; var p2: Vector3 = p[2]
	var n0: Vector3 = n[0]; var n1: Vector3 = n[1]; var n2: Vector3 = n[2]
	if (p1 - p0).cross(p2 - p0).dot(outward) > 0.0:
		var tp := p1; p1 = p2; p2 = tp
		var tn := n1; n1 = n2; n2 = tn
	var pts := [p0, p1, p2]
	var nrm := [n0, n1, n2]
	for k in 3:
		var pp: Vector3 = pts[k]
		st.set_normal(nrm[k])
		st.set_uv(Vector2(pp.x, pp.z + pp.y) * uv_scale)
		st.add_vertex(pp)

func _add_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, na: Vector3, nb: Vector3, nc: Vector3, nd: Vector3, uv_scale := 1.0, flip := false) -> void:
	var out := na + nb + nc + nd
	if flip:
		out = -out
		na = -na; nb = -nb; nc = -nc; nd = -nd
	_add_tri(st, [a, b, c], [na, nb, nc], out, uv_scale)
	_add_tri(st, [a, c, d], [na, nc, nd], out, uv_scale)

func _normals() -> Array:
	var cols := 2 * HALF - 1
	var out := []
	for i in STATIONS:
		var row := []
		for j in cols:
			var p := _ring_point(i, j)
			var pi := _ring_point(maxi(i - 1, 0), j); var ni := _ring_point(mini(i + 1, STATIONS - 1), j)
			var pj := _ring_point(i, maxi(j - 1, 0)); var nj := _ring_point(i, mini(j + 1, cols - 1))
			var n := (ni - pi).cross(nj - pj)
			var center := Vector3(p.x, (rings[i][0].y + rings[i][HALF - 1].y) * 0.5, 0.0)
			if n.length() < 1e-7:
				n = p - center
			if n.dot(p - center) < 0.0:
				n = -n
			if i == 0: n = n.lerp(Vector3(-1, 0, 0), 0.5)
			if i == STATIONS - 1: n = n.lerp(Vector3(1, 0, 0), 0.5)
			row.append(n.normalized())
		out.append(row)
	return out

## normals for one quad, with crisp creases
func _quad_normals(i: int, j: int) -> Array:
	var N := normals
	var res := [N[i][j], N[i + 1][j], N[i + 1][j + 1], N[i][j + 1]]
	for k in [[j, 0], [j + 1, 1]]:
		var jj: int = k[0]
		if _half_row(jj) in CREASES:
			var other: int = j + 1 if k[1] == 0 else j
			var a := _ring_point(i, other) - _ring_point(i, jj)
			var t := _ring_point(mini(i + 1, STATIONS - 1), jj) - _ring_point(i, jj)
			var fn := t.cross(a).normalized()
			var nij: Vector3 = N[i][jj]
			if fn.dot(nij) < 0.0:
				fn = -fn
			var na: Vector3 = (nij + fn * 1.6).normalized()
			var nb: Vector3 = (N[i + 1][jj] + fn * 1.6).normalized()
			if k[1] == 0:
				res[0] = na; res[1] = nb
			else:
				res[3] = na; res[2] = nb
	return res

## One mesh per material slot
func build_shell() -> Array:
	var cols := 2 * HALF - 1
	var sts := []
	for k in SLOT_COUNT:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		sts.append(st)
	for i in STATIONS - 1:
		for j in cols - 1:
			var slot := quad_slot(i, j)
			var n := _quad_normals(i, j)
			_add_quad(sts[slot], _ring_point(i, j), _ring_point(i + 1, j), _ring_point(i + 1, j + 1), _ring_point(i, j + 1), n[0], n[1], n[2], n[3])
	var meshes := []
	for st in sts:
		st.generate_tangents()
		meshes.append(st.commit())
	return meshes

## A copy of the quads of one slot, pushed inward (lamp housings, grille backing)
func build_inset(slot: int, depth: float, flip := false) -> ArrayMesh:
	var cols := 2 * HALF - 1
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var N := normals
	for i in STATIONS - 1:
		for j in cols - 1:
			if quad_slot(i, j) != slot:
				continue
			var a: Vector3 = _ring_point(i, j) - N[i][j] * depth
			var b: Vector3 = _ring_point(i + 1, j) - N[i + 1][j] * depth
			var c: Vector3 = _ring_point(i + 1, j + 1) - N[i + 1][j + 1] * depth
			var d: Vector3 = _ring_point(i, j + 1) - N[i][j + 1] * depth
			_add_quad(st, a, b, c, d, N[i][j], N[i + 1][j], N[i + 1][j + 1], N[i][j + 1], 4.0, flip)
	st.generate_tangents()
	return st.commit()

## Dark inner surface (seen through the windows and inside the wheel arches)
func build_interior() -> ArrayMesh:
	var cols := 2 * HALF - 1
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var N := normals
	var inset := 0.03
	for i in STATIONS - 1:
		for j in cols - 1:
			var r := mini(_half_row(j), _half_row(j + 1))
			var slot := quad_slot(i, j)
			if slot == GLASS or slot == HEAD_LENS or slot == TAIL_LENS or slot == GRILLE or slot == INTAKE:
				continue
			if r >= BELT + 1 and r <= GH_TOP - 1:
				continue
			var a: Vector3 = _ring_point(i, j) - N[i][j] * inset
			var b: Vector3 = _ring_point(i + 1, j) - N[i + 1][j] * inset
			var c: Vector3 = _ring_point(i + 1, j + 1) - N[i + 1][j + 1] * inset
			var d: Vector3 = _ring_point(i, j + 1) - N[i][j + 1] * inset
			_add_quad(st, a, b, c, d, N[i][j], N[i + 1][j], N[i + 1][j + 1], N[i][j + 1], 1.0, true)
	return st.commit()

## A thin raised copy of part of the top surface (hood or roof panel)
func build_patch(x0: float, x1: float, row0: int, lift := 0.004) -> ArrayMesh:
	var cols := 2 * HALF - 1
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var N := normals
	for i in STATIONS - 1:
		if xs[i] < x0 or xs[i + 1] > x1:
			continue
		for j in cols - 1:
			if mini(_half_row(j), _half_row(j + 1)) < row0:
				continue
			if quad_slot(i, j) != PAINT:
				continue
			var a: Vector3 = _ring_point(i, j) + N[i][j] * lift
			var b: Vector3 = _ring_point(i + 1, j) + N[i + 1][j] * lift
			var c: Vector3 = _ring_point(i + 1, j + 1) + N[i + 1][j + 1] * lift
			var d: Vector3 = _ring_point(i, j + 1) + N[i][j + 1] * lift
			_add_quad(st, a, b, c, d, N[i][j], N[i + 1][j], N[i + 1][j + 1], N[i][j + 1], 3.0)
	st.generate_tangents()
	return st.commit()

## Surface points and normals of one region, per side (used to place lamp internals)
func region_center(slot: int, side: float) -> Array:
	var cols := 2 * HALF - 1
	var sum := Vector3.ZERO
	var nsum := Vector3.ZERO
	var n := 0
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for i in STATIONS - 1:
		for j in cols - 1:
			if quad_slot(i, j) != slot:
				continue
			var p := _ring_point(i, j)
			if p.z * side < 0.0:
				continue
			sum += p
			nsum += normals[i][j]
			lo = lo.min(p)
			hi = hi.max(p)
			n += 1
	if n == 0:
		return []
	return [sum / n, nsum.normalized(), lo, hi]
