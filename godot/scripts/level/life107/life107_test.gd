extends Node
## `--life107-test` (headless, with --no-title --no-bots --no-cutscenes --save=<name>): checks the motion layer on the real people.
##   - no instant turns: nobody turns faster than the limit (checked on what is shown, every frame, about 20 s)
##   - no instant speed changes: the ground speed of walkers never jumps (98th percentile of the acceleration is bounded)
##   - the clip speed tracks the ground speed (walking clips) and walkers do not play in lockstep
##   - the pose layer works: its axes were found, a head turn really turns the head toward the side asked, at most mod_max run
##   - people standing near Vesk glance at him
## head314 test-only options: `--life107-trace` prints every frame of the head-turn check, `--life107-stall=<ms>` makes one long
## frame just before the turn (as under load).

var D: Node3D
var _fails := 0
var sampling := false
var last_yaw := {}
var last_fr := {}
var last_pos := {}
var last_v := {}
var worst_turn := 0.0
var accs: Array = []
var slide_bad := 0
var slide_n := 0
var walkers := 0
var maxmods := 0
var last_snaps := 0

func _init() -> void:
	process_priority = 200

func _process(dt0: float) -> void:
	if not sampling: return
	var dt := minf(dt0, 0.05)
	if dt <= 0.0: return
	maxmods = maxi(maxmods, D.n_mod)
	var fr: int = Engine.get_process_frames()
	var sn: bool = D.stats.snaps != last_snaps
	last_snaps = D.stats.snaps
	if sn:
		last_yaw.clear(); last_v.clear()
	for r in D.rigs:
		if r.p == null or not is_instance_valid(r.n) or r.d > minf(30.0, D.far_r * 0.9) * minf(30.0, D.far_r * 0.9) or not (r.n as Node3D).visible or absf((r.n as Node3D).global_position.y - Game.player.global_position.y) > 24.0:
			# out of the sampled range: forget the old sample, or someone who turned while away (a person hovering at the 30 m edge)
			# reads as one frame of turning against a stale yaw
			if is_instance_valid(r.n):
				var oid: int = (r.n as Node3D).get_instance_id()
				last_yaw.erase(oid); last_v.erase(oid); last_fr.erase(oid)
			continue
		var n: Node3D = r.n
		var id: int = n.get_instance_id()
		if last_yaw.has(id) and last_fr.get(id, -9) != fr - 1:
			last_yaw.erase(id); last_v.erase(id)    # not sampled last frame (paused, sleeping): the old yaw is no reference
		# crowd506: someone outside the picture steps every other frame: measured on the frames they step, over the time they stepped by
		var pdt: float = preload("res://scripts/level/crowd506/crowd506.gd").after(r.p, dt)
		if pdt < 0.0:
			if last_fr.has(id): last_fr[id] = fr
			continue
		if last_yaw.has(id):
			var lp: Vector3 = last_pos[id]
			var jumped: bool = (n.position - lp).length() > 1.4
			var rate: float = absf(angle_difference(last_yaw[id], n.rotation.y)) / pdt
			if not jumped and rate > worst_turn:
				worst_turn = rate
				if rate > 8.0: print("[life107-test] spike %.1f dt %.4f kind %s state %s sy %.2f tgt %.2f om %.2f rot %.2f last %.2f py %.2f d %.1f moving %s path %s clip %s pos %s lastpos %s frame %d" % [rate, pdt, r.kind, r.p.state, r.sy, r.tgt, r.om, n.rotation.y, last_yaw[id], r.p.yaw, sqrt(r.d), r.moving, n.get_path(), r.clip, n.position, lp, Engine.get_process_frames()])
			if not jumped and r.p.state == "walk":
				var v: float = Vector2(n.position.x - lp.x, n.position.z - lp.z).length() / pdt
				if last_v.has(id): accs.append(absf(v - last_v[id]) / pdt)
				last_v[id] = v
			if jumped: last_v.erase(id)
		last_yaw[id] = n.rotation.y; last_pos[id] = n.position; last_fr[id] = fr
		if r.p.state == "walk" and D.REFS.has(r.p.anim) and r.v > 1.0:
			var want: float = r.v / (D.REFS[r.p.anim] * maxf(n.scale.x, 0.5) * r.stride)
			var lo := 0.12; var hi := 2.2
			var c256 := get_parent().get_node_or_null("Crowd256")   # crowd256 matches the clip to the species' own stride speed (and plays run2 for carry)
			if c256 != null:
				var st: Dictionary = preload("res://scripts/level/citlook496/citlook496.gd").strides(r.p, c256.STRIDE.get(String(r.p.species), {}))
				var cn: String = r.ap.current_animation
				if not st.has(cn) or cn != String(r.p.anim): continue
				want = r.v / (float(st[cn]) * maxf(n.scale.x, 0.5)); lo = 0.1; hi = 2.6
			slide_n += 1
			if absf(r.ap.speed_scale - clampf(want, lo, hi)) > 0.3: slide_bad += 1

