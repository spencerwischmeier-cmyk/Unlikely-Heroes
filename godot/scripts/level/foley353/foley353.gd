extends Node
## foley353 (H154, 2026-12-13): Vesk's movement sounds land in step. `--no-foley353` = off.
## See /mnt/project-files/manager/foley353/report.md.
## Test: `--foley353-test --no-title --no-bots --no-cutscenes --no-capture --vesk278-drive=1
## --vesk278-only=walk,run,turn90,reverse,drop_run,drop_big,dash_run`, with `--fixed-fps 60` before `--`.
const Device := preload("res://scripts/device.gd")
static var ON := not OS.get_cmdline_user_args().has("--no-foley353")
static var LOG := false
static var inst: Node = null
static func a(f: String) -> bool: return OS.get_cmdline_user_args().has(f)

# ------------------------------------------------------------------ feet (skeleton space, after the player's physics step)
var pl: CharacterBody3D
var skel: Skeleton3D
var feet := [-1, -1]          # L, R bone ids
var rest := 0.0
var h := [0.0, 0.0]
var lo := [0.0, 0.0]          # each foot's recent low point (decays upward slowly)
var up := [false, false]
var peak := [0.0, 0.0]
var own := [99.0, 99.0]       # each foot's height while it last stood
var plants: Array = []        # [t, foot] (logging)
## t823 (`--no-t823` = off): in a skid or a dash the clips fade through each other and a foot dips up to 6 cm under the floor. That dip
## was taken for the foot's floor, and with a floor so low none of that foot's next steps counted: silent for up to 1.5 s
static var MEND: bool = not OS.get_cmdline_user_args().has("--no-t823")
var _odd := false             # in a skid or a dash
var _own0 := [99.0, 99.0]     # each foot's floor from before it

func _ready() -> void:
	inst = self
	process_physics_priority = 160        # after the player (it advances the clip in its own physics step) and kick216
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--foley353-log") or x == "--foley353-test": LOG = true
	if a("--foley353-test"): preload("res://scripts/level/fix500/fix500.gd").no_drive(self)

func _exit_tree() -> void:
	if inst == self: inst = null

func _bind() -> bool:
	pl = Game.player
	if pl == null or not is_instance_valid(pl): return false
	var s = pl.get("skel")
	if s == null or not is_instance_valid(s): return false
	if skel != s:
		skel = s
		feet = [-1, -1]
		for pair in [["foot.L", "foot.R"], ["mixamorig_LeftToeBase", "mixamorig_RightToeBase"], ["mixamorig:LeftToeBase", "mixamorig:RightToeBase"]]:
			var l := skel.find_bone(pair[0]); var r := skel.find_bone(pair[1])
			if l >= 0 and r >= 0: feet = [l, r]; break
		if feet[0] >= 0: rest = minf(skel.get_bone_global_rest(feet[0]).origin.y, skel.get_bone_global_rest(feet[1]).origin.y)
	return feet[0] >= 0

func t_now() -> float: return Engine.get_physics_frames() / float(Engine.physics_ticks_per_second)

const ARM := 0.07             # a foot is "up" once it is this far over the floor
const PLANT := 0.012          # ... and a plant when it comes back down within this of it
const SETTLE := 0.03          # a foot move495 set down has sunk onto its sole this much later
var _planted := [-9.0, -9.0]
var _due := [0.0, 0.0]        # when the step of a foot move495 set down is played, if the height rule hasn't by then
const LOCO := ["m/walk", "run", "m/stop", "idle"]
var _land_t := -9.0
var _was_g := true
var _vy_air := 0.0
var _step_n := 0
var _last_step := -9.0

