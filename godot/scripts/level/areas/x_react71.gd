extends RefCounted
## react71 (second interactive-environment pass): react44's reactive props (scripts/level/react/react44.gd, reused as is)
## in the places react44 left out: the Dock Plaza, the Cargo Docks (Pier A) and Container Row. Stacks of tins and
## buckets that tumble when Vesk dashes or lands, lanterns and a bell that swing and ring when shot, planter shrubs
## and tufts that part as he runs through, puddles that splash under his feet, a vending machine to thump, dented
## sheets. A second React44 system node (own pool, own distance gate, phones get ~45% of the light props; same SFX).
## Props are decoration (no collision, 5 m travel limit, never on a route). Late file: final coordinates are read
## from L.islands. `--no-react71` leaves it out, `--react71-test` runs the headless check (react71_test.gd).

const React := preload("res://scripts/level/react/react44.gd")
const Test := preload("res://scripts/level/react/react71_test.gd")

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-react71")

static func build(L) -> void:
	if not on() or not React.on(): return
	var R: Node3D = React.new()
	R.name = "React71"
	R.rng.seed = 7101
	L.add_child(R)
	for cl in plan(L): R.add_cluster(cl[0], cl[1], cl[2])
	if OS.get_cmdline_user_args().has("--react71-test"):
		var t: Node = Test.new(); t.name = "React71Test"; t.R = R
		L.add_child(t)

static func plan(L) -> Array:
	var P: Array = []
	var dock := [["knock", "can_red", 3], ["knock", "can_blue", 2], ["knock", "bucket_o", 2], ["knock", "crate_g", 2], ["knock", "bottle", 2],
		["knock", "cone", 2], ["puddle", "water", 1], ["lamp", "", 1], ["bend", "tuft", 3]]
	# Dock Plaza: round the rim, clear of the fountain and the stage in the middle
	var r: Rect2 = L.islands.plaza
	var c := r.get_center(); var hx := r.size.x * 0.5; var hz := r.size.y * 0.5
	P.append([Vector3(c.x - hx * 0.62, 0, c.y + hz * 0.15), 9.0, dock + [["bell", "", 1], ["bend", "shrub", 2]]])
	P.append([Vector3(c.x + hx * 0.62, 0, c.y + hz * 0.15), 9.0, dock + [["vend", "", 1]]])
	P.append([Vector3(c.x - hx * 0.5, 0, c.y - hz * 0.6), 8.0, dock + [["banner", "", 1]]])
	P.append([Vector3(c.x + hx * 0.5, 0, c.y - hz * 0.6), 8.0, dock + [["bend", "shrub", 2]]])
	P.append([Vector3(c.x, 0, c.y + hz * 0.7), 9.0, dock])
	# Cargo Docks (Pier A): crates, oil, drums, sheets
	var dk := [["knock", "crate_g", 3], ["knock", "scrap", 2], ["knock", "can_red", 2], ["knock", "bucket", 2], ["knock", "pipe", 1], ["knock", "cone", 2],
		["puddle", "oil", 1], ["puddle", "water", 1], ["drum", "", 1], ["drum", "sheet", 1], ["lamp", "", 1], ["banner", "", 1]]
	if not OS.get_cmdline_user_args().has("--no-docks105"):   # docks105: fewer scraps on the fight deck (the knock-over bits clutter the view)
		dk = [["knock", "crate_g", 1], ["knock", "scrap", 1], ["knock", "can_red", 1], ["knock", "bucket", 1],
			["puddle", "oil", 1], ["puddle", "water", 1], ["drum", "", 1], ["drum", "sheet", 1], ["lamp", "", 1], ["banner", "", 1]]
	var pa: Rect2 = L.islands.pier_a
	var pc := pa.get_center()
	P.append([Vector3(pc.x - pa.size.x * 0.25, 0, pc.y - pa.size.y * 0.25), 7.0, dk + [["bell", "", 1]]])
	P.append([Vector3(pc.x + pa.size.x * 0.25, 0, pc.y + pa.size.y * 0.25), 7.0, dk])
	P.append([Vector3(pc.x - pa.size.x * 0.25, 0, pc.y + pa.size.y * 0.25), 7.0, dk + [["vend", "", 1]]])
	# Container Row: along the long deck, stacked cans and drums by the walls, hanging lamps
	var yr: Rect2 = L.islands.yard_row
	var yc := yr.get_center()
	var along_x := yr.size.x >= yr.size.y
	var row := [["knock", "scrap", 2], ["knock", "can_red", 3], ["knock", "bucket", 2], ["knock", "crate_g", 2], ["knock", "gear", 1],
		["puddle", "oil", 1], ["drum", "", 1], ["drum", "sheet", 1], ["lamp", "", 1]]
	for k in 4:
		var t := (float(k) + 0.5) / 4.0 - 0.5
		var p := Vector3(yc.x + (t * yr.size.x * 0.85 if along_x else 0.0), 0, yc.y + (0.0 if along_x else t * yr.size.y * 0.85))
		P.append([p, 8.0, row + ([["bell", "", 1]] if k == 1 else []) + ([["vend", "", 1]] if k == 2 else [])])
	return P
