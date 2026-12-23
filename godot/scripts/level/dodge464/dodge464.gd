extends RefCounted
## dodge464 (`--no-dodge464`, PC only): Dodger stays off the lens's line to an enemy that is attacking or telling.
## dodger235 gave Dodger a fight spot beside Vesk, inside the picture, and dodger_life keeps him out of the lens's
## sight line to Vesk and out of the crosshair ray. Nothing kept him off the line to a THREAT: a hornet aiming from
## above and behind Vesk's shoulder, its aim line, a fusing roller, the Chief revving, the crane's tell. Dodger flies
## at Vesk's head height a metre or so to his side, which is right where a hornet up and to that side shows on screen
## (hornet456 found 2 of its 5 weak hornet frames were Dodger's white shell in front of the hornet).
## clear(): for every threat (a bot the HUD counts as winding up: aiming, fusing, Chief rev, a shot in flight, the
## crane's tells) the goal is pushed out of a cone from the lens to the bot, as wide as the bot plus Dodger, and out of
## thin cones to three points of a hornet's aim line. It runs before dodger_life's own Vesk sight-line clear, so Vesk
## stays the first thing kept in view, and before the lens/face/wall clamps, so they all still win. dodger235's spot
## keeps him in the picture: the push is at most the threat's size, sideways to the line, on the side he's already on.
## final() (after all of dodger_life's clamps, before the wall clamps): the helper's runs showed clear() alone left the
## aim-line cover time where it was (dodger235's spot and the later clamps put him back, and his spring lags ~1 m when
## the fight camera swings), so the goal that comes out of the clamps is checked again, in the picture plane at his
## depth, against every threat, every hornet's line (and the line it is about to aim, AIM_LEAD), and every live bot
## near Vesk; if it covers one it slides to the nearest spot that covers none inside the picture box and off Vesk's
## sight line, the crosshair ray, his face and the lens. While he is still in front, hurry_k() stiffens his spring.
## Voice, ratings and eye colour are untouched; so is what any bot does.
const Device := preload("res://scripts/device.gd")
static var ON := not OS.get_cmdline_user_args().has("--no-dodge464")
static var PC := not Device.phone()
const DR := 0.3 + 0.2            # Dodger's radius plus a margin
const LINE_R := 0.25             # an aim line point's own size
const AIM_LEAD := 0.95 + 0.45    # a hornet's aim shows at fire_t 0.95 (enemy_hornet AIM_T): count its line this early

## the threats this frame: [world point, radius]
## strict: only what is attacking or telling right now (the logger's measure); otherwise every hornet counts too
static func threats(tree: SceneTree, strict := false) -> Array:
	var out: Array = []
	var hud: Node = Game.hud
	var list: Array = tree.get_nodes_in_group("bots")
	var boss := tree.get_first_node_in_group("boss")
	for b in list:
		if not is_instance_valid(b) or b.get("dead") or not (b is Node3D): continue
		# a hornet counts all the time, not just while it aims: Dodger flies at its height, and his spring takes ~0.25 s
		# to move, so waiting for the aim to start left him in front for the first part of the tell
		var hornet: bool = b.get("flier") == true
		if (strict or not hornet) and (hud == null or not hud.has_method("_winding_up") or not hud._winding_up(b)): continue
		var c: Vector3 = b.center() if b.has_method("center") else (b as Node3D).global_position + Vector3(0, 0.6, 0)
		var r: float = 0.5
		var hr = b.get("hull_r")
		if hr is float: r = maxf(r, hr + 0.15)
		out.append([c, r])
		if b.get("aiming") == true and b.get("aim_at") is Vector3:
			var to: Vector3 = b.get("aim_at")
			for f in [0.3, 0.55, 0.8]: out.append([c.lerp(to, f), LINE_R, c, to])
		elif not strict and hornet and Game.player and float(b.get("fire_t") if b.get("fire_t") != null else 9.0) < AIM_LEAD:
			# about to aim: its line will run to Vesk's middle (enemy_hornet's hero_c), so he is off it before it shows
			var to2: Vector3 = Game.player.global_position + Vector3(0, 0.9, 0)
			for f in [0.3, 0.55, 0.8]: out.append([c.lerp(to2, f), LINE_R, c, to2])
	if boss is Node3D and preload("res://scripts/level/boss439/boss439.gd").winding(boss):
		out.append([boss.call("center"), 1.6])
		var m: Node3D = boss.get("magnet")
		if m: out.append([m.global_position, 1.2])
	elif not strict: out.append_array(preload("res://scripts/level/f855/f855.gd").parts(tree))   # f855: and between its attacks, so he is off it before the next one starts
	if not strict: out.append_array(preload("res://scripts/level/dodger497/dodger497.gd").extra())   # dodger497: and off the next hook, the landing spot and the rail ahead
	if not strict: out.append_array(preload("res://scripts/level/dodger498/dodger498.gd").extra())   # dodger498: and off a City Run's next ring
	return out

