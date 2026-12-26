extends RefCounted
const F1167 := preload("res://scripts/level/f1167/f1167.gd")      # f1167: a piece that is gone counts as null
## post474 (H274, `--no-post474` = off; PC / web like cam473, not the phone): in the Crane Bot fight the yard magnet posts
## (crane_finale.gd MagnetPost: 0.55 x 8.2 m solid poles) no longer fold the boom. With cam473 they were the main cause left
## of a boom under 1 m (cam467's logger, `--cam467-log=<tsv>`, fold column).
##   CAST   a post within 9 m of Vesk is left out of the boom's hard cast and sight lines (boom_ex), so the boom passes it.
##   END    the lens may not END inside a post (its box grown by KEEP, in the post's own space): when it would,
##          the boom stops short of it (boom_free), as it did before, only then.
##   HIDE   while the boom runs through a post (the post is between the lens and Vesk) the post is hidden at once as a cam146
##          block (cam146's _touch, at once: its whole picture, the pole, bands and brace; cam146 lets it back 0.45 s after
##          the view is clear and once the lens is 1.3 m from it), so Vesk is never behind a pole.
## Colliders, physics, bots, damage: untouched.
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-post474") and not Device.phone()
const ARENA := Rect2(-24.0, -156.0, 48.0, 38.0)      # as cam473: the Crane Bot's fight floor grown 2 m
const R := 0.16                                       # camera_rig's hard probe radius
const NEAR := 9.0
const KEEP := R + 0.12                                # the lens's end stays this far off a post (the probe, plus the rig's 0.06 m
                                                      # slack past the stop and the pivot's easing after the cast)
static var _fin_id := 0
static var _scan_f := -9999
static var _posts: Array = []                         # [body, its shape's node, own box] every post of the finale kit (they can move)
static var _act: Array = []                           # [body, world -> own space this frame, own box, shape node]: the posts left out of the cast
static var why := ""                                  # this frame's own stop, for cam467's logger: "", post

## camera_rig._boom_polish, one line after cam473's
static func boom_ex(rig: Node3D, ex: Array[RID]) -> Array[RID]:
	_act.clear()
	if not ON: return ex
	var pl := Game.player as Node3D
	if pl == null: return ex
	var p := pl.global_position
	if not ARENA.has_point(Vector2(p.x, p.z)): return ex
	var fin: Node = rig.get_tree().root.get_node_or_null("Main/CraneFinale")
	if fin == null: return ex
	var fr := Engine.get_process_frames()
	if fin.get_instance_id() != _fin_id or fr - _scan_f >= 120:      # (the kit adds its pieces as the fight goes)
		_fin_id = fin.get_instance_id(); _scan_f = fr; _posts.clear()
		for n in fin.find_children("*", "StaticBody3D", true, false):
			var sb := n as StaticBody3D
			if sb.collision_layer & 1 == 0: continue
			for ow in sb.get_shape_owners():
				var so = sb.shape_owner_get_owner(ow)
				if sb.is_shape_owner_disabled(ow) or not (so is Node3D) or sb.shape_owner_get_shape_count(ow) == 0: continue
				var bs := sb.shape_owner_get_shape(ow, 0) as BoxShape3D
				if bs == null or bs.size.y < 4.0 or maxf(bs.size.x, bs.size.z) > 1.0: continue      # tall thin poles only
				_posts.append([sb, so, AABB(-bs.size * 0.5, bs.size)])
	var out: Array[RID] = ex
	var copied := false
	for e in _posts:
		var sb := F1167.here(e[0]) as StaticBody3D
		if not is_instance_valid(sb) or not sb.is_inside_tree(): continue
		if Vector2(sb.global_position.x - p.x, sb.global_position.z - p.z).length() > NEAR: continue
		if not copied: out = ex.duplicate(); copied = true
		if not is_instance_valid(e[1]): continue
		out.append(sb.get_rid())
		_act.append([sb, (e[1] as Node3D).global_transform.affine_inverse(), e[2], e[1]])
	return out

## camera_rig._boom_polish, one line after cam473's boom_free: the lens never ends inside a post; a post the boom runs
## through is hidden
static func boom_free(rig: Node3D, from: Vector3, dir: Vector3, free_len: float) -> float:
	why = ""
	if _act.is_empty(): return free_len
	var f := free_len
	for e in _act:
		var inv: Transform3D = e[1]
		var b: AABB = (e[2] as AABB).grow(KEEP)
		var lo := inv * from; var le := inv * (from + dir * f)
		if b.has_point(lo): continue              # (the pivot in a post: nothing sensible to stop at)
		if b.has_point(le):
			var h = b.intersects_segment(lo, le)
			var t := lo.distance_to(h as Vector3) if h != null else 0.0
			var f2 := maxf(t - 0.1, 0.05)
			if f2 < f: f = f2; why = "post"
	# the posts the boom still runs through (between the lens and Vesk's head): hidden at once, as a cam146 block
	var c146: Node = null
	for e in _act:
		var inv: Transform3D = e[1]
		var lo := inv * from; var le := inv * (from + dir * f)
		if (e[2] as AABB).grow(0.05).intersects_segment(lo, le) == null: continue
		if c146 == null:
			var L = Game.level
			c146 = L.get_node_or_null("Cam146") if L != null else null
			if c146 == null or not c146.is_processing(): return f
		var sb := e[0] as StaticBody3D
		c146.call("_touch", sb.get_rid(), true, sb)
	return f
