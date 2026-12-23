extends Node
## i657 dev test (`--i657-test`; `--i657-shots=<prefix>` also saves stills, both need a real renderer: headless can't read a
## batch's copies back). For every kind of ground it finds a spot where kick216's own rule named something else, drops Vesk
## on it from 4 m and dashes him off it, with his own physics, and looks at which dust kick216 threw.
const F265 := preload("res://scripts/level/flake265/flake265.gd")
const KINDS := ["metal", "tile", "sand", "wood", "scrap", "cloth", "sack", "rubber", "glass", "grass", "stone", "gravel"]
const MUST := ["metal", "tile", "sand", "wood", "scrap", "cloth", "rubber", "glass"]
var L: Node
var K: Node
var I: Node
var pl
var prefix := ""
var fails := 0
var _landed := ""       # the colour of his own puff in the step he landed
var spots := {}          # kind -> [[place, the old answer]]
var agreed := {}         # the same, where the old rule said the same

func _ready() -> void:
	L = get_parent()
	for a in OS.get_cmdline_user_args(): if a.begins_with("--i657-shots="): prefix = a.get_slice("=", 1)
	_see(false)
	_run.call_deferred()

func _see(on: bool) -> void:
	if DisplayServer.get_name() != "headless": RenderingServer.viewport_set_disable_3d(get_viewport().get_viewport_rid(), not on)

func _check(n: String, ok: bool) -> void:
	if not ok: fails += 1
	print("[i657-test] %s %s" % ["PASS" if ok else "FAIL", n])

func _frames(n: int) -> void:
	for i in n: if not await F265.frame(self, true): return

func _run() -> void:
	for i in 9000:      # t787: with i657 off (no node: it is hung up before this test) it never comes: that is a failure, not a wait
		if L.get_node_or_null("I657") == null: break
		if Game.player != null and L.get_node_or_null("I657") != null and L.get_node("I657").ready_: break
		if not await F265.frame(self): return
	if L.get_node_or_null("I657") == null or not L.get_node("I657").ready_:
		_check("the index of drawn pieces is there", false); get_tree().quit(1); return
	pl = Game.player; K = L.get_node("Kick216"); I = L.get_node("I657")
	_check("index ready at frame %d, %d drawn pieces" % [I._frames, I.drawn.ids.size()], I.drawn.ids.size() > 5000)
	await _find()
	# t787: a kind the footsteps name right everywhere by now (tile) is still tried, on the spots where both rules agree
	for k: String in MUST: if not spots.has(k) and agreed.has(k): spots[k] = agreed[k]
	if prefix != "": await _stills(); get_tree().quit(); return
	var n0: Dictionary = I.stats.duplicate()
	for k: String in KINDS:
		var got := 0; var dashed := 0; var tried := 0; var puff := 0; var note := ""
		for s in (spots.get(k, []) as Array).slice(0, 4):
			tried += 1
			var a := _n("land:" + k); await _drop(s[0])
			if _landed == k: puff += 1
			if _n("land:" + k) > a or k == "grass" and _n("grass") > 0: got += 1
			var b := _n("dash:" + k); await _dash(s[0])
			if _n("dash:" + k) > b or k == "grass" and _n("grass") > 0: dashed += 1
			if tried == 1: note = "%s, was %s" % [(s[0] as Vector3).snappedf(0.1), s[1]]
		_check("%s: lands %d and dashes %d of %d with its own dust, puff coloured %d (%s)" % [k, got, dashed, tried, puff, note], (tried > 0 or not k in MUST) and got * 2 >= tried and dashed * 2 >= tried and puff * 2 >= tried)
	var q: int = I.stats.asked - n0.asked
	print("[i657-test] asked %d times, mean %.0f us, worst %d us" % [q, float(I.stats.us - n0.us) / maxi(q, 1), I.stats.worst])
	print("[i657-test] ", K.stats)
	print("[i657-test] ", "ALL PASS" if fails == 0 else "%d FAILED" % fails)
	get_tree().quit(0 if fails == 0 else 1)

func _n(k: String) -> int: return int(K.stats.get(k, 0))

