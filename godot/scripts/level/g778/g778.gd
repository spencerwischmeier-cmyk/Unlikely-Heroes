extends Node
## g778 (`--no-g778` leaves it out; PC, Forward+ like pop222): groups that visibly vanished as a whole in the distance. All groups with a draw
## distance (7,894) were drawn in flat colours from 85 places Vesk can be, four ways round, and the pixels each one leaves empty counted. The worst:
##   emblem        the glowing disc behind the Crane Bot arena (40 m across, 5,120 px from the junkyard) stopped at 240 m: no limit now.
##   garden        the grass went at 72 m and the leaf clumps and topiary at 96-112 m, while the lawns, crowns and pots under them stay.
##   yard, routes  the goliath gantry over the lift bridge, the iron and the lacquered railings, the mast pylon's frame.
##   marks         streaks, stripes, logos and stains on walls and floors (two triangles each) went in one frame. o641 left them alone.
## Each draws farther now, and all but the grouped squares (zone585, o740) thin out with the engine's own fade. No material changes, no new draws
## up close. Runs once, after the passes that split groups or give them a fade. `--g778-log` prints what it changed.
const P222 := preload("res://scripts/level/pop222/pop222.gd")
const MAX_WAIT := 240.0      # s
## where, name begins with, the draw distance it had at least and at most (m, as pc126 leaves it), how much farther
const FAR := [
	["YardLook", "Yard_yd_goliath", 150.0, 170.0, 1.85],
	["GardenGrass", "", 60.0, 90.0, 1.6],
	["Spread_west/RoofGardens/LeafClumps", "Clumps_", 100.0, 120.0, 1.6],
	["RoutesLook", "Route_iron_res__models_kit_railing", 140.0, 150.0, 1.6],
	["RoutesLook", "Route_lantern_rt_rail_lacquer", 140.0, 150.0, 1.4],
	["RoutesLook", "Route_lantern_rt_lacquer_post", 140.0, 150.0, 1.4],
	["Spread_mast/MastPylon", "", 140.0, 150.0, 1.6],
	["StaticBatches", "Batch", 140.0, 150.0, 1.6],      # only the ones wider than WIDE
]
const WIDE := 30.0         # m: the mast's steel is one joined piece of 38 m; the other batches stay
const MARKS := ["Look46", "Look52", "Look64", "Look68"]      # every group of flat quads in these
const MARK_K := 1.5

var L: Node
var done := false
var n := {}                  # what was changed, for the log
var _t := 0.0
var _log := OS.get_cmdline_user_args().has("--g778-log")

func _ready() -> void: L = get_parent()

func _process(dt: float) -> void:
	_t += dt
	if _t < 20.0: return
	if _t < MAX_WAIT:
		for k in ["Zone585", "O641", "O740"]:
			var w: Node = L.get_node_or_null(k)
			if w and not w.done: return
	_disc(L.get_node_or_null("Look52/L52_disc") as GeometryInstance3D)
	for e: Array in FAR:
		var root: Node = L.get_node_or_null(e[0])
		if root:
			for g in root.get_children():
				if g is GeometryInstance3D and String(g.name).begins_with(e[1]) and _end(g) >= e[2] and _end(g) <= e[3] and (e[0] != "StaticBatches" or _wide(g)): _out(g, e[4], e[0])
	var top: Node = L.get_node_or_null("TerracePolish/Topiary")
	if top: for g in top.find_children("Leaves*", "GeometryInstance3D", true, false): _out(g, 1.6, "Topiary")
	for k in MARKS:
		var root: Node = L.get_node_or_null(k)
		if root: for g in root.get_children(): if g is MultiMeshInstance3D and _mark(g): _out(g, MARK_K, "marks")
	if _log: print("[g778] ", n)
	done = true; set_process(false)

func _disc(g: GeometryInstance3D) -> void:
	if g == null: return
	g.set_meta(&"g778", [g.visibility_range_end, g.visibility_range_end_margin, g.visibility_range_fade_mode])
	g.visibility_range_end = 0.0; n["disc"] = 1

func _wide(g: GeometryInstance3D) -> bool: return (g.global_transform * g.get_aabb()).get_longest_axis_size() > WIDE and g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _mark(g: MultiMeshInstance3D) -> bool:
	return g.multimesh != null and g.multimesh.mesh is QuadMesh and _end(g) >= 100.0

## the empty stand-in (zone585) that tells the squares of a group when to go
func _past(g: GeometryInstance3D) -> GeometryInstance3D:
	return null if g.visibility_parent.is_empty() else g.get_node_or_null(g.visibility_parent) as GeometryInstance3D

func _end(g: GeometryInstance3D) -> float:
	var p := _past(g)
	return p.visibility_range_begin if p else g.visibility_range_end

func _out(g: GeometryInstance3D, k: float, what: String) -> void:
	if g.has_meta(&"pop222") or g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: return      # its material holds its fade
	var p := _past(g); var end := _end(g)
	if end <= 0.0: return
	if p:      # the squares of one group share it: once
		if not p.has_meta(&"g778"): p.set_meta(&"g778", [end, 0.0, 0]); p.visibility_range_begin = end * k
	else:
		g.set_meta(&"g778", [end, g.visibility_range_end_margin, g.visibility_range_fade_mode])
		g.visibility_range_end = end * k; g.visibility_range_end_margin = maxf(g.visibility_range_end_margin, P222.fade_len(end * k))
		if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: g.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF      # (a fade drops the shadow)
	n[what] = int(n.get(what, 0)) + 1
