extends Node3D
## Car Mod Garage: camera, menu, saving and car switching.

const PAINTS := ["#c41e24", "#e8e3d4", "#101012", "#1d3f8a", "#0f4d32", "#f2c12e", "#e36414", "#3a3c40", "#8f9399", "#6a1b9a", "#0e6e74", "#f4a7b9", "#7a5230", "#2d6a4f", "#9d0208", "#ffffff"]
const RIM_COLORS := ["#c9ccd1", "#4a4d52", "#151516", "#b8902f", "#f1f1ee", "#7a5230", "#c41e24", "#1d3f8a", "#e8b923", "#2c9c4a"]
const CAL_COLORS := ["#c71d24", "#f0c419", "#1f5fd1", "#1a1a1a", "#2c9c4a", "#b9bcc1", "#e36414", "#8e44ad"]

## The menu: category -> list of options. Types: choice, color, slider, toggle, text
const MENU := [
	["Paint", [
		["paint_color", "color", "Colour", PAINTS],
		["finish", "choice", "Finish", ["Gloss", "Metallic", "Pearl", "Candy", "Satin", "Matte", "Chrome"]],
		["two_tone", "toggle", "Two-tone roof"],
		["color2", "color", "Roof colour", PAINTS],
	]],
	["Livery", [
		["livery", "choice", "Livery", ["None", "Twin stripes", "Side stripe", "Race number", "Fade", "Slashes"]],
		["livery_color", "color", "Livery colour", PAINTS],
	]],
	["Wheels", [
		["rim", "choice", "Rim style", ["Classic 5", "Twin 10", "Mesh", "Turbofan", "Deep dish", "Six spoke", "Star", "Split 7", "Steel", "Cross 8"]],
		["rim_color", "color", "Rim colour", RIM_COLORS],
		["rim_size", "slider", "Rim size (inch)", [15, 20, 1]],
		["rim_width", "choice", "Width", ["Narrow", "Stock", "Wide", "Super wide"]],
		["offset", "slider", "Offset (mm, + = out)", [-30, 60, 5]],
	]],
	["Tyres", [
		["tyre_profile", "slider", "Sidewall profile (%)", [25, 65, 5]],
		["stretch", "toggle", "Stretched tyres"],
		["white_letters", "toggle", "White lettering"],
	]],
	["Stance", [
		["ride_f", "slider", "Ride height front (mm)", [-90, 70, 5]],
		["ride_r", "slider", "Ride height rear (mm)", [-90, 70, 5]],
		["camber_f", "slider", "Camber front (deg)", [0, 14, 0.5]],
		["camber_r", "slider", "Camber rear (deg)", [0, 14, 0.5]],
	]],
	["Brakes", [
		["brakes", "choice", "Brakes", ["Stock", "Drilled", "Big brake kit"]],
		["caliper_color", "color", "Caliper colour", CAL_COLORS],
	]],
	["Front", [
		["front_bumper", "choice", "Front bumper", ["Stock", "Sport lip", "Aero", "Track"]],
		["grille", "choice", "Grille", ["Black", "Chrome", "Body colour"]],
	]],
	["Rear", [
		["rear_bumper", "choice", "Rear bumper", ["Stock", "Diffuser", "Race diffuser"]],
		["spoiler", "choice", "Spoiler", ["None", "Lip", "Ducktail", "GT wing", "Swan neck"]],
	]],
	["Body", [
		["fenders", "choice", "Fenders", ["Stock", "Bolt-on flares", "Widebody"]],
		["flare_color", "choice", "Flare colour", ["Body", "Black"]],
		["skirts", "choice", "Side skirts", ["Stock", "Sport", "Aero"]],
		["mirrors", "choice", "Mirrors", ["Stock", "Aero", "Carbon"]],
	]],
	["Hood & Roof", [
		["hood", "choice", "Hood", ["Stock", "Vented", "Carbon", "Carbon vented", "Scoop"]],
		["roof", "choice", "Roof", ["Body colour", "Black", "Carbon"]],
	]],
	["Exhaust", [
		["exhaust", "choice", "Exhaust", ["Single", "Dual", "Quad", "Center", "Big single"]],
		["tips", "choice", "Tips", ["Chrome", "Black", "Burnt titanium"]],
	]],
	["Lights", [
		["lights_on", "toggle", "Lights on"],
		["head_tint", "choice", "Headlight tint", ["White", "Warm", "Yellow", "Ice blue"]],
		["underglow", "choice", "Underglow", ["Off", "Red", "Blue", "Green", "Purple", "White"]],
		["window_tint", "slider", "Window tint (%)", [0, 95, 5]],
	]],
	["Interior", [
		["seats", "choice", "Seats", ["Stock", "Bucket"]],
		["seat_color", "color", "Seat colour", ["#2a2622", "#101010", "#7a1d1d", "#5a3a22", "#c9b48a", "#1d2f5a"]],
		["steering", "choice", "Steering wheel", ["Stock", "Racing"]],
		["roll_cage", "toggle", "Roll cage"],
	]],
	["Model", [
		["model_flip", "toggle", "Turn the car around (if it faces backwards)"],
	]],
	["Plate", [
		["plate", "text", "Number plate"],
		["race_number", "text", "Race number"],
	]],
]
## settings that only change materials (no rebuild needed)
const MATERIAL_KEYS := ["paint_color", "finish", "two_tone", "color2", "livery", "livery_color", "rim_color", "caliper_color", "lights_on", "head_tint", "window_tint"]
## what works on imported models
const MODEL_KEYS := ["paint_color", "finish", "rim", "rim_color", "rim_size", "rim_width", "offset", "tyre_profile", "stretch", "white_letters",
	"ride_f", "ride_r", "camber_f", "camber_r", "brakes", "caliper_color", "underglow", "window_tint", "model_flip"]
