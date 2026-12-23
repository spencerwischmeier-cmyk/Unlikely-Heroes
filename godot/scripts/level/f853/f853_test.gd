extends Node
## f853: `--f853-test=<edges file> [--f853-part=i/n] [--f853-ledges=20]` (with --no-title --no-bots --no-cutscenes
## --no-capture, and --fixed-fps 120 so that a frame is a physics tick). The edges come from `--ledge359-scan=<file>`.
## On the level's real ledges that take a ledge pull: run in, jump, double jump, catch; then the same climb again and again
## with one more jump press at every tick from 4 before the catch to 4 after he stands on top. What did each press do?
##   jump   he landed on top and jumped from there      kick   a wall kick
##   lost   nothing came of it (he stands on top)       fell   he never got on top
## f1078: `--f1078-plain=1` = no extra press, only: does the climb get him up? With `--f853-ledges=1000 --f1078-apart=1.2` every
## ledge of the level is climbed. `--f1078-yaw=25` = at an angle, `--f1078-step=3` = every third tick only, `--f1078-low=2.0` = lower ledges too,
## `--f1078-dash=30` = a dash that many ticks after the catch.

const AFTER := 150          # ticks watched after the press

var P: CharacterBody3D
var rows := {}              # phase -> { outcome -> count }

var _trace := OS.get_cmdline_user_args().has("--f853-trace")

func _ready() -> void:
	_go.call_deferred()

func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with(k + "="): return a.substr(k.length() + 1)
	return d

## only Vesk, his camera and the autoloads keep running: some thousand climbs are too slow with the whole level at work
func _still(n: Node) -> void:
	for c in n.get_children():
		if c == P or c == Game.cam or c.is_ancestor_of(P) or c.is_ancestor_of(Game.cam) or String(c.name).to_lower().contains("jump333") or String(c.name).to_lower().contains("input292"):
			if c != P and c != Game.cam: _still(c)
			continue
		c.set_process(false); c.set_physics_process(false)
		_still(c)

func _ticks(n: int) -> void:
	for i in n: await get_tree().physics_frame

func _go() -> void:
	while Game.player == null or Game.level == null: await get_tree().physics_frame
	await _ticks(120 * 14)
	P = Game.player
	_still(Game.main)
	await _all()
	for k in rows: print("[f853] SUM %s %s" % [k, rows[k]])
	print("[f853] done")
	get_tree().quit()

func _all() -> void:
	var part := _arg("--f853-part", "0/1").split("/")
	var i := -1
	var done := -1
	var only := _arg("--f853-only", "")      # numbers of the ledges to do, comma separated
	for e in _pick(int(_arg("--f853-ledges", "20"))):
		i += 1
		if only != "" and not (str(i) in only.split(",")): continue
		done += 1
		if done % int(part[1]) == int(part[0]): await _ledge(i, e)

## ledges high enough to need the pull, spread over the level: the candidates in a fixed shuffled order, 10 m apart
func _pick(n: int) -> Array:
	var all: Array = []
	var f := FileAccess.open(_arg("--f853-test", ""), FileAccess.READ)
	while f != null and not f.eof_reached():
		var s := f.get_line().split(" ")
		if s.size() < 5 or s[-1] != "bad=-" or float(s[3]) < float(_arg("--f1078-low", "2.7")) or float(s[3]) > 3.35: continue
		var l := s[0].split_floats(","); var d := s[1].split_floats(","); var w := s[2].split_floats(",")
		all.append({ lip = Vector3(l[0], l[1], l[2]), into = Vector3(d[0], 0, d[1]).normalized(), low = Vector3(w[0], w[1], w[2]), h = float(s[3]) })
	var rng := RandomNumberGenerator.new(); rng.seed = 853
	for k in range(all.size() - 1, 0, -1):
		var j := rng.randi_range(0, k); var t = all[k]; all[k] = all[j]; all[j] = t
	var out: Array = []
	for e in all:
		if out.size() >= n * 3: break      # (spares: some have no run-up or no catch)
		if out.any(func(o): return (o.lip as Vector3).distance_to(e.lip) < float(_arg("--f1078-apart", "8"))): continue
		out.append(e)
	return out

func _key(down: bool) -> void:
	for x in InputMap.action_get_events("jump"):
		if x is InputEventKey:
			var e: InputEventKey = x.duplicate(); e.pressed = down; Input.parse_input_event(e); return

func _fwd(on: bool) -> void:
	if on: Input.action_press("move_forward")
	else: Input.action_release("move_forward")

