extends RefCounted
## dshadow382 (moving things' shadows stay grounded and stable on PC): see scripts/level/dshadow382/dshadow382.gd.
static func build(L) -> void:
	var a := OS.get_cmdline_user_args()
	preload("res://scripts/level/dshadow382/dshadow382.gd").run(L)
	if Array(a).any(func(x): return x.begins_with("--dshadow382-probe")):
		var p := Node.new(); p.name = "Dshadow382Probe"; p.set_script(preload("res://scripts/level/dshadow382/dshadow382_probe.gd"))
		L.add_child(p)
