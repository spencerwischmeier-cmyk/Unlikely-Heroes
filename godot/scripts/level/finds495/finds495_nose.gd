extends Node
## finds495 nose check (`--finds495-nose`, headless, with --no-title --no-bots --no-cutscenes --no-capture --save=<scratch>): stands
## Vesk on a floor 3-12 m from every placed washer with something in the way and waits 5 s: does Dodger look at it?
## Then in the open plaza, far from any: no look. Prints a row each and PASS / FAIL, quits.
func _ready() -> void: _run.call_deferred()

func _run() -> void:
	await get_tree().create_timer(6.0).timeout
	Game.complete("dodger_launch")
	var f: Node = Game.level.get_node_or_null("Finds495")
	var col: Node = Game.main.get_node_or_null("Collectibles")
	var ok := 0; var bad := 0; var n := 0
	var list: Array = []
	for it in col.items: list.append([it.id, (it.node as Node3D).global_position])
	for e in list:
		var at := _stand(e[1])
		if at == Vector3.INF: print("[finds495-nose] %s\tno covered floor 3-12 m off" % e[0]); continue
		n += 1
		f._rest = 0.0; f.last = ""
		_place(at, e[1])
		var t := 0.0
		var g := 0.0
		while t < 12.0 and g < 60.0 and f.last == "":
			await get_tree().physics_frame; g += 1.0 / 60.0
			if f._calm(): t += 1.0 / 60.0      # (a line being said holds his look back, as it should)
		var d = Game.main.get_node("Dodger").life
		# what counts is where his nose ends up: 1.6 s later it must be on the find
		var off := 180.0
		if f.last == e[0]:
			for i in 96: await get_tree().physics_frame
			var dr: Node3D = d.d.drone
			var to: Vector3 = e[1] - dr.global_position
			off = absf(rad_to_deg(angle_difference(dr.rotation.y, atan2(to.x, to.z))))
		var hit := off < 25.0
		if hit: ok += 1
		else: bad += 1
		print("[finds495-nose] %s\t%.1f m\t%s after %.1f s" % [e[0], at.distance_to(e[1]), "LOOKED" if hit else "missed (%s, calm %s, %.0f deg off, looks at %s, act %s, finds496 %s, dodger495 %s)" % [f.last, f._calm(), off, d.poi, d.act, _beat496(), _trip495()], t])
	f._rest = 0.0; f.last = ""
	_place(Vector3(0, 0.2, 30), Vector3(0, 0, 0))
	for i in 480: await get_tree().physics_frame
	print("[finds495-nose] %s  %d of %d looked; open plaza: %s" % ["PASS" if bad == 0 and f.last == "" else "FAIL", ok, n, "quiet" if f.last == "" else f.last])
	# the Signal Flue line comes on the freight approach, on the other side of the railing from the flue
	var line: Dictionary = {}
	for l in Game.level.get_node("Secrets").lines: if l.key == "flue": line = l
	line.erase("done"); Game.data.collected.erase("hint:secret_flue")
	_place(Vector3(-6, 0, -26), Vector3(3, 0, -25))
	for i in 60: await get_tree().physics_frame
	print("[finds495-nose] %s  flue line on the approach" % ("PASS" if line.get("done", false) else "FAIL"))
	print("[finds495-nose] stats ", f.stats)
	get_tree().quit()

## what else may have turned his head
func _beat496() -> String:
	var n: Node = Game.level.get_node_or_null("Finds496")
	return "off" if n == null else str(n.cur.get("id", "-"))

func _trip495() -> String:
	var n: Node = Game.main.find_child("Dodger495", true, false)
	return "off" if n == null else "%s %s" % [n.trip, n.look]

func _place(at: Vector3, tgt: Vector3) -> void:
	var pl: Node3D = Game.player
	pl.global_position = at + Vector3(0, 0.1, 0); pl.velocity = Vector3.ZERO; pl.set("respawn_pos", at)
	Game.cam.yaw = atan2(tgt.x - at.x, tgt.z - at.z)

func _stand(p: Vector3) -> Vector3:
	var ss := Game.player.get_world_3d().direct_space_state
	for r in [9.0, 7.0, 11.0, 5.0, 3.0]:
		for k in 16:
			var c := p + Vector3(sin(TAU * k / 16.0) * r, 0, cos(TAU * k / 16.0) * r)
			var h := ss.intersect_ray(PhysicsRayQueryParameters3D.create(c + Vector3(0, 2, 0), c - Vector3(0, 7, 0), 1))
			if h.is_empty() or (h.normal as Vector3).y < 0.9: continue
			var at: Vector3 = h.position
			if at.distance_to(p) > 11.5: continue
			var cap := CapsuleShape3D.new(); cap.radius = 0.5; cap.height = 1.7
			var q := PhysicsShapeQueryParameters3D.new(); q.shape = cap; q.transform = Transform3D(Basis(), at + Vector3(0, 1.0, 0)); q.collision_mask = 1
			if not ss.intersect_shape(q, 1).is_empty(): continue
			if ss.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 1.5, 0), p, 1)).is_empty(): continue
			return at
	return Vector3.INF
