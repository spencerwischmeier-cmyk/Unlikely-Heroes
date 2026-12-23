extends RefCounted
## i831 (level 1, PC tier; `--no-i831` = off, phones: off): a shot at a wall or a prop sounds, sparks and marks like the thing drawn there.
## The old rule took the smallest box round the hit, boxes along the world's axes. The static batcher joins small pieces into meshes
## as wide as an area, whose box holds everything in between, turned pieces have boxes far bigger than themselves, and copies of a
## batch (houses, bales, bricks) were not in the index at all. Now the pieces' own boxes, turned as they stand, are asked: the one
## whose side is nearest the hit answers. They come from i657's index of drawn pieces, which now also keeps thin pieces (rails,
## panes, cladding) and, for a joined mesh, the boxes of what was joined (part()). Where that has no opinion the old rules answer.
## Existing sounds, sparks and marks only; nothing per frame. Report: /mnt/project-files/manager/i831/report.md.
const Device := preload("res://scripts/device.gd")
const REACH := 0.35              # a collider may stand this far off its picture
const NEAR := 0.05               # pieces this much alike in distance: the smaller one answers
const TURNED := 0.08
const PARTS := &"i831_parts"
static var on := not OS.get_cmdline_user_args().has("--no-i831")

static func usable() -> bool: return on and not Device.lite()

## the box of mesh `m` standing at `x`, as the transform of a 1 m cube
static func part(m: Mesh, x: Transform3D) -> Transform3D:
	var b := m.get_aabb()
	return x * Transform3D(Basis.from_scale(b.size.max(Vector3.ONE * 0.01)), b.get_center())

## how far `p` is from the side of that cube, inside or outside; a side that doesn't face the way `n` does counts as TURNED further
static func off(cube: Transform3D, p: Vector3, n := Vector3.ZERO) -> float:
	if absf(cube.basis.determinant()) < 1e-12: return INF
	var q := cube.affine_inverse() * p; var s := cube.basis.get_scale().abs()
	var d := Vector3((absf(q.x) - 0.5) * s.x, (absf(q.y) - 0.5) * s.y, (absf(q.z) - 0.5) * s.z)
	var a := d.max_axis_index(); var o := d.max(Vector3.ZERO).length() if d[a] > 0.0 else -d[a]
	return o if n == Vector3.ZERO or absf(cube.basis[a].dot(n)) > 0.7 * s[a] else o + TURNED

static func within(cube: Transform3D, p: Vector3) -> bool:
	if absf(cube.basis.determinant()) < 1e-12: return false
	var q := (cube.affine_inverse() * p).abs()
	return maxf(q.x, maxf(q.y, q.z)) < 0.5

## what a shot at `p` hit, as weapon_feel names it; "" = no clear picture there
static func at(col: Object, p: Vector3, n: Vector3) -> String:
	const I657 := preload("res://scripts/level/i657/i657.gd")
	if not usable() or I657.inst == null or not I657.inst.ready_: return ""
	var u: Dictionary = I657.inst.drawn.struck(p, n)
	if u.is_empty(): return ""
	var names: Dictionary = I657.inst.drawn.names
	if u.surf >= 0:      # i879: a model of several materials, and the surface at the hit is known
		var id: int = u.k * 32 + u.surf + (1 << 40)
		if not names.has(id): names[id] = word(u.node, u.mesh, u.surf, u.box)
		if names[id] != "": return names[id]
	if not names.has(u.k): names[u.k] = name_of(u.node, u.mesh, u.kind, u.box)
	var s: String = names[u.k]
	if u.kind == "" and s != "glass":      # known by its colours only: the thing's own name knows better
		var own := preload("res://scripts/level/impactfx336/impactfx336.gd").surface(col)
		if own != "": return own
	return s

## i657_kind's word -> weapon_feel's
const SHOT := { concrete = "stone", tile = "stone", stone = "stone", sand = "stone", metal = "metal", wood = "wood", grass = "foliage", cloth = "cloth",
	sack = "cloth", rubber = "rubber", scrap = "scrap", gravel = "gravel" }

## i879: what weapon_feel calls surface `s` of a model; "" = no opinion
static func word(gi: GeometryInstance3D, m: Mesh, s: int, box: AABB) -> String:
	const KIND := preload("res://scripts/level/i657/i657_kind.gd")
	var mt: Material = (gi as MeshInstance3D).get_active_material(s) if gi is MeshInstance3D else m.surface_get_material(s)
	var k := KIND.of(gi, m, mt, box.size.y)
	return "glass" if k == "glass" else String(SHOT.get(k, ""))

static func name_of(n: Node, m: Mesh, kind: String, box: AABB) -> String:
	const HS := preload("res://scripts/level/hitsurf381/hitsurf381.gd")
	var mi := n as MeshInstance3D
	const I1000 := preload("res://scripts/level/i1000/i1000.gd")
	if mi != null and mi.mesh == m and I1000.usable() and I1000.steel(mi, kind, box): return SHOT[kind]
	if mi != null and mi.mesh == m and HS.flags_of(mi, box) & HS.GLASS: return "glass"
	if SHOT.has(kind): return SHOT[kind]
	return HS.class_of(mi) if mi != null else ""
