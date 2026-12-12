extends Node
## crowdway332 dev logger (`--crowdway332-log`, any run: --story-auto, --enemy-test=zone ... --et-bot, the route walkers).
## Citizens are the panic crowd (crowd.gd people dicts, no colliders: they are pushed out of Vesk) and the ambient people
## (life77 group "ambient_citizens"). Every physics frame, for the visible citizens within 8 m of Vesk:
##   through   he moves (> 2 m/s) and a citizen is inside his body (< 0.5 m, same level): he runs through them / they pop out
##   ahead     he moves and a citizen stands (< 0.4 m/s) in his path: within 1.6 m ahead and 0.55 m of his line
##   choke     an "ahead" citizen in a narrow spot (walls or rails both sides within 1.3 m: doorways, stairs, bridges)
##   pickup    a citizen within 0.9 m of a find (Collectibles) he is within 6 m of
##   shop      a citizen within 1.4 m of a Gizmart kiosk's counter spot while he is within 6 m of it
##   fire      a bolt of his passes within 0.45 m of a citizen (shooting through them)
## Events are counted once per citizen per 1.5 s (frames too). Prints [cw332] rows per zone at exit and the worst spots.
const SPEED := 2.0
var rows := {}
var last := {}          # "kind|id" -> time
var spots: Array = []
var t := 0.0
var crowd: Node
var _q := PhysicsRayQueryParameters3D.new()
var tag := ""
var quit_at_boss := OS.get_cmdline_user_args().has("--crowdway332-quit")

func _ready() -> void:
	process_physics_priority = 2200
	_q.collision_mask = 1 | (1 << 9) | (1 << 10)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--crowdway332-tag="): tag = a.substr(18)
		if a.begins_with("--crowdway332-still="): still = a.substr(20)    # needs a real renderer (xvfb): the game camera at the first events
	get_tree().root.tree_exiting.connect(_report)

func _zone() -> String:
	var z := String(Game.story.current_id()) if Game.story and Game.story.has_method("current_id") else ""
	return z if z != "" else "-"

func _row(z: String) -> Dictionary:
	if not rows.has(z): rows[z] = { frames = 0, through = 0, ahead = 0, choke = 0, pickup = 0, shop = 0, fire = 0, through_f = 0, ahead_f = 0 }
	return rows[z]

## [position, id] of every visible citizen within r of p
func people_near(p: Vector3, r: float) -> Array:
	var out: Array = []
	if crowd == null or not is_instance_valid(crowd):
		var lv: Node = Game.level as Node if Game.level else null
		crowd = lv.get_node_or_null("Panic/Crowd") if lv else null
	if crowd and crowd.get("people") is Array:
		for a in crowd.people:
			if not a.get("active", false) or a.get("state", "") in ["gone", "board"]: continue
			var n: Node3D = a.get("node")
			if n == null or not n.visible: continue
			var q: Vector3 = n.global_position
			if q.distance_to(p) < r: out.append([q, n.get_instance_id(), "crowd:" + String(a.get("state", "")) + "/" + String(a.get("anim", ""))])
	for n in get_tree().get_nodes_in_group("ambient_citizens"):
		var m := n as Node3D
		if m == null or not m.is_visible_in_tree(): continue
		var q := m.global_position
		if q.distance_to(p) < r: out.append([q, m.get_instance_id(), "amb:" + String((m.get_meta("c77", {}) as Dictionary).get("kind", "?"))])
	return out

var who := ""
func _event(z: String, kind: String, id: int, at: Vector3) -> void:
	var key := "%s|%d" % [kind, id]
	if last.has(key) and t - float(last[key]) < 1.5: return
	last[key] = t
	rows[z][kind] += 1
	spots.append("%s %s %s t=%.1f %s" % [z, kind, str(at.snapped(Vector3.ONE * 0.1)), t, who])
	if still != "" and shots < 6 and kind != "pickup" and kind != "shop" and t - shot_last > 4.0 and t > 4.0:
		shots += 1; shot_last = t
		_grab("%s_%d_%s_%s.png" % [still, shots, z, kind])

