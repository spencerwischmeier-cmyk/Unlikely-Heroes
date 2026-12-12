extends Node
## boot299 logger + driver (`--boot299=<case>[,<case>]`, with --title --no-capture --save=<scratch>; NOT --no-title:
## it presses the title's buttons the way a player does). Lives on the tree root, so it survives Quit to Title.
## It times every frame from launch and, for each start, the 30 s after it:
##   new        New Game pressed 1 s after the title shows; the start is the loading screen hiding (the opening plays)
##   cont:<z>   a save at the checkpoint of story zone <z> (zones before it cleared) is written, Continue pressed 1 s
##              after the title shows; the start is the press
##   quit       cont:docks, 10 s of play, pause > Quit to Title, Continue 1 s after the title is back; start = that press
##   ko         cont:docks, 6 s of play, the hull run out; the start is Vesk getting back up (Game.player_respawned)
## Per window it prints frames, frames over 33 / 50 / 100 ms, the 1% low, the median and the worst frames (each with
## the absolute time, to line up with perf193's `--p193-spike=` rows), plus what the player gets:
##   sound   when the music and the area ambience are first playing after the start
##   camera  frames where the camera jumps (> 1.5 m or > 25 deg in one frame)
##   pop     visible things (meshes, multimeshes, lights, decals, particles) created after the start within 60 m of the
##           camera, by who made them
## Rows: "[boot299] ...". Best with `--fixed-fps 60` (before `--`): every frame gets 2 physics steps.

const WIN := 30.0           # game seconds after the start (with --fixed-fps every frame is 1/fps of game time)
const STEADY := [40.0, 50.0] # game seconds after the start used as the steady baseline (median) for "spike" = 2.5x it
var cases: PackedStringArray = []
var ci := -1
var t_launch := 0
var last_us := 0
var frames: Array = []        # [abs_ms, frame_ms, game_t]
var game_t := 0.0
var start_gt := -1.0
var seen_ids := {}
var start_ms := -1            # absolute ms of the current window's start
var start_tag := ""
var phase := ""
var phase_t := 0.0
var title_seen_ms := -1
var press_ms := -1
var loading_seen := false
var cam_prev := Transform3D()
var cam_ok := false
var cam_jumps: Array = []
var pops := {}
var pop_near := 0
var music_ms := -1
var amb_ms := -1
var snd_t := 0.0

# ---------------------------------------------------------------- frame breakdown
## stamps (usec) inside each frame; categories per frame:
##   aw_phys   physics_frame signal -> first physics callback (coroutines awaiting physics_frame)
##   n_phys    physics callbacks (all ticks)
##   server    after the last physics callback of a tick to the next tick / the process step (the physics server step)
##   aw_proc   process_frame signal -> first process callback (coroutines awaiting process_frame, SceneTree timers, tweens)
##   n_proc    process callbacks
##   after     last process callback -> next frame (deferred calls, the renderer, idle)
class Dummy extends Node:
	func _physics_process(_d: float) -> void: pass
var _dummies: Array = []

class Mark extends Node:
	var lg: Node
	var kind := ""
	func _process(_d: float) -> void:
		if kind == "proc_end": lg._st("proc_end")
	func _physics_process(_d: float) -> void:
		if kind != "proc_end": lg._st(kind)
var cat := { aw_phys = 0, n_phys = 0, server = 0, aw_proc = 0, n_proc = 0, after = 0 }
var cats: Array = []          # per frame dict, parallel to frames
var _last_st := ""
var _last_us := 0

