extends RefCounted
## fix496 (`--no-fix496` = off): the one real warning found by sweeping the test logs.
## walk156 takes the old box bodies off the Depot's crate piles and keeps them outside the tree for 3 s, in case a pile rides a hook
## or a belt and needs its box back. Leaving the scene inside those 3 s (a quick Continue, New Game or quit) ended its coroutine
## there, so the bodies were never freed: 10 bodies and their meshes stayed in memory for each such load, and showed up as
## "Leaked instance dependency" / "RID allocations ... were leaked at exit" when the game closed. (walk154's 14: soak495.)
static var ON: bool = not OS.get_cmdline_user_args().has("--no-fix496")

## walk156, as it leaves the tree: free the bodies it still holds outside it
static func free_held(old: Array) -> void:
	if not ON: return
	for o in old:
		if o.body != null and is_instance_valid(o.body) and (o.body as Node).get_parent() == null: (o.body as Node).free()
