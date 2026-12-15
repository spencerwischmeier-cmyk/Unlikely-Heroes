extends Node
## target409 logger (`--target409-log=<file>`, with an --et-bot fight run). Every physics tick in a fight:
##  - the pad aim-assist pick (camera_rig._assist_target, what a pad player would get here) against what was most
##    likely meant, flagged: FAR_OVER_NEAR (a far bot picked over a near one about as close to the crosshair),
##    THREAT_SKIPPED (a fusing roller / charging bot within 5 m in the cone, another picked), BLOCKED_NONE (the best bot
##    by angle is behind a wall so no assist, though another bot in the cone is in clear sight), GUN_BLOCKED (picked bot
##    seen from the lens but the muzzle's line to it is blocked);
##  - every shot (combat.fired grows): what the crosshair ray meets first, what the bolt's straight line from the
##    muzzle meets first, flagged THIN (thin dressing under 0.2 m stopped it with a bot right behind),
##    COVER (crosshair on a bot, the bolt line blocked by scenery first), BREAKABLE (a prop took it with a bot
##    within 1.5 m of the line behind it);
##  - hits: Game.bot_hit events (any damage on a bot) for the paired hit-rate check.
## `--target409-pad` makes the player count as a pad player (aim assist on) so the et-bot's drifting hand gets the pull.
## SUM at the end; per-shot SHOT lines and per-flag lines.
var out := ""
var f: FileAccess
var t := 0.0
var shots_seen := 0
var hits := 0
var hit_dmg := 0.0
var shots := 0
var ticks := 0
var assist_ticks := 0
var flags := {}
var colliders := {}        # THIN/BREAKABLE collider path -> count
var pad := false
var dim_ticks := 0
var last_dim := -9.0
var seen_bolts := {}
var us_pick := 0
var us_cov := 0
var us_n := 0
var _last_flag := {}

static func wanted() -> bool:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--target409-log"): return true
	return false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = 900
	for a in OS.get_cmdline_user_args(): if a.begins_with("--target409-log="): out = a.substr(16)
	if out == "": out = "user://target409.log"
	pad = OS.get_cmdline_user_args().has("--target409-pad")
	f = FileAccess.open(out, FileAccess.WRITE)
	_w("RUN target409=%s pad=%s" % ["off" if OS.get_cmdline_user_args().has("--no-target409") else "on", pad])
	if OS.get_cmdline_user_args().has("--target409-census"): get_tree().create_timer(12.0).timeout.connect(_census)
	Game.bot_hit.connect(func(_b, amt): if float(amt) > 0.0: hits += 1; hit_dmg += float(amt))

func _w(s: String) -> void:
	if f: f.store_line(s); f.flush()

func _flag(k: String, line: String) -> void:
	flags[k] = int(flags.get(k, 0)) + 1
	if t - float(_last_flag.get(k, -9.0)) > 0.25: _w("%s t %.2f %s" % [k, t, line])
	_last_flag[k] = t

func _fired() -> int:
	var n := 0
	for k in Game.combat.fired: n += int(Game.combat.fired[k])
	return n

func _bots() -> Array:
	return get_tree().get_nodes_in_group("bots").filter(func(b): return b is Node3D and not b.get("dead") and b.has_method("center"))

func _clear(sp: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b); q.collision_mask = 1
	return sp.intersect_ray(q).is_empty()

## why a near / threat bot was not the pick: outside the assist cone (by its score), the gun can't reach it, or neither
## (a real pick problem: in the cone, reachable, but another bot scored lower)
func _why(sp: PhysicsDirectSpaceState3D, pl, from: Vector3, c: Dictionary, cone: float) -> String:
	if c.s >= cone: return " OUT_OF_CONE"
	if not _clear(sp, _origin(sp, pl, from, (c.b.center() - from).normalized()), c.b.center()): return " GUN_BLOCKED"
	return " IN_CONE_REACHABLE"

func _threat(b) -> bool:
	return b.get("state") == "fuse" or b.get("state") == "charge" or b.get("committed") == true

