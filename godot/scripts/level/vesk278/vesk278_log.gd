extends Node
## vesk278 logger (`--vesk278-log`, passive: works under any driver, e.g. story-auto, ledge252's probe or vesk278's own
## drive). Runs after the player's physics step (the player advances its AnimationPlayer by hand there), every frame:
##   action   what Vesk is doing (start, stop, run, walk, turn, reverse, air, land_small, land_big, ledge, swing,
##            swing_release, dash, slide, wrench, wrench_cool, vault, idle), from the player's own state
##   clip     p.cur_anim and the AnimationPlayer's speed_scale; the stride speed it stands for (walk 5.6 / run 8.4 m/s at 1x)
##   pose     model-space positions of key bones (feet, hands, head, pelvis)
##   feet     world positions of the two foot bones
## and counts per action:
##   POP      a one-frame jump of a key bone in model space: > POP_M and > POP_K x its motion the frame before and after
##            (a clip switched with no blend, a pose that snaps), with the clip switch it sat on, if any
##   SLIDE    a planted foot (within PLANT_H of its lowest point over the last 0.4 s and moving < PLANT_V vertically) that moves
##            sideways over the ground: summed metres (> 2 mm a frame counts)
##   STRIDE   |clip stride speed / ground speed - 1| on walk / run frames (moonwalk / skate)
##   CUT      a clip switch made with less than 0.05 s of blend (from vesk278 hooks; the anim108 probe counts the rest)
##   WRENCH   the wrench clip ending (or changed away) while melee_t still runs, and swing clips started while cooling
## `--vesk278-each` prints each pop / big slide frame.

const POP_M := 0.05
const POP_K := 2.5
const PLANT_H := 0.035
const PLANT_V := 0.4      # m/s
const STRIDE := { "run": 8.4, "m/walk": 5.6 }

var p
var on_each := OS.get_cmdline_user_args().has("--vesk278-each")
var trace := OS.get_cmdline_user_args().has("--vesk278-trace")
var keys: Array = []      # bone ids
var key_names: Array = []
var feet: Array = []
var prev_ms: Array = []   # model-space positions, last frame
var prev_d: Array = []    # their motion last frame
var pend: Array = []      # the frame waiting for its next frame: [action, clip_switch, d[], t]
var prev_feet: Array = []
var foot_lo: Array = [INF, INF]
var foot_hist: Array = [[], []]    # each foot's height over the last 24 frames (its stance floor = the lowest)
var prev_clip := ""
var prev_ground := true
var prev_vy := 0.0
var land_left := 0.0
var land_kind := ""
var move_t := 0.0
var still_t := 0.0
var swing_was := false
var rel_left := 0.0
var prev_yaw := 0.0
var t := 0.0
var case := ""            # vesk278_drive's case name (rows '@case' add up per case)
var contact := {}          # clip -> Array of the planted foot's backward speed in model space / speed_scale (m/s at 1x)
var prev_mf: Array = []
var trans := {}            # "from>to" -> [count, slide m in the 0.3 s after the switch, peak foot m/s]
var stats := {}            # action -> {frames, pops, slide, stride_sum, stride_n, cuts, wrench}
var pop_keys := {}         # "from>to" or "action:bone" -> count
var last_switch := ""
var switch_age := 9.0
var melee_clip_was := false

func _ready() -> void:
	process_physics_priority = 1000
	process_priority = 1000

func _bind() -> bool:
	if p != null and is_instance_valid(p): return true
	p = Game.player
	if p == null or p.get("skel") == null or p.skel == null: p = null; return false
	var sk: Skeleton3D = p.skel
	keys.clear(); key_names.clear(); feet.clear()
	for n in ["foot.L", "foot.R", "hand.L", "hand.R", "head", "pelvis", "mixamorig_LeftFoot", "mixamorig_RightFoot", "mixamorig_LeftHand", "mixamorig_RightHand", "mixamorig_Head", "mixamorig_Hips"]:
		var i := sk.find_bone(n)
		if i >= 0: keys.append(i); key_names.append(n)
	# (`--vesk278-toe`, move495: follow the ball of the foot, which stays put while the heel lifts, instead of the ankle)
	for n in (["mixamorig_LeftToeBase", "mixamorig_RightToeBase"] if OS.get_cmdline_user_args().has("--vesk278-toe") else ["foot.L", "foot.R", "mixamorig_LeftFoot", "mixamorig_RightFoot"]):
		var i := sk.find_bone(n)
		if i >= 0 and feet.size() < 2: feet.append(i)
	prev_ms.clear(); prev_d.clear()
	print("[vesk278] bound: key bones %s, feet %d" % [key_names, feet.size()])
	return true

