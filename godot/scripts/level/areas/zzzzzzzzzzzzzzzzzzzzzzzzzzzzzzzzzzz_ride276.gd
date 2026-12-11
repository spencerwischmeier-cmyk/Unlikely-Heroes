extends RefCounted
## ride276: riding things in level 1 (movers, conveyors). The fixes live in level/ride276/ride276.gd (off with
## `--no-ride276`); `--ride276-probe[=out]` adds the per-ride probe.

static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ride276-probe"):
			var g := Node.new(); g.set_script(load("res://scripts/level/ride276/ride276_probe.gd")); g.name = "Ride276Probe"
			L.add_child(g)
			break
	preload("res://scripts/level/ride276/ride276.gd").apply(L)
