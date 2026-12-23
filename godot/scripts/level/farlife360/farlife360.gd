extends Node
## farlife360 (2026-12-13): the panic crowd (crowd.gd people) keeps moving naturally at every distance. Existing people and
## existing clips only: no new clip, model or prop, nothing on Vesk. Off with `--no-farlife360` (parts: `--no-farlife360-stride`,
## `--no-farlife360-far`, `--no-farlife360-push`). Measured with anim349's logger (`--anim349-log`, `--anim349-near=100`) before
## and after, paired; numbers in /mnt/project-files/manager/farlife360/report.md.
## Found:
##   FROZEN 35-39 m  not a real freeze. anim349's logger judged "clip time stood still" only on frames with a skeleton update.
##           Past 24 m a person is advanced by hand every other frame and the skeleton updates at the end of that frame, so the
##           logger's next look (the frame after) always saw the clip time it had read the frame before: every judged frame looked
##           stuck. The logger now compares frame to frame; the half-rate band has no frozen people (report).
##   STRIDE  crowd256 plays each walk clip at ground speed / that species' own stride, but only within NEAR_D (24 m). Past it,
##           life107 (to 46 m) used one stride for every species times a random 0.9-1.12, and past 46 m nothing followed the
##           ground at all: goats' feet skated, moles' crawled, and the clip speed jumped where 24 m was crossed. The same species
##           stride now runs at every distance the person is shown and animated (ground speed of the shown body, smoothed).
##   FAR     past ACTIVE_D (70 m) crowd.gd switches the AnimationPlayer off, but people still show to SHOW_D (105 m) and evacuees
##           still walk there: a pose frozen mid-stride sliding along, and anyone who changed clip out there kept the old pose.
##           While shown out there they are advanced by hand at a quarter rate (staggered, the time saved up so they keep speed).
##   PUSH    standing people (react / cower: look, wave, shout, idle...) glided 0.6-2 m/s in their stepless clips. Near Vesk,
##           calm172's spacing pass keeps people 1.15 m apart and split every gap half and half, so a walker passing within a
##           metre dragged a stander round with it (found with farlife360_why.gd: all of the near glide was in that pass); crowd.gd's
##           own 0.75 m separation does the same in a crush. A stander now takes an eighth of either push from a walker and the
##           walker steps sideways round it (give(), give2()).
## Cost: per shown crowd person a few vector operations a frame and one speed_scale write; the far people's advance() at a
## quarter rate. Measured paired with perf193 (this node) in the report.

const F887 := preload("res://scripts/level/f887/f887.gd")   # f887: people keep the right time on a slow PC
const C256 := preload("res://scripts/level/crowd256/crowd256.gd")
const CL496 := preload("res://scripts/level/citlook496/citlook496.gd")   # citlook496: strides per person, standing
const D364 := preload("res://scripts/level/danger364/danger364.gd")
const O620 := preload("res://scripts/level/o620/o620.gd")   # o620: people at rest
const C498 := preload("res://scripts/level/crowd498/crowd498.gd")   # crowd498: cheaper while off screen
const L763 := preload("res://scripts/level/l763/l763.gd")
static func a(f: String) -> bool: return OS.get_cmdline_user_args().has(f)
static var ON := not a("--no-farlife360")
var on_stride := not a("--no-farlife360-stride")
var on_far := not a("--no-farlife360-far")
static var on_push := ON and not a("--no-farlife360-push")

const WALKS := ["walk", "board", "queue"]
const FAR_EVERY := 4            # frames between hand advances past ACTIVE_D
const STILL_SHARE := 0.125      # of a pair's separation, the stander's part when a walker is in it (each normally takes half)
const C256_OWN := 20.0         # o620: m from Vesk; crowd256 takes over at 24 (crowd.gd NEAR_D)
const SIDE_K := 1.5             # the walker's sideways step round a stander, per metre of overlap push

var crowd: Node
var clock := 0.0                # o620: the sum of the frame times, so resting people need no adding up
var stats := {stride = 0, far = 0, far_on = 0}

## x's separation push from y in crowd.gd (kx: crowd.gd's own half, away from y). A stander (react / cower) takes an eighth of
## the overlap from a walker; the walker takes the rest and steps sideways round the stander (on the side it is already on), so
## a walker meeting someone head on goes round instead of pushing them along ahead of it.
static func give(x: Dictionary, y: Dictionary, kx: Vector3) -> Vector3:
	if x.has("sl"): return Vector3.ZERO      # sitlean373: nobody shoves a body off its seat or wall
	if not on_push: return kx
	var sx: bool = x.state == "react" or x.state == "cower" or D364.holding(x)    # (danger364: one stopped to look is standing too)
	var sy: bool = y.state == "react" or y.state == "cower" or D364.holding(y)
	if sx == sy: return kx + L763.head_on(x, y, kx)      # l763: two walkers head on
	if sx and y.state == "walk": return kx * (L763.share(x, y, STILL_SHARE) * 2.0)      # l795: none of it unless they overlap
	if sy and x.state == "walk":
		var h := Vector3(sin(float(x.yaw)), 0.0, cos(float(x.yaw)))
		var side := Vector3(-h.z, 0.0, h.x)
		var off: Vector3 = x.pos - y.pos
		var sd := side.dot(off)
		if sd < 0.0 or (absf(sd) < 0.01 and (int(x.node.get_instance_id()) & 1) == 1): side = -side
		return kx * (2.0 - STILL_SHARE * 2.0) + side * kx.length() * SIDE_K
	return kx

