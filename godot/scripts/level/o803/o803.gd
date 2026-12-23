extends RefCounted
## o803 (2026-12-23): audio_director's first look for sound players outside the mix, 0.5 s after a load, searched every node
## of the level twice in one frame (36-41 ms in the cloud). It hears of every node added after it anyway, so it now keeps
## a list: the players that were there before it, looked up once while the level is still loading, and those added since.
## At 0.5 s the same players go to the same buses, in the same frame as before. `--no-o803` = the old search.
## `--o803-check` does the old search too, prints any difference and what each took.
static var ON := not OS.get_cmdline_user_args().has("--no-o803")
static var CHECK := OS.get_cmdline_user_args().has("--o803-check")

static var _ids := PackedInt64Array()      # instance ids: a freed player is simply not found any more
static var _keep := false

## audio_director _ready (a load builds a new director: a new list)
static func begin(tree: SceneTree) -> void:
	_ids.clear(); _keep = ON
	if not ON: return
	var t := Time.get_ticks_usec()
	for k in ["AudioStreamPlayer3D", "AudioStreamPlayer"]:
		for n in tree.root.find_children("*", k, true, false): _ids.append(n.get_instance_id())
	if CHECK: print("[o803] %d players there before the director, found in %.2f ms" % [_ids.size(), (Time.get_ticks_usec() - t) / 1000.0])

## a sound player was added
static func note(n: Node) -> void:
	if _keep: _ids.append(n.get_instance_id())

## every player in the tree now, the 3D ones first as the search had them; the list ends here
static func take(tree: SceneTree) -> Array:
	var t := Time.get_ticks_usec()
	var seen := {}; var three: Array = []; var flat: Array = []
	for id in _ids:
		if seen.has(id): continue      # (moved to another parent: added twice)
		seen[id] = true
		var n := instance_from_id(id) as Node
		if n == null or not n.is_inside_tree(): continue
		(three if n is AudioStreamPlayer3D else flat).append(n)
	three.append_array(flat)
	_ids.clear(); _keep = false
	if CHECK: _compare(tree, three, Time.get_ticks_usec() - t)
	return three

static func _compare(tree: SceneTree, new: Array, us: int) -> void:
	var t := Time.get_ticks_usec()
	var old := tree.root.find_children("*", "AudioStreamPlayer3D", true, false)
	old.append_array(tree.root.find_children("*", "AudioStreamPlayer", true, false))
	var old_us := Time.get_ticks_usec() - t
	var miss := old.filter(func(n): return not new.has(n)); var more := new.filter(func(n): return not old.has(n))
	print("[o803] at %d ms: list %d players in %.2f ms, search %d in %.2f ms, missing %s, extra %s" % [Time.get_ticks_msec(), new.size(), us / 1000.0, old.size(), old_us / 1000.0, miss.slice(0, 5), more.slice(0, 5)])
