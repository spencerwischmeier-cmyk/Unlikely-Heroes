extends RefCounted
## load614: shapes drawn in code are kept on disk between launches (`--no-load614`; not on the web).
## The night's close-up layers draw some 700 meshes point by point in script while the level is built, the same ones at
## every launch. mesh() hands back the finished one from last time instead: the engine's own surface data, so it is the same
## mesh to the byte. The first launch after any script or model changed draws them as before and writes the file.
##   mesh("piece name and everything the shape depends on", func() -> Mesh: ..., mats)
## `mats`: the materials the finished mesh may carry. A mesh with any other material, a name tag or a blend shape is not kept.
## The file is read on a worker thread while the scripts compile. A run on other switches (--no-...) has a file of its own.
const L614 := preload("res://scripts/level/load614/load614.gd")
const ResDir := preload("res://scripts/level/phone495/res_dir.gd")
const O739 := preload("res://scripts/level/o739/o739.gd")
const O772 := preload("res://scripts/level/o772/o772.gd")
const DIR := "user://load614/"
static var HEADLESS: bool = OS.get_cmdline_user_args().has("--load614-headless")     # tests: use it without a screen too
static var CHECK: bool = OS.get_cmdline_user_args().has("--load614-check")           # draw every kept mesh again and compare
static var _state := 0           # 0 not started, 1 being read, 2 in use, 3 over (mesh() only draws), 4 the first seconds of play (o772)
static var _task := -1
static var _path := ""
static var _stamp := ""
static var _have := {}           # key -> [[surface data, index into mats or -1], ...]
static var _new := 0
static var _play := {}           # o772: the same for the shapes first asked for in play
static var stats := { hit = 0, drawn = 0, refused = 0, us = 0, bad = 0 }

static func on() -> bool:
	return L614.ON and not OS.has_feature("web") and (HEADLESS or DisplayServer.get_name() != "headless")

## shot.gd, first thing
static func start() -> void:
	if not on() or _state != 0: return
	_state = 1
	_path = DIR + "shapes_%s.bin" % _switches().md5_text().left(8)
	_task = WorkerThreadPool.add_task(_read, true, "load614")

## what else a shape can depend on: the switches and the engine
static func _switches() -> String:
	var a: Array = Array(OS.get_cmdline_user_args()).filter(func(x: String) -> bool:
		return not (x.begins_with("--save=") or x.begins_with("--load614-") or x in ["--title", "--no-capture"]))
	a.sort()
	var D := preload("res://scripts/device.gd")
	return "%s|%s|%s|%s" % [" ".join(PackedStringArray(a)), Engine.get_version_info().string, D.tier(), D.lite()]

## every script's and model's size and date; in a pack, where files have no dates, their contents (~0.3 s on the worker)
static func _make_stamp() -> String:
	var c := HashingContext.new(); c.start(HashingContext.HASH_MD5)
	var dates := FileAccess.get_modified_time("res://scripts/shot.gd") > 0
	for p in ResDir.walk("res://scripts", ["gd"]):
		if not _add(c, p, dates): return ""
	for p in ResDir.walk("res://models", ["glb", "gltf", "res", "tres"]):
		if (dates or FileAccess.file_exists(p)) and not _add(c, p, dates): return ""
	if not dates:                                  # what the .glb files were turned into
		for n in DirAccess.get_files_at("res://.godot/imported"):
			if n.get_extension() in ["scn", "res", "mesh"] and not _add(c, "res://.godot/imported/" + n, false): return ""
	return c.finish().hex_encode()

static func _add(c: HashingContext, p: String, dates: bool) -> bool:
	if dates:
		c.update(("%s %d %d;" % [p, FileAccess.get_modified_time(p), FileAccess.get_size(p)]).to_utf8_buffer())
		return true
	var b := FileAccess.get_file_as_bytes(p if FileAccess.file_exists(p) else p + "c")      # an exported script is x.gdc
	if b.is_empty(): return false                  # an export of another kind: no way to tell a change
	c.update((p + ";").to_utf8_buffer()); c.update(b)
	return true

static func _read() -> void:
	var t0 := Time.get_ticks_msec()
	_stamp = _make_stamp()
	if L614.LOG: print("[load614] sources read in %d ms%s" % [Time.get_ticks_msec() - t0, "" if _stamp != "" else ": no stamp, nothing is kept"])
	var f := FileAccess.open(_path, FileAccess.READ)
	if _stamp == "": return
	_have = _load(f)
	if O772.ON: _play = _load(FileAccess.open(_play_path(), FileAccess.READ))

