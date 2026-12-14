## refl378 (metal and glass reflect the place they're in): see scripts/level/refl378/refl378.gd.
static func build(L) -> void:
	var a := OS.get_cmdline_user_args()
	var R := preload("res://scripts/level/refl378/refl378.gd")
	if R.wanted(): R.run(L)
	if Array(a).any(func(x): return x.begins_with("--refl378-probe")):
		var p := Node.new(); p.name = "Refl378Probe"; p.set_script(preload("res://scripts/level/refl378/refl378_probe.gd"))
		L.add_child(p)
