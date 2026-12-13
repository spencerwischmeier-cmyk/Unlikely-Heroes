extends RefCounted
## impactfx336: late file. Shots and wrench hits react to what they hit (level/impactfx336/impactfx336.gd; `--no-impactfx336` off).
## Builds the hit-point mesh index ~12 s after the level is up, in slices. `--impactfx336-probe[=file]` adds the probe.
static func build(L) -> void:
	var I := preload("res://scripts/level/impactfx336/impactfx336.gd")
	var probe := " ".join(OS.get_cmdline_user_args()).contains("--impactfx336-probe")
	if I.ON and not probe:
		var n := Node.new(); n.name = "ImpactFx336"
		n.set_script(load("res://scripts/level/impactfx336/impactfx336_index.gd"))
		L.add_child.call_deferred(n)
	if " ".join(OS.get_cmdline_user_args()).contains("--impactfx336-shots"):
		var sh := Node.new(); sh.name = "ImpactFx336Shots"
		sh.set_script(load("res://scripts/level/impactfx336/impactfx336_shots.gd"))
		L.add_child.call_deferred(sh)
	if probe:
		var p := Node.new(); p.name = "ImpactFx336Probe"
		p.set_script(load("res://scripts/level/impactfx336/impactfx336_probe.gd"))
		L.add_child.call_deferred(p)