## the follow goal, off every lens-to-threat line (called from dodger_life._goal, before its Vesk sight-line clear)
static func clear(life: Object, g: Vector3) -> Vector3:
	if not ON or not PC: return g
	var cam: Node3D = Game.cam
	if cam == null or cam.get("camera") == null: return g
	var c: Vector3 = (cam.camera as Camera3D).global_position
	var right: Vector3 = life.call("_right")
	var side: float = life.get("side")
	var inv := (cam.camera as Camera3D).global_transform.affine_inverse()
	var segs := {}
	for th in threats(Game.player.get_tree()):
		if (th as Array).size() > 2:                    # an aim line: once per line, as a whole segment (below)
			var key := str(th[2])
			if not segs.has(key): segs[key] = true; g = _off_segment(cam.camera as Camera3D, inv, g, th[2], th[3], right * side)
			continue
		var p: Vector3 = th[0]
		var s := p - c
		var l2 := s.length_squared()
		if l2 < 1.0: continue
		var u := (g - c).dot(s) / l2
		if u <= 0.05 or u >= 0.97: continue          # behind the lens, or beyond the threat (he doesn't hide it then)
		var cp := c + s * u
		var rad: float = DR + 0.05 + (float(th[1]) + 0.15) * u     # his size, plus the threat's as it looks at his depth
		var n := g - cp
		n = n - s * (n.dot(s) / l2)
		var dist := n.length()
		if dist < rad:
			if dist < 0.02: n = right * side
			g = cp + n.normalized() * rad
			stats.pushed += 1
	return g

