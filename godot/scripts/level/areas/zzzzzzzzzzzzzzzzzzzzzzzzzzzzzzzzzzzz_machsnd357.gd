extends RefCounted
## machsnd357: late file. Adds the machine sound driver (scripts/level/machsnd357/machsnd357.gd) and, with
## --machsnd357-probe, the census (machsnd357_probe.gd).
static func build(L) -> void:
	var M := preload("res://scripts/level/machsnd357/machsnd357.gd")
	if M.ON:
		var n := Node.new(); n.set_script(M); n.name = "MachSnd357"; L.add_child(n)
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--machsnd357-probe"):
			var p := Node.new(); p.set_script(preload("res://scripts/level/machsnd357/machsnd357_probe.gd")); p.name = "MachSnd357Probe"; L.add_child(p)
			break
