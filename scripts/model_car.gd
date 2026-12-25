class_name ModelCar
extends CarBuilder
## A car loaded from a 3D model file (.glb / .gltf). Finds the wheels, paint and glass
## automatically and connects them to the mod system.

const WHEEL_WORDS := ["wheel", "tire", "tyre", "rim", "whl", "rad"]
const PAINT_WORDS := ["body", "paint", "carpaint", "car_paint", "exterior", "colour", "color", "shell", "chassis"]
const GLASS_WORDS := ["glass", "window", "windshield", "windscreen", "glas"]
const SKIP_PAINT := ["glass", "window", "tire", "tyre", "rubber", "rim", "wheel", "light", "lamp", "chrome", "interior", "seat", "plate", "grill", "black", "plastic", "brake", "disc", "caliper", "mirror_glass", "carbon"]

var has_wheels := false
var model_wheels := []      # {pos: Vector3, r: float}
var info := ""

## Lists the car models the game can find
static func find_models() -> Array:
	var out := []
	# bundled with the game (imported by Godot)
	var d := DirAccess.open("res://models")
	if d:
		for f in d.get_files():
			var name := f.trim_suffix(".import").trim_suffix(".remap")
			if (name.ends_with(".glb") or name.ends_with(".gltf")) and not _has(out, "res://models/" + name):
				out.append({"path": "res://models/" + name, "name": name.get_basename()})
	# dropped next to the .exe
	var ext := OS.get_executable_path().get_base_dir().path_join("cars")
	var e := DirAccess.open(ext)
	if e:
		for f in e.get_files():
			if f.to_lower().ends_with(".glb") or f.to_lower().ends_with(".gltf"):
				out.append({"path": ext.path_join(f), "name": f.get_basename()})
	return out

static func _has(list: Array, path: String) -> bool:
	for m in list:
		if m.path == path:
			return true
	return false

static func spec_for(model: Dictionary) -> Dictionary:
	return {
		"id": "model:" + model.name, "name": model.name.capitalize(), "tagline": "Imported 3D model",
		"model_path": model.path, "paint": "#c41e24", "length": 4.5, "wheelbase": 2.6, "track": 0.78, "wheel_r": 0.33,
		"cabin": {"ws_base": 0.9, "ws_top": 0.2, "roof_end": -0.9, "rw_base": -1.5, "b_pillar": -0.4}, "regions": [],
	}

func _load_scene(path: String) -> Node3D:
	if path.begins_with("res://"):
		var ps = load(path)
		if ps is PackedScene:
			return ps.instantiate()
		return null
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(path, state) != OK:
		return null
	return doc.generate_scene(state)

func build(car_spec: Dictionary, config: Dictionary) -> Node3D:
	spec = car_spec.duplicate(true)
	cfg = config
	root = Node3D.new()
	root.name = "Car"
	chassis = Node3D.new()
	root.add_child(chassis)
	_materials()
	paint.set_shader_parameter("gaps_on", 0)
	var scene := _load_scene(spec.model_path)
	if scene == null:
		info = "Couldn't load this model."
		return root
	var holder := Node3D.new()
	chassis.add_child(holder)
	holder.add_child(scene)
	var meshes := []
	_collect(scene, meshes)
	if meshes.is_empty():
		info = "This file has no meshes."
		return root
	# orient: length along X, then scale to a sensible size, centre it, put it on the ground
	var box := _bounds(meshes, holder)
	if box.size.z > box.size.x * 1.15:
		holder.rotation.y = PI / 2
		box = _bounds(meshes, holder)
	# guess which end is the front from part names (headlights, grille, front bumper...)
	var front_sum := 0.0
	var rear_sum := 0.0
	var bc := box.get_center()
	for m in meshes:
		var mi: MeshInstance3D = m
		var nm := _node_path_name(mi).to_lower()
		var cx := (_relative_xform(mi, chassis) * mi.mesh.get_aabb()).get_center().x - bc.x
		if "head" in nm or "grill" in nm or "front" in nm or "hood" in nm or "bonnet" in nm:
			front_sum += cx
		if "tail" in nm or "rear" in nm or "trunk" in nm or "boot" in nm or "exhaust" in nm:
			rear_sum += cx
	if front_sum < 0.0 or rear_sum > 0.0:
		holder.rotation.y += PI
		box = _bounds(meshes, holder)
	if cfg.get("model_flip", false):
		holder.rotation.y += PI
		box = _bounds(meshes, holder)
	var length := box.size.x
	if length < 2.5 or length > 7.0:
		var k := 4.5 / maxf(length, 0.001)
		holder.scale = Vector3.ONE * k
		box = _bounds(meshes, holder)
	var c := box.get_center()
	holder.position -= Vector3(c.x, box.position.y, c.z)
	box = _bounds(meshes, holder)
	spec.length = box.size.x
	for m in meshes:
		var lm: MeshInstance3D = m
		lm.layers = Geo.CAR_LAYER
	_find_wheels(meshes, holder)
	_assign_materials(meshes)
	if has_wheels:
		_wheels_from_model()
		for w in wheels:
			Geo.merge_static(w.face)
	_model_underglow(box)
	apply_stance()
	return root

func _collect(n: Node, out: Array) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		out.append(n)
	for ch in n.get_children():
		_collect(ch, out)