## off an aim line as Dodger sees it from the lens: in the picture plane at his own depth, the part of the line that is
## further from the lens than he is; pushed straight out from the line, on the side he is on
static func _off_segment(cam: Camera3D, inv: Transform3D, g: Vector3, a: Vector3, b: Vector3, fallback: Vector3) -> Vector3:
	var gl := inv * g
	var zd := -gl.z
	if zd < 0.5: return g
	var al := inv * a; var bl := inv * b
	var za := -al.z; var zb := -bl.z
	if maxf(za, zb) <= zd + 0.3: return g               # the line is all in front of him: he can't hide it
	# clip to the part behind him
	if za < zd + 0.3: al = al.lerp(bl, clampf((zd + 0.3 - za) / maxf(zb - za, 0.001), 0.0, 1.0))
	elif zb < zd + 0.3: bl = bl.lerp(al, clampf((zd + 0.3 - zb) / maxf(za - zb, 0.001), 0.0, 1.0))
	if -al.z < 0.1 or -bl.z < 0.1: return g
	var pa := Vector2(al.x, al.y) / -al.z * zd
	var pb := Vector2(bl.x, bl.y) / -bl.z * zd
	var pg := Vector2(gl.x, gl.y)
	var ab := pb - pa
	var u := clampf((pg - pa).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
	var q := pa + ab * u
	var n := pg - q
	var rad := DR + 0.05 + LINE_R
	if n.length() >= rad: return g
	if n.length() < 0.02:
		var fl := inv.basis * fallback
		n = Vector2(fl.x, fl.y) if Vector2(fl.x, fl.y).length() > 0.01 else Vector2(ab.y, -ab.x)
	var np := q + n.normalized() * rad
	stats.pushed += 1
	return cam.global_transform * Vector3(np.x, np.y, gl.z)

## after dodger_life's own clamps (Vesk's sight line, the crosshair ray, lens, face): clear() runs first and
## dodger235's fight spot plus those clamps can put him straight back in front of a threat (the helper's runs: aim-line
## cover time didn't move, the Chief deck got worse). So, last of all, if the goal still covers a threat as the lens
## sees it, slide it in the picture plane at his own depth to the nearest spot that covers nothing and still keeps every
## one of those rules: inside the picture (dodger235's box, a touch wider), off Vesk's sight line, off the crosshair
## ray, off his face and the lens. No such spot: the one that covers the fewest. Walls (fix354, _clamp) still come after.
const BOX_X := 0.66              # of the half-width (dodger235 keeps 0.62)
const BOX_Y := 0.6               # of the half-height, up and down
const FACE_MIN := 0.78           # dodger_life's FACE_MIN, LENS_MIN and R
const LENS_MIN := 1.7
const BODY_R := 0.3
static var _last := Vector2.ZERO # last offset chosen (m in his picture plane), so he holds one way round a threat
static func final(life: Object, head: Vector3, g: Vector3) -> Vector3:
	var r := _final(life, head, g)
	stats.goal = r; stats.goal_f = Engine.get_process_frames()
	return r

static func _final(life: Object, head: Vector3, g: Vector3) -> Vector3:
	if not ON or not PC or Game.player == null: return g
	var cr: Node3D = Game.cam
	if cr == null or cr.get("camera") == null: return g
	var cam: Camera3D = cr.camera
	var xf := cam.global_transform
	var inv := xf.affine_inverse()
	var gl := inv * g
	var zd := -gl.z
	if zd < 0.8: return g
	# the threats, flattened into his picture plane: discs [x, y, rad] and segments [ax, ay, bx, by, rad]
	var discs: Array = []; var segs: Array = []; var seen := {}
	for th in threats(Game.player.get_tree()):
		if (th as Array).size() > 2:
			var key := str(th[2])
			if seen.has(key): continue
			seen[key] = true
			var al := inv * (th[2] as Vector3); var bl := inv * (th[3] as Vector3)
			var za := -al.z; var zb := -bl.z
			if maxf(za, zb) <= zd: continue                 # all in front of him
			if za < zd: al = al.lerp(bl, clampf((zd - za) / maxf(zb - za, 0.001), 0.0, 1.0))
			elif zb < zd: bl = bl.lerp(al, clampf((zd - zb) / maxf(za - zb, 0.001), 0.0, 1.0))
			if -al.z < 0.1 or -bl.z < 0.1: continue
			var pa := Vector2(al.x, al.y) / -al.z * zd; var pb := Vector2(bl.x, bl.y) / -bl.z * zd
			segs.append([pa, pb, DR + LINE_R])
		else:
			var pl := inv * (th[0] as Vector3)
			if -pl.z <= zd + 0.1: continue                  # in front of him or level: he doesn't hide it
			discs.append([Vector2(pl.x, pl.y) / -pl.z * zd, DR + 0.05 + float(th[1]) * zd / -pl.z])
	# and every other live bot near Vesk: a roller that starts to fuse, a crew that starts to march, a shot that leaves
	# a bot all start without warning, and his spring can't get clear in time (paired runs: "bot" covers doubled when
	# only the bots already winding up were kept clear, as the new spot was often in front of the next one)
	var pp := Game.player.global_position
	for b in Game.player.get_tree().get_nodes_in_group("bots"):
		if not is_instance_valid(b) or b.get("dead") or not (b is Node3D) or (b as Node3D).global_position.distance_to(pp) > 30.0: continue
		if b.get("flier") == true: continue                 # hornets are in threats() already
		var c: Vector3 = b.center() if b.has_method("center") else (b as Node3D).global_position + Vector3(0, 0.6, 0)
		var bl := inv * c
		if -bl.z <= zd + 0.1: continue
		var hr = b.get("hull_r")
		var rr: float = maxf(0.5, hr + 0.15) if hr is float else 0.5
		discs.append([Vector2(bl.x, bl.y) / -bl.z * zd, DR + 0.05 + rr * zd / -bl.z])
	if discs.is_empty() and segs.is_empty(): _last = Vector2.ZERO; return g
	var p0 := Vector2(gl.x, gl.y)
	var n0 := _hits(p0, discs, segs)
	if n0 == 0: _last = _last.move_toward(Vector2.ZERO, 0.05); return _hurry(life, inv, zd, g, discs, segs)
	var ty := tan(deg_to_rad(cam.fov) * 0.5)
	var sz := cam.get_viewport().get_visible_rect().size
	var tx := ty * (sz.x / sz.y if sz.y > 1.0 else 16.0 / 9.0)
	var right: Vector3 = life.call("_right")
	var fwd := Vector3(right.z, 0, -right.x)
	var pl3: Node3D = Game.player
	var best := Vector2.ZERO; var best_c := 10.0 * n0 + 0.5 * _last.length()
	for i in 16:
		var a := TAU * i / 16.0
		for m: float in [0.3, 0.55, 0.8, 1.1, 1.45, 1.85]:
			var off := Vector2(cos(a), sin(a)) * m
			var c := m + 0.5 * off.distance_to(_last)
			if c >= best_c: continue
			var q := p0 + off
			if absf(q.x) > BOX_X * tx * zd or absf(q.y) > BOX_Y * ty * zd: continue
			var w := xf * Vector3(q.x, q.y, -zd)
			if not _ok(life, w, head, pl3, cam.global_position, right, fwd): continue
			c += 10.0 * _hits(q, discs, segs)
			if c < best_c: best_c = c; best = off
	if best == Vector2.ZERO: stats.stuck += 1; return g
	_last = best; stats.moved += 1
	return _hurry(life, inv, zd, xf * Vector3(p0.x + best.x, p0.y + best.y, -zd), discs, segs)

## he is still in front of a threat (the goal is clear, but his spring takes ~0.25 s and more to get there, and the
## fight camera's swings move the spot by a metre or two: the logger found nearly every cover frame left was this):
## dodger_life's follow stiffens his spring by hurry_k() this frame, so he gets out about twice as fast. (Aiming past
## the goal instead pushed him out of the picture.)
const HURRY_K := 45.0
static var _hurry_f := -1
static func hurry_k() -> float:
	return HURRY_K if ON and PC and _hurry_f == Engine.get_process_frames() else 0.0

static func _hurry(life: Object, inv: Transform3D, zd: float, g: Vector3, discs: Array, segs: Array) -> Vector3:
	var dn: Node = life.get("d")
	var dr: Node3D = dn.get("drone") if dn else null
	if dr == null: return g
	var p := dr.global_position
	var vel = dn.get("vel")
	if vel is Vector3: p += (vel as Vector3) * 0.08             # where he'll be a few frames on
	var pl := inv * p
	if -pl.z < 0.5: return g
	if _hits(Vector2(pl.x, pl.y) / -pl.z * zd, discs, segs) == 0: return g
	stats.hurried += 1; _hurry_f = Engine.get_process_frames()
	return g

static func _hits(q: Vector2, discs: Array, segs: Array) -> int:
	var n := 0
	for d in discs: if q.distance_to(d[0]) < float(d[1]): n += 1
	for s in segs:
		var pa: Vector2 = s[0]; var ab: Vector2 = s[1] - pa
		var u := clampf((q - pa).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
		if q.distance_to(pa + ab * u) < float(s[2]): n += 1
	return n

## dodger_life's own rules for a goal (its _goal / _clear_view numbers): not on Vesk's sight line, not across the
## crosshair ray, not in his face, not up against the lens
static func _ok(_life: Object, w: Vector3, head: Vector3, pl: Node3D, c: Vector3, right: Vector3, fwd: Vector3) -> bool:
	if w.distance_to(head) < FACE_MIN or w.distance_to(c) < LENS_MIN: return false
	var rel := w - head
	var ahead := rel.dot(fwd)
	if ahead > 0.0 and ahead < 14.0 and absf(rel.dot(right)) < 0.7: return false
	var r := BODY_R
	for j in 2:
		var v := pl.global_position + Vector3(0, 0.9 if j == 0 else 1.6, 0)
		var s := v - c
		var l2 := s.length_squared()
		if l2 < 0.01: continue
		var u := clampf((w - c).dot(s) / l2, 0.0, 1.0)
		if u <= 0.02 or u >= 1.0: continue
		if w.distance_to(c + s * u) < r + 0.15 + 0.45 * u: return false
	return true

static var stats := { pushed = 0, moved = 0, stuck = 0, hurried = 0, goal = Vector3.ZERO, goal_f = -1 }   # goal: the last final() result (the logger checks it)
