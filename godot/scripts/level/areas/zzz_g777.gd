extends RefCounted
## g777 (five kinds of prop keep their detail for longer): see scripts/level/g777/g777.gd. Off unless `--g777`.
static func build(L) -> void:
	var s: Script = load("res://scripts/level/g777/g777.gd")
	if s.wanted(): var n: Node = s.new(); n.name = "G777"; L.add_child(n)
	for a in OS.get_cmdline_user_args(): if a.begins_with("--g777-look="): L.add_child((load("res://scripts/level/g777/g777_look.gd") as Script).new())
