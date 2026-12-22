extends "res://scripts/level/pad498/pad498_probe.gd"
## i676 / i677 probe: the 12-22 swing, curb and pause changes with real pad or keyboard / mouse events. `--i676-probe=<parts>`
## (comma list, default all; `--no-title --no-bots --no-cutscenes --no-capture --pad-style=ps|xbox --save=<own>
## --rumble424-log=<file>`, its own XDG_DATA_HOME: it rebinds), `--i676-dev=pad|kb|both`, then quits.
##   trig    JUMP / DASH / HOOK / WRENCH on a trigger: one uneven pull must count as one press
##   swing   the four hook chains by hand (stick or WASD steered, camera left alone or turned by hand), HOOK as bound and rebound:
##           the prompt's button, a press attaches, one hook rumble each, he lands
##   low     hooks s661 calls too high: does the prompt flash in a double jump, what the NO HOOK card says
##   words   the NO HOOK IN REACH and HOOK TOO HIGH cards with HOOK on every kind of button
##   curb    the gardens walkway lip and pier_b: run / push at the curb, jump over it to the hook
##   mouse   the mouse turns the view in a swing as on the ground; HOOK on the wheel and the middle
##           button; E held down with key repeats; FIRE held through a swing; RESUME clicked: no shot, no jump, the view stays
##   pause   Options / touchpad / Esc in a run, a jump, a swing and with HOOK held: one frame to open, nothing left over
const I292 := preload("res://scripts/level/input292/input292.gd")
const R424 := preload("res://scripts/level/rumble424/rumble424.gd")
const H153 := preload("res://scripts/level/trav153/trav153_hook.gd")
const P496 := preload("res://scripts/level/pad496/pad496.gd")
const S380P := preload("res://scripts/level/swing380/swing380_probe.gd")
const KEYS := {fire = -1, jump = KEY_SPACE, dash = KEY_SHIFT, hook = KEY_E, melee = KEY_F, pause = KEY_ESCAPE}
var devs := [1, 0]
var dev := 1
var bound := {}       # row -> code / key put on it
var held := {}
var L
var _read := 0
var only_chain := ""      # `--i676-chain=<chain>`: one chain of the swing part

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; process_priority = 2000
	parts = ["trig", "swing", "low", "words", "curb", "pause", "mouse"]
	L = get_parent()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--i676-probe="): parts = Array(a.get_slice("=", 1).split(","))
		if a.begins_with("--i676-chain="): only_chain = a.get_slice("=", 1)
		if a.begins_with("--i676-dev="): devs = {pad = [1], kb = [0], both = [1, 0]}[a.get_slice("=", 1)]
	_run.call_deferred()

func say(s: String) -> void: print("[i676] " + s)
func dn() -> String: return ["keys", "pad"][dev]

# ---------------------------------------------------------------- hands
func act(a: String, on: bool) -> void:
	if on: held[a] = true
	else: held.erase(a)
	if dev == 1:
		var c: String = "b:%d" % JOY_BUTTON_START if a == "pause" else Pad.code(a)
		if c.begins_with("a:"): axis(int(c.substr(2)), 1.0 if on else 0.0)
		else: button(int(c.substr(2)), on)
		return
	var kc: String = bound.get(a, "m:1" if a == "fire" else "")
	if kc.begins_with("m:"):
		var e := InputEventMouseButton.new(); e.button_index = int(kc.substr(2)) as MouseButton; e.pressed = on; Input.parse_input_event(e)
	else: k(int(kc.substr(2)) if kc != "" else KEYS[a], on)

var _wasd := [0, 0]
## push toward a world direction (Vector3.ZERO = let go): the stick to the degree, the keys to the nearest eighth
func steer(dir: Vector3) -> void:
	var v := Vector2.ZERO
	if dir != Vector3.ZERO:
		var y: float = Game.cam.yaw
		var a := Vector3(sin(y), 0, cos(y)).signed_angle_to(dir, Vector3.UP)
		v = Vector2(-sin(a), -cos(a))
	if dev == 1: axis(0, v.x); axis(1, v.y); return
	var w := [0, 0]
	if v != Vector2.ZERO: w = [int(signf(v.x)) if absf(v.x) > 0.38 else 0, int(signf(v.y)) if absf(v.y) > 0.38 else 0]
	for i in 2:
		if w[i] == _wasd[i]: continue
		var ks: Array = [[KEY_A, KEY_D], [KEY_W, KEY_S]][i]
		if _wasd[i] != 0: k(ks[0 if _wasd[i] < 0 else 1], false)
		if w[i] != 0: k(ks[0 if w[i] < 0 else 1], true)
	_wasd = w

