extends RefCounted
## phone342: late file. The fix is a one-line hook in focus329.gd (scripts/level/phone342/phone342.gd, `--no-phone342`).
## `--phone342-touch` adds the touch test (phone342_touch.gd; run with --touch --no-title --no-cutscenes --no-bots).
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--phone342-touch"):
		var g := Node.new(); g.set_script(load("res://scripts/level/phone342/phone342_touch.gd")); g.name = "Phone342Touch"
		L.add_child(g)
