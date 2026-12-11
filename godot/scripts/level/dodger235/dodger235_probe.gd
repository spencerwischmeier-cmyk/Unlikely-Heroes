extends Node
## dodger235 dev probe (`--dodger235-probe`, with --no-title --no-cutscenes --enemy-test=zone --story-from=<zone> --et-bot):
## Dodger in a real level 1 fight with the autoplayer and the real camera rig. Every rendered frame while a fight is on
## (a live bot within 30 m of Vesk) and Dodger follows:
##   aim    Dodger's body (0.26 m + 0.2 m) on the crosshair ray past Vesk (where the shots go)
##   tgt    on the line from Vesk's chest to the bot he is aiming at (the nearest live one in front of the camera)
##   occl   in the camera's sight line to Vesk's body          cover  in the camera's sight line to a bot, nearer than it
##   bot    overlapping a bot's body                           clip   overlapping level colliders
##   prop   inside a visible mesh box that has no collider (awnings, canopies, signs; up to 14 m pieces)
##   off    off screen (outside the camera frustum or behind the lens); runs over 1.5 s counted as "lost"
##   far    more than 3.5 m from Vesk's head                   lens   within 1.25 m of the camera
## Lines: every Dodger line (Snd.line_started) in the fight with the time since its combat event (Game.combat_event of the
## same kind), stale = a call that comes over 2.5 s after its event, or a "_seen" call when no bot of that kind is alive.
## Prints one summary row ([d235] ...) at exit and the worst moments. Dev only.
const R := 0.26
var dg: Node
var cur := {n = 0, aim = 0, tgt = 0, occl = 0, cover = 0, bot = 0, clip = 0, prop = 0, off = 0, lost = 0, far = 0, lens = 0,
	lines = 0, stale = 0, dist = 0.0, hid = 0, zip = 0, edge = 0, camlost = 0}
var off_t := 0.0
var events := {}                 # kind -> time of last combat event
var line_log: Array = []
var worst: Array = []
var _sq := PhysicsShapeQueryParameters3D.new()
var _ball := SphereShape3D.new()
var grid := {}
var built := false
var zone := ""
var t := 0.0

func _ready() -> void:
	process_priority = 2100
	for a in OS.get_cmdline_user_args(): if a.begins_with("--story-from="): zone = a.substr(13)
	_ball.radius = R
	_sq.shape = _ball; _sq.collision_mask = 1
	Game.combat_event.connect(func(kind, _at): events[String(kind)] = t)
	Snd.line_started.connect(_on_line)
	get_tree().root.tree_exiting.connect(_report)

func _fight() -> bool:
	var p: Vector3 = Game.player.global_position
	var bs = Game.story.get("boss") if Game.story else null
	if bs is Node3D and is_instance_valid(bs) and not bs.get("dead") and (bs as Node3D).global_position.distance_to(p) < 60.0: return true
	for b in get_tree().get_nodes_in_group("bots"):
		if is_instance_valid(b) and not b.get("dead") and (b as Node3D).global_position.distance_to(p) < 30.0: return true
	return false

func _on_line(id: String, speaker: String, _tx: String) -> void:
	if String(speaker) != "dodger" or not _fight(): return
	cur.lines += 1
	var kind := _kind_of(String(id))
	var lag := (t - float(events[kind])) if kind != "" and events.has(kind) else -1.0
	var stale := lag > 2.5
	if kind.ends_with("_seen"):
		var alive := false
		for b in get_tree().get_nodes_in_group("bots"):
			if is_instance_valid(b) and not b.get("dead") and (kind != "plated_seen" or b.get("plated") == true): alive = true
		if not alive: stale = true
	if stale: cur.stale += 1
	line_log.append("%.1fs %s (%s, %s)%s" % [t, id, kind if kind != "" else "-", "%.1fs" % lag if lag >= 0.0 else "no event", " STALE" if stale else ""])

