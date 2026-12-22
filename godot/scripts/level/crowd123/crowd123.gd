extends Node3D
## crowd123 (beta pass 22): three crowd fixes, one small director. Off with `--no-crowd123` (`--no-crowd123-lens`, `-posture`, `-fight`
## switch the parts off one by one). `--crowd123-test` runs the headless check, `--crowd123-log` prints what stands in a fight.
##  LENS     a citizen walking through the fight camera filled the screen with one flat colour for a frame or two (crowd meshes
##           have no colliders, so cam92's prop fade never saw them). Every person within ~8 m of the lens is tested 60 times a
##           second (a few at most): one whose body is within ~0.6 m of the lens, or stands in the line from the lens to Vesk,
##           is hidden (the compatibility renderer has no instance transparency) and comes back 0.35 s after the view is clear.
##  POSTURE  the base clips bend people far more than the lean layer ever did (run: 0.9-1.0 rad forward, ~0.5-0.85 sideways on
##           every species; idle rolls 0.2): crowd123_mod.gd caps the hips-to-head line on the people near the camera.
##  FIGHT    docks105's keep-clear only covered the panic crowd, and only 12 m round Vesk / 7 m round a bot / the camera line.
##           Now the part of the story zone within ~24 m of Vesk is kept clear as well (fight_clear.gd), and the ambient
##           citizens (life43/48/70/102: chatters, stall keepers) standing in the area run to a clear spot outside it (or, with no
##           way out, duck into the nearest doorway = hide) and come back when the fight is over.
## Cost: a list of the people near the lens at 10 Hz, the capped few per frame; the posture modifier only on the nearest people
## (Device.scale); nothing is allocated per frame. No lights, no instance uniforms.

const O633 := preload("res://scripts/level/o633/o633.gd")
const Device := preload("res://scripts/device.gd")
const Mod := preload("res://scripts/level/crowd123/crowd123_mod.gd")
const FC := preload("res://scripts/level/docks105/fight_clear.gd")
const LensHide := preload("res://scripts/level/cam146/lens_hide.gd")
const Life77 := preload("res://scripts/level/life77/life77.gd")

static func a(f: String) -> bool: return OS.get_cmdline_user_args().has(f)
static func on() -> bool: return not a("--no-crowd123")
static func lens_on() -> bool: return on() and not a("--no-crowd123-lens")
static func posture_on() -> bool: return on() and not a("--no-crowd123-posture")
static func fight_on() -> bool: return on() and not a("--no-crowd123-fight")

const LENS_R := 0.6            # m from the lens to a body surface
const BODY_R := 0.5            # m, the body radius (times scale)
const LINE_R := 0.55           # m, a body this close to the lens-to-Vesk line hides
const NEAR_R := 8.0
const HOLD := 0.35
const MOD_R := 22.0
const KEEP_FIGHT_R := 24.0

var crowd: Node
var log_on := a("--crowd123-log")
var mod_max := Device.scale(14, 5)
var mod_r := MOD_R * Device.reach()
var t := 0.0
var scan_t := 0.0
var cand: Array = []                     # nodes near the lens (10 Hz)
var hid: Dictionary = {}                 # instance id (soak495: two freed nodes as keys can loop a for-in forever) -> { n, hold, crowd person or null }
var mods: Array = []                     # { n, ap, p, m }
var amb: Array = []                      # ambient citizen records { n, ap, it, src, ... }
var leavers: Array = []
var stats := {hidden = 0, hides = 0, leavers = 0, hidden_fight = 0, mods = 0, capped = 0, worst_p = 0.0, worst_r = 0.0}
var _lens := Vector3.ZERO
var _vesk := Vector3.ZERO
var _cam: Camera3D
var _ray := PhysicsRayQueryParameters3D.new()
var _log_t := 0.0

func _ready() -> void:
	process_priority = 120          # after the crowd, life107 and the other owners have written this frame
	_ray.collision_mask = 1
	if a("--crowd123-scan"): RenderingServer.frame_post_draw.connect(_scan_frame)     # (dev: finds flat / dark full-screen frames)

