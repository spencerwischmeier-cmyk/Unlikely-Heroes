extends Node
## reload410 census (`--reload410-test`, run WITHOUT --no-title: it presses the title's buttons; use --save=<name>
## and --no-cutscenes). Lives on the tree root so it outlives Quit to Title. Drives:
##   New Game -> play 60 s -> census -> Quit to Title, three times, then Continue -> 60 s -> census -> Quit, twice,
## and compares each later load with the first. A census lists:
##  - every `static var` of every loaded script under res://scripts that holds objects (size, freed refs, nodes out
##    of the tree, nodes of an old level), the autoloads' script variables and the root survivors' variables;
##  - what each layer built: nodes by script file / class under the scene, colliders, emitters, sounds, lights,
##    multimesh instances, live tweens, signal connections on the autoloads and the tree.
## `--reload410-loads=n` (default 5), `--reload410-play=s` (default 60).
## Prints "[reload410] ..." lines and, at the end, "[reload410] DIFF" rows (load 1 vs each later load), then quits
## (exit 0 when no stale refs and no layer mismatch, 1 otherwise). The full censuses go to user://reload410_census.json.
const KEY := "r410"
const CLASSES := ["CollisionShape3D", "CollisionPolygon3D", "StaticBody3D", "Area3D", "RigidBody3D", "AnimatableBody3D",
	"CharacterBody3D", "GPUParticles3D", "CPUParticles3D", "AudioStreamPlayer", "AudioStreamPlayer3D", "OmniLight3D",
	"SpotLight3D", "MeshInstance3D", "MultiMeshInstance3D", "Timer", "AnimationPlayer", "Label3D", "Decal", "Path3D"]
var st: Dictionary = {}
var _seen: Dictionary = {}     # (one walk) instance ids already counted

static func on_args() -> bool:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--reload410-test"): return true
	return false

static func arg(name: String, d: float) -> float:
	for a in OS.get_cmdline_user_args(): if a.begins_with(name + "="): return float(a.substr(name.length() + 1))
	return d

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not Game.has_meta(KEY): Game.set_meta(KEY, { i = 0, loads = [], t0 = Time.get_ticks_msec() })
	st = Game.get_meta(KEY)
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n: await get_tree().process_frame

func _secs(s: float) -> void:
	var t := 0.0
	while t < s:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()

func _menus() -> Node: return Game.main.get_node_or_null("Menus") if is_instance_valid(Game.main) else null

## waits for the scene a reload made (Game.main set, the Menus at the title)
func _wait_scene(old_id: int) -> void:
	while true:
		await _frames(1)
		if is_instance_valid(Game.main) and Game.main.is_inside_tree() and Game.main.get_instance_id() != old_id and is_instance_valid(Game.level) \
			and is_instance_valid(Game.player) and is_instance_valid(Game.story) and _menus() != null: return

func _run() -> void:
	var loads := int(arg("--reload410-loads", 5))
	var play := arg("--reload410-play", 60.0)
	var old_id := 0
	for i in loads:
		await _wait_scene(old_id)
		old_id = Game.main.get_instance_id()
		await _frames(20)
		var m := _menus()
		var cont := i >= 3
		print("[reload410] ---- load %d: %s (scene %d, level %d)" % [i + 1, "Continue" if cont else "New Game", old_id, Game.level.get_instance_id()])
		if str(m.get("state")) == "title": m._start(cont)
		else: push_warning("reload410: no title (run without --no-title)")
		var t0 := Time.get_ticks_msec()
		while not preload("res://scripts/level/nodes296/nodes296_census.gd").built(get_tree()) and Time.get_ticks_msec() - t0 < 600000: await _frames(5)
		print("[reload410] load %d built after %.0f s" % [i + 1, (Time.get_ticks_msec() - t0) / 1000.0])
		await _secs(play)
		var c := census(get_tree())
		c.load = i + 1; c.how = "Continue" if cont else "New Game"
		(st.loads as Array).append(c)
		_print_census(c)
		await _shots(i + 1)
		if i < loads - 1:
			m = _menus()
			m._quit_to_title()
	_finish()

