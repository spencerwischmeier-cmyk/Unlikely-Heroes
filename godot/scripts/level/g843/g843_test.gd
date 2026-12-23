extends Node
## g843, test only. `--g843-test`: knocks every lamp that has a pool, checks that the pool stays under it and comes back to its place.
## `--g843-hold=<rad>[:<yaw>]`: holds every post lamp at that angle, for stills with g658's dump and bench.
var hold := NAN
var yaw := 0.0
var t := 0.0
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; process_physics_priority = 1000; process_priority = -1000
	if is_nan(hold): _run()

func _process(_dt: float) -> void: _hold()
func _physics_process(_dt: float) -> void: _hold()
func _hold() -> void:
	if is_nan(hold): return
	var G := get_parent().get_node_or_null("G843")
	if G and not G.pairs.is_empty(): G.set_process(false); G.near = G.pairs; G._follow()      # all of them, wherever the camera is
	for r in ["React44", "React71", "React73"]:
		var R := get_parent().get_node_or_null(r)
		if R == null: continue
		for it: Dictionary in R.items: if it.get("sub") == "lamp" and is_instance_valid(it.node): (it.node as Node3D).global_basis = Basis(Vector3(cos(yaw), 0, sin(yaw)), hold)

func _run() -> void:
	await get_tree().create_timer(6.0).timeout
	var G := get_parent().get_node_or_null("G843"); var bad := 0
	if G == null or G.pairs.is_empty(): print("[g843-test] FAIL no lamps paired"); get_tree().quit(1); return
	print("[g843-test] %d lamps" % G.pairs.size())
	G.near = G.pairs.duplicate(); G.set_process(false)
	for p: Array in G.pairs:
		var piv := instance_from_id(p[1]) as Node3D; var pool := instance_from_id(p[0]) as Node3D; var was := piv.basis
		for a: float in [0.9, -0.9, 0.4]:
			piv.global_basis = Basis(Vector3.RIGHT, a); G._follow()
			var bulb: Vector3 = piv.global_transform * G.BULB; var off := Vector2(pool.global_position.x - bulb.x, pool.global_position.z - bulb.z)
			var lean: float = tan(minf(absf(a), 1.047)) * (p[3].y - p[2].y) * G.LEAN
			if absf(off.length() - lean) > 0.05 or signf(off.y) != signf(bulb.z - p[3].z) or pool.global_position.y != p[2].y: bad += 1; print("[g843-test] FAIL pool at ", pool.global_position, " lamp ", bulb, " lean ", lean)
		piv.basis = was; G._follow()
		if pool.global_position.distance_to(p[2]) > 0.02: bad += 1; print("[g843-test] FAIL not back: ", pool.global_position, " ", p[2])
	var t0 := Time.get_ticks_usec()
	for i in 1000: G._follow()
	print("[g843-test] at rest, all lamps near: %.4f ms a frame" % ((Time.get_ticks_usec() - t0) / 1000000.0))
	print("[g843-test] ", "ALL PASS" if bad == 0 else "FAILED %d" % bad); get_tree().quit(1 if bad else 0)
