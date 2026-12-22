extends Node
## o618's census (test-only): `--o618-census=<dir>[,<secs in play>]`. Everything the level draws, at <secs> (default 30) after Vesk has the
## controls: shaders.json (each Shader object: text md5, path, owners, users) and mats.json (each built-in material: its switches, which
## textures it holds, layouts, owners). tools: /mnt/project-files/manager/o618/tools/looks.py counts looks and near-duplicates from them.
const LOG := preload("res://scripts/level/warm500/warm500_log.gd")
var dir := ""
var at := 30.0
var _t := 0.0
var _done := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--o618-census="):
			var v := a.get_slice("=", 1).split(","); dir = v[0]
			if v.size() > 1: at = float(v[1])
	if dir == "": queue_free(); return
	DirAccess.make_dir_recursive_absolute(dir)

## `--o618-every`: also every look met on the way there (a tree walk every 0.1 s from the first frame on), when and whose: every.tsv.
## A material that is changed after its first use, or a shader text rewritten in place, has its first look built for nothing.
var _every := OS.get_cmdline_user_args().has("--o618-every")
var _walked := 0
var _rows := {}
var _mkeys := {}       # material id -> last look
func _walk() -> void:
	if Time.get_ticks_msec() - _walked < 100: return
	var stack: Array = [get_tree().root]; var seen := {}
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if not n is GeometryInstance3D: continue
		for e in LOG.looks(n):
			var m: Material = e[0]
			while m != null:
				var id := m.get_instance_id()
				if not seen.has([id, e[1]]):
					seen[[id, e[1]]] = true
					var k := ""
					if m is BaseMaterial3D: k = LOG.key(m)
					elif m is ShaderMaterial and (m as ShaderMaterial).shader != null:
						var sh := (m as ShaderMaterial).shader
						k = "sh %d %s %s" % [sh.get_instance_id(), sh.code.md5_text().left(8), sh.resource_path.get_file()]
						var fn := dir.path_join(sh.code.md5_text() + ".gdshader")
						if not _rows.has(k) and not FileAccess.file_exists(fn): FileAccess.open(fn, FileAccess.WRITE).store_string(sh.code)
					if k != "":
						if not _rows.has(k): _rows[k] = [Engine.get_process_frames(), Time.get_ticks_msec(), _t, _owner(n), _mkeys.get(id, "-"), 0, {}]
						_rows[k][5] = Engine.get_process_frames(); _rows[k][6][e[1]] = 1
						_mkeys[id] = k
				m = m.next_pass
	_walked = Time.get_ticks_msec()

func _process(dt: float) -> void:
	if _every and not _done: _walk()
	var g := get_node_or_null("/root/Game")
	if _done or g == null or g.get("player") == null or g.get("input_locked"): return
	_t += dt
	if _t < at: return
	_done = true
	_census()
	get_tree().quit()

func _census() -> void:
	var shaders := {}; var mats := {}; var stack: Array = [get_tree().root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if not n is GeometryInstance3D: continue
		var kind := n.get_class()
		for e in LOG.looks(n):
			var m: Material = e[0]
			while m != null:
				var own := _owner(n)
				if m is ShaderMaterial:
					var sh := (m as ShaderMaterial).shader
					if sh != null:
						var id := sh.get_instance_id()
						if not shaders.has(id):
							var h := sh.code.md5_text()
							shaders[id] = {"md5": h, "path": sh.resource_path, "own": {}, "lay": {}, "n": 0, "mats": {}}
							var fn := dir.path_join(h + ".gdshader")
							if not FileAccess.file_exists(fn): FileAccess.open(fn, FileAccess.WRITE).store_string(sh.code)
						var d: Dictionary = shaders[id]
						d.n += 1; d.own[own] = int(d.own.get(own, 0)) + 1; d.lay[str(e[1])] = 1; d.mats[str(m.get_instance_id())] = 1
				elif m is BaseMaterial3D:
					var id := m.get_instance_id()
					if not mats.has(id):
						var tex: Array = []
						for p in m.get_property_list():
							if p.type == TYPE_OBJECT and p.name.contains("texture") and m.get(p.name) != null: tex.append(p.name)
						mats[id] = {"key": LOG.key(m), "tex": tex, "path": m.resource_path, "own": {}, "lay": {}, "n": 0, "name": m.resource_name, "kind": {}, "a": m.albedo_color.a, "spec": m.metallic_specular, "tshadow": m.shadow_to_opacity}
					var d: Dictionary = mats[id]
					d.n += 1; d.own[own] = int(d.own.get(own, 0)) + 1; d.lay[str(e[1])] = 1; d.kind[kind] = 1
				m = m.next_pass
	if _every:
		var f := FileAccess.open(dir.path_join("every.tsv"), FileAccess.WRITE)
		f.store_line("look\tframe\tms\tin play\towner\tbefore\tlast frame\tlayouts")
		for k in _rows: f.store_line("%s\t%d\t%d\t%.1f\t%s\t%s\t%d\t%d" % [k, _rows[k][0], _rows[k][1], _rows[k][2], _rows[k][3], _rows[k][4], _rows[k][5], _rows[k][6].size()])
	FileAccess.open(dir.path_join("shaders.json"), FileAccess.WRITE).store_string(JSON.stringify(shaders.values(), " "))
	FileAccess.open(dir.path_join("mats.json"), FileAccess.WRITE).store_string(JSON.stringify(mats.values(), " "))
	for c in ["CANVAS", "MESH", "SURFACE", "DRAW", "SPECIALIZATION"]: print("[o618] pipelines ", c, " ", Performance.get_monitor(ClassDB.class_get_integer_constant("Performance", "PIPELINE_COMPILATIONS_" + c)))
	print("[o618] census: %d shader objects, %d built-in materials" % [shaders.size(), mats.size()])

static func _owner(n: Node) -> String:
	var q := n
	while q != null:
		if q.get_script() and String((q.get_script() as Script).resource_path) != "": return (q.get_script() as Script).resource_path.get_file()
		q = q.get_parent()
	return "?"
