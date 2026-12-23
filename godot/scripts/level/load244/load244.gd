extends RefCounted
## load244: load time to first control. `--no-load244` turns it all off; `--load244-log` prints the timed build steps
## (load244_log.gd). What it does:
##  - DISK CACHE  procedurally drawn textures that come out the same on every run (plat173's platform tops: ~1.6 s of
##                pixel-by-pixel script at every launch) are saved once to user://load244/ and read back next time.
##                The key carries the kind, the size and a hash of the drawing script, so a changed recipe draws afresh.
##                Also wall90's grime (120 ms) and arenafloor's crack decals (150 ms). Launch to title on the cloud box:
##                18.4 s -> 16.5 s (3 runs each); the first launch after a change draws them once, as before.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-load244") and not OS.has_feature("web")   # web249: not in browsers (user:// lives in the page's memory and IndexedDB; phones are short of both)
static var LOG: bool = OS.get_cmdline_user_args().has("--load244-log")
const DIR := "user://load244/"
static var _hashes := {}

static func _src_hash(script_path: String) -> String:
	if _hashes.has(script_path): return _hashes[script_path]
	var src := FileAccess.get_file_as_string(script_path)
	var h := "%08x" % (hash(src) & 0xffffffff) if src != "" else "nosrc"
	if src == "":   # load599: a pack has no script text, so key by the compiled script
		var c599: String = preload("res://scripts/level/load599/load599.gd").compiled_hash(script_path)
		if c599 != "": h = c599
	_hashes[script_path] = h
	return h

static func _path(key: String, script_path: String) -> String:
	return DIR + "%s_%s_%s.res" % [key, _src_hash(script_path), Engine.get_version_info().string.md5_text().left(6)]

## a cached Image for `key` drawn by `script_path`, or null
static func image(key: String, script_path: String) -> Image:
	if not ON: return null
	var p := _path(key, script_path)
	if not FileAccess.file_exists(p): return null
	var r = ResourceLoader.load(p, "Image", ResourceLoader.CACHE_MODE_IGNORE)
	if r is Image: preload("res://scripts/level/f1004/f1004.gd").used(p)
	return r if r is Image else null

static func store(key: String, script_path: String, img: Image) -> void:
	if not ON or img == null: return
	DirAccess.make_dir_recursive_absolute(DIR)
	ResourceSaver.save(img, _path(key, script_path))
	preload("res://scripts/level/f1004/f1004.gd").used(_path(key, script_path))
