extends Node
## crowd256 (2026-12-11): citizens' feet and walk speed. Existing people (crowd.gd, the panic crowd, calm and evacuating) and
## their existing clips only; no new animation, model or prop. Off with `--no-crowd256` (parts: `--no-crowd256-stride`,
## `--no-crowd256-turn`, `--no-crowd256-ground`, `--no-crowd256-skate`). Measured with crowd256_probe.gd (`--crowd256-probe=out.json`,
## foot slide in metres per walking minute, moonwalking, sink / hover, pops) before and after; numbers in the report.
## Found with the probe (life107 and crowd145 already match clip speed to ground speed, but with ONE stride length for every
## species and clip):
##   STRIDE  the four species have very different legs: the planted foot of the same clip moves 2x as fast on the goat as on the
##           mole, so one reference speed (4.8 m/s for run2) made the frog and mole's feet crawl and the goat's skate. Each
##           species and clip has its own measured stride speed now (STRIDE), and the clip plays at exactly ground speed / stride
##           (life107's random 0.9-1.12 "per-person stride" is the slide it was meant to avoid, so it is not applied on top).
##           The "carry" clip (evacuees with luggage) has hardly any stride at all (its planted foot moves 0.3 m/s, they move
##           2.5): a person who moves in it plays the walking clip run2 instead, matched the same way, and goes back to carry
##           when they stand.
##   STAND   a walking clip kept playing in place when someone stopped for a moment (queue, waiting for a path): shuffling feet
##           without moving. Under 0.25 m/s for a third of a second they ease into idle (0.3 s), and back into the walk when they go.
##   SKATE   life134's sidesteps and notice195's half step back move a person 1-4 m/s while a hop or look clip plays: while they
##           move faster than 1.2 m/s for a moment in a clip that is not a walk, the run2 clip plays matched to the speed (blend 0.12 s).
##   TURN    the shown body takes up to a third of a second to swing round, and walkers kept travelling the way they were going
##           (backwards, sideways) meanwhile. This frame's step is cut to 15-100 % by how far the body is turned off the way it goes
##           (full speed under 30 degrees, 15 % past 80), so they turn nearly on the spot and then set off.
##   GROUND  the clips carry the feet to different heights over the model's origin (carry and sneak dip 9-16 cm under it: toes
##           in the floor; run hovers 3-8 cm). Each clip has a height offset (OFFSET: idle's foot height minus the clip's lowest
##           foot height, measured by sampling the clips), applied to the model inside the person's node with a short ease. The
##           crowd's walk grid gives one floor height per metre cell, so ramps and stairs came in steps and the person lagged the
##           floor: the height under them is now read from the four nearest walkable cells (bilinear) and the model eased onto it.
## Cost: per person within NEAR_D (24 m) a few vector operations and one or two animation player writes only when something
## changes; the grid is only read (4 lookups), nothing is raycast, nothing is allocated per frame, no lights, no instance uniforms.

const F887 := preload("res://scripts/level/f887/f887.gd")   # f887: people keep the right time on a slow PC
const Device := preload("res://scripts/device.gd")
const O620 := preload("res://scripts/level/o620/o620.gd")   # o620: nobody at rest
const L1083 := preload("res://scripts/level/l1083/l1083.gd")   # l1083: people on benches keep their own height
const CL496 := preload("res://scripts/level/citlook496/citlook496.gd")   # citlook496: strides per person, standing
const L1147 := preload("res://scripts/level/l1147/l1147.gd")

static func a(f: String) -> bool: return OS.get_cmdline_user_args().has(f)
static func on() -> bool: return not a("--no-crowd256")
var on_stride := not a("--no-crowd256-stride")
var on_turn := not a("--no-crowd256-turn")
var on_ground := not a("--no-crowd256-ground")
## sidestep run2 swap (opt-in `--crowd256-skate`): it cut skating m/min roughly in half but added clip changes, so it is off
var on_skate := a("--crowd256-skate")
## evacuees who move in the carry clip play run2 instead (opt-in `--crowd256-carry`): their feet barely move in carry, but the swap added clip changes
var on_carry := a("--crowd256-carry")
## the idle ease-in for a walker who stops (opt-in `--crowd256-stand`): measured to add clip changes without cutting in-place stepping, so it is off
var on_stand := a("--crowd256-stand")

