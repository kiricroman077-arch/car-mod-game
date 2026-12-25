class_name CarBuilder
extends RefCounted
## Builds a complete car (body, glass, lights, interior, wheels and all mod parts) from a spec + mod config.

const FINISHES := {
	"Gloss": {"m": 0.0, "r": 0.18, "c": 1.0, "pearl": 0.0, "flake": 0.0},
	"Metallic": {"m": 0.65, "r": 0.3, "c": 1.0, "pearl": 0.0, "flake": 1.0},
	"Pearl": {"m": 0.3, "r": 0.22, "c": 1.0, "pearl": 0.9, "flake": 0.5},
	"Candy": {"m": 0.5, "r": 0.12, "c": 1.0, "pearl": 0.25, "flake": 0.6},
	"Matte": {"m": 0.05, "r": 0.72, "c": 0.0, "pearl": 0.0, "flake": 0.0},
	"Satin": {"m": 0.3, "r": 0.45, "c": 0.3, "pearl": 0.0, "flake": 0.3},
	"Chrome": {"m": 1.0, "r": 0.05, "c": 0.0, "pearl": 0.0, "flake": 0.0},
}
const HEAD_TINTS := {"White": Color("eef4ff"), "Warm": Color("ffe2b0"), "Yellow": Color("ffcf3a"), "Ice blue": Color("a9d4ff")}
const GLOW_COLORS := {"Off": Color.BLACK, "Red": Color("ff2030"), "Blue": Color("2a6cff"), "Green": Color("2cff6a"), "Purple": Color("b040ff"), "White": Color("ffffff")}

static func defaults(spec: Dictionary) -> Dictionary:
	return {
		"paint_color": spec.paint, "finish": "Gloss", "two_tone": false, "color2": "#101012",
		"livery": "None", "livery_color": "#f4f4f0", "race_number": "27",
		"rim": "Classic 5", "rim_color": "#c9ccd1", "rim_size": 18, "rim_width": "Stock", "offset": 0.0,
		"tyre_profile": 45, "stretch": false, "white_letters": false,
		"ride_f": 0, "ride_r": 0, "camber_f": 0.0, "camber_r": 0.0,
		"caliper_color": "#c71d24", "brakes": "Stock",
		"front_bumper": "Stock", "rear_bumper": "Stock", "skirts": "Stock", "hood": "Stock", "roof": "Body colour",
		"spoiler": "None", "fenders": "Stock", "flare_color": "Body", "exhaust": "Dual", "tips": "Chrome", "mirrors": "Stock",
		"head_tint": "White", "lights_on": true, "underglow": "Off", "window_tint": 45, "grille": "Black",
		"seats": "Stock", "seat_color": "#2a2622", "roll_cage": false, "steering": "Stock", "plate": "GRG 001",
	}

var spec: Dictionary
var cfg: Dictionary
var body: CarBody
var root: Node3D
var chassis: Node3D        # everything that moves with ride height
var paint: ShaderMaterial
var glass: ShaderMaterial
var wheels := []           # {node, spin, front, side}
var head_lights := []
var head_mat: StandardMaterial3D
var tail_mat: StandardMaterial3D
var tail_inner: StandardMaterial3D
var lens_mat: ShaderMaterial
var region_mats := {}
var rim_mat: StandardMaterial3D
var cal_mat: StandardMaterial3D
var flare_mat: Material

func build(car_spec: Dictionary, config: Dictionary) -> Node3D:
	spec = car_spec
	cfg = config
	var widen := 0.0
	if cfg.fenders == "Widebody":
		widen = 0.075
	body = CarBody.new(spec, widen, 0.05 if cfg.spoiler == "Ducktail" else 0.0)
	root = Node3D.new()
	root.name = "Car"
	chassis = Node3D.new()
	root.add_child(chassis)
	_materials()
	_shell()
	_glass_trim()
	_lights()
	_side_details()
	_front_mods()
	_rear_mods()
	_skirts()
	_fenders()
	_hood_roof()
	_spoiler()
	_exhaust()
	_interior()
	_underglow()
	_wheels()
	# merge thousands of small parts into a few meshes (big speed-up)
	Geo.merge_static(chassis)
	for w in wheels:
		Geo.merge_static(w.face)
	apply_stance()
	return root

# ---------- materials ----------

func _materials() -> void:
	paint = Mats.paint_material()
	glass = Mats.glass_material()
	head_mat = Mats.std(Color("e8eef6"), 0.1, 0.0)
	head_mat.emission_enabled = true
	tail_mat = Mats.std(Color(0.55, 0.02, 0.02, 0.62), 0.04, 0.0)
	tail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tail_mat.emission_enabled = true
	tail_mat.emission = Color("ff1a14")
	tail_mat.clearcoat_enabled = true
	tail_inner = Mats.std(Color("2a0303"), 0.3, 0.2)
	tail_inner.emission_enabled = true
	tail_inner.emission = Color("ff0a04")
	tail_inner.emission_texture = Mats.led_stripes()
	tail_inner.uv1_scale = Vector3(1, 1, 1)
	var modes := {CarBody.HEAD_LENS: 1, CarBody.TAIL_LENS: 2, CarBody.GRILLE: 3, CarBody.INTAKE: 3}
	for slot in modes:
		var rm := Mats.lens_paint_material(modes[slot])
		for reg in spec.regions:
			if reg.slot == slot:
				var sh: Array = reg.shape
				rm.set_shader_parameter("shape", Vector4(sh[0], sh[1], sh[2], sh[3]))
				rm.set_shader_parameter("shape_r", reg.r)
				rm.set_shader_parameter("shape_slant", reg.slant)
		region_mats[slot] = rm
	lens_mat = Mats.glass_material()
	lens_mat.set_shader_parameter("tint", 0.04)
	lens_mat.set_shader_parameter("color", Color(0.6, 0.62, 0.65))
	rim_mat = Mats.std(Color.WHITE, 0.2, 0.9)
	cal_mat = Mats.std(Color.WHITE, 0.35, 0.2)
	cal_mat.clearcoat_enabled = true
	update_materials()

func update_materials() -> void:
	_update_paint(paint)
	for k in region_mats:
		_update_paint(region_mats[k])
		region_mats[k].set_shader_parameter("tail_glow", 0.9 if cfg.lights_on else 0.1)
	_update_rest()

