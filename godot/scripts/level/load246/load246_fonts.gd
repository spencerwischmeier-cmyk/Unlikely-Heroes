extends RefCounted
## load246: zz_signs' sign fonts. Each is a copy of a project font switched to MSDF; the first time a glyph is measured
## or drawn the engine rasterises its distance field on the CPU (~0.7 s of the sign pass at every launch). At the
## title those copies, with every glyph made so far, are saved to user://load246/ and read back next launch, so the
## measuring finds the glyphs ready. Same font data, same settings, same glyphs: the boards come out identical.
## Keyed by the source font file, the sign script's hash and the engine version; any change makes them afresh.
const L := preload("res://scripts/level/load246/load246.gd")
const SIGNS := "res://scripts/level/areas/zz_signs.gd"
static var O626: bool = not OS.get_cmdline_user_args().has("--no-o626")
static var _made := {}     # path -> FontFile made this launch (saved at the title)

static func _path(key: String, src: String) -> String:
	var signs := FileAccess.get_file_as_string(SIGNS)
	if signs == "" and O626: signs = preload("res://scripts/level/load599/load599.gd").compiled_hash(SIGNS)   # o626: a pack has no script text, so key by the compiled script (as load244 does)
	var h := "%08x" % (hash(signs + FileAccess.get_file_as_string(src + ".import")) & 0xffffffff)
	return "user://load246/font_%s_%s_%s.res" % [key, h, Engine.get_version_info().string.md5_text().left(6)]

static func cached(key: String, src: String) -> FontFile:
	if not L.ON: return null
	var p := _path(key, src)
	if not FileAccess.file_exists(p): return null
	var r = ResourceLoader.load(p, "FontFile", ResourceLoader.CACHE_MODE_IGNORE)
	if r is FontFile: preload("res://scripts/level/f1004/f1004.gd").used(p)
	return r if r is FontFile else null

static func made(key: String, src: String, ff: FontFile) -> void:
	if L.ON: _made[_path(key, src)] = ff

## at the title (load246.at_title)
static func save_made() -> void:
	for p in _made:
		DirAccess.make_dir_recursive_absolute(p.get_base_dir())
		ResourceSaver.save(_made[p], p); preload("res://scripts/level/f1004/f1004.gd").used(p)
	if L.LOG and not _made.is_empty(): print("[load246] saved %d sign fonts with their glyphs" % _made.size())
	_made.clear()
	preload("res://scripts/level/f1004/f1004.gd").at_title()