func _physics_process(dt: float) -> void:
	if not _bind(): return
	var sc: float = skel.global_transform.basis.y.length()
	var g: bool = pl.grounded
	if not g: _vy_air = minf(_vy_air, pl.velocity.y) if not _was_g else pl.velocity.y
	if g and not _was_g:
		_land_t = t_now()
		for i in 2: up[i] = false; own[i] = 99.0; _own0[i] = 99.0
	_was_g = g
	# each foot's own floor: its low point while it last stood (a first step uses the lower foot's recent low point)
	var hn := [0.0, 0.0]
	for i in 2:
		hn[i] = (skel.get_bone_global_pose(feet[i]).origin.y - rest) * sc
		lo[i] = minf(lo[i] + dt * 0.03, hn[i])
	if MEND:
		var odd: bool = float(pl.get("dash_t")) > 0.0 or String(pl.get("cur_anim")) in ["m/stop", "dash"]
		if odd and not _odd: _own0 = own.duplicate()
		elif _odd and not odd:
			for i in 2:
				if _own0[i] > 9.0 or own[i] > _own0[i] - 0.02: continue
				own[i] = _own0[i]; lo[i] = _own0[i]
				up[i] = hn[i] > own[i] + (PLANT if up[i] else ARM)
				peak[i] = maxf(peak[i], hn[i])
		_odd = odd
	var ref := minf(lo[0], lo[1])
	var m495 = pl.get("m495")          # move495: places his feet, and says when one comes down
	var skid: bool = m495 != null and m495.ok and String(pl.get("cur_anim")) == "m/stop"
	for i in 2:
		var fl: float = own[i] if own[i] < 9.0 else ref
		var v: float = (hn[i] - h[i]) / maxf(dt, 1e-4)
		h[i] = hn[i]
		if not up[i]:
			own[i] = minf(own[i], hn[i]) if own[i] < 9.0 else hn[i]
			if hn[i] > fl + ARM: up[i] = true; peak[i] = hn[i]
		else:
			if own[i] < 9.0: own[i] += dt * 0.02          # (a stance can sit a little higher than the last one)
			peak[i] = maxf(peak[i], hn[i])
			# back down to its floor, or come down and stopped just over it (a heel strike: the ankle bone rides higher)
			# (out of a skid the heel drags with the toes up: the step is the foot coming down flat)
			if hn[i] < fl + PLANT or (not skid and hn[i] < fl + 0.05 and peak[i] - hn[i] > 0.05 and v > -0.02):
				up[i] = false
				own[i] = hn[i]
				_plant(i)
	# a foot move495 set down that the rule above missed (out of a landing it comes straight down, never "up" from a floor;
	# at the end of a skid it goes from the heel onto the sole)
	if m495 != null and m495.ok:
		for i in 2:
			if m495.feet[i].landed:
				m495.feet[i].landed = false
				if t_now() - _planted[i] > (0.2 if MEND else 0.1):      # t823: at a stop one foot could sound twice 0.13 s apart
					if skid and m495.mode == "stand": _due[i] = t_now()
					elif t_now() - _land_t < 0.6: _due[i] = t_now() + SETTLE
			if _due[i] > 0.0 and t_now() >= _due[i]:
				up[i] = false; own[i] = hn[i]
				_plant(i)
	if g: _vy_air = 0.0
	if ON and _on_feet(): pl.step_t = 1.0          # player.gd's own step clock is replaced by the foot plants
	if LOG: _trace(dt)

## does Vesk walk on his feet right now (where foley353 owns the footsteps)
func _on_feet() -> bool:
	return not bool(pl.get("riding")) and pl.get("swing_hook") == null

## a foot came down
func _plant(i: int) -> void:
	var t := t_now()
	_planted[i] = t; _due[i] = 0.0
	if LOG: plants.append([t, i, bool(pl.grounded), Vector2(pl.velocity.x, pl.velocity.z).length(), String(pl.get("cur_anim"))])
	if not ON: return
	if not pl.grounded or not _on_feet() or bool(pl.get("sliding")) or float(pl.get("dash_t")) > 0.0: return
	if not (String(pl.get("cur_anim")) in LOCO): return
	var hs := Vector2(pl.velocity.x, pl.velocity.z).length()
	if hs < 0.6: return
	if t - _land_t < 0.16: return          # the landing's own footfall (audio_director.landed) covers it
	if t - _last_step < 0.12: return       # (two feet down at once, e.g. a stop after a run step: one sound)
	_last_step = t
	_step_n += 1
	# a walk is softer than a run (the old clock played every step at -12)
	var db := lerpf(-16.0, -12.0, clampf((hs - 1.5) / 5.0, 0.0, 1.0))
	_foot = i
	var n0 := heard.size()
	Snd.play("step_metal", db, 0.12)
	_foot = -1
	if LOG and heard.size() == n0 and _skid_just(t): covered.append([t, i])
	stats.steps += 1

var stats := { steps = 0, skids = 0 }

