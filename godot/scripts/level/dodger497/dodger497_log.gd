extends Node
## dodger497 logger (`--dodger497-log=<file>`): what Dodger hides from the player, on a 16:9 picture, every frame after he has moved
## (beside any driver: `--swing380-probe`, `--grind315-probe`, `--enemy-test=zone --et-bot`, `--dodger495-tour`). By what Vesk is doing
## (swing | rail | air | fight | run | idle):
##   hook, land, line   dodger497.marks() on screen, and frames he covered one     enemy  a live bot within 45 m; tell  one winding up
##   vesk   he is between the lens and Vesk's chest or head     lens  nearer than 1.2 m to the lens and on screen
##   big    he fills over a quarter of the picture's height     off   outside the picture     dist  mean m from Vesk's head
## Each cover is a goal cover (his spot was in the way) or lag (the spot was clear, he was on his way). `--dodger497-launch`: he flies
## with Vesk from the start (probes that begin before the story lets him out). `--dodger497-trace` prints each cover. Dev only.
const P := preload("res://scripts/level/dodger497/dodger497.gd")
const D483 := preload("res://scripts/level/dodge483/dodge483.gd")
static func arg() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dodger497-log="): return a.substr(16)
	return ""

var t := 0.0
var fr := {}             # activity -> counts
var eps := {}            # "act kind" -> episodes, seconds, longest
var _run := {}           # kind -> [start, act]
var _w := 0.0
var trace := OS.get_cmdline_user_args().has("--dodger497-trace")
var launch := OS.get_cmdline_user_args().has("--dodger497-launch")
var _at := Vector3.ZERO
var ab := OS.get_cmdline_user_args().has("--dodger497-ab")     # off and on by turns, 3 s each, in the same run: the same fight for both
var _skip := 0.0

func _ready() -> void: process_priority = 1002

func _act(pl: Node3D, dg: Node) -> String:
	if pl.swing_hook != null: return "swing"
	if pl.riding == true: return "rail"
	if float(dg.life.fight_k) > 0.5: return "fight"
	if not pl.grounded: return "air"
	return "run" if Vector2(pl.velocity.x, pl.velocity.z).length() > 1.0 else "idle"

func _add(f: Dictionary, k: String, n := 1.0) -> void: f[k] = float(f.get(k, 0.0)) + n

