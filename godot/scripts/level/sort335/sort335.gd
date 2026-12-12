extends RefCounted
## sort335 (`--no-sort335` = off): see-through things draw in the right order. Census and still tools: sort335_census.gd,
## sort335_view.gd. What was wrong and what is done (existing material settings only: render priority and sorting offsets):
##  - zfight240's DECALS pass gives every see-through PlaneMesh / QuadMesh its own render priority below 0, so floor decals laid over
##    each other keep one order. But a render priority is global: a surface at -100 draws before EVERY priority-0 see-through
##    surface, whatever the distance. The pass also took free-standing pieces that are not decals: the wayfinding cues' glow
##    cards (zz_wayfind.gd, 1.8-3.2 m), so smoke, mist or another glow BEHIND one drew over it.
##    Now (`decal()`) only a piece lying on a surface counts as a decal: flat ones (floor decals: facing up within ~25 deg), or
##    upright ones with a collider within 0.12 m of their plane (wall decals). Free-standing cards keep the priority they were
##    made with and sort by distance like everything else.
##  - Sign pieces are NOT touched (signs, Label3D and the zz_signs files belong to the sign owner): sign_dress.gd lamp/halo cards
##    and the zz_signs155 Depot prompt plates keep zfight240's rule. They have the same problem; left for the sign owner.
## Deliberate overlays are left alone: foes21's attack glint and combat24's stun stars (no depth test, priority 2: meant to read
## through anything), the sky / far layers / sea (negative on purpose: they are behind everything).
static var ON: bool = not OS.get_cmdline_user_args().has("--no-sort335")
static var stats := { kept = 0, freed = 0, signs = 0 }

## zfight240._decals: is this flat see-through piece a decal lying on a surface?
static var _free := {}      # instance id -> true: already found free-standing (zfight240 re-runs its pass for late decals)
static func decal(g: GeometryInstance3D, mats: Array) -> bool:
	if not ON: return true
	if _free.has(g.get_instance_id()): return false
	var r := _decal(g, mats)
	if not r:
		_free[g.get_instance_id()] = true; stats.freed += 1
		if _free.size() > 4096: _free.clear()
	return r

static func _decal(g: GeometryInstance3D, mats: Array) -> bool:
	if _sign(g): stats.signs += 1; return true      # sign pieces are the sign owner's: zfight240's rule as before
	for m in mats:
		if m is BaseMaterial3D and (m as BaseMaterial3D).billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED: return false
	var mesh: Mesh = (g as MeshInstance3D).mesh if g is MeshInstance3D else ((g as MultiMeshInstance3D).multimesh.mesh if g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh else null)
	var pm := mesh as PlaneMesh
	if pm == null: return true
	var n: Vector3 = [g.global_basis.x, g.global_basis.y, g.global_basis.z][pm.orientation]
	n = n.normalized()
	if absf(n.y) > 0.9: stats.kept += 1; return true
	if g is MultiMeshInstance3D: stats.kept += 1; return true      # (instances lie wherever: keep the old rule)
	var c := (g.global_transform * g.get_aabb()).get_center()
	var q := PhysicsRayQueryParameters3D.create(c + n * 0.12, c - n * 0.12)
	q.hit_from_inside = true
	if not g.get_world_3d().direct_space_state.intersect_ray(q).is_empty(): stats.kept += 1; return true
	return false

## built by the sign scripts (sign_dress.gd, zz_signs*.gd): every such piece hangs under the sign's Label3D
static func _sign(g: Node) -> bool:
	var p := g.get_parent()
	for _i in 4:
		if p == null: return false
		if p is Label3D or String(p.name) == "SignDress": return true
		p = p.get_parent()
	return false
