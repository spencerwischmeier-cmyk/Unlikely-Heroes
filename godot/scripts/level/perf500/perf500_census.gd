extends Node
## perf500 (debug only): what the engine itself spends a frame. `--perf500-census` (with --fixed-fps 60, headless): each group
## is switched off and on every BLOCK frames inside one run, which cancels the machine's ups and downs, and the difference
## in whole-frame time is printed. Quits when done. `--perf500-only=a,b` measures those groups only.
class Late extends Node:
	signal done
	func _process(_d: float) -> void: done.emit()

const BLOCK := 17
var ROUNDS := 12              # `--perf500-rounds=N`
var groups: Array = []       # [name, Callable(off: bool), count]
var gi := -1
var f := 0
var last := 0
var on_t: Array = []
var off_t: Array = []
var off := false
var wait := 25.0

func _ready() -> void:
	process_priority = -200000
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--perf500-rounds="): ROUNDS = int(a.get_slice("=", 1))

func _all(cls: String, filt := Callable()) -> Array:
	var out := get_tree().root.find_children("*", cls, true, false)
	return out.filter(filt) if filt.is_valid() else out

func _add(n: String, nodes: Array, fn: Callable) -> void:
	groups.append([n, func(o: bool): for x in nodes: if is_instance_valid(x): fn.call(x, o), nodes.size()])

func _build() -> void:
	groups.append(["nothing (the noise)", func(_o: bool): pass, 0])
	groups.append(["physics step", func(o: bool): PhysicsServer3D.set_active(not o), 0])
	groups.append(["navigation", func(o: bool): NavigationServer3D.set_active(not o), NavigationServer3D.get_maps().size()])
	groups.append(["physics interpolation", func(o: bool): get_tree().physics_interpolation = not o, 0])
	groups.append(["2D physics", func(o: bool): PhysicsServer2D.set_active(not o), 0])
	var ap := {}
	_add("AnimationMixer", _all("AnimationMixer", func(n): return n.active), func(n, o): n.active = not o)
	_add("CPUParticles3D", _all("CPUParticles3D", func(n): return n.emitting), func(n, o): n.set_process_internal(not o))
	_add("GPUParticles3D", _all("GPUParticles3D", func(n): return n.emitting), func(n, o): n.set_process_internal(not o))
	_add("AudioStreamPlayer3D", _all("AudioStreamPlayer3D", func(n): return n.playing), func(n, o): n.set_physics_process_internal(not o); n.stream_paused = o)
	_add("AudioStreamPlayer", _all("AudioStreamPlayer", func(n): return n.playing), func(n, o): n.stream_paused = o)
	_add("AnimatableBody3D", _all("AnimatableBody3D"), func(n, o): n.process_mode = Node.PROCESS_MODE_DISABLED if o else Node.PROCESS_MODE_INHERIT)
	_add("Area3D monitoring", _all("Area3D", func(n): return n.monitoring), func(n, o): n.monitoring = not o)
	_add("every script (_process)", _all("Node", func(n): return n.is_processing() and n != self), func(n, o): n.set_process(not o))
	_add("every script (_physics_process)", _all("Node", func(n): return n.is_physics_processing()), func(n, o): n.set_physics_process(not o))
	_add("Label3D shown", _all("Label3D", func(n): return n.visible), func(n, o): n.visible = not o)
	var lv: Node = Game.level
	if lv: groups.append(["the level hidden", func(o: bool): lv.visible = not o, 1])
	groups.append(["HUD layers", func(o: bool): for c in _all("CanvasLayer"): c.visible = not o, 0])
	for c in _all("CanvasLayer", func(n): return n.visible):
		groups.append(["layer %s (%d)" % [c.get_path(), c.find_children("*", "CanvasItem", true, false).size()], func(o: bool): if is_instance_valid(c): c.visible = not o, 1])
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--perf500-only="):
			var keep := a.get_slice("=", 1).split(",")
			groups = groups.filter(func(g): for k in keep: if String(g[0]).contains(k): return true; return false)

func _process(dt: float) -> void:
	var now := Time.get_ticks_usec()
	var us := now - last
	last = now
	wait -= dt
	if wait > 0.0: return
	if gi < 0:
		if OS.get_cmdline_user_args().has("--perf500-movers"): set_process(false); _movers(); return
		_build(); gi = 0; f = 0; print("[perf500] nodes ", get_tree().get_node_count()); return
	f += 1
	var k := f % BLOCK
	if k >= 3: (off_t if off else on_t).append(us)
	if k == 0:
		off = not off
		groups[gi][1].call(off)
		if f >= BLOCK * ROUNDS * 2:
			if off: groups[gi][1].call(false); off = false
			on_t.sort(); off_t.sort()
			var a: float = on_t[on_t.size() / 2] / 1000.0; var b: float = off_t[off_t.size() / 2] / 1000.0
			print("[perf500] %-32s x%-5d on %.2f  off %.2f  costs %.2f ms" % [groups[gi][0], groups[gi][2], a, b, a - b])
			on_t.clear(); off_t.clear(); f = 0; gi += 1
			if gi >= groups.size(): print("[perf500] done"); get_tree().quit()

## who moves nodes, and in which step: every Node3D's own transform compared after each physics tick and each drawn frame
func _movers() -> void:
	var late := Late.new(); late.process_priority = 200000; add_child(late)
	var ns: Array = _all("Node3D")
	var was: Array = ns.map(func(n): return n.transform)
	var ph := {}; var pr := {}
	for k in 24:
		await get_tree().process_frame            # after this frame's physics steps, before the first _process
		_cmp(ns, was, ph, k)
		await late.done      # after every _process
		_cmp(ns, was, pr, k)
	for d in [["physics step", ph], ["drawn frame", pr]]:
		var rows: Array = d[1].keys(); rows.sort_custom(func(a, b): return d[1][a][0] > d[1][b][0])
		var sum := 0; var sub := 0
		for r in rows: sum += d[1][r][0]; sub += d[1][r][1]
		print("[perf500-movers] %s: %d moves in 24 frames, %d nodes under them" % [d[0], sum, sub])
		for r in rows.slice(0, 70): print("[perf500-movers]   %5d moves %6d under  %s" % [d[1][r][0], d[1][r][1], r])
	get_tree().quit()

func _cmp(ns: Array, was: Array, into: Dictionary, _k: int) -> void:
	for i in ns.size():
		var n = ns[i]
		if not is_instance_valid(n) or not n.is_inside_tree(): continue
		if n.transform == was[i]: continue
		was[i] = n.transform
		var o: Node = n
		while o != null and o.get_script() == null: o = o.get_parent()
		var pa := String(n.get_path()).trim_prefix("/root/Main/")
		var parts := pa.split("/")
		var key := "%s  %s  interp %s" % [String(o.get_script().resource_path).trim_prefix("res://scripts/") if o else "?", "/".join(parts.slice(0, 3)), "ON" if n.is_physics_interpolated() else "off"]
		if not into.has(key): into[key] = [0, 0]
		into[key][0] += 1; into[key][1] += n.find_children("*", "", true, false).size()
