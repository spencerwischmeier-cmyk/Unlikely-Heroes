extends Node
## dodger495 logger (`--dodger495-log=<file>`): Dodger as company in calm play, with or without the pass. Runs beside any
## driver (`--dodger199-probe`, `--traverse=all`, `--story-auto --flow-pace --teach-pace`). Per calm frame (following, no
## fight, no bot near, no cutscene):
##   range   how far he is from Vesk's head; roam = share of frames past 1.9 m of it, by what Vesk is doing
##   off     out of a 16:9 frame     lens  under 1.0 m from the camera     occl  in the sight line from the lens to Vesk
##   mid     over the middle of the picture (where the player looks), nearer than 4 m
##   clip    his body overlaps a collider (checked in the physics step)
## Moves: every double jump, dash, swing, rail, bounce pad, find, checkpoint and stop of Vesk's in calm play, and whether
## Dodger did a body beat (Dodger.reacted) within ANSWER s. Writes the table every 10 s and at the end. Dev only.
const ANSWER := 2.0
const KINDS := ["djump", "swing", "rail", "pad", "find", "checkpoint"]
static func arg() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dodger495-log="): return a.substr(16)
	return ""

var dg: Node
var t := 0.0
var _w := 0.0
var fr := {}             # activity -> {n, roam, off, lens, occl, mid, clip, hid, dsum, dmax}
var mv := {}             # move -> [count, answered]
var open_mv: Array = []  # [kind, t]
var beats := {}
var offs := {}           # activity + edge he went out over -> frames
var beat_n := 0
var far_on := OS.get_cmdline_user_args().has("--dodger495-far")   # prints every frame he is over 5 m away
var fight := [0, 0]      # fight frames, and those where the pass still moved his spot
var _last_beat := -9.0
var looks := 0.0         # calm s he spent looking at something
var calm_s := 0.0
var _p := {}
var _still := 0.0
var _clip := false
var _sq := PhysicsShapeQueryParameters3D.new()
var _ball := SphereShape3D.new()

func _ready() -> void:
	process_priority = 2000; process_physics_priority = 2000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dodger495-shots="): shot_dir = a.substr(18); RenderingServer.render_loop_enabled = false
	_ball.radius = 0.26; _sq.shape = _ball; _sq.collision_mask = 1
	Game.collectible_found.connect(func(_k, _i): _move("find"))
	Game.checkpoint_reached.connect(func(_q): _move("checkpoint"))

func _calm() -> bool:
	if dg == null or dg.get("state") != "follow" or dg.get("life") == null or Game.player == null or Game.input_locked: return false
	var f: Node = Game.main.get_node_or_null("FightReward") if Game.main else null
	return not (f != null and f.get("in_fight") == true) and not is_instance_valid(dg.life._bot) and dg.zip_t <= 0.0

func _move(k: String) -> void:
	if not _calm(): return
	if not mv.has(k): mv[k] = [0, 0]
	mv[k][0] += 1
	if t - _last_beat < 0.2: mv[k][1] += 1; return      # his handler ran first in the same emit
	open_mv.append([k, t])

func _beat(k: String, _at: Vector3) -> void:
	if not _calm(): return
	beats[k] = int(beats.get(k, 0)) + 1; beat_n += 1; _last_beat = t
	for o in open_mv: mv[o[0]][1] += 1
	open_mv.clear()

func _physics_process(_dt: float) -> void:
	_clip = false
	if not _calm(): return
	var dr: Node3D = dg.drone
	_sq.transform = Transform3D(Basis(), dr.global_position)
	_sq.exclude = [(Game.player as CollisionObject3D).get_rid()]
	_clip = not dr.get_world_3d().direct_space_state.intersect_shape(_sq, 1).is_empty()