func _process(dt: float) -> void:
	t += dt; _w += dt
	if _w > 10.0: _w = 0.0; write()
	if ab: P.ON = int(t / 3.0) % 2 == 1
	var dg: Node = Game.main.get_node_or_null("Dodger") if Game.main else null
	var cam := get_viewport().get_camera_3d()
	var pl: Node3D = Game.player
	if dg == null or cam == null or pl == null: return
	if launch and t > 2.0 and dg.state != "follow" and dg.drone:
		if not Game.is_complete("dodger_launch"): Game.complete("dodger_launch")
		dg.state = "follow"
	if dg.state != "follow" or Game.input_locked or dg.life == null or not (dg.drone as Node3D).is_visible_in_tree(): _close([]); return
	if pl.global_position.distance_to(_at) > 4.0: _skip = t + 1.5          # a probe's teleport or a respawn: he is still flying in
	_at = pl.global_position
	if t < _skip and dg.drone.global_position.distance_to(pl.global_position + Vector3(0, 1.55, 0)) > 2.5: _close([]); return
	_skip = 0.0
	if ab and fmod(t, 3.0) < 0.5: _close([]); return       # (the change-over)
	var act := _act(pl, dg)
	var tag := act + (" on" if P.ON else " off") if ab else act
	if not fr.has(tag): fr[tag] = {}
	var f: Dictionary = fr[tag]
	_add(f, "n")
	var w: Vector3 = dg.drone.global_position
	var goal: Vector3 = D483.rec.goal
	var inv := cam.global_transform.affine_inverse()
	var ty := tan(deg_to_rad(cam.fov) * 0.5); var tx := ty * 16.0 / 9.0
	var l := inv * w; var z := -l.z
	var head := pl.global_position + Vector3(0, 1.55, 0)
	_add(f, "dist", w.distance_to(head)); f["dmax"] = maxf(float(f.get("dmax", 0.0)), w.distance_to(head))
	if goal.distance_to(head) > 0.01:
		var gl := inv * goal
		if gl.z > -0.05 or absf(gl.x) > tx * -gl.z or absf(gl.y) > ty * -gl.z: _add(f, "off_spot")
	var on: Array = []
	var shown := z > 0.05 and absf(l.x) - 0.3 < tx * z and absf(l.y) - 0.3 < ty * z
	if z < 0.05 or absf(l.x) > tx * z or absf(l.y) > ty * z: _add(f, "off")
	if shown and w.distance_to(cam.global_position) < 1.2: on.append("lens")
	if shown and z > 0.05 and 0.3 / z / ty > 0.25:
		on.append("big")
		var gz: float = -(inv * goal).z
		if trace and Engine.get_process_frames() % 6 == 0: print("[d497-big] z %.2f goal %.2f vesk %.2f boom %.2f fwdv %.1f turn %s bl %.2f hide %.2f" % [z, gz, -(inv * head).z, cam.global_position.distance_to(head), pl.velocity.dot(-cam.global_basis.z), str((goal - w).snapped(Vector3.ONE * 0.1)), dg.life._blocked_t, dg.life.hide_k])
		_add(f, "big_spot" if gz > 0.05 and 0.3 / gz / ty > 0.25 else "big_lag")
	for y in [0.9, 1.5]:
		if P.covers(inv, w, [pl.global_position + Vector3(0, y, 0), 0.1]) > 0.0: on.append("vesk"); break
	var seen := {}; var cov := {}
	var ms: Array = P.marks(pl).duplicate()
	for b in get_tree().get_nodes_in_group("bots") + get_tree().get_nodes_in_group("boss"):
		if not is_instance_valid(b) or b.get("dead") == true or not (b is Node3D) or (b as Node3D).global_position.distance_to(pl.global_position) > 45.0: continue
		var c: Vector3 = b.center() if b.has_method("center") else (b as Node3D).global_position + Vector3(0, 0.6, 0)
		ms.append([c, 1.6 if b.is_in_group("boss") else 0.5, "enemy"])
		if Game.hud and Game.hud.has_method("_winding_up") and Game.hud._winding_up(b): ms.append([c, 1.6 if b.is_in_group("boss") else 0.5, "tell"])
	for m in ms:
		var ml := inv * (m[0] as Vector3)
		if -ml.z < 0.5 or absf(ml.x) > tx * -ml.z or absf(ml.y) > ty * -ml.z: continue
		seen[m[2]] = true
		if P.covers(inv, w, m) > 0.0:
			if not cov.has(m[2]): cov[m[2]] = P.covers(inv, goal, m) > 0.0
	for k in seen: _add(f, k + "_n")
	for k in cov: on.append(k); _add(f, k + "_" + ("spot" if cov[k] else "lag"))
	for k in on: _add(f, k)
	if trace and act == "fight":
		var gl2 := inv * goal; var hl := inv * head; var lf: Object = dg.life
		print("[d497-f] %.3f,%s,%.2f,%.2f,%.2f,%.2f,%.2f,%.2f,%.2f,%.2f,%.3f,%.2f,%.2f,%.2f,%.2f,%d,%.1f" % [t, "+".join(on), l.x, l.y, z, gl2.x, gl2.y, -gl2.z, hl.x, -hl.z, atan2(cam.global_basis.z.x, cam.global_basis.z.z), lf._blocked_t, lf.side, lf.fight_k, dg.zip_t, 1 if Engine.get_process_frames() == preload("res://scripts/level/dodge464/dodge464.gd")._hurry_f else 0, dg.vel.length()])
	_close(on)
	for k in on:
		if not _run.has(k): _run[k] = [t, tag, w, pl.global_position]

func _close(on: Array) -> void:
	for k in _run.keys():
		if k in on: continue
		var r: Array = _run[k]; _run.erase(k)
		var s: float = t - float(r[0]); var key: String = "%s %s" % [r[1], k]
		if not eps.has(key): eps[key] = [0, 0.0, 0.0]
		eps[key][0] += 1; eps[key][1] += s; eps[key][2] = maxf(eps[key][2], s)
		if trace and s > 0.12: print("[d497] %.2f %s %.2f s dodger %s vesk %s" % [r[0], key, s, (r[2] as Vector3).snapped(Vector3.ONE * 0.1), (r[3] as Vector3).snapped(Vector3.ONE * 0.1)])

func write() -> void:
	var h := FileAccess.open(arg(), FileAccess.WRITE)
	if h: h.store_string(JSON.stringify({ on = P.ON, t = t, frames = fr, eps = eps, kept = P.kept }))

func _exit_tree() -> void: _close([]); write()
