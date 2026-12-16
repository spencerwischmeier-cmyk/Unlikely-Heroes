extends Node
## boss439 logger (`--boss439-log=<file>`): can the player read the Crane Bot fight? Every physics tick of the fight:
##   tells     while an attack's tell is up (slam ring + magnet, rivet fan from the cab, sweep wind-up at the magnet,
##             quake rear-up, Live Deck, crew call), is its tell point readable from the lens: on screen (inside a 3 %
##             margin), not under the boss bar, not behind scenery, Vesk or a smoke puff. Per attack: the share of
##             the tell that was readable, and whether its LAST 0.3 s was (the moment that decides the dodge),
##             plus the camera shake level over the tell.
##   phases    the rip (phase change), Overtime and the fall: was the crane readable through them.
##   framing   all fight ticks, by where Vesk stands in the arena (4 m cells): share with the crane centre readable.
##   together  ticks with a boss tell up AND an add fusing/aiming or a shot flying at Vesk: was each readable.
## Lines: "ATK <attack> t <s> len <s> read <share> last <ok/why> shake <max>", "PHASE ...", "SUM ..." at exit.

const MARGIN := 0.03
var path := "user://boss439.log"
var f: FileAccess
var boss: Node3D
var t := 0.0
var cam: Camera3D
var rig: Node
var cur := {}                    # the attack whose tell is up: {name, t0, n, ok, why{}, last[], shake}
var atk_sum := {}                # name -> [count, read share sum, last_ok count, why{}]
var frame := {}                  # "x,z" cell -> [ticks, ok]
var frame_why := {}
var phases := {}                 # rip / overtime / dying -> [ticks, ok]
var together := [0, 0, 0]        # ticks with both, boss tell ok, add/shot ok
var tog_why := {}
var last_state := ""
var fight_ticks := 0
var dbg := OS.get_cmdline_user_args().has("--boss439-dbg")
var hurt_n := 0                  # Vesk's hurts so far (boss449: was a missed rivet fan a hurt one?)
var pend: Array = []             # closed attacks waiting 0.8 s for their volley to land: AHURT lines
var cards := [0, 0, 0, 0, 0]           # boss449: ticks a tell was up with tip cards showing, of them the crane under the cards, and dimmed
var tell_states := { "slam": true, "spray": true, "sweep_wind": true, "quake_wind": true, "deck": true, "crew": true }

static func wanted() -> bool:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--boss439-log"): return true
	return false

func _ready() -> void:
	process_physics_priority = 950
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--boss439-log="): path = a.get_slice("=", 1)
	f = FileAccess.open(path, FileAccess.WRITE)
	f.store_line("# boss439 %s on=%s boss449=%s" % [Time.get_datetime_string_from_system(), str(preload("res://scripts/level/boss439/boss439.gd").ON), str(not OS.get_cmdline_user_args().has("--no-boss449"))])
	Game.player_hurt.connect(func(_h): hurt_n += 1)

## where p lands on a 16:9 PC screen (headless windows are square, so the engine's own projection is the wrong
## shape), 0..1; x < -1 when behind the lens
func screen(p: Vector3) -> Vector2:
	var l := cam.global_transform.affine_inverse() * p
	if l.z > -0.05: return Vector2(-9, -9)
	var ty := tan(deg_to_rad(cam.fov * 0.5))
	var tx := ty * 16.0 / 9.0
	return Vector2(0.5 + l.x / -l.z / tx * 0.5, 0.5 - l.y / -l.z / ty * 0.5)

func _in_frame(p: Vector3) -> bool:
	var s := screen(p)
	return s.x >= 0.0 and s.x <= 1.0 and s.y >= 0.0 and s.y <= 1.0

func _find_boss() -> void:
	boss = get_tree().get_first_node_in_group("boss") as Node3D

