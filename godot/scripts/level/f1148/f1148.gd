extends RefCounted
## f1148 (2026-12-26), two crashes that came from the engine (4.7.2). `--no-f1148` = off.
##
## CLOSING  "corrupted size vs. prev_size in fastbins" and the like, about 1 close in 25 of a short test. A function paused in an `await` that waits for
## another paused function outlives the level: the two hold each other. The engine drops them at its very last step, when an inline `func`
## in one of them can be the last thing holding its own script. The script then goes first and the `func` signs itself off a list that is
## already gone (a double free). Two crash dumps named o953's look through the level for cam495. at_close() lets such pairs go once the
## level has left, while the engine still holds every script.
##
## LOADING  The engine settles each sum on untyped values (`a.b + c`, `d[i] == 0`) the first time the line runs, and notes the result in the
## script itself in three steps with no lock for readers. A second thread on the same line between two of the steps jumps to address 0.
##   WorkerThreadPool.add_group_task(F1148.first(&"name", work), ...)
## Once per launch and name, the other threads wait until one item is through; after that `work` is handed back as it is.
## Call it on the main thread. `work` must not wait for another worker job.
## Tiny projects that show both: manager/f1148/.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-f1148")

# ---------------------------------------------------------------- CLOSING
static func at_close() -> void:
	if not ON: return
	var root := (Engine.get_main_loop() as SceneTree).root
	var end := Callable(load("res://scripts/level/f1148/f1148.gd"), "_let_go")
	if not root.tree_exited.is_connected(end): root.tree_exited.connect(end)

static func _let_go() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null: return
	for sig: Signal in [tree.process_frame, tree.physics_frame]:
		for c: Dictionary in sig.get_connections(): _part(c.callable)

## from the innermost paused function out: whoever waits for it no longer does
static func _part(waiting: Callable) -> void:
	var o := waiting.get_object()
	if o == null or o.get_class() != "GDScriptFunctionState": return
	for c: Dictionary in Signal(o, &"completed").get_connections():
		_part(c.callable)
		(c.signal as Signal).disconnect(c.callable)

# ---------------------------------------------------------------- LOADING
static var _gates := {}         # name -> [Mutex, first item through?]

static func first(what: StringName, work: Callable) -> Callable:
	if not ON: return work
	if not _gates.has(what): _gates[what] = [Mutex.new(), false]
	var gate: Array = _gates[what]
	var m: Mutex = gate[0]
	m.lock(); var through: bool = gate[1]; m.unlock()
	return work if through else Callable(load("res://scripts/level/f1148/f1148.gd"), "_run").bind(work, gate)

static func _run(i: int, work: Callable, gate: Array) -> void:
	var m: Mutex = gate[0]          # typed all through: nothing here is settled on the first run
	m.lock()
	var through: bool = gate[1]
	if not through:
		work.call(i); gate[1] = true
	m.unlock()
	if through: work.call(i)
