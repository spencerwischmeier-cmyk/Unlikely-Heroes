extends RefCounted
## sitfight493: late file. Seated / leaning citizens get up and join the panic when a fight comes near
## (scripts/level/sitfight493/sitfight493.gd). `--no-sitfight493` = off. Logger: `--sitfight493-log` (+ `--sitfight493-each`).
static func build(L) -> void:
	var a := OS.get_cmdline_user_args()
	if a.has("--sitfight493-log"):
		var g := Node.new(); g.set_script(load("res://scripts/level/sitfight493/sitfight493_log.gd")); g.name = "Sitfight493Log"; L.add_child(g)
	for s in a:
		if s == "--sitfight493-test" or s.begins_with("--sitfight493-test="):
			var tn := Node.new(); tn.set_script(load("res://scripts/level/sitfight493/sitfight493_test.gd")); tn.name = "Sitfight493Test"; L.add_child(tn)