const WHEEL_KEYS := ["rim", "rim_color", "rim_size", "rim_width", "offset", "tyre_profile", "stretch", "white_letters", "camber_f", "camber_r", "brakes", "caliper_color"]
const CAMERA_FOR := {"Wheels": "wheel", "Tyres": "wheel", "Brakes": "wheel", "Stance": "side", "Front": "front", "Rear": "rear", "Exhaust": "rear", "Interior": "interior", "Plate": "rear", "Hood & Roof": "top"}

var cars := []
var car_index := 0
var configs := {}
var builder: CarBuilder
var car_node: Node3D
var turntable: Node3D
var dirty := false
var materials_dirty := false
var category := 0

# camera
var cam: Camera3D
var yaw := 0.75
var pitch := 0.18
var dist := 7.2
var target := Vector3(0, 0.6, 0)
var goal_yaw := 0.75
var goal_pitch := 0.18
var goal_dist := 7.2
var goal_target := Vector3(0, 0.6, 0)
var dragging := false
var panning := false
var spin := false

# ui
var options_box: VBoxContainer
var car_label: Label
var car_sub: Label
var fps_label: Label
var cat_buttons := {}
var cat_grid: GridContainer
var race_label: Label3D
var car_prev: Button
var car_next: Button

# screenshot mode (used for automated testing)
var shot_path := ""
var shot_frames := 0

const QUALITY := ["Low", "Medium", "High", "Ultra"]
var quality := 1
var garage: Dictionary
var quality_btn: Button

func _ready() -> void:
	garage = Garage.build(self)
	turntable = Node3D.new()
	add_child(turntable)
	cam = Camera3D.new()
	cam.fov = 40.0
	cam.near = 0.05
	add_child(cam)
	var attrs := CameraAttributesPractical.new()
	attrs.dof_blur_far_enabled = false
	cam.attributes = attrs
	cars = Cars.all()
	for m in ModelCar.find_models():
		cars.append(ModelCar.spec_for(m))
	for c in cars:
		configs[c.id] = _defaults(c)
	_load()
	_parse_args()
	_build_ui()
	apply_quality()
	if cars.size() < 2:
		car_prev.visible = false
		car_next.visible = false
	_rebuild()
	_select_category(category)
	if shot_path != "":
		RenderingServer.render_loop_enabled = false

# ---------- args for automated screenshots ----------

func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot_path = a.substr(7)
		elif a.begins_with("--car="):
			car_index = int(a.substr(6))
		elif a.begins_with("--view="):
			_view(a.substr(7), true)
		elif a.begins_with("--set="):
			# --set=key:value,key:value
			for kv in a.substr(6).split(","):
				var parts := kv.split(":")
				var c: Dictionary = configs[cars[car_index].id]
				var old = c.get(parts[0])
				if typeof(old) == TYPE_BOOL:
					c[parts[0]] = parts[1] == "true"
				elif typeof(old) == TYPE_INT:
					c[parts[0]] = int(parts[1])
				elif typeof(old) == TYPE_FLOAT:
					c[parts[0]] = float(parts[1])
				else:
					c[parts[0]] = parts[1]
		elif a == "--noui":
			pass