func _update_paint(paint: ShaderMaterial) -> void:
	var f: Dictionary = FINISHES.get(cfg.finish, FINISHES["Gloss"])
	var c := Color(cfg.paint_color)
	if cfg.finish == "Candy":
		c = c.darkened(0.15)
		c.s = minf(c.s * 1.2, 1.0)
	paint.set_shader_parameter("base_color", c)
	paint.set_shader_parameter("color2", Color(cfg.color2))
	paint.set_shader_parameter("livery_color", Color(cfg.livery_color))
	paint.set_shader_parameter("metallic_v", f.m)
	paint.set_shader_parameter("roughness_v", f.r)
	paint.set_shader_parameter("clearcoat_v", f.c)
	paint.set_shader_parameter("pearl", f.pearl)
	paint.set_shader_parameter("flake", f.flake)
	paint.set_shader_parameter("two_tone", 1 if cfg.two_tone else 0)
	paint.set_shader_parameter("livery", ["None", "Twin stripes", "Side stripe", "Race number", "Fade", "Slashes"].find(cfg.livery))
	paint.set_shader_parameter("belt_y", body.belt_y(0.0) if body else 0.95)
	paint.set_shader_parameter("car_len", spec.length)
	paint.set_shader_parameter("door_x", (spec.cabin.ws_base + spec.cabin.b_pillar) * 0.5 - 0.05)
	var cab: Dictionary = spec.cabin
	var wx: Array = body.wheel_xs() if body else [1.3, -1.3]
	paint.set_shader_parameter("gap_door_f", cab.ws_base - 0.04)
	paint.set_shader_parameter("gap_door_r", cab.b_pillar - 0.02)
	paint.set_shader_parameter("gap_hood_x", cab.ws_base + 0.07)
	paint.set_shader_parameter("gap_trunk_x", cab.rw_base - 0.06)
	paint.set_shader_parameter("gap_hood_z", 0.70)
	paint.set_shader_parameter("gap_bumper_f", wx[0] + spec.wheel_r + 0.12)
	paint.set_shader_parameter("gap_bumper_r", wx[1] - spec.wheel_r - 0.12)
	paint.set_shader_parameter("rocker_y", body.bottom_y(0.0) + (body.belt_y(0.0) - body.bottom_y(0.0)) * 0.15 if body else 0.3)
	paint.set_shader_parameter("door_y", (body.belt_y(0.2) + body.bottom_y(0.2)) * 0.5 if body else 0.62)

func _update_rest() -> void:
	glass.set_shader_parameter("tint", 0.42 + float(cfg.window_tint) / 100.0 * 0.55)
	var tint: Color = HEAD_TINTS.get(cfg.head_tint, Color.WHITE)
	head_mat.emission = tint
	head_mat.emission_energy_multiplier = 3.5 if cfg.lights_on else 0.0
	tail_mat.emission_energy_multiplier = 0.6 if cfg.lights_on else 0.08
	tail_inner.emission_energy_multiplier = 1.6 if cfg.lights_on else 0.2
	for l in head_lights:
		l.visible = cfg.lights_on
		l.light_color = tint
	rim_mat.albedo_color = Color(cfg.rim_color)
	cal_mat.albedo_color = Color(cfg.caliper_color)

# ---------- body ----------

func _shell() -> void:
	var m := body.build_shell()
	var mats := [paint, glass, Mats.get_mat("trim"), region_mats[CarBody.HEAD_LENS], region_mats[CarBody.TAIL_LENS], region_mats[CarBody.GRILLE], Mats.get_mat("floor_dark"), region_mats[CarBody.INTAKE]]
	for k in m.size():
		var mi := Geo.add(chassis, m[k], mats[k])
		if k == CarBody.GLASS or k == CarBody.HEAD_LENS or k == CarBody.TAIL_LENS:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Geo.add(chassis, body.build_interior(), Mats.get_mat("interior"))
	_arch_lips()

func _arch_lips() -> void:
	var wr: float = spec.wheel_r + 0.05
	for xw in body.wheel_xs():
		for sd in [-1.0, 1.0]:
			var pts := []
			var nrm := []
			for k in 33:
				var a := PI * 0.02 + (PI * 0.96) * k / 32.0
				var x: float = xw + cos(a) * wr
				var y: float = spec.wheel_r + sin(a) * wr
				var z := body.side_z(x, y + 0.012)
				pts.append(Vector3(x, y + 0.006, sd * (z - 0.012)))
				nrm.append(Vector3(cos(a) * 0.15, sin(a) * 0.15, sd).normalized())
			Geo.add(chassis, Geo.band(pts, nrm, 0.022, 0.014), paint)

func _glass_trim() -> void:
	var c: Dictionary = spec.cabin
	# wipers at the base of the windscreen
	var wx: float = c.ws_base - 0.06
	var wy := body.top_y(wx) + 0.012
	for z in [-0.05, 0.42]:
		var w := Geo.box(chassis, Vector3(0.012, 0.012, 0.5), Mats.get_mat("plastic"), Vector3(wx, wy, z - 0.2))
		w.rotation.y = 0.12
	# cowl panel
	Geo.box(chassis, Vector3(0.06, 0.008, body.side_z(wx, body.belt_y(wx) - 0.02) * 1.7), Mats.get_mat("plastic"), Vector3(wx + 0.04, wy - 0.006, 0))

# ---------- lights (flush with the body, behind real lenses) ----------

func _lights() -> void:
	var L: float = spec.length
	# headlights: clear lens on the body surface, chrome reflector bowl behind it
	Geo.add(chassis, body.build_inset(CarBody.HEAD_LENS, 0.045), Mats.get_mat("reflector"))
	Geo.add(chassis, body.build_inset(CarBody.HEAD_LENS, 0.075), Mats.get_mat("trim"))
	for sd in [-1.0, 1.0]:
		var rc := body.region_center(CarBody.HEAD_LENS, sd)
		if rc.is_empty():
			continue
		var c: Vector3 = rc[0]
		var n: Vector3 = rc[1]
		var lo: Vector3 = rc[2]
		var hi: Vector3 = rc[3]
		var zin: float = minf(abs(lo.z), abs(hi.z))
		var zout: float = maxf(abs(lo.z), abs(hi.z))
		# two projectors and an LED strip, placed just behind the lens
		for k in 2:
			var z: float = sd * lerp(zin + 0.08, zout - 0.12, float(k))
			var y: float = (lo.y + hi.y) * 0.5 + 0.008
			var x := body.front_x(y, z) - 0.05
			var g := Node3D.new()
			g.position = Vector3(x, y, z)
			g.rotation.y = -sd * 0.25 * k
			chassis.add_child(g)
			Geo.cyl(g, 0.042, 0.048, 0.05, Mats.get_mat("trim"), Vector3(-0.01, 0, 0), Vector3(0, 0, PI / 2), 28)
			Geo.sphere(g, 0.034, head_mat, Vector3(0.018, 0, 0), Vector3(0.55, 1, 1))
			Geo.torus(g, 0.043, 0.005, Mats.get_mat("chrome"), Vector3(0.016, 0, 0), Vector3(0, 0, PI / 2), 28)
		var ly: float = lo.y + 0.018
		var steps := 10
		for k in steps:
			var z0: float = sd * lerp(zin + 0.02, zout - 0.05, float(k) / steps)
			var z1: float = sd * lerp(zin + 0.02, zout - 0.05, float(k + 1) / steps)
			var x0 := body.front_x(ly, z0) - 0.025
			var x1 := body.front_x(ly, z1) - 0.025
			Geo.tube(chassis, Vector3(x0, ly, z0), Vector3(x1, ly, z1), 0.006, head_mat, 6)
		var sp := SpotLight3D.new()
		sp.position = Vector3(c.x + 0.05, c.y, c.z)
		sp.rotation = Vector3(0, PI / 2 + sd * 0.05, 0)
		sp.rotate_object_local(Vector3.RIGHT, -0.08)
		sp.spot_range = 16.0
		sp.spot_angle = 32.0
		sp.spot_attenuation = 1.2
		sp.light_energy = 6.0
		chassis.add_child(sp)
		head_lights.append(sp)
		# amber indicator under the corner
		var iy: float = lo.y - 0.04
		var iz: float = sd * (zout - 0.06)
		Geo.box(chassis, Vector3(0.03, 0.025, 0.12), Mats.get_mat("amber"), Vector3(body.front_x(iy, iz) - 0.008, iy, iz)).rotation.y = -sd * 0.5
	_grille()
	_tail_lights()

