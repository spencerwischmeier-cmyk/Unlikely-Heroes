extends Node
## f760 logger (`--f760-log=<file>`): was each hit in the Crew Chief fight a fair one? Run it with a Chief fight:
##   --no-title --save=x --enemy-test=zone --story-from=mast_pylon --et-bot [--et-weak] --no-cutscenes --et-secs=300
##   HIT    t src wall lat over born drift seen    every hit on Vesk. src: charge / bump / blast / shot:<who> / hazard.
##          wall  every line from the attacker's middle to Vesk's body is stopped by something solid
##          lat   (charge) how far Vesk's middle was from the middle of the lane that was drawn; over: how far past its end
##          born  (shot) the rivet left from the far side of something solid
##          seen  share of the wind-up in which the attacker, its shot or its lane could be read (or the HUD's "!" pointed at it)
##   LANE   t drift len ran                         each charge: how far the Chief stood from the drawn start when he set off,
##                                                  how far the lane said he'd go, how far he went
##   BORN   t who                                   a rivet that left from the far side of something solid (hit or not)
##   VIEW   t secs                                  the lens had no clear look at Vesk for this long at a stretch (over 0.3 s)
##   CVIEW  t secs                                  the same for the Chief, with what he was doing
##   SUM    counts
const T259L := preload("res://scripts/level/tell259/tell259_log.gd")
const F := preload("res://scripts/level/f760/f760.gd")
var f: FileAccess
var t := 0.0
var chief: Node3D = null
var n := {}
var shots := {}        # shot node id -> { who, born, at, t0, read, n }
var read := {}         # bot id -> [frames of the wind-up it could be read, frames of it, t it last wound up]
var brain := ""
var lane_at := Vector3.ZERO
var lane_dir := Vector3.FORWARD
var lane_len := 0.0
var from_at := Vector3.ZERO
var lost := 0.0
var off := 0.0
var drive := OS.get_cmdline_user_args().has("--f760-charges")     # he charges every time, and never falls
var started := {}
var why := {}
var by_what := {}
var c_lost := 0.0
var c_by := {}
var c_brain := ""
const SPELL := 0.3              # s
var blocker := ""
var last_v := Vector3.ZERO
var went := false
var gap_t := -9.0

static func out() -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--f760-log="): return a.substr(11)
	return ""

func _ready() -> void:
	process_physics_priority = 300
	f = FileAccess.open(out(), FileAccess.WRITE)
	Game.player_hit_from.connect(_on_hit)

func _w(s: String) -> void:
	if f: f.store_line(s); f.flush()

func _count(k: String) -> void:
	n[k] = int(n.get(k, 0)) + 1

func _exit_tree() -> void:
	_w("SUM " + JSON.stringify(n))

func _chief() -> Node3D:
	for b in get_tree().get_nodes_in_group("bots"):
		if T259L.kind_of(b) == "chief" and not b.get("dead"): return b
	return null

## could the player read this point: on a 16:9 screen with nothing solid in front (what chief423 hid doesn't count)
func _reads(p: Vector3) -> bool:
	var c := get_viewport().get_camera_3d()
	if c == null: return false
	var l := c.global_transform.affine_inverse() * p
	if l.z > -0.05: return false
	var ty := tan(deg_to_rad(c.fov * 0.5))
	if absf(l.x / -l.z) > ty * 16.0 / 9.0 or absf(l.y / -l.z) > ty: return false
	return _clear(c.global_position, p, 0.6)

func _clear(a: Vector3, p: Vector3, slack: float) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, p, 1)
	var ex: Array[RID] = [Game.player.get_rid()]
	for k in 8:
		q.exclude = ex
		var h := get_viewport().world_3d.direct_space_state.intersect_ray(q)
		if h.is_empty() or (h.position as Vector3).distance_to(p) < slack: return true
		# (a railing or the open fence above it: posts and bars, the eye goes through)
		var open := F.open_fence(h.collider)
		if not open and not preload("res://scripts/level/chief423/chief423.gd").hidden(h.rid) and not _gone92(h.rid):
			var u423 = preload("res://scripts/level/chief423/chief423.gd").inst
			var why := "" if u423 == null else " unit" if u423.units.has(h.rid) else " no unit"
			blocker = "%s<%s%s y%.1f" % [h.collider.name, h.collider.get_parent().name, why, h.position.y]
			return false
		ex.append(h.rid)
	return false

## cam92 has this small prop hidden right now
func _gone92(rid: RID) -> bool:
	var c := get_viewport().get_camera_3d()
	var rig: Node = c
	while rig != null and not ("_c92" in rig): rig = rig.get_parent()
	var c92 = rig.get("_c92") if rig else null
	return c92 != null and c92._ent.has(rid) and c92._ent[rid].ms.size() > 0 and float(c92._ent[rid].k) > 0.4

## something solid (not the open fence, not what chief423 has hidden) between the lens and p
func _shut(p: Vector3, slack: float) -> bool:
	return not _clear(get_viewport().get_camera_3d().global_position, p, slack)

