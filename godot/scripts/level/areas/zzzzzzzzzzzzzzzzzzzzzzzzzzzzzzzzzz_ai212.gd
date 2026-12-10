extends RefCounted
## ai212: bot navigation snags (scripts/level/ai212/). `--no-ai212` turns the fixes off; `--ai212-log` prints snags.
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--ai212-log"):
		var n: Node = load("res://scripts/level/ai212/ai212_log.gd").new(); n.name = "Ai212Log"
		L.add_child(n)
