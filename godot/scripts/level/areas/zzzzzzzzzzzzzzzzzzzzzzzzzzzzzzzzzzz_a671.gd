extends RefCounted
## a671: standing on a prop sounds like the prop (scripts/level/a671/; `--no-a671`). `--a671-probe` lists every kind of thing Vesk can stand on.
static func build(level) -> void:
	var A: GDScript = load("res://scripts/level/a671/a671.gd")
	if A.ON: level.add_child(A.new())
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--a671-probe"): level.add_child((load("res://scripts/level/a671/a671_probe.gd") as GDScript).new())
