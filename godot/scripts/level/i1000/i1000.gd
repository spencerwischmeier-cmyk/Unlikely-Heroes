extends RefCounted
## i1000 (level 1, PC tier; `--no-i1000` = off, phones: off): the last groups of shots that answered wrong with i831, i879 and i947 in.
## - A poster or a painted patch is a sheet without a sound of its own: it took the shot from the board or the wall it hangs on (skin()).
## - Deep in a hollow model (the tea house) a streak laid over it was the smallest box round the hit, and no one answered (i657_drawn.struck()).
## - A tall thing standing below the clouds (the conservatory's pillar) was too big for that rule by its height alone (roomy()).
## - A model of several materials that i879's table doesn't know (the wrecked trams) gave no answer: now its largest one does (main()).
## - A brass ring round a glass dome is no trim on a floor when a shot meets it from the side (band()).
## - The glass house itself is round: near its corners the box lies far from the glass, so what grows inside answered (round_off()).
## - The vault window's steel wall is called "window": it is painted steel, not glass (steel()).
## Existing sounds, sparks and marks only; nothing per frame. Report: /mnt/project-files/manager/i1000/report.md
const I831 := preload("res://scripts/level/i831/i831.gd")
const I879 := preload("res://scripts/level/i879/i879.gd")
const S204 := preload("res://scripts/level/step204/step204.gd")
const HS := preload("res://scripts/level/hitsurf381/hitsurf381.gd")
static var on := not OS.get_cmdline_user_args().has("--no-i1000")

static func usable() -> bool: return on and I831.usable()

## a flat sheet of no known kind, and no pane: what is behind it answers
static func skin(gi: GeometryInstance3D, m: Mesh, box: AABB, kind: String) -> bool:
	return kind == "" and m is PlaneMesh and not (gi is MeshInstance3D and HS.flags_of(gi, box) & HS.GLASS)

## a model small enough to be asked for a hit deep inside its box
static func roomy(box: AABB) -> bool:
	return (Vector2(box.size.x, box.size.z).length() if usable() else box.size.length()) < I879.ROOM

## a brass ring met from the side, where i657_kind calls it a trim lying on the floor
static func band(gi: GeometryInstance3D, mesh: Mesh, box: AABB, p: Vector3, n: Vector3) -> bool:
	if absf(n.y) > 0.5 or box.size.y >= 0.15 or box.size.y < 0.05 or box.size.x < 1.0 or absf(box.size.x - box.size.z) > 0.05 * box.size.x: return false
	var c := box.get_center()
	if absf(p.y - c.y) > box.size.y * 0.5 + 0.02 or absf(Vector2(p.x - c.x, p.z - c.z).length() - box.size.x * 0.5) > I831.REACH: return false
	var m: Material = gi.material_override if gi.material_override else mesh.surface_get_material(0)
	return m != null and S204._key(m) == "tex:brass"

## how far `p` is from the skin of a big upright drum or dome (a glass house is nowhere near its box in the corners); -1 = it is neither
static func round_off(gi: GeometryInstance3D, m: Mesh, p: Vector3) -> float:
	if not m is CylinderMesh and not m is SphereMesh: return -1.0
	if gi is MultiMeshInstance3D or m.get_aabb().size.x < 2.0 or not gi.global_basis.is_conformal() or gi.global_basis.y.y < 0.99 * gi.global_basis.y.length(): return -1.0
	var q := gi.to_local(p); var k := gi.global_basis.x.length()
	if m is SphereMesh:
		var b := m as SphereMesh
		if absf(b.height - (b.radius if b.is_hemisphere else 2.0 * b.radius)) > 0.01: return -1.0
		return Vector2(absf(q.length() - b.radius), minf(q.y, 0.0) if b.is_hemisphere else 0.0).length() * k
	var c := m as CylinderMesh
	if absf(c.top_radius - c.bottom_radius) > 0.01 or c.cap_top or c.cap_bottom: return -1.0
	return Vector2(absf(Vector2(q.x, q.z).length() - c.top_radius), maxf(absf(q.y) - c.height * 0.5, 0.0)).length() * k

## the surface that makes up most of a model; -1 = none does
static func main(m: Mesh) -> int:
	if not m is ArrayMesh: return -1
	var best := -1; var most := 0; var all := 0
	for s in m.get_surface_count():
		var n := maxi((m as ArrayMesh).surface_get_array_index_len(s), 0)
		all += n
		if n > most: most = n; best = s
	return best if most * 3 > all else -1

## painted steel that only its name calls a window
static func steel(mi: MeshInstance3D, kind: String, box: AABB) -> bool:
	if kind != "metal" or not mi.mesh is BoxMesh or minf(box.size.x, minf(box.size.y, box.size.z)) < 0.2: return false
	var m := mi.get_active_material(0) as BaseMaterial3D
	return m != null and m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and S204._key(m) == "tex:paint"