func let_go() -> void:
	for a in held.keys(): act(a, false)
	steer(Vector3.ZERO); rest()

func bind(row: String, c: String) -> void:
	if dev == 1: Pad.bind(row, c)
	else: PCS.bind(row, 0, c); bound[row] = c
func unbind() -> void: Pad.reset(); PCS.reset_keys(); bound.clear()

func rows() -> Array:
	var out := []
	var ls := FileAccess.get_file_as_string(R424._log_path).split("\n", false)
	for i in range(_read, ls.size()): out.append(ls[i].split("\t"))
	_read = ls.size()
	return out
func felt(key: String) -> Array:      # [played, dropped]
	var n := [0, 0]
	for c in rows():
		if c.size() > 2 and c[2] == key: n[0 if c[1] == "out" else 1] += 1
	return n

func put(p: Vector3, yaw: float) -> void:
	var pl = Game.player
	pl.riding = false; pl.swing_hook = null; pl.rope.visible = false; pl.h81 = {}; pl.vault_dur = 0.0; pl.dash_cd = 0.0; pl.dash_t = 0.0
	pl.slam = 0; pl.jumps = 0; pl.s232 = {}; pl.respawn_pos = p; H153.buf = 0.0
	for i in 40:
		pl.global_position = p; pl.velocity = Vector3.ZERO; pl.face_yaw = yaw; pl.vis_off = Vector3.ZERO; Game.cam.yaw = yaw; Game.cam.pitch = 0.0
		await get_tree().physics_frame

func each_dev(f: Callable) -> void:
	for d in devs:
		dev = d; await to(d); await f.call(); let_go(); unbind(); await real(100)

func want_key() -> String: return Pad.btn("hook") if dev == 1 else PCS.label("hook", "E")
## the keycap the prompt draws (hud._draw_prompt's own rules)
func prompt_key() -> String:
	var s: String = Game.hud.prompt_text.strip_edges(); var sp := s.find("  ")
	if sp <= 0 or sp > P496.prompt_len(dev == 1): return "(as text) " + s
	var key := s.substr(0, sp)
	return PCS.label("interact", "E") if key == "E" and not Game.hud._pad() else key

# ---------------------------------------------------------------- trig
func _trig() -> void:
	if not 1 in devs: return
	dev = 1; await to(1)
	var pulls := {quick = [0.35, 0.6, 1.0, 1.0, 0.5, 0.0], uneven = [0.2, 0.45, 0.58, 0.72, 0.9, 1.0, 0.98, 1.0, 0.97, 1.0, 0.96, 0.9, 0.7, 0.55, 0.3, 0.0],
		held = [0.4, 0.8, 1.0, 0.99, 1.0, 0.98, 1.0, 0.99, 1.0, 0.98, 1.0, 0.99, 1.0, 0.98, 1.0, 0.99, 1.0, 0.98, 1.0, 0.99, 1.0, 0.6, 0.2, 0.0]}
	for row in ["jump", "dash", "melee", "hook"]:
		Pad.reset(); Pad.bind(row, "a:4"); await real(60)
		for kind in pulls:
			await place(); await secs(1.2); I292.pressed(row)
			var n := 0; var top := 0; var seen := 0; var was := false; var pl = Game.player
			for v in pulls[kind]:
				axis(4, v)
				for i in 2:
					await get_tree().physics_frame
					top = maxi(top, int(pl.jumps))
					var on: bool = float(pl.melee_t) > 0.0 if row == "melee" else (float(pl.dash_t) > 0.0 if row == "dash" else false)
					if on and not was: n += 1
					was = on
					if row == "hook": seen += 1 if H153._armed and H153.buf >= H153.BUF - 0.001 else 0
			for i in 40:
				await get_tree().physics_frame; top = maxi(top, int(pl.jumps))
			var ok: bool = {jump = top == 1, dash = n == 1, melee = n == 1, hook = seen == 1}[row]
			check("%s on L2, %s pull = one press" % [row, kind], ok, "jumps %d, starts %d, hook presses %d" % [top, n, seen])
	Pad.reset(); await place(); await secs(1.0); button(JOY_BUTTON_A, true); await secs(0.2); button(JOY_BUTTON_A, false); await secs(0.1)
	check("jump on Cross (control)", int(Game.player.jumps) == 1, "jumps %d" % Game.player.jumps)
	unbind(); rest()

