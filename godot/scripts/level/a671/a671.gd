extends Node
## a671 (2026-12-22; `--no-a671` = off): standing on a prop sounds like the prop, not like the area's floor.
## The floors themselves are right (26,000 spots on every island, `--a671-probe`). What Vesk can climb on was not: most props have a bare
## collider, so step204 knew no look for it, or took one from a stranger next to it, and the area's own floor answered. The same steel
## barrel was wood on the docks, gravel in the junkyard and stone on the plaza; a cargo container's roof on the docks was wood.
## Once the level stands (the Spread pass moves whole areas after the build) this lists the boxes of the prop kinds below, a slice a frame
## behind the title or the loading screen, by the model's name. surf221.surface_at() asks prop_at() first. No new sounds, no per-frame work.
const S := preload("res://scripts/level/step204/step204.gd")
const FR := preload("res://scripts/level/flake265/flake265.gd")
static var ON := not OS.get_cmdline_user_args().has("--no-a671")
const I1046 := preload("res://scripts/level/i1046/i1046.gd")
const CELL := 8.0
const SLICE_US := 4000       # of looking through the level, a frame
const LOW := 0.25           # nothing lower than this over a prop's foot counts as standing on it

## model or node name -> footstep set
const KINDS := {
	# steel: containers, drums, tanks, machines, vehicles, painted steel crates, sheet roofs
	"container": "metal", "Chaos_docks_container": "metal", "cargo_container": "metal", "barrels": "metal", "barrel": "metal", "fuel_tanks": "metal",
	"pipes": "metal", "generator": "metal", "water_tower": "metal", "vent_stack": "metal", "smelter": "metal", "forklift": "metal", "dock_bot": "metal",
	"dock_crane": "metal", "jib_crane": "metal", "floodlight": "metal", "bollard": "metal", "hazard_barrier": "metal", "skycar": "metal", "crate_small": "metal",
	"crate_large": "metal", "Chaos_tram_car": "metal", "Chaos_luggage_cart": "metal", "shack": "metal", "greenhouse": "metal", "Scrap_bale": "metal",
	"Scrap_block": "metal", "Scrap_drum": "metal", "mk_cargo_trike": "metal", "mk_hover_barrow": "metal", "control_hut": "metal",
	# timber
	"crates": "wood", "cable_spool": "wood", "workbench": "wood", "porch_chair": "wood", "bench": "wood", "spice_stall": "wood",
	"mk_stall_fruit": "wood", "mk_stall_cloth": "wood", "mk_stall_pots": "wood", "mk_stall_spice": "wood", "mk_handcart": "wood",
	"mk_barrels": "wood", "mk_produce_table": "wood", "mk_crate_wall": "wood", "dk_fish_stall": "wood", "dk_crates_b": "wood",
}
static var _cells := {}      # Vector2i (8 m) -> [[AABB, set]]
static var _level_id := 0
static var count := 0
static func ready_for(L: Node) -> bool: return not ON or (L != null and L.get_instance_id() == _level_id)

func _ready() -> void:
	name = "A671"
	_cells = {}; count = 0; _level_id = 0
	if ON: _index()

func _index() -> void:
	for i in 12:
		if not await FR.frame(self): return
	var L: Node = Game.level
	if L == null: return
	S.styles()
	var t0 := Time.get_ticks_usec()
	for gi in L.find_children("*", "GeometryInstance3D", true, false):
		if Time.get_ticks_usec() - t0 > SLICE_US:
			if not await preload("res://scripts/level/o870/o870.gd").frame(self): return
			t0 = Time.get_ticks_usec()
		if not is_instance_valid(gi): continue       # (merged or taken away since the list was made)
		var set := kind_of(gi, L)
		if set == "": continue
		var gx := (gi as Node3D).global_transform
		if gi is MeshInstance3D and (gi as MeshInstance3D).mesh: _add(gx * (gi as MeshInstance3D).mesh.get_aabb(), set)
		elif gi is MultiMeshInstance3D and gi.has_meta("xforms") and (gi as MultiMeshInstance3D).multimesh and (gi as MultiMeshInstance3D).multimesh.mesh:
			var box := (gi as MultiMeshInstance3D).multimesh.mesh.get_aabb()
			for xf: Transform3D in gi.get_meta("xforms"): _add(gx * xf * box, set)
	_level_id = L.get_instance_id()

## the set of the prop kind a mesh belongs to, by its own or a parent's name; "" = no prop we name
static func kind_of(gi: Node, L: Node) -> String:
	if not (gi is MeshInstance3D or gi is MultiMeshInstance3D): return ""
	var n := gi
	for i in 5:
		if n == null or n == L: break
		var nm := String(n.name)
		if not nm.begins_with("@"):
			nm = nm.rstrip("0123456789").trim_suffix("_body").trim_prefix("Mesh_").trim_prefix("Market_bazaar_").trim_prefix("Market_terrace_").trim_prefix("Docks_").trim_suffix("_")
			if KINDS.has(nm): return I1046.step(nm, KINDS[nm])      # i1046: loot crates are boards
		n = n.get_parent()
	# the market kit's own timber (counters, shelves) and raised tiled steps: its pieces carry a look but no name
	if gi is MultiMeshInstance3D and gi.get_parent() and String(gi.get_parent().name) == "MarketTerrace":
		var m := S._mat(gi)
		if m == null and (gi as MultiMeshInstance3D).multimesh and (gi as MultiMeshInstance3D).multimesh.mesh and (gi as MultiMeshInstance3D).multimesh.mesh.get_surface_count() > 0:
			m = (gi as MultiMeshInstance3D).multimesh.mesh.surface_get_material(0)
		if m:
			var k := S._key(m)
			if k in ["tex:wood", "ground:terracotta", "ground:sandstone"]: return S.EXPECT[k]
	return ""

static func _add(b: AABB, set: String) -> void:
	if b.size.y < LOW + 0.05 or b.size.x > 30.0 or b.size.z > 30.0 or b.size.x * b.size.z < 0.12: return
	count += 1
	for x in range(floori(b.position.x / CELL), floori(b.end.x / CELL) + 1):
		for z in range(floori(b.position.z / CELL), floori(b.end.z / CELL) + 1):
			(_cells.get_or_add(Vector2i(x, z), []) as Array).append([b, set])

## the set of the prop whose top (or a step of it) is at `p`, or "". Smallest gap to the prop's top wins, then the smaller prop.
static func prop_at(p: Vector3) -> String:
	if not ON or Game.level == null or Game.level.get_instance_id() != _level_id: return ""
	var best := ""; var bs := INF
	for e in _cells.get(Vector2i(floori(p.x / CELL), floori(p.z / CELL)), []):
		var b: AABB = e[0]
		if p.x < b.position.x or p.x > b.end.x or p.z < b.position.z or p.z > b.end.z: continue
		if p.y < b.position.y + LOW or p.y > b.end.y + 0.25: continue
		var s := absf(b.end.y - p.y) * 4.0 + b.get_volume() * 0.1
		if s < bs: bs = s; best = e[1]
	return best
