extends Node
## move496 logger: how Vesk's drawn body behaves on ledges, steps, vaults and walls.
##   `--move496-log[=file.tsv]` in the game (move496 adds it), or `--log496` on tools/vesk_anim_stage.tscn.
## Runs after him every physics tick. Per event (LEDGE / STEP / VAULT / WALL, plus 0.35 s after each) it keeps:
##   snap   the most the drawn body moved in one 60 Hz frame beyond what his velocity explains (m)
##   pop    the most one joint moved in one tick against the hips, beyond its previous tick's move (m)
##   hand   how close the nearer hand came to the lip while his feet were still under it (m)
##   in     the deepest a joint sat inside something solid (m), which one, and joint-seconds spent over 0.1 m in
const JOINTS := ["head", "mixamorig_LeftForeArm", "mixamorig_LeftHand", "mixamorig_RightForeArm", "mixamorig_RightHand", "shin.L", "shin.R", "foot.L", "foot.R", "mixamorig_LeftToeBase", "mixamorig_RightToeBase"]
const TAIL := 0.35
var p: CharacterBody3D
var ids: Array[int] = []
var out: FileAccess
var ev := {}
var tail := 0.0
var last_pos := Vector3.INF
var vel_was := Vector3.ZERO
var body_was := Vector3.ZERO
var over := [Vector3.ZERO, Vector3.ZERO]
var rel: Array[Vector3] = []
var drel: Array[Vector3] = []
var lip := Vector3.INF
var ledge_was := 0.0
var from_y := 0.0
var steps_was := 0
var rows := {}
var tag := ""
var trace := OS.get_cmdline_user_args().has("--move496-trace")

func _ready() -> void:
	process_physics_priority = 1000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--move496-log="): out = FileAccess.open(a.substr(14), FileAccess.WRITE)

func _physics_process(dt: float) -> void:
	if p == null or not is_instance_valid(p):
		p = Game.player as CharacterBody3D; ids.clear(); last_pos = Vector3.INF
		if p == null: return
	if ids.is_empty():
		for j in JOINTS: ids.append(p.skel.find_bone(j))
	var pos: Vector3 = p.model.global_position
	if last_pos == Vector3.INF: last_pos = pos; return
	var hv: Vector3 = p.velocity
	if p.is_on_floor() and p.grounded: hv.y = 0.0
	var rise: float = pos.y - last_pos.y
	var extra: Vector3 = pos - last_pos - hv * dt
	var old: Vector3 = pos - last_pos - vel_was * dt          # (a catch changes his velocity after the tick's move)
	if old.length() < extra.length(): extra = old
	vel_was = hv
	if p.is_on_floor() and p.grounded and absf(rise) < 0.7 * Vector2(hv.x, hv.z).length() * dt: extra.y = 0.0     # walking on a slope
	last_pos = pos
	if (p.global_position - body_was - (p.velocity as Vector3) * dt).length() > 0.7:      # put somewhere else (a probe, a respawn): not his move
		ev = {}; rel.clear(); drel.clear(); over = [Vector3.ZERO, Vector3.ZERO]; body_was = p.global_position
		return
	body_was = p.global_position
	over[1] = over[0]; over[0] = extra
	# events
	var kind := ""
	if p.ledge_t > 0.0 and ledge_was <= 0.0:
		kind = "LEDGE"; from_y = p.global_position.y
		lip = _find_lip(p.ledge_dir)
	ledge_was = p.ledge_t
	if kind == "" and p.vault_dur > 0.0: kind = "VAULT"
	if kind == "" and p.m496.steps != steps_was: kind = "STEP"
	steps_was = p.m496.steps
	if kind == "" and not p.grounded and p.is_on_wall() and p.vault_dur <= 0.0 and not p.riding: kind = "WALL"
	if kind == "" and p.grounded and p.is_on_wall() and Vector2(p.velocity.x, p.velocity.z).length() > 1.0: kind = "GRAZE"
	if kind != "":
		if ev.is_empty() or (ev.kind != kind and kind != "WALL" and kind != "GRAZE"):
			_close()
			ev = { kind = kind, snap = 0.0, pop = 0.0, popj = "", hand = 9.0, inn = 0.0, inj = "", deep = 0.0, at = p.global_position, clip = p.cur_anim, clips = [], t = 0.0 }
		if ev.kind == kind or kind != "GRAZE": tail = TAIL
	elif not ev.is_empty():
		tail -= dt
		if tail <= 0.0: _close()
	# joints against the hips
	var hip: Vector3 = p.skel.global_transform * p.skel.get_bone_global_pose(p.bones.pelvis).origin
	var now: Array[Vector3] = []
	for i in ids: now.append(p.skel.global_transform * p.skel.get_bone_global_pose(i).origin - hip)
	if rel.size() == now.size() and not ev.is_empty():
		ev.t += dt
		if ev.clips.is_empty() or ev.clips[-1] != p.cur_anim: ev.clips.append(p.cur_anim)
		ev.snap = maxf(ev.snap, (over[0] + over[1]).length())
		for i in now.size():
			var d := now[i] - rel[i]
			if drel.size() == now.size():
				var j := (d - drel[i]).length()
				if j > ev.pop: ev.pop = j; ev.popj = JOINTS[i]
				if trace and j > 0.1: print("P496 %s t=%.3f %s %.2f clip=%s mode=%s y=%.2f" % [ev.kind, ev.t, JOINTS[i], j, p.cur_anim, p.m495.mode, p.global_position.y])
			var dep := _inside(hip, hip + now[i])
			if dep > ev.inn: ev.inn = dep; ev.inj = JOINTS[i]
			if dep > 0.1:
				ev.deep += dt
				if trace: print("I496 %s t=%.3f %s %.2f clip=%s y=%.2f" % [ev.kind, ev.t, JOINTS[i], dep, p.cur_anim, p.global_position.y])
		if ev.kind == "LEDGE" and lip != Vector3.INF and p.global_position.y < lip.y:
			for i in [2, 4]: ev.hand = minf(ev.hand, (hip + now[i]).distance_to(_on_lip(hip + now[i])))
		if trace: print("T496 %s t=%.3f y=%.2f vy=%.1f over=%.3f clip=%s vis=%s hands=%s %s in=%.3f %s" % [ev.kind, ev.t, p.global_position.y, p.velocity.y, extra.length(), p.cur_anim, p.vis_off, hip + now[2], hip + now[4], ev.inn, ev.inj])
	drel.clear()
	if rel.size() == now.size():
		for i in now.size(): drel.append(now[i] - rel[i])
	rel = now