# ---------- car ----------

func _defaults(c: Dictionary) -> Dictionary:
	var d := CarBuilder.defaults(c)
	d["model_flip"] = false
	return d

func is_model() -> bool:
	return cars[car_index].has("model_path")

func _option_allowed(key: String) -> bool:
	if key == "model_flip":
		return is_model()
	if not is_model():
		return true
	if key in WHEEL_KEYS and builder and not (builder as ModelCar).has_wheels:
		return false
	return key in MODEL_KEYS

func _visible_categories() -> Array:
	var out := []
	for i in MENU.size():
		for opt in MENU[i][1]:
			if _option_allowed(opt[0]):
				out.append(i)
				break
	return out

func cfg() -> Dictionary:
	return configs[cars[car_index].id]

func _rebuild() -> void:
	if car_node:
		car_node.queue_free()
	builder = ModelCar.new() if is_model() else CarBuilder.new()
	car_node = builder.build(cars[car_index], cfg())
	car_node.position.y = 0.06
	turntable.add_child(car_node)
	if not is_model():
		_race_number()
	car_label.text = cars[car_index].name
	car_sub.text = cars[car_index].tagline
	if is_model() and (builder as ModelCar).info != "":
		car_sub.text = (builder as ModelCar).info
	_build_categories()

func _race_number() -> void:
	if cfg().livery != "Race number":
		return
	var b := builder.body
	var c: Dictionary = cars[car_index].cabin
	var dx: float = (c.ws_base + c.b_pillar) * 0.5 - 0.05
	var dy := (b.belt_y(0.2) + b.bottom_y(0.2)) * 0.5
	for sd in [-1.0, 1.0]:
		var l := Label3D.new()
		l.text = str(cfg().race_number)
		l.font_size = 180
		l.pixel_size = 0.0016
		l.outline_size = 0
		l.modulate = Color("111111")
		l.shaded = true
		l.double_sided = false
		l.position = Vector3(dx, dy, sd * (b.side_z(dx, dy) + 0.004))
		l.rotation.y = 0.0 if sd > 0.0 else PI
		l.layers = Geo.CAR_LAYER
		builder.chassis.add_child(l)

func set_mod(key: String, value) -> void:
	cfg()[key] = value
	if key in MATERIAL_KEYS:
		materials_dirty = true
	else:
		dirty = true
	_save_later()

# ---------- frame ----------

func _process(delta: float) -> void:
	if dirty:
		dirty = false
		materials_dirty = false
		_rebuild()
	elif materials_dirty:
		materials_dirty = false
		builder.cfg = cfg()
		builder.update_materials()
	if spin:
		turntable.rotation.y += delta * 0.3
	var k := 1.0 - exp(-delta * 8.0)
	yaw = lerp_angle(yaw, goal_yaw, k)
	pitch = lerp(pitch, goal_pitch, k)
	dist = lerp(dist, goal_dist, k)
	target = target.lerp(goal_target, k)
	var off := Vector3(cos(pitch) * cos(yaw), sin(pitch), cos(pitch) * sin(yaw)) * dist
	cam.position = target + off
	cam.look_at(target, Vector3.UP)
	fps_label.text = "%d fps" % Engine.get_frames_per_second()
	if shot_path != "":
		shot_frames += 1
		if shot_frames == 20:
			RenderingServer.render_loop_enabled = true
		if shot_frames == 32:
			var img := get_viewport().get_texture().get_image()
			img.save_png(shot_path)
			get_tree().quit()

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_LEFT or e.button_index == MOUSE_BUTTON_RIGHT:
			dragging = e.pressed
		elif e.button_index == MOUSE_BUTTON_MIDDLE:
			panning = e.pressed
		elif e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			goal_dist = maxf(0.3, goal_dist * 0.9)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			goal_dist = minf(11.0, goal_dist * 1.1)
	elif e is InputEventMouseMotion:
		if dragging:
			goal_yaw += e.relative.x * 0.006
			goal_pitch = clamp(goal_pitch + e.relative.y * 0.004, -0.05, 1.45)
		elif panning:
			var right := cam.global_transform.basis.x
			goal_target += (-right * e.relative.x + Vector3.UP * e.relative.y) * 0.004 * dist / 5.0
	elif e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_F11:
			var fs := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if fs else DisplayServer.WINDOW_MODE_FULLSCREEN)
		elif e.keycode == KEY_F12:
			var dir := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
			var path := dir.path_join("car_mod_garage_%d.png" % Time.get_unix_time_from_system())
			get_viewport().get_texture().get_image().save_png(path)

