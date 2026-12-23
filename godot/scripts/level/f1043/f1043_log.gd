extends "res://scripts/level/f760/f760_log.gd"
## f1043 logger (dev only, `--f1043-log=<file>`): was each hit in the Crane Bot fight a fair one? f760's method, for the crane.
##   --no-title --save=x --enemy-test=zone --story-from=yard --et-bot [--et-weak] --no-cutscenes --et-secs=300
##   SLAM  t drift reach vesk hit     each magnet landing: how far beside its drawn ring it came down, how far off the crane the ring lay,
##                                    how far Vesk stood from the middle of the drawn ring
##   ATK   t what secs seen last      each wind-up: how long, the share in which it could be read, and its last 0.3 s
##   HIT   t by state ...             each hit on Vesk, with what was drawn at that moment and what else was winding up
##   VIEW / CVIEW                     Vesk / the crane hidden from the lens for over 0.3 s (as f760)
const TELLS := { "slam": 1, "sweep_wind": 1, "quake_wind": 1, "spray": 1, "deck": 1, "overtime": 1 }
var boss: Node3D = null
var st := ""
var a := {}                 # the wind-up that is going: { what, t0, n, ok, last }
var last_atk := {}
var ring_at := Vector3.ZERO
var last_hurt := -9.0
var last_by := ""

static func out() -> String:
	for x in OS.get_cmdline_user_args(): if x.begins_with("--f1043-log="): return x.substr(12)
	return ""

func _ready() -> void:
	process_physics_priority = 300
	f = FileAccess.open(out(), FileAccess.WRITE)
	Game.player_hit_from.connect(_boss_hit)
	Game.player_hurt.connect(func(h): _w("HULL %.2f %d" % [t, h]))

## the drawn meshes of this body are off the picture right now (cam146, cam160, cam187 and cam269 take them off the camera's layers)
func _gone92(rid: RID) -> bool:
	if super(rid): return true
	var o := instance_from_id(PhysicsServer3D.body_get_object_instance_id(rid)) as Node
	if o == null: return false
	var g := o.find_children("*", "GeometryInstance3D", true, false)
	if g.is_empty() and o.get_parent().get_child_count() < 30: g = o.get_parent().find_children("*", "GeometryInstance3D", true, false)
	if g.is_empty(): return false
	var cam := get_viewport().get_camera_3d()
	for m: GeometryInstance3D in g:
		if m.is_visible_in_tree() and m.layers & cam.cull_mask != 0 and m.transparency < 0.5 and not (m is GPUParticles3D or m is CPUParticles3D): return false
	return true

func _flat(p: Vector3) -> Vector2: return Vector2(p.x, p.z)

## what the player has to read of an attack: any one of its marks, or the HUD's arrow at a crane that is off the picture
func _seen(what: String) -> bool:
	if not _on_screen(boss) and preload("res://scripts/level/boss439/boss439.gd").winding(boss): return true
	var ps: Array = [boss.center(), boss.center() + Vector3(0, 1.5, 0), boss.magnet.global_position, boss.tip.global_position]
	if what == "slam":
		for k in 4: ps.append(boss.warn.global_position + Vector3(2.1, 0, 0).rotated(Vector3.UP, k * PI * 0.5) + Vector3(0, 0.1, 0))
	if what == "spray":        # the aim lines run from the cab to Vesk for the last 0.6 s
		for l in boss.fan_lines: if l.visible:
			for u in [0.35, 0.6, 0.85]: ps.append((boss.center() as Vector3).lerp(boss.fan_aim, u))
			break
	if what == "deck": return true
	for p in ps: if _reads(p): return true
	why_not[blocker if _on_screen(boss) else "off screen"] = true
	return false
var why_not := {}

