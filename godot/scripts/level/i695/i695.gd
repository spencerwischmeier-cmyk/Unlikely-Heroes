extends RefCounted
## i695 (level 1, PC tier; `--no-i695` = off, phones: off): footsteps on the spots a671 doesn't name (roof tiles, ledges,
## boats, loose dressing) follow what is DRAWN there. a671 names 40-odd prop kinds and the ground pass the floors; whatever is
## left went by a stranger's look or the area's floor. i657 already keeps the drawn pieces by place for the dust, so it is asked
## for those spots only. No sounds of its own, nothing per frame.
## Hook: surf221.surface_at(), after its lawns, floor slabs and a671's props. Dev: `--i695-probe`.
const I657 := preload("res://scripts/level/i657/i657.gd")
const D := preload("res://scripts/level/i657/i657_drawn.gd")
const KIND := preload("res://scripts/level/i657/i657_kind.gd")
static var on := not OS.get_cmdline_user_args().has("--no-i695")
## what is drawn -> a footstep set that exists. Cloth, sacks, rubber, glass and scrap have none of their own, and garden soil (kept
## as gravel for the dust) is soft, not a crunch: the old rule answers there
const SET := { metal = "metal", tile = "tile", sand = "stone", stone = "stone", concrete = "concrete", wood = "wood", grass = "grass" }

## the set drawn at `p` on collider `col`, or "" (no opinion; i657 off, a phone, or its list not ready yet)
static func set_at(p: Vector3, col: Object) -> String:
	if not on or I657.inst == null: return ""
	var s: String = SET.get(_joined(col), "")
	if s != "" or not I657.inst.ready_: return s
	var b: Dictionary = I657.inst.drawn.boxed(p)
	if b.is_empty(): return ""
	# a joined block of junkyard scrap mixes boards and plates over 20 m: its box can't say he is on the boards
	if b.kind == "wood" and String(b.node.name).begins_with("Batch") and I657.inst.drawn.boxes[b.k].size.y > 0.5: return ""
	return SET.get(b.kind, "")

## a block whose picture was joined into a bigger mesh (the plaza's roofs are one piece, too wide to tell by its box): the
## joiner left on the emptied block which mesh now draws it (meta `drawn_in`: plaza.gd, zzz_batcher.gd)
static func _joined(col: Object) -> String:
	var par := (col as Node).get_parent() if col is Node else null
	if not (par is MeshInstance3D) or (par as MeshInstance3D).mesh != null or not par.has_meta(&"drawn_in"): return ""
	var o := instance_from_id(int(par.get_meta(&"drawn_in"))) as GeometryInstance3D
	if o == null or not o.is_visible_in_tree(): return ""
	var m: Mesh = o.mesh if o is MeshInstance3D else null
	return KIND.of(o, m, D.material(o, m, 0), 1.0) if m != null else ""
