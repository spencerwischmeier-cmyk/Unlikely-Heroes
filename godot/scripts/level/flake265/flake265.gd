extends RefCounted
## flake265: rare errors in the test battery. `--no-flake265` turns its runtime changes off.
##  - Headless runs (all the automated tests) use Godot's dummy renderer, whose mesh table is not thread-safe
##    (the real renderers' is). load246's preload and hitch200's warm-up load models on the engine's loader
##    threads while the main thread builds the level, and now and then a mesh made on a loader thread went
##    missing from that table ("Parameter "m" is null" in mesh_get_surface*). Whoever read it next then failed:
##    the static batcher built from an array of nulls (zzz_batcher._build_job, "Nil to PackedVector3Array"),
##    hitch200/pop222 logged engine errors. Both preloads only smooth load hitches, which headless has no use
##    for, so headless runs skip them. Players (real renderer) are unchanged.

static func no_threaded_loads() -> bool:
	return DisplayServer.get_name() == "headless" and not OS.get_cmdline_user_args().has("--no-flake265")

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-flake265")

## Safe waits for coroutines in nodes: `if not await F.frame(self): return`. A node taken out of the tree while it
## waits (a scene reload, a level freed mid-build) gets false instead of resuming with no tree (get_tree() null:
## "Invalid access to property or key 'process_frame' on a base object of type 'null instance'"). A freed node's
## coroutine is dropped by the engine either way.
static func frame(n: Node, physics := false) -> bool:
	if not is_instance_valid(n) or not n.is_inside_tree(): return false
	var t := n.get_tree()
	var pk := _prof_out() if PROF else ""
	await (t.physics_frame if physics else t.process_frame)
	if PROF: _prof_in(pk)
	return is_instance_valid(n) and n.is_inside_tree()

## boot299 (`--b299-prof`, debug only): the time each coroutine runs between two of these waits, by the line that
## waits, so start-up passes written as frame loops show up (perf193's per-node profiler cannot see them)
static var PROF: bool = OS.get_cmdline_user_args().has("--b299-prof")
static var prof_cost := {}     # key -> [usec total, slices, worst usec]
static var _prof_t := 0
static var _prof_key := ""
static func _prof_out() -> String:
	var st := get_stack()
	var k := "?"
	if st.size() > 2: k = "%s:%s %s" % [str(st[2].source).get_file(), st[2].line, st[2].function]
	if _prof_key != "":
		var d := Time.get_ticks_usec() - _prof_t
		var c: Array = prof_cost.get(_prof_key, [0, 0, 0])
		c[0] += d; c[1] += 1; c[2] = maxi(c[2], d)
		prof_cost[_prof_key] = c
		if d > 8000: print("[b299-prof] t=%.2f %.1f ms %s" % [Time.get_ticks_msec() / 1000.0, d / 1000.0, _prof_key])
	_prof_key = ""
	return k
## (boot299's logger, at the first callback after the signals): the last coroutine to resume has finished its slice
static func prof_close() -> void:
	if _prof_key == "": return
	_prof_in("")
	_prof_key = ""

static func _prof_in(k: String) -> void:
	if _prof_key != "":     # the last one to resume ended without waiting again
		var d := Time.get_ticks_usec() - _prof_t
		var c: Array = prof_cost.get(_prof_key + " (to its end)", [0, 0, 0])
		c[0] += d; c[1] += 1; c[2] = maxi(c[2], d)
		prof_cost[_prof_key + " (to its end)"] = c
		if d > 8000: print("[b299-prof] t=%.2f %.1f ms %s (to its end)" % [Time.get_ticks_msec() / 1000.0, d / 1000.0, _prof_key])
	_prof_key = k; _prof_t = Time.get_ticks_usec()

## the same for `await get_tree().create_timer(...).timeout` (same arguments as create_timer)
static func wait(n: Node, secs: float, process_always := true, process_in_physics := false, ignore_time_scale := false) -> bool:
	if not is_instance_valid(n) or not n.is_inside_tree(): return false
	var pk := _prof_out() if PROF else ""
	await n.get_tree().create_timer(secs, process_always, process_in_physics, ignore_time_scale).timeout
	if PROF: _prof_in(pk)
	return is_instance_valid(n) and n.is_inside_tree()

## Scene reload with no gap: reload_current_scene() takes the old scene out of the tree at once but frees it only
## later in the frame (or the next one when called from input or physics), and every coroutine in it waiting on a
## tree signal resumed in between with no tree (the "after reload" script errors in wind225, dodger199, look164,
## liberation ...). The engine drops a freed node's coroutines quietly, so the old scene is freed right away.
## Call it deferred (`F.reload.call_deferred(get_tree())`), never from inside the old scene's own call stack.
static func reload(tree: SceneTree) -> void:
	var old := tree.current_scene
	tree.reload_current_scene()
	if on() and old != null and is_instance_valid(old): old.free()