var _dbg := 0
const F265 := preload("res://scripts/level/flake265/flake265.gd")
func _st(k: String) -> void:
	if F265.PROF and (k == "phys_start" or k == "proc_start"): F265.prof_close()
	var now := Time.get_ticks_usec()
	if OS.get_cmdline_user_args().has("--b299-seq") and _dbg < 60 and frames.size() > 200: _dbg += 1; print("[b299-seq] %s %d" % [k, now - _last_us])
	if _last_us > 0:
		var d := now - _last_us
		var c := ""
		match k:
			"phys_frame": c = "server" if _last_st == "phys_end" else "after"
			"phys_start": c = "aw_phys"
			"phys_end": c = "n_phys"
			"proc_frame": c = "server" if _last_st == "phys_end" else ("after" if _last_st == "proc_end" else "aw_phys")
			"proc_start": c = "aw_proc"
			"proc_end": c = "n_proc"
		if c != "": cat[c] += d
		if c == "aw_phys" and d > 15000 and OS.get_cmdline_user_args().has("--b299-sorttest") and start_ms >= 0 and game_t - start_gt > 39.0: print("[b299-gap] +%.2f aw_phys %.1f ms" % [game_t - start_gt, d / 1000.0])
		if c == "aw_phys" and d > 15000 and OS.get_cmdline_user_args().has("--b299-gaps"): print("[b299-gap] t=%.2f aw_phys %.1f ms" % [Time.get_ticks_msec() / 1000.0, d / 1000.0])
	_last_us = now; _last_st = k

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for k in ["phys_start", "phys_end", "proc_end"]:
		var m := Mark.new(); m.lg = self; m.kind = k; m.process_mode = Node.PROCESS_MODE_ALWAYS
		m.process_physics_priority = -2000000000 if k == "phys_start" else 2000000000
		m.process_priority = 2000000000
		m.set_process(k == "proc_end"); m.set_physics_process(k != "proc_end")
		get_tree().root.add_child.call_deferred(m)
	get_tree().physics_frame.connect(func(): _st("phys_frame"))
	get_tree().process_frame.connect(func(): _st("proc_frame"))
	process_priority = -2000000000
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--boot299="): cases = a.substr(10).split(",", false)
	t_launch = 0     # times are from the engine's start
	get_tree().node_added.connect(_added)
	get_tree().node_removed.connect(_removed)
	_next()

func _row(s: String) -> void:
	print("[boot299] ", s)

func _menus() -> Node:
	return Game.main.get_node_or_null("Menus") if Game.main else null

func _next() -> void:
	ci += 1
	if ci >= cases.size():
		phase = "end"; _row("done"); get_tree().quit.call_deferred(); return
	phase = "wait_title"; phase_t = 0.0; start_ms = -1; title_seen_ms = -1; press_ms = -1; loading_seen = false
	_row("case %s" % cases[ci])

func _case() -> String: return cases[ci] if ci >= 0 and ci < cases.size() else ""

func _process(dt: float) -> void:
	_st("proc_start")
	var cd := cat.duplicate(); cd["+nodes"] = _nadd; cd["-nodes"] = _nrem; cd["first-"] = _rem_first; cd["first+"] = _add_first
	cats.append(cd); for k in cat: cat[k] = 0
	_nadd = 0; _nrem = 0; _rem_first = ""; _add_first = ""
	var now_us := Time.get_ticks_usec()
	game_t += dt
	if last_us > 0:
		var ms := (now_us - last_us) / 1000.0
		frames.append([Time.get_ticks_msec(), ms, game_t, cats.back()])
	last_us = now_us
	phase_t += dt
	if start_ms >= 0: _watch(dt)
	if OS.get_cmdline_user_args().has("--b299-sorttest") and start_ms >= 0 and game_t - start_gt > 40.0 and game_t - start_gt < 45.0:
		var d := Dummy.new(); Game.level.add_child(d); _dummies.append(d)
		if _dummies.size() > 3: (_dummies.pop_front() as Node).queue_free()
	if OS.get_cmdline_user_args().has("--b299-conn") and start_ms >= 0 and int((game_t - start_gt) * 2.0) != int((game_t - start_gt - dt) * 2.0) and game_t - start_gt < 12.0:
		for sg in [["physics_frame", get_tree().physics_frame], ["process_frame", get_tree().process_frame]]:
			var names := {}
			for c in (sg[1] as Signal).get_connections():
				var cb: Callable = c.callable
				var o := cb.get_object()
				var nm := "%s.%s" % [o.get_class() if o else "?", cb.get_method()]
				if o and o.get_script(): nm = "%s.%s" % [(o.get_script() as Script).resource_path.get_file(), cb.get_method()]
				if o is Node: nm += " @" + str((o as Node).name)
				names[nm] = int(names.get(nm, 0)) + 1
			_row("conn +%.1f s %s %d: %s" % [game_t - start_gt, sg[0], names.size(), str(names)])
	match phase:
		"wait_title":
			var m := _menus()
			if m and m.get("state") == "title" and Game.level:
				if title_seen_ms < 0: title_seen_ms = Time.get_ticks_msec(); phase_t = 0.0
				if phase_t >= 1.0: _press(m)
		"wait_load":
			var ls := _loading()
			if ls: loading_seen = true
			elif loading_seen or phase_t > 20.0: _begin("loading screen hid" if loading_seen else "no loading screen seen; from the press", Time.get_ticks_msec())
		"wait_fade":
			var m := _menus()
			var tr: Control = m.get("title_root") if m else null
			_hold_frames.append(frames.back()[1] if frames.size() > 0 else 0.0)
			if tr == null or not tr.visible or tr.modulate.a < 0.999 or phase_t > 5.0:
				var c := _case()
				_row("title held %d ms after the press (%d frames, worst %.0f ms)" % [Time.get_ticks_msec() - press_ms, _hold_frames.size(), _hold_frames.max() if _hold_frames.size() > 0 else 0.0])
				_begin("Continue pressed (%s), title fading" % c, Time.get_ticks_msec())
		"play_then_quit":
			if phase_t > 10.0:
				phase = "wait_title"; phase_t = 0.0; title_seen_ms = -1
				cases[ci] = "cont:docks#after_quit"
				_row("quit to title")
				_menus()._quit_to_title()
		"play_then_ko":
			if phase_t > 6.0:
				phase = "wait_respawn"; phase_t = 0.0
				Game.player_respawned.connect(func(_p): if phase == "wait_respawn": _begin("Vesk back up after a KO", Time.get_ticks_msec()), CONNECT_ONE_SHOT)
				Game.combat.hurt_player(Game.combat.hull + 5, Game.player.global_position + Vector3(1, 0, 0))
				_row("hull run out at %d ms" % (Time.get_ticks_msec() - t_launch))
		"window":
			if game_t - start_gt >= STEADY[1]: _report(); _next()

