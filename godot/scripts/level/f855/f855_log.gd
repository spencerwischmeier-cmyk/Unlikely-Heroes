extends Node
## f855 logger (dev only): how much of the Crane Bot Dodger hides, on a 16:9 picture, every drawn frame after he has moved.
## Run beside `--enemy-test=boss --et-bot`. `--f855-log=<file.tsv>` writes the frames where he hides any of it, and totals by when:
##   start  the first 0.6 s of an attack's wind-up      tell  the rest of it      other  everything else
## hide = the share of the boss's outline (boxes of its drawn parts without the jib and cable, flattened) that is behind his body; mag = the same for the magnet
## or claw it attacks with. `--f855-ab`: the change is switched on and off by turns, 3 s each, in the same fight.
const F := preload("res://scripts/level/f855/f855.gd")
const B439 := preload("res://scripts/level/boss439/boss439.gd")
const D483 := preload("res://scripts/level/dodge483/dodge483.gd")
const P497 := preload("res://scripts/level/dodger497/dodger497.gd")
const GX := 64
const GY := 36
static func arg() -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--f855-log="): return a.substr(11)
	return ""

var out := arg()
var ab := OS.get_cmdline_user_args().has("--f855-ab")
var f: FileAccess
var t := 0.0
var st := ""                 # the boss's state, and since when it winds up
var tell_t := INF
var n := {}                  # when -> [frames, frames with any hidden, sum of hide, frames over 8%, worst, magnet frames]
var _w := 0.0
var _parts: Array = []
var _pt := 0.0

func _ready() -> void:
	process_priority = 1003
	f = FileAccess.open(out, FileAccess.WRITE)
	f.store_line("t\ton\twhen\tstate\tsince\thide\tmag\tboss_area\tbody_h\tlens_dist\tgoal_hide\tfight_k\tx\ty\tboss_dist")

func _poly(inv: Transform3D, xf: Transform3D, b: AABB) -> PackedVector2Array:
	var p: PackedVector2Array = []
	for i in 8:
		var l := inv * (xf * b.get_endpoint(i))
		if l.z > -0.3: return PackedVector2Array()
		p.append(Vector2(l.x, l.y) / -l.z)
	return Geometry2D.convex_hull(p)