# ---------------------------------------------------------------- the census
## what a value holds: objects counted, freed ones, nodes out of the tree, nodes of another (old) scene
func _desc(v: Variant, depth: int, out: Dictionary) -> void:
	match typeof(v):
		TYPE_OBJECT:
			out.objs = int(out.get("objs", 0)) + 1
			if not is_instance_valid(v): out.freed = int(out.get("freed", 0)) + 1; return
			var o: Object = v
			var id := o.get_instance_id()
			if _seen.has(id): return
			_seen[id] = true
			if o is Node:
				var n: Node = o
				if not n.is_inside_tree(): out.out_tree = int(out.get("out_tree", 0)) + 1
		TYPE_ARRAY:
			var a: Array = v
			out.size = int(out.get("size", 0)) + a.size()
			if depth < 3: for x in a: _desc(x, depth + 1, out)
		TYPE_DICTIONARY:
			var d: Dictionary = v
			out.size = int(out.get("size", 0)) + d.size()
			if depth < 3:
				for k in d.keys():     # (keys(): save397, never `for k in d` with possibly freed keys)
					if typeof(k) == TYPE_OBJECT: out.objkeys = int(out.get("objkeys", 0)) + 1
					_desc(k, depth + 1, out); _desc(d[k], depth + 1, out)

func _holds(v: Variant) -> Dictionary:
	_seen.clear()
	var out := {}
	_desc(v, 0, out)
	return out

static func _scripts(dir: String, out: Array) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"): out.append(dir + f)
	for d in DirAccess.get_directories_at(dir): _scripts(dir + d + "/", out)

static var _re: RegEx
static func _static_names(path: String) -> Array:
	if _re == null: _re = RegEx.new(); _re.compile("(?m)^static var ([A-Za-z_][A-Za-z0-9_]*)")
	var out: Array = []
	for m in _re.search_all(FileAccess.get_file_as_string(path)): out.append(m.get_string(1))
	return out