func _view(vname: String, instant := false) -> void:
	var v = {
		"front": [0.75, 0.16, 6.6, Vector3(0.2, 0.6, 0)],
		"side": [1.57, 0.08, 6.4, Vector3(0, 0.55, 0)],
		"rear": [-2.4, 0.18, 6.4, Vector3(-0.2, 0.6, 0)],
		"wheel": [0.9, 0.05, 2.3, Vector3(1.35, 0.35, 0.8)],
		"top": [0.8, 1.2, 6.0, Vector3(0, 0.6, 0)],
		"interior": [PI, 0.05, 0.32, Vector3(-0.28, 1.12, -0.33)],
	}.get(vname)
	if v == null:
		return
	goal_yaw = v[0]
	goal_pitch = v[1]
	goal_dist = v[2]
	goal_target = v[3]
	if instant:
		yaw = goal_yaw
		pitch = goal_pitch
		dist = goal_dist
		target = goal_target

# ---------- UI ----------

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var theme := Theme.new()
	theme.default_font_size = 17
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.07, 0.07, 0.08, 0.88)
	panel_style.content_margin_left = 18
	panel_style.content_margin_right = 18
	panel_style.content_margin_top = 16
	panel_style.content_margin_bottom = 16
	var btn := StyleBoxFlat.new()
	btn.bg_color = Color(0.16, 0.16, 0.18)
	btn.set_corner_radius_all(6)
	btn.content_margin_left = 10
	btn.content_margin_right = 10
	btn.content_margin_top = 6
	btn.content_margin_bottom = 6
	var btn_h := btn.duplicate()
	btn_h.bg_color = Color(0.22, 0.22, 0.25)
	var btn_p := btn.duplicate()
	btn_p.bg_color = Color(0.85, 0.16, 0.18)
	theme.set_stylebox("normal", "Button", btn)
	theme.set_stylebox("hover", "Button", btn_h)
	theme.set_stylebox("pressed", "Button", btn_p)
	theme.set_stylebox("hover_pressed", "Button", btn_p)
	theme.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	theme.set_color("font_color", "Label", Color("eceae6"))

	var panel := PanelContainer.new()
	panel.theme = theme
	panel.add_theme_stylebox_override("panel", panel_style)
	panel.anchor_bottom = 1.0
	panel.offset_right = 420
	layer.add_child(panel)
	if shot_path != "" and "--noui" in OS.get_cmdline_user_args():
		panel.visible = false
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	panel.add_child(root)

	# car selector
	var head := HBoxContainer.new()
	root.add_child(head)
	var prev := Button.new()
	prev.text = "<"
	prev.visible = true
	prev.pressed.connect(func(): _switch_car(-1))
	car_prev = prev
	head.add_child(prev)
	var names := VBoxContainer.new()
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(names)
	car_label = Label.new()
	car_label.add_theme_font_size_override("font_size", 30)
	car_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	names.add_child(car_label)
	car_sub = Label.new()
	car_sub.add_theme_color_override("font_color", Color("9a9890"))
	car_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	names.add_child(car_sub)
	var next := Button.new()
	next.text = ">"
	next.visible = true
	next.pressed.connect(func(): _switch_car(1))
	car_next = next
	head.add_child(next)

	# categories
	cat_grid = GridContainer.new()
	cat_grid.columns = 3
	cat_grid.add_theme_constant_override("h_separation", 6)
	cat_grid.add_theme_constant_override("v_separation", 6)
	root.add_child(cat_grid)

	root.add_child(HSeparator.new())
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	options_box = VBoxContainer.new()
	options_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	options_box.add_theme_constant_override("separation", 12)
	scroll.add_child(options_box)

	# bottom bar
	var bottom := HBoxContainer.new()
	root.add_child(bottom)
	var spin_b := CheckButton.new()
	spin_b.text = "Turntable"
	spin_b.toggled.connect(func(on): spin = on)
	bottom.add_child(spin_b)
	quality_btn = Button.new()
	quality_btn.pressed.connect(func():
		quality = (quality + 1) % QUALITY.size()
		apply_quality()
		_save_later())
	bottom.add_child(quality_btn)
	var reset := Button.new()
	reset.text = "Reset car"
	reset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset.pressed.connect(_reset_car)
	bottom.add_child(reset)
	var hint := Label.new()
	hint.text = "Drag: orbit · Wheel: zoom · Middle-drag: pan · F11: fullscreen · F12: screenshot · Graphics button: change quality if it runs slow"
	hint.add_theme_color_override("font_color", Color("8a8880"))
	hint.add_theme_font_size_override("font_size", 13)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD
	root.add_child(hint)

	# camera buttons + fps on the right
	var views := HBoxContainer.new()
	views.theme = theme
	views.anchor_left = 1.0
	views.anchor_right = 1.0
	views.anchor_top = 1.0
	views.anchor_bottom = 1.0
	views.offset_left = -560
	views.offset_top = -56
	views.offset_right = -16
	views.offset_bottom = -14
	views.alignment = BoxContainer.ALIGNMENT_END
	layer.add_child(views)
	for v in [["Front", "front"], ["Side", "side"], ["Rear", "rear"], ["Wheel", "wheel"], ["Top", "top"], ["Interior", "interior"]]:
		var b := Button.new()
		b.text = v[0]
		b.pressed.connect(_view.bind(v[1]))
		views.add_child(b)
	fps_label = Label.new()
	fps_label.theme = theme
	fps_label.position = Vector2(440, 12)
	fps_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.5))
	layer.add_child(fps_label)
	if shot_path != "" and "--noui" in OS.get_cmdline_user_args():
		views.visible = false
		fps_label.visible = false