static func _load(f: FileAccess) -> Dictionary:
	if f == null or f.get_length() < 8 or f.get_pascal_string() != _stamp: return {}
	var v = f.get_var()
	return v if v is Dictionary and f.get_error() == OK else {}

static func _play_path() -> String: return _path.replace("shapes_", "play_")

static func mesh(key: String, make: Callable, mats: Array = []) -> Mesh:
	if _state == 0 or _state == 3 or OS.get_thread_caller_id() != OS.get_main_thread_id(): return make.call()
	if _state == 1:
		_join()
		if _state == 3: return make.call()
	var t0 := Time.get_ticks_usec()
	var got: ArrayMesh = _build(_have[key], mats) if _have.has(key) else null
	stats.us += Time.get_ticks_usec() - t0
	if got != null:
		stats.hit += 1
		if CHECK: _check(key, got, make.call())
		return got
	var m: Mesh = make.call()
	stats.drawn += 1
	var rows: Variant = _take(m, mats)
	if rows != null:
		_have[key] = rows; _new += 1
	else:
		stats.refused += 1
		if L614.LOG: print("[load614] not kept: ", key.left(60))
	return m

## o739: true while calls may be written down instead of drawn (jobs500's Shapes500)
static func noting() -> bool:
	return O739.ON and _state in [1, 2, 4] and OS.get_thread_caller_id() == OS.get_main_thread_id()

## o739: mesh() for the shapes that piece added
static func kept(key: String, make: Callable) -> Mesh: return mesh(key, make) if O739.ON else make.call()

## o739: several meshes by name. `said`: the calls that draw them, as bytes: they are the key. `make`: draws them -> { name: mesh }
static func meshes(kind: String, said: Array, make: Callable) -> Dictionary:
	if not noting(): return make.call()
	if _state == 1: _join()
	if _state == 3: return make.call()
	var t0 := Time.get_ticks_usec()
	var c := HashingContext.new(); c.start(HashingContext.HASH_MD5)
	for b: PackedByteArray in said: c.update(b)
	var key := "%s %d %s" % [kind, said.size(), c.finish().hex_encode()]
	var got := {}
	if _have.has(key):
		for e: Array in _have[key]:
			var g := _build(e[1], [])
			if g == null: got = {}; break
			got[e[0]] = g
	stats.us += Time.get_ticks_usec() - t0
	if not got.is_empty():
		stats.hit += got.size()
		if CHECK:
			var b: Dictionary = make.call()
			if b.keys() != got.keys(): stats.bad += 1; print("[load614-check] DIFFERENT names ", key)
			for k in got: _check(key + " " + k, got[k], b.get(k))
		return got
	got = make.call()
	stats.drawn += got.size()
	var all: Array = []
	for k in got:
		var rows: Variant = _take(got[k], [])
		if rows == null: stats.refused += 1; return got
		all.append([k, rows])
	if not all.is_empty(): _have[key] = all; _new += all.size()
	return got

static func _join() -> void:
	WorkerThreadPool.wait_for_task_completion(_task); _task = -1
	_state = 2 if _stamp != "" else 3

static func _build(rows: Array, mats: Array) -> ArrayMesh:
	var s: Array = []
	for r: Array in rows:
		if r[1] >= mats.size(): return null
		var d: Dictionary = (r[0] as Dictionary).duplicate()
		if r[1] >= 0: d["material"] = mats[r[1]]
		s.append(d)
	var m := ArrayMesh.new(); m.set("_surfaces", s)
	return m if m.get_surface_count() == rows.size() else null

## a finished mesh as plain data, or null when it holds something that can't be written
static func _take(m: Mesh, mats: Array) -> Variant:
	var am := m as ArrayMesh
	if am == null or am.get_blend_shape_count() > 0 or am.shadow_mesh != null or not am.get_meta_list().is_empty() or am.custom_aabb != AABB(): return null
	var out: Array = []
	for d0: Dictionary in am.get("_surfaces"):
		var d := d0.duplicate(); var mt = d.get("material")
		var i := -1
		if mt != null:
			i = mats.find(mt)
			if i < 0: return null
			d.erase("material")
		for k in d: if d[k] is Object: return null
		out.append([d, i])
	return out if out.size() == am.get_surface_count() else null

