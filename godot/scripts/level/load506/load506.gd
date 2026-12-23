extends RefCounted
## load506: no freeze at start-up on processors with few threads. `--no-load506` = load246 asks for the models all at once,
## as before; `--load246-log` prints what this did.
##  The engine keeps one lock for all its standard materials. When the level build changes a material, it frees the old
##  shader inside that lock and waits there for the shader's pipeline compile, which is a job for a worker thread. A worker
##  that loads a model sets up the model's materials and waits for the same lock. load246 asked for all ~34 models at once,
##  so on a 4-thread processor every worker could be waiting for the lock, none was left to compile, and the game stood
##  still for good (PC renderer only: the web / phone one has no such compile jobs).
##  Below 8 threads the models of load246's list are now loaded by one runner job, one after another: with load495's
##  script compile counted too, two workers of four are left over. Textures, shaders and fonts don't take that lock and
##  are asked for as before. Same models, same scene; about 3 s slower to the title on 4 threads than a launch that
##  didn't freeze, far quicker than no preload. From 8 threads on nothing changes (no freeze seen there).
##  One runner, not several: with 13 runners on 16 threads 3 of 14 launches stood still in another way, loads waiting
##  for each other inside the engine's loader.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-load506")
const O838 := preload("res://scripts/level/o838/o838.gd")
const MODELS := ["glb", "gltf", "tscn", "scn", "tres", "res"]     # what can hold a material
const FEW := 8     # threads
static var _list: PackedStringArray = []
static var _kept: Array = []       # what the runner loaded, held until the title like load246's own requests
static var _tasks: PackedInt64Array = []
static var _thread: Thread = null     # o838: in place of the pool task
static var _stop := false          # the title is up: finish the model in hand and end

## load246.start: true = not for load246, the runner loads this one
static func takes(p: String) -> bool:
	if not ON or not _tasks.is_empty() or _thread or threads() >= FEW or not MODELS.has(p.get_extension().to_lower()): return false
	_list.append(p)
	return true

static func start() -> void:
	if _list.is_empty() or not _tasks.is_empty() or _thread: return
	if threads() < 3: _list.clear(); return     # (no worker to spare: the build loads the models itself)
	if O838.ON: _thread = O838.run(_run, func(): _stop = true)
	else: _tasks.append(WorkerThreadPool.add_task(_run, false, "load506"))

static func threads() -> int:
	var n: int = ProjectSettings.get_setting("threading/worker_pool/max_threads", -1)
	return n if n > 0 else OS.get_processor_count()

static func _run() -> void:
	for p in _list:
		if _stop: return
		_kept.append(load(p))     # (one the build is loading already: waits for it, and the other way round)

## load246.at_title: the build holds what it uses by now. Never waits for a runner that is still loading: a load can need the
## main thread, and the two would wait for each other for good. It tells it to stop and looks again next frame.
static func release() -> void:
	if _tasks.is_empty() and _thread == null: return
	_stop = true
	if _thread.is_alive() if _thread else not WorkerThreadPool.is_task_completed(_tasks[0]):
		(Engine.get_main_loop() as SceneTree).process_frame.connect(release, CONNECT_ONE_SHOT)
		return
	for t in _tasks: WorkerThreadPool.wait_for_task_completion(t)
	if _thread and _thread.is_started(): _thread.wait_to_finish()
	_thread = null
	if preload("res://scripts/level/load246/load246.gd").LOG: print("[load506] %d models loaded by the runner" % _kept.size())
	_tasks.clear()
	_kept.clear()
	_list.clear()
	_stop = false