func _check(name_: String, ok: bool) -> void:
	print("[life107-test] %s %s" % ["PASS" if ok else "FAIL", name_])
	if not ok: _fails += 1

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	for i in 3000:
		if D.rigs.size() >= 12 and Game.player != null and D.crowd != null and D.crowd.get("ready_") == true: break
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	_check("rigs found (%d)" % D.rigs.size(), D.rigs.size() >= 12)
	var pl = Game.player
	pl.set_physics_process(false)
	Game.input_locked = false
	# Vesk visits a crowd person every few seconds so there are always walkers about; _process (after the director) samples
	sampling = true
	var el := 0.0
	var hop := 0.0
	while el < 24.0:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		var dt: float = minf(get_process_delta_time(), 0.05)
		el += dt; hop -= dt
		if hop <= 0.0:
			hop = 5.0
			var pick: Array = []
			for r in D.rigs:
				if r.p != null and r.p.state == "walk" and is_instance_valid(r.n): pick.append(r)
			if pick.is_empty():
				for r in D.rigs: if r.p != null and is_instance_valid(r.n): pick.append(r)
			if not pick.is_empty():
				pl.global_position = (pick[randi() % pick.size()].n as Node3D).global_position + Vector3(0, 0.1, 5.0)
	sampling = false
	accs.sort()
	var p98: float = accs[int(accs.size() * 0.98)] if accs.size() > 20 else 0.0
	print("[life107-test] worst turn %.2f rad/s, acc p98 %.1f (n %d), walker samples %d, mods max %d" % [worst_turn, p98, accs.size(), slide_n, maxmods])
	_check("nobody turns faster than %.1f rad/s (worst %.2f)" % [D.MAXW_WALK, worst_turn], worst_turn <= D.MAXW_WALK + 0.6)
	_check("walkers seen (%d samples)" % slide_n, slide_n >= 30)
	_check("no instant speed changes (acc p98 %.1f m/s2)" % p98, accs.size() < 20 or p98 < 45.0)
	_check("clip speed tracks ground speed (%d of %d off)" % [slide_bad, slide_n], slide_n > 0 and slide_bad <= slide_n * 0.05)
	_check("pose layers capped (%d <= %d)" % [maxmods, D.mod_max], maxmods <= D.mod_max)
	# phases: walking people in the same clip are not all at the same point in it
	var phases: Array = []
	for r in D.rigs:
		if r.p != null and REFS_HAS(r) and r.ap.is_playing(): phases.append(snappedf(r.ap.current_animation_position / maxf(r.ap.current_animation_length, 0.01), 0.1))
	var uniq := {}
	for ph in phases: uniq[ph] = true
	_check("walkers not in lockstep (%d phases among %d)" % [uniq.size(), phases.size()], phases.size() < 4 or uniq.size() >= 3)
	# the pose layer on one standing person near Vesk
	var sr = null
	for r in D.rigs:
		if is_instance_valid(r.n) and r.mod != null and r.mod.ok and r.p != null and r.p.state == "react" and D.LOOPS.has(String(r.clip)): sr = r; break
	if sr == null:
		for r in D.rigs:
			if r.p != null and is_instance_valid(r.n) and r.p.state == "react" and D.LOOPS.has(String(r.clip)):
				pl.global_position = (r.n as Node3D).global_position + Vector3(0, 0.1, 3.0)
				for i in 30:
					if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
				if r.mod != null and r.mod.ok: sr = r; break
	_check("a pose layer is running (axes found)", sr != null)
	if sr != null:
		pl.global_position = (sr.n as Node3D).global_position + Vector3(0, 0.1, 6.0)
		for i in 10:
			_view(sr)
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		var m = sr.mod
		var sk: Skeleton3D = m.get_skeleton()
		_check("axes: forward and up are perpendicular unit vectors", absf(m.fwd.dot(m.up)) < 0.05 and absf(m.fwd.length() - 1.0) < 0.01)
		# a head turn toward +side must move the front of the head toward +side of the body
		# head314: the person is held still on a frozen "idle" pose for the check. Left alone, the crowd ends a react after
		# 1.2-3.5 s (they walk off, in a run clip that turns the body) or a threat check switches them to "cower" (a posed clip that
		# gets no head layer, by design, look111); under load more game time passes before the check, so 1 run in 3 failed.
		# The clip's own head motion is frozen too, so only the layer moves the head between the two readings.
		_pin(sr)
		m.probe = true
		sr.gt = 999.0; sr.gv = false; sr.gn = true; sr.gy = 0.0; sr.gp = 0.0; sr.hy = 0.0; sr.hp = 0.0
		for _i in 3:
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
			_pin(sr)
		var a0: float = m.probe_az
		if OS.get_cmdline_user_args().has("--life107-trace"): print("[life107-trace] a0 f%d hy %.2f az %.2f clip %s active %s state %s d %.1f" % [Engine.get_process_frames(), sr.hy, m.probe_az, sr.clip, m.active, sr.p.state, sqrt(sr.d)])
		for a in OS.get_cmdline_user_args(): if a.begins_with("--life107-stall="): OS.delay_msec(int(a.substr(16)))   # test only: one long frame, as under load
		sr.gy = 0.8; sr.hy = 0.8
		# poll a few frames (a loaded box can lag the modifier) and compare wrapped angles (+-PI seam)
		var a1: float = a0
		for _i in 30:
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
			_pin(sr)
			a1 = m.probe_az
			if OS.get_cmdline_user_args().has("--life107-trace"): print("[life107-trace] f%d hy %.2f gy %.2f gn %s gv %s gt %.1f az %.2f clip %s pos %.2f active %s asleep %s state %s d %.1f mods %d" % [Engine.get_process_frames(), sr.hy, sr.gy, sr.gn, sr.gv, sr.gt, m.probe_az, sr.clip, sr.ap.current_animation_position if sr.ap else -1.0, m.active, sr.get("asleep"), sr.p.state, sqrt(sr.d), D.n_mod])
			if wrapf(a1 - a0, -PI, PI) > 0.2: break
		print("[life107-test] head azimuth %.2f -> %.2f (in view: %s)" % [a0, a1, not preload("res://scripts/level/crowd498/crowd498.gd").off((sr.n as Node3D).global_position)])
		_check("a head turn moves the head toward the side asked (%.2f -> %.2f)" % [a0, a1], wrapf(a1 - a0, -PI, PI) > 0.2)
		_unpin(sr)
		# glance at Vesk: put him to one side and close, wait for the gaze to pick him
		sr.gt = 0.0; sr.gn = false
		var n: Node3D = sr.n
		var side := n.global_transform.basis.x
		var fwdv := n.global_transform.basis.z
		var tgt: Vector3 = n.global_position + fwdv * 2.0 + side * 2.0
		pl.global_position = tgt
		var got := false
		for i in 150:
			_view(sr)
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
			if sr.p != null and sr.p.state != "react": break
			if sr.gv and absf(sr.hy) > 0.25: got = true; break
			if sr.gt < 0.5: sr.gt = 0.0
		_check("a person glances at Vesk when he stands near (hy %.2f)" % sr.hy, got or (sr.p != null and sr.p.state != "react"))
	print("[life107-test] stats ", D.stats)
	print("[life107-test] ", "ALL PASS" if _fails == 0 else "%d FAILED" % _fails)
	get_tree().quit(0 if _fails == 0 else 1)

