extends RefCounted
## i786 (level 1, PC tier; `--no-i786` = off, phones: off): awnings, stall roofs and tarps sound like cloth under Vesk's feet. They
## had no footstep set of their own, so a bare collider under an awning rang as metal and a market stall's roof as its timber.
## The takes are s496's cloth sounds (the parasols' and kites'), cut to start on time and to a step's length: step_cloth_1..3.
## A solid can also name its own set (meta `step_set`): the loft's updraft fan is an iron grate, and answered as the wood deck it stands on;
## the junkyard's tarped heaps are cloth.
## Asked by surf221.surface_at() for whatever is not a floor, before a671's props. Nothing per frame. Check: `--i695-probe --i786-ab`.
const Device := preload("res://scripts/device.gd")
const I657 := preload("res://scripts/level/i657/i657.gd")
const D := preload("res://scripts/level/i657/i657_drawn.gd")
static var on := not OS.get_cmdline_user_args().has("--no-i786")
const FILES := ["step_cloth_1", "step_cloth_2", "step_cloth_3"]
## file -> dB: the takes at one level to the ear (A-weighted), beside the wood set's
const TRIM := {"step_cloth_2": 0.8, "step_cloth_3": 2.6}
const META := &"step_set"
const THIN := 0.8           # m: a sloped strip of awning is no taller than this; a whole stall is, and its counter is not its roof
const SAG := 0.15           # m: how far an awning's cloth hangs over its collider

static func usable() -> bool: return on and not Device.lite()

## snd.gd _ready, before the groups are built
static func files(streams: Dictionary) -> void:
	if not usable():
		for n in FILES: streams.erase(n)

static func file_db(c: String) -> float: return float(TRIM.get(c, 0.0))

## the set at `p` on collider `col`: "cloth", what the solid says it is, or "" (no opinion)
static func set_at(p: Vector3, col: Object) -> String:
	if not usable(): return ""
	if col.has_meta(META): return String(col.get_meta(META))
	if I657.inst == null or not I657.inst.ready_: return ""
	var d: D = I657.inst.drawn
	var b := d.boxed(p)
	if not b.is_empty():
		if b.kind == "cloth" and (b.flat or d.boxes[b.k].size.y < THIN) or String(b.node.name).contains("tarp_pile"): return "cloth"
		if b.flat and d.boxes[b.k].size.y < THIN: return ""
	return "cloth" if _hung(d, p) else ""

## a strip of awning just over `p`: its collider lies a little under it, so boxed() finds only what is behind
static func _hung(d: D, p: Vector3) -> bool:
	for k: int in d.grid.get(Vector2i(floori(p.x / D.CELL), floori(p.z / D.CELL)), []):
		var bx := d.boxes[k]
		if bx.size.y >= THIN or p.y < bx.position.y - SAG or p.y > bx.end.y + 0.05: continue
		if p.x < bx.position.x or p.x > bx.end.x or p.z < bx.position.z or p.z > bx.end.z: continue
		var gi := instance_from_id(d.ids[k]) as GeometryInstance3D
		if gi == null or not gi.is_inside_tree(): continue
		var m: Mesh = (gi as MeshInstance3D).mesh if gi is MeshInstance3D else (gi as MultiMeshInstance3D).multimesh.mesh
		if m != null and D.KIND.of(gi, m, D.material(gi, m, 0), bx.size.y) == "cloth": return true
	return false
