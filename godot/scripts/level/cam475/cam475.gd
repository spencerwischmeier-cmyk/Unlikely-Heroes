extends RefCounted
## cam475 (H275): two cam473 follow-ups.
##   LIVE   (`--no-cam475` = off; not the phone, like cam473) cam473 keeps the finale kit's low solid pieces (the yard magnets'
##          control boxes) in a list it rebuilds every 120 frames, with their world boxes as they were then. The posts and
##          their boxes can move in the fight (post474), so a moved box could be missed (or left out where it no longer is)
##          for up to 2 s. Now each box is read from its shape's live transform every frame (low_box()).
##   CAUSE  (always, only with `--cam467-log=`) what the boom's hard cast stopped on, for cam467's logger fold column: the
##          first collider the probe meets along the boom (stop(): swept again; bodies touched together at that point are
##          each swept alone, the earliest wins). Before, a rest query at the stop point named whatever it found there (a
##          post's control box, which stands right beside the post that was the stop).
const Device := preload("res://scripts/device.gd")
const C444 := preload("res://scripts/level/cam444/cam444.gd")
static var stop_id := 0                              # the stop's instance id (for the logger's path lines)
static var ON: bool = not OS.get_cmdline_user_args().has("--no-cam475") and not Device.phone()

## cam473.boom_ex: a low piece's world box (cached: the box from cam473's last scan)
static func low_box(sb: StaticBody3D, cached: AABB) -> AABB:
	if not ON: return cached
	for ab in C444._shape_boxes(sb): return ab
	return cached

## cam473.boom_free (logger only): what the hard cast, from `from` along `dir`, stopped on ("" nothing): the probe is swept
## again to its first contact, and when it touches more than one body there, each is swept alone and the earliest is named
static func stop(rig: Node3D, from: Vector3, dir: Vector3, free_len: float, r: float) -> String:
	stop_id = 0
	var ss := rig.get_world_3d().direct_space_state
	var ex: Array[RID] = []; ex.assign(rig.get("_ex"))
	var reach := free_len + 0.1 + 0.3
	var q := PhysicsShapeQueryParameters3D.new(); var sp := SphereShape3D.new(); sp.radius = r; q.shape = sp; q.collision_mask = 1
	q.transform = Transform3D(Basis(), from); q.motion = dir * reach; q.exclude = ex
	var cm := ss.cast_motion(q)
	if cm.size() < 2 or cm[1] >= 1.0: return ""
	q.transform = Transform3D(Basis(), from + dir * reach * cm[1]); q.motion = Vector3.ZERO
	var touch := ss.intersect_shape(q, 4)
	var o: Object = null
	if touch.size() == 1: o = touch[0].collider
	elif touch.size() > 1:
		var best := 2.0
		for t in touch:
			var ex2: Array[RID] = ex.duplicate()
			for u in touch: if u.rid != t.rid: ex2.append(u.rid)
			q.transform = Transform3D(Basis(), from); q.motion = dir * reach; q.exclude = ex2
			var c2 := ss.cast_motion(q)
			if c2.size() > 0 and c2[0] < best: best = c2[0]; o = t.collider
	var n := o as Node
	stop_id = n.get_instance_id() if n != null else 0
	return "%s/%s" % [n.get_parent().name, n.name] if n != null and n.get_parent() != null else ""
