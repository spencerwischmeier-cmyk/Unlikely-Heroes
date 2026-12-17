extends Node
## dodge483 logger (`--dodge483-log=<file>`): does Dodger cover Vesk's aim? Every fight frame (after Dodger has moved),
## like dodge464's logger (same fight test, 16:9 frame): "ret" when his drawn disc is on the crosshair, "tgt" when he is
## nearer the lens than the bot Vesk is aiming at (dodge483.target) and his disc overlaps it. Each cover frame is put down
## to one cause:
##   spot  the goal he was flying to covered the aim before the scenery clamps too (his spot rules put him there)
##   wall  the goal was clear before the scenery clamps (Fix354 / dodger_life._clamp) and covered after them
##   lag   the goal was clear, he was still on his way there (his spring, or the camera turning under him)
## plus the camera's turn speed on lag frames. Per zone: fight frames, aim frames (a target on screen), cover frames by
## kind and cause, episodes, Dodger-in-frame share. Lines: "COVER <t> <zone> kind <ret|tgt> cause <c> dur <s>",
## "SUM <zone> ...", "SUM moved .. stuck .. hurried ..".
const D483 := preload("res://scripts/level/dodge483/dodge483.gd")
var path := "user://dodge483.log"
var f: FileAccess
var t := 0.0
var z := {}
var run := 0.0
var run_kind := ""
var run_cause := ""
var cur_zone := ""
var last_yaw := INF
var run_info := ""
var prev_yaw := 0.0

static func wanted() -> bool:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dodge483-log"): return true
	return false

func _ready() -> void:
	process_priority = 1002
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dodge483-log="): path = a.get_slice("=", 1)
	f = FileAccess.open(path, FileAccess.WRITE)
	f.store_line("# dodge483 %s on=%s" % [Time.get_datetime_string_from_system(), str(D483.ON)])

func _zone() -> String:
	var st: Node = Game.story
	if st and st.index >= 0 and st.index < st.zones.size(): return String(st.zones[st.index].get("id", "?"))
	return "?"

func _fight() -> bool:
	if Game.story != null and not Game.story.alive.is_empty(): return true
	var fr: Node = Game.main.get_node_or_null("FightReward")
	if fr != null and fr.get("in_fight") == true: return true
	for b in get_tree().get_nodes_in_group("bots"):
		if is_instance_valid(b) and b is Node3D and not b.get("dead") and (b as Node3D).global_position.distance_to(Game.player.global_position) < 30.0: return true
	var bs := get_tree().get_first_node_in_group("boss")
	return bs is Node3D and not bs.get("dead") and String(bs.get("state")) not in ["off", "intro"]

func _process(dt: float) -> void:
	t += dt
	var dg: Node = Game.main.get_node_or_null("Dodger") if Game.main else null
	var cam := get_viewport().get_camera_3d()
	var yaw: float = Game.cam.yaw if Game.cam and Game.cam.get("yaw") != null else 0.0
	var turn := absf(angle_difference(last_yaw, yaw)) / maxf(dt, 0.001) if last_yaw != INF else 0.0
	prev_yaw = last_yaw if last_yaw != INF else yaw
	last_yaw = yaw
	if dg == null or cam == null or Game.player == null or Game.input_locked: _end(); return
	var drone: Node3D = dg.get("drone")
	if drone == null or dg.get("state") != "follow" or float(dg.get("zip_t")) > 0.0 or not _fight(): _end(); return
	cur_zone = _zone()
	if not z.has(cur_zone): z[cur_zone] = {fight = 0, aim = 0, inframe = 0, ret = 0, tgt = 0, eps = 0, spot = 0, wall = 0, lag = 0, turn = 0.0}
	var e: Dictionary = z[cur_zone]
	e.fight += 1
	var inv := cam.global_transform.affine_inverse()
	var l := inv * drone.global_position
	var ty := tan(deg_to_rad(cam.fov * 0.5)); var tx := ty * 16.0 / 9.0
	if l.z < -0.05 and absf(l.x / -l.z) < tx and absf(l.y / -l.z) < ty: e.inframe += 1
	var tg := D483.target(cam)
	if not tg.is_empty(): e.aim += 1
	var cov := D483.covers(cam, inv, drone.global_position, tg)
	if cov == "": _end(); return
	e[cov] += 1
	var cause := "lag"
	if Engine.get_process_frames() - int(D483.rec.f) <= 1:
		var gc := D483.covers(cam, inv, D483.rec.goal, tg)
		var pc := D483.covers(cam, inv, D483.rec.pre, tg)
		if gc != "": cause = "spot" if pc != "" else "wall"
	e[cause] += 1
	if cause == "lag": e.turn += turn
	if run == 0.0:
		e.eps += 1; run_kind = cov; run_cause = cause
		# where he and his goal were, in m across the aim ray at his depth (x right, y up), and the camera's turn (rad/s)
		var gl: Vector3 = inv * (D483.rec.goal as Vector3)
		var gp := Vector2(gl.x, gl.y) * (-l.z / maxf(-gl.z, 0.3))
		run_info = " at %.2f %.2f goal %.2f %.2f turn %.2f yaw %+.2f" % [l.x, l.y, gp.x, gp.y, turn, angle_difference(prev_yaw, yaw)]
	run += dt

func _end() -> void:
	if run > 0.0: f.store_line("COVER %.1f %s kind %s cause %s dur %.2f%s" % [t, cur_zone, run_kind, run_cause, run, run_info])
	run = 0.0

var done := false
func _exit_tree() -> void:
	if f == null or done: return
	done = true; _end()
	for k in z:
		var e: Dictionary = z[k]
		f.store_line("SUM %s fight %d aim %d inframe %d ret %d tgt %d eps %d spot %d wall %d lag %d lagturn %.2f" % [k, e.fight, e.aim, e.inframe, e.ret, e.tgt, e.eps, e.spot, e.wall, e.lag, e.turn / maxf(e.lag, 1)])
	f.store_line("SUM moved %d stuck %d hurried %d routed %d banded %d" % [D483.stats.moved, D483.stats.stuck, D483.stats.hurried, D483.stats.routed, D483.stats.banded])
	f.flush()