## the same for calm172's spacing pass (xz as a Vector2)
static func give2(x: Dictionary, y: Dictionary, kx: Vector2) -> Vector2:
	if not on_push: return kx
	var g := give(x, y, Vector3(kx.x, 0.0, kx.y))
	return Vector2(g.x, g.z)

func _ready() -> void:
	process_priority = 125          # after the crowd (0), life107 (100), crowd145 (110) and crowd256 (120)

func _process(dt: float) -> void:
	dt = F887.cap(dt)
	if dt <= 0.0: return
	if crowd == null or not is_instance_valid(crowd):
		var lv := get_parent()
		crowd = lv.get_node_or_null("Panic/Crowd") if lv != null else null
		return
	if crowd.get("ready_") != true or crowd.get("paused") == true: return
	var fr := Engine.get_process_frames()
	var n_far := 0
	clock += dt
	if O620.ON: n_far = _resting(fr, dt)
	for p in O620.awake(crowd):
		if O620.ON and p.active:
			if p.near and p.d620 < C256_OWN and p.has("c256") and p.has("f360"): p.own620 = 1; continue      # o620: crowd256 has the feet, nothing here is used
			if p.own620 == 2 and not p.state in WALKS and not L763.bent(p): continue      # ... and people standing need no ground speed until they walk
		var ap: AnimationPlayer = p.ap
		if ap == null or p.state == "gone": continue
		var n: Node3D = p.node
		if not n.visible:
			if p.has("f360"): _release(p, ap)
			continue
		var r: Dictionary = p.get("f360", {})
		if r.is_empty():
			r = {last = n.position, v = 0.0, fresh = true, adt = 0.0, far = false, t = clock, ph = int(n.get_instance_id() % FAR_EVERY)}
			p.f360 = r; p.ph620 = int(r.ph)
		if O620.ON and p.own620 != 0:      # o620: back from the two below
			if p.own620 == 1: r.v = p.c256.v; r.last = n.position; r.far = false; r.adt = 0.0
			elif (n.position - r.last).length_squared() > 0.0625: r.last = n.position
			p.own620 = 0
		var pdt: float = preload("res://scripts/level/crowd506/crowd506.gd").after(p, dt)     # crowd506
		if pdt < 0.0: continue
		# ground speed of the shown body (life107 eases it; crowd.gd moves it)
		var dp: Vector3 = n.position - r.last; dp.y = 0.0
		r.last = n.position
		var raw := dp.length() / pdt
		if r.fresh or raw > 14.0: r.v = 0.0; r.fresh = false
		else: r.v = lerpf(r.v, raw, 1.0 - exp(-14.0 * pdt))
		# FAR: shown past ACTIVE_D, the player is off: keep it moving at a quarter rate
		if on_far and not p.active:
			if not r.far:
				r.far = true; r.adt = 0.0; r.t = clock - pdt; p.old620 = 0.0
				ap.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
				ap.active = true
			if O620.ON: r.adt += clock - r.t; r.t = clock
			else: r.adt += pdt
			if O620.CHECK: p.old620 = p.get("old620", 0.0) + pdt
			if (fr + int(r.ph)) % FAR_EVERY == 0 and ((fr + int(r.ph)) % (FAR_EVERY * 4) == 0 or not C498.off(n.position)):      # crowd498: hardly ever off screen
				ap.advance(r.adt); r.adt = 0.0; n_far += 1; p.old620 = 0.0
		elif O620.ON and not r.far and r.v < 0.01 and p.active and not p.state in WALKS and not L763.bent(p): p.own620 = 2; continue
		elif r.far:
			r.far = false; r.adt = 0.0                 # crowd.gd has it again (it set active and the callback mode itself)
		# STRIDE past crowd256's range: the species' own stride, the same rule crowd256 uses near
		if on_stride and not p.near and (p.state in WALKS or L763.bent(p)):
			var cn := CL496.step(p, r.v, pdt)
			var strides: Dictionary = CL496.strides(p, C256.STRIDE.get(p.get("species", ""), {}))
			if strides.has(cn) and String(ap.current_animation) == cn:
				var want := clampf(r.v / (float(strides[cn]) * maxf(n.scale.x, 0.5)), 0.1, 2.6)
				if p.state == "queue" and r.v < 0.2: want = ap.speed_scale    # queue shuffles: leave crowd.gd's speed
				if absf(ap.speed_scale - want) > 0.004: ap.speed_scale = want
				stats.stride += 1
	stats.far = n_far

## o620: people crowd.gd left alone this frame (well past ACTIVE_D, standing still): only the quarter-rate step of their clip
func _resting(fr: int, dt: float) -> int:
	var done := 0
	for p in crowd._rest:
		if O620.CHECK and p.has("f360") and p.f360.far and p.node.visible: p.old620 = p.get("old620", 0.0) + dt
		if not p.has("ph620") or (fr + p.ph620) % FAR_EVERY != 0: continue
		var r: Dictionary = p.f360
		if not on_far or not r.far or p.active or p.ap == null or not p.node.visible: continue
		if (fr + p.ph620) % (FAR_EVERY * 4) == 0 or not C498.off(p.node.position):
			r.adt += clock - r.t; r.t = clock
			p.ap.advance(r.adt); done += 1
			if O620.CHECK: O620.count("resting clip time", absf(r.adt - p.old620) < 0.0001)
			r.adt = 0.0; p.old620 = 0.0
	return done

## no longer shown: hand the player back to crowd.gd's own settings
func _release(p: Dictionary, ap: AnimationPlayer) -> void:
	var r: Dictionary = p.f360
	if r.far and not p.active: ap.active = false
	r.far = false; r.fresh = true; r.adt = 0.0