func _physics_process(dt: float) -> void:
	t += dt
	var rig = Game.cam
	var pl = Game.player
	if rig == null or pl == null or not is_instance_valid(rig) or not is_instance_valid(pl) or Game.combat == null: return
	if get_tree().paused or Game.input_locked: return
	if pad: pl.using_pad = true
	var bots := _bots()
	var fired := _fired()
	if bots.is_empty(): shots_seen = fired; return
	ticks += 1
	var sp: PhysicsDirectSpaceState3D = pl.get_world_3d().direct_space_state
	var from: Vector3 = rig.camera.global_position
	var fwd: Vector3 = rig.aim_dir()
	var cone := 0.14
	# ---- the assist pick and what was meant
	var pick: Node3D = rig._assist_target(cone, 60.0)
	if pick: assist_ticks += 1
	var t0 := Time.get_ticks_usec()
	if T.on(): T.pick(rig, 0.14, 60.0)
	var t1 := Time.get_ticks_usec()
	T._cov_f = -1
	if T.covered(): dim_ticks += 1; last_dim = t
	var t2 := Time.get_ticks_usec()
	us_pick += t1 - t0; us_cov += t2 - t1; us_n += 1
	var cand := []
	for b in bots:
		var to: Vector3 = b.center() - from
		var d := to.length()
		if d > 60.0 or d < 1.5: continue
		var a: float = fwd.angle_to(to)
		cand.append({ b = b, d = d, a = a, s = a * clampf(d / 12.0, 0.6, 1.0), vis = _clear(sp, from, b.center()) })
	cand.sort_custom(func(x, y): return x.s < y.s)
	if pick:
		var pd: float = (pick.center() - from).length()
		var ps := 0.0
		for c in cand: if c.b == pick: ps = c.s
		for c in cand:
			if c.b == pick or not c.vis: continue
			if c.d < 6.0 and pd > 2.0 * c.d and pd > 9.0 and c.a < cone * 1.6:
				_flag("FAR_OVER_NEAR", "picked %s %.1f m score %.3f, near %s %.1f m %.2f rad score %.3f%s" % [pick.name, pd, ps, c.b.name, c.d, c.a, c.s, _why(sp, pl, from, c, cone)])
				flags["FAR_OVER_NEAR" + _why(sp, pl, from, c, cone).replace(" ", "_")] = int(flags.get("FAR_OVER_NEAR" + _why(sp, pl, from, c, cone).replace(" ", "_"), 0)) + 1
				break
		for c in cand:
			if c.b != pick and c.vis and c.d < 5.0 and _threat(c.b) and c.a < cone * 2.0:
				_flag("THREAT_SKIPPED", "picked %s %.1f m score %.3f, threat %s (%s) %.1f m score %.3f%s" % [pick.name, pd, ps, c.b.name, c.b.get("state"), c.d, c.s, _why(sp, pl, from, c, cone)])
				flags["THREAT_SKIPPED" + _why(sp, pl, from, c, cone).replace(" ", "_")] = int(flags.get("THREAT_SKIPPED" + _why(sp, pl, from, c, cone).replace(" ", "_"), 0)) + 1
				break
		if not _clear(sp, _origin(sp, pl, from, (pick.center() - from).normalized()), pick.center()): _flag("GUN_BLOCKED", "picked %s %.1f m" % [pick.name, pd])
	elif not cand.is_empty() and cand[0].s < cone and not cand[0].vis:
		for c in cand:
			if c.vis and c.s < cone and _clear(sp, _origin(sp, pl, from, (c.b.center() - from).normalized()), c.b.center()):
				_flag("BLOCKED_NONE", "best %s %.1f m hidden, %s %.1f m clear" % [cand[0].b.name, cand[0].d, c.b.name, c.d]); break
	# ---- shots
	if fired > shots_seen:
		shots += fired - shots_seen
		_shot(sp, pl, from, fwd)
	shots_seen = fired

const T := preload("res://scripts/level/target409/target409.gd")
const A297 := preload("res://scripts/level/aim297/aim297.gd")
func _origin(sp: PhysicsDirectSpaceState3D, pl, from: Vector3, dir: Vector3) -> Vector3:
	var mz: Vector3 = pl._muzzle()
	if not A297.ON: return mz
	return A297.resolve(sp, pl.get_rid(), from, dir, mz).origin

func _first(sp: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3, ex: Array) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b); q.collision_mask = 1 | 4; q.exclude = ex
	return sp.intersect_ray(q)

static func _path(n: Object) -> String:
	if not (n is Node): return "?"
	var s := String((n as Node).name)
	var p := (n as Node).get_parent()
	if p: s = String(p.name) + "/" + s
	return s