## Is world point p readable from the lens? "ok", or why not.
func vis(p: Vector3) -> String:
	if cam == null: return "nocam"
	var s := screen(p)
	if s.x < -1.0: return "off"
	if s.x < 0.0 or s.x > 1.0 or s.y < 0.0 or s.y > 1.0: return "off"
	if s.x < MARGIN or s.x > 1.0 - MARGIN or s.y < MARGIN or s.y > 1.0 - MARGIN: return "edge"
	if s.y < 74.0 / 720.0 and s.x > 50.0 / 1280.0 and s.x < 670.0 / 1280.0 and boss and boss.get("state") != "intro": return "hud"
	var o := cam.global_position
	# Vesk's capsule in front of it
	var pl: Node3D = Game.player
	if pl:
		var c := pl.global_position + Vector3(0, 0.9, 0)
		var seg := p - o
		var u := clampf((c - o).dot(seg) / seg.length_squared(), 0.0, 1.0)
		if u < 0.97 and (o + seg * u - c).length() < 0.45: return "vesk"
	# scenery (not the crane's own parts)
	var space := cam.get_world_3d().direct_space_state
	var ex: Array[RID] = []
	for i in 5:
		var q := PhysicsRayQueryParameters3D.create(o, p); q.collision_mask = 1; q.exclude = ex
		var h := space.intersect_ray(q)
		if h.is_empty(): break
		var co: Object = h.collider
		if co is Node and boss and (boss.is_ancestor_of(co) or co == boss or ((co as Node).has_meta("owner") and (co as Node).get_meta("owner") == boss)): ex.append(h.rid); continue
		if (h.position - p).length() < 0.6: break
		if co == Game.player: ex.append(h.rid); continue
		var nm := str((co as Node).name) if co is Node else "?"
		if co is Node and (co as Node).get_parent(): nm += "<" + str((co as Node).get_parent().name)
		if co is Node3D: nm += "@" + str(((co as Node3D).global_position).snapped(Vector3.ONE))
		return "scenery:" + nm
	# a live smoke puff on the line
	for n in FX.get_children():
		var cp := n as CPUParticles3D
		if cp == null or not cp.emitting or cp.mesh != FX.get("_smoke_mesh"): continue
		var seg := p - o
		var u := clampf((cp.global_position - o).dot(seg) / seg.length_squared(), 0.0, 1.0)
		# (smoke rising off the crane itself is part of what's being read, not in front of it)
		# (as wide as the puff really is: Vesk's own little jet/dust puffs, scale 0.3, don't cover a crane)
		if u > 0.05 and (cp.global_position - p).length() > 2.5 and (o + seg * u - cp.global_position).length() < 0.15 + cp.scale_amount_max * 0.5:
			if dbg:
				var col: Color = cp.material_override.albedo_color if cp.material_override is StandardMaterial3D else Color.BLACK
				f.store_line("DS %.2f lens %.1f crane %.1f vesk %.1f y %.1f amt %d life %.1f scale %.2f col %s" % [t, (cp.global_position - o).length(), (cp.global_position - boss.global_position).length(), (cp.global_position - Game.player.global_position).length(), cp.global_position.y - boss.global_position.y, cp.amount, cp.lifetime, cp.scale_amount_max, col.to_html(false)])
			return "smoke"
	return "ok"

## the tell's readable parts: it reads if any of them does
func _tell_points(st: String) -> Array:
	var c: Vector3 = boss.center()
	var pl: Node3D = Game.player
	var feet: Vector3 = pl.global_position + Vector3(0, 0.15, 0) if pl else c
	var m: Node3D = boss.get("magnet")
	match st:
		"slam":
			var w: Node3D = boss.get("warn")
			return [w.global_position + Vector3(0, 0.2, 0), m.global_position] if w and w.visible else [m.global_position]
		"spray": return [c, c.lerp(feet + Vector3(0, 0.75, 0), 0.35)]       # the cab, and the aim lines on their way in
		"sweep_wind": return [m.global_position, c.lerp(m.global_position, 0.5)]
		"quake_wind":
			var base := boss.global_position + Vector3(0, 1.2, 0)
			var edge := boss.global_position + (feet - boss.global_position).normalized() * 3.5     # the warn ring's near edge
			return [base, Vector3(edge.x, boss.global_position.y + 0.2, edge.z)]
		"deck": return [feet, c]
	return [c]

