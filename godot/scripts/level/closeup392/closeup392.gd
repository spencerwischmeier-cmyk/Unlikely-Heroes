extends Node
## closeup392 (`--no-closeup392`): citizens hold up when Vesk stands right next to them.
##
## What the close-up probe (closeup392_probe.gd) found, and what this does about it:
##  - life107 gives its pose layer (breath, sway, head turn) to the first `mod_max` people in its list who are within 20 m,
##    in list order, not by distance. In a busy plaza someone 1.6 m from Vesk could be past the cap and stand with no layer
##    at all while people 19 m off had one. Here the people within NEAR of Vesk are moved to the front of that list.
##  - life107_mod took the body's forward from the left foot, and the citizens' feet splay 17-64 degrees (the bird most),
##    so nods and leans rolled partly sideways. With this on it takes the face bone at rest (`headfront`, square to the
##    hips on all four citizen rigs). The head aim here is worked out in that frame every frame, so it follows Vesk as he moves.
##  - life107 picks Vesk for a look now and then (80 % of picks, held 1.6-3.6 s), from where he stood at the pick. Within
##    CLOSE, someone standing in an upright clip keeps him in view, with a short look away now and then; after a long idle
##    spell (afk301) they lose interest and go back to life107's own look about.
## Posed clips (cower, shout, wave, hop) still take no head turn (look111), and nothing here moves anyone.
## Runs after life107 (process priority 100), so the numbers written here are what the layer uses this frame.

static var ON := not OS.get_cmdline_user_args().has("--no-closeup392")
const L107 := preload("res://scripts/level/life107/life107.gd")
const AFK := preload("res://scripts/level/afk301/afk301.gd")

const NEAR := 9.0          # m: moved to the front of life107's list (so the pose-layer cap never skips them)
const CLOSE := 3.2         # m: the head follows Vesk
const OUT := 3.8           # m: and lets go past this (no flicker at the edge)
const YAW_MAX := 1.1       # the same limits life107 uses
const BEHIND := 1.9

var l107: Node = null
var sort_t := 0.0
var near: Array = []       # life107 records within NEAR, nearest first
var st := {}               # record id -> {hy, hp, away, t}
var calmed := {}           # life107_mod -> frame last held: its clip's head motion is (or was) eased toward rest
const CALM := 1.0
const CALM_IDLE := 0.7
var stats := {sorted = 0, held = 0, maxn = 0}
var debug := OS.get_cmdline_user_args().has("--closeup392-debug")

func _ready() -> void:
	process_priority = 101

var cost := OS.get_cmdline_user_args().has("--closeup392-cost")
var _us := 0; var _fr := 0; var _cost_t := 0.0

func _process(dt: float) -> void:
	if not ON: return
	if not cost: _run(dt); return
	var t0 := Time.get_ticks_usec()
	_run(dt)
	_us += Time.get_ticks_usec() - t0; _fr += 1; _cost_t += dt
	if _cost_t >= 10.0:
		print("[closeup392] cost %.1f us a frame (%d frames), held %d, near %d, sorted %d" % [float(_us) / maxi(_fr, 1), _fr, stats.held, near.size(), stats.sorted])
		_us = 0; _fr = 0; _cost_t = 0.0

func _run(dt: float) -> void:
	if l107 == null or not is_instance_valid(l107):
		l107 = Game.level.get_node_or_null("Life107") if Game.level else null
		if l107 == null: return
	var pl: Node3D = Game.player
	if pl == null or not is_instance_valid(pl) or not pl.is_inside_tree(): return
	var pp := pl.global_position
	sort_t -= dt
	if sort_t <= 0.0:
		sort_t = 0.25
		_sort(pp)
	var lost_interest := AFK.no_cheers()
	var fr := Engine.get_process_frames()
	var keep := {}
	for r in near:
		if not is_instance_valid(r.n): continue
		var m = r.mod
		if m == null or not is_instance_valid(m) or not m.active: continue
		var n: Node3D = r.n
		var clip := String(r.clip)
		if not (clip == "" or L107.LOOPS.has(clip) or clip.begins_with("walk")): continue   # look111: posed clips take no turn
		var d := Vector2(n.global_position.x - pp.x, n.global_position.z - pp.z).length()
		var key := n.get_instance_id()
		var s = st.get(key)
		var hold_r := OUT if (s != null and s.hold) else CLOSE
		var hold: bool = d <= hold_r and absf(n.global_position.y - pp.y) < 2.5 and not lost_interest and not r.moving
		if not hold: continue
		var sk: Skeleton3D = m.get_parent() as Skeleton3D
		if sk == null: continue
		if s == null:
			s = {hy = float(m.gaze_yaw), hp = float(m.gaze_pitch), away = 0.0, t = randf_range(2.5, 5.0), ay = 0.0, hold = hold}
			st[key] = s
		s.hold = hold
		keep[key] = true
		_hold(r, m, sk, s, pp + Vector3(0, 1.2, 0), dt)
		# fix-back (beta 53 NO_GAZE): a "look" clip swings the head about on its own, so a held head still missed Vesk
		# most of the hold; while held, the layer takes that clip's head turn back out (life107_mod.calm, net_yaw())
		var want_calm := (CALM if clip == "look" else CALM_IDLE) if s.away <= 0.0 else 0.0     # (other clips keep some of their own head life)
		m.calm = move_toward(float(m.calm), want_calm, dt * 2.5)
		if want_calm > 0.0 or float(m.calm) > 0.0: calmed[m] = fr
	# a calmed head that was let go eases back to its clip's own motion
	for m in calmed.keys():
		if not is_instance_valid(m): calmed.erase(m); continue
		if calmed[m] == fr: continue
		m.calm = move_toward(float(m.calm), 0.0, dt * 2.5)
		if float(m.calm) <= 0.0: calmed.erase(m)
	# people let go hand their head back to life107 where it is now, so its own easing carries on from there
	for key in st.keys():
		if keep.has(key): continue
		for r in near:
			if is_instance_valid(r.n) and r.n.get_instance_id() == key:
				r.hy = st[key].hy; r.hp = st[key].hp; r.gt = minf(r.gt, 0.6)
		st.erase(key)
	stats.held = keep.size()

