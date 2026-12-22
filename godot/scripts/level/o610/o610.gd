extends RefCounted
## o610 (2026-12-22): the steady CPU costs the last batches brought to every story area, cut without changing what they do.
## Found with perf193's per-node profiler against last week's main, then line by line (report: /mnt/project-files/manager/o610/).
## `--no-o610` turns every cut off. `--o610-check` works out the old answer next to the new one and prints
## "[o610-check] N checks, M differences". `--o610-ab` switches the cuts on and off every 17 frames in one run (for timing).
##   STUCK   stuck497: the fillers near Vesk are looked at as often as before; the far ones, which only he can touch, slowly.
##   SNAG    snag320_live: the same for the fillers beside fight covers.
##   ENDS    vfix498: a hook in the middle of its run is left alone until it could be near an end.
##   PIP     hudrest510: the Ping key's name is worked out every 6th frame, not every frame.
##   CAMS    jobs495: spy cameras that don't see him rest until the next one's look is due (four a second each, as before).
##   HINTS   pad496: the menu hints are searched for button names when their text or the device changes.
##   LOCAL   draw506 (Forward+ only): a batch filled in one go keeps its places on the graphics card alone, and comparing them
##           each tick fetched them back from there. Reading one place first makes the engine keep a copy.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o610")
static var AB: bool = ON and OS.get_cmdline_user_args().has("--o610-ab")
static var CHECK: bool = ON and OS.get_cmdline_user_args().has("--o610-check")
const NEAR := 14.0           # m: fillers this close to Vesk are looked at every time ...
const MOVE := 4.0            # ... listed again when he has moved this far, or after ...
const AGE := 60              # ... this many ticks
static var checks := {}      # cut -> [checks, differences]
static var _hooked := false

static func count(cut: String, same: bool) -> void:
	if not _hooked:
		_hooked = true
		(Engine.get_main_loop() as SceneTree).root.tree_exiting.connect(_print)
	var c: Array = checks.get_or_add(cut, [0, 0])
	c[0] += 1
	if not same: c[1] += 1

static func _print() -> void:
	var n := 0; var d := 0
	for k in checks: n += int(checks[k][0]); d += int(checks[k][1])
	print("[o610-check] %d checks, %d differences %s" % [n, d, str(checks)])

## which places of a list are near Vesk: kept, and made again when he moves on, the list changes or it gets old
class Near:
	var ids := PackedInt32Array()
	var _at := Vector3.INF
	var _n := -1
	var _t := 0
	## true if it has to be listed again now (then call add() for each place near `p`)
	func stale(p: Vector3, n: int) -> bool:
		_t -= 1
		if n == _n and _t > 0 and p.distance_squared_to(_at) < MOVE * MOVE: return false
		_n = n; _t = AGE; _at = p; ids.clear()
		return true
	func add(i: int, at: Vector3, r := NEAR) -> void:
		if at.distance_squared_to(_at) < (r + MOVE) * (r + MOVE): ids.append(i)

# ---------------------------------------------------------------- PIP
static var _key := ""
static var _key_f := -100
static var _key_pad := false
static func key_name(d, pad: bool) -> String:
	if not ON: return d.key_name()
	var f := Engine.get_process_frames()
	if pad != _key_pad or f - _key_f >= 6: _key_pad = pad; _key_f = f; _key = d.key_name()
	return _key

# ---------------------------------------------------------------- `--o610-ab`: his own frame counter flips the switch
static func ab() -> void:
	if AB: ON = (Engine.get_process_frames() / 17) % 2 == 0