func _thin(sp: PhysicsDirectSpaceState3D, h: Dictionary, dir: Vector3) -> bool:
	var co = h.collider
	if co is CollisionObject3D:
		var own: int = (co as CollisionObject3D).shape_find_owner(int(h.shape))
		var sh: Shape3D = (co as CollisionObject3D).shape_owner_get_shape(own, 0) if own >= 0 else null
		if sh is BoxShape3D: return (sh as BoxShape3D).size[(sh as BoxShape3D).size.min_axis_index()] < 0.2
		if sh is SphereShape3D or sh is CapsuleShape3D or sh is CylinderShape3D or sh is ConvexPolygonShape3D: return false
	# a back face within 0.2 m behind the hit (backfaces off, so a ray from inside a thick trimesh wall meets nothing)
	var q := PhysicsRayQueryParameters3D.create(h.position + dir * 0.2, h.position + dir * 0.005)
	q.collision_mask = 1; q.hit_back_faces = false; q.hit_from_inside = false
	var r := sp.intersect_ray(q)
	return not r.is_empty() and r.collider == h.collider

func _bot_of(n: Object):
	var tg = Game.combat._target_of(n)
	return tg if tg != null and (tg.is_in_group("bots") or tg.is_in_group("boss")) else null

func _breakable(n: Object) -> bool:
	var tg = Game.combat._target_of(n)
	return tg != null and (tg.is_in_group("crate") or tg.is_in_group("hazard"))

func _shot(sp: PhysicsDirectSpaceState3D, pl, from: Vector3, fwd: Vector3) -> void:
	var ex := [pl.get_rid()]
	var ch := _first(sp, from + fwd * 1.0, from + fwd * 150.0, ex)
	# the bolt itself: the newest projectile's start and velocity (its exact line, spread included)
	var mz: Vector3 = _origin(sp, pl, from, fwd)
	var dir: Vector3 = (pl.aim_point - mz).normalized()
	var bs = Game.combat.bolts
	if bs is Array and not (bs as Array).is_empty():
		var nb: Dictionary = bs[bs.size() - 1]
		if is_instance_valid(nb.get("node")) and nb.has("vel") and (nb.vel as Vector3).length() > 1.0 and not seen_bolts.has(nb.node.get_instance_id()):
			seen_bolts[nb.node.get_instance_id()] = true
			mz = (nb.node as Node3D).global_position; dir = (nb.vel as Vector3).normalized()
	if seen_bolts.size() > 4000: seen_bolts.clear()
	var bh := _first(sp, mz, mz + dir * 80.0, ex)
	var ct = _bot_of(ch.collider) if ch else null
	var bt = _bot_of(bh.collider) if bh else null
	_w("SHOT t %.2f wpn %s cross %s bolt %s" % [t, Game.combat.current, (_path(ch.collider) + (" BOT" if ct else "")) if ch else "-", (_path(bh.collider) + (" BOT" if bt else "")) if bh else "-"])
	if bh and bt == null:
		# what lies behind the blocker along the bolt line
		var past := _first(sp, bh.position + dir * 0.25, bh.position + dir * 60.0, ex + [bh.rid])
		var behind = _bot_of(past.collider) if past else null
		if behind == null:
			for b in _bots():   # a bot within 1.5 m of the line just past the blocker
				var c: Vector3 = b.center()
				var k: float = (c - bh.position).dot(dir)
				if k > 0.0 and k < 12.0 and (bh.position + dir * k).distance_to(c) < 1.5: behind = b; break
		if behind != null:
			var key := _path(bh.collider)
			if _breakable(bh.collider): _flag("BREAKABLE", "%s took it, %s behind" % [key, behind.name]); colliders["B " + key] = int(colliders.get("B " + key, 0)) + 1
			elif _thin(sp, bh, dir): _flag("THIN", "%s at %s took it, %s behind | %s" % [key, (bh.position as Vector3).snapped(Vector3.ONE * 0.1), behind.name, _ident(bh)]); colliders["T " + key] = int(colliders.get("T " + key, 0)) + 1
			if ct != null:
				_flag("COVER", "crosshair on %s, bolt stopped by %s %.1f m from the gun, reticle dimmed in the last 0.15 s %s" % [ct.name, key, mz.distance_to(bh.position), t - last_dim < 0.15])
				if t - last_dim < 0.15: flags["COVER_DIMMED"] = int(flags.get("COVER_DIMMED", 0)) + 1

## what a collider is: its shape and size, its node chain, and the drawn meshes within 0.4 m of the hit point
func _ident(h: Dictionary) -> String:
	var s := ""
	var co = h.collider
	if co is CollisionObject3D:
		var own: int = (co as CollisionObject3D).shape_find_owner(int(h.shape))
		var sh: Shape3D = (co as CollisionObject3D).shape_owner_get_shape(own, 0) if own >= 0 else null
		if sh is BoxShape3D: s += "box %s" % (sh as BoxShape3D).size.snapped(Vector3.ONE * 0.01)
		elif sh: s += sh.get_class()
		s += " layer %d chain %s" % [(co as CollisionObject3D).collision_layer, _chain(co)]
	var p: Vector3 = h.position
	var near := []
	for m in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if not mi.visible or mi.mesh == null: continue
		var bb: AABB = mi.global_transform * mi.get_aabb()
		if bb.grow(0.4).has_point(p): near.append("%s[%s %s]" % [_chain(mi), mi.mesh.resource_name, bb.size.snapped(Vector3.ONE * 0.01)])
		if near.size() >= 4: break
	return s + " meshes " + ", ".join(near)