# ---------------------------------------------------------------- swing
func _swing() -> void:
	M = get_tree().root.find_child("Menus", true, false)
	var s = S380P.new(); s.L = L
	var cases: Dictionary = s._cases()
	await each_dev(func():
		var lays: Array = [["as bound", ""], ["on Square", "b:2"], ["on D-pad up", "b:11"], ["on L2", "a:4"]] if dev == 1 else [["as bound", ""], ["on G", "k:%d" % KEY_G], ["on mouse 4", "m:%d" % MOUSE_BUTTON_XBUTTON1]]
		for lay in lays:
			unbind()
			if lay[1] != "": bind("hook", lay[1])
			await real(60)
			for ch in cases:
				if only_chain != "" and not ch in only_chain.split(","): continue
				for hands in ["cam still", "cam turned"]: await _one(s, ch, cases[ch], lay[0], hands))
	s.free()

func _one(s, ch: String, c: Array, lay: String, hands: String) -> void:
	var pl = Game.player
	var yaw: float = c[1]; var dir := Vector3(sin(yaw), 0, cos(yaw)); var rect: Rect2 = c[4]
	var sp: Vector3 = c[0] - dir * 5.0
	var fl: Vector3 = s._floor(sp.x, sp.z, c[0].y + 1.0)
	sp = fl + Vector3(0, 0.05, 0) if fl != Vector3.INF and absf(fl.y - c[0].y) < 0.6 else c[0]
	let_go(); await put(sp, yaw); felt("hook")
	var t := 0.0; var press_t := -9.0; var used := 0; var was: Node3D = null; var bad := ""; var miss := 0; var gr := 0; var end := "timeout"; var flick := 0; var lost := 0
	var on_t := -1.0
	while t < 9.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		var p: Vector3 = pl.global_position
		var goal := dir
		if used > 0:
			var hs: Array = L.hooks.filter(func(h): return h != was and h.global_position.distance_to(p) < 16.0 and (h.global_position - p).dot(dir) > 1.0) if used == 1 else []
			var g: Vector3 = (hs[0] as Node3D).global_position if not hs.is_empty() else Vector3(rect.get_center().x, p.y, rect.get_center().y)
			goal = Vector3(g.x - p.x, 0, g.z - p.z).normalized()
		if hands == "cam turned": Game.cam.yaw += clampf(angle_difference(Game.cam.yaw, atan2(goal.x, goal.z)), -0.06, 0.06)
		steer(goal)
		if flags() != [dev, dev, dev]: lost += 1
		if pl.swing_hook != null and pl.swing_hook != was: used += 1; was = pl.swing_hook; act("hook", false); on_t = -1.0
		if pl.swing_hook == null and pl.hook_target != null and used < 2 and pl.hook_target != was:
			if on_t < 0.0: on_t = t
			await get_tree().process_frame
			if t > on_t + 0.03 and pl.hook_target != null and pl.swing_hook == null:
				var got := prompt_key()
				if got != want_key(): bad = got
			if not held.has("hook") and t > on_t + 0.12 and t > press_t + 0.3: act("hook", true); press_t = t
		elif on_t > 0.0 and pl.hook_target == null and pl.swing_hook == null: flick += 1; on_t = -1.0
		if held.has("hook") and t > press_t + 0.08:
			act("hook", false)
		if press_t > 0.0 and pl.swing_hook == null and pl.hook_target != null and t > press_t + 0.25 and t < press_t + 0.27: miss += 1
		if p.y < float(c[3]) - 16.0: end = "fell"; break
		gr = gr + 1 if pl.grounded and pl.swing_hook == null and used > 0 else 0
		if gr >= 4: end = "landed" if rect.grow(0.5).has_point(Vector2(p.x, p.z)) and absf(p.y - float(c[3])) < 2.5 else "other floor"; break
	let_go(); await secs(0.3)
	var f := felt("hook")
	var rum: bool = f[0] == used if dev == 1 else true
	check("%s, HOOK %s, %s, %s" % [dn(), lay, ch, hands], bad == "" and miss == 0 and lost == 0 and used == 2 and rum and end == "landed",
		"%s, %d swings, rumble %d (+%d dropped), prompt %s, misses %d, prompt gaps %d, hand lost %d" % [end, used, f[0], f[1], bad if bad != "" else "ok", miss, flick, lost])

