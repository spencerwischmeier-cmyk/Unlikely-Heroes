extends RefCounted
## crank_small: dev-only hook for the small-crank stills (`--crank-small-shots=<prefix>`). The restyle itself is built
## inline by junkyard/junk_opening.gd (Lucky Clank) and plaza/plaza_polish.gd (Tootle Cart) through
## scripts/level/crank_small/small_crank.gd; `--no-crank-small` restores the old disc / stick cranks.
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--crank-small-shots="):
			var sh: Node = load("res://scripts/level/crank_small/crank_small_shots.gd").new(); L.add_child(sh)
