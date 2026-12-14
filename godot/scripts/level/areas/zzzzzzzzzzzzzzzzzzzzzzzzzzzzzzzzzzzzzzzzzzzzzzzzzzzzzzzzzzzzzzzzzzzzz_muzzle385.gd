extends RefCounted
## muzzle385: late file. Firing a weapon looks right every shot on PC (level/muzzle385/muzzle385.gd; `--no-muzzle385` off,
## off on phones). `--muzzle385-log=<file>` adds the logger, `--muzzle385-drive` the driver, `--muzzle385-shots=dir` stills.
static func build(L) -> void:
	var args := " ".join(OS.get_cmdline_user_args())
	if args.contains("--muzzle385-log"):
		var lg := Node.new(); lg.name = "Muzzle385Log"; lg.set_script(load("res://scripts/level/muzzle385/muzzle385_log.gd")); L.add_child.call_deferred(lg)
	if args.contains("--muzzle385-drive"):
		var dv := Node.new(); dv.name = "Muzzle385Drive"; dv.set_script(load("res://scripts/level/muzzle385/muzzle385_drive.gd")); L.add_child.call_deferred(dv)
	if args.contains("--muzzle385-shots"):
		var sh := Node.new(); sh.name = "Muzzle385Shots"; sh.set_script(load("res://scripts/level/muzzle385/muzzle385_shots.gd")); L.add_child.call_deferred(sh)
	var M := preload("res://scripts/level/muzzle385/muzzle385.gd")
	if not M.ON or preload("res://scripts/device.gd").lite(): return
	var n := Node.new(); n.name = "Muzzle385"; n.set_script(M); L.add_child.call_deferred(n)
