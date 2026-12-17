extends Node
## post476 (H276; part of post474, `--no-post474` = off): post474 keeps the boom from ending inside a yard magnet post where the
## boom is worked out (camera_rig._boom_polish, at the physics tick), but the lens that is DRAWN is set later: pc127 poses
## the rig every drawn frame, jitter263 blends the arm's and the lens's tick poses between the last two ticks, and the
## SpringArm applies the boom's length on its own tick. In the boss's sweep, with the view swinging ~1 m a frame, the drawn
## lens could land in a post for one frame (cam467's logger, in_post column). So every drawn frame, after all of that
## (process_priority 1600: after pc127 1000 and jitter263 1500, before cam467's logger 2001), the lens's final place is
## tested against every post post474 has out of the cast (each box grown by post474.KEEP, in the post's own live space);
## when it is inside one, the lens is moved back along its boom, toward Vesk, to just before where the boom enters that box.
## Only the drawn pose moves: jitter263 puts the tick pose back before the next tick, and the SpringArm sets it each tick.
const P474 := preload("res://scripts/level/post474/post474.gd")
static var pushed := 0                                # drawn frames pushed out (for the logger)
var rig: Node3D

## camera_rig._ready
static func attach(r: Node3D) -> void:
	if not P474.ON: return
	var n := new(); n.name = "Post476"; n.rig = r
	r.add_child.call_deferred(n)

func _ready() -> void:
	process_priority = 1600

func _process(_dt: float) -> void:
	if P474._act.is_empty() or rig == null: return
	var cam := rig.get("camera") as Camera3D
	var arm := rig.get("arm") as Node3D
	if cam == null or arm == null or not cam.current: return
	var o := arm.global_position
	var lens := cam.global_position
	var len := o.distance_to(lens)
	if len < 0.06: return
	var d := (lens - o) / len
	var f := len
	for e in P474._act:
		if not is_instance_valid(e[0]) or not is_instance_valid(e[3]): continue
		var inv := (e[3] as Node3D).global_transform.affine_inverse()      # its live space (the posts move)
		var b: AABB = (e[2] as AABB).grow(P474.KEEP)
		var lo := inv * o; var le := inv * (o + d * f)
		if b.has_point(lo) or not b.has_point(le): continue
		var h = b.intersects_segment(lo, le)
		var t := lo.distance_to(h as Vector3) if h != null else 0.0
		f = minf(f, maxf(t - 0.02, 0.05))
	if f < len:
		cam.global_position = o + d * f
		pushed += 1
		P474.why = "final"
