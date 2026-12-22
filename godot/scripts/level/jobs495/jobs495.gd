extends Node
## jobs495 (H318, `--no-jobs495` = off): level 1's four side jobs, clearer, fairer and less alike. Same courses, par, gold and pay.
## The probe (jobs495_probe.gd, `--jobs495-probe=sprint,courier,stamps,cams,map`) plays them at three skill levels. What it changes:
##  - FIGHT     the sprint's last gate stands at the plaza's edge, so on a first visit the plaza fight started under the result
##              card (and a run that missed a gate was called off by it). A fight zone now waits for a running job and
##              its result (BEAT s), at most HOLD_CAP s, and ends a run that is past par: story.gd asks hold().
##  - PASSING   walking across a pad on the way somewhere else gave a red TRY AGAIN card and the fail sting. Leaving in the first
##              1.5 s of the countdown now just cancels it.
##  - PRIZE     the countdown line names what is still to win; a clear without gold says how far off gold it was.
##  - PACE      a bar in the job card runs down to par with a notch at gold, the clock goes gold / white / red, and the
##              last 3 s before par tick.
##  - SPLITS    sprint gates and stamps show the gap to your own best run (saved in the job's record as `splits`).
##  - COURIER   the card says who is ahead and by how much, a gold ring marks the finish, and the "HURRY!" after the drone
##              has landed (when the race can only be lost) is gone. Once gold is won, a rematch races the drone at gold pace.
##  - STUCK CARD  a run called off silently (a cutscene, Continue, now PASSING) left its job card on the HUD until the next job.
##  - POINTER   a chevron points at the next gate / nearest stamp, only when none is in sight (one stamp hides behind the
##              stacks from two of the others).
##  - CAMS      a snoop cam turns to watch Vesk when it sees him within 16 m, lamp solid, with a chirp; when one is left the
##              toast names the place.
## Hooks: side_jobs.gd (static calls below), story.gd (hold()).
const O610 := preload("res://scripts/level/o610/o610.gd")
const S496 := preload("res://scripts/level/sound496/sound496.gd")   # sound496: sounds for these moments (`--no-sound496`)
const HD := preload("res://scripts/ui/hud_draw.gd")
const A497 := preload("res://scripts/level/a11y497/a11y497.gd")   # a11y497: LARGE text grows this too
const BEAT := 3.6         # as long as the result card is up
const HOLD_CAP := 20.0
const PASS_T := 1.5
const TICK_T := 3.0
const CAM_R := 16.0
const CAM_TURN := 3.5
const SUB_W := 430.0       # the result card's second line (460 px panel, 17 px text)
const GOLD := Color(1.0, 0.82, 0.3)
const RED := Color(1.0, 0.45, 0.35)
const GREEN := Color(0.55, 1.0, 0.55)
const CAM_WHERE := ["PLAZA WEST ROOF", "PLAZA EAST ROOF", "LANTERN BRIDGE", "FREIGHT GANGWAY", "PLAZA VIADUCT", "FREIGHT APPROACH"]

static var inst: Node = null

var J: Node
var last := {}             # the running job as of the last tick
var last_res_t := 0.0
var beat := 0.0            # s left of the finish beat
var held := 0.0
var waiting := false       # a fight zone Vesk stands in is being held
var tick := 99
var split_n := 0
var split_txt := ""
var split_col := Color.WHITE
var split_t := 0.0
var finish_ring: Node3D
var over: Control
var aim_at = null          # world point the chevron shows, or null
var aim_dist := 0.0
var lost_t := 0.0
var look_t := 0.0
var cam_st: Array = []     # per camera: { yaw, pitch, see, cd, led }
var watch_mat: StandardMaterial3D

func _ready() -> void:
	inst = self
	process_physics_priority = 10      # after SideJobs (-50)

func _exit_tree() -> void:
	if inst == self: inst = null

# ---------------------------------------------------------------- hooks
## story.gd: true = a fight zone waits (a side job is running, or its result is up)
static func hold(z: Dictionary) -> bool:
	return inst != null and inst._hold(z)

