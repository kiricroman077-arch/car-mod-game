class_name Garage
extends RefCounted
## The garage: room, props, lights, reflections and post-processing.

const W := 14.0
const D := 12.0
const H := 4.4

static func build(parent: Node3D) -> Dictionary:
	var room := Node3D.new()
	room.name = "Garage"
	parent.add_child(room)

	# ----- environment / post-processing -----
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("0c0c0e")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("3a3b40")
	env.ambient_light_energy = 0.35
	env.reflected_light_source = Environment.REFLECTION_SOURCE_BG
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.tonemap_white = 6.0
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 2.2
	env.ssao_detail = 0.6
	env.ssil_enabled = true
	env.ssil_intensity = 0.8
	env.ssr_enabled = true
	env.ssr_max_steps = 96
	env.ssr_fade_in = 0.15
	env.ssr_fade_out = 2.0
	env.ssr_depth_tolerance = 0.3
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.05
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.008
	env.volumetric_fog_albedo = Color("d8d4cc")
	env.volumetric_fog_length = 24.0
	var we := WorldEnvironment.new()
	we.environment = env
	room.add_child(we)

	# ----- floor: polished concrete with tiles -----
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_texture = _floor_texture()
	floor_mat.roughness = 0.42
	floor_mat.roughness_texture = Mats.noise_tex(512, 0.4, Color(0.55, 0.55, 0.55), Color(1, 1, 1))
	floor_mat.normal_enabled = true
	floor_mat.normal_texture = Mats.noise_normal(512, 0.6, 1.0)
	floor_mat.normal_scale = 0.05
	floor_mat.uv1_scale = Vector3(W / 4.0, D / 4.0, 1)
	var fm := PlaneMesh.new()
	fm.size = Vector2(W, D)
	_add(room, fm, floor_mat, Vector3.ZERO)

	# bay markings
	var yellow := Mats.std(Color("d8ae1e"), 0.55)
	for r in [[Vector3(0, 0.002, 3.2), Vector2(6.6, 0.09)], [Vector3(0, 0.002, -3.2), Vector2(6.6, 0.09)], [Vector3(3.3, 0.002, 0), Vector2(0.09, 6.4)], [Vector3(-3.3, 0.002, 0), Vector2(0.09, 6.4)]]:
		var pm := PlaneMesh.new()
		pm.size = r[1]
		_add(room, pm, yellow, r[0])

	# ----- walls -----
	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_texture = _wall_texture()
	wall_mat.roughness = 0.9
	wall_mat.normal_enabled = true
	wall_mat.normal_texture = Mats.noise_normal(256, 4.0, 2.0)
	wall_mat.normal_scale = 0.4
	wall_mat.uv1_scale = Vector3(6, 2, 1)
	_wall(room, Vector3(0, H / 2, -D / 2), Vector3(0, 0, 0), Vector2(W, H), wall_mat)
	_wall(room, Vector3(0, H / 2, D / 2), Vector3(0, PI, 0), Vector2(W, H), wall_mat)
	_wall(room, Vector3(-W / 2, H / 2, 0), Vector3(0, PI / 2, 0), Vector2(D, H), wall_mat)
	_wall(room, Vector3(W / 2, H / 2, 0), Vector3(0, -PI / 2, 0), Vector2(D, H), wall_mat)
	var ceil := PlaneMesh.new()
	ceil.size = Vector2(W, D)
	_add(room, ceil, Mats.std(Color("26272a"), 0.95), Vector3(0, H, 0), Vector3(PI, 0, 0))
	# dark lower band and skirting
	var band := Mats.std(Color("2a2c30"), 0.6, 0.1)
	_box(room, Vector3(W, 1.1, 0.05), band, Vector3(0, 0.55, -D / 2 + 0.025))
	_box(room, Vector3(0.05, 1.1, D), band, Vector3(-W / 2 + 0.025, 0.55, 0))
	_box(room, Vector3(0.05, 1.1, D), band, Vector3(W / 2 - 0.025, 0.55, 0))

	# ----- roll-up door on the right -----
	var door_mat := StandardMaterial3D.new()
	door_mat.albedo_texture = _door_texture()
	door_mat.metallic = 0.6
	door_mat.roughness = 0.45
	door_mat.uv1_scale = Vector3(1, 4, 1)
	_box(room, Vector3(0.06, 3.3, 4.8), door_mat, Vector3(W / 2 - 0.06, 1.65, 0.8))
	_box(room, Vector3(0.18, 0.3, 5.1), Mats.std(Color("303236"), 0.5, 0.5), Vector3(W / 2 - 0.1, 3.42, 0.8))
	for z in [-1.65, 3.25]:
		_box(room, Vector3(0.12, 3.3, 0.1), Mats.std(Color("303236"), 0.5, 0.5), Vector3(W / 2 - 0.07, 1.65, z))

	# ----- tool wall at the back -----
	var peg := StandardMaterial3D.new()
	peg.albedo_texture = _peg_texture()
	peg.roughness = 0.85
	_box(room, Vector3(4.2, 1.7, 0.03), peg, Vector3(-2.6, 2.15, -D / 2 + 0.07))
	var steel := Mats.std(Color("b6bac0"), 0.3, 1.0)
	for i in 10:
		var len := 0.16 + i * 0.03
		var x := -4.45 + i * 0.16
		_box(room, Vector3(0.024, len, 0.012), steel, Vector3(x, 2.65 - len / 2, -D / 2 + 0.1))
		var t := TorusMesh.new()
		t.inner_radius = 0.014
		t.outer_radius = 0.03
		_add(room, t, steel, Vector3(x, 2.67, -D / 2 + 0.1), Vector3(PI / 2, 0, 0))
	var reds := Mats.std(Color("b52420"), 0.45, 0.2)
	for i in 6:
		var x := -2.75 + i * 0.13
		var h := CylinderMesh.new()
		h.top_radius = 0.019
		h.bottom_radius = 0.019
		h.height = 0.11
		_add(room, h, reds if i % 2 == 0 else Mats.std(Color("e0b51c"), 0.5), Vector3(x, 2.62, -D / 2 + 0.11))
		_box(room, Vector3(0.008, 0.17, 0.008), steel, Vector3(x, 2.48, -D / 2 + 0.11))
	for i in 2:
		_box(room, Vector3(0.03, 0.3, 0.025), Mats.std(Color("6a4a2c"), 0.7), Vector3(-1.75 + i * 0.4, 2.45, -D / 2 + 0.1))
		_box(room, Vector3(0.13, 0.045, 0.04), steel, Vector3(-1.75 + i * 0.4, 2.62, -D / 2 + 0.11))
	# tool chest
	var red := Mats.std(Color("b01e1b"), 0.32, 0.35)
	red.clearcoat_enabled = true
	_box(room, Vector3(1.8, 1.05, 0.7), red, Vector3(-2.6, 0.6, -D / 2 + 0.45))
	_box(room, Vector3(1.84, 0.05, 0.74), Mats.std(Color("26272a"), 0.4, 0.6), Vector3(-2.6, 1.15, -D / 2 + 0.45))
	for i in 7:
		var y := 0.2 + i * 0.13
		_box(room, Vector3(1.72, 0.004, 0.01), Mats.std(Color("1a1a1a"), 0.6), Vector3(-2.6, y + 0.06, -D / 2 + 0.801))
		_box(room, Vector3(1.0, 0.022, 0.03), steel, Vector3(-2.6, y + 0.02, -D / 2 + 0.81))
	_box(room, Vector3(0.6, 0.38, 0.4), red, Vector3(-2.9, 1.37, -D / 2 + 0.35))

	# workbench on the left
	var wood := Mats.std(Color("8a6340"), 0.7)
	wood.albedo_texture = Mats.noise_tex(256, 3.0, Color("7a5535"), Color("9c7048"))
	_box(room, Vector3(0.8, 0.06, 2.8), wood, Vector3(-W / 2 + 0.5, 0.94, -1.4))
	var dark_metal := Mats.std(Color("3a3c40"), 0.45, 0.7)
	for p in [Vector2(-0.32, -1.3), Vector2(0.32, -1.3), Vector2(-0.32, 1.3), Vector2(0.32, 1.3)]:
		_box(room, Vector3(0.06, 0.92, 0.06), dark_metal, Vector3(-W / 2 + 0.5 + p.x, 0.46, -1.4 + p.y))
	_box(room, Vector3(0.75, 0.03, 2.7), dark_metal, Vector3(-W / 2 + 0.5, 0.25, -1.4))
	_box(room, Vector3(0.22, 0.18, 0.32), Mats.std(Color("1f4ea8"), 0.4, 0.4), Vector3(-W / 2 + 0.55, 1.06, -0.4))
	_box(room, Vector3(0.4, 0.15, 0.24), Mats.std(Color("222326"), 0.5, 0.3), Vector3(-W / 2 + 0.5, 1.045, -1.6))
	var can := CylinderMesh.new()
	can.top_radius = 0.09
	can.bottom_radius = 0.09
	can.height = 0.28
	_add(room, can, Mats.std(Color("c93a1e"), 0.35, 0.3), Vector3(-W / 2 + 0.45, 1.11, -2.3))

	# tyre stack, oil drum, extinguisher, shop lamp
	var rubber := Mats.std(Color("161617"), 0.85)
	for i in 4:
		var tr := TorusMesh.new()
		tr.inner_radius = 0.2
		tr.outer_radius = 0.42
		tr.rings = 40
		tr.ring_segments = 16
		_add(room, tr, rubber, Vector3(5.4, 0.12 + i * 0.235, -4.6), Vector3(0, 0, 0), Vector3(1, 1.05, 1))
	var drum := CylinderMesh.new()
	drum.top_radius = 0.3
	drum.bottom_radius = 0.3
	drum.height = 0.9
	_add(room, drum, Mats.std(Color("1c4f8e"), 0.4, 0.5), Vector3(6.2, 0.45, -5.2))
	var ext := CylinderMesh.new()
	ext.top_radius = 0.1
	ext.bottom_radius = 0.1
	ext.height = 0.5
	_add(room, ext, reds, Vector3(-W / 2 + 0.25, 0.4, 2.8))

	# sign above the tool wall
	var sign := Label3D.new()
	sign.text = "GARAGE 27"
	sign.font_size = 96
	sign.pixel_size = 0.0035
	sign.outline_size = 0
	sign.modulate = Color(1.0, 0.25, 0.2) * 3.0
	sign.position = Vector3(2.6, 3.3, -D / 2 + 0.06)
	room.add_child(sign)

	# ----- turntable -----
	var plat := CylinderMesh.new()
	plat.top_radius = 3.0
	plat.bottom_radius = 3.04
	plat.height = 0.06
	plat.radial_segments = 96
	var plat_mat := Mats.std(Color("2a2c30"), 0.45, 0.7)
	plat_mat.normal_enabled = true
	plat_mat.normal_texture = Mats.noise_normal(256, 6.0, 1.0)
	plat_mat.normal_scale = 0.03
	_add(room, plat, plat_mat, Vector3(0, 0.03, 0))
	var ring := TorusMesh.new()
	ring.inner_radius = 2.99
	ring.outer_radius = 3.02
	ring.rings = 128
	_add(room, ring, Mats.std(Color("8a8d92"), 0.2, 1.0), Vector3(0, 0.06, 0))

	# ----- lights -----
	var lamp := StandardMaterial3D.new()
	lamp.albedo_color = Color.WHITE
	lamp.emission_enabled = true
	lamp.emission = Color("fff4e2")
	lamp.emission_energy_multiplier = 6.0
	var housing := Mats.std(Color("cfcfcf"), 0.4, 0.5)
	var lights := []
	for p in [Vector2(-2.3, -1.6), Vector2(2.3, -1.6), Vector2(-2.3, 1.9), Vector2(2.3, 1.9), Vector2(0.0, -4.2), Vector2(0.0, 4.2)]:
		_box(room, Vector3(0.26, 0.07, 2.0), housing, Vector3(p.x, H - 0.05, p.y))
		_box(room, Vector3(0.2, 0.02, 1.9), lamp, Vector3(p.x, H - 0.095, p.y))
		var sl := SpotLight3D.new()
		sl.position = Vector3(p.x, H - 0.15, p.y)
		sl.rotation = Vector3(-PI / 2, 0, 0)
		sl.spot_angle = 62.0
		sl.spot_range = 9.0
		sl.spot_attenuation = 0.8
		sl.light_energy = 3.2
		sl.light_color = Color("fff1de")
		sl.shadow_enabled = abs(p.y) < 3.0
		sl.shadow_blur = 2.5
		sl.light_size = 0.5
		room.add_child(sl)
		lights.append(sl)
	var key := SpotLight3D.new()
	key.position = Vector3(0.4, H - 0.2, 0.3)
	key.rotation = Vector3(-PI / 2, 0, 0)
	key.spot_angle = 40.0
	key.spot_range = 8.0
	key.light_energy = 4.0
	key.shadow_enabled = true
	key.light_size = 0.8
	key.shadow_blur = 2.0
	room.add_child(key)
	lights.append(key)
	var fill := OmniLight3D.new()
	fill.position = Vector3(0, 2.2, 5.0)
	fill.omni_range = 9.0
	fill.light_energy = 0.6
	fill.light_color = Color("dfe6ff")
	room.add_child(fill)
	lights.append(fill)

	# ----- reflections for the car paint -----
	var probe := ReflectionProbe.new()
	probe.size = Vector3(W, H, D)
	probe.position = Vector3(0, H / 2, 0)
	probe.origin_offset = Vector3(0, -H / 2 + 1.0, 0)
	probe.box_projection = true
	probe.interior = true
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.cull_mask = 1            # garage only, not the car
	probe.ambient_mode = ReflectionProbe.AMBIENT_ENVIRONMENT
	room.add_child(probe)

	return {"env": env, "lights": lights, "lamp": lamp, "probe": probe}

