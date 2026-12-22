extends Node
## body414: Vesk's own body in the over-the-shoulder view (PC; phone keeps the old behaviour). `--no-body414` turns it off.
##  1. Close-lens fade: when a wall or a stack pushes the lens in close behind him (lens to chest under FADE_FROM m), the
##     near dither fade player.gd already puts on his materials (_near_fade: 0.45..1.15 m) reaches further out, so his back
##     and jets turn to a soft see-through dither instead of filling the picture (beta 55, the boss at "Jump the jib").
##     Same dither, same materials: no rim, grade or shadow change (it fades by distance from the lens; the sun's shadow
##     view is far off, so his shadow stays, see pop222).
##  2. Gadget lock padlocks (the sky vault's, by the Savings & Loan door) are cam187 camera units: the lens could sit
##     inside the padlock (it has no collider), which filled the picture with a big flat board for a few frames (beta 55).
##  3. The Crane Bot's jib (crane_boom.glb, ~150 small pieces under the turret, which cam269 hides only as one whole unit)
##     gets the same kind of near dither on its own material copies: as the truss sweeps past right at the lens during the
##     track-rail grind it dithers out within JIB_NEAR m instead of crossing the picture (beta 56). Further off: unchanged.
##  4. Deck drops (beta 57: about 1 s of a dark, low view as Vesk stepped off the Crane Yard's back deck under the boss): with
##     the lens up on the deck behind him, the boom cuts through the deck's edge as he drops, and camera_rig pulls the lens in to
##     his back; once the way is clear it waits a 0.25 s clear beat and then comes out on a slow spring, so the lens sat low at
##     his back for a second after he landed. While falling and for 1.5 s after a drop of 0.9 m+, a boom held under 2.2 m now
##     comes out at once toward 2.6 m (8/s), only as far as the hard probe allows and only where his chest and head see the
##     lens. drop_ease(), 1 line in camera_rig.gd. `--body414-dropcases` measures it.
##  5. The yard's two back posters (OVERTIME IS ITS OWN REWARD, EMPLOYEE OF THE MONTH) are cam293 sign units: hidden through
##     lens_hide, lettering and all, when they fill the picture (beta 57, the OVERTIME board over the left third before the drop).
## Measured and dropped: a shoulder slide while a target sat behind him (covers last ~0.2 s; the slide couldn't arrive in
## time and didn't lower them). See /mnt/project-files/manager/body414/report.md.

static var ON := not OS.get_cmdline_user_args().has("--no-body414")
const Device := preload("res://scripts/device.gd")
const C496 := preload("res://scripts/level/cam496/cam496.gd")

const FADE_FROM := 2.1           # lens to chest (m) where the fade starts to reach out
const FADE_FULL := 1.4           # ... and where it reaches furthest (min d - 1.0, max d + 0.5)

const JIB_MIN := 0.3
const JIB_NEAR := 1.4

var pc := true
var _jib_t := 0.0
var _jib_done: Node = null
var jib_mats := 0
var fade_k := 0.0
var _sk: Skeleton3D = null
var _chest := 0
var _mats: Array = []
var _fade_ok := true
var _fmin := 0.45
var _fmax := 1.15
var cost_us := 0
var cost_sum := 0
var cost_frames := 0

## cam187._refresh adds these: each gadget lock's padlock as a unit it can hide while the lens is in or right at it
static func units(L: Node) -> Array:
	if not ON or L == null: return []
	var out: Array = []
	for lock in preload("res://scripts/level/gadget_locks.gd").list(L):
		var pad = lock.get("pad")
		if pad == null or not is_instance_valid(pad) or not (pad as Node).is_inside_tree(): continue
		var ms: Array = []
		if pad is MeshInstance3D: ms.append(pad)
		for m in (pad as Node).find_children("*", "MeshInstance3D", true, false):
			if (m as MeshInstance3D).mesh != null: ms.append(m)
		if ms.is_empty(): continue
		var nm := "lock414:" + str(lock.get("id", ""))
		out.append({ ms = ms, box = AABB(), name = nm, key = hash(nm) })
	return out