# ------------------------------------------------------------------ dev: frame scan (xvfb, not headless)
var _sf := 0
var _sflat := 0
var _sdark := 0
var _shot_pre := ""
var _shot_i := 0
func _scan_frame() -> void:
	_sf += 1
	var img := get_viewport().get_texture().get_image()
	if img == null or img.is_empty(): return
	if _shot_pre == "":
		for x in OS.get_cmdline_user_args(): if x.begins_with("--crowd123-shot="): _shot_pre = x.substr(16)
		if _shot_pre == "": _shot_pre = "-"
	if _shot_pre != "-" and _shot_i < 4 and t > 8.0 + 6.0 * _shot_i and crowd != null and not crowd.d105.is_empty():
		img.save_png("%s_%d.png" % [_shot_pre, _shot_i]); _shot_i += 1
	img.resize(16, 9, Image.INTERPOLATE_BILINEAR)
	var sum := 0.0; var sq := 0.0
	for y in 9:
		for x in 16:
			var l := img.get_pixel(x, y).get_luminance()
			sum += l; sq += l * l
	var m := sum / 144.0
	var sd := sqrt(maxf(sq / 144.0 - m * m, 0.0))
	if sd < 0.03: _sflat += 1; print("[crowd123-scan] FLAT frame %d t=%.2f mean %.2f sd %.3f hidden %d" % [_sf, t, m, sd, hid.size()])
	elif m < 0.12: _sdark += 1; print("[crowd123-scan] DARK frame %d t=%.2f mean %.2f sd %.3f hidden %d" % [_sf, t, m, sd, hid.size()])
	if _sf % 200 == 0: print("[crowd123-scan] %d frames, flat %d dark %d, hides %d" % [_sf, _sflat, _sdark, stats.hides])

func _find_crowd() -> void:
	var lv := get_parent()
	if lv != null: crowd = lv.get_node_or_null("Panic/Crowd")

func _people() -> Array:
	return crowd.people if crowd != null and is_instance_valid(crowd) and crowd.get("ready_") == true else []

func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	if dt <= 0.0: return
	t += dt
	var pl: Node3D = Game.player
	if pl == null or not is_instance_valid(pl) or not pl.is_inside_tree(): return
	if crowd == null or not is_instance_valid(crowd): _find_crowd()
	_cam = get_viewport().get_camera_3d()
	if _cam == null: return
	_lens = _cam.global_position
	if _cam.get_parent() is SpringArm3D:             # (the camera node only follows in the physics step: use where the lens will be drawn)
		var arm := _cam.get_parent() as SpringArm3D
		_lens = arm.global_transform * Vector3(0, 0, arm.spring_length)
	_vesk = pl.global_position + Vector3(0, 1.2, 0)
	scan_t -= dt
	if scan_t <= 0.0:
		scan_t = 0.1
		_scan(pl)
	if posture_on(): _caps()
	if lens_on(): _lens_step(dt)
	if fight_on(): _fight_step(dt, pl)
	if log_on:
		_log_t -= dt
		if _log_t <= 0.0: _log_t = 1.0; _log(pl)

# ------------------------------------------------------------------ gathering (10 Hz)
func _scan(pl: Node3D) -> void:
	if O633.ON:
		var near := _scan_once()
		if O633.CHECK:
			var got := cand.duplicate()
			_scan_cand()
			O633.check("crowd123 lens", got == cand)
			if posture_on(): O633.check("crowd123 posture", near == _near_mods())
		if posture_on(): _set_mods(near)
		return
	_scan_cand()
	if posture_on(): _set_mods(_near_mods())

## o633: both lists in one walk over the crowd and the townsfolk
func _scan_once() -> Array:
	cand.clear()
	var near: Array = []
	var post := posture_on()
	var r2 := NEAR_R * NEAR_R
	var m2: float = mod_r * mod_r
	var top := maxf(r2 + 50.0, m2)      # (nobody further away than this is in either list)
	for p in _people():
		var n: Node3D = p.node
		if not is_instance_valid(n) or p.state == "gone": continue
		var g := n.global_position
		var d := g.distance_squared_to(_lens)
		if d > top: continue
		var dx := g.x - _lens.x; var dz := g.z - _lens.z
		if dx * dx + dz * dz < r2 and absf(g.y - _lens.y) < 7.0: cand.append(n)
		if post and d < m2 and n.visible: near.append([d, n, p.ap, p])
	for n in get_tree().get_nodes_in_group("ambient_citizens"):
		if not (n is Node3D) or not n.is_inside_tree(): continue
		var g := (n as Node3D).global_position
		var d := g.distance_squared_to(_lens)
		if d > top: continue
		var dx := g.x - _lens.x; var dz := g.z - _lens.z
		if dx * dx + dz * dz < r2 and absf(g.y - _lens.y) < 7.0: cand.append(n)
		if post and d < m2 and (n as Node3D).visible: near.append([d, n, n.get_meta("c77", {}).get("ap"), null])
	return near

