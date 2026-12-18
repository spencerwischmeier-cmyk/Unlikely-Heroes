extends RefCounted
## dodge483 (H283, `--no-dodge483`, PC only): Dodger off Vesk's AIM LINE, the line from the lens through the crosshair to
## the bot Vesk is aiming at. dodge464 kept him off the lines to bots that are attacking or telling; this is the line
## the player is looking down.
## Found (et-bot fights, plaza/docks/terrace/gardens/mast_pylon/yard_row, normal and weak, dodge483_log): 3.2% of fight
## frames had him on the aim, nearly all short (0.05-0.3 s) and nearly all "lag": the goal he was flying to was clear,
## his body was not. Not his spot choice (spot 2%) and seldom the fight-floor walls (wall 12%). His fight spot sat beside
## Vesk's head, level with the crosshair, so every sideways swing of Vesk's aim (bot to bot, ~1-2 rad/s) swept the
## crosshair across him before his spring caught up, and when his spot changed side he flew straight through it.
## Fix, in fights only, on his goal (dodger235/dodge464's spot rules kept, this runs after them and the scenery clamps):
##   _band   his goal held above or below the crosshair's level band, on the side his body is on
##   _spot   a goal still on the aim moves to the nearest clear spot in dodge464's picture box
##   _route  if the way from him to his goal crosses the aim, a waypoint round it first
##   _hurry  dodge464's stiffer spring while he is on it or about to be
## Voice, rating, eye colour and difficulty untouched; phone unchanged.
const Device := preload("res://scripts/device.gd")
const D464 := preload("res://scripts/level/dodge464/dodge464.gd")
static var ON := not OS.get_cmdline_user_args().has("--no-dodge483")
static var PC := not Device.phone()
const DR := 0.3                  # Dodger's drawn radius (dodge464's logger)
const RET := 0.06                # the reticle's own size, in half-heights of the picture (about 32 px at 1080p)
const TGT_CONE := 0.2            # a bot is "aimed at" when its centre is this close to the crosshair (half-heights)

## the bot Vesk is aiming at: the one nearest the crosshair (on screen, in front), within TGT_CONE of it plus its size.
## [node, world centre, radius] or []
static func target(cam: Camera3D) -> Array:
	var inv := cam.global_transform.affine_inverse()
	var ty := tan(deg_to_rad(cam.fov) * 0.5)
	var best: Array = []; var bd := INF
	var tree := cam.get_tree()
	for b in tree.get_nodes_in_group("bots") + tree.get_nodes_in_group("boss") + tree.get_nodes_in_group("boss_parts"):
		if not is_instance_valid(b) or b.get("dead") == true or not (b is Node3D): continue
		var c: Vector3 = b.center() if b.has_method("center") else (b as Node3D).global_position + Vector3(0, 0.6, 0)
		var l := inv * c
		if l.z > -1.0: continue
		var r: float = 0.5
		var hr = b.get("hull_r")
		if hr is float: r = maxf(r, hr + 0.15)
		if b.is_in_group("boss"): r = 1.6
		var z := -l.z
		var off := Vector2(l.x, l.y).length() / z            # tan units off the crosshair
		var d := off - r / z
		if d > TGT_CONE * ty: continue
		if d < bd: bd = d; best = [b, c, r]
	return best

## does a body at world point w (radius DR) cover the aim, as the lens sees it? "" | "ret" | "tgt"
## ret: on the crosshair itself (the line from the lens through it); tgt: in front of the aimed bot
static func covers(cam: Camera3D, inv: Transform3D, w: Vector3, tg: Array, m := 0.0) -> String:
	var l := inv * w
	var z := -l.z
	if z < 0.3: return ""
	var ty := tan(deg_to_rad(cam.fov) * 0.5)
	var p := Vector2(l.x, l.y) / z
	if p.length() < (DR + m) / z + RET * ty: return "ret"
	if not tg.is_empty():
		var tl := inv * (tg[1] as Vector3)
		var tz := -tl.z
		if tz > z:
			var tp := Vector2(tl.x, tl.y) / tz
			if p.distance_to(tp) < (DR + m) / z + float(tg[2]) / tz: return "tgt"
	return ""

## dodger_life._goal's last step. pre: the goal before the scenery clamps (Fix354, _clamp); g: after them.
## Records both (the logger sorts covers into spot / wall / lag with them), and with the pass on moves g off the aim.
static var rec := { pre = Vector3.ZERO, goal = Vector3.ZERO, f = -1 }
static var stats := { moved = 0, stuck = 0, hurried = 0, routed = 0, banded = 0 }
static func final(life: Object, head: Vector3, pre: Vector3, g: Vector3) -> Vector3:
	var out := g
	if ON and PC: out = _fix(life, head, g)
	rec.pre = pre; rec.goal = out; rec.f = Engine.get_process_frames()
	return out

