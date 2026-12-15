extends RefCounted
## arena406 (`--no-arena406` = off): fight arenas read clearly at a glance. Logger: arena406_log.gd.
## Measured over the 9 level 1 fight floors (junkyard, plaza, docks, terrace, gardens, mast, yard gate, Container Row,
## Crane Yard), 2 runs each:
##  - first bots: every bot of a fight's opening wave was on screen with a clear line from the lens within 2 s of the first
##    spawn (most within 0.1 s; the mast's second pair once 1.3 s). arrive384's drops already announce them. Nothing to fix.
##  - cover that lies: big things drawn on fight floors that look like cover but have no collider, so Vesk and every shot pass
##    straight through them: the vending machines (react44, a 1.9 m steel box), the docks fish stall (2.3 x 3.2 m), the yard
##    gate's hazard barriers, and the panic clutter's luggage carts and flattened stall wrecks (1.4 m / 5 m wide).
## Fixes (no difficulty change: enemy counts, health, damage and timing untouched):
##   SOLID   vending machines, the fish stall and the gate barriers get a box collider the size of what is drawn (layer 1:
##           shots, Vesk and bots stop at them, like every other solid prop). They still react to hits (react44 answers
##           a hit by distance, not by body).
##   TIDY    luggage carts and stall wrecks standing on a fight floor are taken off it (their MultiMesh instance is hidden;
##           liberation.gd still stands the wrecks up / tidies luggage after the area is freed, from the same list).
##           Suitcases and duffels stay: knee-high clutter that doesn't read as cover.
## Not changed: reactive lamps/bells/shrubs (they sway when touched, by design), the Container Row / gate forklift
## (a moving life70 worker), the junkyard scrap heaps (the heap collider is simpler than its drawn top, by design: snag320).
static var ON: bool = not OS.get_cmdline_user_args().has("--no-arena406")
const FIGHTS := ["junkyard", "plaza", "docks", "terrace", "gardens", "mast", "yard_gate", "yard_row", "yard"]
const TIDY := ["Chaos_luggage_cart", "Chaos_stall_wreck"]
static var stats := { solid = 0, tidied = 0, skipped = 0 }

static func _floors(L) -> Array:
	var out: Array = []
	var zones: Array = L.get("zones") if L.get("zones") is Array else []
	for z in zones:
		if FIGHTS.has(String(z.id)): out.append({ r = (z.rect as Rect2).grow(1.0), y = float(z.get("y", 0.0)) })
	return out

static func _on_floor(fl: Array, p: Vector3) -> bool:
	for f in fl:
		if (f.r as Rect2).has_point(Vector2(p.x, p.z)) and p.y > float(f.y) - 1.0 and p.y < float(f.y) + 3.0: return true
	return false

## TIDY: a few frames after the level is built (the panic clutter is flushed by then), before the batcher looks
static func tidy(L) -> void:
	if not ON: return
	for i in 3:
		await L.get_tree().process_frame
		if not is_instance_valid(L): return
	var fl := _floors(L)
	for mmi in L.get_tree().root.find_children("Chaos_*", "MultiMeshInstance3D", true, false):
		if not TIDY.has(String(mmi.name)) or (mmi as MultiMeshInstance3D).multimesh == null: continue
		var mm := (mmi as MultiMeshInstance3D).multimesh
		var xfs: Array = mmi.get_meta("xfs", [])
		for i in mini(xfs.size(), mm.instance_count):
			var xf: Transform3D = (mmi as Node3D).global_transform * (xfs[i] as Transform3D)
			if not _on_floor(fl, xf.origin): continue
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), (xfs[i] as Transform3D).origin + Vector3(0, -50, 0)))
			stats.tidied += 1