## the yard's back posters as cam293 sign units (from the area file, after cam293 listed its hint signs)
const POSTERS := ["OVERTIME IS ITS", "EMPLOYEE OF THE MONTH"]
static func add_posters(L: Node) -> int:
	if not ON or L == null: return 0
	const C293 := preload("res://scripts/level/cam293/cam293.gd")
	var n := 0
	for l: Label3D in L.find_children("*", "Label3D", true, false):
		var hit := false
		for t in POSTERS: if l.text.begins_with(t): hit = true
		if not hit: continue
		var root := l.get_parent()
		var dup := false
		for u in C293._signs: if u.get("root") == root: dup = true
		if dup or root == null or root == L: continue
		var u := { ms = [], lb = [], box = AABB(), name = "poster414", root = root, off = false }
		for m in root.find_children("*", "MeshInstance3D", true, false):
			if (m as MeshInstance3D).mesh == null: continue
			m.set_meta(&"cam293", true)
			u.ms.append(m)
		for c in root.get_children(): if c is Label3D: u.lb.append(c)
		if not u.ms.is_empty(): C293._signs.append(u); n += 1
	return n

## ---- deck drops: the boom comes back out at once (camera_rig.gd, after the boom limits, 1 line) ----
const REL_TO := 2.6              # m: the boom is brought out to this (or what is clear) ...
const REL_RATE := 8.0            # ... at this rate (camera_rig's own: a 0.25 s clear beat, then a slow spring)
const REL_SHORT := 2.2           # only when it is held in under this
const DROP_MIN := 0.9            # a drop: landed this much lower than the last floor
const DROP_HOLD := 1.5           # s after landing
const LIP_BOOM := 3.2            # the clear check's cast
static var _lq := PhysicsShapeQueryParameters3D.new()
static var _lr := PhysicsRayQueryParameters3D.new()
static var released := 0.0      # (logger) metres added this frame
static var _dbg := OS.get_cmdline_user_args().has("--body414-lipdebug")
static func drop_ease(rig: Node3D, len: float, dt: float) -> float:
	released = 0.0
	if not ON or Device.phone(): return len
	var t = rig.get("target")
	if t == null or not (t is CharacterBody3D) or t.get("swing_hook") != null: return len
	var tb := t as CharacterBody3D
	var now: float = C496.now(rig, dt)      # cam496: the rig's clock, not the wall's
	var gnd: bool = tb.get("grounded") == true
	var gy: float = rig.get_meta(&"b414_gy", tb.global_position.y)
	if gnd:
		if tb.global_position.y < gy - DROP_MIN: rig.set_meta(&"b414_drop", now)
		rig.set_meta(&"b414_gy", tb.global_position.y)
	var falling := not gnd and tb.velocity.y < -1.0 and tb.global_position.y < gy - 0.3
	var recent := now - float(rig.get_meta(&"b414_drop", -100.0)) < DROP_HOLD
	if not (falling or recent) or len >= REL_SHORT: return len
	# only camera_rig's own wall/sight hold: a later limit (cam331's big bots, cam188, cam220, swing380) stands
	if absf(len - float(rig.get("_boom_len"))) > 0.05: return len
	if C496.blind(rig): return len      # cam496: against a solid the clear check below sees nothing
	var pn: Node3D = rig.get("pitch_node")
	var ex = rig.get("_ex")
	var probe = rig.get("_probe")
	if pn == null or probe == null or ex == null: return len
	var space := rig.get_world_3d().direct_space_state
	_lq.shape = probe; _lq.collision_mask = 1; _lq.exclude = ex
	_lr.collision_mask = 1; _lr.exclude = ex
	var from := pn.global_position
	var dir := pn.global_basis.z
	var fl := _free_boom(space, from, dir)
	var to := minf(REL_TO, fl)
	if to <= len: return len
	# his chest and head must see the lens where it is going (else camera_rig's hold is right)
	for hy in [1.0, 1.6]:
		_lr.from = tb.global_position + Vector3(0, hy, 0); _lr.to = from + dir * to
		if not space.intersect_ray(_lr).is_empty(): return len
	var out := lerpf(len, to, 1.0 - exp(-REL_RATE * dt))
	if _dbg: print("[drop414] len %.2f -> %.2f (clear %.2f) fall %s recent %s" % [len, out, fl, falling, recent])
	rig.set("_boom_len", out); rig.set("_boom_v", 0.0)      # camera_rig's spring goes on from here
	released = out - len
	return out

