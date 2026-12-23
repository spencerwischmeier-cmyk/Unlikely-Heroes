extends Node3D
## crowd145 (beta pass 27): townsfolk walk like people. Builds on crowd.gd, life107 (eased turns, clip speed, lean) and life134.
## Off with `--no-crowd145` (`--no-crowd145-path`, `--no-crowd145-feet` switch the parts off one by one).
##   PATH   crowd walkers followed grid paths with hard corners: the body swung toward the next point within half a metre of the
##          last one. Each new path gets its corners cut a little (a short run-in and run-out replace each sharp corner, taken only
##          where the chord stays on walkable ground), so people sweep round bends instead of pivoting at them.
##   FEET   life43's people that really travel (the sweeper, the kids running their loop, the ferry's passengers) played one
##          fixed clip at one fixed speed, so their feet slid: the sweeper shuffled sideways in an idle clip. The clip's speed now
##          follows the ground speed they cover, an idle person who is travelling is given the slow walk and goes back to idle
##          when she stops, and each starts the walk at a random point in the stride. The kids' about-turn when their loop flips is eased.
## Cost: one comparison of a short path per walking crowd person per frame (a new path is rare); the ambient list at 4 Hz and a few
## vector operations per travelling person within 30 m. No lights, no instance uniforms, nothing allocated per frame.

const F887 := preload("res://scripts/level/f887/f887.gd")   # f887: people keep the right time on a slow PC
const Device := preload("res://scripts/device.gd")
const Life77 := preload("res://scripts/level/life77/life77.gd")
const CL496 := preload("res://scripts/level/citlook496/citlook496.gd")   # citlook496: how they walk

static func a(f: String) -> bool: return OS.get_cmdline_user_args().has(f)
static func on() -> bool: return not a("--no-crowd145")
static func path_on() -> bool: return on() and not a("--no-crowd145-path")
static func feet_on() -> bool: return on() and not a("--no-crowd145-feet")

## ground speed (m/s, scale 1) at which each walk clip plays at speed_scale 1 (same values as life107)
const REFS := {"run": 5.0, "run2": 4.8, "carry": 1.96, "sneak": 1.5}
const CUT_MAX := 0.9            # m, longest run-in / run-out at a corner
const CUT_FRAC := 0.42          # of the shorter leg
const CUT_MIN := 0.3
const FEET_R := 34.0

var crowd: Node
var keep_orig := false          # stills: remember the path as the crowd made it
var t := 0.0
var scan_t := 0.0
var amb: Array = []             # { n, c, ap, last, v, clip0, on, side }
var stats := {paths = 0, corners = 0, corners_cut = 0, rejected = 0, travellers = 0, switched = 0, matched = 0, worst_turn_before = 0.0, worst_turn_after = 0.0}

func _ready() -> void:
	process_priority = 110          # after the crowd, life107 and the owners have written this frame

func _process(dt: float) -> void:
	dt = F887.cap(dt)
	if dt <= 0.0: return
	t += dt
	if path_on(): _paths()
	if feet_on(): _feet(dt)

# ------------------------------------------------------------------ PATH
func _paths() -> void:
	if crowd == null or not is_instance_valid(crowd):
		var lv := get_parent()
		crowd = lv.get_node_or_null("Panic/Crowd") if lv != null else null
		if crowd == null: return
	if crowd.get("ready_") != true: return
	for p in preload("res://scripts/level/o620/o620.gd").awake(crowd):      # o620: nobody at rest is walking
		if p.state != "walk" or p.want_path or p.path.size() < 2: continue
		if p.has("c145") and p.c145 == p.path: continue            # (already cut, or too short to cut)
		if keep_orig: p.c145o = p.path
		var np := _smooth(p)
		p.path = np
		p.c145 = np

