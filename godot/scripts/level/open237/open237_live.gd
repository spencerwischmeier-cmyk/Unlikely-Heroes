extends Node
## open237 part 2, live (`--no-open237` = off): the first climb to Dodger and the hand-over to the first fight.
##  - HOLD    story._advance() puts up "Wrench the bots out of the junkyard" the moment Dodger is reached, but the bots only
##            come after his three lines (first_wave_cue), about 12 s later. When that objective arrives straight off the
##            climb, the climb's objective is put back up, and the fight's comes once the first bot is in play (story.alive)
##            or the junkyard is left behind. Not on Continue (the climb was not just done), at most HOLD_MAX s.
##  - NUDGE   the climb itself was silent (15-54 s in the probe walkers): Dodger only speaks once Vesk is on top. If Vesk is
##            not up yet after NUDGE_T s, or has stood at the foot of the pile for BASE_T s, Dodger calls the existing line
##            sky_junk_hop_1 ("Hop the junk wall! Tap jump. Hold it to go higher."), which is the move the 1.2 m steps need
##            (a tapped jump is cut short at about 1 m). With it he sparks and chirps where he lies (a sound with a place),
##            the beacon grows again with its chime and the HUD marker shows. A second, wordless chirp at NUDGE2_T s.
##            Never over a playing or queued line; never in a cutscene.
##  - STEP    the walker's stalls at the foot of the pile: the pile is two 1.2 m steps (a scrap block, then the top Dodger lies
##            on), and a tapped jump (cut short after 0.09 s) peaks at about 1 m. player._ledge_assist only catches a missed
##            jump once the double jump is spent and with no floor within 1.4 m below (it is for drops, not steps), so a tap
##            slid down the face again and again. On the scrap pile only (PILE), a single jump that comes up short against a
##            step's face while the stick pushes into it gets the same pop-up the ledge assist gives (same room checks, lip
##            within STEP_MAX of his feet). Nowhere else.
##            The beacon also stands first on the block's corner by the pile, then on the pile's corner straight over it
##            (wayfinding.VIA "junk_crash", 3 lines there; a straight line from the block to the pile's middle slid off the block):
##            the block and the pile only meet over half a metre there (level_skyharbor's two blocks), everywhere else the
##            pile is a sheer 2.4 m face or a ground nook. That way-in counts only once Vesk stands within 1.6 m of it (a
##            way-in normally counts within 4 m, from the ground or mid-jump, which put the beacon back over the face: a
##            wander walker circled the pile for a minute, an idle one dropped into the nook beside the block).
##  - LENS    the camera pressing to 0.2-0.5 m on the way to the pile: the boom's hard probe met look68's junkyard dressing
##            (the striped scrap masts' 1.5 m bases and poles, the tyre towers, the drum and bale heaps: small standalone boxes)
##            and pulled the lens into Vesk's head. cam92 lets small bodies like these be "props" (the boom ignores them, they
##            fade while between the lens and Vesk, and go at once with the lens inside), but only when it finds a mesh to
##            hide, and look68 draws everything in MultiMeshes, so every one counted as a wall. Each look68 body gets an empty
##            mesh as its hide handle; when cam92 hides that handle, the MultiMesh instances inside the body's box are hidden
##            by zeroing their transforms (cam220's rule for the arena bales) and put back when it shows again. A piece Vesk
##            stands on is never hidden. PC / web only, like cam187 / cam220.
##  - WALL    the other close camera on the climb: Vesk at the foot of the pile with the camera on the pile's side (he turns
##            back toward the block, or falls off it): the boom meets the sheer 2.4 m face, and the wall rule puts the lens in
##            his ear (0.26 m). As cam220 does under flyers, the pivot rises instead: while the boom's own probe meets a face
##            within 0.9 m whose top is at most LIFT_MAX over the pivot, the pivot eases up (cam220's rate) to clear that top,
##            so the boom passes over the pile and the sight-line rule holds the lens at 0.7 m or more, looking down over his
##            head. On the pile area only (PILE), PC / web only; open237.lift is read by camera_rig (one line).
##            w680: that still left the lens in his chest mid-jump (43 of 80 climbs) and when he looked up beside the block.
##            The face is now looked for 1.3 m out and also where the view is turning to, the pivot goes over his own head
##            too (CLEAR) and faster (LIFT_FAST), and is held HOLD s so the way up doesn't end its own reason.
## Flags: --no-w680 (the camera as before w680, and Dodger's race offer before he is found, side_jobs.gd), --no-open237 (all of open237), --open237-log (prints what it does).
const O237 := preload("res://scripts/level/open237/open237.gd")
const NUDGE_T := 10.0
const NUDGE2_T := 24.0
const BASE_T := 2.5
const HOLD_MAX := 30.0
const LINE := "sky_junk_hop_1"
const PILE := Rect2(-17.0, 114.0, 13.0, 20.0)     # x, z: the scrap pile under Dodger and its stepping block (final coords)
const STEP_MAX := 0.85                            # = player.LEDGE_MAX
const GRAV := 28.0                                # = player.GRAV
const Device := preload("res://scripts/device.gd")
const LIFT_MAX := 1.3
const LIFT_RATE := 5.0          # = cam220.LIFT_RATE
const LIFT_FAST := 14.0
const HOLD := 0.35
var _held := 0.0
var _held_t := 0.0
var _yaw_was := 0.0
var _yaw_v := 0.0               # rad/s, eased
const CLEAR := 1.9              # m over Vesk's feet: the lens 0.7 m from his chest even with no boom left
static var W680: bool = not OS.get_cmdline_user_args().has("--no-w680")      # w680: the lift is early and high enough mid-jump
var _lq := PhysicsShapeQueryParameters3D.new()
var _lball := SphereShape3D.new()
var lift_n := 0