func _hold(z: Dictionary) -> bool:
	if J == null or not String(z.get("kind", "")) in ["", "activate"]: return false
	waiting = true
	return held < HOLD_CAP and (not (J.run as Dictionary).is_empty() or not last.is_empty() or beat > 0.0)   # (last: the tick a run ends, before _card)

## side_jobs.gd _start
static func started(j: Node) -> void:
	if inst == null: return
	inst.split_n = 0; inst.split_t = 0.0; inst.tick = 99
	if j.run.id == "courier" and j.record("courier").get("gold", false):
		j.run.express = true
		j.run.drone_t = _gold("courier")

## side_jobs.gd countdown: Vesk only walked across the pad
static func passing(run: Dictionary) -> bool:
	return inst != null and float(run.get("count", 0.0)) > PASS_T

## side_jobs.gd _finish_time: the time that beats the run (the express flies at gold pace)
static func par_for(run: Dictionary, par: float) -> float:
	return float(run.drone_t) if inst != null and run.get("express", false) else par

## side_jobs.gd _finish_time, before the save: a new best keeps its splits
static func keep(id: String, rec: Dictionary, run: Dictionary, better: bool) -> void:
	if inst != null and better and run.has("splits") and id in ["sprint", "stamps"]: rec.splits = run.splits

static func timer_col(run: Dictionary) -> Color:
	if inst == null or run.get("phase", "") != "go": return Color.WHITE
	var tt := float(run.t)
	return GOLD if tt <= _gold(run.id) else (Color.WHITE if tt <= _par(run) else RED)

static func status(j: Node, old: String) -> String:
	return old if inst == null else j.J497.line(j, j.run, inst._status(j, old))      # jobs497

static func cam_toast(old: String, hit: Array, total: int) -> String:
	if inst == null or hit.size() != total - 1: return old
	for i in mini(total, CAM_WHERE.size()): if not i in hit: return "%s  LAST ONE: %s" % [old, CAM_WHERE[i]]
	return old

static func _job(id: String) -> Dictionary:
	return inst.J.job(id) if inst and inst.J else {}
static func _gold(id: String) -> float:
	var j := _job(id)
	return float(j.get("par", 0.0)) - 2.0 if id == "courier" else float(j.get("gold", 0.0))
static func _par(run: Dictionary) -> float:
	return float(run.drone_t) if run.has("drone_t") else float(_job(run.id).get("par", 0.0))

# ---------------------------------------------------------------- lines (up to about 280 px at 16 px: the clock sits to the right)
func _status(j: Node, old: String) -> String:
	var run: Dictionary = j.run
	if run.phase == "count": return _prize(j, run)
	if run.id == "courier":
		var left := float(run.drone_t) - float(run.t)
		if left <= 0.0: return "THE DRONE LANDED FIRST"
		var gap := int(round(_lead(j, run)))
		return "%s   LANDS IN %.1f S" % ["NECK AND NECK" if gap == 0 else ("YOU LEAD BY %d M" % gap if gap > 0 else "DRONE LEADS BY %d M" % -gap), left]
	var gate: int = j.J496.missed(run)      # jobs496
	if gate > 0: return "GATE %d MISSED! GO BACK FOR IT" % gate
	if run.id == "stamps": return "STAMPS %d/%d   HORN 0:%02d   GOLD 0:%02d" % [int(run.get("lit", 0)), j.plates.size(), int(_par(run)), int(_gold("stamps"))]   # (the long form ran under the clock)
	return old

func _prize(j: Node, run: Dictionary) -> String:
	var r: Dictionary = j.record(run.id)
	var jb: Dictionary = j.job(run.id)
	if run.get("express", false): return "REMATCH: DRONE AT GOLD PACE"
	if not r.get("done", false): return "%d SPROCKETS   GOLD: WASHER" % (int(jb.nuts) * 10)
	if not r.get("gold", false): return "BEST %s   GOLD: WASHER" % j.fmt_time(float(r.get("best", 0.0)))
	return "BEAT YOUR BEST: %s" % j.fmt_time(float(r.get("best", 0.0)))

## metres Vesk is ahead of the drone along its course (the nearest point of the line, seen from above)
func _lead(j: Node, run: Dictionary) -> float:
	if Game.player == null: return 0.0
	return _along(j.lay.courier.path, Game.player.global_position) - _along(j.lay.courier.path, j.drone.global_position)

