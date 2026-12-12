extends Node
## perf193 CPU profiler (debug only, off unless asked). `-- --perf193-prof` with --no-title --no-cutscenes --no-capture
## --at=<spot>; best with `--fixed-fps 60` (before `--`) so every frame gets the same 2 physics steps.
## Puts a timing mark right after every node that runs a _process/_physics_process callback (scripts,
## AnimationMixers, particles; same priority, as the next sibling) so the time between two marks is the cost of
## that node's callback (and of any processing children it has). Averages over `--p193-frames=N` frames (default
## 600) after `--p193-wait=S` seconds (default 8), re-marks new nodes every second, and prints the costliest
## scripts per frame (process + physics), top `--p193-top=N` (default 40), with node counts.

var frames_n := 600
var wait := 8.0
var top := 40
var spike_us := 0
var t := 0.0
var f := 0
var marks: Array = []
var proc_acc := {}     # key -> total us (process)
var phys_acc := {}     # key -> total us (physics)
var cnt := {}          # key -> nodes marked
var frame_acc := 0.0
var cb_acc := 0.0
var ph_acc := 0.0
var last_frame := 0
var prevs := {}
var started := false
var rescan := 0.0

class Mark extends Node:
	var p
	var key := ""
	var tp := 0
	var tph := 0
	var fp := -1
	var fph := -1
	var start := false
	func _process(_dt: float) -> void:
		if start: p._end_proc()
		tp = Time.get_ticks_usec(); fp = Engine.get_process_frames()
	func _physics_process(_dt: float) -> void:
		if start: p._end_phys()
		tph = Time.get_ticks_usec(); fph = Engine.get_physics_frames()

var m_start: Mark
var m_end: Mark

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--p193-frames="): frames_n = int(a.substr(14))
		if a.begins_with("--p193-wait="): wait = float(a.substr(12))
		if a.begins_with("--p193-top="): top = int(a.substr(11))
		if a.begins_with("--p193-spike="): spike_us = int(float(a.substr(13)) * 1000.0)   # hitch241: print any one callback over N ms
	process_priority = 2100000000   # after the end mark: the profiler's own work is outside what it measures
	get_tree().process_frame.connect(func():
		var now := Time.get_ticks_usec()
		if started and last_frame > 0: frame_acc += (now - last_frame) / 1000.0
		last_frame = now)

func _key(n: Node) -> String:
	if n is Mark or n == self: return ""
	var sc: Script = n.get_script()
	if sc and (n.is_processing() or n.is_physics_processing()):
		var p := sc.resource_path
		if p == "":
			var par := n.get_parent()
			p = "<inner script under %s>" % (par.get_script().resource_path.get_file() if par and par.get_script() else String(par.name) if par else "?")
		return p.trim_prefix("res://scripts/")
	if not n.can_process(): return ""
	if n is AnimationMixer and not (n as AnimationMixer).active: return ""
	if n.is_processing_internal() or n.is_physics_processing_internal() or (sc == null and (n.is_processing() or n.is_physics_processing())):
		return "<%s>" % n.get_class()
	return ""

func _mark_all() -> void:
	var stack: Array = [get_tree().root]
	var added := 0
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n.has_meta("p193m") or n.get_parent() == null: continue
		var k := _key(n)
		if k == "": continue
		n.set_meta("p193m", true)
		var m := Mark.new(); m.p = self; m.key = k
		m.process_priority = n.process_priority; m.process_physics_priority = n.process_physics_priority
		n.add_sibling.call_deferred(m)
		marks.append(m); cnt[k] = cnt.get(k, 0) + 1; added += 1
		# and one just before it: the time from the last mark to this one is work done by nothing marked
		var b := Mark.new(); b.p = self; b.key = "~between, before " + k
		b.process_priority = n.process_priority; b.process_physics_priority = n.process_physics_priority
		_before.call_deferred(n, b)
		marks.append(b)
		# a node with marked nodes under it: its own callback runs before theirs, so it also gets a mark as its
		# first child (else its cost lands on the first node marked under it)
		if n.get_child_count() > 0 and not n.has_meta("p193c"):
			n.set_meta("p193c", true)
			var c := Mark.new(); c.p = self; c.key = k
			c.process_priority = n.process_priority; c.process_physics_priority = n.process_physics_priority
			_first_child.call_deferred(n, c)
			marks.append(c)
	if m_start == null:
		m_start = Mark.new(); m_start.p = self; m_start.start = true; m_start.key = "<start>"
		m_start.process_priority = -2000000000; m_start.process_physics_priority = -2000000000
		m_end = Mark.new(); m_end.p = self; m_end.key = "<end>"
		m_end.process_priority = 2000000000; m_end.process_physics_priority = 2000000000
		get_tree().root.add_child.call_deferred(m_start); get_tree().root.add_child.call_deferred(m_end)
		marks.append(m_start); marks.append(m_end)
	if added > 0: print("[p193] marked %d more nodes (t=%.1f)" % [added, t])

