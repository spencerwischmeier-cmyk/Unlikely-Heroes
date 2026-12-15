extends RefCounted
## reload410 (2026-12-14): a second play-through after Quit to Title / Continue / New Game in the same session is the
## same as the first. `--no-reload410` turns these fixes off. save397 found the first two of this family (a Dictionary
## keyed by freed sliders froze the batcher; cam220's static unit list was built once for the first level). This pass
## swept every `static var`, autoload variable and root-survivor variable with a census after load 1 .. 5
## (reload410_census.gd, `--reload410-test`) and fixed what a later load had different from the first:
##  - plat173: the ledge / pad tops were found once a session; after a Quit to Title the 9 floating ledges and pads
##    were plain boxes again. Now found again for each level.
##  - cam92 (cam98): the visual-only poles / plants the camera hides were scanned once; later levels kept the first
##    level's (all freed) list, so nothing visual-only was hidden any more. Scanned again for each level.
##  - cam325: the arena-back camera units were listed once (later levels had none) and the plaza awning list grew by
##    ~245 freed pieces per reload. Rebuilt per level, old pieces dropped.
##  - aniso366: `seen` was keyed by material objects, which kept every material of every level alive (+~1,400 objects
##    a reload, and save397's freed-key trap); now keyed by instance id (shader files still held).
##  - lambdas bound to a scene script (pad_watch, audio_director, stack219) were never disconnected: after n reloads the
##    respawn whoosh played n times over and the pad rumbled n times per hit (drop_script_links).
##  - vfx76 read look64 / look68's sun-shaft spots before they were built: the old level's list after a reload, so later
##    loads had more dust motes than the first, and the extra emitters shifted the pinned dressing RNG (blob262) for
##    every file after it: decals, props, bollard bodies all landed differently after a Quit to Title.
##  - walk156: the moored freighter's deck boxes were kept or dropped by when its 3 s watch began (a bob read as a move).
##  - audio308 (root survivor): its id-keyed tables kept every old level's players. anim349's clip cache: per level.
##  - the static batcher's reference walk grew each reload (root test / log nodes' growing lists): it now leaves those
##    out and is capped (see below).
static var ON: bool = not OS.get_cmdline_user_args().has("--no-reload410")

static var _level_of := {}     # tag -> instance id of the level a static list was built for

## True once per new level for `tag` (the first call after a Quit to Title / Continue built a new one): the caller
## clears what it built for the old level. Keyed by the level's instance id (never reused), not the object.
static func new_level(tag: String, level: Object) -> bool:
	if not ON or level == null or not is_instance_valid(level): return false
	var id := level.get_instance_id()
	if int(_level_of.get(tag, 0)) == id: return false
	var first := not _level_of.has(tag)
	_level_of[tag] = id
	return not first

## the entries of an Array whose objects are still there (untyped: freed ones can't pass a typed argument)
static func live(a: Array) -> Array:
	return a.filter(func(x): return is_instance_valid(x))

# ---------------------------------------------------------------- the static batcher's reference walk (beta pass 54)
## zzz_batcher._referenced_nodes walks every script variable of every node from the tree root, 4 deep. Root-level
## survivors (test runners, loggers) outlive Quit to Title and grow their lists, so the walk grew with each reload.
## With reload410 on it skips the root-level test / log nodes (not autoloads, not the scene) and stops at CAP visits.
## Visits and time are counted either way (the census reads them).
const CAP := 3000000
const SKIP_WORDS := ["_test", "_log", "census", "_probe", "_prof", "_bench", "stills", "shot"]
static var visits := 0
static var capped := false
static var scan_ms := 0.0
static var scans: Array = []     # [visits, ms, capped, held] per batcher build this session (the census reads them)
static var _t0 := 0

static func scan_begin() -> void:
	visits = 0; capped = false; _t0 = Time.get_ticks_usec()

