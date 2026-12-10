extends Node
## vis189: visual pass 2 fixes (Spencer approved 2026-12-10). `--no-vis189` skips all of it (areas/zzz..._vis189.gd);
## `--no-vis189-<banners|cover|lantern|turbine>` skip one; `--vis189-log` prints what was changed.
##   banners: the blank cloth banners on two posts (react44's "banner" swing props: terrace upper tier, junkyard, market,
##            Pier B ...) are taken out, like chunka did on Pier A and Pier C. Steel sheets and signs stay.
##   cover:   the shootable Hazard_cover stacks (junkyard, yard) were flat-coloured boxes: now carry the paint texture
##            (same boxes, same colours, same colliders, so the fights are unchanged).
##   lantern: the work lantern hanging from the junkyard porch beam over the SPACE JUMP sign moves 1.7 m along the beam
##            (the sign stays where it is).
const M := preload("res://scripts/mats.gd")
var L: Node3D
const FIXED := Vector3(77.1, 0.0, 35.2)   # turbine 1's new spot, ~6 m from its switch, off the boarding steps
var _log := OS.get_cmdline_user_args().has("--vis189-log")

func _ready() -> void:
	_run.call_deferred()

func _off(k: String) -> bool:
	return OS.get_cmdline_user_args().has("--no-vis189-" + k)

func _p(s: String) -> void:
	if _log: print("[vis189] ", s)

func _run() -> void:
	while Game.level == null or Game.player == null: await get_tree().process_frame
	for i in 5: await get_tree().process_frame
	if not _off("lantern"): _lantern()
	if not _off("turbine"): _turbine()
	if not _off("sign"): _sign_backs()
	if not _off("awning"): _awnings()
	if not _off("banners"): _banners()
	if not _off("cover"): _cover()