## SOLID: once the props are built (react44 builds its props a moment after the level)
static func solid(L) -> void:
	if not ON: return
	var tree: SceneTree = L.get_tree()
	for i in 90:
		await tree.physics_frame
		if not is_instance_valid(L): return
	if not is_instance_valid(L): return
	var fl := _floors(L)
	var swings := _swings(L)
	# vending machines: react44's "Swing" pivot holding a 1.85 m box (roots are named React_vending, or @Node3D@ when the name clashed)
	for piv in L.get_tree().root.find_children("Swing", "Node3D", true, false):
		var root := (piv as Node).get_parent() as Node3D
		if root == null: continue
		if _in_swing(swings, root.global_position): stats.skipped += 1; continue   # beta 57: the plaza machine stood in the vault door's swing
		for mi in (piv as Node).get_children():
			if mi is MeshInstance3D and (mi as MeshInstance3D).mesh and (mi as MeshInstance3D).mesh.get_aabb().size.y > 1.6:
				_box(root, Vector3(0.95, 1.85, 0.62), Vector3(0, 0.95, 0)); break
	for n in L.get_tree().root.find_children("*hazard_barrier*", "Node3D", true, false):
		if _on_floor(fl, (n as Node3D).global_position): _fit(n as Node3D)
	for mmi in L.find_children("*fish_stall*", "MultiMeshInstance3D", true, false):
		var mm := (mmi as MultiMeshInstance3D).multimesh
		if mm == null or mm.mesh == null: continue
		var xfs: Array = mmi.get_meta("xfs", [])
		var ab := mm.mesh.get_aabb()
		for i in mm.instance_count:
			var lx: Transform3D = xfs[i] if i < xfs.size() else mm.get_instance_transform(i)
			var xf: Transform3D = (mmi as Node3D).global_transform * lx
			if not _on_floor(fl, xf.origin): continue
			var sb := StaticBody3D.new(); sb.name = "Arena406Solid"; sb.collision_layer = 1; sb.collision_mask = 0
			var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = ab.size * Vector3(0.9, 1.0, 0.9)
			cs.shape = sh; cs.position = ab.get_center(); sb.add_child(cs)
			(mmi as Node).add_child(sb); sb.transform = lx
			stats.solid += 1
	if Array(OS.get_cmdline_user_args()).any(func(x): return x.begins_with("--arena406")): print("[arena406] ", stats)

## gadget-lock door leaves (the bank vault): hinge point + reach. hinge352.swing_to stops a leaf at the first solid in
## its sweep, so a new box there kept the vault door 0.24 rad open (beta pass 57, lock-test). Nothing gets a box there.
static func _swings(L) -> Array:
	var out: Array = []
	for lk in (L.get_meta("gadget_locks", []) if L.has_meta("gadget_locks") else []):
		var door = lk.get("door") if lk is Dictionary else null
		if not (door is Node3D) or not is_instance_valid(door): continue
		var leaf: Node3D = Kit.find_part(door, "door")
		if leaf == null: leaf = door
		var reach := 0.0; var o := leaf.global_position
		for mi in leaf.find_children("*", "MeshInstance3D", true, false) + ([leaf] if leaf is MeshInstance3D else []):
			var m := mi as MeshInstance3D
			if m.mesh == null: continue
			var ab: AABB = m.global_transform * m.mesh.get_aabb()
			for k in 8:
				var c := ab.get_endpoint(k); reach = maxf(reach, Vector2(c.x - o.x, c.z - o.z).length())
		out.append({ o = o, r = reach })
	return out

static func _in_swing(swings: Array, p: Vector3) -> bool:
	for s in swings:
		if Vector2(p.x - s.o.x, p.z - s.o.z).length() < float(s.r) + 0.9: return true   # + the machine's half diagonal
	return false

static func _box(root: Node3D, size: Vector3, at: Vector3) -> void:
	if root.has_node("Arena406Solid"): return
	var sb := StaticBody3D.new(); sb.name = "Arena406Solid"; sb.collision_layer = 1; sb.collision_mask = 0
	var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = size
	cs.shape = sh; cs.position = at; sb.add_child(cs)
	root.add_child(sb)
	stats.solid += 1

## a collider the size of a drawn model (its meshes' box, in its own space)
static func _fit(root: Node3D) -> void:
	if root.has_node("Arena406Solid"): return
	var ab := AABB(); var first := true
	var inv := root.global_transform.affine_inverse()
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null: continue
		var a := inv * m.global_transform * m.mesh.get_aabb()
		ab = a if first else ab.merge(a); first = false
	if first or ab.size.y < 0.3: return
	_box(root, ab.size * Vector3(0.9, 1.0, 0.9), ab.get_center())