## the crane itself reads if its cab, its magnet or its mast top does (a thin pole across one point doesn't hide it)
func _body_points() -> Array:
	var m: Node3D = boss.get("magnet")
	return [boss.center(), m.global_position if m else boss.center(), boss.global_position + Vector3(0, 4.5, 0)]

func vis_any(pts: Array) -> String:
	var first := ""
	for p in pts:
		var w := vis(p)
		if w == "ok": return w
		if first == "": first = w
	return first

func _shake() -> float:
	if rig == null and cam:
		var n: Node = cam
		while n and not ("shake" in n): n = n.get_parent()
		rig = n
	return float(rig.get("shake")) if rig else 0.0

func _physics_process(dt: float) -> void:
	t += dt
	_pend(false)
	if boss == null or not is_instance_valid(boss): _find_boss(); return
	cam = get_viewport().get_camera_3d()
	var st := String(boss.get("state"))
	if st in ["off", "intro"] or bool(boss.get("dead")) and st != "dying": _close_atk(); last_state = st; return
	fight_ticks += 1
	if fight_ticks % 300 == 1 and cam and Game.player:
		f.store_line("# vp %s vesk_sp %s fov %.1f" % [str(get_viewport().get_visible_rect().size), str(screen(Game.player.global_position + Vector3(0, 0.9, 0))), cam.fov])
	var pl: Node3D = Game.player
	# framing by arena cell
	var cv := vis_any(_body_points())
	if pl:
		var key := "%d,%d" % [int(floor(pl.global_position.x / 4.0)), int(floor(pl.global_position.z / 4.0))]
		if not frame.has(key): frame[key] = [0, 0]
		frame[key][0] += 1
		if cv == "ok": frame[key][1] += 1
		else: frame_why[cv.get_slice(":", 0) if not cv.begins_with("scenery") else cv] = frame_why.get(cv.get_slice(":", 0) if not cv.begins_with("scenery") else cv, 0) + 1
	# phases
	var ph := ""
	if st == "rip": ph = "rip"
	elif st == "overtime": ph = "overtime"
	elif st == "dying": ph = "dying"
	elif st == "stunned": ph = "stunned"
	elif st == "jib_stuck": ph = "jib_stuck"
	if ph != "":
		if not phases.has(ph): phases[ph] = [0, 0, {}]
		phases[ph][0] += 1
		if cv == "ok": phases[ph][1] += 1
		else: phases[ph][2][cv] = phases[ph][2].get(cv, 0) + 1
	# tells
	if st != last_state:
		_close_atk()
		if tell_states.has(st): cur = {"name": st, "t0": t, "n": 0, "ok": 0, "why": {}, "last": [], "shake": 0.0, "hurt0": hurt_n, "cover": 0}
	last_state = st
	if not cur.is_empty():
		var w := vis_any(_tell_points(st))
		if dbg and st == "slam" and w != "ok" and cam:
			var wr: Node3D = boss.get("warn")
			var sp := screen(wr.global_position)
			f.store_line("D slam %.2f %s ring %s vesk %s sp %s behind %s pitch %.2f" % [t, w, str(wr.global_position.snapped(Vector3.ONE * 0.1)), str(pl.global_position.snapped(Vector3.ONE * 0.1)), str(sp.snapped(Vector2.ONE * 0.01)), str(cam.is_position_behind(wr.global_position)), cam.global_rotation.x])
		cur.n += 1
		if w == "ok":
			cur.ok += 1; cur.run = int(cur.get("run", 0)) + 1; cur.best = maxi(int(cur.get("best", 0)), cur.run)
		else:
			cur.run = 0; cur.why[w] = cur.why.get(w, 0) + 1
		# warned: the HUD's off-screen arrow points at the crane (boss439.winding while it's out of the 16:9 frame)
		if w != "ok" and preload("res://scripts/level/boss439/boss439.gd").winding(boss) and screen(boss.global_position + Vector3(0, 1, 0)).x < 0.0 or w != "ok" and preload("res://scripts/level/boss439/boss439.gd").winding(boss) and not _in_frame(boss.global_position + Vector3(0, 1, 0)):
			cur.warn = int(cur.get("warn", 0)) + 1
		cur.last.append([t, w]); while cur.last.size() > 0 and t - cur.last[0][0] > 0.3: cur.last.pop_front()
		cur.shake = maxf(cur.shake, _shake())
		if st == "spray" and pl and _covered(pl.global_position + Vector3(0, 0.9, 0)): cur.cover += 1
		if st in ["slam", "spray", "sweep_wind", "quake_wind"]: _card_tick(st)
		# together: an add fusing/aiming at Vesk, or a shot flying, while the boss tell is up
		var add_w := ""
		for b in get_tree().get_nodes_in_group("bots"):
			if b == boss or b.get("dead") or not (b is Node3D): continue
			var s2 = b.get("state")
			if s2 is String and s2 in ["fuse"] or b.get("aiming") == true:
				var aw := vis((b as Node3D).global_position + Vector3(0, 0.5, 0))
				add_w = aw if add_w == "" or aw != "ok" else add_w
		if add_w != "":
			together[0] += 1
			if w == "ok": together[1] += 1
			if add_w == "ok": together[2] += 1
			if w != "ok" or add_w != "ok": tog_why["boss:" + w.get_slice(":", 0) + " add:" + add_w.get_slice(":", 0)] = tog_why.get("boss:" + w.get_slice(":", 0) + " add:" + add_w.get_slice(":", 0), 0) + 1