func _st(a: String) -> Dictionary:
	if not stats.has(a): stats[a] = { frames = 0, pops = 0, slide = 0.0, stride_sum = 0.0, stride_n = 0, cuts = 0, wrench = 0 }
	return stats[a]

func _add(act: String, f: String, v, cs := "") -> void:
	var e := _st(act); e[f] += v
	var c := cs if cs != "" else case
	if c != "":
		var ec := _st("@" + c); ec[f] += v

func _action(speed: float, dt: float) -> String:
	var g: bool = p.grounded
	if p.melee_t > 0.0: return "wrench"
	if p.get("vault_dur") and p.vault_dur > 0.0: return "vault"
	if p.ledge_t > 0.0: return "ledge"
	if p.swing_hook: return "swing"
	if rel_left > 0.0 and not g: return "swing_release"
	if p.dash_t > 0.0 or p.long_jump: return "dash"
	if p.sliding: return "slide"
	if p.riding: return "grind"
	if not g: return "air"
	if land_left > 0.0: return land_kind
	if p.melee_cd > 0.0 and speed < 0.6: return "wrench_cool"
	if speed > 0.6:
		var yr := absf(angle_difference(prev_yaw, atan2(p.velocity.x, p.velocity.z))) / maxf(dt, 1e-4)
		if p.skid_t > 0.0: return "reverse"
		if yr > 2.5: return "turn"
		if move_t < 0.6: return "start"
		return "walk" if p.cur_anim == "m/walk" else "run"
	if still_t < 0.7: return "stop"
	return "idle"