## (life107_mod, inside the skeleton update, before its own layer) the gaze yaw less `calm` of the turn the clip itself
## gives the head now, so the head ends on Vesk while the clip looks about. It reads the clip's pose (anim349 sits before
## the layer and eases only snaps), never the layer's own result, so there is no loop to swing.
static func net_yaw(m, sk: Skeleton3D, hb: int) -> float:
	if hb < 0: return m.gaze_yaw
	var d: Vector3 = sk.get_bone_global_pose(hb).basis * (sk.get_bone_global_rest(hb).basis.inverse() * (m.fwd as Vector3))
	var cy := atan2(d.dot(m.side), d.dot(m.fwd))
	return clampf(float(m.gaze_yaw) - cy * float(m.calm), -1.4, 1.4)

## the near people to the front of life107's list, nearest first (life107's own squared distance, kept for everyone awake)
func _sort(pp: Vector3) -> void:
	near.clear()
	var ds: Array = []
	var cnt := 0                # people ahead in the list who take a layer slot (awake, within mod_r)
	var late := false           # a near one sits where the cap could miss it
	var lim: int = int(l107.mod_max)
	var mr2: float = float(l107.mod_r) * float(l107.mod_r)
	for r in l107.rigs:
		if r.asleep: continue
		var d2 := float(r.d)
		if d2 < NEAR * NEAR and is_instance_valid(r.n):
			var g := (r.n as Node3D).global_position
			if absf(g.y - pp.y) < 4.0 and (r.n as Node3D).visible:
				near.append(r); ds.append(d2)
				if cnt >= lim - 6: late = true          # (a few slots of slack)
		if d2 < mr2: cnt += 1
	if near.is_empty(): return
	var idx := range(near.size())
	idx.sort_custom(func(a, b): return ds[a] < ds[b])
	var sorted: Array = []
	for k in idx: sorted.append(near[k])
	near = sorted
	stats.maxn = maxi(stats.maxn, near.size())
	if not late: return
	var rest: Array = []
	for r in l107.rigs: if not near.has(r): rest.append(r)
	l107.rigs = near + rest
	stats.sorted += 1

## the head on Vesk, worked out in the pose layer's own frame (fwd / side / up, skeleton space)
func _hold(r: Dictionary, m, sk: Skeleton3D, s: Dictionary, tgt: Vector3, dt: float) -> void:
	var n: Node3D = r.n
	var head := n.global_position + Vector3(0, 1.35 * n.scale.y, 0)
	var loc: Vector3 = sk.global_transform.basis.orthonormalized().inverse() * (tgt - head)
	var fx: float = loc.dot(m.fwd); var sx: float = loc.dot(m.side); var ux: float = loc.dot(m.up)
	# (no read-back of where the face ended up: anim349's smoother eases the head after the layer, so a read-back lags the
	# turn asked for and the loop swung the head about; the clip's own head motion stays on top, as with life107)
	var yaw := atan2(sx, fx)
	var pit := atan2(-ux, maxf(Vector2(fx, sx).length(), 0.2))
	# a short look away now and then (people do not stare without a break)
	s.t -= dt
	if s.away > 0.0:
		s.away -= dt
		if s.away <= 0.0: s.t = randf_range(2.5, 5.5)
	elif s.t <= 0.0:
		if randf() < 0.35:
			s.away = randf_range(0.6, 1.3); s.ay = clampf(yaw + randf_range(0.6, 1.0) * (1.0 if randf() < 0.5 else -1.0), -0.8, 0.8)
		else: s.t = randf_range(2.0, 4.5)
	var gy := 0.0; var gp := 0.0
	if s.away > 0.0:
		gy = s.ay; gp = 0.05
	elif absf(yaw) <= BEHIND:
		gy = clampf(yaw, -YAW_MAX, YAW_MAX); gp = clampf(pit, -0.2, 0.2)
	var k := 1.0 - exp(-6.5 * dt)
	s.hy = lerpf(s.hy, gy, k); s.hp = lerpf(s.hp, gp, k)
	m.gaze_yaw = s.hy
	if debug and Engine.get_process_frames() % 15 == 0:
		print("[closeup392] %s hold=%s yaw=%.2f hy=%.2f clip=%s" % [n.name, s.hold, yaw, s.hy, r.clip])
	# keep life107's nod on top of the pitch (it wrote gaze_pitch = clamp(hp + nod)); only the look part is swapped
	m.gaze_pitch = clampf(s.hp + (float(m.gaze_pitch) - clampf(float(r.hp), -0.2, 0.2)), -0.2, 0.2)
	# life107's own pick is held on Vesk underneath (so the hand-back is smooth)
	r.gv = true; r.gn = true; r.gw = tgt; r.gt = maxf(r.gt, 0.3)

