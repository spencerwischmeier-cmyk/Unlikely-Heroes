extends Node3D
## idle223: living-world pass for citizens who stand around in calm areas. The panic crowd (crowd.gd) puts people down facing a
## random way when they spawn and when they stop, so many stood looking at a wall or at nothing. Nobody new is added and no
## clip or prop is new: this only picks WHERE an idling crowd person looks, and uses clips the rig already has.
##   when a crowd person starts to stand (state "react", Vesk not near) they look
##     - at a neighbour who is standing or walking by within ~6 m with a clear line (about half the time), and a standing
##       neighbour that is also free turns back to them, one "shout" (talking), the other "look" (listening),
##     - or, when they face a wall or a close obstacle (< 3 m), toward the most open direction near the way they already face
##       (a view along the plaza, a lane, the sea edge), else they keep their heading.
##   Vesk coming within ~9 m is still handled by crowd.gd / life107 / notice195 (they turn to him); once he is out of reach again the
##   person eases back to the look picked here. Idle phases: life107 already starts every idle loop at a random point; here a
##   neighbour pair that still plays the same clip within a few hundredths of a loop gets one of them moved on.
## Cheap: the people list is read 4 times a second, at most 3 ray sets of 12 rays per read (1 on phones), one cached ray query.
## Flags: --no-idle223 (off), --idle223-debug (prints what it did).
const Device := preload("res://scripts/device.gd")
static var F499 := not OS.get_cmdline_user_args().has("--no-flake499")
static func on() -> bool: return not OS.get_cmdline_user_args().has("--no-idle223")

var debug := OS.get_cmdline_user_args().has("--idle223-debug")
var crowd: Node
var scan_t := 1.0
var act: Array = []            # people with a look picked, eased every frame
var ray := PhysicsRayQueryParameters3D.new()
var stats := {picked = 0, faced = 0, open = 0, pairs = 0, desync = 0}
var rays_budget := 0

func _ready() -> void:
	process_priority = 90          # before life107 (100), after the crowd has written this frame's yaw
	ray.collision_mask = 1

func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	var pl: Node3D = Game.player
	if pl == null or not is_instance_valid(pl): return
	var pp := pl.global_position
	scan_t -= dt
	if scan_t <= 0.0:
		scan_t = 0.25
		_scan(pp)
	# ease back to the picked look while Vesk is not near
	var keep: Array = []
	for p in act:
		var r: Dictionary = p.i223
		if not r.on or p.state != "react" or not is_instance_valid(p.node) or not p.active:
			r.on = false; continue
		keep.append(p)
		var dx: float = p.pos.x - pp.x; var dz: float = p.pos.z - pp.z
		if dx * dx + dz * dz > 11.0 * 11.0 and not (F499 and Engine.get_process_frames() - int(p.get("watch134", -9)) <= 2):   # flake499: not while he watches a rail ride (life134): the two pulls left him stuck half way round
			p.yaw = lerp_angle(p.yaw, r.yaw, 1.0 - exp(-2.5 * dt))
	act = keep

func _scan(pp: Vector3) -> void:
	if crowd == null or not is_instance_valid(crowd):
		var lv := get_parent()
		if lv != null: crowd = lv.get_node_or_null("Panic/Crowd")
		return
	if crowd.get("ready_") != true: return
	rays_budget = Device.scale(3, 1)
	for p in crowd.people:
		if not p.active or p.ap == null or not is_instance_valid(p.node) or not (p.node as Node3D).visible: continue
		var r = p.get("i223")
		if r == null:
			r = {was = false, on = false, yaw = p.yaw, seen = false}
			p.i223 = r
		var standing: bool = p.state == "react" and p.flee_from == Vector3.ZERO
		if standing and not r.was and rays_budget > 0:
			var dx: float = p.pos.x - pp.x; var dz: float = p.pos.z - pp.z
			if dx * dx + dz * dz > 10.0 * 10.0 and absf(p.pos.y - pp.y) < 12.0 and dx * dx + dz * dz < 70.0 * 70.0:
				rays_budget -= 1
				_pick(p, r)
		r.was = standing
		if not standing: r.on = false

