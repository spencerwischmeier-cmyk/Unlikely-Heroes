extends RefCounted
## crowd123 (beta pass 22): citizens and the fight camera lens, posture caps, keeping out of fights
## (scripts/level/crowd123/crowd123.gd). Late file. `--no-crowd123` leaves it out, `--crowd123-test` runs the headless check.
const C := preload("res://scripts/level/crowd123/crowd123.gd")
const Test := preload("res://scripts/level/crowd123/crowd123_test.gd")

static func build(L) -> void:
	if not C.on(): return
	var d: Node3D = C.new(); d.name = "Crowd123"
	L.add_child(d)
	if OS.get_cmdline_user_args().has("--crowd123-test"):
		var t: Node = Test.new(); t.name = "Crowd123Test"; t.D = d
		L.add_child(t)
