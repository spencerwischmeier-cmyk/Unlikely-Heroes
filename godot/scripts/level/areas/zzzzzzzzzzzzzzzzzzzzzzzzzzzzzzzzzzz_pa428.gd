## pa428: PA announcements fit the moment and never talk over the story (scripts/level/pa428/). `--no-pa428`.
## Dev: `--pa428-log=<tsv>` (pa428_log.gd), `--pa428-secs=s`.
static func build(L) -> void:
	load("res://scripts/level/pa428/pa428.gd").build(L)
	if Array(OS.get_cmdline_user_args()).any(func(x): return x.begins_with("--pa428-log")):
		var p: Node = load("res://scripts/level/pa428/pa428_log.gd").new(); p.name = "Pa428Log"
		L.add_child(p)