func census(tree: SceneTree) -> Dictionary:
	var c := { statics = {}, autoload = {}, survivors = {}, kinds = {}, classes = {}, counts = {}, conns = {}, where = {} }
	# static vars of loaded scripts
	var paths: Array = []
	_scripts("res://scripts/", paths)
	for p in paths:
		if not ResourceLoader.has_cached(p): continue
		var s: Script = load(p)
		for nm in _static_names(p):
			var v = s.get(nm)
			var t := typeof(v)
			if t != TYPE_OBJECT and t != TYPE_ARRAY and t != TYPE_DICTIONARY: continue
			if t == TYPE_OBJECT and v != null and is_instance_valid(v) and v is Resource: continue     # (cached meshes, materials ...)
			var h := _holds(v)
			if t == TYPE_OBJECT and v == null: h["null"] = 1
			c.statics["%s.%s" % [p.get_file().get_basename(), nm]] = h
	# autoloads' variables and root survivors
	var scene := tree.current_scene
	for n in tree.root.get_children():
		if n == scene: continue
		var is_auto := ProjectSettings.has_setting("autoload/" + n.name)
		var bucket: Dictionary = c.autoload if is_auto else c.survivors
		var kind := preload("res://scripts/level/nodes296/nodes296_census.gd").kind(n)
		if not is_auto: c.counts["survivor " + kind] = int(c.counts.get("survivor " + kind, 0)) + 1
		for pr in n.get_property_list():
			if not (int(pr.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE): continue
			var v = n.get(pr.name)
			var t := typeof(v)
			if t != TYPE_OBJECT and t != TYPE_ARRAY and t != TYPE_DICTIONARY: continue
			if t == TYPE_OBJECT and v != null and is_instance_valid(v) and v is Resource: continue
			bucket["%s.%s" % [kind, pr.name]] = _holds(v)
		for sg in n.get_signal_list():
			var k := "conn %s.%s" % [n.name, sg.name]
			var cl := n.get_signal_connection_list(sg.name)
			if cl.size() > 0: c.counts[k] = cl.size()
			for cn in cl:
				var o: Object = (cn.callable as Callable).get_object()
				var who := "?"
				if o == null: who = "(no object)"
				elif not is_instance_valid(o): who = "(freed)"
				else:
					var osc: Script = o.get_script()
					who = (osc.resource_path.get_file() if osc else o.get_class()) + "." + String((cn.callable as Callable).get_method())
					if o is Node and not (o as Node).is_inside_tree(): who += " (out of tree)"
					elif o is Script: who += " (" + String((o as Script).resource_path).get_file() + ")"
					elif not (o is Node): who += " (" + o.get_class() + ")"
				var ck := "%s.%s <- %s" % [n.name, sg.name, who]
				c.conns[ck] = int(c.conns.get(ck, 0)) + 1
		if is_auto:
			for mk in n.get_meta_list(): if mk != KEY: c.autoload["%s.meta.%s" % [n.name, mk]] = _holds(n.get_meta(mk))
	for sg in ["node_added", "node_removed", "process_frame", "physics_frame", "tree_changed", "scene_changed"]:
		c.counts["conn tree." + sg] = tree.get_signal_connection_list(sg).size()
	# what the layers built
	var K := preload("res://scripts/level/nodes296/nodes296_census.gd")
	var stack: Array = [scene] if scene else []
	var mm_inst := 0
	var total := 0
	while not stack.is_empty():
		var x: Node = stack.pop_back()
		total += 1
		var k: String = K.kind(x)
		c.kinds[k] = int(c.kinds.get(k, 0)) + 1
		var cl := x.get_class()
		if cl in CLASSES: c.classes[cl] = int(c.classes.get(cl, 0)) + 1
		var pp := x.get_parent()
		var wk: String = K.short(String(pp.get_path()) if pp else "-") + " / " + k
		c.where[wk] = int(c.where.get(wk, 0)) + 1
		if x is MultiMeshInstance3D and (x as MultiMeshInstance3D).multimesh: mm_inst += (x as MultiMeshInstance3D).multimesh.instance_count
		for ch in x.get_children(true): stack.append(ch)
	c.counts["nodes in scene"] = total
	c.counts["multimesh instances"] = mm_inst
	c.counts["tweens live"] = tree.get_processed_tweens().size()
	c.counts["orphan nodes"] = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	c.counts["objects"] = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	c.counts["resources"] = int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
	c.counts["physics active"] = int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS))
	c.counts["groups enemies"] = tree.get_nodes_in_group("enemies").size()
	var sc: Array = preload("res://scripts/level/reload410/reload410.gd").scans
	if not sc.is_empty(): c.counts["batch walk visits"] = int(sc[-1][0]); c.counts["batch walk held"] = int(sc[-1][3]); c.walk_ms = float(sc[-1][1])
	c.counts["Snd loops"] = (Snd.get("loops") as Dictionary).size() if Snd.get("loops") is Dictionary else -1
	return c

func _bad(h: Dictionary) -> bool:
	return int(h.get("freed", 0)) > 0 or int(h.get("out_tree", 0)) > 0

## a holder is stale on a later load when it holds more freed objects / nodes out of the tree than on load 1 by more
## than the ordinary churn of a level (a few freed pickups, bots), or all it holds is freed
func _stale(x: Dictionary, y: Dictionary) -> bool:
	var fy := int(y.get("freed", 0)) + int(y.get("out_tree", 0)); var fx := int(x.get("freed", 0)) + int(x.get("out_tree", 0))
	var spare: bool = int(x.get("out_tree", 0)) > 0 and int(x.get("out_tree", 0)) == int(x.get("objs", 0)) and int(y.get("out_tree", 0)) == int(x.get("out_tree", 0)) and int(y.get("freed", 0)) == 0      # t859: all off the tree on the first load too: parts made ahead (o638's cranks)
	return (fy > 0 and fy >= int(y.get("objs", 0)) and not spare) or fy > fx * 2 + 4

func _print_census(c: Dictionary) -> void:
	var bad := 0
	for b in ["statics", "autoload", "survivors"]:
		for k in c[b]:
			var h: Dictionary = c[b][k]
			if _bad(h):
				bad += 1
				print("[reload410] load %d STALE %s %s %s" % [c.load, b, k, h])
	print("[reload410] load %d: walk %s ms, nodes %d, tweens %d, orphans %d, objects %d, stale holders %d" % [c.load, c.get("walk_ms", -1), c.counts["nodes in scene"],
		c.counts["tweens live"], c.counts["orphan nodes"], c.counts["objects"], bad])

