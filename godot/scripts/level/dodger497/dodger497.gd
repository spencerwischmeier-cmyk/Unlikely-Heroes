extends RefCounted
## dodger497 (`--no-dodger497` = off, PC only): Dodger never in the way. dodge464 and dodge483 choose spots that are clear; in fights
## his body was seldom on them (0.7-1 m behind, on the way from one to the next, in front of what the rules kept him off).
##   carry   he turns round Vesk with the view          stiff   a stiffer spring while he is well off his spot
##   settle  he keeps a clear spot, no hopping about    _slip   his body in front of a bot: across it quicker
##   extra   the next hook, the landing spot and the rail ahead are things to stay off, like a bot about to attack
## The first four work in fights, on swings and on rails only (_k); `extra` also on any jump or fall. Logger and A/B: dodger497_log.gd. He never uses his eye colour here.
const D464 := preload("res://scripts/level/dodge464/dodge464.gd")
const D483 := preload("res://scripts/level/dodge483/dodge483.gd")
const Device := preload("res://scripts/device.gd")
static var ON := not OS.get_cmdline_user_args().has("--no-dodger497")
static var PC := not Device.phone()
const GRAV := 28.0               # player.gd GRAV, SWING_T, RELEASE
const SWING_T := 1.05
const RELEASE := 0.8
const LAND_R := 0.8              # m round the landing spot
const HOOK_R := 0.75             # the hook's ring
const LINE_R := 0.35             # a point of the rail ahead

## what the player is looking for while Vesk moves: [world point, radius, kind]. Worked out once a frame.
##   hook   the hook the press would take now (player.hook_target), and on a swing the next one ahead
##   land   where Vesk comes down: his fall followed to the floor (on a swing, the fall from where he will let go)
##   line   the rail 6, 10 and 15 m ahead, and its end ("land") once that is within 25 m
static var _f := -1
static var _m: Array = []
static func marks(pl: Node3D) -> Array:
	var f := Engine.get_process_frames()
	if f == _f: return _m
	_f = f; _m = []
	if pl.get("riding") == true and pl.get("rail") is Dictionary and pl.rail.has("path"):
		var r: Dictionary = pl.rail
		for a: float in [6.0, 10.0, 15.0]:
			var u: float = float(pl.rail_off) + a * float(pl.rail_dir)
			if u > 0.0 and u < float(r.length): _m.append([r.path.to_global(r.curve.sample_baked(u)), LINE_R, "line"])
		var left: float = float(r.length) - pl.rail_off if pl.rail_dir > 0.0 else pl.rail_off
		if left < 25.0: _m.append([r.path.to_global(r.curve.sample_baked(r.length if pl.rail_dir > 0.0 else 0.0)), LAND_R, "land"])
		return _m
	var sw: Node3D = pl.get("swing_hook")
	var tg: Node3D = pl.get("hook_target")
	if tg != null and tg != sw and is_instance_valid(tg): _m.append([tg.global_position, HOOK_R, "hook"])
	if pl.grounded: return _m
	var p := pl.global_position
	var v: Vector3 = pl.velocity
	if sw != null:
		var N := sw.global_position
		var dir: Vector3 = pl.swing_dirv
		if tg == null or tg == sw:
			var best: Node3D = null; var bd := 24.0
			for h in Game.level.hooks:
				if h == sw: continue
				var to: Vector3 = h.global_position - N
				if to.length() < bd and Vector3(to.x, 0, to.z).dot(dir) > 2.0: bd = to.length(); best = h
			if best: _m.append([best.global_position, HOOK_R, "hook"])
		var k := maxf(RELEASE, float(pl.swing_t) / SWING_T)
		var th: float = -pl.swing_A * cos(PI * k)
		var L: float = pl.swing_L
		p = N + dir * L * sin(th) + Vector3(0, -L * cos(th), 0)
		var sp := minf(16.0, L * pl.swing_A * PI / SWING_T * sin(PI * k))
		v = dir * (cos(th) * sp + 2.0) + Vector3(0, sin(th) * sp + 4.0, 0)
	elif v.y > -3.0 and int(pl.jumps) < 1: return _m         # (stepping off a kerb)
	var q := PhysicsRayQueryParameters3D.new(); q.collision_mask = 1; q.exclude = [(pl as CollisionObject3D).get_rid()]
	var sp3 := pl.get_world_3d().direct_space_state
	for i in 22:
		var np := p + v * 0.09
		v.y -= GRAV * 0.09 * (0.7 if absf(v.y) < 2.5 else 1.25 if v.y < 0.0 else 1.0)
		q.from = p + Vector3(0, 0.3, 0); q.to = np + Vector3(0, 0.05, 0)
		var h := sp3.intersect_ray(q)
		if not h.is_empty():
			if h.normal.y > 0.6: _m.append([h.position, LAND_R, "land"]); break
			v.x = 0.0; v.z = 0.0
			np = Vector3(p.x, np.y, p.z)
		p = np
	return _m