## Vesk's chest seen from the rivet port: behind scenery?
func _covered(chest: Vector3) -> bool:
	var from: Vector3 = boss.center()
	var space := boss.get_world_3d().direct_space_state
	var ex: Array[RID] = []
	for i in 5:
		var q := PhysicsRayQueryParameters3D.create(from, chest); q.collision_mask = 1; q.exclude = ex
		var h := space.intersect_ray(q)
		if h.is_empty(): return false
		var co: Object = h.collider
		if co == Game.player or co is Node and (boss.is_ancestor_of(co) or co == boss or ((co as Node).has_meta("owner") and (co as Node).get_meta("owner") == boss)): ex.append(h.rid); continue
		return (h.position - chest).length() > 0.5
	return false

## tip cards (the HUD's right-hand toast column, 1280x720 layout: x 840..1262, y from 146) with a crane tell up
func _card_tick(st: String) -> void:
	var hud: Node = Game.hud
	if hud == null or not ("toast_box" in hud): return
	var tb: Control = hud.get("toast_box")
	if tb == null or tb.get_child_count() == 0: return
	var h := 0.0
	for c in tb.get_children(): if c is Control and (c as Control).modulate.a > 0.3: h += (c as Control).custom_minimum_size.y + 10.0
	if h <= 0.0: return
	cards[0] += 1
	var pts: Array = [boss.center()]
	var m: Node3D = boss.get("magnet")
	if m: pts.append(m.global_position)
	var under := false
	for p in pts:
		var sp := screen(p)
		if sp.x > (840.0 - 36.0) / 1280.0 and sp.x < (1262.0 + 36.0) / 1280.0 and sp.y > (146.0 - 36.0) / 720.0 and sp.y < (146.0 + h + 36.0) / 720.0: under = true
	if under:
		cards[1] += 1
		if tb.modulate.a < 0.5: cards[2] += 1
	# the same in this window's own projection (what boss449 judges by; the 16:9 maths above is the PC screen)
	var r := tb.get_global_rect().grow(36.0)
	var under_real := false
	for p in pts:
		if not cam.is_position_behind(p) and r.has_point(cam.unproject_position(p)): under_real = true
	if under_real:
		cards[3] += 1
		if tb.modulate.a < 0.5: cards[4] += 1

func _pend(all: bool) -> void:
	while pend.size() > 0 and (all or t >= float(pend[0].end)):
		var p: Dictionary = pend.pop_front()
		f.store_line("AHURT %s t %.1f seen %s warned %s cover %.2f hurt %d" % [p.name, p.t0, str(p.seen), str(p.warned), p.cover, hurt_n - int(p.h0)])