static func _free_boom(space: PhysicsDirectSpaceState3D, from: Vector3, dir: Vector3) -> float:
	_lq.transform = Transform3D(Basis(), from); _lq.motion = dir * LIP_BOOM
	var r := space.cast_motion(_lq)
	return maxf(LIP_BOOM * (r[0] if r.size() > 0 else 1.0) - 0.1, 0.05)

func _ready() -> void:
	pc = not Device.phone()
	_fade_ok = not OS.get_cmdline_user_args().has("--no-near-fade")

func state() -> String:
	return "f=%.2f" % fade_k

func _process(dt: float) -> void:
	if not pc: return
	_jib_t -= dt
	if _jib_t <= 0.0: _jib_t = 0.5; _jib()
	if not _fade_ok: return
	var pl = Game.player
	var cam := get_viewport().get_camera_3d()
	if pl == null or not is_instance_valid(pl) or cam == null: return
	var c0 := Time.get_ticks_usec()
	if _sk == null or not is_instance_valid(_sk) or not _sk.is_inside_tree(): _bind(pl)
	if _sk == null or _mats.is_empty(): return
	var cw := _sk.global_transform * _sk.get_bone_global_pose(_chest).origin
	var d := cam.global_position.distance_to(cw)
	var k := clampf((FADE_FROM - d) / (FADE_FROM - FADE_FULL), 0.0, 1.0)
	fade_k = lerpf(fade_k, k, 1.0 - exp(-(10.0 if k > fade_k else 4.0) * dt))
	var mn := maxf(0.45, lerpf(0.45, d - 1.0, fade_k))
	var mx := maxf(1.15, lerpf(1.15, d + 0.5, fade_k))
	if absf(mn - _fmin) >= 0.01 or absf(mx - _fmax) >= 0.01:
		_fmin = mn; _fmax = mx
		for m in _mats:
			if is_instance_valid(m):
				(m as StandardMaterial3D).distance_fade_min_distance = mn
				(m as StandardMaterial3D).distance_fade_max_distance = mx
	cost_us = Time.get_ticks_usec() - c0
	cost_sum += cost_us; cost_frames += 1

## his materials that player.gd's _near_fade set to the pixel dither
func _bind(pl: Node) -> void:
	_mats = []
	_sk = pl.find_child("Skeleton3D", true, false) as Skeleton3D
	if _sk == null: return
	_chest = maxi(_sk.find_bone("chest"), 0)
	for mi: MeshInstance3D in _sk.find_children("*", "MeshInstance3D", true, false):
		for i in mi.get_surface_override_material_count():
			var m := mi.get_surface_override_material(i)
			if m is StandardMaterial3D and (m as StandardMaterial3D).distance_fade_mode == BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER:
				_mats.append(m)

## the boss's jib: a near dither on its own material copies (once per boss)
func _jib() -> void:
	for b in get_tree().get_nodes_in_group("boss"):
		if b == _jib_done or not (b is Node3D): continue
		var boom = b.get("boom")
		if not (boom is Node3D): continue
		var n0 := jib_mats
		for mi: MeshInstance3D in (boom as Node3D).find_children("*", "MeshInstance3D", true, false):
			if not mi.is_visible_in_tree(): continue      # (the old box truss, hidden under the model)
			for i in mi.get_surface_override_material_count():
				var m := mi.get_surface_override_material(i) as StandardMaterial3D
				if m == null or m.distance_fade_mode != BaseMaterial3D.DISTANCE_FADE_DISABLED or m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: continue
				m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_DITHER
				m.distance_fade_min_distance = JIB_MIN; m.distance_fade_max_distance = JIB_NEAR
				jib_mats += 1
		if jib_mats > n0: _jib_done = b      # (until its model is in, try again)
		if OS.get_cmdline_user_args().has("--body414-debug") and jib_mats > n0: print("[body414] jib near dither on %d materials" % jib_mats)