var still := ""
var shots := 0
var shot_last := -10.0
func _grab(path: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.resize(960, int(960.0 * img.get_height() / img.get_width()), Image.INTERPOLATE_BILINEAR)
	img.save_png(path)
	print("[cw332] still ", path)

var _prev := {}   # id -> [pos, t]
var _dump_t := 0.0
var _boss_t := -1.0
var _done := false
func _physics_process(dt: float) -> void:
	t += dt
	if _done: return
	_dump_t += dt
	if _dump_t > 20.0: _dump_t = 0.0; _report(false)
	# --crowdway332-quit: the story run reached the boss (auto off there): report and quit
	if quit_at_boss and _zone() == "yard":
		if _boss_t < 0.0: _boss_t = t
		elif t - _boss_t > 5.0: _done = true; _report(); get_tree().quit(0); return
	var pl = Game.player
	if pl == null or not is_instance_valid(pl): return
	var z := _zone()
	var r := _row(z)
	r.frames += 1
	var pp: Vector3 = pl.global_position
	var v: Vector3 = pl.velocity; v.y = 0.0
	var near := people_near(pp, 8.0)
	var space: PhysicsDirectSpaceState3D = (pl as Node3D).get_world_3d().direct_space_state
	var moving := v.length() > SPEED
	var dirn := v.normalized() if moving else Vector3.ZERO
	var seen := {}
	for e in near:
		var q: Vector3 = e[0]; var id: int = e[1]; who = String(e[2])
		seen[id] = true
		var speed := 0.0
		if _prev.has(id): speed = Vector2(q.x - _prev[id][0].x, q.z - _prev[id][0].z).length() / maxf(dt, 0.001)
		_prev[id] = [q]
		if absf(q.y - pp.y) > 1.5: continue
		var d := q - pp; d.y = 0.0
		if moving:
			if d.length() < 0.5:
				r.through_f += 1; _event(z, "through", id, q)
			var fwd := d.dot(dirn)
			var lat := (d - dirn * fwd).length()
			if fwd > 0.3 and fwd < 1.6 and lat < 0.55 and speed < 0.4:
				r.ahead_f += 1
				var lf: Node = get_parent().get_node_or_null("Life134") if get_parent() else null
				var stepping := false
				if lf: for st in lf.steps: if is_instance_valid(st.p.node) and st.p.node.get_instance_id() == id: stepping = true
				var w0 := who
				who = "%s v=%.1f calm=%s step=%s" % [w0, v.length(), str(lf._calm(pl)) if lf else "?", str(stepping)]
				_event(z, "ahead", id, q)
				who = w0
				var side := Vector3(-dirn.z, 0, dirn.x)
				var walls := 0
				for s in [1.0, -1.0]:
					_q.from = q + Vector3(0, 0.9, 0); _q.to = q + Vector3(0, 0.9, 0) + side * s * 1.3; _q.exclude = [pl.get_rid()]
					if not space.intersect_ray(_q).is_empty(): walls += 1
				if walls == 2: _event(z, "choke", id, q)
	for k in _prev.keys(): if not seen.has(k): _prev.erase(k)
	# finds
	var col: Node = Game.main.get_node_or_null("Collectibles") if Game.main else null
	if col and col.get("items") is Array and Engine.get_physics_frames() % 6 == 0:
		for it in col.items:
			if not (it is Dictionary) or not is_instance_valid(it.get("node")) or Game.is_collected(it.kind, it.id): continue
			var ip: Vector3 = (it.node as Node3D).global_position
			if ip.distance_to(pp) > 6.0: continue
			for e in people_near(ip, 0.9): _event(z, "pickup", e[1], ip)
	# shop kiosks
	var gz: Node = Game.main.get_node_or_null("Gizmart") if Game.main else null
	if gz and gz.get("kiosks") is Array and Engine.get_physics_frames() % 6 == 0:
		for k in gz.kiosks:
			var f: Vector3 = k.front
			if f.distance_to(pp) > 6.0: continue
			for e in people_near(f, 1.4): _event(z, "shop", e[1], f)
	# his bolts through people
	if Game.combat and Game.combat.get("bolts") is Array:
		for b in Game.combat.bolts:
			var bn = b.get("node")
			if not is_instance_valid(bn): continue
			var bp: Vector3 = (bn as Node3D).global_position
			var bv: Vector3 = b.get("vel", Vector3.ZERO)
			for e in people_near(bp, 3.0):
				var c: Vector3 = e[0] + Vector3(0, 0.9, 0)
				# closest approach over this frame's travel
				var seg := bv * dt
				var k := clampf((c - bp).dot(seg) / maxf(seg.length_squared(), 1e-6), 0.0, 1.0)
				var cp := bp + seg * k
				if Vector2(cp.x - c.x, cp.z - c.z).length() < 0.45 and cp.y > c.y - 0.9 and cp.y < c.y + 0.8: _event(z, "fire", e[1], e[0])

func _report(final := true) -> void:
	var tot := { frames = 0, through = 0, ahead = 0, choke = 0, pickup = 0, shop = 0, fire = 0, through_f = 0, ahead_f = 0 }
	for z in rows:
		var r: Dictionary = rows[z]
		if final: print("[cw332] %s %s frames %d through %d ahead %d choke %d pickup %d shop %d fire %d through_f %d ahead_f %d" % [tag, z, r.frames, r.through, r.ahead, r.choke, r.pickup, r.shop, r.fire, r.through_f, r.ahead_f])
		for k in tot: tot[k] += r[k]
	var line := "[cw332] %s TOTAL frames %d through %d ahead %d choke %d pickup %d shop %d fire %d through_f %d ahead_f %d" % [tag, tot.frames, tot.through, tot.ahead, tot.choke, tot.pickup, tot.shop, tot.fire, tot.through_f, tot.ahead_f]
	if final: print(line)
	var f := FileAccess.open("/tmp/cw332_spots_%s.txt" % (tag if tag != "" else "x"), FileAccess.WRITE)
	if f:
		for z in rows:
			var r: Dictionary = rows[z]
			f.store_line("ROW %s %s" % [z, str(r)])
		f.store_line(line)
		for s in spots: f.store_line(s)