func _process(dt: float) -> void:
	t += dt
	if ab: F.ON = int(t / 3.0) % 2 == 1
	var boss := get_tree().get_first_node_in_group("boss") as Node3D
	var dg: Node = Game.main.get_node_or_null("Dodger") if Game.main else null
	var cam := get_viewport().get_camera_3d()
	if boss == null or dg == null or cam == null or dg.life == null or dg.drone == null or Game.input_locked: return
	if boss.get("dead") == true or not dg.drone.is_visible_in_tree() or float(dg.life.fight_k) < 0.5: return
	var s := String(boss.get("state"))
	if s in ["off", "intro"]: return
	if s != st:
		if not B439.winding(boss): tell_t = INF
		elif tell_t == INF or not B439.TELLS.has(st): tell_t = t
		st = s
	var since := t - tell_t if tell_t != INF else -1.0
	if ab and fmod(t, 3.0) < 0.5: return              # (the change-over)
	var when := "other" if since < 0.0 else ("start" if since < 0.6 else "tell")
	if ab: when += " on" if F.ON else " off"
	var e: Array = n.get_or_add(when, [0, 0, 0.0, 0, 0.0, 0]); e[0] += 1
	_pt -= dt
	if _pt <= 0.0:
		_pt = 1.0; _parts = boss.find_children("*", "MeshInstance3D", true, false)
	var inv := cam.global_transform.affine_inverse()
	var ty := tan(deg_to_rad(cam.fov) * 0.5); var tx := ty * 16.0 / 9.0
	var d: Vector3 = inv * (dg.drone as Node3D).global_position
	if d.z > -0.3: return
	var dp := Vector2(d.x, d.y) / -d.z; var dr := 0.3 / -d.z
	_side(when, cam, inv, dg.drone.global_position, dp, Vector2(tx, ty))
	var mag: Node3D = boss.get("magnet")
	var polys: Array = []; var near := false; var gl := Vector3.ZERO
	for v in _parts:
		if not is_instance_valid(v): continue
		var m: MeshInstance3D = v
		if m.mesh == null or not m.is_visible_in_tree() or m.transparency > 0.6: continue
		if m == boss.cable or m == boss.warn or boss.boom.is_ancestor_of(m): continue
		var q := _poly(inv, m.global_transform, m.get_aabb())
		if q.size() < 3: continue
		var im: bool = mag != null and (m == mag or mag.is_ancestor_of(m))
		polys.append([q, im])
		if not near: near = Geometry2D.is_point_in_polygon(dp, q) or _edge(dp, q) < dr
	if not near: return
	var all := 0; var hid := 0; var ma := 0; var mh := 0; var gh := 0
	var goal: Vector3 = D483.rec.goal
	gl = inv * goal
	var gp := Vector2(gl.x, gl.y) / maxf(-gl.z, 0.1); var gr := 0.3 / maxf(-gl.z, 0.1)
	for iy in GY: for ix in GX:
		var c := Vector2((ix + 0.5) / GX * 2.0 - 1.0, (iy + 0.5) / GY * 2.0 - 1.0) * Vector2(tx, ty)
		var on := false; var om := false
		for q in polys:
			if (not on or (q[1] and not om)) and Geometry2D.is_point_in_polygon(c, q[0]):
				on = true; om = om or q[1]
		if not on: continue
		all += 1; ma += int(om)
		if c.distance_to(dp) < dr: hid += 1; mh += int(om)
		if c.distance_to(gp) < gr: gh += 1
	if all == 0 or hid == 0: return
	var h := float(hid) / all; var hm := float(mh) / maxf(ma, 1)
	e[1] += 1; e[2] += h; e[3] += int(h > 0.08); e[4] = maxf(e[4], h); e[5] += int(hm > 0.15)
	f.store_line("%.2f\t%s\t%s\t%s\t%.2f\t%.3f\t%.3f\t%.3f\t%.3f\t%.2f\t%.3f\t%.2f\t%.2f\t%.2f\t%.1f" % [t, F.ON, when, s, since, h, hm, float(all) / (GX * GY), dr / ty, -d.z, float(gh) / all,
		float(dg.life.fight_k), dp.x / tx, dp.y / ty, boss.global_position.distance_to(Game.player.global_position)])

## what the change must not make worse: frames he is outside the picture, over the crosshair or its target, over a live bot, over Vesk
var o := {}
func _side(when: String, cam: Camera3D, inv: Transform3D, w: Vector3, dp: Vector2, lim: Vector2) -> void:
	var e: Array = o.get_or_add(when.get_slice(" ", 1), [0, 0, 0, 0, 0]); e[0] += 1
	e[1] += int(absf(dp.x) > lim.x or absf(dp.y) > lim.y)
	e[2] += int(D483.covers(cam, inv, w, D483.target(cam)) != "")
	for b in get_tree().get_nodes_in_group("bots"):
		if is_instance_valid(b) and b.get("dead") != true and b is Node3D and P497.covers(inv, w, [b.center() if b.has_method("center") else b.global_position + Vector3(0, 0.6, 0), 0.5]) > 0.0: e[3] += 1; break
	for y: float in [0.9, 1.55]:
		if P497.covers(inv, w, [Game.player.global_position + Vector3(0, y, 0), 0.25]) > 0.0: e[4] += 1; break

func _edge(p: Vector2, q: PackedVector2Array) -> float:
	var b := INF
	for i in q.size(): b = minf(b, Geometry2D.get_closest_point_to_segment(p, q[i], q[(i + 1) % q.size()]).distance_to(p))
	return b

func _exit_tree() -> void:
	for k in n:
		var e: Array = n[k]
		print("[f855] %-10s frames %d, hides some %.1f%%, mean %.2f%%, over 8%% of it %.2f%%, worst %.0f%%, magnet %.2f%%" % [k, e[0], 100.0 * e[1] / e[0], 100.0 * e[2] / e[0], 100.0 * e[3] / e[0], 100.0 * e[4], 100.0 * e[5] / e[0]])
	for k in o: print("[f855] rest %s frames %d off picture %d crosshair or target %d bot %d vesk %d" % [k, o[k][0], o[k][1], o[k][2], o[k][3], o[k][4]])
	f.flush()