## player.gd's turn skid: the floor's own step set, lower and scraped (was always gravel)
## how fast (dB/s) a held move loop fades once the move ends: the old 60 dB/s left the grind loop
## ringing ~0.55 s after Vesk was off the rail
const RELEASE := {"grind_loop": 240.0, "glide": 150.0}
static func release(n: String) -> float:
	return float(RELEASE.get(n, 60.0)) if ON else 60.0

static var _skid := false
var _skid_floor: Array = []
static func skid(p: Node) -> void:
	_skid = true
	if not ON: Snd.play("step_gravel_%d" % (randi() % 8 + 1), -9, 0.1)
	else: Snd.play("step_metal", -8, 0.04, 0.03, 0.82)
	_skid = false
	if not ON: return
	if inst != null and is_instance_valid(inst): inst.stats.skids += 1

# ------------------------------------------------------------------ logger
var rows: Array = []          # per tick
var heard: Array = []         # [t, name, db, kind, foot (0 L, 1 R, -1 not a foot plant)]
var _foot := -1               # the foot whose step is being played
var covered: Array = []       # [t, foot]: steps Snd dropped because a turn skid had just played the same floor sound
## flake498: Snd drops a sound repeated within 30 ms of real time, so a step 25 ms after the (louder) skid is dropped or not
## depending on how fast the machine runs the test. Only a step the game asked for, right after a skid, counts as covered
func _skid_just(t: float) -> bool:
	for k in range(heard.size() - 1, -1, -1):
		if t - float(heard[k][0]) > 0.05: return false
		if heard[k][3] == "skid": return true
	return false
var _loops := {}
static func hear(n: String, db: float, kind := "play") -> void:
	if inst != null and is_instance_valid(inst) and LOG: inst._hear(n, db, kind)

func _hear(n: String, db: float, kind: String) -> void:
	if _skid:
		kind = "skid"
		_skid_floor.append(String(Snd.director.surface()) if Snd._dir() else "?")
	if kind == "loop":
		var on := db > -100.0
		if bool(_loops.get(n, false)) == on: return
		_loops[n] = on
	heard.append([t_now(), n, db, kind, _foot])

func _trace(_dt: float) -> void:
	var anim: AnimationPlayer = pl.get("anim")
	rows.append([t_now(), bool(pl.grounded), Vector2(pl.velocity.x, pl.velocity.z).length(), pl.velocity.y, String(pl.get("cur_anim")),
		anim.current_animation_position if anim and anim.current_animation != "" else 0.0, h[0], h[1], bool(pl.get("riding")), bool(pl.get("sliding")),
		float(pl.get("dash_t")), pl.global_position.y])
	if a("--foley353-trace"):
		var r: Array = rows[-1]
		print("[foley353] T %.4f g %d hs %.2f vy %.2f %s %.3f L %.3f R %.3f own %.3f %.3f up %s %s lo %.3f %.3f" % [r[0], 1 if r[1] else 0, r[2], r[3], r[4], r[5], r[6], r[7], own[0], own[1], up[0], up[1], lo[0], lo[1]])

# ------------------------------------------------------------------ logger summary (at exit)
const MOVE_SOUNDS := ["land", "land_heavy", "debris", "jump", "double_jump", "dash", "grind_start", "grind_loop", "glide", "hook_fire", "hook_latch",
	"melee_swing", "bounce_pad", "rail_spark"]
var out_path := ""

func _enter_tree() -> void:
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--foley353-log="): out_path = x.substr(15)
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--foley353-log") or x == "--foley353-test": get_tree().root.tree_exiting.connect(_summary); break

func _row_at(t: float) -> Array:
	# rows are in time order: binary search the last row at or before t
	var a0 := 0; var b0 := rows.size() - 1
	if b0 < 0: return []
	while a0 < b0:
		var m := (a0 + b0 + 1) / 2
		if float(rows[m][0]) <= t: a0 = m
		else: b0 = m - 1
	return rows[a0]

