extends RefCounted
## swing496 (`--no-swing496` = off): swing follow-ups after swing495 (H304b). Report: /mnt/project-files/manager/swing496/report.md
##
## 1. funnel(): a railing's end beside the gap a swing lands through is round, for the flight just off a hook.
##    Measured (swing380 probe, docks single rep2, traced every 4 ticks): one swing off Pier C hook 6, 12 deg off line, comes in
##    at 13 m/s toward the Balloon Barge's east entry gap (z -38..-33) but 0.6 m south of it, into the end of the 2 m railing piece
##    beside the gap (w_routes.gd _fence, top y 4.1) with his feet 0.1 m under its top. The railing's box end is square: it stops
##    his flat speed dead (0 m/s in one tick) and he slides down the outside of the barge into the water. Hopping it does not
##    work: rails31 stands an always-up guard on that railing (top bar to 3 m up, Vesk-only), which is right for keeping him ON
##    the barge, so it must stay. A clean 0.6 m miss of a 5 m wide gap is the kind of hit a rounded post end deflects.
##    Rule (player.gd, 1 line after move_and_slide, next to snag320): within hook81's release window (1.2 s after letting go of a
##    hook or a rail), off the floor, when a head-on wall hit stopped him (>= 4 m/s into it), and the same body, moved at most
##    MAX_SHIFT sideways, would pass on clear (his own capsule and collision layers, guards included) and come down on a floor
##    beyond: he is moved that far sideways (the drawn body eases over it via vis_off, as the swing carry does) and keeps the
##    flat velocity he had before the hit. No speed is added: he goes on as if the post's corner were round. Every other wall
##    hit is unchanged, and the guard keeps him on the barge as before.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-swing496")
static var LOG: bool = OS.get_cmdline_user_args().has("--hook81-log") or OS.get_cmdline_user_args().has("--swing496-log")
const MAX_SHIFT := 1.0    # m sideways: a 0.6 m post radius plus his 0.38 m body
const STEP := 0.1
const AHEAD := 1.4        # m he must be able to go on clear past the railing's line
const MIN_IN := 4.0       # m/s into the wall before the hit
static var _q: PhysicsShapeQueryParameters3D = null

static func funnel(p, hv_before: Vector3, was_grounded: bool) -> void:
	if not ON or was_grounded or p.grounded or not p.is_on_wall() or not preload("res://scripts/hook81.gd").live(p): return
	if hv_before.length() < MIN_IN: return
	var n: Vector3 = p.get_wall_normal(); n.y = 0.0
	if n.length() < 0.5: return
	n = n.normalized()
	var dir := hv_before.normalized()
	if n.dot(dir) > -0.7: return   # a glancing hit: snag320 glides him along it already
	var hv_now := Vector3(p.velocity.x, 0, p.velocity.z)
	if hv_now.dot(dir) > hv_before.length() * 0.5: return   # not stopped
	var shape: Shape3D = null; var sxf := Transform3D()
	for c in p.get_children():
		if c is CollisionShape3D and not (c as CollisionShape3D).disabled: shape = (c as CollisionShape3D).shape; sxf = (c as CollisionShape3D).transform; break
	if shape == null: return
	if _q == null: _q = PhysicsShapeQueryParameters3D.new()
	_q.shape = shape; _q.collision_mask = p.collision_mask; _q.exclude = [p.get_rid()]; _q.margin = 0.02
	var ss: PhysicsDirectSpaceState3D = p.get_world_3d().direct_space_state
	var side := dir.cross(Vector3.UP).normalized()
	var pos: Vector3 = p.global_position
	var k := 1
	while k * STEP <= MAX_SHIFT + 0.001:
		for sg: float in [1.0, -1.0]:
			var off := side * (sg * k * STEP)
			_q.transform = Transform3D(Basis(), pos + off) * sxf; _q.motion = Vector3.ZERO
			if not ss.intersect_shape(_q, 1).is_empty(): continue   # (that spot is inside something)
			_q.motion = dir * AHEAD
			var r := ss.cast_motion(_q)
			if r.size() < 2 or r[0] < 1.0: continue
			# a floor beyond, at most 2.5 m under his feet and not over them (he comes down on the deck past the railing)
			var e: Vector3 = pos + off + dir * AHEAD
			var fq := PhysicsRayQueryParameters3D.create(e + Vector3(0, 0.6, 0), e - Vector3(0, 2.5, 0)); fq.collision_mask = 1; fq.exclude = [p.get_rid()]
			var fh := ss.intersect_ray(fq)
			if fh.is_empty() or (fh.normal as Vector3).y < 0.75: continue
			p.global_position = pos + off
			if not p._no_snap_smooth: p.vis_off = ((p.vis_off as Vector3) - off).limit_length(1.6)
			p.velocity.x = hv_before.x; p.velocity.z = hv_before.z
			if LOG: print("[swing496] funnel: %.1f m sideways past a railing end at %s, keeps %.1f m/s" % [k * STEP * sg, pos.snapped(Vector3.ONE * 0.01), hv_before.length()])
			return
		k += 1