func _loading() -> Node:
	for c in get_tree().root.get_children():
		if c.get_script() == preload("res://scripts/cinema/loading_screen.gd"): return c
	return null

var _hold_frames: Array = []
func _press(m: Node) -> void:
	var c := _case()
	press_ms = Time.get_ticks_msec()
	_row("title shown at %d ms after launch, pressed at %d ms" % [title_seen_ms - t_launch, press_ms - t_launch])
	if c == "new":
		m._start(false); phase = "wait_load"; phase_t = 0.0; return
	var z := c.get_slice(":", 1).get_slice("#", 0) if c.contains(":") else "docks"
	if not c.contains("#after_quit"): _write_save(z)
	m._start(true)
	if c == "quit": phase = "play_then_quit"; phase_t = 0.0; return
	if c == "ko": phase = "play_then_ko"; phase_t = 0.0; return
	phase = "wait_fade"; phase_t = 0.0; _hold_frames = []   # the window starts when the title starts to fade (boot299 holds it over the first-tick builds)

func _begin(tag: String, at_ms: int) -> void:
	start_ms = at_ms; start_tag = tag; phase = "window"; start_gt = game_t
	if F265.PROF: F265.prof_cost.clear()
	seen_ids = {}
	for n in get_tree().root.find_children("*", "VisualInstance3D", true, false): seen_ids[n.get_instance_id()] = true
	cam_ok = false; cam_jumps = []; pops = {}; pop_near = 0; music_ms = -1; amb_ms = -1; snd_t = 0.0
	_row("START %s: %s at %d ms after launch" % [_case(), tag, at_ms - t_launch])

## a save as a player at that checkpoint would have it (save207's way)
func _write_save(zid: String) -> void:
	var zs: Array = Game.level.zones
	var zi := -1
	for i in zs.size(): if zs[i].id == zid: zi = i
	var done := {}
	for i in maxi(zi, 0): done["skyharbor:" + zs[i].id] = true
	var rc: Vector2 = (zs[zi].rect as Rect2).get_center() if zi >= 0 else Vector2.ZERO
	var best := 0; var bd := INF
	for i in Game.level.checkpoints.size():
		var p: Vector3 = Game.level.checkpoints[i].pos
		var d := Vector2(p.x, p.z).distance_to(rc)
		if d < bd: bd = d; best = i
	var cp: Vector3 = Game.level.checkpoints[best].pos
	var d0 := { nuts = 900, unlocked = { arc_lancer = true }, collected = {}, completed = done, level = "skyharbor", checkpoint = best,
		checkpoint_pos = [snappedf(cp.x, 0.01), snappedf(cp.y, 0.01), snappedf(cp.z, 0.01)] }
	var f := FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE); f.store_string(JSON.stringify(d0, "\t")); f.close()
	_row("save written: %s at checkpoint %d %s (%d zones cleared)" % [zid, best, cp.snapped(Vector3(0.1, 0.1, 0.1)), done.size()])

# ---------------------------------------------------------------- what the player gets
func _cam() -> Camera3D:
	return get_viewport().get_camera_3d()