## how deep a body of radius r at w covers a mark, as the lens sees it (0 = clear), 1 = right over it
static func covers(inv: Transform3D, w: Vector3, m: Array, r := 0.3) -> float:
	var l := inv * w; var z := -l.z
	var tl := inv * (m[0] as Vector3); var tz := -tl.z
	if z < 0.3 or tz <= z + 0.2: return 0.0
	var gap := (Vector2(l.x, l.y) / z).distance_to(Vector2(tl.x, tl.y) / tz)
	var lim: float = r / z + float(m[1]) / tz * 0.6                 # (a sliver over the rim is not in the way)
	return clampf(1.0 - gap / lim, 0.0, 1.0)

## dodge464.threats(): the marks as things to stay off (its clear / final / hurry rules do the rest, in the picture)
static func extra() -> Array:
	if not ON or not PC or Game.player == null: return []
	return marks(Game.player).map(func(m): return [m[0], m[1]])

## his spot turns with the view: a flick from one bot to the next swings it round Vesk by 1-3 m in a few tenths of a second. His spring
## (0.2-0.3 s behind) left his body between the lens and the fight on the way, large and in front of the bots the player turned to.
## In a fight, on a swing and on a rail he is carried round Vesk with most of the view's turn, so he keeps his place in the picture and
## the spring only has the rest to do; and he is fed the last of Vesk's own speed, so he doesn't trail back toward the lens on a run.
const TURN := 0.8                # share of the view's turn he is carried by
const RUN := 0.13                # share of Vesk's speed fed to his spring, on top of dodger_life's 0.85
const MAX := 14.0                # m/s the carry may move him
static var _k := 0.0
static var _yaw := INF
static var _yf := -9
static func carry(life: Object, p: Vector3, head: Vector3, pl: Node3D, dt: float) -> Vector3:
	if not ON or not PC or dt <= 0.0 or Game.cam == null or Game.cam.get("camera") == null: return Vector3.ZERO
	var want := maxf(float(life.get("fight_k")), 1.0 if pl.get("riding") == true or pl.get("swing_hook") != null else 0.0)
	_k = move_toward(_k, want, dt * 3.0)
	var z: Vector3 = (Game.cam.camera as Camera3D).global_basis.z
	var yaw := atan2(z.x, z.z)
	var f := Engine.get_process_frames()
	var dy := angle_difference(_yaw, yaw) if f == _yf + 1 else 0.0
	_yaw = yaw; _yf = f
	if _k <= 0.0 or absf(dy) > 0.6: return Vector3.ZERO           # (a cut or a respawn turns the view at once)
	var rel := p - head
	if rel.length() > 3.5: return Vector3.ZERO
	return ((rel.rotated(Vector3.UP, dy * TURN * _k) - rel) + _slip(p) * dt).limit_length(MAX * dt)

## his body, on the way to its spot, in front of a bot: across it quicker, toward the spot (or straight off it, if the spot is no help)
const SLIP := 7.0                # m/s
static func _slip(p: Vector3) -> Vector3:
	var cam: Camera3D = Game.cam.camera
	var inv := cam.global_transform.affine_inverse()
	var l := inv * p
	if l.z > -0.3: return Vector3.ZERO
	var best := 0.0; var at := Vector3.ZERO
	for b in Game.player.get_tree().get_nodes_in_group("bots"):
		if not is_instance_valid(b) or b.get("dead") == true or not (b is Node3D) or (b as Node3D).global_position.distance_squared_to(p) > 900.0: continue
		var c: Vector3 = b.center() if b.has_method("center") else (b as Node3D).global_position + Vector3(0, 0.6, 0)
		var k := covers(inv, p, [c, 0.9], 0.45)
		if k > best: best = k; at = inv * c
	for q in preload("res://scripts/level/f855/f855.gd").parts(Game.player.get_tree()):   # f855: the Crane Bot is not in "bots"
		var k := covers(inv, p, q, 0.45)
		if k > best: best = k; at = inv * (q[0] as Vector3)
	if best <= 0.0: return Vector3.ZERO
	var from := Vector2(l.x, l.y) - Vector2(at.x, at.y) * (l.z / at.z)          # his offset from the bot's line, at his own depth
	var g := inv * (D483.rec.goal as Vector3 if D483.rec.get("goal") is Vector3 else p)
	var to := Vector2(g.x - l.x, g.y - l.y)
	var dir := to.normalized() if to.length() > 0.35 else (from.normalized() if from.length() > 0.02 else Vector2.UP * -1.0)
	var out := cam.global_basis * Vector3(dir.x, dir.y, 0) * SLIP * minf(best * 3.0, 1.0) * _k
	for y: float in [0.6, 1.1, 1.6]:                                             # (never across Vesk for it)
		if covers(inv, p + out * 0.05, [Game.player.global_position + Vector3(0, y, 0), 0.2]) > 0.0: return Vector3.ZERO
	return out

