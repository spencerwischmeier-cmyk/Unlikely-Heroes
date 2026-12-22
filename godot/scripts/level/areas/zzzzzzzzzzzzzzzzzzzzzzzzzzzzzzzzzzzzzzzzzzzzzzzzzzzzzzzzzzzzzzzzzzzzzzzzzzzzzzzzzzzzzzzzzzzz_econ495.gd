extends RefCounted
## econ495: late file. The Gizmart / sprocket economy pass (scripts/level/econ495/econ495.gd; `--no-econ495` = off).
## Dev: `--econ495-log=<tsv>` (econ495_log.gd).
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--econ495-log="):
			var n := Node.new(); n.set_script(load("res://scripts/level/econ495/econ495_log.gd")); n.name = "Econ495Log"; L.add_child(n)
		elif a == "--econ495-where":
			var w := Node.new(); w.set_script(load("res://scripts/level/econ495/econ495_where.gd")); w.name = "Econ495Where"; L.add_child(w)
		elif a == "--econ495-test":
			var q := Node.new(); q.set_script(load("res://scripts/level/econ495/econ495_test.gd")); q.name = "Econ495Test"; L.add_child(q)
	if preload("res://scripts/level/econ495/econ495.gd").ON:
		var a := Node.new(); a.set_script(load("res://scripts/level/econ495/econ495_live.gd")); a.name = "Econ495"; L.add_child(a)
