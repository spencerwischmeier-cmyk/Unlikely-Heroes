extends RefCounted
## life77: citizens notice Vesk, liberation celebrations, flinching from fights (scripts/level/life77/life77.gd).
## Late file (runs after life43/48/70, whose people it reaches through the "ambient_citizens" group).
## `--no-life77` leaves it out, `--life77-test` runs the headless check, `--life77-debug` prints counts.
const Life77 := preload("res://scripts/level/life77/life77.gd")
const Test := preload("res://scripts/level/life77/life77_test.gd")

static func build(L) -> void:
	if not Life77.on(): return
	var d: Node3D = Life77.new(); d.name = "Life77"
	L.add_child(d)
	if OS.get_cmdline_user_args().has("--life77-test"):
		var t: Node = Test.new(); t.name = "Life77Test"; t.D = d
		L.add_child(t)
