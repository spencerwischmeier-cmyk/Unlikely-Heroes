extends RefCounted
## Lists the resources in a res:// folder by the names load() takes, from the source tree and from an export alike.
## An export holds other files than the source tree: a compiled script is x.gdc + x.gd.remap, a converted scene or
## resource is x.tscn.remap, an imported file is x.png.import with no x.png. DirAccess lists those as they are, so a
## plain `ends_with(".gd")` finds nothing in the web build. List res:// folders with this instead:
##   const ResDir := preload("res://scripts/level/phone495/res_dir.gd")
##   for f in ResDir.files("res://scripts/level/areas/", ["gd"]): load(dir + f)
## (An export has no script text either: FileAccess on a .gd reads nothing there.)

## file names in `dir` with one of the extensions `ext`, each once, in the order DirAccess lists them
static func files(dir: String, ext: Array) -> PackedStringArray:
	var seen := {}
	for f0 in DirAccess.get_files_at(dir):
		var f := f0.trim_suffix(".import").trim_suffix(".remap")
		if ext.has(f.get_extension().to_lower()): seen[f] = true
	return PackedStringArray(seen.keys())

## full paths in `dir` and the folders below it (subfolders first), leaving out the folders in `skip`
static func walk(dir: String, ext: Array, skip: Array = []) -> PackedStringArray:
	var out := PackedStringArray()
	for d in DirAccess.get_directories_at(dir):
		var p := dir.path_join(d)
		if not skip.has(p): out.append_array(walk(p, ext, skip))
	for f in files(dir, ext): out.append(dir.path_join(f))
	return out
