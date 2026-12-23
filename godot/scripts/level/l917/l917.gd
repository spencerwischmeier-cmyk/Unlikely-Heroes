extends Node
## l917 (2026-12-23): citizens outside fights answer a crate that bursts, or a prop that tips, beside them. `--no-l917` = off.
## They already answered Vesk himself (notice195: his swing and his jump); a crate shot to pieces 2 m away left them waving.
## Existing clips only, no voice, no sounds; people on seats and in queues stay put, fights and cutscenes are left alone.
##   BURST  a sprocket crate, magnet crate or barricade: within 3.5 m they jump and step back from it, up to 9 m they turn to look
##   TIP    a prop i656 / i761 moves (a shot, the wrench, a dash, a shot through a basket), or a bottle or pot that breaks: within 1.8 m they jump, up to 4.5 m look
## notice195's own budget, cooldowns and "is this person free" rules are used, so a swing that breaks a crate gets one answer.
## Hooks (one line each): crates.gd, magnet_crate.gd and crew_barricade.gd smash(), i656._answer, break394.pop.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-l917")
static var inst: Node = null
enum { TIP, BURST }
const NEAR := [1.8, 3.5]        # m: jump and step back
const FAR := [4.5, 9.0]         # m: turn and look
const MOST := [2, 4]            # people for one event
const REACH := 26.0             # m from Vesk (as far as notice195 looks for a fight)

var stats := { events = 0, jumps = 0, looks = 0 }
var _ev: Array = []             # [where, kind] since the last frame
var _due: Array = []            # reactions a beat later: { at, r, jump, pos }
var _turn: Array = []           # crowd people turned to it: { p, yaw, want, until }
var _t := 0.0

static func ping(at: Vector3, kind: int) -> void:
	if ON and inst != null and is_instance_valid(inst) and inst._ev.size() < 8: inst._ev.append([at, kind])

func _ready() -> void:
	inst = self
	process_priority = 160       # after the crowd and notice195 have written this frame

func _process(dt: float) -> void:
	_t += dt
	if not _ev.is_empty():
		var e: Array = _ev[0]
		for x in _ev: if x[1] > e[1]: e = x      # one a frame, a burst before a tip
		_ev.clear()
		_answer(e[0], e[1])
	if not _due.is_empty(): _run_due()
	if not _turn.is_empty(): _run_turn(dt)

func _notice() -> Node:
	var n := get_parent().get_node_or_null("Notice195")
	return n if n != null and n._nodes() and not n.fights and not n.boss and not Game.input_locked else null

func _answer(at: Vector3, kind: int) -> void:
	var pl: Node3D = Game.player
	if pl == null or not is_instance_valid(pl) or pl.global_position.distance_to(at) > REACH: return
	var N := _notice()
	if N == null: return
	stats.events += 1
	var n := 0
	for r in N._near(at, FAR[kind], 2.5):
		if n >= MOST[kind]: break
		var jump: bool = r.d < NEAR[kind]
		if r.has("p"):
			var p: Dictionary = r.p
			if p.has("sl") or p.anim == "hop": continue           # seated, or already jumping (life134: he dashed past)
			if p.state == "walk" and not jump: continue           # someone on their way walks on
		if not N._ready_to(N._key(r), 5.0 if jump else 6.0, 0 if jump else 1) or not N._spend(): continue
		_due.append({ at = _t + randf_range(0.06, 0.16) + r.d * 0.03, r = r, jump = jump, pos = at })
		n += 1

func _run_due() -> void:
	var N := _notice()
	var keep: Array = []
	for d in _due:
		if d.at > _t: keep.append(d); continue
		if N == null: continue
		var r: Dictionary = d.r
		if not is_instance_valid(N._key(r)) or not (N._crowd_ok(r.p) if r.has("p") else N._amb_ok(r.e)): continue
		if r.has("p"): r.pos = r.p.pos
		N._react(r, "hop" if d.jump else "", d.pos, 1.0 if d.jump else 1.5, 0.55 if d.jump else 0.0)
		if d.jump: stats.jumps += 1
		else: stats.looks += 1
		if r.has("p"): _turn.append({ p = r.p, yaw = float(r.p.yaw), want = N._face_to(r.pos, d.pos), until = _t + (1.0 if d.jump else 1.5) })
	_due = keep

## the crowd turns whoever stands near Vesk to him; for this moment they face what burst instead
func _run_turn(dt: float) -> void:
	var keep: Array = []
	for w in _turn:
		if w.until < _t or w.p.state != "react": continue
		w.yaw = lerp_angle(w.yaw, w.want, 1.0 - exp(-8.0 * dt))
		w.p.yaw = w.yaw
		keep.append(w)
	_turn = keep
