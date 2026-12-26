extends RefCounted
const F1167 := preload("res://scripts/level/f1167/f1167.gd")      # f1167: a piece that is gone counts as null
## cam473 (H273, `--no-cam473` = off; PC / web like cam467, not the phone): in the Crane Bot fight the boom no longer
## folds to under 1 m when Vesk backs against the Crane Bot's base or a magnet crate. Both were kept in the boom's cast
## by cam467 on purpose; measured with cam467's logger (`--cam467-log=<tsv>`) on paired boss fights.
##   CRATES  the magnet crates (magnet_crate.gd, 1.6 m cubes) are left out of the boom's hard cast and sight lines while
##           Vesk is in the arena with the boss there, except the one he stands on. cam146 already hides a crate the lens
##           is in or behind (cam149 made them blocks), and the wide soft probe still sees them, so the lens eases in no
##           closer than 1.5 m instead of folding onto his back. The finale kit's low solid pieces (crane_finale.gd: the
##           yard magnets' 1.25 m control boxes) go the same way.
##   BASE    the boss's 4.2 x 1.6 x 4.4 m base collider (cranebot.gd `body`) is left out of the hard cast too, so a boom
##           rising over it from Vesk's head is no longer stopped where it grazes the top edge. In its place (boom_free()):
##           the lens may not END inside the base box (its own turned box, not the world box round it), and the boss's
##           upper body (every drawn piece of the Crane Bot whose bottom is over 1.2 m: cab, jib, magnet, each as its own
##           turned box) is solid all along the boom, grown by the probe's radius (the cab's own collider stays in the cast).
##           The lens never ends up inside the boss model. A level boom at the deck's height (the lens ~1.6 m up, the
##           deck 1.6-1.65 m) would end in the base, so while it would run through the base the pivot rises (up to
##           0.8 m, eased; lift()) until the boom clears the deck by 0.2 m, and passes over it.
## Colliders, physics, bots, damage: untouched.
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-cam473") and not Device.phone()
const ARENA := Rect2(-24.0, -156.0, 48.0, 38.0)      # the Crane Bot's fight floor (L.islands.arena, z -154 .. -120) grown 2 m
const R := 0.16                                       # camera_rig's hard probe radius
static var _boss: Node3D = null
static var _base_rid := RID()
static var _base_box := AABB()                        # world box (the deck's height, the 6 m test round it)
static var _base_inv := Transform3D()                 # world -> the base box's own space (it turns with the boss)
static var _base_loc := AABB()                        # the base box in its own space
static var _on := false                               # the base is out of the cast this frame
static var _up: Array = []                            # the upper body's pieces [world -> own space, own box grown by R], this frame
static var _up_f := -1
static var LOG: bool = " ".join(OS.get_cmdline_user_args()).contains("--cam467-log=")
static var hit := ""                                  # what the hard cast stopped on (under 1 m), for the logger (cam475)
static var hit_old := ""                              # the same by the rest query at the stop point (before cam475), to compare
static var why := ""                                  # this frame's own stop, for cam467's logger: "", base, upper
static var _geo: Array = []
static var _geo_f := -9999
static var _fin_id := 0
static var _fin_scan := -9999
static var _low: Array = []                           # [body, box] the finale kit's low solid pieces

static func _find_boss(tree: SceneTree) -> Node3D:
	if _boss != null and is_instance_valid(_boss) and _boss.is_inside_tree(): return _boss
	_boss = tree.get_first_node_in_group(&"boss") as Node3D; _geo.clear()
	return _boss