func _physics_process(dt: float) -> void:
	t += dt
	if chief == null or not is_instance_valid(chief) or chief.get("dead"):
		if chief != null: _w("DOWN %.2f" % t)
		chief = _chief(); brain = ""
		if chief == null: return
		_w("CHIEF %.2f" % t)
	var br := String(chief.get("brain"))
	if br != brain:
		if brain == "charge" and went:
			went = false; _count("charges")
			var d := from_at - lane_at; d.y = 0.0
			if d.length() > 0.5: _w("BESIDE %.2f %.2f m" % [t, d.length()])
			var r := chief.global_position - lane_at
			_w("LANE %.2f drift %.2f lane %.1f ran %.1f lat %.2f -> %s" % [t, d.length(), lane_len, r.dot(lane_dir), absf(r.dot(Vector3(-lane_dir.z, 0, lane_dir.x))), br])
			if d.length() > 0.5: _count("lane_drift")
		if br == "rev":
			var ln: Node3D = chief.get("lane")
			lane_dir = chief.get("charge_dir"); lane_at = chief.global_position
			lane_len = ln.global_basis.z.length() * (ln.get("mesh") as BoxMesh).size.z if ln else 0.0
		elif br == "charge":
			from_at = chief.global_position; went = true
			var ln: Node3D = chief.get("lane")       # where it is drawn now
			lane_len = ln.global_basis.z.length() * (ln.get("mesh") as BoxMesh).size.z
			lane_at = ln.global_position - lane_dir * lane_len * 0.5
		brain = br
	if br == "rev":
		var hv := Vector3(chief.velocity.x, 0, chief.velocity.z)
		if hv.length() > last_v.length() + 1.5: _w("PUSH %.2f in the rev, speed %.1f, stun %.2f, vesk %.1f m, melee %.2f" % [t, hv.length(), float(chief.stun), chief.global_position.distance_to(Game.player.global_position), float(Game.player.melee_t)])
		last_v = hv
		var d := chief.global_position - lane_at; d.y = 0.0
		if d.length() > off + 0.25:
			off = d.length()
			var cs := []
			for i in chief.get_slide_collision_count(): cs.append(str(chief.get_slide_collision(i).get_collider()).left(40) + str(chief.get_slide_collision(i).get_normal().snapped(Vector3.ONE * 0.1)))
			_w("OFF %.2f by %.2f vesk %.2f m left %.2f at %s vel %s hit %s" % [t, off, Vector2(chief.global_position.x - Game.player.global_position.x, chief.global_position.z - Game.player.global_position.z).length(), float(chief.brain_t), str(chief.global_position.snapped(Vector3.ONE * 0.01)), str(chief.velocity.snapped(Vector3.ONE * 0.1)), ",".join(cs)])
	else: off = 0.0
	if drive:
		if chief.hp < 22.0: chief.hp = 30.0
		if br == "roam" and float(chief.brain_t) < 0.6 and chief.is_on_floor() and not chief.x495.no_room(): chief._start_rev()
	for b in get_tree().get_nodes_in_group("bots"):
		if b.get("dead") or not (b is Node3D): continue
		var ph := T259L.phase_of(b)
		var id: int = b.get_instance_id()
		var r: Array = read.get(id, [0, 0, -9.0])
		if ph != "":
			if t - float(r[2]) > 0.4: r = [0, 0, t]; started[id] = [t, T259L.kind_of(b), ph]
			r[2] = t; r[1] += 1
			var ok: bool = _reads(F.mid(b)) or Game.hud._winding_up(b) and not _on_screen(b)
			if not ok and ph == "rev": ok = _reads(Game.player.global_position + Vector3(0, 0.05, 0))
			r[0] += int(ok)
			if not ok: why[id] = "%s %s" % ["on screen" if _on_screen(b) else "off screen, no !", blocker]
			read[id] = r
		elif started.has(id) and t - float(r[2]) > 0.4:
			var st: Array = started[id]; started.erase(id)
			var told := float(r[0]) / maxf(r[1], 1)
			_count("tells"); _count("tells_untold" if told < 0.3 else "tells_told")
			if told < 0.5: _w("TELL %.2f %s %s told %.2f of %.2f s: %s" % [st[0], st[1], st[2], told, r[1] * dt, why.get(id, "")])
	var live := {}
	for s in Game.combat.shots:
		var nd = s.get("node")
		if not is_instance_valid(nd): continue
		var id: int = (nd as Node).get_instance_id()
		live[id] = true
		if not shots.has(id):
			var p0: Vector3 = (nd as Node3D).global_position - (s.vel as Vector3) * dt
			var who: Node3D = null; var bd := 3.5
			for b in get_tree().get_nodes_in_group("bots"):
				if not (b is Node3D) or b.get("dead"): continue
				var d: float = F.mid(b).distance_to(p0)
				if d < bd: bd = d; who = b
			var born := who != null and F.behind(who, p0)
			shots[id] = { who = T259L.kind_of(who) if who else "?", id = who.get_instance_id() if who else 0, born = born, read = 0, n = 0 }
			_count("shots")
			if born: _count("born"); _w("BORN %.2f %s" % [t, shots[id].who])
		shots[id].at = (nd as Node3D).global_position
		shots[id].n += 1; shots[id].read += int(_reads(shots[id].at))
	for id in shots.keys(): if not live.has(id) and t - float(shots[id].get("gone", t)) > 0.3: shots.erase(id)
	for id in shots: if not live.has(id) and not shots[id].has("gone"): shots[id].gone = t
	var c := get_viewport().get_camera_3d()
	if c:
		_count("view_n")
		if br != "intro" and _shut(chief.center(), 1.0):
			_count("chief_blocked"); c_lost += dt; c_by[blocker] = int(c_by.get(blocker, 0)) + 1
			c_brain = br
		else:
			_count("chief_open")
			if c_lost > SPELL: _w("CVIEW %.2f %.2f %s lens %s chief %s %s vesk %s" % [t, c_lost, JSON.stringify(c_by), str(c.global_position.snapped(Vector3.ONE * 0.1)), str(chief.global_position.snapped(Vector3.ONE * 0.1)), c_brain, str(Game.player.global_position.snapped(Vector3.ONE * 0.1))])
			c_lost = 0.0; c_by = {}
		var low := _clear(c.global_position, Game.player.global_position + Vector3(0, 1.0, 0), 0.3); var first := blocker
		if low or _clear(c.global_position, Game.player.global_position + Vector3(0, 1.5, 0), 0.3):
			if lost > SPELL: _w("VIEW %.2f %.2f %s lens %s vesk %s" % [t, lost, JSON.stringify(by_what), str(c.global_position.snapped(Vector3.ONE * 0.1)), str(Game.player.global_position.snapped(Vector3.ONE * 0.1))]); _count("view_lost")
			lost = 0.0; by_what = {}
		else:
			var k := "%s | %s" % [first.get_slice(" y", 0), blocker.get_slice(" y", 0)]      # (his middle | his head)
			lost += dt; by_what[k] = int(by_what.get(k, 0)) + 1; _count("view_blocked")

