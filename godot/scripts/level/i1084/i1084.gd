extends RefCounted
## i1084 (level 1, PC tier; `--no-i1084` = off, and off wherever i831 is): a shot leaves its mark on a wall that only stands near a lamp.
## hitsurf381 leaves glowing things unmarked and asks the smallest box round the hit whether it glows. The static batcher joins an
## area's lamps and light strips into one mesh, whose box covers the walls, crates and bales between them, so 1 in 22 shots at a
## plain thing left no mark. The piece i831 finds at the hit is asked now. Signs and posters are left as they were: never marked.
## Numbers: /mnt/project-files/manager/i1084/report.md.
const I831 := preload("res://scripts/level/i831/i831.gd")
static var on := not OS.get_cmdline_user_args().has("--no-i1084")

## hitsurf381's flags for a hit at `p`, with the glow as the piece drawn there has it
static func flags(old: int, p: Vector3, n: Vector3) -> int:
	const I657 := preload("res://scripts/level/i657/i657.gd")
	const HS := preload("res://scripts/level/hitsurf381/hitsurf381.gd")
	if not on or old & HS.SIGN or not I831.usable() or I657.inst == null or not I657.inst.ready_: return old
	var u: Dictionary = I657.inst.drawn.struck(p, n)
	if u.is_empty(): return old
	var glows := false; var many := (u.mesh as Mesh).get_surface_count()
	for k in many if u.surf < 0 else 1:
		if HS.glow_of(_paint(u.node, u.mesh, k if u.surf < 0 else u.surf)) > 0.3: glows = true
	if glows and u.surf < 0 and many > 1: return old      # which of its materials was hit isn't known
	if glows: return old | HS.GLOW
	if old & HS.GLOW and _by_sign(p, n): return old | HS.SIGN       # the lamp's box hid a sign's
	return old & ~HS.GLOW

static func _by_sign(p: Vector3, n: Vector3) -> bool:
	const HS := preload("res://scripts/level/hitsurf381/hitsurf381.gd")
	for e: Array in HS._grid.get(Vector2i(floori(p.x / HS.CELL), floori(p.z / HS.CELL)), []):
		if int(e[2]) & HS.SIGN and HS.beside(e, p, n): return true
	return false

static func _paint(g: GeometryInstance3D, m: Mesh, k: int) -> Material:
	if g.material_override: return g.material_override
	return (g as MeshInstance3D).get_active_material(k) if g is MeshInstance3D else m.surface_get_material(k)