func _grille() -> void:
	var L: float = spec.length
	Geo.add(chassis, body.build_inset(CarBody.GRILLE, 0.05), Mats.get_mat("floor_dark"))
	Geo.add(chassis, body.build_inset(CarBody.INTAKE, 0.05), Mats.get_mat("floor_dark"))
	# emblem
	var ey := 0.575
	Geo.cyl(chassis, 0.035, 0.035, 0.01, Mats.get_mat("chrome"), Vector3(body.front_x(ey, 0.0) - 0.005, ey, 0), Vector3(0, 0, PI / 2), 24)
	# front plate on the bumper
	var py := 0.47
	_plate(Vector3(body.front_x(py, 0.0) + 0.004, py, 0), 1.0)

func _plate(pos: Vector3, facing: float) -> void:
	var p := Node3D.new()
	p.position = pos
	p.rotation.y = 0.0 if facing > 0.0 else PI
	chassis.add_child(p)
	Geo.box(p, Vector3(0.012, 0.115, 0.5), Mats.get_mat("plate"))
	var lbl := Label3D.new()
	lbl.text = str(cfg.plate).to_upper()
	lbl.font_size = 64
	lbl.pixel_size = 0.0011
	lbl.modulate = Color("151515")
	lbl.outline_size = 0
	lbl.position = Vector3(0.008, 0.0, 0)
	lbl.rotation.y = PI / 2
	lbl.layers = Geo.CAR_LAYER
	lbl.shaded = true
	p.add_child(lbl)

func _tail_lights() -> void:
	var L: float = spec.length
	# red lens on the surface, LED strips and a dark housing behind it
	Geo.add(chassis, body.build_inset(CarBody.TAIL_LENS, 0.03), tail_inner)
	Geo.add(chassis, body.build_inset(CarBody.TAIL_LENS, 0.05), Mats.get_mat("trim"))
	for sd in [-1.0, 1.0]:
		var rc := body.region_center(CarBody.TAIL_LENS, sd)
		if rc.is_empty():
			continue
		var lo: Vector3 = rc[2]
		var hi: Vector3 = rc[3]
		var zin: float = minf(abs(lo.z), abs(hi.z))
		var zout: float = maxf(abs(lo.z), abs(hi.z))
		# reverse light segment
		var ry: float = (lo.y + hi.y) * 0.5
		var rz: float = sd * (zin + 0.08)
		Geo.box(chassis, Vector3(0.012, (hi.y - lo.y) * 0.6, 0.09), Mats.get_mat("reverse"), Vector3(body.rear_x(ry, rz) + 0.022, ry, rz))
	# rear plate and badge
	var py := 0.62
	_plate(Vector3(body.rear_x(py, 0.0) - 0.006, py, 0), -1.0)
	var by := 0.8
	var bl := Label3D.new()
	bl.text = "KAIZEN"
	bl.font_size = 48
	bl.pixel_size = 0.0012
	bl.modulate = Color(0.85, 0.86, 0.88)
	bl.outline_size = 0
	bl.shaded = true
	bl.position = Vector3(body.rear_x(by, 0.0) - 0.004, by - 0.06, 0.0)
	bl.rotation.y = -PI / 2
	bl.layers = Geo.CAR_LAYER
	chassis.add_child(bl)

# ---------- side details ----------

func _side_details() -> void:
	var c: Dictionary = spec.cabin
	var x_front: float = c.ws_base - 0.04
	var x_rear: float = c.b_pillar - 0.02
	for sd in [-1.0, 1.0]:
		# door seams follow the side surface
		for xx in [x_front, x_rear]:
			var yb := body.bottom_y(xx) + 0.04
			var yt := body.belt_y(xx) - 0.005
			for k in 6:
				var y0: float = lerp(yb, yt, k / 6.0)
				var y1: float = lerp(yb, yt, (k + 1) / 6.0)
				var z0 := body.side_z(xx, (y0 + y1) * 0.5) + 0.0015
				Geo.box(chassis, Vector3(0.005, y1 - y0, 0.004), Mats.get_mat("trim"), Vector3(xx, (y0 + y1) * 0.5, sd * z0))
		# door handle
		var hx := x_rear + 0.12
		var hy := body.belt_y(hx) - 0.07
		Geo.box(chassis, Vector3(0.14, 0.022, 0.018), Mats.get_mat("trim"), Vector3(hx, hy, sd * (body.side_z(hx, hy) + 0.006)))
		# mirror
		var mx: float = c.ws_base - 0.1
		var my := body.belt_y(mx) + 0.06
		var mz := body.side_z(mx, body.belt_y(mx) - 0.01)
		var mg := Node3D.new()
		mg.position = Vector3(mx, my, sd * (mz + 0.1))
		chassis.add_child(mg)
		var mcol: Material = Mats.get_mat("carbon") if cfg.mirrors == "Carbon" else paint
		if cfg.mirrors == "Stock":
			Geo.box(mg, Vector3(0.07, 0.03, 0.12), mcol, Vector3(0.01, -0.035, -sd * 0.06))
			Geo.sphere(mg, 0.07, mcol, Vector3.ZERO, Vector3(0.75, 0.62, 1.2))
			Geo.box(mg, Vector3(0.005, 0.07, 0.13), Mats.get_mat("chrome"), Vector3(-0.05, 0.0, 0.0))
		else:
			Geo.tube(mg, Vector3(0.03, -0.045, -sd * 0.1), Vector3(-0.01, 0.0, 0.0), 0.008, Mats.get_mat("trim"))
			Geo.sphere(mg, 0.06, mcol, Vector3.ZERO, Vector3(0.9, 0.5, 1.15))
			Geo.box(mg, Vector3(0.005, 0.055, 0.12), Mats.get_mat("chrome"), Vector3(-0.05, 0.0, 0.0))
		# side marker and fuel cap
		var smx: float = body.wheel_xs()[0] + spec.wheel_r + 0.12
		var smy := body.belt_y(smx) - 0.12
		Geo.box(chassis, Vector3(0.06, 0.02, 0.006), Mats.get_mat("amber"), Vector3(smx, smy, sd * (body.side_z(smx, smy) + 0.002)))
		if sd > 0.0:
			var fx: float = body.wheel_xs()[1] + 0.05
			var fy := body.belt_y(fx) - 0.1
			Geo.cyl(chassis, 0.06, 0.06, 0.006, Mats.get_mat("trim"), Vector3(fx, fy, body.side_z(fx, fy) + 0.002), Vector3(PI / 2, 0, 0), 24)

