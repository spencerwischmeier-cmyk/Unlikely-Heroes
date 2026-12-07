extends Node
## anim108: animation smoothness audit + fixes for Vesk and the level-1 enemies (visual only; never touches
## velocity, timers or hitboxes). `--no-anim108` switches the fixes off (the probe still works for comparing).
## `--anim108-probe` logs, headless, during normal play / enemy-test:
##   - Vesk clip switches with a blend under ~0.08 s (key "from>to", count, shortest blend), attack clips marked
##     "atk" because they are meant to read instantly,
##   - yaw-rate spikes (rad/s) of Vesk's model and of bots / the boss (node, cap and model yaw),
##   - despawns of bots that vanish with no death animation.
## and prints a summary line every 20 s and on exit. Fixes: `fb()` lengthens too-short blends of non-attack
## transitions; `ease_yaw()` is used by the hornet / boss turn to cap the yaw rate; Vesk's land / hit / skid clips
## start from a short settle blend.
const SHORT := 0.08
static var off := OS.get_cmdline_user_args().has("--no-anim108")
static var probe := OS.get_cmdline_user_args().has("--anim108-probe")
static var blends := {}     # "who:from>to" -> [count, min blend, attack?]
static var spikes := {}     # "who" -> [count, max rad/s]
static var vanish := {}     # "kind" -> count
const ATTACK := ["melee", "m/slash_r", "m/slash_l", "dash", "jump"]
# minimum blend (s) for non-attack pairs that used to pop; keyed by the clip being entered
const MIN_IN := { "land": 0.1, "m/hit": 0.08, "m/stop": 0.1, "swing": 0.12, "m/slide": 0.1, "grind": 0.12 }
# clips we are leaving that need a longer ease out (an attack/dash/slide ending must not snap to the next pose)
const MIN_OUT := { "melee": 0.1, "m/slash_r": 0.1, "m/slash_l": 0.1, "dash": 0.1, "land": 0.1, "m/slide": 0.12 }

## Returns the blend to use for from -> to (and logs it with the probe).
static func fb(from: String, to: String, blend: float) -> float:
	var b := blend
	var atk := ATTACK.has(to)
	if not off and not atk:
		if MIN_IN.has(to): b = maxf(b, MIN_IN[to])
		if MIN_OUT.has(from): b = maxf(b, MIN_OUT[from])
	elif not off and atk and MIN_OUT.has(from) and not ATTACK.has(from):
		pass
	if probe and b < SHORT:
		var k := "%s>%s" % [from, to]
		var e: Array = blends.get(k, [0, 9.0, atk])
		e[0] += 1; e[1] = minf(e[1], b); blends[k] = e
	return b

## Eased yaw for something that used to snap to a target: cap the rate (rad/s) with an ease.
static func ease_yaw(from: float, to: float, ease_k: float, max_rate: float, dt: float) -> float:
	if off: return to
	var d := angle_difference(from, to)
	var step := d * (1.0 - exp(-ease_k * dt))
	return from + clampf(step, -max_rate * dt, max_rate * dt)

static func summary() -> String:
	var s := "[anim108-probe] SUMMARY short blends (<%.2fs):" % SHORT
	var keys := blends.keys(); keys.sort()
	var n := 0
	for k in keys:
		var e: Array = blends[k]; n += e[0]
		s += "\n  blend %s x%d min=%.3f%s" % [k, e[0], e[1], " (attack, intended)" if e[2] else ""]
	var sp := 0
	var ks := spikes.keys(); ks.sort()
	for k in ks:
		sp += spikes[k][0]
		s += "\n  yaw-spike %s x%d max=%.1f rad/s" % [k, spikes[k][0], spikes[k][1]]
	var vn := 0
	for k in vanish:
		s += "\n  vanish %s x%d" % [k, vanish[k]]
		if k.ends_with("instant-after-death"): vn += vanish[k]   # (despawn-alive = burst / zone teardown, informational)
	return s + "\n  TOTAL short_blends=%d yaw_spikes=%d vanishes=%d" % [n, sp, vn]

# ---------------- probe node ----------------
var _last := {}             # instance id -> [yaw_node, yaw_cap, yaw_model, name]
var _t := 0.0
var _logged := 0
var _seen := {}             # bots seen alive: id -> [kind, pos, dead flag]
const BOT_LIM := 22.0       # rad/s (~1260 deg/s) counts as a visible snap
const VESK_LIM := 22.0

func _ready() -> void:
	set_physics_process(probe)
	process_physics_priority = 100

func _yaw(n: Node3D) -> float:
	return n.global_transform.basis.get_euler().y if n else 0.0

func _spike(who: String, dt: float, cur: float, last: float, lim: float) -> void:
	var r := absf(angle_difference(last, cur)) / dt
	if r > lim:
		var e: Array = spikes.get(who, [0, 0.0]); e[0] += 1; e[1] = maxf(e[1], r); spikes[who] = e

func _physics_process(dt: float) -> void:
	if dt <= 0.0 or dt > 0.1: return
	_t += dt
	var p = Game.player
	if p and is_instance_valid(p) and p.get("model"):
		var y := _yaw(p.model)
		# the melee spin and the wall-kick twirl are deliberate full turns
		var deliberate: bool = p.spin_t > 0.0 or (p.apol != null and p.apol.twirl > 0.0)
		if _last.has(0) and not deliberate:
			_spike("vesk", dt, y, _last[0][0], VESK_LIM)
			if absf(angle_difference(_last[0][0], y)) / dt > VESK_LIM and _logged < 25:
				_logged += 1
				print("[anim108-probe] vesk yaw spike %.0f deg in %.3fs clip=%s melee_t=%.2f aim=%.2f pop=%.2f twist=%.2f kick=%s" % [rad_to_deg(angle_difference(_last[0][0], y)), dt, p.cur_anim, p.melee_t, p.aim_hold, p.yaw_pop, p.twist, p.kick_n])
		_last[0] = [y]
	for b in get_tree().get_nodes_in_group("targets"):
		if not is_instance_valid(b) or not (b is Node3D): continue
		var id := b.get_instance_id()
		var kind := "boss" if b.is_in_group("boss") else String(b.call("kind")) if b.has_method("kind") else b.get_class()
		var cap = b.get("cap") if "cap" in b else null
		var mdl = b.get("model") if "model" in b else null
		var cur := [_yaw(b), _yaw(cap) if cap is Node3D else 0.0, _yaw(mdl) if mdl is Node3D else 0.0]
		if _last.has(id) and not b.get("dead"):
			var l: Array = _last[id]
			for i in 3: _spike("%s:%s" % [kind, ["node", "cap", "model"][i]], dt, cur[i], l[i], BOT_LIM)
		_last[id] = cur
		var se: Array = _seen.get(id, [kind, b, -1.0])
		if b.get("dead") and se[2] < 0.0: se[2] = _t
		_seen[id] = se
	for id in _seen.keys():
		var e: Array = _seen[id]
		if not is_instance_valid(e[1]):
			var how := "despawn-alive" if e[2] < 0.0 else ("instant-after-death" if _t - e[2] < 0.15 else "")
			if how != "": var k := "%s:%s" % [e[0], how]; vanish[k] = vanish.get(k, 0) + 1
			_seen.erase(id); _last.erase(id)
	if fmod(_t, 20.0) < dt: print(summary())

func _exit_tree() -> void:
	if probe: print(summary())
