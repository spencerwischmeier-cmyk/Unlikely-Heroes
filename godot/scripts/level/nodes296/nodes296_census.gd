extends Node
## nodes296 census (`--nodes296-census[=secs]`, default every 30 game seconds): counts every node in the tree by
## class (script file when it has one) and by "parent path / class", and prints the total and the 15 groups that
## grew most since the first census. At exit (or `--nodes296-quit=<s>` game seconds) a last census with the whole
## growth table. `--nodes296-base=<s>` takes the first census later (the level builds for ~60 s). Names are cut at the first digit run so "@Node3D@12345" style names group together.
var every := 30.0
var quit_at := -1.0
var t := 0.0
var next := 5.0
var first := {}
var first_par := {}
var n0 := 0
## `--nodes296-who=<s>`: until <s> game seconds, every node added is booked to the script line that added it
## (Engine.capture_script_backtraces), and the table is printed then.
var who_until := -1.0
var who := {}
## `--nodes296-live`: after the first census every node added is booked to the script line that added it, and each
## census lists how many of those are still in the tree, by creator (what piles up and who makes it).
var live := false
var born := {}          # instance id -> creator key

static func creator(n: Node) -> String:
	var k := "(engine)"
	for bt in Engine.capture_script_backtraces():
		for i in bt.get_frame_count():
			var f: String = bt.get_frame_file(i)
			if f.ends_with("nodes296_census.gd"): continue
			k = "%s:%d %s" % [f.get_file(), bt.get_frame_line(i), bt.get_frame_function(i)]
			break
		break
	return k + " / " + kind(n)

func _added(n: Node) -> void:
	if live and not first.is_empty(): born[n.get_instance_id()] = creator(n)
	if t > who_until: return
	var k := creator(n)
	who[k] = int(who.get(k, 0)) + 1

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--nodes296-census="): every = float(a.substr(18))
		if a.begins_with("--nodes296-quit="): quit_at = float(a.substr(16))
		if a.begins_with("--nodes296-base="): next = float(a.substr(16))
		if a.begins_with("--nodes296-who="): who_until = float(a.substr(15))
		if a == "--nodes296-live": live = true
	if who_until > 0.0 or live: get_tree().node_added.connect(_added)

static func kind(n: Node) -> String:
	var s: Script = n.get_script()
	if s and s.resource_path != "": return s.resource_path.get_file()
	return n.get_class()

static func short(p: String) -> String:
	var re := RegEx.new(); re.compile("[0-9]+")
	return re.sub(p, "#", true)

func census() -> Array:
	var by := {}
	var par := {}
	var st: Array = [get_tree().root]
	var n := 0
	while not st.is_empty():
		var x: Node = st.pop_back()
		n += 1
		var k := kind(x)
		by[k] = int(by.get(k, 0)) + 1
		var pp := x.get_parent()
		var pk := short(String(pp.get_path()) if pp else "-") + " / " + k
		par[pk] = int(par.get(pk, 0)) + 1
		for c in x.get_children(true): st.append(c)
	return [n, by, par]

func _process(dt: float) -> void:
	t += dt
	if who_until > 0.0 and t > who_until:
		who_until = -1.0
		var rows: Array = []
		for k in who: rows.append([who[k], k])
		rows.sort_custom(func(a, b): return a[0] > b[0])
		for r in rows.slice(0, 40): print("[nodes296] who +%d %s" % [r[0], r[1]])
	if t < next: return
	next = t + every
	_report(false)
	if quit_at > 0.0 and t >= quit_at: _report(true); get_tree().quit()

func _report(full: bool) -> void:
	var c := census()
	var n: int = c[0]
	if first.is_empty():
		first = c[1]; first_par = c[2]; n0 = n
		print("[nodes296] t=%.0f nodes %d (first census, level built %s)" % [t, n, built(get_tree())]); return
	var rows: Array = []
	for k in c[2]:
		var d: int = int(c[2][k]) - int(first_par.get(k, 0))
		if d != 0: rows.append([d, k, int(c[2][k])])
	rows.sort_custom(func(a, b): return a[0] > b[0])
	var krows: Array = []
	for k in c[1]:
		var d: int = int(c[1][k]) - int(first.get(k, 0))
		if d != 0: krows.append([d, k, int(c[1][k])])
	krows.sort_custom(func(a, b): return a[0] > b[0])
	print("[nodes296] t=%.0f nodes %d (%+d since first), orphans %d, objects %d, level built %s" % [t, n, n - n0, Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_COUNT), built(get_tree())])
	for r in krows.slice(0, 40 if full else 10): print("[nodes296]   type %+d %s (now %d)" % [r[0], r[1], r[2]])
	for r in rows.slice(0, 40 if full else 12): print("[nodes296]   where %+d %s (now %d)" % [r[0], r[1], r[2]])
	if live:
		var by := {}
		var gone: Array = []
		for id in born:
			if is_instance_id_valid(id) and (instance_from_id(id) as Node).is_inside_tree(): by[born[id]] = int(by.get(born[id], 0)) + 1
			else: gone.append(id)
		for id in gone: born.erase(id)
		var lr: Array = []
		for k in by: lr.append([by[k], k])
		lr.sort_custom(func(a, b): return a[0] > b[0])
		for r in lr.slice(0, 25 if full else 15): print("[nodes296]   live %d %s" % [r[0], r[1]])

## True once the level's own build has finished (nodes296.built: batcher and pop222 done).
static func built(_tree: SceneTree) -> bool:
	var pp: Node = Game.level.get_node_or_null("Pop222") if is_instance_valid(Game.level) else null
	var bt: Node = Game.main.get_node_or_null("ZzzBatcher") if is_instance_valid(Game.main) else null
	return (bt == null or bool(bt.get("done"))) and (pp == null or not pp.is_processing())