static func scan_end(held: int) -> void:
	scan_ms = (Time.get_ticks_usec() - _t0) / 1000.0
	scans.append([visits, snappedf(scan_ms, 0.1), capped, held])
	if scans.size() > 64: scans.pop_front()
	if OS.get_cmdline_user_args().has("--reload410-test") or OS.get_cmdline_user_args().has("--batch-log"):
		print("[reload410] batcher reference walk: %d visits, %.1f ms, %d nodes held%s" % [visits, scan_ms, held, " (CAPPED)" if capped else ""])

## a root-level test / log node: the walk leaves it (and what is under it) out
static func skip_root_child(n: Node) -> bool:
	if not ON or n.get_parent() != n.get_tree().root or n == n.get_tree().current_scene: return false
	if ProjectSettings.has_setting("autoload/" + n.name): return false
	var s: Script = n.get_script()
	var f := (String(s.resource_path).get_file() if s else "") + " " + String(n.name).to_snake_case()
	for w in SKIP_WORDS: if f.contains(w): return true
	return false

## one value visited; false once the walk has passed CAP (reload410 on)
static func visit() -> bool:
	visits += 1
	if visits > CAP and ON:
		if not capped: capped = true; push_warning("reload410: the batcher's reference walk passed %d visits; the rest is left out" % CAP)
		return false
	return true

# ---------------------------------------------------------------- lambdas that outlived the scene
## A lambda that uses nothing of its node is bound to its script, not the node, so story152.drop_old_links (which drops
## the connections of the old scene's nodes at Quit to Title) kept it and the next scene connected another: after n
## reloads pad_watch rumbled n times per hit, audio_director played the respawn whoosh n times over, stack219 ran its
## line hook n times. Here (called from drop_old_links) the autoload connections whose callable belongs to the script
## of a node of the old scene go too; that scene's next copy connects its own. Static helpers that hook once a session
## (bark388, lost279: RefCounted scripts, not on any node) are left alone.
static func drop_script_links(main: Node) -> int:
	if not ON or main == null or not is_instance_valid(main): return 0
	var want := {}     # instance id of a GDScript some autoload connection is bound to
	for src: Object in [Game, Snd, FX]:
		for sig in src.get_signal_list():
			for c in src.get_signal_connection_list(sig.name):
				var o: Object = (c.callable as Callable).get_object()
				if o is Script: want[o.get_instance_id()] = false
	if want.is_empty(): return 0
	var stack: Array = [main]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		var s: Script = n.get_script()
		if s != null and want.has(s.get_instance_id()): want[s.get_instance_id()] = true
		stack.append_array(n.get_children())
	var dropped := 0
	for src: Object in [Game, Snd, FX]:
		for sig in src.get_signal_list():
			for c in src.get_signal_connection_list(sig.name):
				var cb: Callable = c.callable
				var o: Object = cb.get_object()
				if o is Script and bool(want.get(o.get_instance_id(), false)): src.disconnect(sig.name, cb); dropped += 1
	return dropped

# ---------------------------------------------------------------- walk156's "has it moved" check
## walk156 drops the top boxes of a prop that moved in its 3 s watch (cranes swinging). The moored freighter only bobs
## (docks/anim.gd: 0.25 m up and down, a 0.01 rad roll), so whether its end points were 0.15 m apart was down to when the
## watch started: on a fresh launch (slow first build) the deck mostly kept its boxes, after a Quit to Title it lost them
## and Vesk fell through the deck he could stand on before. A bob is not a move: a prop counts as moved when it went
## more than 0.3 m sideways or 0.6 m up or down (the cranes and the crates they carry move metres). Depot piles as before.
static func walk_moved(now: Vector3, at: Vector3, holder: bool) -> bool:
	if holder or not ON: return now.distance_to(at) > (0.05 if holder else 0.15)
	return Vector2(now.x - at.x, now.z - at.z).length() > 0.3 or absf(now.y - at.y) > 0.6