# ---------------------------------------------------------------- low
func _low() -> void:
	var s = S380P.new(); s.L = L
	await each_dev(func():
		for hi in L.hooks.size():
			var N: Vector3 = L.hooks[hi].global_position
			# the floors under each hook he could stand on, 12.5 m or more down but inside the reach
			var seen := []
			for r in [0.0, 3.0, 6.0]:
				for a in 8:
					if r == 0.0 and a > 0: continue
					var x: float = N.x + r * cos(a * PI / 4); var z: float = N.z + r * sin(a * PI / 4)
					var top: float = N.y - 1.0
					for g in 8:
						var f: Vector3 = s._floor(x, z, top)
						if f == Vector3.INF: break
						top = f.y - 1.0
						if N.y - f.y > 12.5 and N.distance_to(f) < 17.0: seen.append(f); break
			if seen.is_empty(): continue
			for f in [seen[0], seen[-1]]:
				var to_h := Vector3(N.x - f.x, 0, N.z - f.z)
				await put(f + Vector3(0, 0.05, 0), atan2(to_h.x, to_h.z) if to_h.length() > 0.2 else 0.0)
				if s._body_clip(Game.player) or absf(Game.player.global_position.y - f.y) > 0.5: continue
				await secs(0.3)
				var stand: Node3D = Game.player.hook_target
				_wipe(); H153._toasts = 0; H153._toast_t = -99.0
				act("hook", true); await secs(0.08); act("hook", false); await secs(0.5)
				var card := _low_card()
				act("jump", true); await secs(0.35); act("jump", false); await secs(0.05); act("jump", true)
				var shown := 0; var lo := 99.0; var i := 0; var up := 0.0
				while i < 90:
					await get_tree().physics_frame; i += 1; up = maxf(up, Game.player.global_position.y - f.y)
					if Game.player.hook_target != null: shown += 1; lo = minf(lo, Game.player.hook_target.global_position.y - Game.player.global_position.y)
				act("jump", false)
				say("low %s hook %d %.1f m over %s: standing target %s, card '%s', in a double jump (%.1f m up) the prompt shows %d ticks (nearest %.1f m)" % [dn(), hi, N.y - f.y, f.snapped(Vector3.ONE * 0.1), stand != null, card, up, shown, lo]))
	s.free()

func _wipe() -> void:
	for c in Game.hud.toast_box.get_children(): Game.hud.toast_box.remove_child(c); c.queue_free()
	if Game.hud.h93: Game.hud.h93.queue.clear()
func _low_card() -> String:
	if Game.hud.h93: for q in Game.hud.h93.queue: if str(q.title).contains("HOOK"): return q.title + ": " + q.sub
	for c in Game.hud.toast_box.get_children():
		if c.has_meta("raw") and str(c.get_meta("raw")[0]).contains("HOOK"): return "%s: %s" % c.get_meta("raw")
	return ""

## the NO HOOK and HOOK TOO HIGH cards with HOOK on every kind of button
func _words() -> void:
	M = get_tree().root.find_child("Menus", true, false)
	Game.hud.h93 = null
	await each_dev(func():
		var lays: Array = [["", "L1" if Pad.ps() else "LB"], ["b:2", "SQUARE" if Pad.ps() else "X"], ["b:11", "D-PAD UP"], ["a:4", "L2" if Pad.ps() else "LT"]] if dev == 1 else [["", "E"], ["k:%d" % KEY_G, "G"], ["m:%d" % MOUSE_BUTTON_XBUTTON1, ""]]
		for lay in lays:
			unbind()
			if lay[0] != "": bind("hook", lay[0])
			var word: String = lay[1] if lay[1] != "" else PCS.label("hook", "E")
			for w in [["NO HOOK IN REACH", home + Vector3(0, 0.05, 0)], ["HOOK TOO HIGH", Vector3(-78.0, 10.05, -63.3)]]:
				await put(w[1], 0.0); await secs(0.3)
				_wipe(); H153._toasts = 0; H153._toast_t = -99.0
				act("hook", true); await secs(0.08); act("hook", false); await secs(0.6)
				var card := _low_card()
				check("%s card, HOOK on %s" % [w[0], word], card.begins_with(w[0]) and card.ends_with("press %s." % word), card))