# ---------- front / rear bumpers ----------

func _plan_plate(x0: float, x1: float, y: float, out: float, thick: float, front: bool) -> ArrayMesh:
	# a flat plate that follows the body outline at height y, sticking out by `out`
	var pts := PackedVector2Array()
	var steps := 24
	for k in steps + 1:
		var x: float = lerp(x0, x1, float(k) / steps)
		var z := body.side_z(x, y) + out * (0.6 if not front else 1.0) * smoothstep(x0, x1, x)
		pts.append(Vector2(x, z))
	var tip := (body.front_x(y + 0.01, 0.0) + out) if front else (body.rear_x(y + 0.01, 0.0) - out)
	pts.append(Vector2(tip, 0.0))
	var poly := PackedVector2Array()
	for p in pts:
		poly.append(Vector2(p.x, p.y))
	for k in range(pts.size() - 2, -1, -1):
		poly.append(Vector2(pts[k].x, -pts[k].y))
	if not front:
		poly.reverse()
	var m := Geo.extrude(poly, thick)
	return m

func _front_mods() -> void:
	var L: float = spec.length
	var fb: String = cfg.front_bumper
	if fb == "Stock":
		return
	var y := body.bottom_y(L / 2.0 - 0.15) + 0.01
	var out: float = {"Sport lip": 0.035, "Aero": 0.07, "Track": 0.11}[fb]
	var plate := _plan_plate(L / 2.0 - 0.6, body.front_x(y + 0.01, 0.0) - 0.02, y, out, 0.022, true)
	var mi := Geo.add(chassis, plate, Mats.get_mat("carbon") if fb == "Track" else Mats.get_mat("plastic"), Vector3(0, y - 0.005, 0), Vector3(-PI / 2, 0, 0))
	mi.rotation = Vector3(PI / 2, 0, 0)
	if fb == "Aero" or fb == "Track":
		for sd in [-1.0, 1.0]:
			var cx := L / 2.0 - 0.12
			for k in (2 if fb == "Track" else 1):
				var cy := y + 0.1 + k * 0.07
				var cz: float = sd * (body.side_z(cx, cy) - 0.02)
				var cn := Geo.box(chassis, Vector3(0.18, 0.008, 0.08), Mats.get_mat("carbon"), Vector3(body.front_x(cy, cz) - 0.05, cy, cz + sd * 0.04))
				cn.rotation = Vector3(0, -sd * 0.5, 0.18)
		var iy := body.bottom_y(L / 2.0 - 0.1) + 0.08
		for sd in [-1.0, 1.0]:
			var iz: float = sd * 0.55
			Geo.box(chassis, Vector3(0.05, 0.12, 0.2), Mats.get_mat("floor_dark"), Vector3(body.front_x(iy, iz) - 0.02, iy, iz))
	if fb == "Track":
		var tx := body.front_x(y + 0.07, 0.35)
		Geo.torus(chassis, 0.025, 0.006, Mats.get_mat("tow"), Vector3(tx + 0.02, y + 0.07, 0.35), Vector3(0, 0, PI / 2), 16)
		for sd in [-1.0, 1.0]:
			Geo.tube(chassis, Vector3(L / 2.0, y - 0.01, sd * 0.4), Vector3(L / 2.0 - 0.12, y + 0.12, sd * 0.4), 0.006, Mats.get_mat("chrome"))

func _rear_mods() -> void:
	var L: float = spec.length
	var rb: String = cfg.rear_bumper
	var y := body.bottom_y(-L / 2.0 + 0.15) + 0.01
	if rb == "Stock":
		Geo.box(chassis, Vector3(0.25, 0.03, 1.2), Mats.get_mat("plastic"), Vector3(-L / 2.0 + 0.2, y - 0.01, 0))
		return
	var big := rb == "Race diffuser"
	var plate := _plan_plate(-L / 2.0 + 0.45, body.rear_x(y + 0.01, 0.0) + 0.02, y, 0.0, 0.02, false)
	var mi := Geo.add(chassis, plate, Mats.get_mat("carbon"), Vector3(0, y - 0.01, 0))
	mi.rotation = Vector3(PI / 2, 0, 0)
	var fins := 6 if big else 4
	for k in fins:
		var z := -0.5 + k * 1.0 / (fins - 1)
		var fh := 0.12 if big else 0.08
		var f := Geo.box(chassis, Vector3(0.45, fh, 0.01), Mats.get_mat("carbon"), Vector3(-L / 2.0 + 0.16, y - 0.02 + fh / 2.0 - 0.06, z))
		f.rotation.z = -0.12
	if big:
		var ry := y + 0.15
		Geo.box(chassis, Vector3(0.04, 0.04, 0.06), tail_mat, Vector3(body.rear_x(ry, 0.0) - 0.01, y + 0.02, 0))  # rain light

func _skirts() -> void:
	var sk: String = cfg.skirts
	var wx: Array = body.wheel_xs()
	var x0: float = wx[1] + spec.wheel_r + 0.12
	var x1: float = wx[0] - spec.wheel_r - 0.12
	var xm := (x0 + x1) * 0.5
	var y := body.bottom_y(xm)
	var z := body.side_z(xm, y + 0.03)
	for sd in [-1.0, 1.0]:
		if sk == "Stock":
			Geo.box(chassis, Vector3(x1 - x0, 0.05, 0.03), Mats.get_mat("plastic"), Vector3(xm, y + 0.02, sd * (z - 0.005)))
		elif sk == "Sport":
			Geo.box(chassis, Vector3(x1 - x0 + 0.1, 0.07, 0.05), paint, Vector3(xm, y - 0.005, sd * z))
			Geo.box(chassis, Vector3(x1 - x0 + 0.1, 0.015, 0.06), Mats.get_mat("plastic"), Vector3(xm, y - 0.04, sd * z))
		else:
			Geo.box(chassis, Vector3(x1 - x0 + 0.16, 0.08, 0.06), paint, Vector3(xm, y - 0.005, sd * (z + 0.01)))
			var blade := Geo.box(chassis, Vector3(x1 - x0 + 0.2, 0.012, 0.11), Mats.get_mat("carbon"), Vector3(xm, y - 0.05, sd * (z + 0.04)))

