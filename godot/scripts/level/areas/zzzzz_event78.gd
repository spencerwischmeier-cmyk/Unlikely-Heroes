extends RefCounted
## event78: seven small optional world moments that answer Vesk's shots, wrench, dashes and slams (a fruit net, a
## fountain valve, a dock bell and tug, a generator and street lamps, a jammed hoist, a snagged kite, pinwheels).
## Live parts in scripts/level/event78/event78.gd. Late file (final coordinates, island rects from L.islands).
## `--no-event78` leaves it out, `--event78-test` runs the headless check, `--event78-log` prints placement.
const Event := preload("res://scripts/level/event78/event78.gd")
const Shots := "res://scripts/level/event78/event78_shots.gd"   # mem616: a dev script, loaded only when its flag is given

static func build(L) -> void:
	if not Event.on(): return
	var E: Node3D = Event.new()
	L.add_child(E)
	if OS.get_cmdline_user_args().has("--event78-test"):
		var t: Node = load("res://scripts/level/event78/event78_test.gd").new(); t.name = "Event78Test"; t.E = E
		L.add_child(t)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--event78-shots="):
			var sh: Node = load(Shots).new(); sh.name = "Event78Shots"; sh.E = E; sh.prefix = a.substr(16)
			L.add_child(sh)