# ---------------------------------------------------------------- curb
func _curb() -> void:
	var spots := [["gardens lip", Vector3(-50.1, 8.8, -38.4), Vector3(1, 0, 0), Vector3(-44, 15.3, -40)], ["pier_b", Vector3(80.0, 4.0, -2.3), Vector3(-1, 0, 0), Vector3.INF]]
	await each_dev(func():
		for sp in spots:
			for deg in [0.0, 30.0, -30.0]:
				for push in ([1.0, 0.6] if dev == 1 else [1.0]):
					var out: Vector3 = (sp[2] as Vector3).rotated(Vector3.UP, deg_to_rad(deg))
					var from: Vector3 = sp[1] - sp[2] * 2.0 + Vector3(0, 0.05, 0)
					let_go(); await put(from, atan2(out.x, out.z)); rows()
					var y0: float = Game.player.global_position.y; var last := Vector3.ZERO; var shake := 0; var pv := Vector3.ZERO; var anim := {}
					for i in 150:
						_steer_k(out, push)
						await get_tree().physics_frame
						var v: Vector3 = Game.player.velocity; v.y = 0
						if i > 60 and v.length() > 0.5 and pv.length() > 0.5 and v.dot(pv) < 0.0: shake += 1
						pv = v
						if Game.player.global_position.y < y0 - 1.5: break
					let_go()
					var fell: bool = Game.player.global_position.y < y0 - 1.5
					var n := rows().filter(func(c): return c.size() > 2 and c[1] == "out" and c[2] != "other").size()      # ("other" = the side job whose start pad is here)
					check("%s, %s, push %.1f at %+.0f deg: the curb holds, no buzz" % [dn(), sp[0], push, deg], not fell and n == 0 and shake < 4, "fell %s, rumbles %d, jitters %d, at %s" % [fell, n, shake, Game.player.global_position.snapped(Vector3.ONE * 0.1)])
			if sp[3] == Vector3.INF: continue
			for wait in [0.05, 0.2]:
				var N: Vector3 = sp[3]; var e: Vector3 = sp[1]
				var d := Vector3(N.x - e.x, 0, N.z - e.z).normalized()
				let_go(); await put(e - sp[2] * 3.0 + Vector3(0, 0.05, 0), atan2(d.x, d.z)); felt("hook")
				var j := false; var pr := false; var at := false; var bad := ""; var jt := 0.0
				for i in 150:
					steer(d); await get_tree().physics_frame
					var pl = Game.player
					if not j and (e - pl.global_position).dot(sp[2]) < 1.2: act("jump", true); j = true; jt = i / 60.0
					if j and held.has("jump") and i / 60.0 > jt + 0.3: act("jump", false)
					if j and not pr and i / 60.0 > jt + 0.25 + wait and pl.hook_target != null:
						bad = "" if prompt_key() == want_key() else prompt_key()
						act("hook", true); pr = true
					if pl.swing_hook != null: at = true; break
				await secs(0.1); act("hook", false); var f := felt("hook"); let_go()
				check("%s, jump over the %s curb and hook, %.2f s" % [dn(), sp[0], wait], at and bad == "" and (dev == 0 or f[0] == 1), "attached %s, prompt %s, rumble %d" % [at, bad if bad else "ok", f[0]]))

func _steer_k(dir: Vector3, kf: float) -> void:
	steer(dir)
	if kf < 1.0: axis(0, Input.get_joy_axis(0, JOY_AXIS_LEFT_X)); var y: float = Game.cam.yaw; var a := Vector3(sin(y), 0, cos(y)).signed_angle_to(dir, Vector3.UP); axis(0, -sin(a) * kf); axis(1, -cos(a) * kf)