# ------------------------------------------------------------ view 15: the back of a sign mount and the awning cloth
## the two sign mounts on the terrace route (label text and placement untouched): their flat near-black mount panel gets a
## weathered, textured steel finish (own material per surface; the shared mesh is not edited)
func _sign_backs() -> void:
	var n := 0
	var cache := {}
	for mi in L.find_children("Dress", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.get_parent() == null or m.get_parent().name != "Mount" or m.mesh == null: continue
		var g := m.global_position
		if g.x < -82.0 or g.x > -62.0 or g.z < 44.0 or g.z > 50.0: continue
		for i in m.mesh.get_surface_count():
			var sm := m.mesh.surface_get_material(i) as StandardMaterial3D
			if sm == null or sm.albedo_color.get_luminance() > 0.2: continue
			if not cache.has("a"): cache["a"] = M.surface("paint", Color(0.34, 0.27, 0.22), 0.55, 0.65, 0.5)
			m.set_surface_override_material(i, cache["a"]); n += 1
	# the board itself seen from behind (a flat dark-brown slab in shade): a grained wood finish with a faint warm glow so the back reads as wood
	var wood: Material = null
	for mi in L.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.get_parent() == null or m.get_parent().name != "SignBoard" or not (m.mesh is BoxMesh): continue
		var bs := (m.mesh as BoxMesh).size
		if bs.y < 0.4 or bs.x < 2.0: continue
		var g := m.global_position
		if g.x < -82.0 or g.x > -62.0 or g.z < 44.0 or g.z > 50.0: continue
		if wood == null:
			var w := M.wood(Color(0.55, 0.4, 0.27)) as StandardMaterial3D
			w.emission_enabled = true; w.emission = Color(0.3, 0.2, 0.12); w.emission_energy_multiplier = 0.6
			wood = w
		m.material_override = wood; n += 1
	_p("sign mount surfaces refinished %d" % n)

## the market awning stripes that read as one big white slab from close up: the cream stripe becomes a warm woven cloth
func _awnings() -> void:
	var mat: Material = null
	var n := 0
	for node in L.find_children("*", "MultiMeshInstance3D", true, false):
		var mmi := node as MultiMeshInstance3D
		var mm := mmi.multimesh
		if mm == null or not (mm.mesh is BoxMesh): continue
		var sm := mmi.material_override as StandardMaterial3D
		if sm == null: sm = mm.mesh.surface_get_material(0) as StandardMaterial3D
		if sm == null or sm.albedo_color.get_luminance() < 0.75: continue
		var awning := false
		for i in mini(mm.instance_count, 40):
			var b := mm.get_instance_transform(i).basis
			if absf(b.z.length() - 2.5) < 0.05 and absf(b.y.length() - 0.05) < 0.02: awning = true; break
		if not awning: continue
		if mat == null: mat = M.cloth(Color(0.93, 0.76, 0.5))
		mmi.material_override = mat; n += 1
	_p("awning cream stripes recoloured %d" % n)

# ------------------------------------------------------------ blank banners on posts
func _banners() -> void:
	var systems: Array = []
	for n in ["React44", "React71"]:
		var r: Node = L.get_node_or_null(n)
		if r != null and "items" in r: systems.append(r)
	var t := 0
	while t < 1200:
		var ready := true
		for r in systems: if not r.stats.ready: ready = false
		if ready: break
		await get_tree().physics_frame; t += 1
	var n := 0
	for r in systems:
		for it in (r.items as Array).duplicate():
			if it.get("sub", "") != "banner" or not is_instance_valid(it.node): continue
			var root: Node3D = (it.node as Node3D).get_parent()
			for arr in [r.items, r.near, r.active, r.resting]: (arr as Array).erase(it)
			_p("banner at %s (%s)" % [root.global_position.snapped(Vector3(.1, .1, .1)), r.name])
			root.queue_free(); n += 1
	_p("banners removed %d" % n)

# ------------------------------------------------------------ shootable cover stacks: textured
func _cover() -> void:
	var cache := {}
	var n := 0
	for h in Game.main.find_children("Hazard_cover*", "Node3D", true, false):
		for c in h.get_children():
			var mi := c as MeshInstance3D
			if mi == null: continue
			var sm := mi.material_override as StandardMaterial3D
			if sm == null or sm.albedo_texture != null: continue
			var key := sm.albedo_color.to_html()
			if not cache.has(key): cache[key] = M.surface("paint", sm.albedo_color, 0.35, 0.75, 0.5)
			mi.material_override = cache[key]; n += 1
	_p("cover pieces textured %d" % n)

# ------------------------------------------------------------ the junkyard work lantern in front of the SPACE JUMP sign
func _lantern() -> void:
	var n := 0
	for node in L.find_children("*", "Node3D", true, false):
		var nd := node as Node3D
		if nd is MeshInstance3D or nd.get_child_count() != 4: continue
		var g := nd.global_position
		if absf(g.x - 2.9) < 0.05 and absf(g.z - 135.8) < 0.05 and g.y > 3.0 and g.y < 4.6:
			nd.global_position.x = 1.2; n += 1
			_p("lantern moved from x 2.9 to 1.2")
	_p("lanterns moved %d" % n)

# ------------------------------------------------------------ the wind turbine in front of the Off-world Boarding steps
func _turbine() -> void:
	var sign_pos := Vector3.INF
	for l in L.find_children("*", "Label3D", true, false):
		if (l as Label3D).text.to_upper().contains("OFF-WORLD") and not (l.get_parent() is Label3D): sign_pos = (l as Label3D).global_position; break
	if sign_pos == Vector3.INF: return
	var tb: Node3D = null
	var best := 14.0
	for n in L.find_children("wind_turbine*", "Node3D", true, false):
		var d := Vector2((n as Node3D).global_position.x - sign_pos.x, (n as Node3D).global_position.z - sign_pos.z).length()
		if d < best: best = d; tb = n
	if tb == null: _p("no turbine near the boarding sign"); return
	var t0 := tb.global_position
	var away := Vector3(t0.x - sign_pos.x, 0, t0.z - sign_pos.z).normalized()
	var ss := L.get_world_3d().direct_space_state
	var own: Array = []
	for c in tb.find_children("*", "CollisionObject3D", true, false): own.append((c as CollisionObject3D).get_rid())
	# fixed spot (world), found by the search below on the first run and kept: the floor check is only a safety net
	if _spot_ok(ss, FIXED, t0.y, own):
		tb.global_position = Vector3(FIXED.x, t0.y, FIXED.z)
		_p("turbine moved from %s to the fixed spot %s" % [t0.snapped(Vector3(.1, .1, .1)), FIXED]); return
	for k in [4.0, 5.0, 6.0, 7.5, 9.0]:
		for ang in [0.0, 0.5, -0.5, 1.0, -1.0]:
			var p: Vector3 = t0 + away.rotated(Vector3.UP, ang) * k
			if _spot_ok(ss, p, t0.y, own):
				tb.global_position = Vector3(p.x, t0.y, p.z)
				_p("turbine moved from %s to %s (sign at %s)" % [t0.snapped(Vector3(.1, .1, .1)), p.snapped(Vector3(.1, .1, .1)), sign_pos.snapped(Vector3(.1, .1, .1))])
				return
	_p("no free spot for the turbine, left")

## floor under every corner of a 1.8 m footprint at the turbine's height, and nothing solid in a 2.4 x 6 x 2.4 m box
func _spot_ok(ss: PhysicsDirectSpaceState3D, p: Vector3, y: float, own: Array) -> bool:
	for o in [Vector2.ZERO, Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var q := PhysicsRayQueryParameters3D.create(Vector3(p.x + o.x, y + 1.0, p.z + o.y), Vector3(p.x + o.x, y - 1.0, p.z + o.y))
		q.exclude = own
		var h := ss.intersect_ray(q)
		if h.is_empty() or absf(h.position.y - y) > 0.25 or h.normal.y < 0.9: return false
	var sh := BoxShape3D.new(); sh.size = Vector3(2.6, 6.0, 2.6)
	var qp := PhysicsShapeQueryParameters3D.new(); qp.shape = sh; qp.collision_mask = 0xFFFFFFFF; qp.exclude = own
	qp.transform = Transform3D(Basis(), Vector3(p.x, y + 0.3 + 3.0, p.z))
	return ss.intersect_shape(qp, 1).is_empty()
