extends RefCounted
## load246: load time, part 2. `--no-load246` turns it all off; `--load246-log` prints what it did.
##  - PRELOAD  the level build loads ~hundreds of models, textures and fonts one after another on the main thread.
##             At the title, the files that are in the resource cache by then are written to user://load246/preload.txt;
##             on the next launch Game asks the engine's loader threads for all of them first thing, so they load in
##             parallel while the main thread builds the level. A build step that needs one that's still loading
##             waits for it (the engine joins the request), one already loaded comes straight from the cache. Same
##             resources, same scene; only the order of the disk reads changes. The list is re-written every launch.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-load246") and not OS.has_feature("web")   # (web builds: left as they are)
static var LOG: bool = OS.get_cmdline_user_args().has("--load246-log")
const LIST := "user://load246/preload.txt"
const EXT := ["glb", "gltf", "png", "jpg", "ttf", "otf", "gdshader", "tres", "res", "exr", "hdr"]
const L506 := preload("res://scripts/level/load506/load506.gd")
static var _req: PackedStringArray = []
static var _t0 := 0

## Game._ready: start the threaded loads of last launch's list
static func start() -> void:
	if not ON or not FileAccess.file_exists(LIST): return
	if preload("res://scripts/level/flake265/flake265.gd").no_threaded_loads(): return   # flake265: headless dummy renderer races
	_t0 = Time.get_ticks_msec()
	for p in FileAccess.get_file_as_string(LIST).split("\n", false):
		if not ResourceLoader.exists(p) or ResourceLoader.has_cached(p): continue
		if L506.takes(p): continue     # load506: models, a few at a time
		if ResourceLoader.load_threaded_request(p, "", false) == OK: _req.append(p)
	L506.start()
	if LOG: print("[load246] %d threaded loads requested in %d ms" % [_req.size(), Time.get_ticks_msec() - _t0])

## at the title: release the requests (the build holds what it uses) and write this launch's list
static func at_title() -> void:
	if OS.get_cmdline_user_args().has("--load246-signs-dump"): signs_dump()
	if not ON: return
	L506.release()
	var waited := 0
	for p in _req:
		if ResourceLoader.load_threaded_get_status(p) != ResourceLoader.THREAD_LOAD_LOADED: waited += 1
		ResourceLoader.load_threaded_get(p)
	if LOG: print("[load246] %d preloads released at the title (%d still loading then)" % [_req.size(), waited])
	_req.clear()
	preload("res://scripts/level/load246/load246_fonts.gd").save_made()
	var out := PackedStringArray()
	_walk("res://", out)
	DirAccess.make_dir_recursive_absolute(LIST.get_base_dir())
	var f := FileAccess.open(LIST, FileAccess.WRITE)
	if f: f.store_string("\n".join(out)); f.close()
	if LOG: print("[load246] %d resources cached at the title written for next launch" % out.size())

static func _walk(dir: String, out: PackedStringArray) -> void:
	if dir.begins_with("res://.godot") or dir.begins_with("res://addons"): return
	for d in DirAccess.get_directories_at(dir): _walk(dir.path_join(d), out)
	for f0 in DirAccess.get_files_at(dir):
		var f := f0.trim_suffix(".import").trim_suffix(".remap")
		if not EXT.has(f.get_extension().to_lower()): continue
		var p := dir.path_join(f)
		if ResourceLoader.has_cached(p) and not out.has(p): out.append(p)

## `--load246-signs-dump`: one hash over every sign label's text, size, place and wrap, and every sign board / backing
## mesh's place and size (compare a run with `--no-load246`: the same hash means the same signs)
static func signs_dump() -> void:
	var L: Node = Game.level
	if L == null: return
	var rows: PackedStringArray = []
	for n in L.find_children("*", "Label3D", true, false):
		var l := n as Label3D
		rows.append("L|%s|%.6f|%s|%.5f|%d|%s" % [l.text, l.pixel_size, str(l.global_position.snapped(Vector3.ONE * 0.0001)), l.width, l.autowrap_mode, l.visible])
	for n in L.find_children("*", "GeometryInstance3D", true, false):
		var p := str(n.get_path()).to_lower()
		if not p.contains("sign"): continue
		var g := n as GeometryInstance3D
		var ab: AABB = g.global_transform * g.get_aabb() if g is VisualInstance3D else AABB()
		rows.append("M|%s|%s" % [str(ab.position.snapped(Vector3.ONE * 0.0001)), str(ab.size.snapped(Vector3.ONE * 0.0001))])
	rows.sort()
	var fd := FileAccess.open("user://load246/signs_dump_%s.txt" % ("off" if not ON else "on"), FileAccess.WRITE)
	if fd: fd.store_string("\n".join(rows)); fd.close()
	print("[load246] signs: %d rows, hash %s" % [rows.size(), "\n".join(rows).md5_text()])