const MARGIN := 0.15             # m of air kept between him and the aim (his spring swings ~0.1 m round a still goal)
static var _last := Vector2.ZERO # last offset chosen (m in his picture plane), so he keeps to one side of the aim
static func _fix(life: Object, head: Vector3, g: Vector3) -> Vector3:
	var cr: Node3D = Game.cam
	if cr == null or cr.get("camera") == null or Game.player == null: return g
	var cam: Camera3D = cr.camera
	var inv := cam.global_transform.affine_inverse()
	if float(life.get("fight_k")) < 0.05: return g          # fights only (dodger235's fight spot is on); the rest as before
	var tg := target(cam)
	_hurry(life, cam, inv, tg)
	return _route(life, cam, inv, tg, head, _spot(life, cam, inv, tg, head, g))

## his goal itself on the aim (his spot rules, or the scenery clamps, put it there): the nearest clear spot in the picture
static func _spot(life: Object, cam: Camera3D, inv: Transform3D, tg: Array, head: Vector3, g: Vector3) -> Vector3:
	var xf := cam.global_transform
	var gl := inv * g
	var zd := -gl.z
	if zd < 0.8: return g
	g = _band(life, cam, inv, head, g)
	gl = inv * g
	zd = -gl.z
	if zd < 0.8: return g
	if covers(cam, inv, g, tg, MARGIN) == "": _last = _last.move_toward(Vector2.ZERO, 0.05); return g
	var ths: Array = D464.threats(Game.player.get_tree())
	var ty := tan(deg_to_rad(cam.fov) * 0.5)
	var sz := cam.get_viewport().get_visible_rect().size
	var tx := ty * (sz.x / sz.y if sz.y > 1.0 else 16.0 / 9.0)
	var right: Vector3 = life.call("_right")
	var fwd := Vector3(right.z, 0, -right.x)
	var pl: Node3D = Game.player
	var lens := cam.global_position
	var p0 := Vector2(gl.x, gl.y)
	var cands: Array = []           # [cost, world point]
	for i in 16:
		var a := TAU * i / 16.0
		for m: float in [0.35, 0.6, 0.9, 1.25, 1.65]:
			var off := Vector2(cos(a), sin(a)) * m
			var q := p0 + off
			if absf(q.x) > D464.BOX_X * tx * zd or absf(q.y) > D464.BOX_Y * ty * zd: continue   # dodge464's picture box
			var w := xf * Vector3(q.x, q.y, -zd)
			if covers(cam, inv, w, tg, MARGIN) != "": continue
			if not D464._ok(life, w, head, pl, lens, right, fwd): continue   # Vesk's sight line, the muzzle ray, face, lens
			cands.append([m + 0.5 * off.distance_to(_last) + 10.0 * _threat_n(inv, w, ths), w, off])
	if cands.is_empty(): stats.stuck += 1; return g
	cands.sort_custom(func(x, y): return x[0] < y[0])
	for k in mini(cands.size(), 4):   # the scenery clamps last (as dodger_life does), then still off the aim?
		var w2: Vector3 = life.call("_clamp", head, cands[k][1])
		if covers(cam, inv, w2, tg, MARGIN * 0.5) != "": continue
		_last = cands[k][2]; stats.moved += 1
		return w2
	stats.stuck += 1
	return g

## the crosshair's band: Vesk's aim mostly swings sideways (bot to bot), and the crosshair sweeps along a level band
## through the picture; his fight spot beside Vesk's head sat in that band, so each swing toward his side carried the
## crosshair across him before his spring caught up (the logger's "lag" covers, his goal clear). In fights his goal is
## kept above or below the band (by the crosshair disc plus MARGIN and a little), on the side his body is on (else the
## last side), the other side if that is out of frame or on a sight line; as it was when neither works.
static var _side := 0.0
static func _band(life: Object, cam: Camera3D, inv: Transform3D, head: Vector3, g: Vector3) -> Vector3:
	var gl := inv * g
	var zd := -gl.z
	var ty := tan(deg_to_rad(cam.fov) * 0.5)
	var h := DR + MARGIN + RET * ty * zd + 0.1
	if absf(gl.y) >= h: _side = signf(gl.y); return g
	var first := _side if _side != 0.0 else (signf(gl.y) if gl.y != 0.0 else 1.0)
	var dn: Node = life.get("d")
	var dr: Node3D = dn.get("drone") if dn else null
	if dr != null:                       # the side his body is on, so he doesn't cross the band to get there
		var dy := (inv * dr.global_position).y
		if absf(dy) > 0.15: first = signf(dy)
	var xf := cam.global_transform
	var right: Vector3 = life.call("_right")
	for sd: float in [first, -first]:
		if h > D464.BOX_Y * ty * zd: continue
		var w := xf * Vector3(gl.x, sd * h, -zd)
		if not D464._ok(life, w, head, Game.player, cam.global_position, right, Vector3(right.z, 0, -right.x)): continue
		var w2: Vector3 = life.call("_clamp", head, w)
		if absf((inv * w2).y) < h - 0.1: continue                   # the scenery pushed it back into the band
		_side = sd; stats.banded += 1
		return w2
	return g

