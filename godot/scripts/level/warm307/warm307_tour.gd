extends Node
## warm307 effect tour (`--w307-tour`, with --no-title --no-cutscenes --no-bots, best under xvfb + GL compatibility):
## 12 s after the load, every effect is fired 6 m in front of the camera, one at a time 1.5 s apart, then the whole
## list again. For each effect: the longest frame in the 0.5 s after it fired, first round vs second round, and the
## median frame. "[w307-tour] ..." rows, then quits.
const ScrapBurst := preload("res://scripts/chars/scrap_burst.gd")
const X59 := preload("res://scripts/systems/fx59.gd")
var frames: Array = []   # [t, ms]
var _last := 0
var _t := 0.0
var res := {}            # name -> [round1 worst, round2 worst]
var _bots: Array = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_last = Time.get_ticks_usec()
	_run()

func _process(dt: float) -> void:
	var now := Time.get_ticks_usec()
	frames.append([_t, (now - _last) / 1000.0]); _last = now
	_t += dt

func _at() -> Array:
	var cam := get_viewport().get_camera_3d()
	var f := -cam.global_basis.z; f.y = 0; f = f.normalized()
	return [cam.global_position + f * 6.0 + Vector3(0, -0.8, 0), f, cam.global_position]

func _effects() -> Array:
	return [
		["omni_light", func(p, d):   # a bare omni light like the explosion's (what lit materials in view build for it)
			var l := OmniLight3D.new(); l.light_color = Color(1, 0.6, 0.25); l.light_energy = 8.0; l.omni_range = 9.0
			Game.main.add_child(l); l.global_position = p; get_tree().create_timer(0.35).timeout.connect(l.queue_free)],
		["sparks", func(p, d): FX.sparks(p)],
		["puff", func(p, d): FX.puff(p)],
		["dust", func(p, d): FX.dust(p)],
		["hit_sparks", func(p, d): FX.hit_sparks(p, d)],
		["ring", func(p, d): FX.ring(p, Color(1, 0.7, 0.3))],
		["warn_ring", func(p, d): var w = FX.warn_ring(p, 2.0, 1.0); get_tree().create_timer(1.2).timeout.connect(func(): if is_instance_valid(w): w.queue_free())],
		["smoke_trail", func(p, d): FX.smoke_trail(p)],
		["wisp", func(p, d): FX.wisp(p)],
		["explosion", func(p, d): FX.explosion(p, 1.0)],
		["death_burst", func(p, d): FX.death_burst(p, 1.0)],
		["scrap_burst", func(p, d): ScrapBurst.burst(Game.level, p, 1.0, [], 10)],
		["bot_hit", func(p, d): X59.bot_hit(p, d, false)],
		["bot_kill_hit", func(p, d): X59.bot_hit(p, d, true)],
		["big_moment", func(p, d): X59.big_moment(p, 1.0)],
		["muzzle", func(p, d): X59.muzzle("arc_lancer", p, d, 1)],
		["lancer_bolt", func(p, d): Game.combat.call("_fire_lancer", p, d)],
		["enemy_shot", func(p, d): Game.combat.enemy_shot(p + Vector3(0, 0.5, 0) - d * 2.0, p + d * 4.0)],
		["bot_flash", func(p, d):
			var b: Node3D = Game.main.spawn_bot("roller", p + d * 2.0)
			if b: _bots.append(b); get_tree().create_timer(0.6).timeout.connect(func(): if is_instance_valid(b) and b.has_method("damage"): b.damage(0.05, b.global_position + Vector3(0, 0.6, 0), d))],
	]

func _run() -> void:
	var F := preload("res://scripts/level/flake265/flake265.gd")
	if not await F.wait(self, 12.0): return
	if Game.player: Game.input_locked = true
	# the level is hidden (not freed) so a frame costs a few ms under llvmpipe and a shader build stands out
	if not OS.get_cmdline_user_args().has("--w307-keep-level"):
		for c in Game.main.get_children():
			if c is Node3D and c != Game.combat and c != Game.player and c != Game.cam: (c as Node3D).visible = false
		if not await F.wait(self, 3.0): return
		frames.clear()
	for r in 2:
		for e in _effects():
			var a := _at()
			var t0 := _t
			print("[w307-tour] round %d %s at t %.2f" % [r + 1, e[0], t0])
			(e[1] as Callable).call(a[0], a[1])
			if not await F.wait(self, 1.2): return
			var w := 0.0
			for fr in frames: if float(fr[0]) >= t0 and float(fr[0]) <= t0 + 0.5: w = maxf(w, float(fr[1]))
			if not res.has(e[0]): res[e[0]] = [0.0, 0.0]
			res[e[0]][r] = w
			if r == 1: print("[w307-tour] EFFECT %-14s first %7.1f ms  second %7.1f ms  extra %+7.1f ms" % [e[0], res[e[0]][0], w, res[e[0]][0] - w])
		for b in _bots: if is_instance_valid(b): b.queue_free()
		_bots.clear()
		if not await F.wait(self, 2.0): return
	var ms: Array = frames.map(func(x): return float(x[1])); ms.sort()
	var med: float = ms[ms.size() / 2]
	print("[w307-tour] median frame %.1f ms" % med)
	for k in res: print("[w307-tour] FINAL %-14s first %7.1f ms  second %7.1f ms  extra %+7.1f ms" % [k, res[k][0], res[k][1], res[k][0] - res[k][1]])
	var lg := get_tree().root.get_node_or_null("Warm307Log")
	if lg: lg.report()
	get_tree().quit()