## the combat event a Dodger call answers: "dodger_call_<kind>" or "dodger_<voice kind>[First]_<n>" (systems/dodger.gd CALL_VOICE)
func _kind_of(id: String) -> String:
	if id.begins_with("dodger_call_"): return id.substr(12)
	if dg == null or dg.get("CALL_VOICE") == null: return ""
	var cv: Dictionary = dg.CALL_VOICE
	for k in cv:
		var v := String(cv[k])
		if id.begins_with("dodger_%s_" % v) or id.begins_with("dodger_%sFirst_" % v): return String(k)
	return ""

func _build() -> void:
	built = true
	for mi in Game.level.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or not m.is_visible_in_tree() or m.skin != null: continue
		var ab := m.global_transform * m.get_aabb()
		var sz := ab.size
		if sz.y < 0.25 or maxf(sz.x, sz.z) < 0.4 or sz.x > 14.0 or sz.z > 14.0 or sz.y > 14.0: continue
		if _has_body(m): continue
		var c0 := Vector2i(floori(ab.position.x / 8.0), floori(ab.position.z / 8.0))
		var c1 := Vector2i(floori(ab.end.x / 8.0), floori(ab.end.z / 8.0))
		for x in range(c0.x, c1.x + 1):
			for z in range(c0.y, c1.y + 1):
				var k := Vector2i(x, z)
				if not grid.has(k): grid[k] = []
				grid[k].append([ab, m])

func _has_body(m: Node) -> bool:
	var n: Node = m
	for i in 4:
		if n == null: return false
		if n is CollisionObject3D: return true
		for c in n.get_children(): if c is CollisionObject3D: return true
		n = n.get_parent()
	return false

## inside a 16:9 picture (the PC window; headless viewports report odd sizes)
static func _on_screen(cam: Camera3D, p: Vector3) -> bool:
	var l := cam.global_transform.affine_inverse() * p
	if l.z > -0.1: return false
	var ty := tan(deg_to_rad(cam.fov) * 0.5)
	return absf(l.y / -l.z) < ty * 0.95 and absf(l.x / -l.z) < ty * 16.0 / 9.0 * 0.95

## distance from p to the segment a-b, and how far along it (0..1)
static func _seg(p: Vector3, a: Vector3, b: Vector3) -> Vector2:
	var s := b - a
	var l2 := s.length_squared()
	if l2 < 0.0001: return Vector2(p.distance_to(a), 0.0)
	var u := clampf((p - a).dot(s) / l2, 0.0, 1.0)
	return Vector2(p.distance_to(a + s * u), u)