func _process(dt: float) -> void:
	t += dt; _w += dt
	if _w > 10.0: _w = 0.0; write()
	if dg == null or not is_instance_valid(dg):
		dg = Game.main.get_node_or_null("Dodger") if Game.main else null
		if dg != null: dg.reacted.connect(_beat)
		return
	var pl: Node3D = Game.player
	if pl == null: return
	var now := { flip = pl.flip_t > 0.0, swing = pl.swing_hook != null, rail = pl.riding == true, pad = false }
	if Game.level and Game.level.get("bouncers") is Array:
		for b in Game.level.bouncers:
			if float(b.get("squash", 0.0)) > 0.9 and (b.get("pos", pl.global_position) as Vector3).distance_to(pl.global_position) < 5.0: now.pad = true
	if now.flip and not _p.get("flip", false): _move("djump")
	if now.swing and not _p.get("swing", false): _move("swing")
	if now.rail and not _p.get("rail", false): _move("rail")
	if now.pad and not _p.get("pad", false): _move("pad")
	_p = now
	while not open_mv.is_empty() and t - float(open_mv[0][1]) > (6.0 if open_mv[0][0] in ["swing", "rail"] else ANSWER): open_mv.pop_front()
	if not _calm():
		# a fight must never find him on a trip, or his fight spot lowered
		var fr_: Node = Game.main.get_node_or_null("FightReward")
		if dg.get("life") != null and fr_ != null and fr_.in_fight:
			fight[0] += 1
			if dg.life.out_k > 0.05 or dg.life.low > 0.05: fight[1] += 1
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	calm_s += dt
	_shots()
	if dg.life.poi_k > 0.3: looks += dt
	var hs := Vector2(pl.velocity.x, pl.velocity.z).length()
	_still = _still + dt if hs < 0.4 and pl.grounded else 0.0
	var act := "swing" if now.swing else "rail" if now.rail else "air" if not pl.grounded else "idle" if _still > 3.0 else "run" if hs > 3.0 else "slow"
	if not fr.has(act): fr[act] = { n = 0, roam = 0, off = 0, lens = 0, occl = 0, mid = 0, clip = 0, hid = 0, dsum = 0.0, dmax = 0.0 }
	var f: Dictionary = fr[act]
	f.n += 1
	var dp: Vector3 = dg.drone.global_position
	var head := pl.global_position + Vector3(0, 1.55, 0)
	var d := dp.distance_to(head)
	f.dsum += d; f.dmax = maxf(f.dmax, d)
	if d > 1.9: f.roam += 1
	if far_on and d > 5.0:
		var n5 := Game.level.get_node_or_null("Dodger495")
		print("[d495-far] t %.2f d %.1f act %s vesk %s v %s dodger %s v %s trip %s out_k %.2f low %.2f blocked %.2f" % [t, d, act, pl.global_position.snapped(Vector3.ONE * 0.1), pl.velocity.snapped(Vector3.ONE * 0.1), dp.snapped(Vector3.ONE * 0.1), dg.vel.snapped(Vector3.ONE * 0.1), n5.trip if n5 else "-", dg.life.out_k, dg.life.low, dg.life._blocked_t])
	if _clip: f.clip += 1
	if not (dg.drone as Node3D).is_visible_in_tree(): f.hid += 1; return
	var cp := cam.global_position
	if dp.distance_to(cp) < 1.0: f.lens += 1
	for y in [0.9, 1.5]:
		var seg: Vector3 = pl.global_position + Vector3(0, y, 0) - cp
		var k := clampf((dp - cp).dot(seg) / maxf(seg.length_squared(), 0.01), 0.0, 1.0)
		if k > 0.02 and k < 0.95 and (cp + seg * k).distance_to(dp) < 0.32: f.occl += 1; break
	var l := cam.global_transform.affine_inverse() * dp
	var ty := tan(deg_to_rad(cam.fov) * 0.5)
	if l.z > -0.1: f.off += 1; return
	var sx := l.x / -l.z / (ty * 16.0 / 9.0)
	var sy := l.y / -l.z / ty
	if absf(sx) > 1.0 or absf(sy) > 1.0:
		f.off += 1
		var w := act + (" top" if sy > 1.0 else " bottom" if sy < -1.0 else " side")
		if w.ends_with("top"): w += " (Vesk falling)" if pl.velocity.y < -4.0 else " (Vesk rising)" if pl.velocity.y > 4.0 else ""
		if not cam.is_position_in_frustum(head): w += ", Vesk's head out too"
		offs[w] = int(offs.get(w, 0)) + 1
	elif absf(sx) < 0.12 and absf(sy) < 0.2 and -l.z < 4.0: f.mid += 1

## `--dodger495-shots=<dir>` (xvfb, gl_compatibility): a still halfway through each trip
## (nothing else is drawn in between, so the walk runs at headless speed)
var _shot := ""
var shot_dir := ""
func _shots() -> void:
	var n := Game.level.get_node_or_null("Dodger495") if Game.level else null
	if n == null or n.trip == "" or n.trip_t < 1.4: _shot = "" if n and n.trip == "" else _shot; return
	if _shot == n.trip: return
	_shot = n.trip
	if shot_dir != "":
		RenderingServer.force_draw()
		get_viewport().get_texture().get_image().save_jpg("%s/%05d_%s.jpg" % [shot_dir, int(t * 10.0), n.trip], 0.9)

func write() -> void:
	var o := "calm_s\t%.1f\nlook_share\t%.3f\nbeats_per_min\t%.2f\t%s\n" % [calm_s, looks / maxf(calm_s, 0.01), beat_n * 60.0 / maxf(calm_s, 0.01), beats]
	for k in KINDS: if mv.has(k): o += "move\t%s\t%d\t%d\n" % [k, mv[k][0], mv[k][1]]
	for a in fr:
		var f: Dictionary = fr[a]
		o += "frames\t%s\t%d\tdist %.2f max %.1f\troam %d\toff %d\tlens %d\toccl %d\tmid %d\tclip %d\thid %d\n" % [a, f.n, f.dsum / f.n, f.dmax, f.roam, f.off, f.lens, f.occl, f.mid, f.clip, f.hid]
	o += "fight\t%d\tmoved %d\n" % fight
	o += "off_edge\t%s\n" % [offs]
	var n := Game.level.get_node_or_null("Dodger495") if Game.level else null
	if n: o += "stats\t%s\n" % [n.stats]
	if n: o += "cuts\t%s\ncost_us\t%.1f\n" % [n.cuts, n.cost[0] / maxf(n.cost[1], 1.0)]
	var h := FileAccess.open(arg(), FileAccess.WRITE)
	if h: h.store_string(o)

func _exit_tree() -> void: write()
