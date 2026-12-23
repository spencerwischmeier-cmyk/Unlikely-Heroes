extends RefCounted
## obj203: the story objectives walked and logged, with their text and waypoint fixed where they were wrong
## (scripts/level/obj203/). Late file (zzz_ so it runs after the w_/x_/y_ polish files). `--no-obj203` leaves the fixes out, `--obj203-log` prints the objective log.
const OBJ_ON := "--no-obj203"

static func on() -> bool:
	return not OS.get_cmdline_user_args().has(OBJ_ON)

static func _zone(L, id: String) -> Dictionary:
	for z in L.zones: if z.id == id: return z
	return {}

static func build(L) -> void:
	if on():
		# the relay dish's middle step said what was done but not what was left (the other crank beacons stay as they were)
		var m := _zone(L, "mast")
		var pt: Array = m.get("progress_texts", [])
		if pt.size() >= 2 and str(pt[1]) == "Relay dish: %d of %d cranks turned": pt[1] = "Relay dish: %d of %d cranks turned, two to go"
		# the boss's goal once the fight is on: the Crane Bot (the travel objective stays as it was; the yard still hides what is in it)
		var y := _zone(L, "yard")
		if not y.is_empty() and not y.has("objective_here"): y.objective_here = "Take down the Crane Bot"
	if OS.get_cmdline_user_args().has("--obj203-log") or OS.get_cmdline_user_args().has("--obj203-test"):
		var d: Node = load("res://scripts/level/obj203/obj203_log.gd").new(); d.name = "Obj203Log"
		L.add_child(d)