func _physics_process(dt: float) -> void:
	if not _bind(): return
	t += dt
	var sk: Skeleton3D = p.skel
	var speed := Vector2(p.velocity.x, p.velocity.z).length()
	var g: bool = p.grounded
	# event timers
	if g and not prev_ground and not p.riding:
		land_left = 0.6; land_kind = "land_big" if prev_vy < -9.0 else "land_small"
	land_left = maxf(0.0, land_left - dt)
	if not g: land_left = 0.0
	if swing_was and not p.swing_hook: rel_left = 0.8
	rel_left = maxf(0.0, rel_left - dt)
	swing_was = p.swing_hook != null
	if speed > 0.6 and g: move_t += dt; still_t = 0.0
	else:
		if speed <= 0.6: still_t += dt
		if speed <= 0.6: move_t = 0.0
	var act := _action(speed, dt)
	_add(act, "frames", 1)
	# clip switch
	var clip: String = p.cur_anim
	switch_age += dt
	var sw := ""
	if clip != prev_clip:
		sw = "%s>%s" % [prev_clip, clip]; last_switch = sw; switch_age = 0.0
		var tr0: Array = trans.get(sw, [0, 0.0, 0.0]); tr0[0] += 1; trans[sw] = tr0
	# wrench clip vs the swing timer
	var mel: bool = clip == "melee" or clip.begins_with("m/slash")
	if p.melee_t > 0.04 and melee_clip_was and not mel: _add(act, "wrench", 1); _note("wrench clip left early %s at melee_t %.2f" % [sw, p.melee_t])
	if p.melee_t > 0.04 and mel and p.anim.current_animation == "" : _add(act, "wrench", 1); _note("wrench clip finished with melee_t %.2f" % p.melee_t)
	melee_clip_was = mel and p.melee_t > 0.0
	# pose: model-space key bones
	var mxf: Transform3D = (p.model as Node3D).global_transform.affine_inverse() * sk.global_transform
	var ms: Array = []
	for i in keys: ms.append(mxf * sk.get_bone_global_pose(i).origin)
	var d: Array = []
	for k in ms.size(): d.append((ms[k] as Vector3).distance_to(prev_ms[k]) if prev_ms.size() == ms.size() else 0.0)
	# the waiting frame is a pop if its motion spikes against this frame's too
	if not pend.is_empty():
		var pd: Array = pend[2]
		for k in pd.size():
			var a: float = pd[k]
			var before: float = prev_d[k] if k < prev_d.size() else 0.0
			var after: float = d[k] if k < d.size() else 0.0
			if a > POP_M and a > POP_K * maxf(before, 0.004) and a > POP_K * maxf(after, 0.004):
				_add(pend[0], "pops", 1, pend[4])
				var why: String = pend[1] if pend[1] != "" else ("after " + last_switch if switch_age < 0.3 else "no switch")
				var kk: String = "%s | %s" % [pend[0], why]
				pop_keys[kk] = int(pop_keys.get(kk, 0)) + 1
				_note("POP %s %s %.3f m (before %.3f after %.3f) %s t=%.2f" % [pend[0], key_names[k], a, before, after, why, pend[3]])
				break
	pend = [act, sw, d, t, case]
	prev_d = pend[2] if prev_ms.size() == ms.size() else []
	prev_ms = ms
	# clip contact speed: the lower foot's backward speed in model space at 1x
	if feet.size() == 2 and absf(p.anim.speed_scale) > 0.2:
		var mf: Array = [mxf * sk.get_bone_global_pose(feet[0]).origin, mxf * sk.get_bone_global_pose(feet[1]).origin]
		if prev_mf.size() == 2:
			var lo := 0 if (mf[0] as Vector3).y < (mf[1] as Vector3).y else 1
			var dz: float = ((mf[lo] as Vector3).z - (prev_mf[lo] as Vector3).z) / dt * (p.model as Node3D).global_basis.get_scale().x
			var arr: Array = contact.get(clip, [])
			if arr.size() < 4000: arr.append(-dz / p.anim.speed_scale)
			contact[clip] = arr
		prev_mf = mf
	# feet: planted slide (world space)
	if g and not p.riding and feet.size() == 2:
		for f in 2:
			var wp: Vector3 = sk.global_transform * sk.get_bone_global_pose(feet[f]).origin
			var hist: Array = foot_hist[f]
			hist.append(wp.y)
			if hist.size() > 24: hist.pop_front()
			foot_lo[f] = hist.min()
			if prev_feet.size() == 2:
				var pv: Vector3 = prev_feet[f]
				var vy := absf(wp.y - pv.y) / maxf(dt, 1e-4)
				if wp.y - foot_lo[f] < PLANT_H and vy < PLANT_V:
					var h := Vector2(wp.x - pv.x, wp.z - pv.z).length()
					if h > 0.002 and h < 0.5:
						_add(act, "slide", h)
						if switch_age < 0.3 and last_switch != "":
							var tr: Array = trans.get(last_switch, [0, 0.0, 0.0])
							tr[1] += h; tr[2] = maxf(tr[2], h / dt); trans[last_switch] = tr
						if on_each and h > 0.03: _note("SLIDE %s foot %d %.3f m speed %.2f clip %s x%.2f" % [act, f, h, speed, clip, p.anim.speed_scale])
		if trace and prev_feet.size() == 2:
			var fl: Vector3 = sk.global_transform * sk.get_bone_global_pose(feet[0]).origin
			var fr: Vector3 = sk.global_transform * sk.get_bone_global_pose(feet[1]).origin
			var pl: Vector3 = prev_feet[0]; var pr: Vector3 = prev_feet[1]
			var mi: Transform3D = (p as Node3D).global_transform.affine_inverse() * sk.global_transform
			var ml: Vector3 = mi * sk.get_bone_global_pose(feet[0]).origin; var mr: Vector3 = mi * sk.get_bone_global_pose(feet[1]).origin
			var bi: Transform3D = (p.body as Node3D).global_transform.affine_inverse() * sk.global_transform
			print("[vesk278] TRM %s L %s  R %s  bodyL %s bodyR %s body rot %s scale %s pos %s" % [act, ml.snapped(Vector3.ONE * 0.01), mr.snapped(Vector3.ONE * 0.01), (bi * sk.get_bone_global_pose(feet[0]).origin).snapped(Vector3.ONE * 0.01), (bi * sk.get_bone_global_pose(feet[1]).origin).snapped(Vector3.ONE * 0.01), (p.body as Node3D).rotation.snapped(Vector3.ONE * 0.01), (p.body as Node3D).scale.snapped(Vector3.ONE * 0.01), (p.body as Node3D).position.snapped(Vector3.ONE * 0.01)])
			print("[vesk278] TR %s %s %s x%.2f v%.2f L y%.3f h%.2f  R y%.3f h%.2f  pos %.3f" % [case, act, clip, p.anim.speed_scale, speed, fl.y - p.global_position.y, Vector2(fl.x - pl.x, fl.z - pl.z).length() / dt, fr.y - p.global_position.y, Vector2(fr.x - pr.x, fr.z - pr.z).length() / dt, p.anim.current_animation_position])
		prev_feet = [sk.global_transform * sk.get_bone_global_pose(feet[0]).origin, sk.global_transform * sk.get_bone_global_pose(feet[1]).origin]
	else:
		foot_hist = [[], []]; prev_feet = []
	# stride vs ground speed
	if g and STRIDE.has(clip) and speed > 1.0:
		var ss: float = absf(p.anim.speed_scale) * float(STRIDE[clip])
		_add(act, "stride_sum", absf(ss / speed - 1.0)); _add(act, "stride_n", 1)
	prev_clip = clip
	prev_ground = g
	prev_vy = p.velocity.y
	if speed > 0.6: prev_yaw = atan2(p.velocity.x, p.velocity.z)