# ---------------------------------------------------------------- pause
func _pause() -> void:
	M = get_tree().root.find_child("Menus", true, false)
	var s = S380P.new(); s.L = L
	var c: Array = s._cases()["hooks_docks"]
	var dir := Vector3(sin(float(c[1])), 0, cos(float(c[1])))
	await each_dev(func():
		var opens: Array = [["Options", JOY_BUTTON_START], ["touchpad", JOY_BUTTON_TOUCHPAD]] if dev == 1 else [["Esc", 0]]
		for op in opens:
			for how in ["run", "jump", "swing", "hook held", "quick"]:
				for leave in (["Cross", "Circle", "same"] if dev == 1 else ["Space", "Enter", "Esc"]):
					var pl = Game.player
					let_go()
					if how == "swing" or how == "hook held":
						await put(c[0] - dir * 2.0, c[1])
						for i in 60:
							steer(dir); await get_tree().physics_frame
							if pl.hook_target != null and not held.has("hook"): act("hook", true)
							if pl.swing_hook != null: break
						if how == "swing": act("hook", false)
						await secs(0.2)
					else:
						await place(); steer(Vector3(0, 0, 1)); await secs(0.4)
						if how == "jump": act("jump", true); await secs(0.15)
					rows()
					var b := _snap(); var f0 := Engine.get_process_frames()
					_btn(op[1], true)
					while M.state != "pause" and Engine.get_process_frames() - f0 < 30: await get_tree().process_frame
					var n := Engine.get_process_frames() - f0
					b = _snap()
					await real(20 if how == "quick" else 60); _btn(op[1], false); await real(10 if how == "quick" else 350)
					var u := _snap(); var smooth: bool = get_tree().physics_interpolation
					var words := _hints_all(M)
					if held.has("jump"): act("jump", false)
					match leave:
						"Cross": button(JOY_BUTTON_A, true)
						"Circle": button(JOY_BUTTON_B, true)
						"Space": k(KEY_SPACE)
						"Enter": k(KEY_ENTER)
						_: _btn(op[1], true)
					if leave != "same" and leave != "Esc" and leave != "Circle":      # (a menu button acts as it is let go)
						await real(50); button(JOY_BUTTON_A, false) if leave == "Cross" else k(KEY_SPACE if leave == "Space" else KEY_ENTER, false)
					var t0 := Time.get_ticks_msec()
					while get_tree().paused and Time.get_ticks_msec() - t0 < 1500: await get_tree().process_frame
					var fp := Engine.get_physics_frames(); var did := {}
					while Engine.get_physics_frames() - fp < 15:
						await get_tree().physics_frame
						if float(pl.dash_t) > 0.0: did["dash"] = 1
						if int(pl.jumps) > int(b.jumps): did["jump"] = 1
						if b.swing and pl.swing_hook == null: did["let go"] = 1
						if not b.swing and pl.swing_hook != null: did["swing"] = 1
						if float(pl.melee_t) > 0.0: did["wrench"] = 1
					for bt in [JOY_BUTTON_A, JOY_BUTTON_B]: if dev == 1: button(bt, false)
					if dev == 0: k(KEY_SPACE, false); k(KEY_ENTER, false)
					_btn(op[1], false)
					var buzz := rows().filter(func(r): return r.size() > 2 and r[1] == "out" and r[2] in ["hook", "land", "rail"]).size()
					var word_bad: bool = (words.contains("Esc") if dev == 1 else words.contains("CIRCLE"))
					check("%s, %s in a %s, %s leaves" % [dn(), op[0], how, leave], n <= 2 and u.pos.is_equal_approx(b.pos) and u.swing == b.swing and M.state == "" and not get_tree().paused and did.is_empty() and get_tree().physics_interpolation and not word_bad and (buzz == 0 or how == "jump"),
						"opened in %d frames, moved %.2f m, state '%s', did %s, smoothing under menu %s / after %s, buzz %d%s" % [n, u.pos.distance_to(b.pos), M.state, did.keys(), smooth, get_tree().physics_interpolation, buzz, "  WORDS " + words.right(140) if word_bad else ""])
					if M.state != "": M.close_pause(); await real(200))
	s.free()

func _btn(b: int, on: bool) -> void:
	if dev == 1: button(b, on)
	else: k(KEY_ESCAPE, on)
func _snap() -> Dictionary:
	var pl = Game.player
	return {pos = pl.global_position, vel = pl.velocity, jumps = pl.jumps, swing = pl.swing_hook != null}

# ---------------------------------------------------------------- mouse (i677)
func _shots() -> int:
	var n := 0
	for w in Game.combat.fired: n += int(Game.combat.fired[w])
	return n
func _look(px: float) -> void:
	var e := InputEventMouseMotion.new(); e.relative = Vector2(px, 0); e.screen_relative = Vector2(px, 0); e.position = Vector2(300, 300); Input.parse_input_event(e)

