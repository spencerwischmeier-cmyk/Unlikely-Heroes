extends Node
## dodge464 logger (`--dodge464-log=<file>`): does Dodger cover an enemy that is attacking or telling? Every frame of a
## fight (after Dodger has moved), on a 16:9 screen (headless windows are square): for each threat point (dodge464.threats:
## the winding-up bot, the crane's tell, three points of a hornet's aim line), Dodger covers it when he is nearer the
## lens and his drawn disc (0.3 m) overlaps its disc. Per zone: threat frames, covered frames, cover episodes, and the
## share of fight frames with Dodger inside the picture (so a fix can't just park him off screen).
## Lines: "COVER <t> <zone> kind <bot|line|boss> dur <s>" per episode; "SUM <zone> ..." at exit.
const D464 := preload("res://scripts/level/dodge464/dodge464.gd")
var path := "user://dodge464.log"
var f: FileAccess
var t := 0.0
var z := {}               # zone -> {fight, threat, cover, inframe, eps}
var run := 0.0
var run_kind := ""
var cur_zone := ""

static func wanted() -> bool:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dodge464-log"): return true
	return false

func _ready() -> void:
	process_priority = 1001
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dodge464-log="): path = a.get_slice("=", 1)
	f = FileAccess.open(path, FileAccess.WRITE)
	f.store_line("# dodge464 %s on=%s" % [Time.get_datetime_string_from_system(), str(D464.ON)])

func _zone() -> String:
	var st: Node = Game.story
	if st and st.index >= 0 and st.index < st.zones.size(): return String(st.zones[st.index].get("id", "?"))
	return "?"

func _scr(cam: Camera3D, p: Vector3) -> Vector3:      # x, y in 16:9 frame units (0..1), z = depth; z < 0 behind
	var l := cam.global_transform.affine_inverse() * p
	if l.z > -0.05: return Vector3(0, 0, -1)
	var ty := tan(deg_to_rad(cam.fov * 0.5)); var tx := ty * 16.0 / 9.0
	return Vector3(0.5 + l.x / -l.z / tx * 0.5, 0.5 - l.y / -l.z / ty * 0.5, -l.z)

func _process(dt: float) -> void:
	t += dt
	var dg: Node = Game.main.get_node_or_null("Dodger") if Game.main else null
	var cam := get_viewport().get_camera_3d()
	if dg == null or cam == null or Game.player == null or Game.input_locked: _end(); return
	var drone: Node3D = dg.get("drone")
	if drone == null or dg.get("state") != "follow": _end(); return
	# a story fight (story.alive), FightReward's fight, or a live bot near Vesk: the gate set piece keeps its crews in
	# its own list, not story.alive, so the old test logged no yard_gate frames at all
	var fight: bool = Game.story != null and not Game.story.alive.is_empty()
	var fr: Node = Game.main.get_node_or_null("FightReward")
	if fr != null and fr.get("in_fight") == true: fight = true
	if not fight:
		for b in get_tree().get_nodes_in_group("bots"):
			if is_instance_valid(b) and b is Node3D and not b.get("dead") and (b as Node3D).global_position.distance_to(Game.player.global_position) < 30.0:
				fight = true; break
	var bs := get_tree().get_first_node_in_group("boss")
	if bs is Node3D and not bs.get("dead") and String(bs.get("state")) not in ["off", "intro"]: fight = true
	if not fight: _end(); return
	cur_zone = _zone()
	if not z.has(cur_zone): z[cur_zone] = {fight = 0, threat = 0, cover = 0, inframe = 0, eps = 0, zip = 0, gcover = 0, lag = 0.0}
	var e: Dictionary = z[cur_zone]
	e.fight += 1
	if float(dg.get("zip_t")) > 0.0: e.zip += 1        # zipping (the gate lock): his spot is the set piece's, not his
	var ds := _scr(cam, drone.global_position)
	var ty := tan(deg_to_rad(cam.fov * 0.5)); var tx := ty * 16.0 / 9.0
	if ds.z > 0 and ds.x > 0.0 and ds.x < 1.0 and ds.y > 0.0 and ds.y < 1.0: e.inframe += 1
	var any := false; var cov := ""; var gcov := false
	var gs := _scr(cam, D464.stats.goal) if Engine.get_process_frames() - int(D464.stats.goal_f) <= 1 else Vector3(0, 0, -1)
	for th in D464.threats(get_tree(), true):
		var ps := _scr(cam, th[0])
		if ps.z <= 0 or ps.x < 0 or ps.x > 1 or ps.y < 0 or ps.y > 1: continue
		any = true
		if gs.z > 0 and gs.z < ps.z:       # the goal he is flying to (after every clamp but the walls): does IT cover?
			var gx := (gs.x - ps.x) * tx * 2.0; var gy := (gs.y - ps.y) * ty * 2.0
			var gr := 0.3 / gs.z + float(th[1]) / ps.z
			if gx * gx + gy * gy < gr * gr: gcov = true
		if ds.z <= 0 or ds.z >= ps.z: continue
		# radii in frame units (x measured in half-widths of tx, y in ty): compare in "y units"
		var dx := (ds.x - ps.x) * tx * 2.0; var dy := (ds.y - ps.y) * ty * 2.0
		var rr := 0.3 / ds.z + float(th[1]) / ps.z
		if dx * dx + dy * dy < rr * rr:
			cov = "line" if float(th[1]) <= D464.LINE_R + 0.01 else ("boss" if float(th[1]) >= 1.2 else "bot")
	if any: e.threat += 1
	if cov != "":
		e.cover += 1
		if gcov: e.gcover += 1
		e.lag += drone.global_position.distance_to(D464.stats.goal)
		if run == 0.0: e.eps += 1; run_kind = cov
		run += dt
	else: _end()

func _end() -> void:
	if run > 0.0: f.store_line("COVER %.1f %s kind %s dur %.2f" % [t, cur_zone, run_kind, run])
	run = 0.0

var done := false
func _exit_tree() -> void:
	if f == null or done: return
	done = true; _end()
	for k in z:
		var e: Dictionary = z[k]
		f.store_line("SUM %s fight %d threat %d cover %d eps %d inframe %d zip %d gcover %d lag %.2f" % [k, e.fight, e.threat, e.cover, e.eps, e.inframe, e.zip, e.gcover, e.lag / maxf(e.cover, 1)])
	f.store_line("SUM pushed %d moved %d stuck %d hurried %d" % [D464.stats.pushed, D464.stats.moved, D464.stats.stuck, D464.stats.hurried])
	f.flush()
