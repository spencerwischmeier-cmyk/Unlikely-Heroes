## f1036: faults found by the engine-error sweep of main after PR 593 (`--no-f1036` puts them back).
## QUIT  "Quit to Title" pressed while the black of the quit before was still lifting did nothing: seams340 took the old
##       cover for this quit's own. That cover now goes and the new fade starts from its shade (seams340.gd `hold_quit`).
## GONE  A wrench swing beside a shop awning or a loose prop that has been taken away (batched, swapped, or stuck in a wall) raised
##       "Trying to cast a freed object" for each one near Vesk (props211.gd `_swing`, `_poke`). A blast could do the same (blast393.gd).
##       So did every shot, landing and run past one, frame after frame, for as long as it stayed listed: the prop systems (react44, react71,
##       react73) now hear when a prop leaves the tree and take it off their lists before they use them again. Nothing runs while none leaves.
## CLOSING  The game aborted as it closed, about once in 60 times. i881 has the search trees of 40 small props built on a worker thread, one
##       every 8 frames; closed before the last one was picked up, the engine threw that job away after it had taken GDScript down, and the job
##       held the last reference to the script (i881.gd: now picked up at the quit). load614's list of shapes met in play is waited for too.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-f1036")

## True when `cover` (Seams340Black) belongs to a quit from a level that is already gone.
static func stale(cover: Node) -> bool:
	return ON and Game.main != null and int(cover.get("old_main")) != Game.main.get_instance_id()

## True when a react prop's node, or an awning's hinge, is freed while the prop is still on its list. (A freed object counts as == null, so
## `it.node != null and not is_instance_valid(it.node)` lets it through; its type is still OBJECT, a plain null's is not.)
static func gone(it: Dictionary) -> bool:
	if not ON: return false
	for k in KEYS:
		if it.has(k) and typeof(it[k]) == TYPE_OBJECT and not is_instance_valid(it[k]): return true
	return false

const KEYS := ["node", "h", "piv"]
const LISTS := ["items", "near", "active", "resting", "puddles"]
const AGAIN := 20       # frames to the next look while a listed prop is out of the tree but not freed

## react44 / react73 `_register`: tell the system R when a node of this prop leaves the tree.
static func watch(R: Node, it: Dictionary) -> void:
	if not ON: return
	for k in KEYS:
		if it.has(k) and is_instance_valid(it[k]) and not (it[k] as Node).tree_exiting.is_connected(R.left1036): (it[k] as Node).tree_exiting.connect(R.left1036)

## Take what is freed off R's lists; true when something listed is out of the tree and may still be freed.
static func tidy(R: Node) -> bool:
	var out := false; var dead: Array = []
	for it in R.items:
		if gone(it): dead.append(it); continue
		for k in KEYS:
			if it.has(k) and typeof(it[k]) == TYPE_OBJECT and not (it[k] as Node).is_inside_tree(): out = true
	if dead.is_empty(): return out
	var wet: Node = R.get_parent().get_node_or_null("React73")       # (it keeps the others' puddles too)
	for L in LISTS.map(func(n: String): return R.get(n)) + ([wet.puddles] if wet != null and wet != R else []):
		if not (L is Array): continue
		for i in range(L.size() - 1, -1, -1):
			if gone(L[i]): L.remove_at(i)
	return out

## Runs a script's static function once, when the game closes (the root leaves the tree only then), while scripts still work.
static func at_quit(f: Callable) -> void:
	if not ON: return
	var root := (Engine.get_main_loop() as SceneTree).root
	if not root.tree_exited.is_connected(f): root.tree_exited.connect(f)
