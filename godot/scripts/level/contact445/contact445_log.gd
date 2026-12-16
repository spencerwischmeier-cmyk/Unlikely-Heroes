extends Node
## contact445 lift logger (headless): `--contact445-log=<tsv>` [`--contact445-secs=10`]. For each of the level's movers
## (lifts, moving decks) in turn: a Tin Hornet held 3 m over the deck and Vesk held 1.5 m over it in the air, each
## physics tick, while the deck runs. Every drawn frame it writes the deck's drawn top and where the hornet's contact434
## dot and Vesk's jumpcue275 dot are drawn (their interpolated transforms: what the frame shows). err = dot - deck top
## (the dots sit 0.03 m up on purpose): below the deck top the dot is hidden in it, far above it floats.
## Run once as is and once with --no-contact445 for the before.
var out := ""
var secs := 10.0
var f: FileAccess
var cur = null            # the mover under test
var hornet: Node3D = null
var top_off := 0.3
var t := 0.0
var rows := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 100000
	process_physics_priority = 100000   # after the hornet's own move
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--contact445-log="): out = a.get_slice("=", 1)
		if a.begins_with("--contact445-secs="): secs = float(a.get_slice("=", 1))
	_run.call_deferred()

func _gw(s: float) -> bool:
	var tt := 0.0
	while tt < s:
		if not is_inside_tree(): return false
		await get_tree().process_frame
		tt += get_process_delta_time()
	return true

func _run() -> void:
	if not await _gw(20.0): return
	f = FileAccess.open(out, FileAccess.WRITE)
	f.store_string("mover\tframe\tdeck_vy\tdeck_top\thornet_dot\tvesk_dot\terr_hornet\terr_vesk\thit\n")
	var L = Game.level
	var pl = Game.player
	Game.input_locked = true
	pl.set_physics_process(false)
	var i := 0
	for m in L.movers:
		if not is_instance_valid(m.body): continue
		m.powered = true
		for c in (m.body as Node).get_children():
			if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D: top_off = ((c as CollisionShape3D).shape as BoxShape3D).size.y / 2.0
		for b in get_tree().get_nodes_in_group("bots"): if is_instance_valid(b): b.queue_free()
		await get_tree().process_frame
		hornet = Game.main.spawn_bot("hornet", (m.body as Node3D).global_position + Vector3(2.5, 3.0, 0), Rect2())
		cur = m
		t = 0.0
		print("[contact445] mover %d %s at %s" % [i, m.id, (m.body as Node3D).global_position])
		if not await _gw(secs): return
		cur = null
		i += 1
	f.close()
	print("[contact445] done %d rows" % rows)
	get_tree().quit()

func _physics_process(dt: float) -> void:
	if cur == null or not is_instance_valid(cur.body): return
	var bp: Vector3 = (cur.body as Node3D).global_position
	if is_instance_valid(hornet): hornet.global_position = bp + Vector3(0.0, 3.0, 0.8)
	var pl = Game.player
	pl.global_position = bp + Vector3(-0.8, top_off + 1.5, -0.6)
	pl.velocity = Vector3.ZERO
	pl.set("grounded", false); pl.set("riding", false)

func _process(dt: float) -> void:
	if cur == null or not is_instance_valid(cur.body) or f == null: return
	var b := cur.body as Node3D
	var top: float = b.get_global_transform_interpolated().origin.y + top_off
	var hit := "-"
	var hd := NAN
	var vd := NAN
	var C = Game.level.get_node_or_null("Contact434")
	if C and is_instance_valid(hornet):
		var hp := hornet.get_global_transform_interpolated().origin
		var best := 9.0
		for d in C.cue_nodes():
			if not (d as Node3D).visible: continue
			var o := (d as Node3D).get_global_transform_interpolated().origin
			var dd := Vector2(o.x - hp.x, o.z - hp.z).length()
			if dd < best:
				best = dd; hd = o.y
				var rb = d.get_meta(&"rb", null) if d.has_meta(&"rb") else null
				hit = ("%s/%s" % [rb.get_parent().name, rb.name]) if rb else "static"
	var jd: Node3D = Game.level.find_child("Jumpcue275Dot", true, false)
	if jd and jd.visible: vd = jd.get_global_transform_interpolated().origin.y
	var vy := 0.0
	f.store_string("%s\t%d\t%.3f\t%.4f\t%.4f\t%.4f\t%.4f\t%.4f\t%s\n" % [cur.id if cur.id != "" else str(cur.body.name), Engine.get_process_frames(), vy, top, hd, vd, hd - top, vd - top, hit])
	rows += 1