func _fenders() -> void:
	if cfg.fenders == "Stock":
		return
	flare_mat = Mats.get_mat("plastic") if cfg.flare_color == "Black" else paint
	var wr: float = spec.wheel_r + 0.045
	for xw in body.wheel_xs():
		for sd in [-1.0, 1.0]:
			var pts := []
			var nrm := []
			var rivets := []
			for k in 25:
				var a := PI * 0.06 + (PI * 0.88) * k / 24.0
				var x: float = xw + cos(a) * (wr + 0.02)
				var y: float = spec.wheel_r + sin(a) * (wr + 0.02)
				y = minf(y, body.belt_y(x) - 0.03)
				var z := body.side_z(x, y)
				pts.append(Vector3(x, y, sd * (z - 0.005)))
				nrm.append(Vector3(cos(a) * 0.35, sin(a) * 0.35, sd).normalized())
				if k % 4 == 2:
					rivets.append(Vector3(x, y, sd * (z + (0.05 if cfg.fenders == "Bolt-on flares" else 0.03))))
			var thick := 0.06 if cfg.fenders == "Bolt-on flares" else 0.04
			Geo.add(chassis, Geo.band(pts, nrm, 0.09, thick), flare_mat)
			if cfg.fenders == "Bolt-on flares":
				for r in rivets:
					Geo.sphere(chassis, 0.008, Mats.get_mat("rivet"), r + Vector3(0, 0, sd * 0.012))

func track_extra() -> float:
	match cfg.fenders:
		"Bolt-on flares": return 0.045
		"Widebody": return 0.075
	return 0.0

# ---------- hood / roof ----------

func _hood_roof() -> void:
	var c: Dictionary = spec.cabin
	var L: float = spec.length
	var hood: String = cfg.hood
	var hx0: float = c.ws_base + 0.06
	var hx1 := L / 2.0 - 0.2
	if hood == "Carbon" or hood == "Carbon vented":
		Geo.add(chassis, body.build_patch(hx0, hx1, 9, 0.004), Mats.get_mat("carbon"))
	if hood == "Vented" or hood == "Carbon vented":
		for sd in [-1.0, 1.0]:
			var vx := hx0 + (hx1 - hx0) * 0.6
			var vz: float = sd * 0.38
			var vy := body.top_y(vx) - 0.008
			var v := Node3D.new()
			v.position = Vector3(vx, vy, vz)
			v.rotation.z = -0.06
			chassis.add_child(v)
			Geo.box(v, Vector3(0.36, 0.012, 0.22), Mats.get_mat("floor_dark"))
			for k in 6:
				var sl := Geo.box(v, Vector3(0.02, 0.016, 0.21), Mats.get_mat("trim"), Vector3(-0.15 + k * 0.06, 0.006, 0))
				sl.rotation.z = 0.5
	if hood == "Scoop":
		var sx := hx0 + (hx1 - hx0) * 0.45
		var sy := body.top_y(sx)
		var shape := PackedVector2Array([Vector2(-0.45, 0.0), Vector2(0.35, 0.0), Vector2(0.32, 0.09), Vector2(0.1, 0.1), Vector2(-0.45, 0.02)])
		var sc := Geo.add(chassis, Geo.extrude(shape, 0.5), paint, Vector3(sx, sy - 0.02, 0))
		Geo.box(chassis, Vector3(0.02, 0.07, 0.42), Mats.get_mat("floor_dark"), Vector3(sx + 0.34, sy + 0.035, 0))
	var roof: String = cfg.roof
	if roof != "Body colour":
		var rm: Material = Mats.get_mat("carbon") if roof == "Carbon" else Mats.get_mat("gloss_black")
		Geo.add(chassis, body.build_patch(c.roof_end + 0.03, c.ws_top - 0.03, 11, 0.004), rm)

# ---------- spoilers ----------

func _spoiler() -> void:
	var L: float = spec.length
	var c: Dictionary = spec.cabin
	var s: String = cfg.spoiler
	var dx := -L / 2.0 + 0.16
	var dy := body.top_y(dx)
	var hw := body.side_z(dx, body.belt_y(dx) - 0.02) - 0.08
	if s == "Lip":
		var shape := PackedVector2Array([Vector2(0.12, 0.0), Vector2(-0.06, 0.0), Vector2(-0.075, 0.045)])
		Geo.add(chassis, Geo.extrude(shape, hw * 2.0), paint, Vector3(dx - 0.02, dy - 0.004, 0))
	elif s == "GT wing" or s == "Swan neck":
		var wy := dy + 0.3
		var wx := dx - 0.12
		var foil := PackedVector2Array()
		for k in 13:
			var t := float(k) / 12.0
			foil.append(Vector2(0.18 - t * 0.36, 0.045 * sin(t * PI) + 0.012))
		for k in range(12, -1, -1):
			var t := float(k) / 12.0
			foil.append(Vector2(0.18 - t * 0.36, 0.005 * sin(t * PI)))
		var wing := Geo.add(chassis, Geo.extrude(foil, hw * 2.0 + 0.2), Mats.get_mat("carbon"), Vector3(wx, wy, 0))
		wing.rotation.z = 0.1
		for sd in [-1.0, 1.0]:
			Geo.box(chassis, Vector3(0.4, 0.17, 0.012), Mats.get_mat("carbon"), Vector3(wx, wy + 0.02, sd * (hw + 0.106)))
			var uz: float = sd * (hw - 0.22)
			if s == "GT wing":
				Geo.strut(chassis, Vector2(dx + 0.12, dy - 0.01), Vector2(wx + 0.02, wy - 0.005), 0.12, 0.014, uz, Mats.get_mat("trim"))
			else:
				Geo.strut(chassis, Vector2(dx + 0.1, dy - 0.01), Vector2(wx + 0.14, wy + 0.08), 0.06, 0.014, uz, Mats.get_mat("trim"))
				Geo.strut(chassis, Vector2(wx + 0.14, wy + 0.08), Vector2(wx + 0.02, wy + 0.06), 0.05, 0.014, uz, Mats.get_mat("trim"))

# ---------- exhaust ----------