## to the docks' first hook, HOOK pressed by `press`; true once he swings
func _to_swing(c: Array, press: Callable) -> bool:
	var dir := Vector3(sin(float(c[1])), 0, cos(float(c[1])))
	let_go(); await put(c[0] - dir * 2.0, c[1]); var on := false
	for i in 90:
		steer(dir); await get_tree().physics_frame
		if Game.player.hook_target != null and not on and i > 5: on = true; await press.call()
		if Game.player.swing_hook != null: return true
	return false

func _mouse() -> void:
	if not 0 in devs: return
	dev = 0; await to(0); M = get_tree().root.find_child("Menus", true, false)
	var s = S380P.new(); s.L = L
	var c: Array = s._cases()["hooks_docks"]; s.free()
	var M266 := preload("res://scripts/level/mouse266/mouse266.gd"); M266.FAKE_CAPTURE = true
	# the view turns with the mouse in a swing as it does standing
	await place(); await secs(0.5)
	var y0: float = Game.cam.yaw
	for i in 10: _look(12.0); await get_tree().physics_frame
	await secs(0.05); var stand := absf(angle_difference(y0, Game.cam.yaw))
	await _to_swing(c, func(): act("hook", true)); act("hook", false); y0 = Game.cam.yaw
	for i in 10: _look(12.0); await get_tree().physics_frame
	await secs(0.05); var sw := absf(angle_difference(y0, Game.cam.yaw)); var still: bool = Game.player.swing_hook != null
	check("mouse look in a swing as on the ground", stand > 0.05 and still and absf(sw - stand) < 0.15 * stand, "%.1f deg standing, %.1f deg swinging (still swinging %s)" % [rad_to_deg(stand), rad_to_deg(sw), still])
	M266.FAKE_CAPTURE = false
	# HOOK on the wheel (down and up in the same frame) and the middle button
	for b in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_MIDDLE]:
		unbind(); bind("hook", "m:%d" % b); await real(60); var got := ["", 0]
		var ok: bool = await _to_swing(c, func(): got[0] = prompt_key(); act("hook", true); act("hook", false))
		check("HOOK on %s swings" % PCS.label("hook", "E"), ok and got[0] == want_key(), "attached %s, prompt %s" % [ok, got[0]])
	unbind()
	# E held with the keyboard's repeats: one swing, not the next hook too
	await _to_swing(c, func(): act("hook", true)); var hs := {}
	for i in 150:
		k(KEY_E, true, true); await get_tree().physics_frame
		if Game.player.swing_hook != null: hs[L.hooks.find(Game.player.swing_hook)] = true
		if Game.player.grounded: break
	check("E held with repeats is one press", hs.size() <= 1, "hooks %s" % [hs.keys()]); let_go()
	# FIRE held into a swing: quiet on the rope, fires again after it
	await place(); act("fire", true); await secs(0.3)
	var n0: int = _shots(); await secs(0.5); var ground: int = _shots() - n0; act("fire", false)
	await _to_swing(c, func(): act("fire", true); await secs(0.1); act("hook", true)); act("hook", false)
	await secs(0.1); n0 = _shots(); await secs(0.3); var rope: int = _shots() - n0
	for i in 90: if Game.player.swing_hook != null: await get_tree().physics_frame
	await secs(0.1); n0 = _shots(); await secs(0.4); var after: int = _shots() - n0; act("fire", false)
	check("FIRE held through a swing: none on the rope, again after it", ground > 0 and rope == 0 and after > 0, "standing %d, rope %d, after %d" % [ground, rope, after])
	# RESUME clicked
	for how in ["standing", "in a swing"]:
		if how == "standing": await place(); await secs(0.4)
		else: await _to_swing(c, func(): act("hook", true)); act("hook", false)
		k(KEY_ESCAPE); await real(60); k(KEY_ESCAPE, false); await real(400)
		var pl = Game.player; var swing: bool = pl.swing_hook != null; var j: int = pl.jumps; n0 = _shots()
		var up: bool = M.state == "pause"
		await over(M.pause_buttons.get_child(0)); await secs(0.4)
		var let: bool = swing and pl.swing_hook == null and pl.swing_t - pl.swing_t0 < 0.7
		check("RESUME clicked, %s: no shot, no jump" % how, up and M.state == "" and not get_tree().paused and _shots() == n0 and (int(pl.jumps) == j or swing) and not let, "menu up %s, state '%s', shots %d, jumps %d -> %d, let go early %s" % [up, M.state, _shots() - n0, j, pl.jumps, let])