var log_on := OS.get_cmdline_user_args().has("--open237-log")
var t := 0.0
var base_t := 0.0
var nudged := 0
var _crash_done_at := -1.0
var _hold := false
var _hold_t := 0.0
var _fight_obj := ""
var _emitting := false
var _now := 0.0

func _ready() -> void:
	process_physics_priority = 50     # after the player's move: is_on_wall() is this frame's
	Game.zone_cleared.connect(func(id: String): if id == "junk_crash": _crash_done_at = _now)
	Game.objective_set.connect(_on_objective)
	if not Device.phone() and not OS.get_cmdline_user_args().has("--no-cam92"): _handles.call_deferred()

func _exit_tree() -> void:
	O237.lift = 0.0

func _log(s: String) -> void:
	if log_on: print("[open237] %.1f %s" % [t, s])

func _story() -> Node:
	return Game.story

func _cur() -> String:
	var st := _story()
	return st.current_id() if st and st.has_method("current_id") else ""

# ---------------------------------------------------------------- objective hold
func _on_objective(id: String, text: String) -> void:
	if _emitting or id != "junkyard": return
	if _hold: _fight_obj = text; _emit.call_deferred("junk_crash", _climb_text(), true); return
	if _crash_done_at < 0.0 or _now - _crash_done_at > 1.0 or _bot_in_play(): return
	_hold = true; _hold_t = 0.0; _fight_obj = text
	_log("hold: fight objective waits for the first bot")
	_emit.call_deferred("junk_crash", _climb_text(), true)     # (deferred: every listener sees the fight objective first, then this; nothing is drawn between)

func _climb_text() -> String:
	var st := _story()
	if st:
		for z in st.zones: if z.id == "junk_crash": return z.get("objective", "")
	return ""

func _emit(id: String, text: String, quiet := false) -> void:
	if text == "": return
	var h: Node = Game.hud
	var keep = h.get("obj_t") if h and quiet else null
	_emitting = true
	Game.objective_set.emit(id, text)
	_emitting = false
	if keep != null: h.set("obj_t", maxf(float(keep), 3.0))    # the climb's line put straight back: no "new objective" fade-in for it

func _bot_in_play() -> bool:
	var st := _story()
	if st == null: return false
	for b in st.alive:
		if is_instance_valid(b) and not b.dead: return true
	return false

func _tick_hold(dt: float) -> void:
	_hold_t += dt
	if _bot_in_play() or _cur() != "junkyard" or _hold_t > HOLD_MAX:
		_hold = false
		var left := _cur() != "junkyard"
		_log("hold: released (%s)" % ("bot" if _bot_in_play() else "left" if left else "timeout"))
		if not left: _emit("junkyard", _fight_obj)     # (moved on: the story has put up the next objective itself)