func _on_lip(h: Vector3) -> Vector3:
	var side: Vector3 = p.ledge_dir.normalized().cross(Vector3.UP)
	return lip + side * clampf((h - lip).dot(side), -0.6, 0.6) + p.ledge_dir.normalized() * clampf((h - lip).dot(p.ledge_dir.normalized()), 0.0, 0.2)

func _find_lip(into: Vector3) -> Vector3:
	into = into.normalized()
	var sp := p.get_world_3d().direct_space_state
	var top := p.global_position + into * 0.62 + Vector3.UP
	var q := PhysicsRayQueryParameters3D.create(top, top - Vector3.UP * 1.2, 1, [p.get_rid()])
	var h := sp.intersect_ray(q)
	if h.is_empty(): return Vector3.INF
	var a := Vector3(p.global_position.x, h.position.y - 0.04, p.global_position.z)
	var h2 := sp.intersect_ray(PhysicsRayQueryParameters3D.create(a, a + into * 0.8, 1, [p.get_rid()]))
	return Vector3(h2.position.x, h.position.y, h2.position.z) if h2 else h.position

## how far past the first solid face (seen from the hips) a joint is
func _inside(hip: Vector3, at: Vector3) -> float:
	var h := p.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(hip, at, 1, [p.get_rid()]))
	if h.is_empty(): return 0.0
	var pq := PhysicsPointQueryParameters3D.new(); pq.position = at; pq.collision_mask = 1; pq.exclude = [p.get_rid()]
	if p.get_world_3d().direct_space_state.intersect_point(pq, 1).is_empty(): return 0.0      # (over the top of it, not in it)
	return absf((at - (h.position as Vector3)).dot(h.normal))

func _close() -> void:
	if ev.is_empty(): return
	var line := "EV496\t%s\t%.3f\t%.3f\t%s\t%.2f\t%.3f\t%s\t%.2f\t%.2f\t%s\t(%.1f,%.1f,%.1f)" % [ev.kind, ev.snap, ev.pop, ev.popj, ev.hand, ev.inn, ev.inj, ev.deep, ev.t, ">".join(PackedStringArray(ev.clips)), ev.at.x, ev.at.y, ev.at.z]
	if out: out.store_line(line); out.flush()
	else: print(line)
	ev = {}

func _exit_tree() -> void: _close()
