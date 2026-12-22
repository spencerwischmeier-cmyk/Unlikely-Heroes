extends Node
## mem616 census (`--mem616-census=<s>`): what script variables keep in memory, by taking it away. Dev only, ends the game.
## At that second of play everything stops. Each static container, then each container, packed array or helper object in a node's
## script variables is emptied, and the drop in the engine's own memory count is what only that variable was holding.
## (A thing two variables hold shows up at the second.) Headless the renderer keeps meshes in the same count: on a PC those are video memory.
## `--mem616-dups`: before that, meshes and pictures made in code with the same content, held more than once.
var at := 100.0
var t := 0.0
var busy := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args(): if a.begins_with("--mem616-census="): at = float(a.get_slice("=", 1))

static func mb() -> float: return OS.get_static_memory_usage() / 1048576.0

func _process(dt: float) -> void:
	t += dt
	if t < at or busy: return
	busy = true
	print("[mem616] t %.0f s: static %.1f MB, objects %d, resources %d, nodes %d" % [t, mb(), Performance.get_monitor(Performance.OBJECT_COUNT),
		Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
	if OS.get_cmdline_user_args().has("--mem616-dups"): _dups()
	if OS.get_cmdline_user_args().has("--mem616-dups"): _more()
	_take()
	get_tree().quit()

func _take() -> void:
	var rows := []                                     # [MB, entries, name]
	var from := mb()
	for path in _scripts("res://scripts"):
		if not ResourceLoader.has_cached(path): continue
		var sc: Script = ResourceLoader.get_cached_ref(path)
		if sc == null: continue
		for nm in _statics(path):
			var v = sc.get(nm)
			var k := _size(v)
			if k <= 0: continue
			var m0 := OS.get_static_memory_usage()
			if (v is Array or v is Dictionary) and not v.is_read_only(): v.clear()
			elif v is Object or typeof(v) >= TYPE_PACKED_BYTE_ARRAY: v = null; sc.set(nm, null)
			v = null
			rows.append([m0 - OS.get_static_memory_usage(), k, "%s::%s static" % [String(path).trim_prefix("res://scripts/"), nm]])
	print("[mem616] statics hold %.1f MB on their own" % (from - mb()))
	_show(rows, 45)
	from = mb()
	var by := {}
	var st: Array = [get_tree().root]
	while not st.is_empty():
		var n: Node = st.pop_back()
		st.append_array(n.get_children())
		if n == self or n.get_script() == null: continue
		for p in n.get_property_list():
			if not (p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE): continue
			var v = n.get(p.name)
			if typeof(v) == TYPE_OBJECT and (not is_instance_valid(v) or v is Node): continue
			var k := _size(v)
			if k <= 0: continue
			var key := "%s::%s" % [(n.get_script() as Script).resource_path.trim_prefix("res://scripts/"), p.name]
			var m0 := OS.get_static_memory_usage()
			if (v is Array or v is Dictionary) and not v.is_read_only(): v.clear()
			elif v is RefCounted and not (v is Script): v = null; n.set(p.name, null)
			elif typeof(v) >= TYPE_PACKED_BYTE_ARRAY: v = null; n.set(p.name, type_convert([], p.type))
			v = null
			if not by.has(key): by[key] = [0, 0, key]
			by[key][0] += m0 - OS.get_static_memory_usage(); by[key][1] += k
	print("[mem616] node variables hold %.1f MB on their own" % (from - mb()))
	_show(by.values(), 45)

func _show(rows: Array, n: int) -> void:
	rows.sort_custom(func(a, b): return a[0] > b[0])
	for r in rows.slice(0, n): print("[mem616]   %8.3f MB  %6d  %s" % [r[0] / 1048576.0, r[1], r[2]])

static func _size(v) -> int:
	if v is Array or v is Dictionary or typeof(v) >= TYPE_PACKED_BYTE_ARRAY: return v.size()
	return 1 if v is RefCounted else 0

static func _scripts(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for f in DirAccess.get_files_at(dir): if f.ends_with(".gd"): out.append(dir + "/" + f)
	for d in DirAccess.get_directories_at(dir): out.append_array(_scripts(dir + "/" + d))
	return out

static func _statics(path: String) -> PackedStringArray:
	var out := PackedStringArray()
	for m in RegEx.create_from_string("(?m)^static var (\\w+)").search_all(FileAccess.get_file_as_string(path)): out.append(m.get_string(1))
	return out

func _dups() -> void:
	var by := {}                                       # content -> [bytes, {resource id}, {holder}]
	var seen := {}
	for n in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var who := String(get_tree().root.get_path_to(n)).get_slice("/", 2)
		var m: Mesh = null
		if n is MeshInstance3D: m = n.mesh
		elif n is MultiMeshInstance3D and n.multimesh: m = n.multimesh.mesh
		if m is ArrayMesh and not seen.has(m.get_instance_id()):
			seen[m.get_instance_id()] = true
			var h := 0; var b := 0
			for s in m.get_surface_count():
				for a in m.surface_get_arrays(s):
					if a == null: continue
					h = hash([h, hash(a)]); b += a.to_byte_array().size() if not (a is PackedByteArray) else a.size()
			_note(by, "mesh %d" % h, b, m, "%s %s" % [n.name, who])
	for mat in _mats():
		for p in ["albedo_texture", "normal_texture", "roughness_texture", "metallic_texture", "emission_texture", "ao_texture"]:
			if mat is BaseMaterial3D: _tex(by, seen, mat.get(p), p)
		if mat is ShaderMaterial and mat.shader:
			for u in mat.shader.get_shader_uniform_list(): _tex(by, seen, mat.get_shader_parameter(u.name), u.name)
	var rows := []; var sum := 0
	for k in by:
		var e: Array = by[k]
		if e[1].size() < 2: continue
		rows.append([e[0] * (e[1].size() - 1), e[1].size(), "%s  <- %s" % [k.get_slice(" ", 0), ", ".join(e[2].keys().slice(0, 4))]])
		sum += e[0] * (e[1].size() - 1)
	print("[mem616] same content held more than once: %d groups, %.1f MB" % [rows.size(), sum / 1048576.0])
	_show(rows, 30)

func _note(by: Dictionary, k: String, b: int, r: Resource, who: String) -> void:
	if not by.has(k): by[k] = [b, {}, {}]
	by[k][1][r.get_instance_id()] = true
	by[k][2][who] = true

func _tex(by: Dictionary, seen: Dictionary, t2, who: String) -> void:
	if not (t2 is Texture2D) or seen.has(t2.get_instance_id()): return
	seen[t2.get_instance_id()] = true
	var img: Image = t2.get_image()
	if img == null: return
	_note(by, "picture%dx%d %d" % [img.get_width(), img.get_height(), hash(img.get_data())], img.get_data_size(), t2, who + " " + t2.resource_path.get_file())

func _mats() -> Array:
	var out := {}
	for n in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		if n.material_override: out[n.material_override] = true
		var m: Mesh = n.mesh if n is MeshInstance3D else (n.multimesh.mesh if n is MultiMeshInstance3D and n.multimesh else null)
		if m: for s in m.get_surface_count(): if m.surface_get_material(s): out[m.surface_get_material(s)] = true
		if n is MeshInstance3D: for s in n.get_surface_override_material_count(): if n.get_surface_override_material(s): out[n.get_surface_override_material(s)] = true
	return out.keys()

## what else sits there: noise pictures (the engine keeps a copy of each in main memory as well), meshes by the part of the level they are in, dev scripts loaded in a normal game
func _more() -> void:
	var noise := {}
	for mat in _mats():
		var ts := []
		if mat is ShaderMaterial and mat.shader: for u in mat.shader.get_shader_uniform_list(): ts.append(mat.get_shader_parameter(u.name))
		elif mat is BaseMaterial3D: for p in ["albedo_texture", "normal_texture", "roughness_texture", "metallic_texture", "emission_texture", "ao_texture", "detail_albedo", "detail_normal", "heightmap_texture"]: ts.append(mat.get(p))
		for x in ts:
			if x is NoiseTexture2D and x.get_image(): noise[x.get_instance_id()] = x.get_image().get_data_size()
	var sum := 0
	for v in noise.values(): sum += v
	print("[mem616] noise pictures: %d, %.1f MB" % [noise.size(), sum / 1048576.0])
	var by := {}; var seen := {}
	for n in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var m: Mesh = n.mesh if n is MeshInstance3D else (n.multimesh.mesh if n is MultiMeshInstance3D and n.multimesh else null)
		if not (m is ArrayMesh) or seen.has(m.get_instance_id()): continue
		seen[m.get_instance_id()] = true
		var b := 0
		for s in m.get_surface_count():
			b += m.surface_get_array_len(s) * RenderingServer.mesh_surface_get_format_vertex_stride(m.surface_get_format(s), m.surface_get_array_len(s))
			b += m.surface_get_array_len(s) * (RenderingServer.mesh_surface_get_format_attribute_stride(m.surface_get_format(s), m.surface_get_array_len(s)) + RenderingServer.mesh_surface_get_format_normal_tangent_stride(m.surface_get_format(s), m.surface_get_array_len(s)))
			b += m.surface_get_array_index_len(s) * (2 if m.surface_get_array_len(s) <= 65536 else 4)
		var k := "/".join(String(get_tree().root.get_path_to(n)).split("/").slice(2, 3))
		if n.name.begins_with("Shadow498") or n.name.begins_with("P222Shadow"): k = "shadow stand-ins"
		if k.begins_with("@"): k = "(unnamed)"
		if not n.is_visible_in_tree(): k += " HIDDEN"
		if not by.has(k): by[k] = [0, 0, k]
		by[k][0] += b; by[k][1] += 1
	_show(by.values(), 30)
	var dev := RegEx.create_from_string("_(log|probe|test|check|shots|cases|census|tour|bench|audit|stills|drive|diag|walk|idle|lab|monkey|sheet)\\.gd$")
	var n_dev := 0; var b_dev := 0; var names := []
	for path in _scripts("res://scripts"):
		if ResourceLoader.has_cached(path) and dev.search(path):
			n_dev += 1; b_dev += FileAccess.get_file_as_bytes(path).size(); names.append(path.get_file())
	print("[mem616] dev scripts loaded: %d, %d KB: %s" % [n_dev, b_dev / 1024, ", ".join(names)])