## the path with the corners from the current target on cut short
func _smooth(p: Dictionary) -> PackedVector3Array:
	var src: PackedVector3Array = p.path
	var ly: Dictionary = crowd.layers[p.layer]
	var out := PackedVector3Array()
	var pi: int = clampi(p.pi, 0, src.size())
	for k in mini(pi, src.size()): out.append(src[k])
	var n := src.size()
	stats.paths += 1
	for i in range(pi, n):
		var c: Vector3 = src[i]
		if i >= n - 1:
			out.append(c); continue
		var prev: Vector3 = src[i - 1] if i > pi else p.pos
		var nxt: Vector3 = src[i + 1]
		var da := prev - c; da.y = 0.0
		var db := nxt - c; db.y = 0.0
		var la := da.length(); var lb := db.length()
		if la < 0.5 or lb < 0.5:
			out.append(c); continue
		var ua := da / la; var ub := db / lb
		if ua.dot(ub) < -0.97:                  # straight on: no corner
			out.append(c); continue
		stats.corners += 1
		var turn := PI - acos(clampf(ua.dot(ub), -1.0, 1.0))
		if turn > stats.worst_turn_before: stats.worst_turn_before = turn
		var cut := minf(CUT_MAX, minf(la, lb) * CUT_FRAC)
		if cut < CUT_MIN or turn < 0.25:
			out.append(c); continue
		var q1 := c + ua * cut
		var q2 := c + ub * cut
		q1.y = c.y; q2.y = c.y
		var ok := true
		for f in [0.0, 0.25, 0.5, 0.75, 1.0]:
			var m: Vector3 = q1.lerp(q2, f)
			if crowd._walk_at(ly, crowd._cell(ly, m)) == 0: ok = false; break
		if not ok:
			stats.rejected += 1
			out.append(c); continue
		stats.corners_cut += 1
		out.append(q1); out.append(q2)
		# the turn left at the two new points is the corner split in two
		var t2 := PI - acos(clampf(((q1 - q2).normalized()).dot(ub), -1.0, 1.0))
		if t2 > stats.worst_turn_after: stats.worst_turn_after = t2
	return out

# ------------------------------------------------------------------ FEET
func _scan() -> void:
	# life43's travellers are not in the ambient group (it holds the people who stand still): ask the spots themselves
	var lv := get_parent()
	var l43: Node = lv.get_node_or_null("Life43") if lv != null else null
	if l43 != null:
		for g in l43.groups:
			if g.root == null or not is_instance_valid(g.root): continue
			var k := String(g.d.k)
			var who: Array = []
			if (k == "sweep" or k == "kids") and g.p.has("who"): who.append(g.p.who)
			elif k == "ferry" and g.p.has("people"): who.append_array(g.p.people)
			for w in who:
				var n: Node3D = w.node
				if n.has_meta("c145") or n.has_meta("g652"): continue      # g652: takes its own small steps
				if w.ap == null: continue
				n.set_meta("c145", true)
				amb.append({n = n, it = w, ap = w.ap, last = n.position, v = 0.0, forced = false, ph = randf(), kids = k == "kids", yaw = n.rotation.y, init = false})
	var alive: Array = []
	for r in amb: if is_instance_valid(r.n): alive.append(r)
	amb = alive

func _feet(dt: float) -> void:
	scan_t -= dt
	if scan_t <= 0.0:
		scan_t = 0.5
		_scan()
	var pl: Node3D = Game.player
	if pl == null or not is_instance_valid(pl) or not pl.is_inside_tree(): return
	var pp := pl.global_position
	stats.travellers = 0
	for r in amb:
		if not is_instance_valid(r.n): continue
		var n: Node3D = r.n
		if not n.is_inside_tree(): continue
		var pos := n.position
		var dv := Vector3(pos.x - r.last.x, 0.0, pos.z - r.last.z)
		r.last = pos
		if not n.visible: r.v = 0.0; r.init = false; continue
		var gp := n.global_position
		if absf(gp.x - pp.x) > FEET_R or absf(gp.z - pp.z) > FEET_R: r.v = 0.0; r.init = false; continue
		var d := dv.length()
		if d > 1.0: r.v = 0.0; continue                  # a jump (appears, vanishes, resets), not a step
		r.v = lerpf(r.v, d / dt, 1.0 - exp(-8.0 * dt))
		if not is_instance_valid(r.ap): continue
		var ap: AnimationPlayer = r.ap
		if Life77.held(r.it): continue
		var cn: String = ap.current_animation
		var sc := maxf(n.scale.x, 0.6)
		if r.kids:                                       # round a loop: turns follow the path, but ease the 180 when the loop flips
			if not r.init: r.init = true; r.yaw = n.rotation.y
			r.yaw = r.yaw + clampf(angle_difference(r.yaw, n.rotation.y), -5.0 * dt, 5.0 * dt)
			n.rotation.y = r.yaw
		if r.v > 0.1:
			stats.travellers += 1
			if cn == "idle" and not r.forced:            # a person who slides in an idle clip: the slow walk
				r.forced = true; stats.switched += 1
				ap.play("sneak", 0.3); ap.seek(r.ph * ap.current_animation_length, false)
				cn = "sneak"
			if REFS.has(cn):
				var ref: float = CL496.ref(n, cn, REFS[cn]) * sc
				ap.speed_scale = clampf(r.v / ref, 0.2, 2.0)
				stats.matched += 1
		elif r.forced and r.v < 0.04:
			r.forced = false
			ap.play("idle", 0.35)
			ap.speed_scale = 1.0
