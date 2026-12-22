extends RefCounted
## soak496: Dictionaries / Arrays in script variables that contain themselves (through others): nothing frees those when
## their owner goes, see soak496.gd. Dev only, run by the soak driver. It follows containers, not objects.
const DEPTH := 7
const CAP := 1500000

static var _rows := {}
static var _n := 0

static func run(tree: SceneTree, statics: Dictionary, skip: Node, tag: String) -> int:
	_rows = {}; _n = 0
	var st: Array = [tree.root]
	while not st.is_empty():
		var n: Node = st.pop_back()
		st.append_array(n.get_children())
		var s: Script = n.get_script()
		if s != null and n != skip:
			for p in n.get_property_list():
				if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and p.type in [TYPE_NIL, TYPE_DICTIONARY, TYPE_ARRAY]: _walk(n.get(p.name), "%s::%s" % [s.resource_path.get_file(), p.name], "", [])
		for m in n.get_meta_list(): _walk(n.get_meta(m), "meta %s" % m, "", [])
	for path in statics:
		var sc: Script = ResourceLoader.get_cached_ref(path) if ResourceLoader.has_cached(path) else null
		if sc != null: for nm in statics[path]: _walk(sc.get(nm), "%s::%s (static)" % [String(path).get_file(), nm], "", [])
	print("[soak496] loops %s: %d kinds in %d values%s" % [tag, _rows.size(), _n, " (CAPPED)" if _n > CAP else ""])
	for k in _rows: print("[soak496]   LOOP %d x %s" % [_rows[k], k])
	return _rows.size()

static func _walk(v: Variant, at: String, path: String, up: Array) -> void:
	if not (v is Dictionary or v is Array) or _n > CAP: return
	_n += 1
	for i in up.size():
		if is_same(up[i], v):
			var k := "%s%s back to %d up" % [at, path, up.size() - i]
			_rows[k] = int(_rows.get(k, 0)) + 1
			return
	if up.size() >= DEPTH: return
	up.append(v)
	if v is Dictionary: for k in (v as Dictionary).keys(): _walk(v[k] if not (typeof(k) == TYPE_OBJECT and not is_instance_valid(k)) else null, at, path + "." + (str(k) if k is String or k is StringName else "*"), up)
	else: for x in v: _walk(x, at, path + "[]", up)
	up.pop_back()