# ---------------------------------------------------------------- climb nudge
func _process(dt: float) -> void:
	_now += dt
	if _hold: _tick_hold(dt)
	if not _hs.is_empty() and not _mirror_idle(): _mirror()
	if nudged >= 2 or Game.input_locked or Game.player == null: return
	if _cur() != "junk_crash":
		if t > 0.0: nudged = 2     # the climb is done (or a Continue past it): nothing more to do
		return
	var dg: Node = Game.main.get_node_or_null("Dodger") if Game.main else null
	if dg == null or dg.get("state") != "crashed": return
	t += dt
	var p: Vector3 = Game.player.global_position
	var c: Vector3 = dg.crash_pos
	var flat := Vector2(p.x - c.x, p.z - c.z).length()
	if p.y > c.y - 0.6 and flat < 5.0: nudged = 2; return     # up there: the zone's own lines take over
	base_t = base_t + dt if flat < 7.0 and p.y < c.y - 1.0 else maxf(base_t - dt * 0.5, 0.0)
	var busy: bool = Snd.talking() or not Snd.voice_queue.is_empty()
	if nudged == 0 and (t > NUDGE_T or base_t > BASE_T) and not busy:
		nudged = 1
		Game.say(LINE)
		_chirp(dg, true)
		_log("nudge 1 (line) at %s, %.1f m from Dodger" % [p.snapped(Vector3.ONE * 0.1), flat])
	elif nudged == 1 and t > NUDGE2_T and not busy:
		nudged = 2
		_chirp(dg, false)
		_log("nudge 2 (chirp) at %s, %.1f m from Dodger" % [p.snapped(Vector3.ONE * 0.1), flat])

## a spark and a chirp from where he lies, a wobble, and the beacon grows again with its chime
func _chirp(dg: Node, first: bool) -> void:
	var d: Node3D = dg.get("drone")
	if d and d.is_inside_tree():
		var at := d.global_position
		Snd.at("chars_dodger_worried", at, -6.0 if first else -3.0, 0.05)
		FX.sparks(at + Vector3(0, 0.3, 0), Color(1, 0.75, 0.3), 8, 3.0)
		if dg.has_method("_emote"): dg._emote("surprised", 1.0)
		var tl: Vector3 = d.get("tilt")
		var tw := d.create_tween()
		tw.tween_property(d, "tilt", tl * 0.55, 0.18).set_trans(Tween.TRANS_BACK)
		tw.tween_property(d, "tilt", tl, 0.35)
	var wf: Node = Game.main.get_node_or_null("Wayfinding") if Game.main else null
	if wf and not wf.get("off"):
		for b in wf.beacons: b.grow = 0.0
		Snd.play("checkpoint", -17, 0.02, 0.5, 1.45)
		var w = wf.target()
		if w is Vector3 and Game.player: wf.hud_latch = true; wf.latch_d = Game.player.global_position.distance_to(w)

# ---------------------------------------------------------------- step catch on the pile
var steps := 0
func _physics_process(dt: float) -> void:
	var pl := Game.player as CharacterBody3D
	_lift(dt, pl)
	if pl == null or Game.input_locked: return
	var p := pl.global_position
	if not PILE.has_point(Vector2(p.x, p.z)) or p.y > 3.5: return
	if pl.get("grounded") or pl.get("jumps") != 1 or pl.get("ledge_used") or pl.get("riding") or pl.get("swing_hook"): return
	if pl.velocity.y > 0.5 or not pl.is_on_wall(): return
	var n := pl.get_wall_normal(); n.y = 0.0
	if n.length() < 0.5: return
	var into := -n.normalized()
	var wish: Vector3 = pl.wish_dir()
	if wish.length() < 2.0 or wish.normalized().dot(into) < 0.4: return     # (a little wider than the ledge assist's 0.55: the pile's steps are met at an angle)
	var space := pl.get_world_3d().direct_space_state
	var top := p + into * 0.62 + Vector3(0, STEP_MAX + 0.15, 0)
	var q := PhysicsRayQueryParameters3D.create(top, top - Vector3(0, STEP_MAX + 0.1, 0)); q.collision_mask = 1; q.exclude = [pl.get_rid()]
	var hit := space.intersect_ray(q)
	if hit.is_empty() or (hit.normal as Vector3).y < 0.75: return
	var h: float = (hit.position as Vector3).y - p.y
	if h < 0.2 or h > STEP_MAX: return
	var q2 := PhysicsRayQueryParameters3D.create(hit.position + Vector3(0, 0.05, 0), hit.position + Vector3(0, 1.8, 0)); q2.collision_mask = 1; q2.exclude = [pl.get_rid()]
	if not space.intersect_ray(q2).is_empty(): return
	var q3 := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.6, 0), p + Vector3(0, 1.75 + h, 0)); q3.collision_mask = 1; q3.exclude = [pl.get_rid()]
	if not space.intersect_ray(q3).is_empty(): return
	pl.set("ledge_used", true); pl.set("ledge_t", 0.16); pl.set("ledge_dir", into)
	pl.velocity.y = sqrt(2.0 * GRAV * (h + 0.3)); pl.set("jump_cut", true); pl.set("long_jump", false); pl.set("land_t", 0.25)
	Snd.play("land", -10)
	steps += 1
	_log("step catch %.2f m at %s" % [h, p.snapped(Vector3.ONE * 0.1)])

