extends Node
## vis190: visual pass 2, items G and K. `--no-vis190` = off (the late area file skips this node).
##   G  cargo   the plain painted cubes that hang on hooks from the Container Row chain conveyor (yard_life.gd add_chain),
##              and the flat red load under the Row's gantry bridge, are re-skinned with the docks container model (the same
##              ribbed doors/logos as the stacked containers), tinted with the colour each already had. The chain crates become
##              small 1.8 x 1.1 x 1.0 containers. Visual only: none of them has a collider or is used by a fight (the boss's
##              falling crates are separate, spawned in yard_life._step_drops, and are left alone).
##   K  spikes  the island underside spikes (below84 UnderSpikes, sky171 rock look) are thinned by about half with random jitter,
##              the rock cones (sky171 swaps) by a third, and any spike or cone lying under a walkway slab (so the player looking
##              down from a walkway sees open sky) is hidden. Instances are zero-scaled / hidden, nothing is added.
##              `--no-vis190-cargo` / `--no-vis190-spikes` turn one part off. Phone: same, nothing extra.
const DocksDressing := preload("res://scripts/level/docks_dressing.gd")

var L
var stats := { crates = 0, load = 0, spikes = 0, cones = 0, under = 0 }
var _log := OS.get_cmdline_user_args().has("--vis190-log")

func build(level) -> void:
	L = level
	var args := OS.get_cmdline_user_args()
	if not args.has("--no-vis190-cargo"): _cargo()
	if not args.has("--no-vis190-spikes"):
		while Game.level == null or Game.player == null:
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		for i in 12:   # after chunka's pass (it hides the bits poking through decks)
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
		_spikes()
	print("[vis190] ", stats)

# ------------------------------------------------------------------ G: cargo
func _cargo() -> void:
	if not ResourceLoader.exists("res://models/docks/container.glb"): return
	for mi in L.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var bm := m.mesh as BoxMesh
		if bm == null: continue
		var s := bm.size
		var col := Color(0.78, 0.2, 0.16)
		if m.material_override is StandardMaterial3D: col = (m.material_override as StandardMaterial3D).albedo_color
		if _near(s, Vector3(1.2, 1.1, 1.2)) and m.get_parent() != null and m.get_parent().get_parent() != null and _is_chain_hook(m.get_parent()):
			var nb := BoxMesh.new(); nb.size = Vector3(1.8, 1.1, 1.0); m.mesh = nb
			DocksDressing.skin_box(m, "container", col)
			stats.crates += 1
		elif _near(s, Vector3(5.0, 2.2, 2.4)) and m.global_position.z < -60.0 and m.global_position.y > 2.0:
			DocksDressing.skin_box(m, "container", col)    # the Row bridge's load keeps its red
			stats.load += 1

static func _near(a: Vector3, b: Vector3) -> bool:
	return a.distance_to(b) < 0.02

## a chain-conveyor hook node: a cable, a dark bar and the crate, hung from the Life node's `chains`
func _is_chain_hook(n: Node) -> bool:
	var p := n.get_parent()
	if p == null: return false
	var ch = p.get("chains")
	if ch == null: return false
	for c in ch:
		if n in c.hooks: return true
	return false