static func _along(pts: Array, p: Vector3) -> float:
	var q := Vector2(p.x, p.z)
	var acc := 0.0; var best := INF; var at := 0.0
	for i in pts.size() - 1:
		var a := Vector2(pts[i].x, pts[i].z); var b := Vector2(pts[i + 1].x, pts[i + 1].z)
		var c := Geometry2D.get_closest_point_to_segment(q, a, b)
		var d := c.distance_squared_to(q)
		if d < best: best = d; at = acc + a.distance_to(c)
		acc += a.distance_to(b)
	return at

# ---------------------------------------------------------------- each tick
func _physics_process(dt: float) -> void:
	if J == null:
		J = Game.main.get_node_or_null("SideJobs") if Game.main else null
		if J == null: return
	if J.get("off") or J.get("root") == null or Game.player == null: return
	# a run past par can't be won: with a fight waiting on it, it ends there instead of leaving the plaza empty for 8 s more
	if waiting and J.run.get("phase", "") == "go" and float(J.run.t) > _par(J.run): J._abort("OUT OF TIME")
	waiting = false
	var run: Dictionary = J.run
	if run.is_empty():
		beat = maxf(beat - dt, 0.0)
		if beat <= 0.0: held = 0.0
		else: held += dt
		aim_at = null; lost_t = 0.0
	else:
		held += dt
		_ticks(run)
		_splits(run)
		_pointer(run, dt)
	_finish_mark(run)
	_card()
	if run.is_empty() and not last.is_empty(): J.card.queue_redraw()    # a run called off without a card left the job card on screen
	last = run.duplicate() if not run.is_empty() else {}
	split_t = maxf(split_t - dt, 0.0)
	_cams(dt)
	if over == null and J.get("ui"):
		over = Control.new(); over.name = "Jobs495"; over.set_anchors_preset(Control.PRESET_FULL_RECT); over.mouse_filter = Control.MOUSE_FILTER_IGNORE
		over.draw.connect(_draw); J.ui.add_child(over)
	if over:
		var show := not run.is_empty()
		if show or over.visible: over.queue_redraw()
		over.visible = show

func _ticks(run: Dictionary) -> void:
	if run.phase != "go": return
	var left := int(ceil(_par(run) - float(run.t)))
	if left < tick and left > 0 and left <= int(TICK_T): Snd.play("job_beep", -8, 0.0, 0.0, 1.3 - 0.1 * left)
	tick = left

func _splits(run: Dictionary) -> void:
	var n := int(run.get("next", run.get("lit", 0)))
	if not run.id in ["sprint", "stamps"] or n <= split_n: return
	split_n = n
	if not run.has("splits"): run.splits = []
	run.splits.append(snappedf(float(run.t), 0.01))
	var old = J.record(run.id).get("splits", [])
	if not (old is Array) or old.size() < n or n < 2 and run.id == "stamps": return    # (the first stamp starts the clock)
	var d := float(run.t) - float(old[n - 1])
	split_txt = "%s%.2f" % ["+" if d >= 0.0 else "-", absf(d)]
	split_col = RED if d > 0.0 else GREEN
	split_t = 1.4
	S496.cue("split_bad" if d > 0.0 else "split_good")

func _finish_mark(run: Dictionary) -> void:
	var on: bool = run.get("id", "") == "courier"
	if on and finish_ring == null:
		var pts: Array = J.lay.courier.path
		var p: Vector3 = pts[pts.size() - 2]
		var d: Vector3 = p - pts[pts.size() - 3]; d.y = 0.0
		finish_ring = Node3D.new(); J.root.add_child(finish_ring); finish_ring.global_position = p - Vector3(0, 0.7, 0)
		finish_ring.look_at(finish_ring.global_position + d.normalized(), Vector3.UP)
		var tm := TorusMesh.new(); tm.inner_radius = 2.1; tm.outer_radius = 2.4; tm.rings = 32; tm.ring_segments = 8
		var mi := MeshInstance3D.new(); mi.mesh = tm; mi.material_override = J.mats.ring; mi.rotation.x = PI / 2
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		finish_ring.add_child(mi)
	if finish_ring and finish_ring.visible != on: finish_ring.visible = on

