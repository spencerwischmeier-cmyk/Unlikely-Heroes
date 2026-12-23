extends RefCounted
## o838 (2026-12-23): closing the game while spike504's sliced searches wait for their next frame left them waiting for ever:
## "1 resources still in use at exit" (spike504.gd) and a handful of leaked objects. A wait in a node's own function is dropped with
## the node, but these are static functions, so nothing dropped them. They now also wake when their owner leaves the tree, get false
## and end, as flake265's waits do one frame after a level reload. `--no-o838` = as before.
static var ON := not OS.get_cmdline_user_args().has("--no-o838")
const F := preload("res://scripts/level/flake265/flake265.gd")

class Wait extends RefCounted:
	signal go(on: bool)
	func tick() -> void: go.emit(true)
	## t1098: who left the tree in this frame. A node that is leaving still counts as inside the tree, so a job that did one more
	## step after its wait ended with false (step560, a search asked again) began a new wait on it that nothing woke any more
	static var left := {}
	static var left_f := -1
	var id := 0
	func leave() -> void:
		if left_f != Engine.get_process_frames(): left_f = Engine.get_process_frames(); left.clear()
		left[id] = true
		go.emit(false)

## flake265.frame() for static functions: false when `n` left the tree meanwhile, said at once
static func frame(n: Node, physics := false) -> bool:
	if not ON or F.PROF: return await F.frame(n, physics)
	if not is_instance_valid(n) or not n.is_inside_tree(): return false
	if Wait.left_f == Engine.get_process_frames() and Wait.left.has(n.get_instance_id()): return false
	var t := n.get_tree()
	var w := Wait.new()
	w.id = n.get_instance_id()
	var next: Signal = t.physics_frame if physics else t.process_frame
	next.connect(w.tick, CONNECT_ONE_SHOT)
	n.tree_exiting.connect(w.leave, CONNECT_ONE_SHOT)
	var on: bool = await w.go
	if on and is_instance_valid(n): n.tree_exiting.disconnect(w.leave)
	elif next.is_connected(w.tick): next.disconnect(w.tick)
	return on and is_instance_valid(n) and n.is_inside_tree()

## ResourceLoader.load_threaded_request(), with the path noted: a file asked for and never collected stayed behind in the engine at the
## end ("ObjectDB instances leaked at exit", one per file), so what is still waiting is collected as the game closes. The engine
## waits for the files being read at that moment anyway.
static var _asked := {}
static var _hooked := false
static func ask(path: String, type := "", sub_threads := false) -> Error:
	if ON:
		_asked[path] = true
		_hook()
	return ResourceLoader.load_threaded_request(path, type, sub_threads)

## `f` on a thread of its own. A plain load() on a worker of the engine's pool leaves one small object behind per file (seen in an
## empty project too); on a Thread it doesn't. `stop` is called when the game closes with it still running, then it is waited for.
static func run(f: Callable, stop := Callable()) -> Thread:
	var th := Thread.new()
	th.start(f)
	_threads.append([th, stop])
	_hook()
	return th
static var _threads: Array = []

## load614.later() on a thread of its own (its jobs write the lists for the next launch and load a script for it)
static func later(what: Callable) -> void:
	const L614 := preload("res://scripts/level/load614/load614.gd")
	if ON and L614.ON and OS.get_name() != "Web" and DisplayServer.get_name() != "headless": run(what)
	else: L614.later(what)

static func _hook() -> void:
	if _hooked: return
	_hooked = true
	var tree := Engine.get_main_loop() as SceneTree
	if tree and tree.root: tree.root.tree_exiting.connect(_collect)
	else: _hook_late.call_deferred()       # (asked by the first autoload, while the engine is still starting)
static func _hook_late() -> void: _hooked = false; _hook()

static func _collect() -> void:
	for j: Array in _threads:
		if not (j[0] as Thread).is_started(): continue
		if (j[1] as Callable).is_valid(): (j[1] as Callable).call()
		(j[0] as Thread).wait_to_finish()
	_threads.clear()
	for p: String in _asked:
		for i in 8:       # (one path can have been asked for by several)
			if ResourceLoader.load_threaded_get_status(p) in [ResourceLoader.THREAD_LOAD_INVALID_RESOURCE, ResourceLoader.THREAD_LOAD_FAILED]: break
			ResourceLoader.load_threaded_get(p)
	_asked.clear()
