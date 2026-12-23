extends RefCounted
## f756 (2026-12-23): quitting never leaves a job of ours running. `--no-f756` = off.
## A job handed to the engine's worker threads that nobody waits for is still running when the engine takes the scripts apart
## on a quit: it then works on freed objects (a crash on closing) or is never picked up (the game stays in memory, as with
## g630 before its fix). A coroutine that waits for its job doesn't help: the engine drops it with the level.
##   F756.track(task)          a job nobody comes back for (add_task): waited for here, at the quit at the latest
##   F756.hold(node, wait)     a job a coroutine waits for: `wait` runs once, at the call of what hold() returns or when `node`
##                             leaves the tree, whichever is first
static var ON: bool = not OS.get_cmdline_user_args().has("--no-f756")
static var _tasks: PackedInt64Array = []

static func track(task: int) -> void:
	if not ON: return
	for i in range(_tasks.size() - 1, -1, -1):          # the ones done meanwhile are handed back
		if WorkerThreadPool.is_task_completed(_tasks[i]): WorkerThreadPool.wait_for_task_completion(_tasks[i]); _tasks.remove_at(i)
	_tasks.append(task)
	var root := (Engine.get_main_loop() as SceneTree).root       # (it leaves the tree only on a quit, after every level node)
	var end := Callable(load("res://scripts/level/f756/f756.gd"), "finish")
	if not root.tree_exited.is_connected(end): root.tree_exited.connect(end)

static func finish() -> void:
	for t in _tasks: WorkerThreadPool.wait_for_task_completion(t)
	_tasks.clear()

static func hold(n: Node, wait: Callable) -> Callable:
	var state := { done = false }
	var once := func() -> void:
		if not state.done: state.done = true; wait.call()
	if ON: n.tree_exiting.connect(once, CONNECT_ONE_SHOT)
	return once