# ---------------------------------------------------------------- the result card
func _card() -> void:
	var res: Dictionary = J.result
	var rt := float(res.get("t", 0.0))
	var fresh := rt > last_res_t + 0.01
	last_res_t = rt
	if not fresh or last.is_empty(): return
	beat = BEAT
	var title := String(res.title)
	var id: String = last.id
	if last.get("express", false):
		if title.ends_with(": TOO SLOW") or String(res.sub).begins_with("THE COURIER WON"):
			res.title = "THE COURIER WON"
			res.sub = "IT FLIES AT GOLD PACE  -  BACK ON THE PAD"
		return
	if not title.ends_with(": DONE!") or not id in ["sprint", "courier", "stamps"] or J.record(id).get("gold", false): return
	var off := snappedf(float(last.t) - _gold(id), 0.1)
	var more := "%.1f S OFF GOLD" % maxf(off, 0.1)
	for s in ["%s  -  %s AND ITS WASHER" % [res.sub, more], "%s  -  %s" % [res.sub, more]]:
		if (J.body as Font).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x <= SUB_W: res.sub = s; break

# ---------------------------------------------------------------- the chevron
func _pointer(run: Dictionary, dt: float) -> void:
	look_t -= dt
	if look_t > 0.0: return
	look_t = 0.1
	var pts: Array = []
	if run.phase == "go":
		if run.id == "sprint" and int(run.next) < J.lay.sprint.rings.size(): pts = [J.lay.sprint.rings[int(run.next)].pos]
		elif run.id == "stamps": for pl in J.plates: if not pl.lit: pts.append((pl.pos as Vector3) + Vector3(0, 3.0, 0))
	var cam := get_viewport().get_camera_3d()
	if pts.is_empty() or cam == null: aim_at = null; lost_t = 0.0; return
	var near = null; var nd := INF; var seen := false
	for p in pts:
		var d: float = Game.player.global_position.distance_to(p)
		if d < nd: nd = d; near = p
		if cam.is_position_in_frustum(p):
			var q := PhysicsRayQueryParameters3D.create(cam.global_position, p); q.collision_mask = 1; q.exclude = [Game.player.get_rid()]
			if cam.get_world_3d().direct_space_state.intersect_ray(q).is_empty(): seen = true
	lost_t = 0.0 if seen else lost_t + 0.1
	aim_at = near if lost_t >= 0.6 else null
	aim_dist = nd

func _draw() -> void:
	if get_tree().paused or J == null: return
	var run: Dictionary = J.run
	if run.is_empty() or J.job(run.id).is_empty(): return
	var vp := over.get_viewport_rect().size
	var cx := vp.x * 0.5
	if run.phase == "go" and run.id != "gallery":
		# the pace bar along the bottom of the job card (side_jobs.gd _draw_card: 520 x 84 at y 22)
		var par := _par(run); var gold := _gold(run.id)
		var x := cx - 178.0; var w := 416.0; var y := 95.0
		var k := clampf(1.0 - float(run.t) / par, 0.0, 1.0)
		A497.card_xf(over, Vector2(cx, 22))
		over.draw_rect(Rect2(x, y, w, 5), Color(0, 0, 0, 0.5))
		over.draw_rect(Rect2(x, y, w * k, 5), timer_col(run))
		if gold < par: over.draw_rect(Rect2(x + w * (1.0 - gold / par) - 1.0, y - 2, 3, 9), GOLD)
		if split_t > 0.0:
			var a := clampf(split_t / 0.4, 0.0, 1.0)
			HD.text(over, J.head, Vector2(cx, 142), split_txt, 32, split_col, 1, 7, a)
		over.draw_set_transform(Vector2.ZERO)
	if aim_at != null:
		var cam := get_viewport().get_camera_3d()
		if cam == null: return
		var lp: Vector3 = cam.global_transform.affine_inverse() * (aim_at as Vector3)
		var dir := Vector2(lp.x, -lp.y)
		if lp.z > 0.0: dir.y = absf(dir.y) * 0.3 + absf(lp.z) * 0.3      # behind the lens: to the side and down
		if dir.length() < 0.01: dir = Vector2(0, 1)
		dir = dir.normalized()
		var c := Vector2(cx, vp.y * 0.5) + dir * Vector2(vp.x * 0.3, vp.y * 0.27)
		var side := dir.orthogonal()
		var tri := PackedVector2Array([c + dir * 20, c - dir * 12 + side * 17, c - dir * 5, c - dir * 12 - side * 17])
		over.draw_colored_polygon(tri, GOLD)
		var edge := tri.duplicate(); edge.append(tri[0])
		over.draw_polyline(edge, HD.INK, 4.0, true)
		HD.text(over, J.body, c - dir * 34 + Vector2(0, 6), "%d M" % int(round(aim_dist)), A497.fs(16), Color.WHITE, 1, 5)