## camera_rig._boom_polish, one line after cam467's
static func boom_ex(rig: Node3D, ex: Array[RID]) -> Array[RID]:
	_on = false
	if not ON: return ex
	var pl := Game.player as Node3D
	if pl == null: return ex
	var p := pl.global_position
	if not ARENA.has_point(Vector2(p.x, p.z)): return ex
	var b := _find_boss(rig.get_tree())
	if b == null or not b.has_method("center"): return ex
	var out: Array[RID] = ex
	var copied := false
	for c in rig.get_tree().get_nodes_in_group(&"magnet_crate"):
		var k := c as CollisionObject3D
		if k == null or not k.is_inside_tree() or k.collision_layer & 1 == 0: continue
		var kp := k.global_position
		if kp.distance_to(p) > 9.0: continue
		if p.y >= kp.y + 1.25 and absf(p.x - kp.x) < 1.1 and absf(p.z - kp.z) < 1.1: continue      # the one he stands on
		if not copied: out = ex.duplicate(); copied = true
		out.append(k.get_rid())
	# the finale kit's low solid pieces (the yard magnets' control boxes, 0.7 x 1.25 x 0.95 m) go the same way
	var fin: Node = rig.get_tree().root.get_node_or_null("Main/CraneFinale")
	if fin != null:
		var fr := Engine.get_process_frames()
		if fin.get_instance_id() != _fin_id or fr - _fin_scan >= 120:      # (the kit adds pieces as the fight goes)
			_fin_id = fin.get_instance_id(); _fin_scan = fr; _low.clear()
			for sb in fin.find_children("*", "StaticBody3D", true, false):
				if (sb as StaticBody3D).collision_layer & 1 == 0: continue
				for ab in preload("res://scripts/level/cam444/cam444.gd")._shape_boxes(sb as StaticBody3D):
					if (ab as AABB).size.y <= 1.6 and maxf((ab as AABB).size.x, (ab as AABB).size.z) <= 2.0: _low.append([sb, ab])
		for e in _low:
			var sb2 := F1167.here(e[0]) as StaticBody3D
			if not is_instance_valid(sb2) or not sb2.is_inside_tree(): continue
			var a2: AABB = preload("res://scripts/level/cam475/cam475.gd").low_box(sb2, e[1])      # cam475: its live box
			if a2.get_center().distance_to(p) > 9.0: continue
			if p.y >= a2.end.y - 0.35 and a2.grow(0.3).has_point(Vector3(p.x, a2.position.y + 0.1, p.z)): continue
			if not copied: out = ex.duplicate(); copied = true
			out.append(sb2.get_rid())
	var body = b.get("body")
	if body is StaticBody3D and (body as StaticBody3D).is_inside_tree() and (body as StaticBody3D).process_mode != Node.PROCESS_MODE_DISABLED:
		var sb := body as StaticBody3D
		var lxf := sb.global_transform
		var loc := AABB(Vector3(-2.1, 0.0, -2.2), Vector3(4.2, 1.6, 4.4))
		for ow in sb.get_shape_owners():
			var so = sb.shape_owner_get_owner(ow)
			if sb.is_shape_owner_disabled(ow) or not (so is Node3D) or sb.shape_owner_get_shape_count(ow) == 0: continue
			var sh := sb.shape_owner_get_shape(ow, 0) as BoxShape3D
			if sh == null: continue
			lxf = (so as Node3D).global_transform; loc = AABB(-sh.size * 0.5, sh.size)
		var box: AABB = lxf * loc
		if box.grow(6.0).has_point(p) and not (p.y >= box.end.y - 0.35 and box.grow(0.3).has_point(Vector3(p.x, box.position.y + 0.1, p.z))):
			if not copied: out = ex.duplicate(); copied = true
			out.append(sb.get_rid())
			_base_rid = sb.get_rid(); _base_box = box; _base_inv = lxf.affine_inverse(); _base_loc = loc; _on = true
	return out

