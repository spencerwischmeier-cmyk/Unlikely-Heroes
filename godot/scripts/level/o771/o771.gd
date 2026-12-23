extends RefCounted
## o771 (2026-12-23): saving at a checkpoint can't hold up a frame. Off with `--no-o771`.
## The save's text takes about half a millisecond to build. Putting it on the disk is normally as quick, but swapping the
## new file in waits for the drive: with the drive busy that took up to 61 ms. So the text is still built on the spot (it is the
## game exactly as it was at that moment), and a worker thread writes it. Only the newest text matters: one waiting
## for the drive is replaced by a later one. Whoever reads or deletes the save calls `flush()` first, and so does the game on
## its way out. The web build writes as before.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o771") and not OS.has_feature("web")

static var _m := Mutex.new()
static var _want: Array = []      # [path, text] not picked up by the worker yet
static var _busy := false         # a worker is running and will look at _want again
static var _task := -1

static func put(path: String, text: String) -> void:
	if not ON: disk(path, text); return
	_m.lock()
	var other: bool = not _want.is_empty() and _want[0] != path
	_m.unlock()
	if other: flush()      # (another file, tests only: both get written)
	_m.lock()
	_want = [path, text]
	var start := not _busy
	_busy = true
	_m.unlock()
	if start:
		flush()            # (the last worker has nothing left to do: this only hands its id back)
		_task = WorkerThreadPool.add_task(_run, true, "o771 save")

## everything handed over is on the disk when this returns
static func flush() -> void:
	if _task == -1: return
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1

static func _run() -> void:
	while true:
		_m.lock()
		var job := _want
		_want = []
		if job.is_empty(): _busy = false
		_m.unlock()
		if job.is_empty(): return
		disk(job[0], job[1])

## save207: a side file first, then swapped in, so a cut-short write leaves the last good save
static func disk(path: String, text: String) -> void:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		f = FileAccess.open(path, FileAccess.WRITE)
		if f: f.store_string(text)
		return
	f.store_string(text); f.close()
	var err := DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path))
	if err != OK:     # (some systems won't rename over a file)
		var g := FileAccess.open(path, FileAccess.WRITE)
		if g: g.store_string(text)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
