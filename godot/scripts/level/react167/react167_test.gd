extends Node
## `--react167-test` (headless, with --no-title --no-bots --no-cutscenes --save=<name>): each reaction is triggered and must fire:
## rail sparks while riding, hook clang + lean + settle, pad pop, koi dart, dash wake in the shared wind, lamp stutter and recover.
var R: Node3D
var _fails := 0

func _check(name_: String, ok: bool) -> void:
	print("[react167-test] %s %s" % ["PASS" if ok else "FAIL", name_])
	if not ok: _fails += 1

func _ready() -> void:
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return

## flake443 (flake277 rules): waits count game time, not wall time, so a loaded machine gets the same game seconds
var _gt := 0.0
func _process(dt: float) -> void:
	_gt += dt

func _until(cond: Callable, secs: float) -> bool:
	var t0 := _gt
	while not cond.call():
		if _gt - t0 > secs: return false
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return false
	return true

func _run() -> void:
	for i in 900:
		if R.stats.ready: break
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	var s: Dictionary = R.stats
	var L = R.L
	var pl = Game.player
	pl.set_physics_process(false)
	Game.input_locked = true
	pl.velocity = Vector3.ZERO
	print("[react167-test] ", s)
	var ol := 0
	for c in L.get_children():
		if c is OmniLight3D:
			ol += 1
			print("[react167-test] light ", c.name, " e=", c.light_energy, " r=", c.omni_range, " vis=", c.visible, " ", c.global_position)
	print("[react167-test] lights directly under level: ", ol, " all lights ", L.find_children("*", "OmniLight3D", true, false).size())
	# rail sparks
	pl.riding = true; pl.rail_speed = 16.0; pl.velocity = Vector3(10, 0, 0)
	await _frames(40)
	_check("rail: sparks trail (%d) and a catch burst (%d)" % [s.sparks, s.bursts], s.sparks >= 3 and s.bursts >= 1)
	var b0: int = s.bursts
	pl.riding = false
	await _frames(3)
	_check("rail: a burst when he leaves", s.bursts > b0)
	# hook
	_check("hooks exist", L.hooks.size() > 0)
	var h: Node3D = L.hooks[0]
	var base := h.basis
	pl.global_position = h.global_position + Vector3(6, -6, 0)
	pl.swing_hook = h
	await _frames(20)
	_check("hook: clang (%d)" % s.clangs, s.clangs >= 1)
	_check("hook: it leans toward him while he swings", not h.basis.is_equal_approx(base))
	pl.swing_hook = null
	await _until(func(): return R._hk.is_empty(), 20.0)
	_check("hook: springs back to its own pose", R._hk.is_empty() and h.basis.is_equal_approx(base))
	# pad
	if L.bouncers.size() > 0:
		var b = L.bouncers[0]
		pl.global_position = b.pos + Vector3(0, 0.3, 0)
		b.squash = 1.0
		await _frames(3)
		_check("pad: pop (%d)" % s.pads, s.pads >= 1)
	# koi
	if R._koi_src != null:
		var k: Dictionary = R._koi_src.koi[0]
		var kp: Vector3 = (k.n as Node3D).global_position
		pl.global_position = kp + Vector3(1.0, 0.5, 0)
		pl.velocity = Vector3(4, 0, 0)
		var p0 := kp
		await _frames(30)
		_check("koi: darts away (%d)" % s.koi, s.koi >= 1)
		pl.velocity = Vector3.ZERO
		await _until(func(): return R._koi_hot.is_empty(), 20.0)
		_check("koi: settle back", R._koi_hot.is_empty())
	else:
		print("[react167-test] (no koi found: gardens not built in this run)")
	# wake
	pl.dash_t = 0.1; pl.since_dash = 0.0
	await _frames(40)
	var w: float = R._wake
	_check("wake: dash stirs the shared wind (%.2f)" % w, R._wind_ok and w > 0.3 and s.wake_peak > 0.3)
	pl.dash_t = 0.0; pl.since_dash = 9.0
	await _until(func(): return R._wake <= 0.01, 20.0)
	_check("wake: dies away", R._wake <= 0.01)
	# lamps
	if R._lamps.size() > 0:
		var l: Dictionary = R._lamps[0]
		var li := l.light as OmniLight3D
		var e0 := li.light_energy
		R._lamps_near(l.pos, 5.0, 1.0)
		await _frames(1)   # flake443: one frame, not six: 6 slow frames under load could outlast the 0.7 s stutter
		# flake478: liberation.gd may write its own sputter level after react167's step on the same frame (it148/it193:
		# energy 0.149 = liberation's sputter, read as "not under" e0). react167's own write (l.last) is the stutter.
		var dipped := li.light_energy < e0 - 0.001 or (l.has("rest") and float(l.last) >= 0.0 and float(l.last) < float(l.rest) - 0.001)
		_check("lamp: stutters (%d, %.3f under %.3f, own %.3f)" % [s.flickers, li.light_energy, e0, float(l.get("last", -1.0))], s.flickers >= 1 and R._lamp_hot.size() >= 1 and dipped)
		var g0 := _gt; var f0 := Engine.get_process_frames()
		await _until(func(): return R._lamp_hot.is_empty(), 20.0)
		# flake443: liberation.gd owns the lamps of areas the bots hold (base * 0.45, with sputters at random 3-11 s
		# intervals while Vesk is near). The stutter must settle back to the owner's level, read on the same frame: the
		# old check wanted react167's frame-10 base (full power) and failed when a sputter landed between the restore
		# and the check (beta passes 60 and 62: energy 0.1485 = 2.2 * 0.45 * 0.15).
		var want := float(l.base); var who := "react167 base"
		var ln: Node = Game.main.get_node_or_null("Liberation") if Game.main else null
		if ln:
			for e in ln.get("lamps"):
				if e.l == li: want = float(e.base) * float(e.k); who = "liberation (area %s, k %.3f, panic %s)" % [e.area, e.k, ln.get("panic_on")]
		var en := li.light_energy
		var ok: bool = R._lamp_hot.is_empty() and absf(en - want) < 0.001
		if not ok or OS.get_cmdline_user_args().has("--react167-lamp-log"):
			print("[react167-test]   lamp %s: energy %.4f, %.4f from %s, frame-10 base %.4f, hot %d, waited %.2f s game time / %d frames" % [li.name, en, want, who, l.base, R._lamp_hot.size(), _gt - g0, Engine.get_process_frames() - f0])
		_check("lamp: recovers to its resting light (%.3f)" % want, ok)
	else:
		print("[react167-test] (no street lamps found)")
	_check("no collision under it", R.find_children("*", "CollisionObject3D", true, false).is_empty())
	print("[react167-test] ", s)
	print("[react167-test] %s" % ("ALL PASS" if _fails == 0 else "%d FAILED" % _fails))
	get_tree().quit(1 if _fails > 0 else 0)
