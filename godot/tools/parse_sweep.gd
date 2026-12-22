extends SceneTree
## s697: loads every script in the project and lists the ones that fail to parse (nothing else tells: a dev tool with a parse error
## only shows when somebody runs it). About 30 s in one go on the cloud machine, 17 s in four parts at once:
##   godot --headless --path godot -s res://tools/parse_sweep.gd -- <part> <of>      (no numbers: all of them)
## Prints `[sweep] BAD <file>` per failure and a total per part; exits 1 if any failed. Import the project first.
func _process(_d: float) -> bool:
	var a := OS.get_cmdline_user_args()
	var part := int(a[0]) if a.size() > 1 else 0; var n := maxi(int(a[1]), 1) if a.size() > 1 else 1
	var files: Array = []
	_walk("res://", files); files.sort()
	var tried := 0; var bad := 0
	for i in range(part, files.size(), n):
		tried += 1
		var s = ResourceLoader.load(files[i], "", ResourceLoader.CACHE_MODE_REUSE)
		if s == null or not (s as Script).can_instantiate():
			if s != null and (s as Script).is_abstract(): continue
			bad += 1; print("[sweep] BAD ", files[i])
	print("[sweep] part ", part, " tried ", tried, " bad ", bad)
	quit(1 if bad else 0)
	return true
func _walk(d: String, out: Array) -> void:
	for f in DirAccess.get_files_at(d):
		if f.ends_with(".gd"): out.append(d.path_join(f))
	for s in DirAccess.get_directories_at(d):
		if not s.begins_with("."): _walk(d.path_join(s), out)
