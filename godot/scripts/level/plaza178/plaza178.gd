extends Node
## plaza178 (2026-12-09, Spencer's live playtest of the dock plaza and market); `--no-plaza178` leaves it all out (areas/plaza.gd, terrace/tkit.gd,
## systems/gizmart.gd, systems/dodger_ping.gd and systems/side_jobs.gd carry their own small, flag-gated pieces):
##   - "the tiny trees and patches of grass can go": plaza.gd no longer builds the potted bonsai trees or the Pigeon Park lawn patch; here the
##     ground scatter's weed tufts inside the plaza and the Market Terrace are shrunk away.
##   - "a lot of clutter in the dock plaza": once calm172 has thinned the litter along the route, the rest of the plaza's loose litter (luggage,
##     cones, rubble, knock-over cans) is thinned by about half again (the same instances, hash-picked), so the bare cobbles show.
##   - shop roofs in the market: terrace/tkit.gd stall awnings now have a collider.
##   - the Pigeon Park sign, the bank's "sprockets" sign: moved in plaza.gd.
##   - Gizmart on Dodger Ping and the pop-up gallery: see systems/gizmart.gd, dodger_ping.gd, side_jobs.gd.
## `--plaza178-log` prints counts.
const PLAZA := Rect2(-23.0, 13.0, 46.0, 36.0)
const MARKET := Rect2(-112.0, 5.0, 88.0, 65.0)
const LOOSE := ["suitcase_teal", "suitcase_coral", "suitcase_mustard", "duffel", "rubble", "cone"]
var _L: Node3D
var _f := 0
var _log := OS.get_cmdline_user_args().has("--plaza178-log")

func _ready() -> void:
	_L = get_parent()

func _physics_process(_dt: float) -> void:
	_f += 1
	if _f % 30 != 0: return
	var cal := _L.get_node_or_null("Calm172")
	var ready_ := _f >= 3200 or (cal != null and bool(cal.get("_done")) and _L.get_node_or_null("Ground") != null)
	if not ready_: return
	set_physics_process(false)
	_tufts()
	_litter(cal)

func _tufts() -> void:
	var g := _L.get_node_or_null("Ground")
	if g == null: return
	var tuft: Mesh = (g.get("_meshes") as Dictionary).get("tuft")
	var n := 0; var seen := 0; var all := 0
	for mmi in g.find_children("*", "MultiMeshInstance3D", true, false):
		var mm := (mmi as MultiMeshInstance3D).multimesh
		all += 1
		if mm == null or mm.mesh != tuft: continue
		seen += 1
		for i in mm.instance_count:
			var xf := mm.get_instance_transform(i)
			var o: Vector3 = (mmi as Node3D).global_transform * xf.origin
			if PLAZA.has_point(Vector2(o.x, o.z)) or MARKET.has_point(Vector2(o.x, o.z)):
				mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), xf.origin)); n += 1
	if _log: print("[plaza178] tufts removed: ", n, " (tuft batches ", seen, " of ", all, " multimeshes under Ground; tuft mesh ", tuft, ")")

func _litter(cal: Node) -> void:
	if cal == null: return
	var n := 0
	const F615 := preload("res://scripts/level/first615/first615.gd")
	const B299 := preload("res://scripts/level/boot299/boot299.gd")
	for k in (B299.kept(_L, "chaos") if F615.ON and B299.ON else _L.find_children("Chaos_*", "MultiMeshInstance3D", true, false)):
		var mmi := k as MultiMeshInstance3D
		if mmi == null: continue
		if not (String(mmi.name).trim_prefix("Chaos_") in LOOSE) or mmi.multimesh == null: continue
		var xfs: Array = mmi.get_meta("xfs", [])
		for i in mini(xfs.size(), mmi.multimesh.instance_count):
			var xf: Transform3D = xfs[i]
			if xf.basis.get_scale().x < 0.01: continue
			var o: Vector3 = mmi.global_transform * xf.origin
			if not PLAZA.has_point(Vector2(o.x, o.z)): continue
			if int(floor(absf(o.x) * 7.3 + absf(o.z) * 3.1)) % 2 == 0: continue
			cal._gone({ mmi = mmi, i = i }); n += 1
	if _log: print("[plaza178] plaza litter thinned: ", n)
