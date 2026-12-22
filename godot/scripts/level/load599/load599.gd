extends RefCounted
## load599: the packed PC build (play_packed.bat / play_packed.sh at the repo root, presets in export_presets.cfg).
## In a pack a script has no text: x.gd is stored as x.gdc (compiled) plus x.gd.remap, and FileAccess on x.gd reads
## nothing. load244 keys its disk cache of drawn textures by a hash of the drawing script's text, so in a pack every
## key came out "nosrc" and a pull that changed a recipe would keep showing the old cached pixels. Here, when there is
## no text, the key hashes the compiled script instead, which changes when the script does.
## `--no-load599` puts the old "nosrc" key back.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-load599")

## a hash of the compiled form of `script_path` ("" when there is none, e.g. run from the project folder)
static func compiled_hash(script_path: String) -> String:
	if not ON: return ""
	var remap := script_path + ".remap"
	if not FileAccess.file_exists(remap): return ""
	var cf := ConfigFile.new()
	if cf.load(remap) != OK: return ""
	var p := str(cf.get_value("remap", "path", ""))
	if p == "": return ""
	var b := FileAccess.get_file_as_bytes(p)
	if b.is_empty(): return ""
	return "c%07x" % (hash(b) & 0xfffffff)
