extends RefCounted
## load614 (2026-12-22): launch to the title. `--no-load614` turns it off; `--load614-log` prints what it did.
##  - NO TEST SCRIPTS  about 95 loggers, probes and test drivers (~1 MB of script) were compiled at every launch and never
##                     used, because the file that starts one on its flag preloaded it. Those now load() it when the flag is
##                     there. The test systems in scripts/systems and the loggers that read their own flag are left out of a
##                     plain launch: one where every argument is a switch-off or one of PLAIN below. Any other argument, so any
##                     test, brings all of them back as they were.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-load614")
static var LOG: bool = OS.get_cmdline_user_args().has("--load614-log")

# ------------------------------------------------------------------ test scripts
const PLAIN := ["--no-", "--title", "--save=", "--load2", "--load3", "--load4", "--load5", "--load6", "--draw309-pc"]
static var _plain := _is_plain()
static func _is_plain() -> bool:
	for a in OS.get_cmdline_user_args():
		if not PLAIN.any(func(p: String) -> bool: return a.begins_with(p)): return false
	return true

## true when nothing on the command line can be asking for a test
static func plain() -> bool: return ON and _plain

## a logger or probe that reads its own flag; null in a plain launch
static func dev(path: String) -> Script: return null if plain() else load(path)

const TEST_SYSTEMS := ["zz_camera_test", "zz_combat_probe", "zz_dodger_test", "zz_draw_audit", "zz_econ_audit", "zz_enemy_test", "zz_feel_probe",
	"zz_fix495_test", "zz_fix496_test", "zz_fix498_test", "zz_fix499_test", "zz_foes_probe", "zz_geo_probe", "zz_mem89_scan", "zz_move_probe",
	"zz_perf_probe", "zz_qa_test", "zz_systems_test", "zz_weapon_test"]
## main.gd's list of systems, without the test ones in a plain launch
static func systems(names: Array) -> Array:
	return names.filter(func(f: String) -> bool: return not TEST_SYSTEMS.has(f.get_basename())) if plain() else names

## load312's list for the next launch: a test script that ran once would stay on it for good. One that the game does use
## comes back by itself, with the script that preloads it.
static func drop_dev(list: PackedStringArray) -> PackedStringArray:
	if not ON: return list
	var out := PackedStringArray()
	for p in list:
		var tail := p.get_file().get_basename().get_slice("_", p.get_file().get_slice_count("_") - 1)
		if not tail in ["log", "probe", "test", "shots", "stills", "view", "audit", "map", "tour", "drive", "census", "scan", "walk"]: out.append(p)
	return out
