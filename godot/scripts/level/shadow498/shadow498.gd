extends Node
## shadow498: pieces standing on the floor that threw no shadow, on the PC (Forward+; phones and browsers unchanged). `--no-shadow498`
## turns it off, `--shadow498-log` prints what changed, `--shadow498-force` runs it on gl_compatibility for stills.
## shadow253's probe left MultiMeshes out, and img495 covered the env361-477 kit only. Read one by one (shadow498_probe.gd), the older
## batches still stood unshadowed on lit floors: every railing, post and parapet along the walked routes, the garden shrubs up to 1.2 m and its tree crowns,
## market poles and stools, bollards, yard barriers. Their batches cast now, picked by what is in them:
##   at least half of the batch's pieces are HIGH m tall, big enough to see (WIDE), and stand within GAP m of a floor (a ray each,
##   at most RAYS a batch); lit and opaque. Flowers, pennants, posters, signs and grass stay as they are.
## Only the cast flag changes, a frame after the build: before the batcher and pop222 (whose shadows-only twins then follow it).
const Device := preload("res://scripts/device.gd")
const ROOTS := ["RoutesLook", "Spread_west/RoofGardens", "Spread_west/MarketTerrace", "TerraceLook", "Look46", "Look52", "Look64", "Look68", "DocksLook", "YardLook"]
const SKIP := ["flowers", "pennant", "poster", "petal", "sign", "GardenGrass", "glow"]
const HIGH := 0.4
const WIDE := 0.09
const GAP := 0.4
const CROWN := 1.4               # a leaf clump this wide is a tree's crown: it casts from any height
const RAYS := 24
static var _a := OS.get_cmdline_user_args()
var stats := { batches = 0, pieces = 0, tris = 0, us = 0 }
var changed: Array = []          # the nodes, for the A/B stills

static func wanted() -> bool:
	if _a.has("--no-shadow498"): return false
	if _a.has("--shadow498-force"): return true
	return Device.tier() == "pc" and not Device.lite() and RenderingServer.get_current_rendering_method() == "forward_plus"

func _ready() -> void:
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	if not is_inside_tree(): return
	var t0 := Time.get_ticks_usec()
	for r in ROOTS:
		var root := get_parent().get_node_or_null(r)
		if root == null: continue
		for g in root.find_children("*", "MultiMeshInstance3D", true, false): _look(g)
	stats.us = Time.get_ticks_usec() - t0
	if _a.has("--shadow498-log"):
		print("[shadow498] %s" % stats)
		for g in changed: print("[shadow498]   %s x%d" % [g.get_path(), g.multimesh.instance_count])

func _look(g: MultiMeshInstance3D) -> void:
	if g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or g.multimesh == null or g.multimesh.mesh == null or not g.is_visible_in_tree(): return
	for s in SKIP: if String(g.name).containsn(s): return
	if not _solid(g): return
	var mm := g.multimesh; var n := mm.instance_count
	if n == 0: return
	var ab := mm.mesh.get_aabb()
	var sp := g.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.new(); q.collision_mask = 1
	var step := maxi(1, n / RAYS); var seen := 0; var ok := 0
	var crown := String(g.get_parent().name) == "LeafClumps"
	for i in range(0, n, step):
		seen += 1
		var b: AABB = g.global_transform * mm.get_instance_transform(i) * ab
		var s := [b.size.x, b.size.y, b.size.z]; s.sort()
		if b.size.y < HIGH or s[1] < WIDE: continue
		if crown and s[1] >= CROWN: ok += 1; continue
		var c := b.get_center()
		q.from = Vector3(c.x, b.position.y + 0.3, c.z); q.to = q.from - Vector3(0, 0.3 + GAP, 0)
		if not sp.intersect_ray(q).is_empty(): ok += 1
	if ok * 2 < seen: return
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	changed.append(g); stats.batches += 1; stats.pieces += n
	for i in mm.mesh.get_surface_count(): stats.tris += n * (mm.mesh.surface_get_array_index_len(i) if mm.mesh is ArrayMesh and mm.mesh.surface_get_array_index_len(i) > 0 else 36) / 3

static func _solid(g: MultiMeshInstance3D) -> bool:
	var ms: Array = [g.material_override] if g.material_override else range(g.multimesh.mesh.get_surface_count()).map(func(i): return g.multimesh.mesh.surface_get_material(i))
	for m in ms:
		if m is BaseMaterial3D:
			if not m.transparency in [BaseMaterial3D.TRANSPARENCY_DISABLED, BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR] or m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED: return false
		elif m is ShaderMaterial and m.shader:
			var c: String = m.shader.code
			if c.contains("unshaded") or c.contains("ALPHA") and not c.contains("ALPHA_SCISSOR"): return false
	return true