func _exhaust() -> void:
	var L: float = spec.length
	var y := body.bottom_y(-L / 2.0 + 0.2) + 0.03
	var tm: Material = {"Chrome": Mats.get_mat("chrome"), "Black": Mats.get_mat("black_chrome"), "Burnt titanium": Mats.get_mat("titanium")}.get(cfg.tips, Mats.get_mat("chrome"))
	var tips := []
	match cfg.exhaust:
		"Single": tips = [[-0.45, 0.045]]
		"Dual": tips = [[-0.45, 0.045], [0.45, 0.045]]
		"Quad": tips = [[-0.52, 0.04], [-0.4, 0.04], [0.4, 0.04], [0.52, 0.04]]
		"Center": tips = [[-0.07, 0.05], [0.07, 0.05]]
		"Big single": tips = [[0.48, 0.065]]
	for t in tips:
		var z: float = t[0]
		var r: float = t[1]
		var x := body.rear_x(y + 0.06, z) + 0.04
		Geo.cyl(chassis, r, r * 1.05, 0.2, tm, Vector3(x - 0.02, y, z), Vector3(0, 0, PI / 2), 24, false)
		Geo.cyl(chassis, r * 0.82, r * 0.82, 0.21, Mats.get_mat("floor_dark"), Vector3(x - 0.02, y, z), Vector3(0, 0, PI / 2), 20, true)
		Geo.torus(chassis, r * 0.98, 0.005, tm, Vector3(x - 0.12, y, z), Vector3(0, 0, PI / 2), 24)

# ---------- interior ----------

func _interior() -> void:
	var c: Dictionary = spec.cabin
	var floor_y := body.bottom_y(0.0) + 0.1
	var dash_x: float = c.ws_base - 0.22
	var belt := body.belt_y(dash_x)
	var inner := body.side_z(0.0, belt - 0.05) - 0.06
	# floor, dashboard, console
	Geo.box(chassis, Vector3(2.0, 0.02, inner * 2.0), Mats.get_mat("carpet"), Vector3(-0.25, floor_y, 0))
	Geo.box(chassis, Vector3(0.32, 0.18, inner * 2.0), Mats.get_mat("dash"), Vector3(dash_x, belt - 0.04, 0))
	Geo.box(chassis, Vector3(0.18, 0.05, inner * 2.0 - 0.04), Mats.get_mat("dash"), Vector3(dash_x + 0.04, belt + 0.06, 0))
	# gauge cluster (driver on the left)
	var gauge := Mats.std(Color("101010"), 0.3)
	gauge.emission_enabled = true
	gauge.emission = Color("ff6a2a")
	gauge.emission_energy_multiplier = 0.6
	for k in 2:
		Geo.cyl(chassis, 0.045, 0.045, 0.01, gauge, Vector3(dash_x - 0.13, belt + 0.03, -0.36 + (k - 0.5) * 0.1), Vector3(0, 0, PI / 2 + 0.3), 24)
	Geo.box(chassis, Vector3(0.6, 0.14, 0.2), Mats.get_mat("dash"), Vector3(dash_x - 0.35, floor_y + 0.08, 0))
	Geo.tube(chassis, Vector3(dash_x - 0.3, floor_y + 0.15, 0), Vector3(dash_x - 0.34, floor_y + 0.3, 0), 0.008, Mats.get_mat("chrome"))
	Geo.sphere(chassis, 0.022, Mats.get_mat("trim"), Vector3(dash_x - 0.34, floor_y + 0.31, 0))
	# steering wheel
	var sx := dash_x - 0.2
	var sy := belt + 0.0
	var sz := -0.36
	var racing: bool = cfg.steering == "Racing"
	var swr := 0.15 if not racing else 0.13
	var sw := Geo.torus(chassis, swr, 0.016, Mats.get_mat("trim"), Vector3(sx, sy, sz), Vector3(0, 0, PI / 2 + 0.45))
	Geo.tube(chassis, Vector3(sx, sy, sz), Vector3(dash_x + 0.02, sy - 0.09, sz), 0.022, Mats.get_mat("trim"))
	for a in ([0.0, PI * 0.5, PI] if not racing else [PI * 0.25, PI * 0.75, PI * 1.5]):
		var tip := Vector3(sx + sin(-0.45) * 0.0, sy + cos(a) * swr * 0.95, sz + sin(a) * swr * 0.95)
		Geo.tube(chassis, Vector3(sx + (0.03 if racing else 0.0), sy, sz), tip, 0.012, Mats.get_mat("trim"))
	# seats
	var seat_mat := Mats.std(Color(cfg.seat_color), 0.75)
	seat_mat.albedo_texture = Mats.noise_tex(128, 0.6, Color(0.85, 0.85, 0.85), Color(1, 1, 1))
	var seat_x: float = c.b_pillar + 0.12
	var bucket: bool = cfg.seats == "Bucket"
	for sd in [-1.0, 1.0]:
		var s := Node3D.new()
		s.position = Vector3(seat_x, floor_y + 0.02, sd * 0.36)
		chassis.add_child(s)
		Geo.box(s, Vector3(0.48, 0.12, 0.46), seat_mat, Vector3(0.05, 0.1, 0))
		var back := Node3D.new()
		back.position = Vector3(-0.17, 0.14, 0)
		back.rotation.z = 0.22
		s.add_child(back)
		var bh := 0.6 if not bucket else 0.66
		Geo.box(back, Vector3(0.12, bh, 0.46 if not bucket else 0.44), seat_mat, Vector3(0, bh / 2.0, 0))
		var bol := 0.1 if not bucket else 0.16
		for bz in [-1.0, 1.0]:
			Geo.box(back, Vector3(bol, bh * 0.75, 0.06), seat_mat, Vector3(0.03, bh * 0.4, bz * 0.22))
			Geo.box(s, Vector3(0.42, 0.05 + (0.06 if bucket else 0.0), 0.06), seat_mat, Vector3(0.05, 0.17 + (0.03 if bucket else 0.0), bz * 0.21))
		if bucket:
			for hz in [-0.08, 0.08]:
				Geo.box(back, Vector3(0.13, 0.08, 0.05), Mats.get_mat("floor_dark"), Vector3(0.0, bh - 0.12, hz))
		else:
			Geo.box(back, Vector3(0.1, 0.13, 0.26), seat_mat, Vector3(-0.01, bh + 0.08, 0))
	# rear bench
	Geo.box(chassis, Vector3(0.45, 0.14, inner * 1.7), Mats.get_mat("interior"), Vector3(c.roof_end + 0.05, floor_y + 0.12, 0))
	if cfg.roll_cage:
		_roll_cage(floor_y, inner)