func _before(n: Node, b: Node) -> void:
	if not is_instance_valid(n) or n.get_parent() == null: return
	var par := n.get_parent()
	par.add_child(b); par.move_child(b, n.get_index())

func _first_child(n: Node, c: Node) -> void:
	if not is_instance_valid(n): return
	n.add_child(c); n.move_child(c, 0)

func _gaps(phys: bool) -> void:
	# the marks stamped in the last completed pass: the previous process frame, or the latest physics step
	var want := Engine.get_process_frames() - 1
	if phys:
		want = -1
		for m in marks: if is_instance_valid(m) and m.fph > want: want = m.fph
	var arr: Array = []
	for m in marks:
		if is_instance_valid(m) and (m.fph if phys else m.fp) == want: arr.append(m)
	if arr.size() < 2: return
	arr.sort_custom(func(a, b): return (a.tph if phys else a.tp) < (b.tph if phys else b.tp))
	var acc: Dictionary = phys_acc if phys else proc_acc
	for i in range(1, arr.size()):
		var g: int = (arr[i].tph - arr[i - 1].tph) if phys else (arr[i].tp - arr[i - 1].tp)
		var k: String = arr[i].key
		acc[k] = acc.get(k, 0) + g
		if spike_us > 0 and g > spike_us: print("[p193 spike] t=%.2f %s %.1f ms %s @%s" % [Time.get_ticks_msec() / 1000.0, "phys" if phys else "proc", g / 1000.0, k, arr[i].get_parent().get_path() if arr[i].get_parent() else ""])
		if k.begins_with("~") and g > 200: prevs[k + " <- " + str(arr[i - 1].key) + " @" + str(arr[i - 1].get_parent().get_path() if arr[i - 1].get_parent() else "")] = prevs.get(k + " <- " + str(arr[i - 1].key) + " @" + str(arr[i - 1].get_parent().get_path() if arr[i - 1].get_parent() else ""), 0) + g
	var tot: float = ((arr.back().tph - arr[0].tph) if phys else (arr.back().tp - arr[0].tp)) / 1000.0
	if phys: ph_acc += tot
	else: cb_acc += tot

func _end_proc() -> void:
	if started: _gaps(false)
func _end_phys() -> void:
	if started: _gaps(true)

func _neighbours(name_: String) -> void:
	for n in get_tree().root.find_children(name_, "", true, false):
		var par := n.get_parent()
		var i := n.get_index()
		print("[p193] before %s (child %d of %s):" % [n.get_path(), i, par.get_path()])
		for k in range(maxi(0, i - 12), i):
			var c := par.get_child(k)
			var sub := c.find_children("*", "", true, false)
			var pr := sub.filter(func(x): return x.is_processing() or x.is_processing_internal() or x.is_physics_processing() or x.is_physics_processing_internal())
			print("[p193]   %s %s script=%s proc=%s int=%s subtree %d nodes, %d processing: %s" % [c.name, c.get_class(), c.get_script().resource_path.get_file() if c.get_script() else "-",
				c.is_processing(), c.is_processing_internal(), sub.size(), pr.size(), str(pr.slice(0, 6).map(func(x): return "%s<%s>" % [x.name, x.get_class()]))])

func _process(dt: float) -> void:
	t += dt
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--p193-near=") and t > wait: _neighbours(a.substr(12)); get_tree().quit(); return
	if t < wait - 1.0: return
	rescan -= dt
	if rescan <= 0.0: rescan = 1.0; _mark_all()
	if t < wait: return
	if not started:
		started = true; return
	f += 1
	if f < frames_n: return
	_report()

func _report() -> void:
	var rows: Array = []
	var keys := {}
	for k in proc_acc: keys[k] = true
	for k in phys_acc: keys[k] = true
	for k in keys:
		var a: float = proc_acc.get(k, 0) / 1000.0 / f
		var b: float = phys_acc.get(k, 0) / 1000.0 / f
		rows.append([a + b, a, b, cnt.get(k, 0), k])
	rows.sort_custom(func(x, y): return x[0] > y[0])
	print("[p193] %d frames: whole frame %.2f ms, process callbacks %.2f ms, physics callbacks %.2f ms (all steps), nodes %d" % [
		f, frame_acc / f, cb_acc / f, ph_acc / f, Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
	print("[p193]  total   proc   phys  nodes  script")
	for r in rows.slice(0, top): print("[p193] %6.3f %6.3f %6.3f  %5d  %s" % r)
	var pk := prevs.keys(); pk.sort_custom(func(a, b): return prevs[a] > prevs[b])
	for k in pk.slice(0, 12): print("[p193] gap %.3f ms  %s" % [prevs[k] / 1000.0 / f, k])
	get_tree().quit()