## ground speed (m/s, person scale 1) at which the clip plays at speed_scale 1 with the planted foot standing still on the ground
## (measured live with the probe's stride report)
const STRIDE := {
	"cit_frog": {"run": 4.3, "run2": 2.75, "sneak": 0.85},
	"cit_bird": {"run": 6.0, "run2": 4.35, "sneak": 1.5},
	"cit_mole": {"run": 3.6, "run2": 2.0, "sneak": 0.6},
	"cit_goat": {"run": 7.2, "run2": 4.05, "sneak": 1.2},
}
## metres to lift (+) or sink (-) the model per clip so the lowest foot bone stands where idle's does
const OFFSET := {
	"cit_frog": {"run": -0.032, "run2": -0.004, "carry": 0.156, "sneak": 0.141},
	"cit_bird": {"run": -0.078, "run2": -0.012, "carry": 0.05, "sneak": 0.065},
	"cit_mole": {"run": -0.011, "run2": -0.002, "carry": 0.118, "sneak": 0.112},
	"cit_goat": {"run": 0.004, "run2": 0.012, "carry": 0.133, "sneak": 0.137},
}
const V_STAND := 0.2
const V_GO := 0.6
const T_STAND := 0.8
const V_SKATE := 1.2
const T_SKATE := 0.3
const HOLD := 0.7                # s: a clip this adds stays at least this long (no chatter)
const TURN_FULL := 0.52         # rad: the body may be this far off the way it goes at full speed (30 degrees)
const TURN_NONE := 1.4          # rad: from here on only TURN_MIN of the step
const TURN_MIN := 0.15

var crowd: Node
var t := 0.0
var stats := {stride = 0, stood = 0, skated = 0, turn_cut = 0, carry_swapped = 0}

func _ready() -> void:
	process_priority = 120          # after the crowd (0), life107 (100) and crowd145 (110) have written this frame

func _process(dt: float) -> void:
	dt = F887.cap(dt)
	if dt <= 0.0: return
	t += dt
	if crowd == null or not is_instance_valid(crowd):
		var lv := get_parent()
		crowd = lv.get_node_or_null("Panic/Crowd") if lv != null else null
		return
	if crowd.get("ready_") != true or crowd.get("paused") == true: return
	for p in O620.awake(crowd):
		if O620.ON and not (p.near and p.active):      # o620: out of range is the usual answer, asked first
			if p.has("c256") and p.ap != null and p.state != "gone" and not _released(p.c256, p): _release(p)
			continue
		if p.ap == null or p.state == "gone": continue
		var n: Node3D = p.node
		if not p.near or not p.active or not n.visible:
			if p.has("c256"): _release(p)
			continue
		var pdt: float = preload("res://scripts/level/crowd506/crowd506.gd").after(p, dt)     # crowd506
		if pdt >= 0.0: _step(p, n, pdt)

func _rec(p: Dictionary, n: Node3D) -> Dictionary:
	if p.has("c256"): return p.c256
	var m: Node3D = n.get_child(0) as Node3D if n.get_child_count() > 0 else null
	var r := {m = m, v = 0.0, last = n.position, plast = p.pos, off = 0.0, still_t = 0.0, move_t = 0.0, mode = "", mc = "", hold = 0.0, fresh = true}
	p.c256 = r
	return r

## a person who left the near range: the model goes back to its own height, any override is dropped
func _release(p: Dictionary) -> void:
	var r: Dictionary = p.c256
	if is_instance_valid(r.m) and not L1083.held(p): (r.m as Node3D).position.y = 0.0
	r.off = 0.0; r.fresh = true
	if L1147.ON: L1147.let_go(p, r)
	if r.mode != "": r.mode = ""

## o620: _release has already done all it does
func _released(r: Dictionary, p: Dictionary) -> bool:
	return r.fresh and r.off == 0.0 and r.mode == "" and is_instance_valid(r.m) and ((r.m as Node3D).position.y == 0.0 or L1083.held(p))

