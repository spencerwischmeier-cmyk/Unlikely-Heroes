extends Node
## drop437 probe (`--drop437-probe=<tsv>`, run with reach418's drop sweep): for every repair cell / ammo canister, what it
## lands on (the collider under it, as combat's own down ray sees it) and whether that thing moves.
## Columns: x y z (last spot) kind under class moving_mps rode_mover
var out := ""
var _f: FileAccess
var _seen := {}   # id -> { last, under, cls, mv, rode, kind, prev_under_pos }
var _ex: Array[RID] = []
var watch: Array = []

func _ready() -> void:
	process_physics_priority = 210
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--drop437-probe="): out = a.substr(16)
		if a.begins_with("--d437-watch="):
			for w in a.substr(13).split(";"):
				var c := w.split(","); watch.append(Vector3(float(c[0]), float(c[1]), float(c[2])))
	_f = FileAccess.open(out, FileAccess.WRITE)
	if _f: _f.store_line("x\ty\tz\tkind\tunder\tclass\tmoving_mps\trode_mover\tmoved_by\tvesk_d\tmaxspd\twp")

func _physics_process(dt: float) -> void:
	var cb = Game.combat
	if cb == null or Game.player == null: return
	if _ex.is_empty(): _ex = [Game.player.get_rid()]
	var ss := (Game.player as Node3D).get_world_3d().direct_space_state
	var live := {}
	for p in cb.pickups:
		if p.kind == "nut": continue
		var n: Node3D = p.node
		if not is_instance_valid(n): continue
		var id := n.get_instance_id(); live[id] = true
		var e: Dictionary = _seen.get(id, { kind = p.kind, under = "-", cls = "-", mv = 0.0, rode = false, ppos = Vector3.INF, pid = 0, mby = "" })
		_seen[id] = e
		if not e.has("s0"): e.s0 = n.global_position
		e.last = n.global_position
		if not watch.is_empty() and Engine.get_physics_frames() % 6 == 0:
			for wv in watch:
				if (e.s0 as Vector3).distance_to(wv) < 0.6:
					print("[d437w] %s t=%.2f pos=%s vel=%s r418=%s d437=%s pt=%s" % [wv, Time.get_ticks_msec() / 1000.0, n.global_position, p.vel, p.get("r418", ""), p.get("d437", ""), p.t])
		e.vd = n.global_position.distance_to(Game.player.global_position)
		e.ms = maxf(float(e.get("ms", 0.0)), (p.vel as Vector3).length()) if float(p.t) > 1.5 else float(e.get("ms", 0.0))
		e.wp = p.has("wp")
		e.mby = String(p.get("r418", "")) + ("|" + String(p.get("d437", "")) if p.has("d437") else "")
		var q := PhysicsRayQueryParameters3D.create(n.global_position + Vector3(0, 0.3, 0), n.global_position - Vector3(0, 0.25, 0)); q.collision_mask = 1; q.exclude = _ex
		var h := ss.intersect_ray(q)
		if h.is_empty(): continue
		var c: Object = h.collider
		var cn := c as Node3D
		var path := str(Game.level.get_path_to(cn)) if cn and Game.level.is_ancestor_of(cn) else (str(cn.get_path()) if cn else "?")
		var mv := 0.0
		if cn:
			if e.pid == c.get_instance_id() and e.ppos != Vector3.INF: mv = (cn.global_position - e.ppos).length() / maxf(dt, 1e-4)
			e.ppos = cn.global_position; e.pid = c.get_instance_id()
		e.under = path.right(60); e.cls = c.get_class() if c else "?"; e.mv = maxf(float(e.mv) if e.under == path.right(60) else 0.0, mv)
		if mv > 0.3 or not (c is StaticBody3D): e.rode = true
	for id in _seen.keys():
		if live.has(id): continue
		var e: Dictionary = _seen[id]
		if _f and e.has("last"):
			var l: Vector3 = e.last
			_f.store_line("%.2f\t%.2f\t%.2f\t%s\t%s\t%s\t%.2f\t%s\t%s" % [l.x, l.y, l.z, e.kind, e.under, e.cls, e.mv, e.rode, e.mby] + "\t%.1f\t%.1f\t%s" % [e.vd, e.ms, e.wp])
			_f.flush()
		_seen.erase(id)
