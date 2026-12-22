extends RefCounted
## Each area of Skyharbor can live in its own file in res://scripts/level/areas/<area>.gd so several people
## can work on different areas at once. An area file is a script with static functions, all optional:
##   static func build(L) -> void            # called after the base level and its zones are built
##   static func traversal_cases(moves: Dictionary) -> Dictionary   # extra --traverse cases
## Files run in name order. Keep each area's geometry inside its own region (see the README there).
##
## Area files named after an area (docks, gardens, junkyard, mast, plaza, terrace, yard) build at the area's
## original coordinates and are moved into place by the Spread pass (scripts/level/layout/spread.gd).
## Files starting with w_, x_, y_, zz_ or zzz_ run after that, in final world coordinates.
## Files with four or more z's do NOT match those prefixes: they build before the Spread pass, when L.islands and the
## level's other world lists still hold the original places. One that reads them while it builds goes in AFTER_SPREAD.

const DIR := "res://scripts/level/areas/"
const Spread := preload("res://scripts/level/layout/spread.gd")
const GROUP := { docks = "docks", gardens = "west", junkyard = "junk", mast = "mast", plaza = "plaza", terrace = "west", yard = "yard" }
const LATE := ["w_", "x_", "y_", "zz_", "zzz_"]
const AFTER_SPREAD := ["light75", "vfx76", "below84", "air150"]   # vfix495: built right after Spread.apply(), before the late files
const V495 := preload("res://scripts/level/vfix495/vfix495.gd")

static func files() -> Array:
	var out := []
	for f in preload("res://scripts/level/phone495/res_dir.gd").files(DIR, ["gd"]): out.append(DIR + f)   # phone496: also finds an export's compiled scripts
	out.sort()
	return out

static func is_late(f: String) -> bool:
	var n := f.get_file()
	for p in LATE:
		if n.begins_with(p): return true
	return false

static func is_after_spread(f: String) -> bool:
	return V495.on("order") and f.get_file().begins_with("zzzz") and AFTER_SPREAD.has(f.get_file().get_basename().get_slice("_", 1))

static func build_all(L: Node3D) -> void:
	for f in files():
		if is_late(f) or is_after_spread(f): continue
		var sc: Script = load(f)
		if not sc.has_method("build"): continue
		Spread.begin(L, GROUP.get(f.get_file().get_basename(), "plaza"))
		sc.build(L)
		Spread.end(L)
		Game.mem_mark("area " + f.get_file())
		if Game._mem_last: Game.mem_mark.call_deferred("deferred work of " + f.get_file())
	Spread.apply(L)
	for f in files():
		if is_after_spread(f): load(f).build(L); Game.mem_mark("area " + f.get_file())
	for f in files():
		if not is_late(f): continue
		var sc: Script = load(f)
		if sc.has_method("build"): sc.build(L); Game.mem_mark("area " + f.get_file())
		if Game._mem_last: Game.mem_mark.call_deferred("deferred work of " + f.get_file())
	preload("res://scripts/level/f705/f705.gd").settle()      # the floodlights' solid posts, once everything has found its place