func _scan_cand() -> void:
	cand.clear()
	var r2 := NEAR_R * NEAR_R
	for p in _people():
		var n: Node3D = p.node
		if not is_instance_valid(n) or p.state == "gone": continue
		var g := n.global_position
		var dx := g.x - _lens.x; var dz := g.z - _lens.z
		if dx * dx + dz * dz < r2 and absf(g.y - _lens.y) < 7.0: cand.append(n)
	for n in get_tree().get_nodes_in_group("ambient_citizens"):
		if not (n is Node3D) or not n.is_inside_tree(): continue
		var g := (n as Node3D).global_position
		var dx := g.x - _lens.x; var dz := g.z - _lens.z
		if dx * dx + dz * dz < r2 and absf(g.y - _lens.y) < 7.0: cand.append(n)

# ------------------------------------------------------------------ lens
## does this person's body touch the lens (or stand in the line to Vesk)?
func _blocks(n: Node3D) -> bool:
	var s := maxf(n.scale.y, 0.6)
	var f := n.global_position
	var h := f + Vector3(0, 1.8 * s, 0)
	var rad := BODY_R * s
	var cp := Geometry3D.get_closest_points_between_segments(f, h, _lens, _lens)
	if cp[0].distance_to(_lens) < rad + LENS_R: return true
	# between the lens and Vesk's chest: the body's axis near the sight line, nearer the lens than Vesk
	var sv := _vesk - _lens
	var l2 := sv.length_squared()
	if l2 < 0.25: return false
	var c2 := Geometry3D.get_closest_points_between_segments(f, h, _lens, _vesk)
	var u := (c2[1] - _lens).dot(sv) / l2
	return u < 0.92 and c2[0].distance_to(c2[1]) < LINE_R + 0.5 * rad and (c2[1] - _lens).length() < 7.5

func _lens_step(dt: float) -> void:
	for n in cand:
		if not is_instance_valid(n) or hid.has(n.get_instance_id()): continue
		var nn := n as Node3D
		if nn.visible and _blocks(nn): _hide(nn)
	if hid.is_empty(): stats.hidden = 0; return
	var drop: Array = []
	for id in hid:
		var e: Dictionary = hid[id]
		var n = e.n
		if not is_instance_valid(n): drop.append(id); continue
		if _blocks(n as Node3D): e.hold = HOLD
		else: e.hold -= dt
		if e.hold <= 0.0: drop.append(id)
	for id in drop:
		var e: Dictionary = hid[id]
		hid.erase(id)
		if is_instance_valid(e.n):
			for i in e.ms.size():
				if is_instance_valid(e.ms[i]): LensHide.set_layers(e.ms[i] as VisualInstance3D, e.lay[i])
	stats.hidden = hid.size()

## hidden by taking the meshes off every render layer, not by `visible`: the crowd, life107 and the owners keep reading and writing
## `visible` as before (the compatibility renderer has no instance transparency, so a fade is not possible)
func _hide(n: Node3D) -> void:
	var ms := n.find_children("*", "MeshInstance3D", true, false)
	var lay: Array = []
	for m in ms:
		lay.append((m as VisualInstance3D).layers)
		LensHide.set_layers(m as VisualInstance3D, 0)
	hid[n.get_instance_id()] = {n = n, hold = HOLD, ms = ms, lay = lay}
	stats.hides += 1

# ------------------------------------------------------------------ posture
func _near_mods() -> Array:
	var near: Array = []
	for p in _people():
		var n: Node3D = p.node
		if not is_instance_valid(n) or p.state == "gone" or not n.visible: continue
		var d := n.global_position.distance_squared_to(_lens)
		if d < mod_r * mod_r: near.append([d, n, p.ap, p])
	for n in get_tree().get_nodes_in_group("ambient_citizens"):
		if not (n is Node3D) or not n.is_inside_tree() or not (n as Node3D).visible: continue
		var d := (n as Node3D).global_position.distance_squared_to(_lens)
		if d < mod_r * mod_r:
			var c: Dictionary = n.get_meta("c77", {})
			near.append([d, n, c.get("ap"), null])
	return near