func _bounds(meshes: Array, rel: Node3D) -> AABB:
	var first := true
	var box := AABB()
	for m in meshes:
		var mi: MeshInstance3D = m
		var t := _relative_xform(mi, rel.get_parent())
		var b := t * mi.mesh.get_aabb()
		if first:
			box = b
			first = false
		else:
			box = box.merge(b)
	return box

func _relative_xform(n: Node3D, ancestor: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != ancestor:
		if cur is Node3D:
			t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	return t

static func _name_has(s: String, words: Array) -> bool:
	var l := s.to_lower()
	for w in words:
		if w in l:
			return true
	return false

func _node_path_name(n: Node) -> String:
	var s := ""
	var cur := n
	for i in 4:
		if cur == null:
			break
		s += " " + String(cur.name)
		cur = cur.get_parent()
	return s

func _find_wheels(meshes: Array, holder: Node3D) -> void:
	# group wheel-named meshes into four corners
	var corners := {}
	for m in meshes:
		var mi: MeshInstance3D = m
		if not _name_has(_node_path_name(mi), WHEEL_WORDS):
			continue
		var b := _relative_xform(mi, chassis) * mi.mesh.get_aabb()
		var c := b.get_center()
		var key := ("f" if c.x > 0.0 else "r") + ("l" if c.z > 0.0 else "R")
		if not corners.has(key):
			corners[key] = {"box": b, "meshes": []}
		corners[key].box = corners[key].box.merge(b)
		corners[key].meshes.append(mi)
	if corners.size() != 4:
		info = "Wheels are part of the body in this model, so wheel mods are off."
		return
	has_wheels = true
	for key in corners:
		var b: AABB = corners[key].box
		model_wheels.append({"pos": b.get_center(), "r": b.size.y * 0.5, "front": key.begins_with("f")})
		for mi in corners[key].meshes:
			var hm: MeshInstance3D = mi
			hm.visible = false
	var r := 0.0
	for w in model_wheels:
		r += w.r
	spec.wheel_r = r / model_wheels.size()

func _surface_area(mesh: Mesh, surf: int) -> float:
	var arrays := mesh.surface_get_arrays(surf)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx = arrays[Mesh.ARRAY_INDEX]
	var a := 0.0
	if idx is PackedInt32Array and idx.size() > 0:
		for t in range(0, idx.size(), 3):
			a += (verts[idx[t + 1]] - verts[idx[t]]).cross(verts[idx[t + 2]] - verts[idx[t]]).length() * 0.5
	else:
		for t in range(0, verts.size() - 2, 3):
			a += (verts[t + 1] - verts[t]).cross(verts[t + 2] - verts[t]).length() * 0.5
	return a

func _assign_materials(meshes: Array) -> void:
	var paint_found := false
	var best_area := 0.0
	var best: Array = []
	for m in meshes:
		var mi: MeshInstance3D = m
		if not mi.visible:
			continue
		for s in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(s)
			var label := _node_path_name(mi) + " " + (mat.resource_name if mat else "")
			if _name_has(label, GLASS_WORDS):
				mi.set_surface_override_material(s, glass)
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			elif _name_has(label, PAINT_WORDS) and not _name_has(label, SKIP_PAINT):
				mi.set_surface_override_material(s, paint)
				paint_found = true
			elif not _name_has(label, SKIP_PAINT):
				var area := _surface_area(mi.mesh, s)
				if area > best_area:
					best_area = area
					best = [mi, s]
	if not paint_found and not best.is_empty():
		var bm: MeshInstance3D = best[0]
		bm.set_surface_override_material(best[1], paint)

func _wheels_from_model() -> void:
	for w in model_wheels:
		var sd := 1.0 if w.pos.z > 0.0 else -1.0
		var node := Node3D.new()
		root.add_child(node)
		var camber := Node3D.new()
		node.add_child(camber)
		var face := Node3D.new()
		camber.add_child(face)
		if sd < 0.0:
			face.rotation.y = PI
		wheels.append({"node": node, "camber": camber, "face": face, "front": w.front, "side": sd, "x": w.pos.x, "z": abs(w.pos.z)})
		_build_wheel(face, w.front)

func _model_underglow(box: AABB) -> void:
	if cfg.underglow == "Off":
		return
	var col: Color = GLOW_COLORS.get(cfg.underglow, Color.BLACK)
	for x in [-box.size.x * 0.3, 0.0, box.size.x * 0.3]:
		var o := OmniLight3D.new()
		o.light_color = col
		o.light_energy = 2.2
		o.omni_range = 2.6
		o.position = Vector3(x, 0.08, 0)
		chassis.add_child(o)

func apply_stance() -> void:
	var rf := float(cfg.ride_f) / 1000.0
	var rr := float(cfg.ride_r) / 1000.0
	chassis.position.y = (rf + rr) * 0.5
	chassis.rotation.z = atan2(rf - rr, maxf(spec.length * 0.6, 1.0))
	if not has_wheels:
		return
	var d := wheel_dims()
	for w in wheels:
		var node: Node3D = w.node
		node.position = Vector3(w.x, d.R, w.side * (w.z + float(cfg.offset) / 1000.0))
		var cam := deg_to_rad(float(cfg.camber_f if w.front else cfg.camber_r))
		var cn: Node3D = w.camber
		cn.rotation.x = -w.side * cam