func cut(from: String, to: String, blend: float) -> void:
	if blend < 0.05 and from != to and Game.player:
		_add(_action(Vector2(Game.player.velocity.x, Game.player.velocity.z).length(), 1.0 / 60.0) if p else "?", "cuts", 1)
		var kk := "CUT %s>%s %.2f" % [from, to, blend]
		pop_keys[kk] = int(pop_keys.get(kk, 0)) + 1

func _note(s: String) -> void:
	if on_each: print("[vesk278]   " + s)

func report() -> void:
	print("[vesk278] TABLE action | frames | pops | slide m | slide cm/s | stride error | (unused) | wrench clip fights")
	var ks := stats.keys(); ks.sort()
	for a in ks:
		var e: Dictionary = stats[a]
		var secs: float = float(e.frames) / Engine.physics_ticks_per_second
		print("[vesk278] ROW %s | %d | %d | %.3f | %.1f | %s | %d | %d" % [a, e.frames, e.pops, e.slide, 100.0 * e.slide / maxf(secs, 0.01), ("%.2f" % (e.stride_sum / e.stride_n)) if e.stride_n > 0 else "-", e.cuts, e.wrench])
	for c in contact:
		var arr: Array = contact[c]
		arr.sort()
		if arr.size() > 20: print("[vesk278] CONTACT %s: lower foot moves back at median %.2f m/s (p25 %.2f, p75 %.2f) at 1x, %d samples" % [c, arr[arr.size() / 2], arr[arr.size() / 4], arr[arr.size() * 3 / 4], arr.size()])
	var tk := trans.keys(); tk.sort_custom(func(x, y): return trans[x][1] > trans[y][1])
	for k in tk: print("[vesk278] TRANS %s x%d: slide %.3f m in the 0.3 s after (%.3f m each), peak planted foot %.2f m/s" % [k, trans[k][0], trans[k][1], trans[k][1] / maxf(1, trans[k][0]), trans[k][2]])
	var pk := pop_keys.keys(); pk.sort_custom(func(x, y): return pop_keys[x] > pop_keys[y])
	for k in pk.slice(0, 40): print("[vesk278] WHERE %s x%d" % [k, pop_keys[k]])

func _exit_tree() -> void:
	report()
