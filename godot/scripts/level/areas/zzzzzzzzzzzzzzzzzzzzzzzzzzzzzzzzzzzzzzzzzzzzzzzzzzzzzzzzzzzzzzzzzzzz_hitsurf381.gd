extends RefCounted
## hitsurf381: late file. Shots hitting the world look and sound like what they hit (level/hitsurf381/hitsurf381.gd;
## `--no-hitsurf381` off). Builds its hit-point index ~13 s after the level is up and tracks marks on things that move.
## `--hitsurf381-probe=<file>` adds the probe (phase A static samples, phase B real shots), `--hitsurf381-log=<file>` the logger.
static func build(L) -> void:
	var args := " ".join(OS.get_cmdline_user_args())
	var H := preload("res://scripts/level/hitsurf381/hitsurf381.gd")
	if args.contains("--hitsurf381-probe"):
		var p := Node.new(); p.name = "HitSurf381Probe"
		p.set_script(load("res://scripts/level/hitsurf381/hitsurf381_probe.gd"))
		L.add_child.call_deferred(p)
		return
	if args.contains("--hitsurf381-shots"):
		var sh := Node.new(); sh.name = "HitSurf381Shots"
		sh.set_script(load("res://scripts/level/hitsurf381/hitsurf381_shots.gd"))
		L.add_child.call_deferred(sh)
	if H.ON or args.contains("--hitsurf381-log"):
		var n := Node.new(); n.name = "HitSurf381"
		n.set_script(load("res://scripts/level/hitsurf381/hitsurf381_node.gd"))
		L.add_child.call_deferred(n)