func _build_categories() -> void:
	if cat_grid == null:
		return
	for ch in cat_grid.get_children():
		ch.queue_free()
	cat_buttons.clear()
	for i in _visible_categories():
		var b := Button.new()
		b.text = MENU[i][0]
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_select_category.bind(i))
		cat_grid.add_child(b)
		cat_buttons[i] = b

func apply_quality() -> void:
	var env: Environment = garage.env
	var vp := get_viewport()
	env.ssao_enabled = quality >= 1
	env.ssil_enabled = quality >= 3
	env.ssr_enabled = quality >= 2
	env.ssr_max_steps = 48 if quality == 2 else 96
	env.volumetric_fog_enabled = quality >= 3
	env.glow_enabled = true
	vp.msaa_3d = Viewport.MSAA_DISABLED if quality < 2 else (Viewport.MSAA_2X if quality == 2 else Viewport.MSAA_4X)
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	vp.scaling_3d_scale = 0.6 if quality == 0 else (0.85 if quality == 1 else 1.0)
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if quality < 2 else Viewport.SCALING_3D_MODE_BILINEAR
	vp.positional_shadow_atlas_size = 2048 if quality < 2 else 4096
	var lights: Array = garage.lights
	for i in lights.size():
		var l: Light3D = lights[i]
		if l is SpotLight3D:
			var is_key := i == lights.size() - 2
			l.shadow_enabled = is_key or (quality >= 3 and i < 4) or (quality == 2 and i < 2)
	if quality_btn:
		quality_btn.text = "Graphics: " + QUALITY[quality]

func _select_category(i: int) -> void:
	if not i in _visible_categories():
		i = _visible_categories()[0]
	category = i
	for k in cat_buttons:
		cat_buttons[k].button_pressed = k == i
	for c in options_box.get_children():
		c.queue_free()
	var cat_name: String = MENU[i][0]
	if CAMERA_FOR.has(cat_name) and shot_path == "":
		_view(CAMERA_FOR[cat_name])
	for opt in MENU[i][1]:
		if _option_allowed(opt[0]):
			options_box.add_child(_option_row(opt))

