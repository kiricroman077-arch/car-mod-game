class_name CarBody
extends RefCounted
## Builds a smooth car body by lofting cross-sections along the car's length.
## Coordinates: x = length (rear negative, front positive), y = up (ground = 0), z = width.

const STATIONS := 150
const HALF := 16          # points in half a cross-section (bottom centre -> roof centre)
const CREASE := 7         # the shoulder line row

var spec: Dictionary
var flare := 0.0          # extra width at the wheel arches (fender flares / widebody)
var ducktail := 0.0       # raises the tail of the deck
var xs: PackedFloat32Array = PackedFloat32Array()
var rings: Array = []     # per station: PackedVector2Array of HALF (z, y) points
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

# ---------- curves ----------

static func curve(keys: Array, x: float) -> float:
	# Catmull-Rom through [x, value] keys, clamped at the ends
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
	# 0..1, highest over each wheel, used for fender flares
	var b := 0.0
	for xw in wheel_xs():
		var d: float = abs(x - xw) / (spec.wheel_r + 0.25)
		if d < 1.0:
			b = maxf(b, 0.5 + 0.5 * cos(PI * d))
	return b

func plan_factor(x: float) -> float:
	# rounds the nose and tail in top view (superellipse)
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
	# ducktail: lift the last part of the deck
	if ducktail > 0.0 and x < spec.cabin.rw_base:
		var k: float = clamp((spec.cabin.rw_base - x) / (spec.cabin.rw_base + L / 2.0), 0.0, 1.0)
		top += ducktail * k * k
		belt += ducktail * k * k * 0.85
	# wheel arches cut into the bottom
	var wr: float = spec.wheel_r + 0.045
	for xw in wheel_xs():
		var dx: float = x - xw
		if abs(dx) < wr:
			yb = maxf(yb, float(spec.wheel_r) + sqrt(wr * wr - dx * dx) * 0.98)
	yb = minf(yb, belt - 0.08)
	top = maxf(top, belt + 0.02)
	var h := belt - yb
	var hl: float = hw + (flare + float(spec.get("flare", 0.0))) * arch_bump(x)
	var gh := maxf(top - crown, belt + 0.006)
	var p := PackedVector2Array()
	p.append(Vector2(0.0, yb))
	p.append(Vector2(hl * 0.80, yb))
	p.append(Vector2(hl * 0.955, yb + 0.022))
	p.append(Vector2(hl * 0.995, yb + 0.2 * h))
	p.append(Vector2(hl, yb + 0.5 * h))
	p.append(Vector2(lerp(hl, hw, 0.65), yb + 0.8 * h))
	p.append(Vector2(hw, belt - 0.025))
	p.append(Vector2(hw * 0.985, belt))
	for k in range(1, 5):
		var t := k / 4.0
		var bulge := sin(t * PI) * 0.012
		p.append(Vector2(lerp(hw * 0.955, hwt, t) + bulge, lerp(belt + 0.004, gh, t)))
	p.append(Vector2(hwt * 0.82, top - crown * 0.55))
	p.append(Vector2(hwt * 0.55, top - crown * 0.2))
	p.append(Vector2(hwt * 0.25, top - crown * 0.03))
	p.append(Vector2(0.0, top))
	var f := plan_factor(x)
	for i in p.size():
		p[i].x *= f
	return p

# ---------- queries used to place parts ----------

func station_index(x: float) -> int:
	var best := 0
	for i in STATIONS:
		if abs(xs[i] - x) < abs(xs[best] - x):
			best = i
	return best

func side_z(x: float, y: float) -> float:
	## Half-width of the body surface at height y (lower body / shoulder only)
	var r: PackedVector2Array = section(x)
	for i in range(1, 8):
		var a := r[i - 1]; var b := r[i]
		if (y >= a.y and y <= b.y) or (y <= a.y and y >= b.y):
			var t := (y - a.y) / maxf(b.y - a.y, 0.0001)
			return lerp(a.x, b.x, t)
	return r[4].x

func top_y(x: float) -> float:
	return section(x)[HALF - 1].y

func belt_y(x: float) -> float:
	return section(x)[7].y

func bottom_y(x: float) -> float:
	return section(x)[0].y

func front_x(y: float, z: float) -> float:
	## How far forward the body surface reaches at (y, z)
	var x := L / 2.0
	while x > 0.0:
		var r := section(x)
		if y >= r[0].y and y <= r[7].y and side_z(x, y) >= abs(z):
			return x
		x -= 0.005
	return 0.0

func rear_x(y: float, z: float) -> float:
	var x := -L / 2.0
	while x < 0.0:
		var r := section(x)
		if y >= r[0].y and y <= r[7].y and side_z(x, y) >= abs(z):
			return x
		x += 0.005
	return 0.0

# ---------- mesh building ----------

func _ring_point(i: int, j: int) -> Vector3:
	# j: 0..HALF-1 up the +z side, HALF..2*HALF-2 back down the -z side
	var r: PackedVector2Array = rings[i]
	if j < HALF:
		return Vector3(xs[i], r[j].y, r[j].x)
	var k := 2 * HALF - 2 - j
	return Vector3(xs[i], r[k].y, -r[k].x)

func _half_row(j: int) -> int:
	return j if j < HALF else 2 * HALF - 2 - j

