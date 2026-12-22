extends RefCounted
## react73: the third interactive-environment pass (see scripts/level/react/react73.gd): awnings that dip, chimes,
## bells and bunting that ring and sway, footstep dust / puddle ripples / garden leaves, and little breakables
## (pots, bottles, pumpkins) that pop and grow back. Late file (final coordinates; island rects come from L.islands).
## `--no-react73` leaves it out, `--react73-test` runs the headless check, `--react73-log` prints counts.

const React := preload("res://scripts/level/react/react73.gd")
const Shots := "res://scripts/level/react/react73_shots.gd"   # mem616: a dev script, loaded only when its flag is given

static func build(L) -> void:
	if not React.on(): return
	var R: Node3D = React.new()
	L.add_child(R)
	for cl in plan(L): R.add_cluster(cl[0], cl[1], cl[2])
	# dirt and scrap floors kick up dust, the Roof Gardens scatter leaves
	R.dust_zones = [Vector3(0, 135, 50), L.islands.pier_a, L.islands.yard_row]
	R.leaf_zones = [Vector3(-65, -24, 38)]
	if OS.get_cmdline_user_args().has("--react73-test"):
		var t: Node = load("res://scripts/level/react/react73_test.gd").new(); t.name = "React73Test"; t.R = R
		L.add_child(t)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--react73-shots="):
			var sh: Node = load(Shots).new(); sh.name = "React73Shots"; sh.R = R; sh.prefix = a.substr(16)
			L.add_child(sh)

static func plan(L) -> Array:
	var P: Array = []
	# Junkyard (Vesk's home yard): scrap tarps, junk chimes, bottles
	var junk := [["awning", "", 1], ["chime", "tube", 1], ["bunting", "", 1], ["pot", "bottle", 3]]
	P.append([Vector3(0, 0, 135), 22.0, junk + [["chime", "bell", 1]]])
	P.append([Vector3(-28, 0, 125), 14.0, junk])
	P.append([Vector3(28, 0, 128), 14.0, junk])
	P.append([Vector3(0, 0, 112), 12.0, junk])
	# Market Terrace and the Bazaar: awnings, bunting, produce
	var market := [["awning", "", 2], ["chime", "tube", 1], ["bunting", "", 1], ["pot", "pumpkin", 3], ["pot", "bottle", 2], ["pot", "pot", 2]]
	P.append([Vector3(-70, 0, 40), 12.0, market + [["chime", "bell", 1]]])
	P.append([Vector3(-95, 0, 42), 13.0, market])
	P.append([Vector3(-66, 0, 28), 9.0, market])
	P.append([Vector3(-101, 3.6, 21), 8.0, market])
	P.append([Vector3(-86, 4.8, 3), 8.0, market])
	# Roof Gardens: flowerpots and chimes
	var garden := [["pot", "pot", 4], ["chime", "tube", 1], ["bunting", "", 1], ["awning", "", 1]]
	P.append([Vector3(-60, 8.8, -5), 14.0, garden + [["chime", "bell", 1]]])
	P.append([Vector3(-71, 8.8, -43), 12.0, garden])
	P.append([Vector3(-48, 8.8, -22), 11.0, garden])
	P.append([Vector3(-85, 8.8, -25), 11.0, garden])
	# Dock Plaza, Cargo Docks (Pier A) and Container Row
	var r: Rect2 = L.islands.plaza
	var c := r.get_center(); var hx := r.size.x * 0.5; var hz := r.size.y * 0.5
	var rim := [["awning", "", 1], ["chime", "bell", 1], ["bunting", "", 1], ["pot", "pot", 3], ["pot", "pumpkin", 1]]
	P.append([Vector3(c.x - hx * 0.62, 0, c.y + hz * 0.15), 11.0, rim])
	P.append([Vector3(c.x + hx * 0.62, 0, c.y + hz * 0.15), 11.0, rim])
	P.append([Vector3(c.x - hx * 0.5, 0, c.y - hz * 0.6), 10.0, rim])
	P.append([Vector3(c.x + hx * 0.5, 0, c.y - hz * 0.6), 10.0, rim])
	var dock := [["awning", "", 1], ["chime", "bell", 1], ["bunting", "", 1], ["pot", "bottle", 3]]
	var pa: Rect2 = L.islands.pier_a; var pc := pa.get_center()
	P.append([Vector3(pc.x - pa.size.x * 0.25, 0, pc.y - pa.size.y * 0.25), 9.0, dock])
	P.append([Vector3(pc.x + pa.size.x * 0.25, 0, pc.y + pa.size.y * 0.25), 9.0, dock])
	var yr: Rect2 = L.islands.yard_row; var yc := yr.get_center()
	var along_x := yr.size.x >= yr.size.y
	for k in 3:
		var t := (float(k) + 0.5) / 3.0 - 0.5
		P.append([Vector3(yc.x + (t * yr.size.x * 0.85 if along_x else 0.0), 0, yc.y + (0.0 if along_x else t * yr.size.y * 0.85)), 9.0, dock])
	# the turbine piers
	var pier := [["awning", "", 1], ["chime", "bell", 1], ["pot", "bottle", 2]]
	P.append([Vector3(76, 0, 39), 10.0, pier])
	P.append([Vector3(93, 4, -3), 8.0, pier])
	P.append([Vector3(103, 6, -43), 8.0, pier])
	return P