static func _check(key: String, a: Mesh, b: Mesh) -> void:
	var same: bool = b != null and a.get_surface_count() == b.get_surface_count() and str(a.get_aabb()) == str(b.get_aabb())
	if same: same = var_to_bytes(_bare(a)) == var_to_bytes(_bare(b))
	if same: for i in a.get_surface_count(): same = same and a.surface_get_material(i) == b.surface_get_material(i)
	if not same: stats.bad += 1; print("[load614-check] DIFFERENT ", key.left(80))
static func _bare(m: Mesh) -> Array:
	return (m.get("_surfaces") as Array).map(func(d: Dictionary) -> Dictionary: var c := d.duplicate(); c.erase("material"); return c)

## load312.at_title: the level is built. What was drawn this time is written by a worker; then nothing is held any more.
static func at_title() -> void:
	if _state == 1: WorkerThreadPool.wait_for_task_completion(_task); _state = 2
	if _state != 2: return
	_state = 3
	if L614.LOG or CHECK: print("[load614] shapes: %d from disk in %d ms, %d drawn, %d of them not kept%s" % [stats.hit, stats.us / 1000, stats.drawn, stats.refused, ", check: %d different" % stats.bad if CHECK else ""])
	if _new > 0: preload("res://scripts/level/f756/f756.gd").track(WorkerThreadPool.add_task(_write.bind(_have, _path, _stamp), false, "load614"))   # f756: a quit waits for it
	_have = {}
	if not O772.ON: return
	_state = 4; _have = _play; _play = {}; _new = 0; stats = { hit = 0, drawn = 0, refused = 0, us = 0, bad = 0 }
	(Engine.get_main_loop() as SceneTree).create_timer(O772.PLAY, false).timeout.connect(_end_play)     # (the title pauses it)

## o772: the level has settled: from here on a shape is drawn when it is needed, as before
static func _end_play() -> void:
	_state = 3
	if L614.LOG or CHECK: print("[load614] in play: %d from disk in %d ms, %d drawn, %d of them not kept%s" % [stats.hit, stats.us / 1000, stats.drawn, stats.refused, ", check: %d different" % stats.bad if CHECK else ""])
	if _new > 0: WorkerThreadPool.add_task(_write.bind(_have, _play_path(), _stamp), false, "load614")
	_have = {}
	if not O772.ON: return
	_state = 4; _have = _play; _play = {}; _new = 0; stats = { hit = 0, drawn = 0, refused = 0, us = 0, bad = 0 }
	(Engine.get_main_loop() as SceneTree).create_timer(O772.PLAY, false).timeout.connect(_end_play)     # (the title pauses it)

## o772: the level has settled: from here on a shape is drawn when it is needed, as before
static func _end_play() -> void:
	_state = 3
	if L614.LOG or CHECK: print("[load614] in play: %d from disk in %d ms, %d drawn, %d of them not kept%s" % [stats.hit, stats.us / 1000, stats.drawn, stats.refused, ", check: %d different" % stats.bad if CHECK else ""])
	if _new > 0: WorkerThreadPool.add_task(_write.bind(_have, _play_path(), _stamp), false, "load614")
	_have = {}

static func _write(have: Dictionary, path: String, stamp: String) -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	var tmp := "%s.%d" % [path, OS.get_process_id()]                # written aside, then swapped in
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null: return
	f.store_pascal_string(stamp); f.store_var(have)
	var ok := f.get_error() == OK; var size := f.get_length(); f.close()
	if not ok or DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path)) != OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp)); return
	if L614.LOG: print("[load614] %d shapes written, %.1f MB" % [have.size(), size / 1048576.0])
	var old: Array = Array(DirAccess.get_files_at(DIR)).filter(func(n: String) -> bool: return DIR + n != path and n.get_slice("_", 0) == path.get_file().get_slice("_", 0))      # runs on other switches: the two newest stay
	old.sort_custom(func(a: String, b: String) -> bool: return FileAccess.get_modified_time(DIR + a) > FileAccess.get_modified_time(DIR + b))
	for n in old.slice(2): DirAccess.remove_absolute(ProjectSettings.globalize_path(DIR + n))

## the materials of `m`, surface by surface (a mesh finished from it carries the same ones)
static func mats(m: Mesh) -> Array:
	var out: Array = []
	for i in m.get_surface_count(): out.append(m.surface_get_material(i))
	return out
## numbers as part of a key, exact
static func hex(v: Array) -> String: return var_to_bytes(v).hex_encode()
