extends RefCounted
## stack219: late file. Story lines land on their trigger (next zone waits out the talk, barks give way, gust warning
## first, the last shard line moves to the gate ride). `--no-stack219` = off, `--stack219-log` = log.

static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--no-stack219"): return
	var n: Node = load("res://scripts/level/stack219/stack219.gd").new(); n.name = "Stack219"; L.add_child(n)