func _on_screen(b: Node3D) -> bool:
	var c := get_viewport().get_camera_3d()
	var l := c.global_transform.affine_inverse() * F.mid(b)
	var ty := tan(deg_to_rad(c.fov * 0.5))
	return l.z < -0.05 and absf(l.x / -l.z) < ty * 16.0 / 9.0 and absf(l.y / -l.z) < ty

func _on_hit(from: Vector3) -> void:
	if chief == null: return
	var by := ""
	for fr in get_stack():
		var s := String(fr.source).get_file()
		if s not in ["f760_log.gd", "combat.gd", "game.gd"]: by = "%s:%d" % [s, fr.line]; break
	var pp: Vector3 = Game.player.global_position
	var src := "hazard"; var who: Node3D = null; var extra := ""
	if by == "":
		src = "shot"; var bd := 1.6
		for id in shots:
			var d := (shots[id].at as Vector3).distance_to(pp + Vector3(0, 0.9, 0))
			if d < bd:
				bd = d; src = "shot:" + String(shots[id].who); who = instance_from_id(int(shots[id].id)) as Node3D if is_instance_id_valid(int(shots[id].id)) else null
				extra = " born %d shot_read %.2f wall %d" % [int(shots[id].born), float(shots[id].read) / maxf(shots[id].n, 1), int(F.walled(shots[id].at))]
	else:
		var bd := 3.0
		for b in get_tree().get_nodes_in_group("bots"):
			if not (b is Node3D): continue
			var d: float = (b as Node3D).global_position.distance_to(from)
			if d < bd: bd = d; who = b
		if by.begins_with("enemy_chief"):
			src = "charge"; who = chief
			var r := pp - lane_at; r.y = 0.0
			extra = " lat %.2f over %.2f dy %.2f" % [absf(r.dot(Vector3(-lane_dir.z, 0, lane_dir.x))), r.dot(lane_dir) - lane_len, pp.y - chief.global_position.y]
		elif by.begins_with("enemy_roller"): src = "blast"
		elif by.begins_with("enemy_crew"): src = "bump"
		if src in ["charge", "blast", "bump"] and who: extra += " wall %d" % int(F.walled(F.mid(who)))
	var rd := -1.0
	if who and read.has(who.get_instance_id()): rd = float(read[who.get_instance_id()][0]) / maxf(read[who.get_instance_id()][1], 1)
	_count(src)
	if extra.contains("wall 1"): _count(src + "_wall")
	if src != "hazard" and rd >= 0.0 and rd < 0.3: _count(src + "_unread")
	_w("HIT %.2f %s%s seen %.2f by %s gap %.2f lost %.2f vesk %s" % [t, src, extra, rd, by, t - gap_t, lost, str(pp.snapped(Vector3.ONE * 0.1))])
	gap_t = t
