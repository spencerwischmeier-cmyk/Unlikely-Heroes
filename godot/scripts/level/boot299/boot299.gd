extends RefCounted
## boot299: start-up hitches after a level load (Continue, New Game, Quit to Title + Continue, KO respawn).
## `--no-boot299` turns every boot299 change off (each pass that uses these helpers goes back to its old code).
## Helpers:
##   kept(L, kind)  the level's nodes of one kind, found once with find_children and then kept up to date from the
##                  tree's node_added signal, instead of a recursive find_children over the whole level (20-24k nodes)
##                  on every call. kinds: "chaos" (Node3Ds named Chaos_*, the scatter / panic groups), "decal" (Decal), "label" (Label3D), "mount" (Node3Ds named Mount: sign posts),
##                  "fx" (particles and omni/spot lights: clutter151's fx entries, phys303).
##                  Freed or removed nodes are dropped on the next call. `--b299-check` compares with a fresh search
##                  every call and prints any difference (dev check).
static var ON := not OS.get_cmdline_user_args().has("--no-boot299")
static var CHECK := OS.get_cmdline_user_args().has("--b299-check")
static var _lists := {}    # kind -> Array
static var _root: Node
static var misses := 0

static func _match(kind: String, n: Node) -> bool:
	match kind:
		"chaos": return n is Node3D and String(n.name).begins_with("Chaos_")
		"decal": return n is Decal
		"label": return n is Label3D
		"mount": return n is Node3D and String(n.name) == "Mount"
		"fx": return n is GPUParticles3D or n is CPUParticles3D or n is OmniLight3D or n is SpotLight3D   # (phys303: clutter151's fx entries)
	return false

static func _find(L: Node, kind: String) -> Array:
	match kind:
		"chaos": return L.find_children("Chaos_*", "Node3D", true, false)
		"decal": return L.find_children("*", "Decal", true, false)
		"label": return L.find_children("*", "Label3D", true, false)
		"mount": return L.find_children("Mount", "Node3D", true, false)
		"fx": return L.find_children("*", "Node3D", true, false).filter(func(n): return _match("fx", n))
	return []

static func kept(L: Node, kind: String) -> Array:
	if not is_instance_valid(_root) or _root != L:
		_root = L; _lists.clear()
		var tree := L.get_tree()
		if tree and not tree.node_added.is_connected(_added): tree.node_added.connect(_added)
	if not _lists.has(kind): _lists[kind] = _find(L, kind)
	var a: Array = _lists[kind]
	if a.any(func(n): return not is_instance_valid(n) or not n.is_inside_tree() or not L.is_ancestor_of(n)):
		a = a.filter(func(n): return is_instance_valid(n) and n.is_inside_tree() and L.is_ancestor_of(n)); _lists[kind] = a
	if CHECK:
		var fresh := _find(L, kind)
		if fresh.size() != a.size() or fresh.any(func(n): return not a.has(n)):
			misses += 1; print("[boot299] kept %s list differs: tree %d, kept %d" % [kind, fresh.size(), a.size()])
	return a

static func _added(n: Node) -> void:
	if not is_instance_valid(_root) or not _root.is_ancestor_of(n): return
	for kind in _lists:
		if _match(kind, n) and not (_lists[kind] as Array).has(n): (_lists[kind] as Array).append(n)

## Continue: the level's one-off builders (floor dressing, react44 / react73 props, event78 set dressing, hazards, sign
## mounts) wait for their first physics frames, and the title pauses the tree, so all of them ran in the first physics
## tick after the press (~0.3-0.4 s on the cloud box) while the title faded and the world popped in behind it.
## hold_title(): the title stays up until they are done, then fades as before. Capped at HOLD_MAX s; a cutscene
## that starts meanwhile (save207 resuming a cut-off one) ends the hold at once. Input is not touched (as before).
const HOLD_MAX := 2.0
const HOLD_MIN_TICKS := 6
const BUILDERS := ["res://scripts/level/ground/ground.gd", "res://scripts/level/react/react44.gd",
	"res://scripts/level/react/react73.gd", "res://scripts/level/event78/event78.gd"]
static var hold_log := OS.get_cmdline_user_args().has("--b299-hold-log")
static func _builders_done(L: Node) -> Array:
	var out := []
	if L == null: return out
	for c in L.get_children():
		var s: Script = c.get_script()
		if s == null or not BUILDERS.has(s.resource_path): continue
		var done := true
		if "stats" in c and c.stats is Dictionary and (c.stats as Dictionary).has("ready"): done = bool(c.stats.ready) or ("plan" in c and (c.plan as Array).is_empty())
		elif s.resource_path.ends_with("ground.gd"): done = not c.is_physics_processing()
		if not done: out.append(s.resource_path.get_file())
	return out

static func hold_title(menus: Node, fade: Callable) -> void:
	var tree := menus.get_tree()
	var t0 := Time.get_ticks_msec()
	var f0 := Engine.get_physics_frames()
	while true:
		await tree.physics_frame
		if not is_instance_valid(menus) or not menus.is_inside_tree(): return
		if str(menus.get("state")) == "title": return   # (back on the title: it is showing again, leave it)
		if str(menus.get("state")) != "": break   # (pause opened meanwhile: the title goes as before)
		var cs: Node = Game.main.get_node_or_null("Cutscenes") if Game.main else null
		if cs and str(cs.get("playing")) not in ["", "<null>"]: break   # a cut-off cutscene resumes (save207): show it, don't cover it
		var left := _builders_done(Game.level)
		var ticks := Engine.get_physics_frames() - f0
		if preload("res://scripts/level/g780/g780.gd").waiting(): left.append("freed areas")   # g780
		if ticks >= HOLD_MIN_TICKS and left.is_empty(): break
		if Time.get_ticks_msec() - t0 > HOLD_MAX * 1000.0:
			if hold_log: print("[boot299] title hold cap: still building %s" % str(left))
			break
	if hold_log: print("[boot299] title held %d ms, %d physics ticks" % [Time.get_ticks_msec() - t0, Engine.get_physics_frames() - f0])
	fade.call()