## one climb; press = tick of the third press after the first jump (-1 none). Returns what happened, in ticks from the first jump
func _climb(e: Dictionary, back: float, second: int, press: int) -> Dictionary:
	_key(false); _fwd(false)
	var yaw := atan2(e.into.x, e.into.z) + deg_to_rad(float(_arg("--f1078-yaw", "0")))
	P.global_position = e.low - e.into * back + Vector3(0, 0.05, 0); P.velocity = Vector3.ZERO
	P.cam.yaw = yaw; P.face_yaw = yaw; P.respawn_pos = P.global_position
	P.jumps = 0; P.jump_buf = 0.0; P.ledge_t = 0.0; P.ledge_used = false; P.riding = false; P.swing_hook = null
	P.sliding = false; P.slam = 0; P.coyote = 0.0; P.wall_t = 0.0; P.kick_n = Vector3.ZERO; P.vault_dur = 0.0
	Game.input_locked = false
	await _ticks(24)
	var y0 := P.global_position.y
	var r := { off = 0.0, high = 0.0, catch_ = -1, top = -1, kick = -1, jump = -1, pops = 0, fail = P.global_position.distance_to(e.low - e.into * back) > 0.4 }
	_fwd(true)
	var last_t: float = P.ledge_t
	var end: int = maxi(press, 90) + AFTER
	var vy0 := 0.0; var dash := int(_arg("--f1078-dash", "0"))
	for i in end:
		if i == 0 or i == second or i == press: _key(true)
		if dash > 0 and r.catch_ >= 0 and i == int(r.catch_) + dash: Input.action_press("dash")
		if dash > 0 and r.catch_ >= 0 and i == int(r.catch_) + dash + 6: Input.action_release("dash")
		if i == second - 6 or i == second + 8 or press >= 0 and i == press + 8: _key(false)
		await get_tree().physics_frame
		if _trace: print("[f853t] %d y %.2f vy %.2f j%d held %s g %s buf %.2f ledge %.2f wall %s/%.2f off %.2f" % [i, P.global_position.y - y0, P.velocity.y, P.jumps, Input.is_action_pressed("jump"), P.grounded, P.jump_buf, P.ledge_t, P.is_on_wall(), P.wall_t, (e.lip - P.global_position).dot(e.into)])
		if P.velocity.y > vy0 + 3.0 and P.velocity.y > 4.0 and not (r.catch_ < 0 and P.ledge_t > 0.1 and last_t <= 0.0): r.pops += 1
		vy0 = P.velocity.y
		if r.catch_ < 0 and P.ledge_t > 0.1 and last_t <= 0.0: r.catch_ = i
		last_t = P.ledge_t
		r.high = maxf(r.high, P.global_position.y - y0)
		if r.kick < 0 and P.kick_n != Vector3.ZERO: r.kick = i
		var on: bool = P.grounded and P.global_position.y > e.lip.y - 0.15
		if on and r.top < 0: r.top = i; r.off = (P.global_position - e.lip).dot(e.into)
		if on: _fwd(false)
		if r.top >= 0 and r.jump < 0 and not P.grounded and P.jumps == 1 and P.velocity.y > 5.0: r.jump = i
		if r.jump >= 0 and i > r.jump + 40 or (press < 0 and r.top >= 0 and i > r.top + 8): break
	_key(false); _fwd(false)
	return r

func _ledge(n: int, e: Dictionary) -> void:
	var name_ := "%d (%.1f, %.1f, %.1f) %.2f m" % [n, e.lip.x, e.lip.y, e.lip.z, e.h]
	var why := ""
	if _arg("--f1078-plain", "") != "":      # only: does a plain climb get him up?
		var ln := ""; var got := 0; var drop := 0
		for back: float in [0.9, 0.4]:
			if back < 0.5 and (got > 0 or drop > 0): break
			for second in [44, 30]:
				var r: Dictionary = await _climb(e, back, second, -1)
				if r.fail: ln += " blocked"; continue
				if r.catch_ >= 0 and r.top < 0: drop += 1
				if r.top >= 0: got += 1
				ln += " [c%d t%d k%d rose %.2f in %.1f went %.1f end %.2f]" % [r.catch_, r.top, r.kick, r.high, r.off, (P.global_position - e.lip).dot(e.into), P.global_position.y - e.lip.y]
		print("[f1078] %s %s up %d dropped %d %s" % ["DROP" if drop > 0 else "ok", name_, got, drop, ln])
		return
	for back: float in [0.9, 0.4]:
		for second in [44, 20, 60, 30]:
			var r: Dictionary = await _climb(e, back, second, -1)
			why += " | %.1f/%d %s" % [back, second, "blocked" if r.fail else "catch %d top %d kick %d rose %.2f in %.1f" % [r.catch_, r.top, r.kick, r.high, r.off]]
			if r.fail or r.catch_ < 0 or r.top < 0 or r.kick >= 0 or r.off > 2.3: continue     # (over 2.3 m in: he sailed over a thin top and came down on something else)
			var c := {}
			var line := ""
			for press in range(maxi(int(r.catch_) - 4, second + 9), int(r.top) + 5, int(_arg("--f1078-step", "1"))):
				var q: Dictionary = await _climb(e, back, second, press)
				if q.fail or q.catch_ < 0 and press > r.catch_ + 1: line += "?"; continue
				var what := "kick" if q.kick >= 0 else ("jump" if q.jump >= 0 else ("fell" if q.top < 0 else "lost"))
				if what == "jump" and q.pops > 3: what = "Double%d" % q.pops
				var d := press - int(q.catch_) if q.catch_ >= 0 else -9
				var ph := "before the catch" if d < 0 else ("in the pull" if d < 20 else ("over the lip" if q.top < 0 or press < q.top else "on top"))
				var o: Dictionary = rows.get_or_add(ph, {}); o[what] = int(o.get(what, 0)) + 1
				var o2: Dictionary = c.get_or_add(ph, {}); o2[what] = int(o2.get(what, 0)) + 1
				line += what[0]
			print("[f853] ledge %s from %.1f m, second jump at %d: catch %d top %d  %s  %s" % [name_, back, second, r.catch_, r.top, line, c])
			return
	print("[f853] no catch at %s: %s" % [name_, why])
