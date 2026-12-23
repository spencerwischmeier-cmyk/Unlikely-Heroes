extends RefCounted
## l917: citizens answer bursting crates and tipping props (scripts/level/l917/l917.gd). `--l917-test` runs the check.
static func build(L) -> void:
	var F := load("res://scripts/level/l917/l917.gd")
	if F.ON:
		var n: Node = F.new(); n.name = "L917"; L.add_child(n)
	if OS.get_cmdline_user_args().has("--l917-test"):
		var t: Node = load("res://scripts/level/l917/l917_test.gd").new(); t.name = "L917Test"; L.add_child(t)