## open spots of every kind, 1.5 m apart, where the old rule said something else
func _find() -> void:
	pl.set_physics_process(false)
	var sp: PhysicsDirectSpaceState3D = get_viewport().world_3d.direct_space_state
	var body := PhysicsShapeQueryParameters3D.new(); body.shape = CapsuleShape3D.new(); body.collision_mask = 1; body.exclude = [pl.get_rid()]
	body.shape.radius = 0.8; body.shape.height = 5.0
	# t787: and nothing low beside his feet either (it caught only what stands over 0.9 m): he landed on the rim of the loft's fan, not the tiles
	var low := PhysicsShapeQueryParameters3D.new(); low.shape = CylinderShape3D.new(); low.collision_mask = 1; low.exclude = [pl.get_rid()]
	low.shape.radius = 0.7; low.shape.height = 0.9
	var isl: Dictionary = L.islands
	for k: String in isl:
		var r: Rect2 = isl[k]; var top := float(L.heights.get(k, 0.0)) + 10.0
		var x := r.position.x + 1.0
		while x < r.end.x:
			var z := r.position.y + 1.0
			while z < r.end.y:
				var y := top
				for storey in 5:
					var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, y, z), Vector3(x, top - 12.0, z), 1, [pl.get_rid()]))
					if h.is_empty(): break
					var p: Vector3 = h.position; y = p.y - 0.3
					if (h.normal as Vector3).y < 0.95: continue
					body.transform.origin = p + Vector3(0, 3.4, 0)
					low.transform.origin = p + Vector3(0, 0.55, 0)
					if not sp.intersect_shape(body, 1).is_empty() or not sp.intersect_shape(low, 1).is_empty(): continue
					var kd := String(I._ask(p))
					if not K.LOOK.has(kd) or (spots.get(kd, []) as Array).size() >= 6: continue
					var same := true          # the same all round his feet, or he slides onto something else
					for o: Vector3 in [Vector3(0.35, 0, 0), Vector3(-0.35, 0, 0), Vector3(0, 0, 0.35), Vector3(0, 0, -0.35)]: if I._ask(p + o) != kd: same = false
					if not same: continue
					pl.global_position = p + Vector3(0, 0.02, 0); Snd.director.cur_island = k
					I.ready_ = false; var old: String = K._surface(); I.ready_ = true
					if old == "water": continue
					if old == kd:
						if not agreed.has(kd): agreed[kd] = []
						if agreed[kd].size() < 4: agreed[kd].append([p, old])
						continue
					if not spots.has(kd): spots[kd] = []
					spots[kd].append([p, old])
				z += 1.5
			x += 1.5
		if not await F265.frame(self): return
	pl.set_physics_process(true)

func _drop(p: Vector3) -> void:
	pl.global_position = p + Vector3(0, 4.0, 0); pl.velocity = Vector3.ZERO; pl.grounded = false; pl.dash_t = 0.0; pl.reset_physics_interpolation()
	Game.cam.snap(pl)
	K._budget = 8.0; K._live.clear(); K._tint_s = ""
	for i in 90:
		await _frames(1)
		if pl.grounded and i > 6: break
	_landed = K._tint_s
	await _frames(3)

func _dash(p: Vector3) -> void:
	pl.global_position = p + Vector3(0, 0.05, 0); pl.velocity = Vector3.ZERO
	await _frames(50)
	K._budget = 8.0; K._live.clear()
	Input.action_press("dash"); await _frames(2); Input.action_release("dash"); await _frames(3)

## landings seen from the side, close to the ground: with the old rule, then with this one
func _stills() -> void:
	var own := get_viewport().get_camera_3d(); var cam := Camera3D.new(); cam.fov = 40.0; add_child(cam)
	var sp: PhysicsDirectSpaceState3D = get_viewport().world_3d.direct_space_state
	for k: String in ["metal", "tile", "scrap", "cloth", "sand", "glass"]:
		for s in spots.get(k, []):
			var at := Vector3.INF; var aim: Vector3 = (s[0] as Vector3) + Vector3(0, 0.6, 0)
			for i in 16:
				var e := aim + Vector3(sin(i * TAU / 16.0) * 4.5, 0.9, cos(i * TAU / 16.0) * 4.5)
				if sp.intersect_ray(PhysicsRayQueryParameters3D.create(aim, e + (e - aim) * 0.1, 1, [pl.get_rid()])).is_empty(): at = e; break
			if at == Vector3.INF: continue
			for on in [false, true]:
				I.ready_ = on; I._at = Vector3.INF
				await _drop(s[0]); await _frames(4)
				cam.look_at_from_position(at, aim); cam.make_current()
				_see(true)
				for i in 2: await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_jpg("%s_%s_%s.jpg" % [prefix, k, "new" if on else "old_%s" % s[1]], 0.88)
				_see(false); own.make_current()
			break