# ---------------------------------------------------------------- look68 dressing as camera props
var _hs: Array = []      # { h: MeshInstance3D (the handle cam92 hides), box: AABB, inst: [[mm, i, xf]], hid: bool }
var hide_n := 0

func _handles() -> void:
	var L: Node = Game.level
	var root: Node = L.get_node_or_null("Look68") if L else null
	if root == null: return
	var empty := ArrayMesh.new()
	var bodies: Array = []
	for b in root.get_children():
		if not (b is StaticBody3D): continue
		var box := AABB(); var first := true
		for c in b.get_children():
			if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
				var sz: Vector3 = ((c as CollisionShape3D).shape as BoxShape3D).size
				var bb: AABB = (c as Node3D).global_transform * AABB(-sz * 0.5, sz)
				box = bb if first else box.merge(bb); first = false
		if first: continue
		var h := MeshInstance3D.new(); h.mesh = empty; h.name = "O237Handle"
		b.add_child(h)
		var e := { h = h, box = box, grown = box.grow(0.35), inst = [], hid = false }
		_hs.append(e); bodies.append(e)
	var n := 0
	for m in root.get_children():
		if not (m is MultiMeshInstance3D): continue
		var mmi := m as MultiMeshInstance3D
		var mm := mmi.multimesh
		if mm == null or mm.mesh == null: continue
		var ma: AABB = mm.mesh.get_aabb()
		for i in mm.instance_count:
			var xf: Transform3D = mm.get_instance_transform(i)
			if xf.basis.determinant() == 0.0: continue     # (headless keeps no instance data: nothing to hide there)
			var c: Vector3 = (mmi.global_transform * xf * ma).get_center()
			for e in bodies:
				if (e.grown as AABB).has_point(c): (e.inst as Array).append([mm, i, xf]); n += 1; break
	_log("lens: %d look68 bodies as camera props, %d instances under them" % [_hs.size(), n])

const O736 := preload("res://scripts/level/o736/o736.gd")
var _hs_box := AABB()
var _hs_n := 0

## o736: the camera hides these only right beside itself: with Vesk 30 m off and none of them hidden there is nothing to copy
func _mirror_idle() -> bool:
	if not O736.ON or Game.player == null: return false
	if _hs_n != _hs.size():
		_hs_n = _hs.size(); _hs_box = _hs[0].box
		for e in _hs: _hs_box = _hs_box.merge(e.box)
	var p: Vector3 = (Game.player as Node3D).global_position
	if p.distance_squared_to(p.clamp(_hs_box.position, _hs_box.end)) < 900.0: _hs_far = 0; return false
	_hs_far += 1
	if _hs_far == 60 and _hs.any(func(e): return e.hid): _hs_far = 0      # (a second for the last of them to come back)
	return _hs_far >= 60
var _hs_far := 0

func _mirror() -> void:
	var pl := Game.player
	for e in _hs:
		var want: bool = not (e.h as Node3D).visible
		if want and pl:
			var b: AABB = e.box
			var f := pl.global_position
			if f.x > b.position.x - 0.4 and f.x < b.end.x + 0.4 and f.z > b.position.z - 0.4 and f.z < b.end.z + 0.4 and absf(f.y - b.end.y) < 0.5: want = false   # stood on
		if want == e.hid: continue
		e.hid = want
		if want: hide_n += 1
		for it in e.inst:
			(it[0] as MultiMesh).set_instance_transform(it[1], Transform3D(Basis.from_scale(Vector3(0.0001, 0.0001, 0.0001)), (it[2] as Transform3D).origin) if want else it[2])

