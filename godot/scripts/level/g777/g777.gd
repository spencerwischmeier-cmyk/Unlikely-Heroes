extends Node
## g777 (off unless `--g777`; PC only): five kinds of prop keep their detail as far out as they should.
## The engine picks a group's far version by the node's scale and never looks at the copies' own (measured for o740, o740_check.gd). A rock
## of 1 m drawn 4 m wide is thinned out at a quarter of the right distance, so the step can be 4 pixels off instead of 1. Setting each
## node's lod_bias to its largest copy puts that right. All groups of the level would cost about 310k triangles a view, so this takes the
## worst five only. Done once, after o740 has cut the wide groups up. `--g777-log` prints what it took.
const Device := preload("res://scripts/device.gd")
static var ON := OS.get_cmdline_user_args().has("--g777")
## [name for the log, the path below the level (match), material name (match)]
const KINDS := [
	["spikes under the decks", "Below84/UnderSpikes*", "*"],
	["rocks under the terrace", "Spread_west/MarketTerrace/*", "rock*"],
	["plates in the junkyard", "Spread_junk/Scrap_plate*", "*"],
	["bales in the junkyard", "Spread_junk/Scrap_bale*", "*"],
	["pipes at the yard's gate", "Look68/L68_24*", "*"],
]
const WAIT := 44.0            # s, without o740: after lod500 and zone585
var t := 0.0
var done := false
var taken := {}               # node id -> [its kind, lod_bias before, after]
var _todo: Array[int] = []
var _begun := false

static func wanted() -> bool: return ON and not Device.phone()

func _process(dt: float) -> void:
	t += dt
	if Game.level == null or t < WAIT: return
	if not _begun:
		for nm in ["Lod500", "Zone585", "O740"]:
			var n: Node = Game.level.get_node_or_null(nm)
			if n and not n.done and t < 240.0: return
		_begun = true
		for g in Game.level.find_children("*", "MultiMeshInstance3D", true, false): if kind(g) >= 0: _todo.append(g.get_instance_id())
		return
	if _todo.is_empty():
		done = true; set_process(false)
		if OS.get_cmdline_user_args().has("--g777-log"): _log()
		return
	var g := instance_from_id(_todo.pop_back()) as MultiMeshInstance3D      # (one a frame)
	if g == null or not g.is_inside_tree() or g.multimesh == null or g.multimesh.visible_instance_count == 0: return
	var big := largest(g.multimesh)
	if big <= 1.0: return
	taken[g.get_instance_id()] = [kind(g), g.lod_bias, minf(g.lod_bias * big, 128.0)]
	g.lod_bias = taken[g.get_instance_id()][2]

static func kind(g: MultiMeshInstance3D) -> int:
	var p := String(Game.level.get_path_to(g))
	for i in KINDS.size():
		if not p.match(KINDS[i][1]): continue
		if KINDS[i][2] == "*": return i
		var m: Material = g.material_override
		if m == null and g.multimesh and g.multimesh.mesh and g.multimesh.mesh.get_surface_count() > 0: m = g.multimesh.mesh.surface_get_material(0)
		if m and m.resource_name.match(KINDS[i][2]): return i
	return -1

static func largest(mm: MultiMesh) -> float:
	var big := 0.0
	for i in mm.instance_count: var q := mm.get_instance_transform(i).basis.get_scale().abs(); big = maxf(big, maxf(q.x, maxf(q.y, q.z)))
	return big

func _log() -> void:
	for i in KINDS.size():
		var n := 0; var big := 0.0
		for id in taken: if taken[id][0] == i: n += 1; big = maxf(big, taken[id][2] / taken[id][1])
		print("[g777] %s: %d groups, up to %.1f times as far" % [KINDS[i][0], n, big])
