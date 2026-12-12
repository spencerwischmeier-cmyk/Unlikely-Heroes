extends RefCounted
## draw309: draw calls and visible objects per frame (`--no-draw309` turns it off).
## The static batcher (systems/zzz_batcher.gd) merged two kinds of still pieces only on phones, though both draw the
## same once merged on any renderer (perf67, verified there):
##   - pieces whose shader works from world position and normal only (kitbash.gdshader: the junkyard's blocks and
##     rope edges, object-space data baked per vertex; worn_surface) - ~1,070 junkyard pieces on PC
##   - still dressing parented under the area "life" nodes whose scripts only move the nodes they hold (gardens,
##     docks, terrace, mast, yard looks; LIFE_OK) - ~900 pieces
## pc_merge() turns both on for the PC build too.
static var ON := not OS.get_cmdline_user_args().has("--no-draw309")

static func pc_merge() -> bool:
	return ON

## Review fix: a merged piece can't be hidden on its own, and cam92 finds a small static body's drawing lazily, at run
## time: the mesh the body hangs under, or among the body's siblings (a parent of 12 or fewer children, pieces within 4 m and under 8 m across). A piece
## only the PC merge would take (`pc_new`: under a life node, or drawn with a world-position shader) that cam92 could
## find for a body that way stays a loose piece, so every camera hide that worked before still does.
static func keep(mi: MeshInstance3D, pc_new: bool) -> bool:
	if not pc_new: return false
	if _aa280_line(mi): return true              # aa280 widens it with distance, one piece at a time
	for ch in mi.get_children():                 # a body hanging under the piece: cam92 hides the piece itself
		if ch is CollisionObject3D: return true
	if mi.get_aabb().size.length() > 8.0: return false
	var c := mi.global_position
	# cam92 looks through each sibling's subtree 3 levels deep: so the piece may sit up to 3 levels under one of the
	# body's siblings
	var a: Node = mi
	for i in 4:
		var p := a.get_parent()
		if p == null or p == Game.level.get_parent(): break
		if p.get_child_count() <= 12:
			for sb in p.get_children():
				if sb != a and sb is CollisionObject3D and (sb as Node3D).global_position.distance_to(c) <= 4.0: return true
		a = p
	return false

## the piece is drawn with a shader material only the PC merge accepts (not a plain StandardMaterial3D)
static func shader_piece(mi: MeshInstance3D) -> bool:
	if mi.mesh == null: return false
	for s in mi.mesh.get_surface_count():
		if not (mi.get_active_material(s) is StandardMaterial3D): return true
	return false

## aa280's thin-piece rule (aa280.gd _take): a primitive box / cylinder / capsule under 15 cm thick and 8x as long
static func _aa280_line(mi: MeshInstance3D) -> bool:
	var mesh := mi.mesh
	if not (mesh is CylinderMesh or mesh is BoxMesh or mesh is CapsuleMesh): return false
	var ab := mesh.get_aabb()
	var gs := mi.global_transform.basis.get_scale()
	var e := [absf(ab.size.x * gs.x), absf(ab.size.y * gs.y), absf(ab.size.z * gs.z)]
	var ax := Vector3(e[0], e[1], e[2]).max_axis_index()
	var thin := 0.0
	for a in 3: if a != ax: thin = maxf(thin, e[a])
	return thin > 0.0 and thin <= 0.15 and e[ax] >= thin * 8.0
