extends RefCounted
## o740 (far versions and squares for the prop groups over 100 m wide): see scripts/level/o740/o740.gd. `--no-o740` = off.
static func build(L) -> void:
	var s: Script = load("res://scripts/level/o740/o740.gd")
	if s.wanted(): var n: Node = s.new(); n.name = "O740"; L.add_child(n)
	if OS.get_cmdline_user_args().has("--o740-census"): L.add_child((load("res://scripts/level/o740/o740_census.gd") as Script).new())
	for a in OS.get_cmdline_user_args(): if a.begins_with("--o740-look="): L.add_child((load("res://scripts/level/o740/o740_look.gd") as Script).new())