func _close_atk() -> void:
	if cur.is_empty(): return
	var last_ok: bool = cur.last.size() > 0 and cur.last.all(func(x): return x[1] == "ok")
	var last_why := "ok"
	if not last_ok:
		for x in cur.last:
			if x[1] != "ok": last_why = x[1]; break
	var share := float(cur.ok) / maxf(1.0, float(cur.n))
	var hz := float(Engine.physics_ticks_per_second)
	var seen: bool = int(cur.get("best", 0)) >= mini(int(0.3 * hz), int(cur.n * 0.5)) and int(cur.get("best", 0)) > 0
	var why := ""
	for k in cur.why: why += " %s:%d" % [k, cur.why[k]]
	var warned: bool = not seen and int(cur.get("warn", 0)) >= mini(int(0.3 * hz), maxi(1, int(cur.n * 0.5)))
	# hurt: Vesk hurt during the tell or the 0.7 s after (the volley's flight); cover: share of the tell his chest was
	# behind scenery from the rivet port (the rivets would hit that first)
	var hurt := hurt_n - int(cur.get("hurt0", hurt_n))
	pend.append({"name": cur.name, "t0": cur.t0, "end": t + 0.8, "h0": int(cur.get("hurt0", hurt_n)), "seen": seen, "warned": warned, "cover": float(cur.get("cover", 0)) / maxf(1.0, float(cur.n))})
	f.store_line("ATK %s t %.1f len %.2f read %.2f seen %s warned %s last %s shake %.2f hurt %d cover %.2f%s" % [cur.name, cur.t0, cur.n / hz, share, str(seen), str(warned), last_why, cur.shake, hurt, float(cur.get("cover", 0)) / maxf(1.0, float(cur.n)), why])
	if not atk_sum.has(cur.name): atk_sum[cur.name] = [0, 0.0, 0, {}, 0]
	var a: Array = atk_sum[cur.name]
	a[0] += 1; a[1] += share
	if seen: a[4] += 1
	if a.size() < 6: a.append(0)
	if warned: a[5] = int(a[5]) + 1
	if last_ok: a[2] += 1
	else: a[3][last_why] = a[3].get(last_why, 0) + 1
	cur = {}

var summed := false
func _exit_tree() -> void:
	if f == null or summed: return
	summed = true
	_close_atk()
	_pend(true)
	for k in atk_sum:
		var a: Array = atk_sum[k]
		var why := ""
		for w in a[3]: why += " %s:%d" % [w, a[3][w]]
		f.store_line("SUM atk %s n %d read %.2f seen %d warned %d last_ok %d%s" % [k, a[0], a[1] / maxf(1, a[0]), a[4], int(a[5]) if a.size() > 5 else 0, a[2], why])
	for k in phases:
		var why := ""
		for w in phases[k][2]: why += " %s:%d" % [w, phases[k][2][w]]
		f.store_line("SUM phase %s ticks %d read %.2f%s" % [k, phases[k][0], phases[k][1] / maxf(1.0, phases[k][0]), why])
	var tot := 0; var ok := 0
	var worst := []
	for k in frame:
		tot += frame[k][0]; ok += frame[k][1]
		if frame[k][0] >= 30: worst.append([float(frame[k][1]) / frame[k][0], k, frame[k][0]])
	worst.sort()
	f.store_line("SUM frame ticks %d read %.3f" % [tot, ok / maxf(1.0, tot)])
	for i in mini(6, worst.size()): f.store_line("SUM frame_cell %s ticks %d read %.2f" % [worst[i][1], worst[i][2], worst[i][0]])
	var fw := frame_why.keys(); fw.sort_custom(func(a, b): return frame_why[a] > frame_why[b])
	for i in mini(8, fw.size()): f.store_line("SUM frame_why %s %d" % [fw[i], frame_why[fw[i]]])
	f.store_line("SUM together ticks %d boss_ok %d add_ok %d" % together)
	f.store_line("SUM cards tell_ticks_with_cards %d crane_under %d dimmed %d window_under %d window_dimmed %d" % cards)
	for k in tog_why: f.store_line("SUM together_why %s %d" % [k, tog_why[k]])
	f.flush()
