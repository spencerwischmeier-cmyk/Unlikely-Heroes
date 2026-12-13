extends RefCounted
## spec346: late file. Shiny surfaces don't sparkle or crawl at a distance (level/spec346/spec346.gd; `--no-spec346` off).
## `--spec346-census` / `--spec346-dump` add the test tool.
static func build(L) -> void:
	var S := preload("res://scripts/level/spec346/spec346.gd")
	if S.wanted():
		var c: Dictionary = S.patch_all(L)
		print("[spec346] patched %s%s" % [c, (" failed %s" % S.failed) if not S.failed.is_empty() else ""])
	if " ".join(OS.get_cmdline_user_args()).contains("--spec346-"):
		var p := Node.new(); p.name = "Spec346Probe"
		p.set_script(load("res://scripts/level/spec346/spec346_probe.gd"))
		L.add_child.call_deferred(p)
