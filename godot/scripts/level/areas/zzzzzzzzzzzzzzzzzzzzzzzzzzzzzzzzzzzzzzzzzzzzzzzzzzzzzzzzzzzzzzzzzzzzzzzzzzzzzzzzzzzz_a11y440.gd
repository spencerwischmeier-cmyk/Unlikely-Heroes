extends RefCounted
## a11y440: the accessibility, display and audio settings cover the layers added since a11y217 (scripts/level/a11y440/).
## Late file. `--no-a11y440` turns the fixes off; `--a11y440-probe` (headless, `--fixed-fps 60`) prints the on/off table and quits.
static func build(L) -> void:
	if not OS.get_cmdline_user_args().has("--a11y440-probe"): return
	var p: Node = load("res://scripts/level/a11y440/a11y440_probe.gd").new(); p.name = "A11y440Probe"
	L.add_child(p)
