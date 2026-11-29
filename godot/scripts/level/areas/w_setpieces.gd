extends RefCounted
## Story set pieces: three short, readable moments on the story path that build toward the Crane Bot
## (final world coordinates; the moving parts and the rules live in scripts/systems/setpieces.gd).
##   drum  RUNAWAY DRUM   (Freight Gangway, plaza -> Cargo Docks)  Grudd's crew drops a giant cable drum behind
##                        Vesk: outrun it to Pier A. New zone "sp_drum" between "plaza" and "docks".
##   lift  TOW LINE       (the cargo lift ride, Pier C -> plaza)   a Grudd tow barge grapples the lift halfway
##                        home: smash its clamps before it drags the lift off. New zone "sp_lift" after "turbines".
##   gate  HOLD THE GATE  (Crane Yard gate island)                 Dodger cuts the jammed west gate lock while
##                        Vesk keeps the crews behind a painted line. The "yard_gate" fight becomes this piece.
## Story zones of kind "setpiece" (see story.gd) start each one; the piece reports back when it is done.
## Flags: `--no-setpieces` (all off: the story is as before), `--no-setpiece-drum`, `--no-setpiece-lift`,
## `--no-setpiece-gate`. Off for traversal tests (`--traverse`), so the route geometry tests stay unchanged.

const S := preload("res://scripts/level/layout/spread.gd")

## the gangway's west end (the drum chase starts here; a checkpoint so a fall restarts at it)
const DRUM_START := Vector3(24.5, 0.1, 30.0)

static func on(piece := "") -> bool:
	var args := OS.get_cmdline_user_args()
	if not S.on() or args.has("--no-setpieces"): return false
	for a in args: if a.begins_with("--traverse"): return false
	return piece == "" or not args.has("--no-setpiece-" + piece)

static func _index(L, id: String) -> int:
	for i in L.zones.size(): if L.zones[i].id == id: return i
	return -1

static func build(L) -> void:
	if not on(): return
	var lay := {}
	if on("drum") and L.islands.has("pier_gangway") and _index(L, "docks") >= 0:
		var g: Rect2 = L.islands.pier_gangway
		# bumps: [x from, x to, height] of the clutter the drum bounces over (crashed skycar, a cart, the spilled pod)
		lay.drum = { rect = g, start = DRUM_START, end_x = g.end.x - 2.0,
			bumps = [[28.8, 32.4, 1.3], [37.2, 39.8, 0.9], [42.6, 49.4, 2.5]] }
		L.checkpoints.append({ pos = DRUM_START, r = 2.0 })
		L.zones.insert(_index(L, "docks"), { id = "sp_drum", kind = "setpiece", piece = "drum",
			rect = Rect2(g.position.x, g.position.y, 4.5, g.size.y), y = 0.0, y_range = 3.0,
			objective = "Cross the Freight Gangway east to the Cargo Docks" })
		L.debug_spots["sp_drum"] = [DRUM_START, PI / 2]
	var lift: Dictionary = {}
	for m in L.movers: if m.id == "cargo_lift": lift = m
	if on("lift") and not lift.is_empty() and _index(L, "turbines") >= 0:
		var a: Vector3 = lift.a
		lay.lift = { id = "cargo_lift", a = a, b = lift.b }
		L.zones.insert(_index(L, "turbines") + 1, { id = "sp_lift", kind = "setpiece", piece = "lift",
			rect = Rect2(a.x - 2.5, a.z - 2.5, 5.0, 5.0), y = a.y + 0.3, y_range = 1.2, banner = "LIFT FREED",
			objective = "Ride the cargo lift home to the plaza" })
		L.debug_spots["sp_lift"] = [a + Vector3(0, 0.45, 0), PI * 0.75]
	var gi := _index(L, "yard_gate")
	if on("gate") and gi >= 0 and L.gates.has("yard_west") and L.islands.has("yard_gate"):
		var z: Dictionary = L.zones[gi]
		var isl: Rect2 = L.islands.yard_gate
		var lock: Vector3 = (L.gates.yard_west as Node3D).global_position
		lay.gate = { rect = isl, lock = lock, line_x = isl.position.x + 10.0 }
		z.kind = "setpiece"; z.piece = "gate"; z.banner = "GATE CUT"
		z.objective = "Keep the crews behind the line while Dodger cuts the west gate lock"
		L.debug_spots["sp_gate"] = [Vector3(isl.get_center().x, 0.1, isl.get_center().y), -PI / 2]
	L.set_meta("setpieces", lay)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--at=sp_") and L.debug_spots.has(a.substr(5)):
			L.start_pos = L.debug_spots[a.substr(5)][0]; L.start_yaw = L.debug_spots[a.substr(5)][1]