func _process(dt: float) -> void:
	t += dt
	if Game.player == null or Game.level == null: return
	if dg == null: dg = Game.main.get_node_or_null("Dodger") if Game.main else null
	if dg == null or dg.state != "follow" or Game.input_locked: off_t = 0.0; return
	if not built and t > 3.0: _build()
	if not _fight(): off_t = 0.0; return
	if float(dg.get("zip_t")) > 0.0: cur.zip += 1; off_t = 0.0; return     # sent somewhere on purpose (the gate lock, a ping)
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var pl: Node3D = Game.player
	var dp: Vector3 = dg.drone.global_position
	var cp := cam.global_position
	var head := pl.global_position + Vector3(0, 1.55, 0)
	var chest := pl.global_position + Vector3(0, 1.0, 0)
	if not _on_screen(cam, head): cur.camlost += 1; off_t = 0.0; return      # the camera itself lost Vesk (a snap turn): not Dodger's doing
	cur.n += 1
	var bad := []
	# the crosshair ray, from where it passes Vesk out to 40 m
	var fwd := -cam.global_basis.z
	var t0 := (head - cp).dot(fwd)
	var a := cp + fwd * maxf(t0 - 0.2, 0.0)
	var s := _seg(dp, a, cp + fwd * 40.0)
	if s.x < R + 0.2: cur.aim += 1; bad.append("aim")
	# the bot he is shooting at
	var tgt: Node3D = null
	var best := 1e9
	for b in get_tree().get_nodes_in_group("bots"):
		if not is_instance_valid(b) or b.get("dead"): continue
		var bp: Vector3 = (b as Node3D).global_position + Vector3(0, 0.6, 0)
		var dd := bp.distance_to(chest)
		var r := 0.7
		if dp.distance_to(bp) < r + R: cur.bot += 1; bad.append("bot")
		if cam.is_position_in_frustum(bp):
			var c := _seg(dp, cp, bp)
			if c.x < R + 0.1 and c.y < 0.95 and dp.distance_to(cp) > 1.0: cur.cover += 1; bad.append("cover")
			if dd < best and dd < 30.0: best = dd; tgt = b
	if tgt:
		var g := _seg(dp, chest, tgt.global_position + Vector3(0, 0.6, 0))
		if g.x < R + 0.25 and g.y > 0.05 and g.y < 0.95: cur.tgt += 1; bad.append("tgt")
	for v in [chest, head]:
		var o := _seg(dp, cp, v)
		if o.x < R + 0.1 and o.y < 0.97: cur.occl += 1; bad.append("occl"); break
	_sq.transform = Transform3D(Basis(), dp)
	_sq.exclude = [pl.get_rid()]
	if not get_viewport().world_3d.direct_space_state.intersect_shape(_sq, 1).is_empty(): cur.clip += 1; bad.append("clip")
	for e in grid.get(Vector2i(floori(dp.x / 8.0), floori(dp.z / 8.0)), []):
		if (e[0] as AABB).has_point(dp) and is_instance_valid(e[1]) and (e[1] as MeshInstance3D).is_visible_in_tree():
			cur.prop += 1; bad.append("prop:" + String((e[1] as Node).get_parent().name)); break
	var hid: bool = not dg.drone.is_visible_in_tree()
	if hid: cur.hid += 1
	if not _on_screen(cam, dp) or hid:
		cur.off += 1; off_t += dt; bad.append("hid" if hid else "off")
		if off_t > 1.5 and off_t - dt <= 1.5: cur.lost += 1
	else:
		off_t = 0.0
		var l := cam.global_transform.affine_inverse() * dp
		var ty := tan(deg_to_rad(cam.fov) * 0.5)
		if absf(l.x / -l.z) > ty * 16.0 / 9.0 * 0.8 or absf(l.y / -l.z) > ty * 0.8: cur.edge += 1
	var dh := dp.distance_to(head)
	cur.dist += dh
	if dh > 3.5: cur.far += 1; bad.append("far")
	if dp.distance_to(cp) < 1.25: cur.lens += 1; bad.append("lens")
	if not bad.is_empty() and worst.size() < 400 and int(cur.n) % 6 == 0:
		worst.append("%.1fs %s rel %s cam %.1fm  local d %s head %s fov %.0f" % [t, ",".join(bad), (dp - head).snapped(Vector3.ONE * 0.1), dp.distance_to(cp),
			(cam.global_transform.affine_inverse() * dp).snapped(Vector3.ONE * 0.1), (cam.global_transform.affine_inverse() * head).snapped(Vector3.ONE * 0.1), cam.fov])

func _report() -> void:
	var n: float = maxf(float(cur.n), 1.0)
	print("[d235] zone %s frames %d | aim %.1f%% tgt %.1f%% occl %.1f%% cover %.1f%% bot %.1f%% clip %.1f%% prop %.1f%% off %.1f%% (hidden %.1f%%) lost %d edge %.1f%% far %.1f%% lens %.1f%% | mean dist %.2f m | lines %d stale %d" % [
		zone, cur.n, 100.0 * cur.aim / n, 100.0 * cur.tgt / n, 100.0 * cur.occl / n, 100.0 * cur.cover / n, 100.0 * cur.bot / n,
		100.0 * cur.clip / n, 100.0 * cur.prop / n, 100.0 * cur.off / n, 100.0 * cur.hid / n, cur.lost, 100.0 * cur.edge / n, 100.0 * cur.far / n, 100.0 * cur.lens / n,
		cur.dist / n, cur.lines, cur.stale])
	print("[d235] zone %s sent away (zip) %d frames, camera lost Vesk %d frames" % [zone, cur.zip, cur.camlost])
	for l in line_log: print("[d235-line] ", zone, " ", l)
	if OS.get_cmdline_user_args().has("--d235-worst"):
		for w in worst: print("[d235-w] ", zone, " ", w)