## the foot plants, from the whole recorded track (not the live rule): a foot that was 7 cm+ over its next low point
## (the minimum over the next 0.5 s) lands the first tick it is within 1.5 cm of it, or has come down and stopped within
## 5 cm of it (a heel strike: the ankle bone rides higher)
func _truth() -> Array:
	var out: Array = []
	var n := rows.size()
	for i in 2:
		var k := 0
		var peak := -INF
		while k < n:
			var hk: float = rows[k][6 + i]
			peak = maxf(peak, hk)
			# the low point ahead
			var m := INF; var j := k
			while j < n and float(rows[j][0]) - float(rows[k][0]) < 0.5:
				m = minf(m, float(rows[j][6 + i])); j += 1
			var vk: float = 0.0
			if k > 0: vk = (hk - float(rows[k - 1][6 + i])) / maxf(float(rows[k][0]) - float(rows[k - 1][0]), 1e-4)
			if peak > m + 0.07 and (hk < m + 0.015 or (hk < m + 0.05 and peak - hk > 0.05 and vk > -0.02)):
				var r: Array = rows[k]
				# t823: a foot that is up again 2 cm within 33 ms only brushed past the floor while one clip faded into the next
				# (the start of a skid, the end of a dash): no footfall
				if hk >= m + 0.015 and range(k, mini(k + 5, n)).any(func(q: int) -> bool: return float(rows[q][6 + i]) > hk + 0.02): k += 1; continue
				out.append([r[0], i, r[1], r[2], r[4]])
				peak = -INF
				# skip the stance
				while k < n and float(rows[k][6 + i]) < m + 0.04: k += 1
				continue
			k += 1
	out.sort_custom(func(a, b): return a[0] < b[0])
	return out

