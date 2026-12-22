extends Node
## o623 test (`--o623-check[=secs]`, needs a renderer: headless keeps no MultiMesh contents). Every frame it reads back what is really
## drawn (the MultiMeshes of 496, 499 and 500) and holds it against the sums those layers used to do for that moment.
## Limits: what the old steps (0.1 s) or the new ones (0.5 s for an old contrail segment) can be behind by.
var secs := 40.0
var t := 0.0
var worst := {}          # what -> [largest difference, limit]
var n := {}
var switched := 0
var _was := {}

func _ready() -> void:
	process_priority = 900
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_viewport().disable_3d = true      # (nothing to look at: only what the MultiMeshes hold)
	for x in OS.get_cmdline_user_args(): if x.begins_with("--o623-check="): secs = float(x.get_slice("=", 1))

func _see(k: String, d: float, lim: float) -> void:
	var e: Array = worst.get_or_add(k, [0.0, lim]); e[0] = maxf(e[0], d); n[k] = int(n.get(k, 0)) + 1

func _process(dt: float) -> void:
	if get_tree().paused or get_parent()._mm == null: return
	t += dt
	if t < 3.0: return
	var L: Node = get_parent().get("L")
	_trails(get_parent())
	_ships(L.get_node_or_null("Atmos500"))
	_windows(L.get_node_or_null("Atmos496"))
	if t >= secs:
		var bad := 0
		for k in ["trail place", "trail width", "trail alpha", "new trail alpha", "free slot alpha", "ship place", "window colour"]:
			var ok: bool = worst.has(k) and float(worst[k][0]) <= float(worst[k][1])
			if not ok: bad += 1
			print("[o623] %s %s: off by at most %.5f (limit %.4f) over %d looks" % ["ok  " if ok else "FAIL", k, worst[k][0] if worst.has(k) else -1.0, worst[k][1] if worst.has(k) else 0.0, n.get(k, 0)])
		print("[o623] windows switched %d; %s" % [switched, "ALL PASS" if bad == 0 else "%d FAIL" % bad])
		get_tree().quit(1 if bad else 0)

func _trails(a: Node) -> void:
	if a._mm == null: return
	var live := {}
	for tr in a._trails:
		var d: Vector3 = tr.dir
		for s in tr.segs:
			if int(s.i) < 0: continue
			live[int(s.i)] = true
			var age: float = a._t - float(s.t0)
			var life: float = tr.life
			var x: Transform3D = a._mm.get_instance_transform(s.i)
			_see("trail place", ((a._mi.position + x.origin) - ((s.c as Vector3) + a._wind * (1.4 * age))).length(), 0.1)
			_see("trail width", absf(x.basis.z.length() - (1.8 + 11.0 * (1.0 - exp(-age / 35.0)))), 0.2)
			var al: float = float(tr.f) * 0.62 * smoothstep(0.0, 2.5, age) * (1.0 - smoothstep(life * 0.45, life, age)) * (1.0 - 0.35 * smoothstep(0.0, 40.0, age))
			_see("new trail alpha" if age < 3.2 else "trail alpha", absf(a._mm.get_instance_color(s.i).a - al), 0.05 if age < 3.2 else 0.015)     # (the old 10 Hz was as far behind on a new one)
	for i in a._mm.instance_count: if not live.has(i): _see("free slot alpha", a._mm.get_instance_color(i).a, 0.0)

func _ships(a: Node) -> void:
	if a == null or a._mm == null: return
	for i in a._ships.size():
		var s: Dictionary = a._ships[i]
		if float(s.u) < 0.0: _see("ship place", maxf(0.0, a._mm.get_instance_transform(i).origin.y + 4999.0), 0.5); continue
		var u: float = s.u
		var out := Vector3(cos(float(s.a)), 0, sin(float(s.a)))
		var e := u * u * (3.0 - 2.0 * u) * 0.35 + u * 0.65
		var p: Vector3 = a.MID + out * lerpf(a.R.x, a.R.y, e) + Vector3(0, lerpf(a.H.x, a.H.y, e), 0)
		var fw: Vector3 = (out * (a.R.y - a.R.x) + Vector3(0, a.H.y - a.H.x, 0)).normalized()
		var g := smoothstep(0.0, 0.05, u) * (1.0 - smoothstep(0.94, 1.0, u))
		var b := Basis.looking_at((out + Vector3(0, clampf(fw.y, 0.0, 0.45), 0)).normalized(), Vector3.UP).scaled(Vector3.ONE * float(s.len) * maxf(g, 0.002))
		var want: Transform3D = Transform3D(b, p) * a._base
		var x: Transform3D = a._mm.get_instance_transform(i)
		for q in [Vector3.ZERO, Vector3.ONE]: _see("ship place", (x * q).distance_to(want * q), 0.5)

func _windows(a: Node) -> void:
	if a == null or a._wmm == null or a._o6 == null: return
	if not a._o6.touched.is_empty() or a.outage_dirty: return      # atmos501 has just changed some: drawn at the next step
	for i in a._win.size():
		var w: Dictionary = a._win[i]
		if _was.get(i, w.on) != w.on: switched += 1
		_was[i] = w.on
		var x: Color = a._wmm.get_instance_color(i); var y: Color = a.win_col(i, w)
		_see("window colour", maxf(absf(x.r - y.r), maxf(absf(x.g - y.g), absf(x.b - y.b))), 0.005)