func _roll_cage(floor_y: float, inner: float) -> void:
	var c: Dictionary = spec.cabin
	var m := Mats.std(Color("2b2c2e"), 0.4, 0.6)
	if cfg.paint_color:
		m = Mats.std(Color(cfg.livery_color).darkened(0.1), 0.35, 0.4)
	var hx: float = c.b_pillar - 0.05
	var roof_y := body.top_y(hx) - 0.07
	var zi := inner - 0.02
	var corners := [Vector3(hx, floor_y, -zi), Vector3(hx, roof_y - 0.03, -zi * 0.88), Vector3(hx, roof_y - 0.03, zi * 0.88), Vector3(hx, floor_y, zi)]
	for k in 3:
		Geo.tube(chassis, corners[k], corners[k + 1], 0.02, m)
	var ax: float = c.ws_base - 0.15
	var ay := body.belt_y(ax)
	for sd in [-1.0, 1.0]:
		var top := Vector3(hx + 0.02, roof_y - 0.03, sd * zi * 0.85)
		var front := Vector3(c.ws_top - 0.05, body.top_y(c.ws_top) - 0.08, sd * zi * 0.8)
		Geo.tube(chassis, top, front, 0.018, m)
		Geo.tube(chassis, front, Vector3(ax, floor_y, sd * zi), 0.018, m)
		Geo.tube(chassis, Vector3(hx, roof_y - 0.03, sd * zi * 0.88), Vector3(c.roof_end - 0.15, floor_y + 0.15, sd * zi * 0.8), 0.018, m)
		Geo.tube(chassis, Vector3(hx, floor_y + 0.25, sd * zi), Vector3(ax + 0.05, ay - 0.1, sd * zi), 0.016, m)
	Geo.tube(chassis, corners[1], Vector3(hx, floor_y, zi), 0.018, m)

func _underglow() -> void:
	var col: Color = GLOW_COLORS.get(cfg.underglow, Color.BLACK)
	if cfg.underglow == "Off":
		return
	var em := Mats.std(col, 0.2)
	em.emission_enabled = true
	em.emission = col
	em.emission_energy_multiplier = 4.0
	var wx: Array = body.wheel_xs()
	for sd in [-1.0, 1.0]:
		var xm: float = (wx[0] + wx[1]) * 0.5
		Geo.box(chassis, Vector3(1.4, 0.012, 0.012), em, Vector3(xm, body.bottom_y(xm) - 0.015, sd * 0.6))
	for p in [Vector3(0.0, 0.08, 0.0), Vector3(1.4, 0.08, 0.0), Vector3(-1.4, 0.08, 0.0)]:
		var o := OmniLight3D.new()
		o.light_color = col
		o.light_energy = 2.2
		o.omni_range = 2.6
		o.position = p
		chassis.add_child(o)

# ---------- wheels ----------

func _wheels() -> void:
	var wx: Array = body.wheel_xs()
	for i in 4:
		var front := i < 2
		var sd := 1.0 if i % 2 == 0 else -1.0
		var w := Node3D.new()
		root.add_child(w)
		var camber := Node3D.new()
		w.add_child(camber)
		var face := Node3D.new()
		camber.add_child(face)
		if sd < 0.0:
			face.rotation.y = PI
		wheels.append({"node": w, "camber": camber, "face": face, "front": front, "side": sd, "x": wx[0] if front else wx[1]})
		_build_wheel(face, front)

func wheel_dims() -> Dictionary:
	var rim_r := float(cfg.rim_size) * 0.0254 / 2.0
	var width: float = {"Narrow": 0.205, "Stock": 0.235, "Wide": 0.265, "Super wide": 0.295}.get(cfg.rim_width, 0.235)
	var side := width * float(cfg.tyre_profile) / 100.0
	if cfg.stretch:
		side *= 0.7
	var R := minf(rim_r + side, spec.wheel_r + 0.035)
	return {"rim_r": rim_r, "R": R, "w": width}

var _rim: Node3D
var _fz := 0.0
var _hub_r := 0.0

func _spoke(ang: float, length: float, wdt: float, thick: float, tilt := 0.0, z := 999.0, r0 := -1.0, dz := 0.0) -> void:
	if z > 900.0:
		z = _fz
	if r0 < 0.0:
		r0 = _hub_r
	var mid := r0 + length / 2.0
	var b := Geo.box(_rim, Vector3(length, wdt, thick), rim_mat, Vector3(cos(ang) * mid, sin(ang) * mid, z))
	b.rotation = Vector3(0, -dz, ang + tilt)