## Material slot of the quad between rows j..j+1 at stations i..i+1
## 0 = paint, 1 = glass, 2 = black trim
func quad_slot(i: int, j: int) -> int:
	var x := (xs[i] + xs[i + 1]) * 0.5
	var r := mini(_half_row(j), _half_row(j + 1))
	var c: Dictionary = spec.cabin
	var in_side: bool = x > c.rw_base + c.get("c_pillar", 0.10) and x < c.ws_base - c.get("a_pillar", 0.07)
	if r >= 8 and r <= 10 and in_side:
		if abs(x - c.b_pillar) < 0.045:
			return 2
		return 1
	if r == 7 and in_side:
		return 2
	if r >= 12:
		if x > c.ws_top + 0.02 and x < c.ws_base - 0.05:
			return 1
		if x > c.rw_base + 0.05 and x < c.roof_end - 0.02:
			return 1
	return 0

func _add_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, na: Vector3, nb: Vector3, nc: Vector3, nd: Vector3, uv_scale := 1.0, flip := false) -> void:
	var tris := [[a, b, c, na, nb, nc], [a, c, d, na, nc, nd]]
	for t in tris:
		var p0: Vector3 = t[0]; var p1: Vector3 = t[1]; var p2: Vector3 = t[2]
		var n0: Vector3 = t[3]; var n1: Vector3 = t[4]; var n2: Vector3 = t[5]
		var fn := (p1 - p0).cross(p2 - p0)
		var outward := (n0 + n1 + n2)
		if flip:
			outward = -outward
		# Godot treats clockwise triangles as front-facing
		if fn.dot(outward) > 0.0:
			var tp := p1; p1 = p2; p2 = tp
			var tn := n1; n1 = n2; n2 = tn
		for k in 3:
			var p: Vector3 = [p0, p1, p2][k]
			var n: Vector3 = [n0, n1, n2][k]
			st.set_normal(-n if flip else n)
			st.set_uv(Vector2(p.x, p.z + p.y) * uv_scale)
			st.add_vertex(p)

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
			if n.length() < 1e-6:
				n = p - center
			if n.dot(p - center) < 0.0:
				n = -n
			# at the very ends the surface faces forward/back
			if i == 0: n = n.lerp(Vector3(-1, 0, 0), 0.5)
			if i == STATIONS - 1: n = n.lerp(Vector3(1, 0, 0), 0.5)
			row.append(n.normalized())
		out.append(row)
	return out

## Returns three meshes: paint, glass, trim (any may be empty)
func build_shell() -> Array:
	var cols := 2 * HALF - 1
	var N := _normals()
	var sts := [SurfaceTool.new(), SurfaceTool.new(), SurfaceTool.new()]
	for st in sts:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in STATIONS - 1:
		for j in cols - 1:
			var slot := quad_slot(i, j)
			var n0: Vector3 = N[i][j]; var n1: Vector3 = N[i + 1][j]; var n2: Vector3 = N[i + 1][j + 1]; var n3: Vector3 = N[i][j + 1]
			# sharpen the shoulder line: use this quad's own direction at the crease row
			for k in [[j, 0], [j + 1, 1]]:
				var jj: int = k[0]
				if _half_row(jj) == CREASE:
					var other := j + 1 if k[1] == 0 else j
					var a: Vector3 = _ring_point(i, other) - _ring_point(i, jj)
					var t: Vector3 = _ring_point(i + 1, jj) - _ring_point(i, jj)
					var fn: Vector3 = t.cross(a).normalized()
					var center := Vector3(xs[i], (rings[i][0].y + rings[i][HALF - 1].y) * 0.5, 0.0)
					if fn.dot(_ring_point(i, jj) - center) < 0.0:
						fn = -fn
					if k[1] == 0:
						n0 = (N[i][jj] + fn * 1.5).normalized(); n1 = (N[i + 1][jj] + fn * 1.5).normalized()
					else:
						n3 = (N[i][jj] + fn * 1.5).normalized(); n2 = (N[i + 1][jj] + fn * 1.5).normalized()
			_add_quad(sts[slot], _ring_point(i, j), _ring_point(i + 1, j), _ring_point(i + 1, j + 1), _ring_point(i, j + 1), n0, n1, n2, n3)
	var meshes := []
	for st in sts:
		st.generate_tangents()
		meshes.append(st.commit())
	return meshes

## Dark inner surface (seen through the windows and inside the wheel arches)
func build_interior() -> ArrayMesh:
	var cols := 2 * HALF - 1
	var N := _normals()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var inset := 0.025
	for i in STATIONS - 1:
		for j in cols - 1:
			var r := mini(_half_row(j), _half_row(j + 1))
			var slot := quad_slot(i, j)
			if slot == 1:
				continue
			if r >= 8 and r <= 10:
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
	var N := _normals()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in STATIONS - 1:
		if xs[i] < x0 or xs[i + 1] > x1:
			continue
		for j in cols - 1:
			if mini(_half_row(j), _half_row(j + 1)) < row0:
				continue
			_add_quad(st, _ring_point(i, j) + N[i][j] * lift, _ring_point(i + 1, j) + N[i + 1][j] * lift,
				_ring_point(i + 1, j + 1) + N[i + 1][j + 1] * lift, _ring_point(i, j + 1) + N[i][j + 1] * lift,
				N[i][j], N[i + 1][j], N[i + 1][j + 1], N[i][j + 1], 3.0)
	st.generate_tangents()
	return st.commit()
