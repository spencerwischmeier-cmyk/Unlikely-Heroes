extends RefCounted
## i825 (an enemy's shot moves the props it flies through): see scripts/level/i825/i825.gd. Here only its test.
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--i825-test"): L.add_child((load("res://scripts/level/i825/i825_test.gd") as Script).new())