const EARLY := 0.1            # s; the same foot lands 0.48 s apart at a full run, so this never reaches its last step
func _summary() -> void:
	var lines: PackedStringArray = []
	plants = _truth()
	var all_steps: Array = heard.filter(func(e): return String(e[1]).begins_with("step_") and e[3] == "play")
	# the landing layer (audio_director.landed adds the floor's step under "land") is scored with the landings
	var land_ts: Array = heard.filter(func(e): return e[1] == "land").map(func(e): return float(e[0]))
	var sk := 0
	for e in heard:
		if e[3] == "skid":
			var r := _row_at(float(e[0]))
			sk += 1
			lines.append("SKID t %.3f %s db %.1f | floor %s | hs %.2f clip %s" % [e[0], e[1], e[2], _skid_floor[sk - 1] if sk <= _skid_floor.size() else "?", r[2] if not r.is_empty() else 0.0, r[4] if not r.is_empty() else "?"])
	var steps: Array = []
	var land_steps := 0
	for e in all_steps:
		var at_land := false
		for lt in land_ts:
			if absf(float(e[0]) - float(lt)) < 0.02: at_land = true
		if at_land:
			land_steps += 1
			lines.append("LANDSTEP t %.3f %s db %.1f" % [e[0], e[1], e[2]])
		else: steps.append(e)
	var moving_plants: Array = plants.filter(func(p): return p[2] and float(p[3]) > 0.6 and String(p[4]) in LOCO)
	var in_step := 0; var late := 0; var air := 0; var still := 0; var dbl := 0; var missed := 0; var early := 0; var under := 0; var pair := 0
	var offs: Array = []
	var prev := -9.0; var prev_foot := -2
	for e in steps:
		var t: float = e[0]
		var r := _row_at(t)
		if r.is_empty(): continue
		var best := 9.0
		for p in plants:
			var d: float = t - float(p[0])
			if absf(d) < absf(best): best = d
		offs.append(best)
		var near := absf(best) <= 0.03
		if near: in_step += 1
		else: late += 1
		if not bool(r[1]): air += 1
		if float(r[2]) < 0.3: still += 1
		# t823: _plant's own rule: two feet down 0.12 s apart are two steps (a quick step into a stop); one foot twice in 0.15 s never is
		if t - prev < (0.15 if int(e[4]) == prev_foot else 0.119): dbl += 1
		prev = t; prev_foot = int(e[4])
		lines.append("STEP t %.3f %s db %.1f | grounded %s hs %.2f clip %s | nearest plant %+.0f ms" % [t, e[1], e[2], r[1], r[2], r[4], best * 1000.0])
	for p in moving_plants:
		var t: float = p[0]
		var hit := false
		for e in steps:
			if absf(float(e[0]) - t) <= 0.06: hit = true; break
		var nearland := false
		for e in heard:
			if e[1] == "land" and absf(float(e[0]) - t) < 0.2: nearland = true
		# flake498: a foot that glides in is heard as it comes within 12 mm of its floor, up to 67 ms before the plant this
		# scoring finds afterwards. How early depends on the idle pose he set off from (picked at random), so the 60 ms
		# above called a step that was played "silent" in some runs. That foot's own step, at most EARLY before, is it
		var own_step := false
		for e in steps:
			if int(e[4]) == int(p[1]) and float(e[0]) < t and t - float(e[0]) <= EARLY: own_step = true; break
		if hit or nearland: continue
		# t823: _plant plays one sound for two feet down within 0.12 s, so the second one is no missing step (at a full run they are 0.24 s apart)
		if steps.any(func(e): return t - float(e[0]) > 0.0 and t - float(e[0]) < 0.12):
			pair += 1; lines.append("PAIR t %.3f %s: right after the other foot" % [t, "L" if p[1] == 0 else "R"]); continue
		if covered.any(func(c): return int(c[1]) == int(p[1]) and absf(float(c[0]) - t) <= 0.06):
			under += 1; lines.append("COVERED t %.3f %s: by the turn skid" % [t, "L" if p[1] == 0 else "R"]); continue
		if own_step: early += 1; lines.append("EARLY t %.3f %s: its step came first" % [t, "L" if p[1] == 0 else "R"])
		else: missed += 1; lines.append("SILENT t %.3f %s hs %.2f clip %s" % [t, "L" if p[1] == 0 else "R", p[3], p[4]])
	for p in plants: lines.append("PLANT t %.3f %s grounded %s hs %.2f clip %s" % [p[0], "L" if p[1] == 0 else "R", p[2], p[3], p[4]])
	# landings: fall height vs level
	var lands: Array = heard.filter(func(e): return e[1] == "land")
	for e in lands:
		var t: float = e[0]
		var top := -INF; var yl := 0.0
		for r in rows:
			if float(r[0]) > t - 3.0 and float(r[0]) <= t: top = maxf(top, float(r[11]))
			if float(r[0]) <= t: yl = float(r[11])
		lines.append("LAND t %.3f db %.1f fall %.2f m" % [t, e[2], top - yl])
	# loops: when they stop vs when the move ends
	for e in heard:
		if e[3] == "loop": lines.append("LOOP t %.3f %s %s" % [e[0], e[1], "on" if e[2] > -100.0 else "off"])
	for e in heard:
		if e[3] == "play" and not String(e[1]).begins_with("step_") and (e[1] in MOVE_SOUNDS or String(e[1]).begins_with("move_")):
			var r := _row_at(e[0])
			lines.append("SND t %.3f %s db %.1f | grounded %s hs %.2f vy %.1f clip %s" % [e[0], e[1], e[2], r[1] if r else "?", r[2] if r else 0.0, r[3] if r else 0.0, r[4] if r else "?"])
	offs.sort()
	var med: float = offs[offs.size() / 2] if not offs.is_empty() else 0.0
	var summ := "[foley353] SUMMARY %s | steps %d, within 30 ms of a plant %d, off %d, airborne %d, standing %d, doubles %d | moving plants %d, silent %d, early (60-100 ms) %d, under a skid %d | median offset %+.0f ms | landings %d (floor layer %d) | with the other foot %d" % [
		"ON" if ON else "OFF", steps.size(), in_step, late, air, still, dbl, moving_plants.size(), missed, early, under, med * 1000.0, lands.size(), land_steps, pair]
	print(summ)
	lines.insert(0, summ)
	if a("--foley353-test"):
		# the drive's footsteps: 3 in 4 on a plant, none in the air, standing or doubled, at most 1 plant left silent,
		# turn skids on the floor's own set, every landing with its floor layer
		var bad: PackedStringArray = []
		if steps.size() < 10: bad.append("only %d steps" % steps.size())
		if in_step * 4 < steps.size() * 3: bad.append("%d of %d steps on a plant" % [in_step, steps.size()])
		if air > 0 or still > 0 or dbl > 0: bad.append("air %d standing %d doubles %d" % [air, still, dbl])
		if missed > 1: bad.append("%d plants silent" % missed)
		if land_steps < lands.size(): bad.append("landings without the floor layer")
		for e in heard:
			if e[3] == "skid" and String(e[1]).begins_with("step_gravel") and ON: bad.append("gravel skid")
		var res := "[foley353] TEST %s %s" % ["PASS" if bad.is_empty() else "FAIL", ", ".join(bad)]
		print(res); lines.insert(0, res)
		if not bad.is_empty(): (Engine.get_main_loop() as SceneTree).quit(1)      # sets the exit code (this node has left the tree by now)
	if out_path != "":
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		if f: f.store_string("\n".join(lines) + "\n")
