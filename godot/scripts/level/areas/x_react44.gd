extends RefCounted
## react44: reactive props across level 1 (see scripts/level/react/react44.gd). Late file: clusters are in final
## coordinates. Junkyard, Market Terrace, Roof Gardens and the turbine piers; Dock Plaza and Cargo Docks are left
## to their own ambient-life pass (the system is reusable there: add_cluster). `--no-react44` leaves it all out,
## `--react-test` runs the headless check, `--react-log` prints counts.

const React := preload("res://scripts/level/react/react44.gd")
const ReactShots := "res://scripts/level/react/react44_shots.gd"   # mem616: a dev script, loaded only when its flag is given

static func build(L) -> void:
	if not React.on(): return
	var R: Node3D = React.new()
	L.add_child(R)
	for cl in plan(): R.add_cluster(cl[0], cl[1], cl[2])
	if OS.get_cmdline_user_args().has("--react-test"):
		var t: Node = load("res://scripts/level/react/react44_test.gd").new(); t.name = "ReactTest"; t.R = R
		L.add_child(t)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--react-shots="):
			var sh: Node = load(ReactShots).new(); sh.name = "ReactShots"; sh.R = R; sh.prefix = a.substr(14)
			L.add_child(sh)

## [centre (final coords, y = floor), radius, [[kind, sub, count], ...]]
static func plan() -> Array:
	var P: Array = []
	var junk := [["knock", "scrap", 3], ["knock", "pipe", 2], ["knock", "gear", 2], ["knock", "can_red", 3], ["knock", "bucket", 2], ["knock", "crate_g", 1], ["puddle", "oil", 1], ["drum", "", 1]]
	# Junkyard (Vesk's home yard): heaps of scrap, drums, oil, a dented sheet to shoot, a thumpable vending machine
	P.append([Vector3(0, 0, 135), 15.0, junk + [["lamp", "", 1], ["drum", "sheet", 1], ["vend", "", 1]]])
	P.append([Vector3(-28, 0, 125), 11.0, junk + [["banner", "", 1]]])
	P.append([Vector3(28, 0, 128), 11.0, junk + [["bell", "", 1]]])
	P.append([Vector3(0, 0, 112), 11.0, junk + [["lamp", "", 1]]])
	P.append([Vector3(-30, 0, 148), 10.0, junk])
	P.append([Vector3(30, 0, 148), 10.0, junk + [["banner", "", 1]]])
	# Market Terrace and the Bazaar: stall leftovers, awnings that flap, a market bell, planters to brush
	var market := [["knock", "crate_g", 2], ["knock", "bucket_o", 2], ["knock", "bottle", 3], ["knock", "can_blue", 2], ["knock", "cone", 1],
		["bend", "shrub", 2], ["bend", "tuft", 3], ["puddle", "water", 1], ["banner", "", 1], ["lamp", "", 1]]
	P.append([Vector3(-70, 0, 40), 9.0, market + [["bell", "", 1]]])
	P.append([Vector3(-95, 0, 42), 11.0, market + [["vend", "", 1]]])
	P.append([Vector3(-66, 0, 28), 7.0, market])
	P.append([Vector3(-101, 3.6, 21), 7.0, market])
	P.append([Vector3(-86, 4.8, 3), 6.0, market])
	# Roof Gardens: grass and hedges that bend as he runs through, lanterns, a bell, puddles by the beds
	var garden := [["bend", "tuft", 9], ["bend", "shrub", 4], ["knock", "bucket", 1], ["knock", "bottle", 2], ["knock", "crate_g", 1], ["puddle", "water", 1], ["lamp", "", 1]]
	P.append([Vector3(-60, 8.8, -5), 13.0, garden + [["bell", "", 1]]])
	P.append([Vector3(-71, 8.8, -43), 11.0, garden])
	P.append([Vector3(-48, 8.8, -22), 10.0, garden])
	P.append([Vector3(-85, 8.8, -25), 10.0, garden])
	# the turbine piers: oil under the tower, drums and sheets that ring, scrap
	var pier := [["knock", "scrap", 2], ["knock", "can_red", 2], ["knock", "cone", 2], ["puddle", "oil", 1], ["drum", "", 1], ["drum", "sheet", 1], ["lamp", "", 1]]
	P.append([Vector3(76, 0, 39), 8.0, pier])
	P.append([Vector3(93, 4, -3), 7.0, pier])
	P.append([Vector3(103, 6, -43), 7.0, pier])
	return P