## dodge464's threats he would cover from point w (discs, nearer the lens than the threat)
static func _threat_n(inv: Transform3D, w: Vector3, ths: Array) -> int:
	var l := inv * w
	var z := -l.z
	if z < 0.3: return 0
	var p := Vector2(l.x, l.y) / z
	var n := 0
	for th in ths:
		var tl := inv * (th[0] as Vector3)
		var tz := -tl.z
		if tz <= z: continue
		if p.distance_to(Vector2(tl.x, tl.y) / tz) < (DR + 0.05) / z + float(th[1]) / tz: n += 1
	return n

## he is on the aim now (or will be in a few frames): stiffen his spring this frame (dodge464's hurry, dodger_life reads it)
static func _hurry(life: Object, cam: Camera3D, inv: Transform3D, tg: Array) -> void:
	var dn: Node = life.get("d")
	var dr: Node3D = dn.get("drone") if dn else null
	if dr == null: return
	var p := dr.global_position
	var vel = dn.get("vel")
	if vel is Vector3: p += (vel as Vector3) * 0.08
	if covers(cam, inv, p, tg) == "" and covers(cam, inv, dr.global_position, tg) == "": return
	D464._hurry_f = Engine.get_process_frames(); stats.hurried += 1

## his way to a clear goal crosses the aim (the logger: most aim covers were this, "lag": the goal clear, he on his way to
## it on the far side of the crosshair, mostly while the camera turns and his spot swings across the picture with it).
## In his picture plane (at his depth) the crosshair ray and the aimed bot are discs; if the straight line from him to
## his goal passes through one, he flies to a waypoint round its edge instead (the side his line passes on, or the
## other if that side is out of frame, in scenery or on a sight line), and on to the goal once the line is clear.
static func _route(life: Object, cam: Camera3D, inv: Transform3D, tg: Array, head: Vector3, g: Vector3) -> Vector3:
	var dn: Node = life.get("d")
	var dr: Node3D = dn.get("drone") if dn else null
	if dr == null: return g
	var dl := inv * dr.global_position
	var zd := -dl.z
	if zd < 0.8: return g
	var gl := inv * g
	if -gl.z < 0.3: return g
	var ty := tan(deg_to_rad(cam.fov) * 0.5)
	var dp := Vector2(dl.x, dl.y)
	var gp := Vector2(gl.x, gl.y) * (zd / -gl.z)
	var discs: Array = [[Vector2.ZERO, DR + MARGIN + RET * ty * zd]]
	if not tg.is_empty():
		var tl := inv * (tg[1] as Vector3)
		if -tl.z > zd: discs.append([Vector2(tl.x, tl.y) * (zd / -tl.z), DR + MARGIN + float(tg[2]) * zd / -tl.z])
	for dc in discs:
		var c: Vector2 = dc[0]; var r: float = dc[1]
		var seg := gp - dp
		var t := clampf((c - dp).dot(seg) / maxf(seg.length_squared(), 1e-6), 0.0, 1.0)
		var q := dp + seg * t
		if q.distance_to(c) >= r: continue
		if gp.distance_to(c) < r: continue                       # the goal itself is on it (_spot found nowhere clear)
		if t <= 0.0 and (gp - c).dot(dp - c) > 0.0: continue     # on it, but the goal is on his side: straight out is fine
		var n := q - c
		if n.length() < 0.02: n = Vector2(-seg.y, seg.x)
		if n.length() < 0.02: n = Vector2.UP
		n = n.normalized()
		var w := _waypoint(life, cam, inv, head, c, n, r, zd, g)
		if w == Vector3.INF: w = _waypoint(life, cam, inv, head, c, -n, r, zd, g)
		if w == Vector3.INF: return g
		stats.routed += 1
		return w
	return g

## a point round the disc's edge (c, r, in his picture plane at depth zd) on side n, in frame, clamped to the scenery
## and clear of the sight lines; INF if not
static func _waypoint(life: Object, cam: Camera3D, inv: Transform3D, head: Vector3, c: Vector2, n: Vector2, r: float, zd: float, g: Vector3) -> Vector3:
	var xf := cam.global_transform
	var ty := tan(deg_to_rad(cam.fov) * 0.5)
	var sz := cam.get_viewport().get_visible_rect().size
	var tx := ty * (sz.x / sz.y if sz.y > 1.0 else 16.0 / 9.0)
	var q := c + n * (r + 0.3)
	if absf(q.x) > D464.BOX_X * tx * zd or absf(q.y) > D464.BOX_Y * ty * zd: return Vector3.INF
	var w := xf * Vector3(q.x, q.y, -zd)
	var right: Vector3 = life.call("_right")
	if not D464._ok(life, w, head, Game.player, cam.global_position, right, Vector3(right.z, 0, -right.x)): return Vector3.INF
	var w2: Vector3 = life.call("_clamp", head, w)
	if w2.distance_to(w) > 0.25: return Vector3.INF
	return w2