func _physics_process(dt: float) -> void:
	t += dt
	if boss == null or not is_instance_valid(boss):
		boss = get_tree().get_first_node_in_group("boss") as Node3D
		return
	if boss.dead or String(boss.state) in ["off", "intro", "dying"]:
		if st != "" and boss.dead: _w("DOWN %.2f" % t); st = ""
		return
	if st == "":
		_w("BOSS %.2f" % t)
	var pp: Vector3 = Game.player.global_position
	var s := String(boss.state)
	if s != st:
		if not a.is_empty():
			_w("ATK %.2f %s %.2f s seen %.2f last %.2f -> %s %s" % [a.t0, a.what, t - a.t0, float(a.ok) / maxf(a.n, 1), float((a.last as Array).count(true)) / maxf(a.last.size(), 1), s, " ".join(why_not.keys().slice(0, 4)) if float(a.ok) / maxf(a.n, 1) < 0.7 else ""]); why_not = {}
			_count("atk_" + a.what); last_atk = a; a = {}
		if TELLS.has(s): a = { what = s, t0 = t, n = 0, ok = 0, last = [] }
		if st == "drop" and s == "hold":
			var m := _flat(boss.magnet.global_position)
			var d := m.distance_to(_flat(ring_at))
			_w("SLAM %.2f drift %.2f reach %.1f vesk %.2f from the ring, %.2f from the magnet, y %.2f" % [t, d, _flat(ring_at).distance_to(_flat(boss.position)), _flat(pp).distance_to(_flat(ring_at)), _flat(pp).distance_to(m), pp.y - boss.position.y])
			_count("slams"); if d > 0.5: _count("slam_beside")
		st = s
	if boss.warn.visible: ring_at = boss.warn.global_position
	if not a.is_empty():
		var ok := _seen(a.what)
		a.n += 1; a.ok += int(ok); a.last.append(ok)
		if a.last.size() > 36: a.last.pop_front()
	_track_shots(dt)
	_views(dt, pp)

func _track_shots(dt: float) -> void:
	var live := {}
	for s in Game.combat.shots:
		var nd = s.get("node")
		if not is_instance_valid(nd): continue
		var id: int = (nd as Node).get_instance_id()
		live[id] = true
		if not shots.has(id):
			var p0: Vector3 = (nd as Node3D).global_position - (s.vel as Vector3) * dt
			var mine: bool = p0.distance_to(boss.center()) < 3.0
			var born := false
			if mine:
				var h := get_viewport().world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(boss.center(), p0, 1))
				born = not h.is_empty()
				if born: _w("BORN %.2f behind %s" % [t, h.collider.name])
			shots[id] = { who = "crane" if mine else "other", born = born, read = 0, n = 0, t0 = t }
			_count("shots"); if born: _count("born")
		shots[id].at = (nd as Node3D).global_position
		shots[id].n += 1; shots[id].read += int(_reads(shots[id].at))
	for id in shots.keys(): if not live.has(id) and t - float(shots[id].get("gone", t)) > 0.3: shots.erase(id)
	for id in shots: if not live.has(id) and not shots[id].has("gone"): shots[id].gone = t

## says once what a blocker is: its place in the tree, its box and what is drawn for it
var _named := {}
func _name_it() -> void:
	var nm := blocker.get_slice("<", 0)
	if _named.has(nm): return
	_named[nm] = true
	var o := get_tree().root.find_child(nm, true, false) as Node3D
	if o == null: return
	var g := o.find_children("*", "GeometryInstance3D", true, false)
	if g.is_empty(): g = o.get_parent().find_children("*", "GeometryInstance3D", true, false)
	_w("BLK %s is %s at %s draws %s" % [nm, Game.main.get_path_to(o), o.global_position.snapped(Vector3.ONE * 0.1), g.slice(0, 5).map(func(m): return "%s layers %d vis %s" % [m.name, m.layers, m.is_visible_in_tree()])])

