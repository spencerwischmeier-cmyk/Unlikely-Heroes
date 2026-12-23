extends RefCounted
## f1004 (`--no-f1004` = off): pictures (load244) and sign fonts (load246) kept on disk between launches carry the script's
## version in their name. After an update new ones were written and the old ones stayed for good, 9 to 11 MB each time.
## Now, at the title, the other versions of every picture and font this launch has used are deleted, and so is what this launch
## did not use and is over 14 days old (o735 ships load244's pictures as files: nobody asks for those copies again). Whatever
## is still wanted after all is drawn once more.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-f1004")
const DIRS := ["user://load244", "user://load246"]
const OLD := 14 * 86400
const TAIL := 20      # _<8 signs>_<6 signs>.res
static var _used := {}      # path -> true

static func used(path: String) -> void:
	if ON: _used[path] = true

## at the title (load246.at_title), once: on a worker
static func at_title() -> void:
	if not ON or OS.has_feature("web"): return
	var u := _used.duplicate(); _used.clear()
	preload("res://scripts/level/load614/load614.gd").later(_sweep.bind(u))

static func _sweep(u: Dictionary) -> void:
	var tail := RegEx.create_from_string("^_[0-9a-f]{8}_[0-9a-f]{6}\\.res$")
	var names := {}      # "folder/name" of what was used
	for p: String in u:
		if not tail.search(p.right(TAIL)) or not FileAccess.file_exists(p): continue      # (not written after all: keep what there is)
		names[p.left(-TAIL)] = true
	var gone := 0
	for d: String in DIRS:
		if not DirAccess.dir_exists_absolute(d): continue
		for n in DirAccess.get_files_at(d):
			var p := d.path_join(n)
			if u.has(p) or not tail.search(n.right(TAIL)) or not (names.has(p.left(-TAIL)) or Time.get_unix_time_from_system() - FileAccess.get_modified_time(p) > OLD): continue
			if DirAccess.remove_absolute(ProjectSettings.globalize_path(p)) == OK: gone += 1
	if gone > 0: print("[f1004] %d pictures and fonts of older versions deleted" % gone)
