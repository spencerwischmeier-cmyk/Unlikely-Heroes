extends RefCounted
## perf62 phone performance pass (phones only, `--no-perf62` leaves everything as it was; PC and desktop browsers are
## never touched). Measured with tools/perf_gate.sh: the new look/life passes cost only 0-3% of the draw calls each, so
## this trims what is left on phone, once the static batcher has finished (so batch settings are final):
##  - react44 props (cans, tufts, shrubs, drums...) stop drawing past REACT_END metres (were 75 x phone reach 0.6 = 45)
##  - unbatched pieces under 12 m draw only to CAP_END metres (x0.7 under 1.5 m, x1.35 over 4 m), merged batches to BATCH_CAP (fog starts at 70 on phones)
##  - (SHADOW_DIST and LIGHT_FADE are off: measured under 2% each)
## Debug knobs for measuring: --perf62-vis=<m> --perf62-sh=<m> --perf62-lf=<m> --perf62-react=<m> (0 = leave alone), --perf62-log.

const Device := preload("res://scripts/device.gd")

static var REACT_END := 32.0
## perf79 (`--no-perf79` leaves these as perf62 had them): react props are small and decorative, so on phone they stop
## drawing sooner; unbatched pieces under 1.5 m go a little sooner too
static func p79() -> bool:
	return not OS.get_cmdline_user_args().has("--no-perf79")
static var CAP_END := 40.0
static var BATCH_CAP := 75.0
static var SHADOW_DIST := 0.0
static var LIGHT_FADE := 0.0

static func on() -> bool:
	var a := OS.get_cmdline_user_args()
	return Device.phone() and not a.has("--no-perf62")

static func _knob(name: String, d: float) -> float:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(name + "="): return float(a.substr(name.length() + 1))
	return d

static func build(L) -> void:
	if not on(): return
	if p79(): REACT_END = 24.0
	REACT_END = _knob("--perf62-react", REACT_END)
	CAP_END = _knob("--perf62-vis", CAP_END)
	BATCH_CAP = _knob("--perf62-batch", BATCH_CAP)
	SHADOW_DIST = _knob("--perf62-sh", SHADOW_DIST)
	LIGHT_FADE = _knob("--perf62-lf", LIGHT_FADE)
	_wait.call_deferred(L)

static func _wait(L) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var t := 0.0
	var tmax := _knob("--perf62-wait", 150.0)
	while is_instance_valid(L) and t < tmax:
		await tree.create_timer(1.0).timeout
		t += 1.0
		var b = Game.main.get_node_or_null("ZzzBatcher") if Game.main else null
		if b == null and Game.main:
			for c in Game.main.get_children():
				if c.get_script() and String(c.get_script().resource_path).ends_with("zzz_batcher.gd"): b = c
		if t > 4.0 and (b == null or b.done): break
	if is_instance_valid(L): apply(L)

static func apply(L) -> void:
	var n := 0
	var log_on := OS.get_cmdline_user_args().has("--perf62-log")
	if CAP_END > 0.0:
		for g in L.find_children("*", "GeometryInstance3D", true, false):
			var gi := g as GeometryInstance3D
			if gi is GPUParticles3D or gi is CPUParticles3D or gi is Label3D: continue
			if gi.visibility_range_end <= 0.0 or _in_sky(gi, L): continue
			var ab := gi.get_aabb()
			var sc := gi.global_transform.basis.get_scale()
			var big := maxf(ab.size.x * sc.x, maxf(ab.size.y * sc.y, ab.size.z * sc.z))
			var cap := CAP_END * ((0.6 if p79() else 0.7) if big < 1.5 else (1.0 if big < 4.0 else 1.35))   # small bits go first
			if big >= 12.0: cap = BATCH_CAP   # landmarks keep their range; merged batches (cells of 64 m) get a longer one
			if cap <= 0.0 or gi.visibility_range_end <= cap: continue
			gi.visibility_range_end = cap
			n += 1
	var m = Game.main
	if m:
		var r = (Engine.get_main_loop() as SceneTree).root.find_child("React44", true, false)
		if r and REACT_END > 0.0:
			for g in r.find_children("*", "MeshInstance3D", true, false):
				var gi := g as GeometryInstance3D
				gi.visibility_range_end = REACT_END; gi.visibility_range_end_margin = 4.0
				n += 1
		var sun = m.get("sun")
		if sun and SHADOW_DIST > 0.0: sun.directional_shadow_max_distance = SHADOW_DIST
	if LIGHT_FADE > 0.0:
		for l in L.find_children("*", "Light3D", true, false):
			if l is DirectionalLight3D: continue
			var li := l as Light3D
			if li.distance_fade_begin > LIGHT_FADE: li.distance_fade_begin = LIGHT_FADE
	if log_on: print("[perf62] trimmed %d nodes" % n)

static func _in_sky(n: Node, L: Node) -> bool:
	var p := n.get_parent()
	while p and p != L:
		if p.name == "SkyWorld": return true
		p = p.get_parent()
	return false