static func _chain(n: Node) -> String:
	var s := String(n.name)
	var p := n.get_parent()
	for i in 3:
		if p == null: break
		s = String(p.name) + "/" + s; p = p.get_parent()
	return s

## every layer-1 box collider thinner than 0.15 m and longer than 0.4 m (what a bolt could stop on that may look shoot-through)
func _census() -> void:
	var n := 0
	for co in get_tree().root.find_children("*", "CollisionObject3D", true, false):
		var c := co as CollisionObject3D
		if c.collision_layer & 1 == 0: continue
		for own in c.get_shape_owners():
			if c.is_shape_owner_disabled(own): continue
			var sh := c.shape_owner_get_shape(own, 0)
			if not (sh is BoxShape3D): continue
			var sz: Vector3 = (sh as BoxShape3D).size
			var sc: Vector3 = (c.shape_owner_get_owner(own) as Node3D).global_basis.get_scale() if c.shape_owner_get_owner(own) is Node3D else Vector3.ONE
			sz *= sc
			if sz[sz.min_axis_index()] < 0.15 and sz[sz.max_axis_index()] > 0.4:
				var at: Vector3 = (c.shape_owner_get_owner(own) as Node3D).global_position if c.shape_owner_get_owner(own) is Node3D else c.global_position
				n += 1
				_w("CENSUS %s size %s at %s | %s" % [_chain(c), sz.snapped(Vector3.ONE * 0.01), at.snapped(Vector3.ONE * 0.1), _ident({ collider = c, shape = 0, position = at })])
	_w("CENSUS_N %d" % n)
	# drawn thin dressing (by node / mesh / material name): does a layer-1 collider sit inside its box?
	var rx := RegEx.create_from_string("(?i)bunting|flag|pennant|banner|cable|wire|rope|string|garland|glass|chain|net|lamp_line|L47_cables|cloth")
	var sp := (Game.player as Node3D).get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new(); q.collision_mask = 1
	var bx := BoxShape3D.new(); q.shape = bx
	var seen := {}; var drawn := 0; var solid := 0
	for m in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree(): continue
		var nm := String(mi.name) + " " + mi.mesh.resource_name + " " + (mi.material_override.resource_name if mi.material_override else "")
		if mi.mesh.get_surface_count() > 0 and mi.mesh.surface_get_material(0): nm += " " + mi.mesh.surface_get_material(0).resource_name
		if rx.search(nm) == null: continue
		var bb: AABB = mi.global_transform * mi.get_aabb()
		if bb.size.length() > 60.0: continue
		drawn += 1
		bx.size = bb.size.max(Vector3.ONE * 0.05); q.transform = Transform3D(Basis(), bb.get_center())
		var hits := sp.intersect_shape(q, 8)
		var who := []
		for h in hits:
			var c = h.collider
			if c is CollisionObject3D and not (c as Node).is_in_group("bots") and not seen.has(c): who.append(_chain(c))
		if not who.is_empty():
			solid += 1
			_w("DRESS %s [%s] box %s at %s overlaps %s" % [_chain(mi), nm.strip_edges(), bb.size.snapped(Vector3.ONE * 0.01), bb.get_center().snapped(Vector3.ONE * 0.1), ", ".join(who.slice(0, 3))])
	_w("DRESS_N drawn %d with a collider inside its box %d" % [drawn, solid])
	f.flush()

func _exit_tree() -> void:
	var top := colliders.keys(); top.sort_custom(func(a, b): return colliders[a] > colliders[b])
	_w("COST pick %.1f us covered %.1f us per fight tick over %d (pick runs for pad players only)" % [float(us_pick) / maxf(us_n, 1), float(us_cov) / maxf(us_n, 1), us_n])
	_w("PASS skipped-to-a-reachable %d sticky-let-go %d dimmed-ticks %d" % [T.picks, T.lets_go, dim_ticks])
	_w("SUM ticks %d assist %d shots %d hits %d (%.3f per shot) dmg %.0f flags %s" % [ticks, assist_ticks, shots, hits, float(hits) / maxf(shots, 1), hit_dmg, flags])
	for k in top.slice(0, 20): _w("COLLIDER %s %d" % [k, colliders[k]])