func _step(p: Dictionary, n: Node3D, dt: float) -> void:
	var r := _rec(p, n)
	var ap: AnimationPlayer = p.ap
	var sp: String = p.species
	var sc := maxf(n.scale.x, 0.5)
	# ---- ground speed of what is shown
	var dpos: Vector3 = n.position - r.last
	dpos.y = 0.0
	r.last = n.position
	var raw: float = dpos.length() / dt
	if r.fresh or raw > 14.0:
		r.v = 0.0; r.fresh = false; r.plast = p.pos
	else:
		r.v = lerpf(r.v, raw, 1.0 - exp((-45.0 if p.has("g496") else -14.0) * dt))   # citlook496: the feet keep up when they speed up or slow down
	var v: float = r.v
	# ---- TURN: cut this frame's step by how far the body is turned off the way it goes (walkers only)
	if on_turn and p.state == "walk" and p.pi < p.path.size():
		# only the part of this frame's move that goes toward the next path point is cut (pushes from other people are left alone)
		var d: Vector3 = p.pos - r.plast
		d.y = 0.0
		var to: Vector3 = (p.path[p.pi] as Vector3) - p.pos
		to.y = 0.0
		if to.length() > 0.3:
			var dir := to.normalized()
			var err := absf(angle_difference(n.rotation.y, atan2(dir.x, dir.z)))
			var along := d.dot(dir)
			if err > TURN_FULL and along > 0.002 and along / dt > 0.8 and along / dt < 9.0:
				var k := 1.0 - lerpf(1.0, TURN_MIN, smoothstep(TURN_FULL, TURN_NONE, err))
				# on their own the whole step is cut (so they do not slide sideways either); in a knot only the part toward the
				# goal, so a push from a neighbour is never undone
				if _alone(p): p.pos -= d * k
				else: p.pos -= dir * along * k
				stats.turn_cut += 1
	r.plast = p.pos
	# ---- clip: which one plays, at what speed
	var cn: String = p.anim
	var cur: String = ap.current_animation
	var strides: Dictionary = STRIDE.get(sp, {})
	var walk_state: bool = p.state == "walk" or p.state == "board" or p.state == "queue" or preload("res://scripts/level/l763/l763.gd").bent(p)      # l763: a carrier bending to a crate stands
	r.hold = maxf(r.hold - dt, 0.0)
	if r.mode != "" and cur != r.mc:
		r.mode = ""                                  # the crowd (or someone) started another clip: theirs now
	if L1147.ON and p.has("g496") and r.mode == "" and L1147.crowd(crowd, p, r, not walk_state, dpos, v, CL496.strides(p, strides), sc, dt): pass      # l1147: pushed or stepping aside
	elif p.has("g496") and r.mode == "":               # citlook496: own stride per person, stands instead of stepping on the spot
		if walk_state and on_stride:
			var wc := CL496.step(p, v, dt)
			if wc != "": _match(ap, wc, CL496.strides(p, strides), v, sc)
	elif r.mode == "":
		if walk_state and on_stride and (cn == "run" or cn == "run2" or cn == "sneak" or cn == "carry"):
			if v < V_STAND:
				r.still_t += dt
				if on_stand and r.still_t > T_STAND and ap.has_animation("idle"):
					r.mode = "idle"; r.mc = "idle"; r.hold = HOLD; ap.play("idle", 0.3); ap.speed_scale = 1.0; stats.stood += 1
			else:
				r.still_t = 0.0
				if on_carry and cn == "carry" and v > 0.6 and ap.has_animation("run2"):
					r.mode = "carrywalk"; r.mc = "run2"; r.hold = HOLD; ap.play("run2", 0.25); stats.carry_swapped += 1
				else:
					_match(ap, cn, strides, v, sc)
		elif not walk_state and on_skate and cn != "run" and cn != "run2" and cn != "sneak" and cn != "carry":
			if v > V_SKATE:
				r.move_t += dt
				if r.move_t > T_SKATE and ap.has_animation("run2"):
					r.mode = "skate"; r.mc = "run2"; r.hold = HOLD; ap.play("run2", 0.12); stats.skated += 1
			else: r.move_t = 0.0
		else:
			r.still_t = 0.0; r.move_t = 0.0
	if r.mode == "idle":
		if (v > V_GO and r.hold <= 0.0) or not walk_state:
			r.mode = ""; r.still_t = 0.0
			if walk_state and ap.has_animation(cn): ap.play(cn, 0.2)
		else: ap.speed_scale = 1.0
	elif r.mode == "carrywalk":
		if (v < V_STAND and r.hold <= 0.0) or not walk_state or cn != "carry":
			r.mode = ""; r.still_t = 0.0
			if ap.has_animation(cn): ap.play(cn, 0.25)
			ap.speed_scale = 1.0
		else: _match(ap, "run2", strides, v, sc)
	elif r.mode == "skate":
		if (v < 0.5 and r.hold <= 0.0) or walk_state:
			r.mode = ""; r.move_t = 0.0
			if ap.has_animation(cn): ap.play(cn, 0.15)
			ap.speed_scale = 1.0
		else: _match(ap, "run2", strides, v, sc)
	# ---- GROUND
	if on_ground and not p.off:        # crowd498: not while off screen
		_ground(p, n, r, ap, sp, dt)

## nobody else within 0.9 m (the crowd's 0.75 m separation grid, already filled this frame)
func _alone(p: Dictionary) -> bool:
	var g: Dictionary = crowd._grid      # (o620: holds everybody with somebody else within about 2 m)
	var cx := floori(p.pos.x / 0.75); var cz := floori(p.pos.z / 0.75)
	for gx in range(cx - 1, cx + 2):
		for gz in range(cz - 1, cz + 2):
			var c = g.get(Vector3i(p.layer, gx, gz))
			if c == null: continue
			for j in c:
				var q: Dictionary = crowd.people[j]
				if not is_same(q, p) and Vector2(q.pos.x - p.pos.x, q.pos.z - p.pos.z).length() < 0.9: return false
	return true