func _watch(dt: float) -> void:
	var c := _cam()
	if c:
		var tr := c.global_transform
		if cam_ok:
			var mv := tr.origin.distance_to(cam_prev.origin)
			var ang := rad_to_deg(tr.basis.get_rotation_quaternion().angle_to(cam_prev.basis.get_rotation_quaternion()))
			if mv > 1.5 or ang > 25.0:
				cam_jumps.append("+%.2f s: %.1f m %.0f deg" % [game_t - start_gt, mv, ang])
		cam_prev = tr; cam_ok = true
	snd_t -= dt
	if snd_t <= 0.0 and (music_ms < 0 or amb_ms < 0):
		snd_t = 0.1
		if music_ms < 0:
			for p in Snd.music_players:
				if is_instance_valid(p) and (p as AudioStreamPlayer).playing and (p as AudioStreamPlayer).volume_db > -40.0: music_ms = int((game_t - start_gt) * 1000.0) + start_ms; break
		if amb_ms < 0:
			if _ad == null or not is_instance_valid(_ad):
				for n in get_tree().root.find_children("*", "", true, false):
					if "beds" in n and n.get("beds") is Dictionary: _ad = n; break
			if _ad:
				for k in _ad.beds:
					var bp = _ad.beds[k]
					if is_instance_valid(bp) and (bp as AudioStreamPlayer).playing and (bp as AudioStreamPlayer).volume_db > -30.0: amb_ms = int((game_t - start_gt) * 1000.0) + start_ms; break

var _ad: Node = null

var _nadd := 0
var _nrem := 0
var _rem_first := ""
var _add_first := ""
func _removed(n: Node) -> void:
	_nrem += 1
	if _rem_first == "" and start_ms >= 0: _rem_first = "%s (%s)" % [str(n.get_path()), _last_st]
var _early_adds := {}   # the first 0.1 s after the start: nodes added by creator (`--b299-early`)
func _added(n: Node) -> void:
	_nadd += 1
	if start_ms >= 0 and phase == "window" and game_t - start_gt < 0.1 and OS.get_cmdline_user_args().has("--b299-early"):
		var st := get_stack()
		var k := "?"
		for fr in st.slice(1):
			var f := str(fr.source).get_file()
			if f != "boot299_log.gd" and not f.begins_with("flake265"): k = "%s:%s %s" % [f, fr.line, fr.function]; break
		_early_adds[k] = _early_adds.get(k, 0) + 1
	if _add_first == "" and start_ms >= 0:
		var stk := get_stack()
		_add_first = "%s %s" % [n.get_class(), "<-".join(stk.slice(1, 4).map(func(fr): return "%s:%s" % [str(fr.source).get_file(), fr.line]))]
	if start_ms < 0 or phase != "window": return
	if not (n is VisualInstance3D) or seen_ids.has(n.get_instance_id()): return
	if game_t - start_gt > WIN: return
	seen_ids[n.get_instance_id()] = true
	var stk := get_stack()
	var src := "?"
	for fr in stk.slice(1):
		var sp: String = str(fr.source).get_file()
		if sp != "boot299_log.gd": src = "%s:%s %s" % [sp, fr.line, fr.function]; break
	_check_pop.call_deferred(n, src)

func _check_pop(n: Node, src := "?") -> void:
	if not is_instance_valid(n) or not n.is_inside_tree(): return
	var v := n as VisualInstance3D
	if not v.is_visible_in_tree(): return
	var c := _cam()
	if c == null or v.global_position.distance_to(c.global_position) > 60.0: return
	pop_near += 1
	var who := "?"
	var p: Node = n
	while p and who == "?":
		if p.get_script() and p.get_script().resource_path != "": who = p.get_script().resource_path.get_file()
		p = p.get_parent()
	var k := "%s<%s> via %s" % [who, n.get_class(), src]
	pops[k] = int(pops.get(k, 0)) + 1