func _finish() -> void:
	var L: Array = st.loads
	var a: Dictionary = L[0]
	var fails := 0
	print("[reload410] DIFF ===== load 1 (%s) vs later loads" % a.how)
	for i in range(1, L.size()):
		var b: Dictionary = L[i]
		var rows: Array = []
		for sect in ["kinds", "classes", "counts", "conns", "where"]:
			var keys: Dictionary = {}
			for k in a[sect]: keys[k] = true
			for k in b[sect]: keys[k] = true
			for k in keys:
				var x := int(a[sect].get(k, 0)); var y := int(b[sect].get(k, 0))
				if x != y: rows.append([absi(y - x), "%s %s: %d -> %d (%+d)" % [sect, k, x, y, y - x]])
		for sect in ["statics", "autoload", "survivors"]:
			var keys: Dictionary = {}
			for k in a[sect]: keys[k] = true
			for k in b[sect]: keys[k] = true
			for k in keys:
				var x: Dictionary = a[sect].get(k, {}); var y: Dictionary = b[sect].get(k, {})
				if _stale(x, y): fails += 1; rows.append([100000, "%s %s STALE: %s -> %s" % [sect, k, x, y]])
				elif int(x.get("size", 0)) != int(y.get("size", 0)) or int(x.get("objs", 0)) != int(y.get("objs", 0)):
					rows.append([absi(int(y.get("size", 0)) - int(x.get("size", 0))) + absi(int(y.get("objs", 0)) - int(x.get("objs", 0))), "%s %s: %s -> %s" % [sect, k, x, y]])
		rows.sort_custom(func(p, q): return p[0] > q[0])
		print("[reload410] DIFF load 1 -> load %d (%s): %d rows differ" % [b.load, b.how, rows.size()])
		for r in rows.slice(0, 140): print("[reload410]   %s" % r[1])
	var f := FileAccess.open("user://reload410_census.json", FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(L, " ")); f.close()
	print("[reload410] %s" % ("ALL PASS" if fails == 0 else "FAILED"))
	print("[reload410] DONE %d stale holders in later loads (%.0f s)" % [fails, (Time.get_ticks_msec() - int(st.t0)) / 1000.0])
	Game.remove_meta(KEY)
	get_tree().quit(0 if fails == 0 else 1)

# ---------------------------------------------------------------- stills (`--reload410-shot=<prefix>`, needs a window)
## the same plat173 ledges / pads seen after each load (load 1's spots): with the fix their textured tops come back after
## a Quit to Title, without it a later load leaves them as the plain boxes
func _shots(load_n: int) -> void:
	var pre := ""
	for a in OS.get_cmdline_user_args(): if a.begins_with("--reload410-shot="): pre = a.substr(17)
	if pre == "" or DisplayServer.get_name() == "headless": return
	var P := preload("res://scripts/level/plat173/plat173.gd")
	if not st.has("spots"):
		var sp: Array = []
		for t in P._tcache:
			if is_instance_valid(t.mi): sp.append([String(t.name), (t.mi as Node3D).global_position])
		st.spots = sp
	var want := ["ledge_scrap", "pad_stone", "ledge_tread"]
	for w in want:
		var hit: Array = []
		for e in st.spots: if String(e[0]).begins_with(w): hit = e; break
		if hit.is_empty(): continue
		var p: Vector3 = hit[1]
		var cam := Camera3D.new(); cam.fov = 55.0
		Game.main.add_child(cam)
		cam.global_position = p + Vector3(3.2, 2.6, 3.2)
		cam.look_at(p, Vector3.UP)
		cam.current = true
		Game.player.global_position = p + Vector3(40, 0, 40)
		await _frames(30)
		var img := get_viewport().get_texture().get_image()
		var f := "%s_load%d_%s.png" % [pre, load_n, w]
		img.save_png(f)
		print("[reload410] still %s (%s at %s)" % [f, hit[0], p])
		cam.queue_free()
		await _frames(2)
