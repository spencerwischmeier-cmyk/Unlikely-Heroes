extends RefCounted
## belt295: conveyor decks carry Vesk and what rides them at the belt's speed. The fixes live in
## level/belt295/belt295.gd (off with `--no-belt295`); `--belt295-probe[=out]` adds the per-belt probe.

static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--belt295-probe"):
			var g := Node.new(); g.set_script(load("res://scripts/level/belt295/belt295_probe.gd")); g.name = "Belt295Probe"
			L.add_child(g)
			break