func REFS_HAS(r: Dictionary) -> bool:
	return r.p.state == "walk" and D.REFS.has(r.p.anim)

## life607: keep the checked person in the picture. crowd498 gives people off screen no pose layer (life107.gd, "nobody sees
## it"), and the camera is left where the run put it, so about 1 run in 6 had the person outside the view and the head turn
## never moved. Test only: the camera's yaw is turned from Vesk toward them every frame of the check.
func _view(r: Dictionary) -> void:
	if Game.cam == null or not is_instance_valid(r.n) or Game.player == null: return
	var d: Vector3 = (r.n as Node3D).global_position - Game.player.global_position
	if Vector2(d.x, d.z).length() > 0.3: Game.cam.yaw = atan2(d.x, d.z)

## head314: hold a crowd person standing on a frozen "idle" pose (a pose-layer clip): no react timeout, no threat switch to "cower"
func _pin(r: Dictionary) -> void:
	_view(r)
	var p = r.p
	if p != null:
		p.state = "react"; p.t = 999.0; p.threat_t = 999.0; p.flee_from = Vector3.ZERO; p.anim = "idle"
	var ap: AnimationPlayer = r.ap
	if ap == null or not ap.has_animation("idle"): return
	if String(ap.current_animation) != "idle" or ap.is_playing():
		if String(ap.current_animation) != "idle": ap.play("idle", 0.0)
		ap.seek(0.5, true); ap.pause()

func _unpin(r: Dictionary) -> void:
	var p = r.p
	if p != null: p.t = 0.5; p.threat_t = 0.0
	if r.ap != null and r.ap.has_animation("idle"): r.ap.play("idle")
