extends Node
## phonemem344 census (`--phonemem344-census[=secs]`, default every 10 s): what in the level holds resources, to find a
## slow climb in kept resources/objects (the browser heap creep). Each round walks every node and counts the resources
## its properties hold (materials, meshes, textures, shaders, streams...), by class and by the script/name of the node
## holding them, plus live tweens; prints the classes and holders whose counts changed since the first round.
var every := 10.0
var t := 0.0
var _next := 15.0
var _first := {}
var _round := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--phonemem344-census="): every = float(a.substr(21))

func _process(dt: float) -> void:
	t += dt
	if t < _next: return
	_next = t + every
	var seen := {}
	var by_class := {}
	var by_holder := {}
	_walk(get_tree().root, seen, by_class, by_holder)
	var cur := { tweens = get_tree().get_processed_tweens().size(), unique = seen.size() }
	for k in by_class: cur["class " + k] = by_class[k]
	for k in by_holder: cur["holder " + k] = by_holder[k]
	_round += 1
	if _first.is_empty():
		_first = cur
		print("[phonemem344] t=%.0f first round: %d unique resources, %d tweens" % [t, seen.size(), cur.tweens])
		return
	var diffs := []
	for k in cur:
		var d: int = int(cur[k]) - int(_first.get(k, 0))
		if absi(d) >= 5: diffs.append([d, k])
	diffs.sort_custom(func(a, b): return absi(a[0]) > absi(b[0]))
	var s := ""
	for e in diffs.slice(0, 14): s += "  %+d %s" % [e[0], e[1]]
	print("[phonemem344] t=%.0f unique %d (%+d) tweens %d |%s" % [t, seen.size(), seen.size() - int(_first.unique), cur.tweens, s])

func _holder(n: Node) -> String:
	var sc: Script = n.get_script()
	if sc and sc.resource_path != "": return sc.resource_path.get_file()
	return n.get_class() + ":" + str(n.get_parent().name if n.get_parent() else "") 

func _walk(n: Node, seen: Dictionary, by_class: Dictionary, by_holder: Dictionary) -> void:
	for pr in n.get_property_list():
		if pr.type != TYPE_OBJECT: continue
		var v = n.get(pr.name)
		if v is Resource: _res(v, n, seen, by_class, by_holder, 0)
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		for i in mi.get_surface_override_material_count():
			var m := mi.get_surface_override_material(i)
			if m: _res(m, n, seen, by_class, by_holder, 0)
	for c in n.get_children(): _walk(c, seen, by_class, by_holder)

func _res(r: Resource, n: Node, seen: Dictionary, by_class: Dictionary, by_holder: Dictionary, depth: int) -> void:
	var id := r.get_instance_id()
	if seen.has(id): return
	seen[id] = true
	by_class[r.get_class()] = int(by_class.get(r.get_class(), 0)) + 1
	var h := _holder(n)
	by_holder[h] = int(by_holder.get(h, 0)) + 1
	if depth >= 2: return
	# one level into materials (next_pass, textures) and meshes (surface materials)
	if r is Mesh:
		for i in (r as Mesh).get_surface_count():
			var m := (r as Mesh).surface_get_material(i)
			if m: _res(m, n, seen, by_class, by_holder, depth + 1)
	elif r is ShaderMaterial or r is BaseMaterial3D:
		for pr in r.get_property_list():
			if pr.type != TYPE_OBJECT: continue
			var v = r.get(pr.name)
			if v is Resource: _res(v, n, seen, by_class, by_holder, depth + 1)