# ------------------------------------------------------------------ K: spikes
const A498 := preload("res://scripts/level/arena498/arena498.gd")
func _spikes() -> void:
	var keels: bool = preload("res://scripts/device.gd").tier() == "pc" and not OS.get_cmdline_user_args().has("--no-under500") and OS.get_cmdline_user_args().has("--under500-keels")  # held for Spencer's look: off unless --under500-keels
	var walks := _walkways()
	var rng := RandomNumberGenerator.new(); rng.seed = 190190
	var B: Node = L.get_node_or_null("Below84")
	if B != null:
		var mmi := B.get_node_or_null("UnderSpikes") as MultiMeshInstance3D
		if mmi != null and mmi.multimesh != null: _thin_mm(mmi, walks, rng, 0.52, "spikes")
	# vfix495: the spikes above moved, so the draws they use up changed. Carry on from where they used to end, so the same cones stay hidden
	if preload("res://scripts/level/vfix495/vfix495.gd").on("order"): rng.state = 1170496324630416458
	# sky171's rock cones are single meshes: hide those under a walkway, and thin the rest by jitter
	for mi in L.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or not (m.material_override is ShaderMaterial): continue
		if (m.material_override as ShaderMaterial).shader == null or not String((m.material_override as ShaderMaterial).shader.resource_path).ends_with("sky171_rock.gdshader"): continue
		var p := m.global_position
		var ab: AABB = m.global_transform * m.get_aabb()
		# under500: this also hid the whole rock keel of nearly every main island (a walkway joins each of them), which left
		# bare slabs with their engine floating alone below. Only the small cones were meant to go
		if ab.size.y > 8.0 and keels: continue
		if _under_walk(ab, walks):
			m.visible = false; stats.under += 1; continue
		if ab.size.y > 8.0: continue                      # the big island keels stay; only the small ones thin out
		if rng.randf() < 0.34 and not A498.stands(L, ab): m.visible = false; stats.cones += 1      # arena498: not the dish's stand

func _thin_mm(mmi: MultiMeshInstance3D, walks: Array, rng: RandomNumberGenerator, drop: float, kind: String) -> void:
	var mm := mmi.multimesh
	var ab: AABB = preload("res://scripts/level/dangle687/dangle687.gd").box(mm.mesh)      # dangle687: the box of the shape it stands in for, so the same ones are hidden
	for i in mm.instance_count:
		var t := mm.get_instance_transform(i)
		var b: AABB = (mmi.global_transform * t) * ab
		if b.size.y < 0.05: continue                     # already hidden (chunka)
		var hide := false
		if _under_walk(b, walks): hide = true; stats.under += 1
		elif rng.randf() < drop: hide = true; stats[kind] += 1
		if hide: mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ZERO), t.origin))

## thin deck slabs (walkway(): 0.6 m boxes) the player walks on: Rect2 in xz plus top y
func _walkways() -> Array:
	var out := []
	var ss: PhysicsDirectSpaceState3D = L.get_world_3d().direct_space_state
	for sb in L.find_children("*", "StaticBody3D", true, false):
		for c in (sb as Node).get_children():
			var cs := c as CollisionShape3D
			if cs == null or not (cs.shape is BoxShape3D): continue
			var sz: Vector3 = (cs.shape as BoxShape3D).size
			if absf(sz.y - 0.6) > 0.02 or sz.x * sz.z > 400.0: continue
			var gt := cs.global_transform
			if absf(gt.basis.y.y) < 0.99: continue
			var cx := gt.origin
			# only spans over open air count: a slab laid on an island has the island under it (and the island's own spikes below that)
			var held := 0
			for o: Vector2 in [Vector2.ZERO, Vector2(-0.4, -0.4), Vector2(0.4, 0.4), Vector2(-0.4, 0.4), Vector2(0.4, -0.4)]:
				var px: float = cx.x + o.x * sz.x * 0.9; var pz: float = cx.z + o.y * sz.z * 0.9
				var q := PhysicsRayQueryParameters3D.create(Vector3(px, cx.y - 0.4, pz), Vector3(px, cx.y - 3.5, pz))
				q.exclude = [(sb as CollisionObject3D).get_rid()]
				if not ss.intersect_ray(q).is_empty(): held += 1
			if held >= 2: continue
			out.append([Rect2(cx.x - sz.x * 0.5, cx.z - sz.z * 0.5, sz.x, sz.z), cx.y + sz.y * 0.5])
	if _log: print("[vis190] walkway slabs ", out.size())
	return out

## a spike/cone is "under" a walkway when its footprint (grown 1.6 m) overlaps a slab that is above its top
func _under_walk(b: AABB, walks: Array) -> bool:
	var fp := Rect2(b.position.x, b.position.z, b.size.x, b.size.z).grow(1.6)
	for w in walks:
		if w[1] > b.end.y - 0.5 and w[1] < b.end.y + 30.0 and fp.intersects(w[0]): return true
	return false