## the hard cast's free length with the base left out: no farther than where the lens would end inside the base box,
## or where the boom meets the upper body
static func boom_free(rig: Node3D, from: Vector3, dir: Vector3, free_len: float) -> float:
	why = ""; hit = ""; hit_old = ""
	if LOG and free_len < 1.0:      # (what the hard cast stopped on, for the logger)
		var q := PhysicsShapeQueryParameters3D.new(); var sp := SphereShape3D.new(); sp.radius = R + 0.02; q.shape = sp
		q.transform = Transform3D(Basis(), from + dir * (free_len + 0.1)); q.exclude = rig.get("_ex"); q.collision_mask = 1
		var ri := rig.get_world_3d().direct_space_state.get_rest_info(q)
		var o := instance_from_id(ri.collider_id) as Node if ri.has("collider_id") else null
		if o: hit_old = "%s/%s" % [o.get_parent().name, o.name]
		hit = preload("res://scripts/level/cam475/cam475.gd").stop(rig, from, dir, free_len, R)      # cam475: the nearest along the boom
	if not _on: return free_len
	var f := free_len
	# the base: the lens may cross it but not end in it (tested in the box's own space: it turns with the boss)
	var gb := _base_loc.grow(R)
	var lo0 := _base_inv * from; var le0 := _base_inv * (from + dir * f)
	if gb.has_point(le0):
		var t_in := _enter(gb, lo0, (le0 - lo0).normalized(), lo0.distance_to(le0))
		f = maxf(t_in - 0.1, 0.05) if t_in >= 0.0 else 0.05
		why = "base"
	# the upper body: solid along the whole boom (each drawn piece as its own box, in its own space: the jib's world box
	# would be a big empty block round a slanted arm)
	var fr := Engine.get_process_frames()
	if fr != _up_f:
		if _geo.is_empty() or fr - _geo_f >= 60:      # (the drawn pieces, looked up again now and then: the model swaps parts as it breaks)
			_geo_f = fr; _geo = _boss.find_children("*", "GeometryInstance3D", true, false)
		_up_f = fr; _up.clear()
		for g in _geo:
			if not is_instance_valid(g): continue
			var gi := g as GeometryInstance3D
			if gi == null or not gi.is_inside_tree() or not gi.is_visible_in_tree() or gi.top_level or gi is GPUParticles3D or gi is CPUParticles3D or gi is Label3D: continue
			var la := gi.get_aabb()
			if la.size.length() < 0.05: continue
			var xf := gi.global_transform
			var ab: AABB = xf * la
			if ab.position.y < _base_box.position.y + 1.2 or ab.size.length() > 30.0: continue
			var sc := xf.basis.get_scale().abs().max(Vector3.ONE * 0.001)
			var gr := Vector3(R / sc.x, R / sc.y, R / sc.z)          # R in the world along each of its own axes (a thin cable stays thin)
			_up.append([xf.affine_inverse(), AABB(la.position - gr, la.size + gr * 2.0)])
	for e in _up:
		var inv: Transform3D = e[0]
		var lo := inv * from; var le := inv * (from + dir * f)
		var lb: AABB = e[1]
		if lb.has_point(lo): continue          # (the pivot in a piece: nothing sensible to stop at)
		var h = lb.intersects_segment(lo, le)
		if h == null: continue
		var frac := lo.distance_to(h as Vector3) / maxf(lo.distance_to(le), 0.0001)
		var f2 := maxf(f * frac - 0.1, 0.05)
		if f2 < f: f = f2; why = "upper"
	return f

## distance along the ray where it enters the box within len (-1: it doesn't, or it starts inside)
static func _enter(b: AABB, o: Vector3, d: Vector3, len: float) -> float:
	if b.has_point(o): return -1.0
	var h = b.intersects_segment(o, o + d * len)
	if h == null: return -1.0
	return o.distance_to(h as Vector3)

## camera_rig, added to the pivot's height (next to cam444's lift): a level boom at the base's deck height can't pass it (the lens would sit in
## the base model), so while the base is out of the cast and the boom would run through it, the pivot rises (up to
## LIFT_MAX, eased) until the lens's line clears the deck by CLEAR: the boom passes over the base instead of folding.
const LIFT_MAX := 0.8
const CLEAR := 0.2
const WANT := 4.3
static var _lift := 0.0
static var _lift_f := -9999
static func lift(rig, dt: float) -> float:
	if not ON: return 0.0
	var now := Time.get_ticks_msec()
	var mine := _lift if now - _lift_f < 150 else 0.0
	var tgt := 0.0
	if _on:
		var from: Vector3 = rig.pitch_node.global_position - Vector3(0, mine, 0)
		var dir: Vector3 = rig.pitch_node.global_basis.z
		var top := _base_box.end.y + R + CLEAR
		var b := _base_loc.grow(R)              # its footprint, in its own space (the boss only turns about y)
		var flat := AABB(Vector3(b.position.x, -1000.0, b.position.z), Vector3(b.size.x, 3000.0, b.size.z))
		var lf := _base_inv * from; var le := _base_inv * (from + dir * WANT)
		var h = flat.intersects_segment(lf, le)
		if h != null:
			var t_in := lf.distance_to(h as Vector3)
			var h2 = flat.intersects_segment(le, lf)
			var t_out := WANT - le.distance_to(h2 as Vector3) if h2 != null else WANT
			for t in [t_in, t_out]:
				tgt = maxf(tgt, top - (from.y + dir.y * float(t)))
			tgt = clampf(tgt, 0.0, LIFT_MAX)
	_lift = lerpf(mine, tgt, 1.0 - exp(-6.0 * dt))
	_lift_f = now
	return _lift