func _views(dt: float, pp: Vector3) -> void:
	var c := get_viewport().get_camera_3d()
	if c == null: return
	_count("view_n")
	if _shut(boss.center(), 3.0) and _shut(boss.center() + Vector3(0, 1.5, 0), 3.0):
		c_lost += dt; c_by[blocker] = int(c_by.get(blocker, 0)) + 1; _count("crane_blocked"); _name_it()
	else:
		if c_lost > SPELL: _w("CVIEW %.2f %.2f %s lens %s crane %s %s vesk %s" % [t, c_lost, JSON.stringify(c_by), c.global_position.snapped(Vector3.ONE * 0.1), boss.global_position.snapped(Vector3.ONE * 0.1), st, pp.snapped(Vector3.ONE * 0.1)])
		c_lost = 0.0; c_by = {}
	if _clear(c.global_position, pp + Vector3(0, 1.0, 0), 0.3) or _clear(c.global_position, pp + Vector3(0, 1.5, 0), 0.3):
		if lost > SPELL: _w("VIEW %.2f %.2f %s lens %s vesk %s" % [t, lost, JSON.stringify(by_what), c.global_position.snapped(Vector3.ONE * 0.1), pp.snapped(Vector3.ONE * 0.1)]); _count("view_lost")
		lost = 0.0; by_what = {}
	else: lost += dt; by_what[blocker] = int(by_what.get(blocker, 0)) + 1; _count("view_blocked"); _name_it()

func _boss_hit(from: Vector3) -> void:
	if boss == null or not is_instance_valid(boss) or st == "": return
	var by := ""
	for fr in get_stack():
		var s := String(fr.source).get_file()
		if s not in ["f760_log.gd", "f1043_log.gd", "combat.gd", "game.gd"]: by = "%s:%s" % [s, fr.function]; break
	var pp: Vector3 = Game.player.global_position
	var r := _flat(pp).distance_to(_flat(boss.position))
	var x := ""
	if by == "":
		by = "shot"; var bd := 1.8
		for id in shots:
			var d := (shots[id].at as Vector3).distance_to(pp + Vector3(0, 0.9, 0))
			if d < bd: bd = d; by = "shot:" + String(shots[id].who); x = "born %d read %.2f flew %.2f s" % [int(shots[id].born), float(shots[id].read) / maxf(shots[id].n, 1), t - float(shots[id].t0)]
	elif by.contains("_magnet_slam"): x = "vesk %.2f from the ring, %.2f from the magnet" % [_flat(pp).distance_to(_flat(ring_at)), _flat(pp).distance_to(_flat(boss.magnet.global_position))]
	elif by.contains("_tick_quakes"): x = "rings %s r %.2f" % [boss.quake_rings.map(func(q): return snappedf(q.r, 0.1)), r]
	elif by.contains("_sweep_hit"):
		var jib := _flat(boss.tip.global_position) - _flat(boss.position); var to := _flat(pp) - _flat(boss.position)
		x = "beside the jib %.2f, r %.2f of %.2f, jib y %.2f" % [absf(jib.normalized().cross(to)), r, jib.length(), boss.magnet.global_position.y - boss.position.y]
	elif by.begins_with("enemy_roller"): x = "covered %d" % int(F.walled(from + Vector3(0, 0.5, 0)))
	elif by.begins_with("magnet_crate") or by.begins_with("yard_life"): x = "%.2f from it" % _flat(pp).distance_to(_flat(from))
	var wall := not _clear(boss.center(), pp + Vector3(0, 1.0, 0), 0.5)
	_count("hit_" + by); if wall: _count("wall_" + by)
	var tell := "seen %.2f" % (float(last_atk.ok) / maxf(last_atk.n, 1)) if not last_atk.is_empty() else ""
	_w("HIT %.2f %s in %s y %.2f %s | wall %d%s | %s %s | gap %.2f after %s" % [t, by, st, pp.y - boss.position.y, x, int(wall), " " + blocker if wall else "", last_atk.get("what", ""), tell, t - last_hurt, last_by])
	last_hurt = t; last_by = by
