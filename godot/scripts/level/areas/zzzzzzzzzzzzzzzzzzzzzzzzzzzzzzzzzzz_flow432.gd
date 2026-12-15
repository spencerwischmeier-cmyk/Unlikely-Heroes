extends RefCounted
## flow432: walks between fights never go flat. Fixes in level/flow432/flow432.gd (off with `--no-flow432`);
## `--flow432-log` (with `--repeat271-log=<tsv> --story-auto --flow-pace --teach-pace`) adds the logger
## (tools/flow432_sum.py; `--flow432-slow=<k>` for a slower walker).

static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	if not args.has("--no-flow432"):
		var f := Node.new(); f.set_script(load("res://scripts/level/flow432/flow432.gd")); f.name = "Flow432"
		L.add_child(f)
	if args.has("--flow432-log"):
		var g := Node.new(); g.set_script(load("res://scripts/level/flow432/flow432_log.gd")); g.name = "Flow432Log"
		L.add_child(g)