# ---------- helpers ----------

static func _add(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi

static func _box(parent: Node3D, size: Vector3, mat: Material, pos: Vector3) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return _add(parent, b, mat, pos)

static func _wall(parent: Node3D, pos: Vector3, rot: Vector3, size: Vector2, mat: Material) -> void:
	var q := QuadMesh.new()
	q.size = size
	_add(parent, q, mat, pos, rot)

static func _floor_texture() -> ImageTexture:
	var s := 512
	var img := Image.create(s, s, false, Image.FORMAT_RGB8)
	var n := FastNoiseLite.new()
	n.frequency = 0.012
	n.fractal_octaves = 5
	var n2 := FastNoiseLite.new()
	n2.frequency = 0.15
	for y in s:
		for x in s:
			var v := 0.37 + n.get_noise_2d(x, y) * 0.06 + n2.get_noise_2d(x, y) * 0.025
			if x < 3 or y < 3:
				v *= 0.55
			img.set_pixel(x, y, Color(v, v * 1.0, v * 1.03))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func _wall_texture() -> ImageTexture:
	var w := 256
	var h := 256
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	var n := FastNoiseLite.new()
	n.frequency = 0.05
	for y in h:
		for x in w:
			var v := 0.72 + n.get_noise_2d(x, y) * 0.04
			var row := y / 32
			var bx := (x + (16 if row % 2 == 1 else 0) * 4) % 64
			if y % 32 < 2 or bx < 2:
				v *= 0.9
			img.set_pixel(x, y, Color(v, v * 0.985, v * 0.95))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func _door_texture() -> ImageTexture:
	var img := Image.create(16, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		var t := float(y % 16) / 16.0
		var v := 0.62 - 0.25 * t
		for x in 16:
			img.set_pixel(x, y, Color(v, v * 1.01, v * 1.04))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func _peg_texture() -> ImageTexture:
	var img := Image.create(256, 128, false, Image.FORMAT_RGB8)
	img.fill(Color("7a5a3a"))
	for y in range(4, 128, 8):
		for x in range(4, 256, 8):
			img.set_pixel(x, y, Color("3a2814"))
			img.set_pixel(x + 1, y, Color("3a2814"))
			img.set_pixel(x, y + 1, Color("3a2814"))
			img.set_pixel(x + 1, y + 1, Color("3a2814"))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