func _set_mods(near: Array) -> void:
	near.sort_custom(func(x, y): return x[0] < y[0])
	# switch everyone off, then the nearest `mod_max` on (a modifier is created once and kept)
	for e in mods: e.want = false
	var k := 0
	for it in near:
		if k >= mod_max: break
		var n: Node3D = it[1]
		var e = _rec(n)
		if e == null:
			e = {n = n, ap = it[2], p = it[3], m = null, fail = false, want = false}
			mods.append(e)
			n.set_meta("c123", e)
		e.ap = it[2]; e.p = it[3]
		if e.m == null and not e.fail:
			var sks := n.find_children("*", "Skeleton3D", true, false)
			if sks.is_empty(): e.fail = true
			else:
				var m: SkeletonModifier3D = Mod.new()
				(sks[0] as Skeleton3D).add_child(m)
				if m.setup(): m.name = "C123"; e.m = m
				else: e.fail = true; m.queue_free()
		if e.m != null:
			e.want = true
			k += 1
			# the last modifier on the skeleton, so life107's (made later or earlier) is applied first
			var par: Node = e.m.get_parent()
			var top: int = par.get_child_count() - (2 if par.get_child(-1).name == &"Anim349" else 1)   # anim349: its smoother keeps the very end
			if e.m.get_index() != top: par.move_child(e.m, top)
	for e in mods:        # (only a change is written: switching a modifier off and on resets what the skeleton keeps of the pose)
		if e.m != null and e.m.active != e.want: e.m.active = e.want
	stats.mods = k
	if mods.size() > 40:
		var alive: Array = []
		for e in mods: if is_instance_valid(e.n): alive.append(e)
		mods = alive

func _rec(n: Node) -> Variant:
	return n.get_meta("c123") if n.has_meta("c123") else null

## caps per clip, written every frame for the few people with a modifier (cheap)
func _caps() -> void:
	for e in mods:
		var m = e.m
		if m == null or not m.active or not is_instance_valid(e.n): continue
		var cn := ""
		if e.p != null: cn = String(e.p.anim)
		elif e.ap != null: cn = String(e.ap.current_animation)
		var cower := cn == "cower"
		m.pitch_max = 0.55 if cower else 0.4
		m.pitch_min = -0.22
		m.roll_max = 0.16 if cower else 0.1
		if m.fixed > 0.002: stats.capped += 1

# ------------------------------------------------------------------ fight: ambient citizens leave the area
var amb_t := 0.0
var clear_t := 0.0
func _fight_step(dt: float, pl: Node3D) -> void:
	var active: bool = crowd != null and is_instance_valid(crowd) and not crowd.d105.is_empty()
	clear_t = 0.0 if active else clear_t + dt
	amb_t -= dt
	if active and amb_t <= 0.0:
		amb_t = 0.25
		_pick_leavers(pl)
	if leavers.is_empty(): stats.leavers = 0; return
	var keep: Array = []
	var pp := pl.global_position
	for e in leavers:
		if not is_instance_valid(e.n): continue
		if _drive(e, dt, active, pp): keep.append(e)
	leavers = keep
	stats.leavers = leavers.size()

func _pick_leavers(pl: Node3D) -> void:
	var pp := pl.global_position
	var started := 0
	for n in get_tree().get_nodes_in_group("ambient_citizens"):
		if started >= 1: break
		if not (n is Node3D) or not n.is_inside_tree() or not (n as Node3D).visible or n.has_meta("c123L"): continue
		var g := (n as Node3D).global_position
		if absf(g.y - pp.y) > 4.0 or Vector2(g.x - pp.x, g.z - pp.z).length_squared() > 900.0: continue
		if not FC.blocked(crowd, g): continue
		var c: Dictionary = n.get_meta("c77", {})
		if c.is_empty(): continue
		var e := {n = n, c = c, it = c.it, ap = c.get("ap"), from = g, to = _escape(g, pp), st = "run", t = 0.0, yaw0 = (n as Node3D).rotation.y, wait = 0.0}
		if e.to == Vector3.INF: e.st = "duck"; e.wait = randf_range(0.9, 1.5)
		n.set_meta("c123L", true)
		leavers.append(e)
		started += 1
		if log_on: print("[crowd123] ", n.name, " leaves ", g.snapped(Vector3(0.1, 0.1, 0.1)), " -> ", e.st, " ", e.to if e.to != Vector3.INF else "")

## the nearest clear spot outside the fight area that can be walked to in a straight line (floor all the way, nothing in the way)
func _escape(from: Vector3, pp: Vector3) -> Vector3:
	var space := get_world_3d().direct_space_state
	var away := Vector2(from.x - pp.x, from.z - pp.z)
	var base := atan2(away.x, away.y) if away.length() > 0.2 else randf() * TAU
	for dist in [7.0, 10.0, 14.0, 19.0]:
		for i in 12:
			var ang: float = base + (i / 2 + (i % 2)) * 0.5 * (1.0 if i % 2 == 0 else -1.0)
			var q: Vector3 = from + Vector3(sin(ang), 0, cos(ang)) * dist
			if FC.blocked(crowd, q): continue
			if _walkable(space, from, q): return q
	return Vector3.INF

