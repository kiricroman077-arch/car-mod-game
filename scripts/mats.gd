class_name Mats
extends RefCounted
## Shared materials and procedural textures.

static var _cache := {}

static func std(color: Color, rough := 0.5, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	return m

static func get_mat(key: String) -> Material:
	if _cache.has(key):
		return _cache[key]
	var m: Material
	match key:
		"trim":
			m = std(Color("111214"), 0.35, 0.2)
		"plastic":
			m = std(Color("19191b"), 0.75, 0.0)
		"chrome":
			m = std(Color("e8eaec"), 0.05, 1.0)
		"black_chrome":
			m = std(Color("2a2c30"), 0.12, 1.0)
		"titanium":
			var t := std(Color("8a7cc0"), 0.18, 1.0)
			m = t
		"steel":
			m = std(Color("9a9da2"), 0.35, 0.95)
		"hat":
			m = std(Color("3e4146"), 0.5, 0.8)
		"rubber":
			var r := std(Color("141415"), 0.88, 0.0)
			r.normal_enabled = true
			r.normal_texture = tread_normal()
			r.normal_scale = 0.7
			m = r
		"interior":
			var it := std(Color("1d1c1b"), 0.92, 0.0)
			it.albedo_texture = noise_tex(256, 0.25, Color("1a1918"), Color("26231f"))
			m = it
		"carpet":
			m = std(Color("151515"), 1.0, 0.0)
		"dash":
			m = std(Color("1f1f21"), 0.6, 0.0)
		"carbon":
			var c := std(Color.WHITE, 0.3, 0.1)
			c.albedo_texture = carbon_tex()
			c.clearcoat_enabled = true
			c.clearcoat = 1.0
			c.clearcoat_roughness = 0.05
			c.uv1_scale = Vector3(6, 6, 1)
			m = c
		"gloss_black":
			var g := std(Color("070708"), 0.12, 0.0)
			g.clearcoat_enabled = true
			g.clearcoat = 1.0
			m = g
		"lens":
			var l := std(Color(0.9, 0.95, 1.0, 0.18), 0.02, 0.0)
			l.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			l.specular = 0.8
			m = l
		"reflector":
			m = std(Color("d8dadd"), 0.12, 1.0)
		"amber":
			var a := std(Color("c97a10"), 0.2, 0.0)
			a.emission_enabled = true
			a.emission = Color("ff9a1a")
			a.emission_energy_multiplier = 0.4
			m = a
		"reverse":
			var rv := std(Color("e8e8e8"), 0.15, 0.0)
			rv.emission_enabled = true
			rv.emission = Color.WHITE
			rv.emission_energy_multiplier = 0.15
			m = rv
		"plate":
			m = std(Color("f1f0ea"), 0.5, 0.0)
		"white":
			m = std(Color("ecebe6"), 0.6, 0.0)
		"rivet":
			m = std(Color("cfd2d6"), 0.2, 1.0)
		"tow":
			m = std(Color("d61f26"), 0.4, 0.2)
		"floor_dark":
			m = std(Color("0a0a0b"), 0.9, 0.0)
		_:
			m = std(Color.MAGENTA)
	_cache[key] = m
	return m

static func noise_tex(size: int, freq: float, a: Color, b: Color) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.frequency = freq / 10.0
	n.fractal_octaves = 4
	var t := NoiseTexture2D.new()
	t.width = size
	t.height = size
	t.seamless = true
	t.noise = n
	var g := Gradient.new()
	g.set_color(0, a)
	g.set_color(1, b)
	t.color_ramp = g
	return t

static func noise_normal(size: int, freq: float, strength: float) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.frequency = freq / 10.0
	n.fractal_octaves = 5
	var t := NoiseTexture2D.new()
	t.width = size
	t.height = size
	t.seamless = true
	t.as_normal_map = true
	t.bump_strength = strength
	t.noise = n
	return t

static func carbon_tex() -> ImageTexture:
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			var cell := (int(x / 8) + int(y / 8)) % 2
			var along := float((x if cell == 0 else y) % 8) / 8.0
			var shade := 0.07 + 0.09 * sin(along * PI) + (0.03 if cell == 0 else 0.0)
			img.set_pixel(x, y, Color(shade, shade, shade * 1.05))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

static func tread_normal() -> ImageTexture:
	# grooves only on the running surface (middle of the v range)
	var w := 512
	var h := 64
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	img.fill(Color(0.6, 0.6, 0.6))
	for y in range(int(h * 0.36), int(h * 0.64)):
		for x in w:
			var v := 0.6
			var cy := y - h / 2
			if abs(cy) < 2:
				v = 0.1
			var slant := (x + cy * 2) % 20
			if slant < 5:
				v = 0.15
			img.set_pixel(x, y, Color(v, v, v))
	img.bump_map_to_normal_map(6.0)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

# ---------- car paint ----------

const PAINT_SHADER := """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 base_color : source_color = vec3(0.7, 0.1, 0.1);
uniform vec3 color2 : source_color = vec3(0.05);
uniform vec3 livery_color : source_color = vec3(1.0);
uniform float metallic_v = 0.0;
uniform float roughness_v = 0.25;
uniform float clearcoat_v = 1.0;
uniform float pearl = 0.0;
uniform float flake = 0.0;
uniform int livery = 0;
uniform int two_tone = 0;
uniform float belt_y = 0.95;
uniform float car_len = 4.5;
uniform float door_x = 0.2;
uniform float door_y = 0.62;

varying vec3 lp;
varying vec3 ln;

float hash(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }

void vertex() { lp = VERTEX; ln = NORMAL; }

void fragment() {
	vec3 c = base_color;
	if (two_tone == 1 && lp.y > belt_y + 0.03) c = color2;
	float az = abs(lp.z);
	if (livery == 1) {
		bool topface = ln.y > 0.35 || abs(ln.x) > 0.55;
		if (topface && ((az > 0.07 && az < 0.20) )) c = livery_color;
	} else if (livery == 2) {
		if (abs(ln.z) > 0.45 && lp.y > belt_y - 0.20 && lp.y < belt_y - 0.13) c = livery_color;
		if (abs(ln.z) > 0.45 && lp.y > belt_y - 0.235 && lp.y < belt_y - 0.215) c = livery_color;
	} else if (livery == 3) {
		float d = length(vec2(lp.x - door_x, lp.y - door_y));
		if (abs(ln.z) > 0.45) {
			if (d < 0.25) c = vec3(0.95);
			if (d > 0.25 && d < 0.29) c = livery_color;
		}
	} else if (livery == 4) {
		float t = smoothstep(-car_len * 0.5, car_len * 0.3, lp.x);
		c = mix(c, livery_color, t * t);
	} else if (livery == 5) {
		// angled side slashes
		if (abs(ln.z) > 0.45) {
			float s = fract((lp.x + lp.y * 0.8) * 2.2);
			if (s < 0.22 && lp.x < -0.2 && lp.x > -1.4) c = livery_color;
		}
	}
	ALBEDO = c;
	METALLIC = metallic_v;
	float sparkle = flake * (hash(floor(lp * 900.0)) - 0.5) * 0.25;
	ROUGHNESS = clamp(roughness_v + sparkle, 0.02, 1.0);
	CLEARCOAT = clearcoat_v;
	CLEARCOAT_ROUGHNESS = 0.04;
	if (pearl > 0.0) {
		float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
		ALBEDO = mix(c, vec3(c.b, c.r, c.g) * 0.7 + vec3(0.25), f * pearl);
	}
}
"""

const GLASS_SHADER := """
shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_opaque, specular_schlick_ggx;
uniform float tint = 0.6;
uniform vec3 color : source_color = vec3(0.015, 0.02, 0.025);
void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = color;
	METALLIC = 0.0;
	ROUGHNESS = 0.03;
	SPECULAR = 0.9;
	ALPHA = clamp(mix(tint, 1.0, f * 0.85), 0.0, 1.0);
}
"""

static var _glass_shader: Shader

static func glass_material() -> ShaderMaterial:
	if _glass_shader == null:
		_glass_shader = Shader.new()
		_glass_shader.code = GLASS_SHADER
	var m := ShaderMaterial.new()
	m.shader = _glass_shader
	return m

static var _paint_shader: Shader

static func paint_material() -> ShaderMaterial:
	if _paint_shader == null:
		_paint_shader = Shader.new()
		_paint_shader.code = PAINT_SHADER
	var m := ShaderMaterial.new()
	m.shader = _paint_shader
	return m