func _option_row(opt: Array) -> Control:
	var key: String = opt[0]
	var kind: String = opt[1]
	var box := VBoxContainer.new()
	var title := Label.new()
	title.text = opt[2]
	title.add_theme_color_override("font_color", Color("a8a69e"))
	box.add_child(title)
	match kind:
		"choice":
			var values: Array = opt[3]
			var row := HBoxContainer.new()
			var l := Button.new()
			l.text = "<"
			var val := Label.new()
			val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			val.add_theme_font_size_override("font_size", 20)
			val.text = str(cfg()[key])
			var r := Button.new()
			r.text = ">"
			var step := func(d: int):
				var idx := values.find(cfg()[key])
				idx = (idx + d + values.size()) % values.size()
				val.text = values[idx]
				set_mod(key, values[idx])
			l.pressed.connect(step.bind(-1))
			r.pressed.connect(step.bind(1))
			row.add_child(l)
			row.add_child(val)
			row.add_child(r)
			box.add_child(row)
			title.text = "%s  (%d)" % [opt[2], values.size()]
		"color":
			var flow := HFlowContainer.new()
			flow.add_theme_constant_override("h_separation", 6)
			flow.add_theme_constant_override("v_separation", 6)
			var picker := ColorPickerButton.new()
			for hexc in opt[3]:
				var sw := Button.new()
				sw.custom_minimum_size = Vector2(34, 34)
				var st := StyleBoxFlat.new()
				st.bg_color = Color(hexc)
				st.set_corner_radius_all(17)
				st.set_border_width_all(2)
				st.border_color = Color(1, 1, 1, 0.15)
				sw.add_theme_stylebox_override("normal", st)
				var sth := st.duplicate()
				sth.border_color = Color.WHITE
				sw.add_theme_stylebox_override("hover", sth)
				sw.add_theme_stylebox_override("pressed", sth)
				sw.pressed.connect(func():
					set_mod(key, hexc)
					picker.color = Color(hexc))
				flow.add_child(sw)
			picker.custom_minimum_size = Vector2(60, 34)
			picker.color = Color(cfg()[key])
			picker.edit_alpha = false
			picker.color_changed.connect(func(col: Color): set_mod(key, "#" + col.to_html(false)))
			flow.add_child(picker)
			box.add_child(flow)
		"slider":
			var rng: Array = opt[3]
			var row := HBoxContainer.new()
			var s := HSlider.new()
			s.min_value = rng[0]
			s.max_value = rng[1]
			s.step = rng[2]
			s.value = float(cfg()[key])
			s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			s.custom_minimum_size = Vector2(0, 28)
			var v := Label.new()
			v.custom_minimum_size = Vector2(50, 0)
			v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			v.text = str(cfg()[key])
			var is_int := float(rng[2]) >= 1.0
			s.value_changed.connect(func(x: float):
				var val = int(x) if is_int else x
				v.text = str(val)
				set_mod(key, val))
			row.add_child(s)
			row.add_child(v)
			box.add_child(row)
		"toggle":
			var c := CheckButton.new()
			c.button_pressed = bool(cfg()[key])
			c.text = "On" if c.button_pressed else "Off"
			c.toggled.connect(func(on: bool):
				c.text = "On" if on else "Off"
				set_mod(key, on))
			box.add_child(c)
		"text":
			var le := LineEdit.new()
			le.text = str(cfg()[key])
			le.max_length = 8
			le.text_changed.connect(func(t: String): set_mod(key, t))
			box.add_child(le)
	return box

func _switch_car(d: int) -> void:
	car_index = (car_index + d + cars.size()) % cars.size()
	_rebuild()
	_select_category(category)
	_save_later()

func _reset_car() -> void:
	configs[cars[car_index].id] = _defaults(cars[car_index])
	_rebuild()
	_select_category(category)
	_save_later()

# ---------- saving ----------

const SAVE_PATH := "user://garage_save.json"
var _save_timer: SceneTreeTimer

func _save_later() -> void:
	if shot_path != "":
		return
	if _save_timer == null or _save_timer.time_left <= 0.0:
		_save_timer = get_tree().create_timer(1.0)
		_save_timer.timeout.connect(_save)

func _save() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"car": car_index, "configs": configs, "quality": quality}))

func _load() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(data) != TYPE_DICTIONARY:
		return
	car_index = clampi(int(data.get("car", 0)), 0, cars.size() - 1)
	quality = clampi(int(data.get("quality", 1)), 0, 3)
	var saved: Dictionary = data.get("configs", {})
	for id in saved:
		if configs.has(id):
			for k in saved[id]:
				if configs[id].has(k):
					var d = configs[id][k]
					var v = saved[id][k]
					# JSON turns ints into floats
					configs[id][k] = int(v) if typeof(d) == TYPE_INT else v