## free distance (up to maxd) along a yaw, from chest height
func _free(from: Vector3, yaw: float, maxd: float) -> float:
	var sp := get_world_3d().direct_space_state
	ray.from = from
	ray.to = from + Vector3(sin(yaw), 0, cos(yaw)) * maxd
	var h := sp.intersect_ray(ray)
	return maxd if h.is_empty() else from.distance_to(h.position)

func _pick(p: Dictionary, r: Dictionary) -> void:
	var from: Vector3 = p.pos + Vector3(0, 1.1, 0)
	var yaw0: float = p.yaw
	# a neighbour in view to look at
	var best = null; var bd := 36.0
	for q in crowd.people:
		if is_same(q, p) or not q.active or not (q.node as Node3D).visible: continue
		if q.state != "react" and q.state != "walk" and q.state != "queue": continue
		if q.state == "walk" and q.get("flee_from", Vector3.ZERO) != Vector3.ZERO: continue
		var dx: float = q.pos.x - p.pos.x; var dz: float = q.pos.z - p.pos.z
		var d2 := dx * dx + dz * dz
		if d2 < 1.2 * 1.2 or d2 > bd or absf(q.pos.y - p.pos.y) > 1.0: continue
		bd = d2; best = q
	var target := yaw0
	var how := 0
	if best != null and randf() < 0.55:
		var ty := atan2(best.pos.x - p.pos.x, best.pos.z - p.pos.z)
		if _free(from, ty, sqrt(bd) - 0.3) >= sqrt(bd) - 0.35:
			target = ty; how = 1
	if how == 0:
		var fwd := _free(from, yaw0, 3.5)
		if fwd < 3.0:
			# facing a wall or something close: the most open way near the current one
			var bs := -1.0; var by := yaw0
			for i in 12:
				var y := yaw0 + (i - 5) * (TAU / 12.0) if i < 11 else yaw0 + PI
				var f := _free(from, y, 7.0)
				var s := f - absf(angle_difference(yaw0, y)) * 0.9
				if f >= 4.0 and s > bs: bs = s; by = y
			if bs > 0.0: target = by; how = 2
	if how == 0: return
	r.orig = yaw0; r.yaw = target; r.on = true
	stats.picked += 1
	if not act.has(p): act.append(p)
	if how == 2: stats.open += 1; return
	stats.faced += 1
	# a standing neighbour that is free turns back and they talk: one speaks, one listens (clips the rig already has)
	if best.state == "react" and best.t > 1.0 and p.t > 1.0 and best.flee_from == Vector3.ZERO and not best.get("creep", false):
		var br = best.get("i223")
		if br != null and not br.on and (best.node as Node3D).position.distance_to(p.pos) < 6.0:
			br.orig = best.yaw; br.yaw = atan2(p.pos.x - best.pos.x, p.pos.z - best.pos.z); br.on = true; br.was = true
			if not act.has(best): act.append(best)
			var talker: Dictionary = p if randf() < 0.5 else best
			var listener: Dictionary = best if is_same(talker, p) else p
			crowd._play(talker, "shout"); crowd._play(listener, "look")
			stats.pairs += 1
			_desync(talker, listener)
	if debug: print("[idle223] ", stats)

## two neighbours must not loop the same clip in step
func _desync(a: Dictionary, b: Dictionary) -> void:
	var pa: AnimationPlayer = a.ap; var pb: AnimationPlayer = b.ap
	if pa == null or pb == null: return
	if pa.current_animation == pb.current_animation and pa.current_animation_length > 0.0:
		var d := absf(pa.current_animation_position - pb.current_animation_position) / pa.current_animation_length
		if d < 0.1 or d > 0.9:
			pb.seek(fposmod(pb.current_animation_position + pb.current_animation_length * randf_range(0.3, 0.6), pb.current_animation_length), false)
			stats.desync += 1