func _walkable(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> bool:
	_ray.from = from + Vector3(0, 0.8, 0); _ray.to = to + Vector3(0, 0.8, 0)
	if not space.intersect_ray(_ray).is_empty(): return false
	var n := int(from.distance_to(to) / 1.5) + 1
	for i in range(1, n + 1):
		var q := from.lerp(to, float(i) / n)
		_ray.from = q + Vector3(0, 1.0, 0); _ray.to = q - Vector3(0, 0.6, 0)
		var h := space.intersect_ray(_ray)
		if h.is_empty() or h.normal.y < 0.9 or absf(h.position.y - from.y) > 0.3: return false
	return true

func _play(e: Dictionary, clip: String, spd := 1.0) -> void:
	var ap: AnimationPlayer = e.ap
	if ap == null or not ap.has_animation(clip): return
	ap.speed_scale = spd
	if ap.current_animation != clip: ap.play(clip, 0.2)

func _hold(e: Dictionary, clip: String, face: float) -> void:
	var it: Dictionary = e.it
	it.h77 = Life77.now() + 0.6; it.h77c = clip; it.h77f = face

## one leaver for one frame; false once it is back to its own routine
func _drive(e: Dictionary, dt: float, active: bool, pp: Vector3) -> bool:
	var n: Node3D = e.n
	var gp := n.global_position
	match e.st:
		"run", "back":
			var goal: Vector3 = e.to if e.st == "run" else e.from
			var v := goal - gp; v.y = 0.0
			var d := v.length()
			var sp := 4.4 if e.st == "run" else 2.8
			if d < 0.15:
				n.global_position = Vector3(goal.x, gp.y, goal.z)
				if e.st == "run": e.st = "wait"; e.wait = 0.0
				else: return _release(e)
			else:
				var yaw := atan2(v.x, v.z)
				n.global_position = gp + v / d * minf(d, sp * dt)
				n.rotation.y = lerp_angle(n.rotation.y, yaw, 1.0 - exp(-12.0 * dt))
				_hold(e, "run", yaw)
				_play(e, "run" if e.st == "run" else "run2", 1.0 if e.st == "run" else 0.6)
				if e.st == "run" and not active and clear_t > 1.0: e.st = "back"
		"wait":
			# stands at the clear spot and watches, then goes home once the fight is over
			var face := atan2(pp.x - gp.x, pp.z - gp.z)
			n.rotation.y = lerp_angle(n.rotation.y, face, 1.0 - exp(-5.0 * dt))
			_hold(e, "look", face)
			_play(e, "look")
			if not active and clear_t > 1.5: e.st = "back"
			else:
				e.wait += dt
				if e.wait > 0.6:       # the fight moved: the spot is inside the area now, find another way out
					e.wait = 0.0
					if FC.blocked(crowd, gp):
						e.to = _escape(gp, pp)
						if e.to == Vector3.INF: e.st = "duck"; e.wait = randf_range(0.9, 1.5)
						else: e.st = "run"
		"duck":
			e.wait -= dt
			_hold(e, "cower", n.rotation.y)
			_play(e, "cower")
			if e.wait <= 0.0:
				n.visible = false; n.set_meta("c123h", true); e.st = "hid"
		"hid":
			if not active and clear_t > 1.5:
				n.visible = true; n.remove_meta("c123h")
				return _release(e)
	return true

func _release(e: Dictionary) -> bool:
	var n: Node3D = e.n
	var it: Dictionary = e.it
	it.h77 = 0.0
	it.clip = ""                              # (the owner plays its own clip again)
	n.rotation.y = e.yaw0 if e.st != "back" else n.rotation.y
	if n.has_meta("c123L"): n.remove_meta("c123L")
	if n.has_meta("c123h"): n.remove_meta("c123h")
	return false

# ------------------------------------------------------------------ debug
func _log(pl: Node3D) -> void:
	if crowd == null or crowd.d105.is_empty(): return
	var pp := pl.global_position
	var out := PackedStringArray()
	for p in _people():
		var n: Node3D = p.node
		if not is_instance_valid(n) or not n.visible or p.state == "gone": continue
		if FC.blocked(crowd, n.global_position): out.append("crowd %s %s d%.0f" % [n.name, p.state, Vector2(n.global_position.x - pp.x, n.global_position.z - pp.z).length()])
	for n in get_tree().get_nodes_in_group("ambient_citizens"):
		if not (n is Node3D) or not (n as Node3D).visible or not n.is_inside_tree(): continue
		var g := (n as Node3D).global_position
		if FC.blocked(crowd, g): out.append("amb %s %s d%.0f" % [n.name, ("L" if n.has_meta("c123L") else "-"), Vector2(g.x - pp.x, g.z - pp.z).length()])
	print("[crowd123] t=%.0f inside %d: %s" % [t, out.size(), ", ".join(out)])
