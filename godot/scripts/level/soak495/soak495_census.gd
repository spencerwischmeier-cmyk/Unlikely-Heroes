extends RefCounted
## soak495: census of what script variables hold, for the soak driver (soak258.gd, `--soak258=...`). Dev only.
##  - keys(): every Dictionary in a script variable (nodes, autoloads, static vars; 3 levels deep) with Object keys, and
##    how many of those keys are freed. A freed key is the trap save397 found: in Godot 4.7.2 `for k in dict` never
##    ends once two freed keys had the same address (300 of 300 tries). Walked with keys(), which is safe.
##  - stale(): containers holding freed objects as values (lists nobody prunes).
const DEPTH := 3
const CAP := 1500000

static var _props := {}      # script path -> its variable names
static var _rows := {}
static var _visits := 0

static func run(tree: SceneTree, statics: Dictionary, skip: Node, tag: String) -> void:
	var t0 := Time.get_ticks_msec()
	_rows = {}; _visits = 0
	var st: Array = [tree.root]
	while not st.is_empty():
		var n: Node = st.pop_back()
		st.append_array(n.get_children())
		if n == skip: continue
		var s: Script = n.get_script()
		if s == null: continue
		for p in _names(n, s): _walk(n.get(p), "%s::%s" % [s.resource_path.get_file(), p], 0)
	for path in statics:
		if not ResourceLoader.has_cached(path): continue
		var sc: Script = ResourceLoader.get_cached_ref(path)
		if sc == null: continue
		for nm in statics[path]: _walk(sc.get(nm), "%s::%s (static)" % [String(path).get_file(), nm], 0)
	var by_content: Array = []; var bad: Array = []; var risk: Array = []; var stale: Array = []
	for k in _rows:
		var r: Array = _rows[k]
		if r[1] > 0: bad.append([r[1], r[0], k])
		elif r[2] > 0: risk.append([r[2], r[0], k])
		if r[5] > 0: by_content.append([r[5], k])
		if r[3] >= 20: stale.append([r[3], r[4], k])
	for l: Array in [bad, risk, stale]: l.sort_custom(func(a, b): return a[0] > b[0])
	print("[soak495] census %s: %d values, %d ms%s" % [tag, _visits, Time.get_ticks_msec() - t0, " (CAPPED)" if _visits > CAP else ""])
	for e in bad: print("[soak495]   FREED KEYS %d of %d object keys  %s" % e)
	for e in by_content: print("[soak495]   keys matched by contents (a Dictionary or Array as key) %d  %s" % e)
	for e in risk: print("[soak495]   node keys %d of %d object keys  %s" % e)
	for e in stale.slice(0, 30): print("[soak495]   freed values %d of %d  %s" % e)
	_rows = {}

## `--soak495-where`: the script line that last took a body out of the tree (or put it in), for the orphan list
static var _rem := {}
static func removed(n: Node) -> void:
	if n is StaticBody3D: _rem[n.get_instance_id()] = "removed by " + _line()
static func added(n: Node) -> void:
	if n is StaticBody3D: _rem.erase(n.get_instance_id())
static func _line() -> String:
	for b in Engine.capture_script_backtraces():
		for i in range(b.get_frame_count()):
			if not b.get_frame_file(i).contains("soak495"): return "%s:%d %s" % [b.get_frame_file(i).get_file(), b.get_frame_line(i), b.get_frame_function(i)]
	return "the engine"

## orphan nodes that are roots (what holds the rest), grouped: class, name, script, children under it
static func orphans(tag: String) -> void:
	var g := {}
	for id in Node.get_orphan_node_ids():
		var o := instance_from_id(id) as Node
		if o == null or o.get_parent() != null: continue
		var s: Script = o.get_script()
		var kid: Node = o.get_child(0) if o.get_child_count() > 0 else null
		var k := "%s '%s' %s children %d (all %d) first %s" % [o.get_class(), "" if String(o.name).begins_with("@") else String(o.name), s.resource_path.get_file() if s else "-", o.get_child_count(), o.find_children("*", "", true, false).size(), "%s '%s'" % [kid.get_class(), "" if String(kid.name).begins_with("@") else String(kid.name)] if kid else "-"]
		if o is Node3D and OS.get_cmdline_user_args().has("--soak495-where"): k += " at %s %s" % [str((o as Node3D).position.snapped(Vector3.ONE * 0.1)), _rem.get(id, "never in the tree")]
		g[k] = int(g.get(k, 0)) + 1
	print("[soak495] orphan roots %s:" % tag)
	for k in g: print("[soak495]   %d x %s" % [g[k], k])

static func _names(n: Node, s: Script) -> Array:
	var key := s.get_instance_id()
	if not _props.has(key):
		var out: Array = []
		for p in n.get_property_list():
			if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and p.type in [TYPE_NIL, TYPE_DICTIONARY, TYPE_ARRAY]: out.append(p.name)
		_props[key] = out
	return _props[key]

## rows: [object keys, freed keys, node (not RefCounted) keys, freed values, values, Dictionary / Array keys]
static func _walk(v: Variant, at: String, depth: int) -> void:
	_visits += 1
	if _visits > CAP: return
	var vals: Array
	if v is Dictionary:
		var row: Array = _rows.get_or_add(at, [0, 0, 0, 0, 0, 0])
		var ks: Array = (v as Dictionary).keys()
		for k in ks:
			if k is Dictionary or k is Array: row[5] += 1; continue
			if typeof(k) != TYPE_OBJECT or (k == null and is_same(k, null)): continue
			row[0] += 1
			if not is_instance_valid(k): row[1] += 1
			elif not (k is RefCounted): row[2] += 1
		vals = (v as Dictionary).values()
	elif v is Array: vals = v
	else: return
	var r2: Array = _rows.get_or_add(at, [0, 0, 0, 0, 0, 0])
	r2[4] += vals.size()
	for x in vals:
		if typeof(x) == TYPE_OBJECT:
			if not is_same(x, null) and not is_instance_valid(x): r2[3] += 1
		elif depth < DEPTH and (x is Dictionary or x is Array): _walk(x, at, depth + 1)