func _report() -> void:
	var w: Array = frames.filter(func(f): return f[2] > start_gt and f[2] <= start_gt + WIN)
	var st: Array = frames.filter(func(f): return f[2] > start_gt + STEADY[0] and f[2] <= start_gt + STEADY[1]).map(func(f): return f[1])
	st.sort()
	var base: float = st[st.size() / 2] if st.size() > 0 else 16.7
	var lim := base * 2.5
	var ms: Array = w.map(func(f): return f[1])
	ms.sort()
	var n := ms.size()
	var o33 := ms.filter(func(x): return x > 33.3).size()
	var osp := ms.filter(func(x): return x > lim).size()
	var o100 := ms.filter(func(x): return x > 100.0).size()
	var p99: float = ms[int(n * 0.99)] if n > 0 else 0.0
	var med: float = ms[n / 2] if n > 0 else 0.0
	_row("WINDOW %s (%s): %d frames in %.0f game s (%.1f s wall); steady median (+%.0f-%.0f s) %.1f ms; over 2.5x steady (%.0f ms) %d, over 33 ms %d, over 100 ms %d; 1%% low %.1f ms, median %.1f ms" % [_case(), start_tag, n, WIN,
		(w[-1][0] - w[0][0]) / 1000.0 if n > 1 else 0.0, STEADY[0], STEADY[1], base, lim, osp, o33, o100, p99, med])
	var sl := []
	for s5 in 6:
		var a := start_gt + s5 * 5.0
		sl.append(w.filter(func(f): return f[2] > a and f[2] <= a + 5.0 and f[1] > lim).size())
	_row("  over 2.5x steady per 5 game s: %s" % str(sl))
	# frame breakdown: mean ms per frame in the first 10 s, in 10-30 s and steady
	for rng in [[0.0, 10.0], [10.0, 30.0], [STEADY[0], STEADY[1]]]:
		var acc := { aw_phys = 0, n_phys = 0, server = 0, aw_proc = 0, n_proc = 0, after = 0 }; var nn := 0
		for i in frames.size():
			var f: Array = frames[i]
			if f[2] > start_gt + rng[0] and f[2] <= start_gt + rng[1] and i < cats.size():
				nn += 1
				for k in acc: acc[k] += cats[i][k]
		_row("  breakdown +%.0f-%.0f s (ms/frame): %s" % [rng[0], rng[1], ", ".join(acc.keys().map(func(k): return "%s %.1f" % [k, acc[k] / 1000.0 / maxf(1, nn)]))])
	var worst := w.duplicate(); worst.sort_custom(func(a, b): return a[1] > b[1])
	_row("  worst: %s" % ", ".join(worst.slice(0, 12).map(func(f): return "%.0f ms at +%.2f s (abs %.2f)" % [f[1], f[2] - start_gt, f[0] / 1000.0])))
	if not _early_adds.is_empty():
		var ks := _early_adds.keys(); ks.sort_custom(func(a, b): return _early_adds[a] > _early_adds[b])
		_row("  nodes added in the first 0.1 s: %s" % ", ".join(ks.slice(0, 15).map(func(k): return "%s %d" % [k, _early_adds[k]])))
	for f in worst.slice(0, 4):   # where the time went in the worst frames
		var c: Dictionary = f[3]
		_row("    +%.2f s: %s" % [f[2] - start_gt, ", ".join(c.keys().map(func(k): return ("%s %.0f" % [k, c[k] / 1000.0]) if c[k] is int and not k.ends_with("nodes") else "%s %s" % [k, str(c[k])]))])
	_row("  sound: music playing %s, ambience playing %s (game time)" % [("+%.2f s" % ((music_ms - start_ms) / 1000.0)) if music_ms >= 0 else "not seen", ("+%.2f s" % ((amb_ms - start_ms) / 1000.0)) if amb_ms >= 0 else "not seen"])
	_row("  camera jumps: %s" % (", ".join(cam_jumps.slice(0, 8)) if cam_jumps.size() > 0 else "none"))
	var pk := pops.keys(); pk.sort_custom(func(a, b): return pops[a] > pops[b])
	_row("  pop: %d new visible things made within 60 m in the window: %s" % [pop_near, ", ".join(pk.slice(0, 10).map(func(k): return "%s %d" % [k, pops[k]]))])
	var F := preload("res://scripts/level/flake265/flake265.gd")
	if F.PROF:
		var ks := F.prof_cost.keys(); ks.sort_custom(func(a, b): return F.prof_cost[a][0] > F.prof_cost[b][0])
		for k in ks.slice(0, 25): _row("  coroutine %7.0f ms in %5d slices, worst %5.1f ms  %s" % [F.prof_cost[k][0] / 1000.0, F.prof_cost[k][1], F.prof_cost[k][2] / 1000.0, k])
		F.prof_cost.clear()
	var pre: Array = frames.filter(func(f): return f[0] <= start_ms)
	_row("  before the start (launch, title): %d frames, %d over 2.5x steady, worst %.0f ms" % [pre.size(), pre.filter(func(f): return f[1] > lim).size(), pre.map(func(f): return f[1]).max() if pre.size() > 0 else 0.0])