# ---------------------------------------------------------------- pivot lift over the pile's face
func _lift(dt: float, pl: CharacterBody3D) -> void:
	var want := 0.0
	var rate := LIFT_RATE
	var rig = Game.cam
	if pl and rig and not Device.phone() and not Game.input_locked and rig.get("pitch_node") != null:
		var p := pl.global_position
		if PILE.grow(2.0).has_point(Vector2(p.x, p.z)) and p.y < 3.5:
			var pv: Node3D = rig.pitch_node
			var base := pv.global_position - Vector3(0, O237.lift, 0)
			var dir := pv.global_basis.z
			var far := 1.7 if W680 else 1.2
			var ahead := dir
			if W680:                                             # where the view will be in a moment, as it turns onto the face
				var yw := atan2(dir.x, dir.z)
				_yaw_v = lerpf(_yaw_v, angle_difference(_yaw_was, yw) / maxf(dt, 0.001), 1.0 - exp(-20.0 * dt)); _yaw_was = yw
				ahead = dir.rotated(Vector3.UP, clampf(_yaw_v * 0.22, -0.9, 0.9))
			_lball.radius = 0.16
			_lq.shape = _lball; _lq.collision_mask = 1
			_lq.transform = Transform3D(Basis(), base); _lq.motion = dir * far
			var ex = rig.get("_ex")
			if ex is Array: _lq.exclude = ex
			else: _lq.exclude = [pl.get_rid()]
			var space := pl.get_world_3d().direct_space_state
			var r := space.cast_motion(_lq)
			if W680 and not (r.size() > 0 and r[0] * far < 1.3):
				dir = ahead; _lq.motion = dir * far; r = space.cast_motion(_lq)
			if r.size() > 0 and r[0] * far < (1.3 if W680 else 0.9):
				# where it touches, a little into the face (the boom often runs along a face, so not straight ahead)
				_lq.transform = Transform3D(Basis(), base + dir * far * r[1]); _lq.motion = Vector3.ZERO
				var ri := space.get_rest_info(_lq)
				var nrm: Vector3 = ri.get("normal", -dir)
				nrm.y = 0.0
				var at: Vector3 = ri.get("point", base + dir * far * r[1]) - (nrm.normalized() * 0.3 if nrm.length() > 0.1 else -Vector3(dir.x, 0, dir.z).normalized() * 0.3)
				var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, LIFT_MAX + 0.6, 0), at - Vector3(0, 0.5, 0)); q.collision_mask = 1; q.exclude = _lq.exclude
				var h := space.intersect_ray(q)
				if h and (h.normal as Vector3).y > 0.7:
					var over: float = (h.position as Vector3).y - base.y
					if over > 0.0 and over <= LIFT_MAX: want = over + 0.4
					# w680: looking up (at the hornet), the boom runs down into the block's top: up until 0.9 m of it is clear
					if W680 and dir.y < 0.0: want = maxf(want, clampf(over + 0.25 - dir.y * 0.9, 0.0, LIFT_MAX))
					# w680: mid-jump the pivot stays at the floor he left while his chest comes up to it, so the short boom sat in
					# his chest (0.15-0.3 m, 0.25 s, in 19 of 20 climbs). While the pile holds the boom: over his head, and at once
					if W680 and over > 0.0 and want > 0.0: want = maxf(want, minf(p.y + CLEAR - base.y, LIFT_MAX + 0.4))
					if W680: rate = LIFT_FAST
			if W680 and r.size() > 0 and r[0] * far < 0.9:
				# w680: the pivot leans ahead of him in a fight, and a boom held this short ends on Vesk: then over his head too
				var lens := base + dir * r[0] * far
				if Vector2(lens.x - p.x, lens.z - p.z).length() < 0.55: want = maxf(want, clampf(p.y + CLEAR - lens.y, 0.0, LIFT_MAX)); rate = LIFT_FAST
			if W680 and want <= 0.0 and O237.lift > 0.05:        # lifted over the pile already: stay up as long as it is under the pivot
				var q2 := PhysicsRayQueryParameters3D.create(pv.global_position, base - Vector3(0, 0.1, 0)); q2.collision_mask = 1; q2.exclude = _lq.exclude
				if space.intersect_ray(q2): _held_t = HOLD
			if W680 and want > 0.0: _held = want; _held_t = HOLD
	if want <= 0.0 and _held_t > 0.0:                    # and a moment longer: the way up moves the pivot, which must not end it
		_held_t -= dt; want = _held
	if want > 0.0 and O237.lift < 0.05: lift_n += 1; _log("lift %.2f m at %s" % [want, pl.global_position.snapped(Vector3.ONE * 0.1)])
	O237.lift = lerpf(O237.lift, want, 1.0 - exp(-(rate if want > O237.lift else LIFT_RATE * 0.5) * dt))
	if O237.lift < 0.005: O237.lift = 0.0