func _match(ap: AnimationPlayer, clip: String, strides: Dictionary, v: float, sc: float) -> void:
	if not strides.has(clip): return
	ap.speed_scale = clampf(v / (float(strides[clip]) * sc), 0.1, 2.6)
	stats.stride += 1

func _ground(p: Dictionary, n: Node3D, r: Dictionary, ap: AnimationPlayer, sp: String, dt: float) -> void:
	var m: Node3D = r.m
	if m == null or not is_instance_valid(m): return
	if L1083.held(p): r.off = m.position.y; return      # l1083: and on from there once they stand
	var clip := String(ap.current_animation)
	var tgt := 0.0
	var offs: Dictionary = CL496.offsets(p, OFFSET.get(sp, {}))
	if offs.has(clip): tgt = float(offs[clip])
	# the floor under them from the walk grid, between cell centres (their own height lags it by the ease and snaps at cell edges)
	if p.state == "walk" or p.state == "react" or p.state == "queue" or p.state == "cower":
		var ly: Dictionary = crowd.layers[p.layer]
		var fy := _floor_at(ly, p.pos)
		if fy == fy:
			tgt += clampf(fy - p.pos.y, -0.2, 0.2) / maxf(n.scale.y, 0.5)
	r.off = lerpf(r.off, tgt, 1.0 - exp(-10.0 * dt))
	if absf(r.off - m.position.y) > 0.0005: m.position.y = r.off

## the floor height under pos from the four nearest walkable cells (NAN when the cell it is in is not walkable)
func _floor_at(ly: Dictionary, pos: Vector3) -> float:
	const CELL := 1.0
	if O620.ON:
		var q := _floor_fast(ly, pos)
		if O620.CHECK: O620.CHECK = false; O620.ON = false; var old := _floor_at(ly, pos); O620.CHECK = true; O620.ON = true; O620.count("floor height", old == q or (old != old and q != q))
		return q
	var fx: float = (pos.x - ly.rect.position.x) / CELL - 0.5
	var fz: float = (pos.z - ly.rect.position.y) / CELL - 0.5
	var x0 := floori(fx); var z0 := floori(fz)
	var tx := fx - x0; var tz := fz - z0
	var w: int = ly.w
	var here: Vector2i = crowd._cell(ly, pos)
	if crowd._walk_at(ly, here) == 0: return NAN
	var h0: float = ly.hgt[here.y * w + here.x]
	var sum := 0.0; var wsum := 0.0
	for k in 4:
		var cx: int = x0 + (k & 1); var cz: int = z0 + (k >> 1)
		if crowd._walk_at(ly, Vector2i(cx, cz)) == 0: continue
		var h: float = ly.hgt[cz * w + cx]
		if absf(h - h0) > 0.6: continue
		var wt: float = (tx if (k & 1) else 1.0 - tx) * (tz if (k >> 1) else 1.0 - tz)
		sum += h * wt; wsum += wt
	if wsum < 0.001: return h0
	return sum / wsum

## o620: the same as _floor_at, on the arrays themselves
func _floor_fast(ly: Dictionary, pos: Vector3) -> float:
	var o: Vector2 = (ly.rect as Rect2).position
	var w: int = ly.w; var h: int = ly.h
	var ax: float = pos.x - o.x; var az: float = pos.z - o.y
	var hx := floori(ax); var hz := floori(az)
	if hx < 0 or hz < 0 or hx >= w or hz >= h: return NAN
	var walk: PackedByteArray = ly.walk
	var here := hz * w + hx
	if walk[here] == 0: return NAN
	var hgt: PackedFloat32Array = ly.hgt
	var fx := ax - 0.5; var fz := az - 0.5
	var x0 := floori(fx); var z0 := floori(fz)
	var tx := fx - x0; var tz := fz - z0
	var h0: float = hgt[here]
	var sum := 0.0; var wsum := 0.0
	for k in 4:
		var cx: int = x0 + (k & 1); var cz: int = z0 + (k >> 1)
		if cx < 0 or cz < 0 or cx >= w or cz >= h: continue
		var i := cz * w + cx
		if walk[i] == 0 or absf(hgt[i] - h0) > 0.6: continue
		var wt: float = (tx if (k & 1) else 1.0 - tx) * (tz if (k >> 1) else 1.0 - tz)
		sum += hgt[i] * wt; wsum += wt
	if wsum < 0.001: return h0
	return sum / wsum
