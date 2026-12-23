extends RefCounted
## f1004 (`--no-f1004` = off): pictures (load244) and sign fonts (load246) kept on disk between launches carry the script's
## version in their name. After an update new ones were written and the old ones stayed for good, 9 to 11 MB each time.
## Now the older ones of the same thing go when a new one has been written.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-f1004")

## `path`: the file just written, <name>_<8 signs>_<6 signs>.res
static func tidy(path: String) -> void:
	if not ON or not FileAccess.file_exists(path): return      # (not written: keep what there is)
	var own := path.get_file(); var dir := path.get_base_dir()
	var tail := RegEx.create_from_string("^[0-9a-f]{8}_[0-9a-f]{6}\\.res$")
	var name := own.left(-19)      # "_", 8, "_", 6, ".res" is 20; the first "_" stays
	if not tail.search(own.right(19)): return
	for n in DirAccess.get_files_at(dir):
		if n != own and n.length() == own.length() and n.begins_with(name) and tail.search(n.right(19)):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(dir.path_join(n)))
