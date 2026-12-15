extends RefCounted
## fix399: blast chunks and flashes never fill the lens; the swing rope wraps an edge it would cut (scripts/level/fix399/). Late file.
## `--no-fix399` turns it off. `--fix399-log` prints its counts at exit; `--fix399-probe=<prefix>` (dev, xvfb) fires blasts in front of the lens.
static func build(L) -> void:
	var a := OS.get_cmdline_user_args()
	var F := preload("res://scripts/level/fix399/fix399.gd")
	if F.ONB:
		var nb: Node = load("res://scripts/level/fix399/fix399_bots.gd").new(); nb.name = "Fix399Bots"; L.add_child(nb)
	if a.has("--fix399-log"):
		L.get_tree().root.tree_exiting.connect(func(): print(F.report()))
	for x in a:
		if x.begins_with("--fix399-probe"):
			var p: Node = load("res://scripts/level/fix399/fix399_probe.gd").new(); p.name = "Fix399Probe"
			p.set_meta("prefix", x.substr(15) if x.length() > 15 else "/tmp/f399_")
			L.add_child(p)