## the spring itself: stiffer in a fight while he is well off his spot (time to get there 0.25 -> 0.15 s)
const STIFF := 90.0
static func stiff(off: float, dt: float) -> float:
	if not ON or not PC: return 0.0
	return minf(STIFF, 0.2 / maxf(dt * dt, 1e-5)) * _k * clampf((off - 0.25) / 0.6, 0.0, 1.0)

static func feed(pl: Node3D) -> Vector3: return pl.velocity * RUN * _k if ON and PC else Vector3.ZERO

## he keeps a good spot. The fight rules (dodger235, 464, 483) each move his spot off something, and as bots and the crosshair move
## they hand it back and forth: it jumped over half a metre about every third of a second, and he spent the fight 0.7-1 m behind
## it, crossing in front of what the rules were keeping him off. Now a new spot is taken when the one he has gets in the way of
## something (_clean), or once the new one has stayed put for STEADY s. The kept spot is held in the view, beside Vesk's head.
const NEAR := 0.35               # m: a spot this close to his is the same spot, moving
const STEADY := 0.5              # s
const DEEP := 1.75               # m from the lens, so he doesn't fill the picture
static var _held := Vector3.INF  # from Vesk's head, in the view's own axes (right, up, back), flat
static var _cand := Vector3.INF
static var _cand_t := 0.0
static var kept := [0, 0]        # frames a jump was held off, taken
static func settle(life: Object, head: Vector3, g: Vector3, dt: float) -> Vector3:
	if not ON or not PC or _k < 0.5 or float(life.get("hide_k")) > 0.05: _held = Vector3.INF; return g
	var cam: Camera3D = Game.cam.camera
	var bz := cam.global_basis.z
	var B := Basis(Vector3.UP, atan2(bz.x, bz.z))
	var n := B.inverse() * (g - head)
	if _held == Vector3.INF or n.distance_to(_held) < NEAR: _held = n; _cand = Vector3.INF; return g
	if _cand == Vector3.INF or n.distance_to(_cand) > NEAR: _cand = n; _cand_t = 0.0
	_cand_t += dt
	var w: Vector3 = head + B * _held
	if _cand_t < STEADY and _clean(life, cam, head, w):
		var w2: Vector3 = life.call("_clamp", head, w)
		if w2.distance_to(w) < 0.1: kept[0] += 1; D483.rec.goal = w2; return w2
	kept[1] += 1
	_held = n; _cand = Vector3.INF
	return g

## nothing of the player's behind this spot: not a live bot, a warning or its aim line, the crosshair, the marks, or Vesk
static func _clean(life: Object, cam: Camera3D, head: Vector3, w: Vector3) -> bool:
	var inv := cam.global_transform.affine_inverse()
	var l := inv * w; var z := -l.z
	var ty := tan(deg_to_rad(cam.fov) * 0.5)
	var sz := cam.get_viewport().get_visible_rect().size
	var tx := ty * (sz.x / sz.y if sz.y > 1.0 else 16.0 / 9.0)
	if z < DEEP or absf(l.x) > D464.BOX_X * tx * z or absf(l.y) > D464.BOX_Y * ty * z: return false
	var right: Vector3 = life.call("_right")
	if not D464._ok(life, w, head, Game.player, cam.global_position, right, Vector3(right.z, 0, -right.x)): return false
	if D483.covers(cam, inv, w, D483.target(cam), 0.05) != "": return false
	var tree := Game.player.get_tree()
	for th in D464.threats(tree): if covers(inv, w, [th[0], float(th[1]) + 0.15], 0.35) > 0.0: return false
	for b in tree.get_nodes_in_group("bots"):
		if not is_instance_valid(b) or b.get("dead") == true or not (b is Node3D) or (b as Node3D).global_position.distance_to(head) > 30.0: continue
		var c: Vector3 = b.center() if b.has_method("center") else (b as Node3D).global_position + Vector3(0, 0.6, 0)
		if covers(inv, w, [c, 0.65], 0.35) > 0.0: return false
	return true
