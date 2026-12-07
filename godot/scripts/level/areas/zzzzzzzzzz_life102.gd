extends RefCounted
## life102: the quiet places in the first minutes and the arena aftermath (scripts/level/life102/life102.gd).
## Late file (final coordinates). `--no-life102` leaves it out, `--life102-test` runs the headless check, `--life102-log` prints placement.
const Life := preload("res://scripts/level/life102/life102.gd")
const Test := preload("res://scripts/level/life102/life102_test.gd")

static func build(L) -> void:
	if not Life.on102(): return
	var n := Node3D.new(); n.set_script(Life); n.name = "Life102"
	L.add_child(n)
	if OS.get_cmdline_user_args().has("--life102-test"):
		var t: Node = Test.new(); t.name = "Life102Test"; t.D = n
		L.add_child(t)