func _build_wheel(face: Node3D, front: bool) -> void:
	var d := wheel_dims()
	var rim_r: float = d.rim_r
	var R: float = d.R
	var tw: float = d.w
	var stretch: bool = cfg.stretch
	# tyre profile (radius, z) from inner side to outer side
	var bulge := 0.0 if stretch else 0.012
	var lip := 0.02 if stretch else -0.004
	var prof := PackedVector2Array([
		Vector2(rim_r + 0.004, -tw / 2.0 + lip), Vector2(rim_r + (R - rim_r) * 0.45, -tw / 2.0 - bulge), Vector2(R - 0.025, -tw / 2.0 - bulge * 0.6),
		Vector2(R - 0.004, -tw / 2.0 + 0.02), Vector2(R, -tw / 2.0 + 0.05), Vector2(R, tw / 2.0 - 0.05), Vector2(R - 0.004, tw / 2.0 - 0.02),
		Vector2(R - 0.025, tw / 2.0 + bulge * 0.6), Vector2(rim_r + (R - rim_r) * 0.45, tw / 2.0 + bulge), Vector2(rim_r + 0.004, tw / 2.0 - lip)])
	Geo.add(face, Geo.lathe(prof, 72, 6.0), Mats.get_mat("rubber"))
	if cfg.white_letters:
		var lr := rim_r + (R - rim_r) * 0.55
		for k in 28:
			if k % 14 > 9:
				continue
			var a := TAU * k / 28.0
			var lb := Geo.box(face, Vector3(0.026, 0.03, 0.004), Mats.get_mat("white"), Vector3(cos(a) * lr, sin(a) * lr, tw / 2.0 + bulge + 0.001))
			lb.rotation.z = a + PI / 2
	# barrel and lip
	var rim := Node3D.new()
	face.add_child(rim)
	var dish := 0.06 if cfg.rim == "Deep dish" else (0.035 if cfg.rim == "Steel" else 0.0)
	var barrel := Mats.std(Color("70737a"), 0.4, 0.9)
	Geo.cyl(rim, rim_r, rim_r, tw * 0.92, barrel, Vector3.ZERO, Vector3(PI / 2, 0, 0), 48, false)
	var lip_mat: Material = Mats.get_mat("chrome") if cfg.rim == "Deep dish" else rim_mat
	Geo.torus(rim, rim_r - 0.004, 0.011, lip_mat, Vector3(0, 0, tw * 0.45), Vector3(PI / 2, 0, 0), 64)
	if dish > 0.0:
		Geo.cyl(rim, rim_r - 0.004, rim_r - 0.03, dish, lip_mat, Vector3(0, 0, tw * 0.45 - dish / 2.0), Vector3(PI / 2, 0, 0), 48, false)
	var fz := tw * 0.4 - dish
	var inner := rim_r * 0.94
	var hub_r := rim_r * 0.2
	var L := inner - hub_r
	_rim = rim
	_fz = fz
	_hub_r = hub_r
	match cfg.rim:
		"Classic 5":
			for i in 5:
				_spoke(TAU * i / 5, L, 0.075, 0.03)
				_spoke(TAU * i / 5, L * 0.9, 0.025, 0.045, 0.0, fz + 0.01)
		"Twin 10":
			for i in 5:
				for o in [-0.13, 0.13]:
					_spoke(TAU * i / 5 + o, L, 0.028, 0.03, -o * 0.6)
		"Mesh":
			for i in 12:
				for t in [-0.45, 0.45]:
					_spoke(TAU * i / 12, L * 1.02, 0.013, 0.025, t)
			Geo.torus(rim, inner * 0.62, 0.008, rim_mat, Vector3(0, 0, fz), Vector3(PI / 2, 0, 0), 48)
		"Turbofan":
			Geo.cyl(rim, inner, inner, 0.02, rim_mat, Vector3(0, 0, fz - 0.012), Vector3(PI / 2, 0, 0), 48)
			for i in 16:
				_spoke(TAU * i / 16, L * 0.8, 0.02, 0.03, 0.5, fz, hub_r + 0.02)
		"Deep dish":
			for i in 6:
				_spoke(TAU * i / 6, L + 0.02, 0.055, 0.03)
		"Six spoke":
			for i in 6:
				_spoke(TAU * i / 6, L, 0.085, 0.026)
				_spoke(TAU * i / 6, L * 0.5, 0.11, 0.03)
		"Star":
			for i in 5:
				var a := TAU * i / 5
				_spoke(a, L * 0.55, 0.06, 0.032)
				for o in [-0.17, 0.17]:
					var r0 := hub_r + L * 0.5
					var b := Geo.box(rim, Vector3(L * 0.5, 0.03, 0.03), rim_mat, Vector3(cos(a + o * 0.5) * (r0 + L * 0.22), sin(a + o * 0.5) * (r0 + L * 0.22), fz))
					b.rotation.z = a + o
		"Split 7":
			for i in 7:
				_spoke(TAU * i / 7, L, 0.03, 0.028)
			Geo.torus(rim, inner - 0.01, 0.01, rim_mat, Vector3(0, 0, fz), Vector3(PI / 2, 0, 0), 56)
		"Steel":
			Geo.cyl(rim, inner, inner * 0.92, 0.03, rim_mat, Vector3(0, 0, fz - 0.01), Vector3(PI / 2, 0, 0), 48)
			for i in 8:
				var a := TAU * (i + 0.5) / 8
				Geo.cyl(rim, 0.025, 0.025, 0.04, Mats.get_mat("floor_dark"), Vector3(cos(a) * inner * 0.68, sin(a) * inner * 0.68, fz), Vector3(PI / 2, 0, 0), 16)
			Geo.cyl(rim, hub_r * 1.7, hub_r * 1.9, 0.03, Mats.get_mat("chrome"), Vector3(0, 0, fz + 0.015), Vector3(PI / 2, 0, 0), 32)
		"Cross 8":
			for i in 8:
				_spoke(TAU * i / 8, L, 0.035, 0.03, 0.0, fz - 0.02, hub_r, 0.0)
	Geo.cyl(rim, hub_r, hub_r * 1.08, 0.05, rim_mat, Vector3(0, 0, fz), Vector3(PI / 2, 0, 0), 32)
	for i in 5:
		var a := TAU * i / 5
		Geo.cyl(rim, 0.011, 0.011, 0.032, Mats.get_mat("chrome"), Vector3(cos(a) * hub_r * 0.62, sin(a) * hub_r * 0.62, fz + 0.03), Vector3(PI / 2, 0, 0), 6)
	Geo.cyl(rim, hub_r * 0.38, hub_r * 0.38, 0.012, Mats.get_mat("gloss_black"), Vector3(0, 0, fz + 0.032), Vector3(PI / 2, 0, 0), 24)
	# brakes (don't spin with the wheel in a real car, but we never spin it)
	var big: bool = cfg.brakes == "Big brake kit"
	var disc_r := rim_r * (0.86 if big else 0.76)
	Geo.cyl(face, disc_r, disc_r, 0.028, Mats.get_mat("steel"), Vector3(0, 0, -0.03), Vector3(PI / 2, 0, 0), 48)
	if cfg.brakes != "Stock":
		for i in 30:
			var a := TAU * i / 30.0
			for rr in [0.62, 0.8]:
				Geo.cyl(face, 0.005, 0.005, 0.03, Mats.get_mat("floor_dark"), Vector3(cos(a + rr) * disc_r * rr, sin(a + rr) * disc_r * rr, -0.03), Vector3(PI / 2, 0, 0), 6)
	Geo.cyl(face, disc_r * 0.45, disc_r * 0.45, 0.055, Mats.get_mat("hat"), Vector3(0, 0, -0.02), Vector3(PI / 2, 0, 0), 32)
	var cal_len := 0.2 if big else 0.14
	var ca := 0.5 if front else PI - 0.5
	var cr := disc_r * 0.86
	for k in 3:
		var a: float = ca + (k - 1) * cal_len / cr * 0.5
		var cb := Geo.box(face, Vector3(cal_len * 0.42, 0.07 if big else 0.055, 0.075), cal_mat, Vector3(cos(a) * cr, sin(a) * cr, -0.028))
		cb.rotation.z = a + PI / 2

# ---------- stance (ride height, camber, track) ----------

func apply_stance() -> void:
	var wb: float = spec.wheelbase
	var rf := float(cfg.ride_f) / 1000.0
	var rr := float(cfg.ride_r) / 1000.0
	chassis.position.y = (rf + rr) * 0.5
	chassis.rotation.z = atan2(rf - rr, wb)
	var d := wheel_dims()
	for w in wheels:
		var track: float = spec.track + track_extra() + float(cfg.offset) / 1000.0
		var node: Node3D = w.node
		node.position = Vector3(w.x, d.R, w.side * track)
		var cam := deg_to_rad(float(cfg.camber_f if w.front else cfg.camber_r))
		var cn: Node3D = w.camber
		cn.rotation.x = -w.side * cam
