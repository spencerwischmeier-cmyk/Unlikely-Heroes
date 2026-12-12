extends RefCounted
## load312 probe (`--load312-prof`, test-only): how much of the level build is spent in the tree's node_added
## listeners (every node the build adds calls each of them). Counts the nodes added from Game._ready to the first
## frame, then times each listener on 2,000 of the built nodes (side effects of the replay don't matter: the run quits).
static var ON: bool = OS.get_cmdline_user_args().has("--load312-prof")
static var added := 0
static var _nodes: Array = []

static func start(tree: SceneTree) -> void:
	if not ON: return
	tree.node_added.connect(func(n): added += 1; if _nodes.size() < 4000 and added % 5 == 0: _nodes.append(weakref(n)))
	tree.process_frame.connect(func(): report(tree), CONNECT_ONE_SHOT)

static func report(tree: SceneTree) -> void:
	var live: Array = []
	for w in _nodes:
		var n = w.get_ref()
		if n != null and (n as Node).is_inside_tree(): live.append(n)
	live = live.slice(0, 2000)
	print("[load312] nodes added during the build: %d; listeners: %d; sample %d" % [added, tree.node_added.get_connections().size(), live.size()])
	var tot := 0.0
	for c in tree.node_added.get_connections():
		var cb: Callable = c.callable
		var o = cb.get_object()
		var who := "%s.%s" % [str(o.get_script().resource_path.get_file()) if o and o.get_script() else str(o), cb.get_method()]
		if who.begins_with("load312_prof") or str(cb.get_method()) == "<anonymous lambda>" and o == null: who += "(lambda)"
		var t0 := Time.get_ticks_usec()
		for n in live:
			if is_instance_valid(n): cb.call(n)
		var us := float(Time.get_ticks_usec() - t0) / maxf(live.size(), 1)
		tot += us
		print("[load312] listener %-45s %6.2f us/node  => %6.0f ms over the build" % [who, us, us * added / 1000.0])
	var out := FileAccess.open("user://load312_cached.txt", FileAccess.WRITE)
	_walk("res://scripts", out)
	out.close()
	print("[load312] all listeners %.2f us/node => %.0f ms over the build" % [tot, tot * added / 1000.0])

static func _walk(d: String, out: FileAccess) -> void:
	for f in DirAccess.get_files_at(d):
		if f.ends_with(".gd") and ResourceLoader.has_cached(d + "/" + f): out.store_line(d + "/" + f)
	for s in DirAccess.get_directories_at(d): _walk(d + "/" + s, out)