# ---------------------------------------------------------------- snoop cams watch Vesk
var _cam_owed := 0.0
var _cam_rest := 0.0
var _cam_n := -1
func _cams(dt: float) -> void:
	var cams: Array = J.cams
	if cams.is_empty() or J.get("quiet"): return
	while cam_st.size() < cams.size(): cam_st.append({ yaw = 0.0, pitch = 0.0, see = false, cd = 0.0, chk = 0.05 * cam_st.size(), on = false, led = null })
	var woke := false
	if O610.ON:      # o610: none sees him and none is turning back: nothing to do until the next look is due
		_cam_owed += dt
		if _cam_rest > _cam_owed and cams.size() == _cam_n: return
		woke = _cam_owed > dt; dt = _cam_owed
	_cam_owed = 0.0; _cam_rest = 0.25; _cam_n = cams.size()
	var eye: Vector3 = Game.player.global_position + Vector3(0, 1.1, 0)
	for i in cams.size():
		var c: Node3D = cams[i]; var s: Dictionary = cam_st[i]
		if woke and not c.dead: s.yaw = c.head_n.rotation.y; s.pitch = 0.0
		if c.dead: s.on = false; s.see = false; continue
		s.cd -= dt; s.chk -= dt
		if s.chk <= 0.0:
			s.chk = 0.25
			var was: bool = s.see
			s.see = false
			var at: Vector3 = c.center()
			if not Game.input_locked and at.distance_to(eye) < CAM_R:
				var q := PhysicsRayQueryParameters3D.create(at + (eye - at).normalized() * 0.6, eye); q.collision_mask = 1; q.exclude = [Game.player.get_rid()]
				s.see = c.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
			if s.see != was: _lamp(c, s)
			if s.see and not was and s.cd <= 0.0:
				s.cd = 12.0
				if not (Game.story and Game.story.get("active")) and not S496.cue("cam_spot", at): Snd.at("job_beep", at, -5, 0.0, 0.0)
		var sway: float = c.head_n.rotation.y      # side_jobs.gd's idle swing for this tick
		if not s.see and not s.on: s.yaw = sway; s.pitch = 0.0; _cam_rest = minf(_cam_rest, s.chk); continue
		_cam_rest = 0.0
		var want_y := sway; var want_p := 0.0
		if s.see:
			var to: Vector3 = eye - c.head_n.global_position
			want_y = atan2(to.x, to.z); want_p = clampf(atan2(-to.y, Vector2(to.x, to.z).length()), -0.9, 0.9)
		s.yaw = rotate_toward(s.yaw, want_y, CAM_TURN * dt); s.pitch = move_toward(s.pitch, want_p, CAM_TURN * dt)
		s.on = s.see or absf(angle_difference(s.yaw, sway)) > 0.02 or absf(s.pitch) > 0.01
		c.head_n.rotation = Vector3(s.pitch, s.yaw, 0.0)

## the lamp stops blinking and burns while the camera has him
func _lamp(c: Node3D, s: Dictionary) -> void:
	if watch_mat == null: watch_mat = J.M_glow(Color(1, 0.12, 0.08), 6.0)
	if s.led == null:
		for m in c.head_n.get_children(): if m is MeshInstance3D and m.material_override == J.mats.red: s.led = m
	if s.led: s.led.material_override = watch_mat if s.see else J.mats.red
