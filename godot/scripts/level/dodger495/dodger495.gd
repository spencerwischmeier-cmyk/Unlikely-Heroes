extends Node
## dodger495 (`--no-dodger495` = off): Dodger as company between fights, on top of dodger_life.gd / dodger119 / dodger199.
## Measured first (dodger495_log.gd): in calm play he never left Vesk's shoulder, and most of what Vesk does there (double
## jumps, swings, rails, bounce pads) got no answer. Report: manager/dodger495/.
##   ANSWERS  his jets kick with every double jump and dash; a roll now and then with a double jump, on a rail and off a
##            swing; a roll on a bounce pad; a cheer when a chain of swings is landed; a hop when Vesk sets off after a rest.
##   WING     on a swing or a rail he flies out wide beside Vesk instead of trailing at his shoulder.
##   WALKS    every 9-15 s of running he does one of: SCOUT (darts ahead along the way, nose to the objective, then looks
##            back at Vesk), LOOKOUT (rises and sweeps a look round), SIGHT (leans out to something near the way).
##   FRAME    his spot comes down when a jump or a climb would put it over the top of the picture.
##   SORTIE   Vesk standing: he flies out to something near that Vesk is looking toward, looks it over and comes back. A
##            find the player has already had on screen (find442) and not picked up comes first, and he points at it.
##   CAUGHT   caught on a wall when Vesk respawned, he stayed there, up to 79 m behind for a second or more (dodger_life.gd
##            measured "too far" to the old path, not to Vesk). Over 18 m from Vesk he now pops back at once.
## Calm only (CAUGHT aside): any fight, bot in reach, cutscene, hit or shot brings him straight back and he starts nothing. A spot is
## taken only if it is in the picture, off the aim line, clear of the lens and with a clear way from Vesk's head; it is
## checked again 5 times a second. The goal goes through dodger_life's own view, lens, face and wall rules (`out_off`).
## Never his eye colour; no lines; no nodes. Phones get the answers only.
const Device := preload("res://scripts/device.gd")
const Fix354 := preload("res://scripts/level/fix354/fix354.gd")
const Spots := preload("res://scripts/systems/landmark_banter.gd")
const FRAME := 0.8               # a spot must be inside this share of a 16:9 picture
const TOP := 0.68               # his spot stays under this share of the half height
const LAT := 1.05                # m he stays to the side of the aim line
static var ON: bool = not OS.get_cmdline_user_args().has("--no-dodger495")

var phone := Device.phone()
var d: Node
var life                         # dodger_life.gd (untyped: its `free` array)
var t := 0.0
var rng := RandomNumberGenerator.new()
# the trip he is on
var trip := ""
var trip_t := 0.0
var trip_len := 0.0
var look := Vector3.INF
var is_find := false
var pointed := false
var last_walk := ""
var _chk := 0.0
var _walk := 4.0                 # s of running until the next walk trip
var _idle_next := 0.0
var _find_next := 0.0
# Vesk's moves
var _flip := 0.0
var _dash := 0.0
var _swing := false
var _rail := false
var _rail_t := 0.0
var _chain := 0
var _air_ok := false
var _idle_was := 0.0
var _pad := false
var _rest := {}                  # answer -> t it may go again
var _tick := 0.0
var _at := Vector3.ZERO
var _fr                          # systems/fight_reward.gd
var stats := { djump = 0, pad = 0, rail = 0, swing = 0, chain = 0, setoff = 0, scout = 0, lookout = 0, sight = 0, sortie = 0, find = 0, cut = 0 }
var cuts := {}

func _ready() -> void:
	rng.randomize()

var cost := [0, 0]                # us, frames (the logger prints the mean)
func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_run(dt)
	cost[0] += Time.get_ticks_usec() - t0; cost[1] += 1

func _run(dt: float) -> void:
	t += dt
	if d == null or not is_instance_valid(d):
		d = Game.main.get_node_or_null("Dodger") if Game.main else null
		if d == null: return
	life = d.get("life")
	var pl: Node3D = Game.player
	if life == null or pl == null: return
	var ok := _calm(pl)
	if pl.global_position.distance_squared_to(_at) > 36.0 and trip != "": _end(true)      # a respawn or a teleport
	_at = pl.global_position
	_moves(pl, dt, ok)
	if phone: return
	if not ok:
		if trip != "": _end(true)
		_walk = maxf(_walk, 3.0); _idle_next = maxf(_idle_next, t + 3.0)
	elif trip == "": _choose(pl, dt)
	if trip != "": _fly(pl, dt)
	_frame_in(pl, dt, ok)
	life.out_k = move_toward(life.out_k, 1.0 if trip != "" else 0.0, dt * (2.2 if ok else 6.0))

## IN THE PICTURE: on a jump, a climb or a camera looking down, his spot over Vesk's shoulder was above the top of the frame (41%
## of calm air time). The spot is worked out against the lens and lowered by as much as it is over, down to Vesk's chest.
func _frame_in(pl: Node3D, dt: float, ok: bool) -> void:
	var want := 0.0
	var cam := get_viewport().get_camera_3d()
	if ok and cam != null and not _swing and not _rail:
		var g: Vector3 = pl.global_position + Vector3(0, 1.55 + lerpf(0.2, 0.45, life.reach), 0) + life._right() * life.side * lerpf(0.72, 1.3, life.reach)
		var inv := cam.global_transform.affine_inverse()
		var l := inv * g
		var ty := tan(deg_to_rad(cam.fov) * 0.5) * TOP
		if l.z < -1.0: want = maxf(l.y + l.z * ty, 0.0)
		# he swings up past it when Vesk stops rising: his body counts too, and stops climbing faster than Vesk
		var b: Vector3 = inv * (d.drone as Node3D).global_position
		var over := b.y + b.z * ty
		if b.z < -1.0 and over > 0.0:
			want += over * 0.8
			if d.vel.y > pl.velocity.y: d.vel.y = move_toward(d.vel.y, pl.velocity.y, 45.0 * dt)
		want = minf(want, 1.4)
	life.low = lerpf(life.low, want, 1.0 - exp(-(14.0 if want > life.low else 6.0) * dt))

## nothing going on that wants him at Vesk's side
func _calm(pl: Node3D) -> bool:
	if d.state != "follow" or d.zip_t > 0.0 or Game.input_locked or is_instance_valid(life._bot) or life.hide_t > 0.0: return false
	if life.act in ["flinch", "duck", "peek"] and life.act_t < 1.5: return false
	if float(pl.get("aim_hold")) > 0.0 or float(life.fight_k) > 0.05: return false
	if _fr == null or not is_instance_valid(_fr): _fr = Game.main.get_node_or_null("FightReward")
	return not (_fr != null and _fr.in_fight)

# ------------------------------------------------------------------ ANSWERS
func _can(k: String, rest: float) -> bool:
	if t < float(_rest.get(k, -1.0)) or (life.act_t < 0.7 and life.act != ""): return false
	_rest[k] = t + rest
	return true

func _moves(pl: Node3D, dt: float, ok: bool) -> void:
	var flip: float = pl.flip_t
	var dash: float = pl.dash_t
	var swing: bool = pl.swing_hook != null
	var rail: bool = pl.riding == true
	var pad := false
	if pl.velocity.y > 9.0 and not _pad and Game.level and Game.level.get("bouncers") is Array:      # (only on a fast way up)
		for b in Game.level.bouncers:
			if float(b.get("squash", 0.0)) > 0.9 and (b.pos as Vector3).distance_squared_to(pl.global_position) < 25.0: pad = true; break
	if ok:
		var dr: Node3D = d.drone
		if flip > _flip + 0.1:
			dr.jet_kick = maxf(dr.jet_kick, 1.0)
			if _can("djump", 7.0): stats.djump += 1; life.react("roll")
		if dash > _dash + 0.05: dr.jet_kick = maxf(dr.jet_kick, 0.9)
		if pad and not _pad:
			dr.jet_kick = maxf(dr.jet_kick, 1.2)
			if _can("pad", 5.0): stats.pad += 1; life.react("roll")
		if rail and _rail_t < 0.6 and _rail_t + dt >= 0.6 and _can("rail", 10.0): stats.rail += 1; life.react("roll")
		if _swing and not swing:
			dr.jet_kick = maxf(dr.jet_kick, 1.0)
			if _can("swing", 4.0): stats.swing += 1; life.react("roll")
		if pl.grounded and not rail and not swing and _chain > 0:
			if _chain >= 2 and _can("chain", 20.0): stats.chain += 1; life.react("cheer")
			_chain = 0
		if _idle_was > 6.0 and life.idle_t == 0.0 and Vector2(pl.velocity.x, pl.velocity.z).length() > 1.0 and _can("setoff", 15.0):
			stats.setoff += 1; life.react("hop")
	if swing and not _swing: _chain += 1
	elif not ok and pl.grounded: _chain = 0
	_rail_t = _rail_t + dt if rail else 0.0
	_flip = flip; _dash = dash; _swing = swing; _rail = rail; _pad = pad or (_pad and pl.velocity.y > 9.0); _idle_was = life.idle_t

# ------------------------------------------------------------------ choosing a trip
func _choose(pl: Node3D, dt: float) -> void:
	if _swing or _rail:
		if _room() > 1.8: _begin("wing", 99.0, Vector3.INF)
		return
	var hs := Vector2(pl.velocity.x, pl.velocity.z).length()
	if hs > 3.0 and pl.grounded: _walk -= dt
	_tick -= dt
	if _tick > 0.0: return
	_tick = 0.2
	if Snd.talking(): return                                  # he stays by while someone speaks
	if _walk <= 0.0 and hs > 3.0 and pl.grounded:
		var order := ["scout", "lookout", "sight"]
		order.erase(last_walk)
		if rng.randf() < 0.5: order.reverse()
		if last_walk != "": order.append(last_walk)
		for k in order:
			if _walk_trip(k, pl): last_walk = k; _walk = rng.randf_range(9.0, 15.0); return
		_walk = 2.0
	elif life.idle_t > 4.0 and t > _idle_next: _sortie(pl)

func _walk_trip(k: String, pl: Node3D) -> bool:
	var me: Vector3 = pl.global_position
	var hv := Vector3(pl.velocity.x, 0, pl.velocity.z).normalized()
	match k:
		"scout":
			if hv.dot(_fwd()) < 0.6: return false
			var ob: Vector3 = life._objective()
			var to := (ob - me) if ob != Vector3.INF else Vector3.ZERO; to.y = 0.0
			look = ob if to.length() > 14.0 and to.normalized().dot(hv) > 0.3 else me + hv * 25.0 + Vector3(0, 1.5, 0)
			if not _spot_ok(_spot(pl, k)): return false
			stats.scout += 1; _begin(k, 2.8, look)
		"lookout":
			look = me + hv * 14.0
			if life.free[2] < 1.6 or not _spot_ok(_spot(pl, k)): return false
			stats.lookout += 1; _begin(k, 2.8, look)
		"sight":
			look = _pick(pl, 16.0, 0.2)
			if look == Vector3.INF or not _spot_ok(_spot(pl, k)): return false
			stats.sight += 1; _begin(k, 2.2, look); life.react("curious")
	return true

func _sortie(pl: Node3D) -> void:
	_idle_next = t + 1.5
	is_find = false
	if t > _find_next:
		look = _seen_find(pl.global_position)
		is_find = look != Vector3.INF and _spot_ok(_spot(pl, "sortie"))
	if not is_find:
		look = _pick(pl, 20.0, 0.0)
		if look == Vector3.INF or not _spot_ok(_spot(pl, "sortie")): return
	else: _find_next = t + 40.0; stats.find += 1
	stats.sortie += 1; pointed = false
	_begin("sortie", rng.randf_range(3.4, 4.6), look)
	_idle_next = t + trip_len + rng.randf_range(5.0, 9.0)

func _begin(k: String, secs: float, at: Vector3) -> void:
	trip = k; trip_t = 0.0; trip_len = secs; look = at; _chk = 0.2
	(d.drone as Node3D).set("jet_kick", maxf(float(d.drone.jet_kick), 0.8))

func _end(cut := false) -> void:
	if cut: stats.cut += 1; cuts[trip] = int(cuts.get(trip, 0)) + 1
	trip = ""

# ------------------------------------------------------------------ on the way
func _fly(pl: Node3D, dt: float) -> void:
	trip_t += dt
	var g := _spot(pl, trip)
	life.out_off = g - preload("res://scripts/level/jitter263/jitter263.gd").drawn(pl) - Vector3(0, 1.55, 0)     # (from his head, so a respawn mid-trip leaves nothing behind)
	if trip == "wing":
		if not _swing and not _rail or _room() < 1.4: _end()
		return
	var head: Vector3 = pl.global_position + Vector3(0, 1.55, 0)
	# walks end if Vesk stops, sorties when he sets off
	var hs := Vector2(pl.velocity.x, pl.velocity.z).length()
	if trip_t > trip_len or (trip == "sortie" and hs > 0.6) or (trip != "sortie" and hs < 1.0) or pl.velocity.y < -10.0 or _swing or _rail: _end(); return
	_chk -= dt
	if _chk <= 0.0:
		_chk = 0.2
		if not _spot_ok(g): _end(true); return
	var at := look
	match trip:
		"scout": if trip_t > trip_len * 0.6: at = head             # "coming?"
		"lookout":
			var f := _fwd().rotated(Vector3.UP, sin((trip_t / trip_len - 0.1) * TAU) * 1.1)
			at = pl.global_position + f * 14.0 + Vector3(0, 1.0, 0)
		"sortie":
			if trip_t > trip_len - 0.7: at = head                   # looks back before he comes home
			elif not pointed and trip_t > 0.9:
				pointed = true; life.react("point" if is_find else "curious")
	life.poi = at; life.poi_on = true; life.hold_t = 0.3; life._poi_t = maxf(life._poi_t, 1.0)

func _fwd() -> Vector3:
	var r: Vector3 = life._right()
	return Vector3(r.z, 0, -r.x)

func _room() -> float: return life.free[0] if life.side > 0.0 else life.free[1]

## where a trip takes him this frame
func _spot(pl: Node3D, k: String) -> Vector3:
	var head := preload("res://scripts/level/jitter263/jitter263.gd").drawn(pl) + Vector3(0, 1.55, 0)
	var right: Vector3 = life._right()
	var fwd := Vector3(right.z, 0, -right.x)
	var s: float = life.side
	var rel := Vector3.ZERO
	match k:
		"wing": return head + right * s * minf(_room() - 0.5, 1.7) + fwd * 0.5 + Vector3(0, 0.35 + sin(t * 2.3) * 0.15, 0)
		"lookout": return head + right * s * LAT + fwd * 1.8 + Vector3(0, 0.8, 0)
		"scout": rel = Vector3(pl.velocity.x, 0, pl.velocity.z).normalized() * 2.6 + Vector3(0, 0.3, 0)
		_:
			rel = look - head
			var up := clampf(rel.y, -0.5, 0.8); rel.y = 0.0
			var reach_ := 1.6 if k == "sight" else 2.9
			rel = rel.normalized() * clampf(rel.length() - 1.3, 0.9, reach_) + Vector3(0, up, 0)
	# always on his own side of the aim line
	var lat := rel.dot(right) * s
	if lat < LAT: rel += right * s * (LAT - lat)
	return head + rel

## in the picture (16:9), not at the lens, a clear way there from Vesk's head, and not in scenery without a collider
func _spot_ok(g: Vector3) -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return false
	var l := cam.global_transform.affine_inverse() * g
	if l.z > -1.9: return false
	var ty := tan(deg_to_rad(cam.fov) * 0.5)
	if absf(l.x / -l.z) > ty * 16.0 / 9.0 * FRAME or absf(l.y / -l.z) > ty * FRAME: return false
	var head: Vector3 = Game.player.global_position + Vector3(0, 1.55, 0)
	life._rq.from = head; life._rq.to = g
	if not life._space().intersect_ray(life._rq).is_empty(): return false
	life._sq.transform = Transform3D(Basis(), g); life._sq.motion = Vector3.ZERO
	if not life._space().intersect_shape(life._sq, 1).is_empty(): return false
	return not (Fix354.on() and Fix354._ready_map() and Fix354._taken(Fix354.F.me, g))

# ------------------------------------------------------------------ what is worth a look
## the thing near Vesk closest to the middle of the player's view (nearer is better too); `ahead`: at least this far in front
func _pick(pl: Node3D, r: float, ahead: float) -> Vector3:
	var me: Vector3 = pl.global_position
	var c: Array[Vector3] = []
	var n119: Node = Game.level.get_node_or_null("Dodger119") if Game.level else null
	if n119:
		n119._gather(me)
		for n in n119._cands: c.append((n as Node3D).global_position + Vector3(0, 1.0, 0))
	var gz: Node = Game.main.get_node_or_null("Gizmart")
	if gz and gz.get("kiosks") is Array:
		for kk in gz.kiosks:
			if kk is Dictionary and is_instance_valid(kk.get("node")): c.append((kk.node as Node3D).global_position + Vector3(0, 1.2, 0))
	for s in Spots.SPOTS.values(): c.append((s[0] as Vector3) + Vector3(0, 2.0, 0))
	var f := _fwd()
	var best := Vector3.INF; var bs := INF
	for p in c:
		var to := p - me; to.y = 0.0
		var dd := to.length()
		if dd < 2.0 or dd > r: continue
		var dot := to.dot(f) / dd
		if dot < ahead: continue
		var sc := dd * 0.1 + (1.0 - dot) * 2.0 + rng.randf() * 1.2      # (a little luck, so it is not the same thing every time)
		if p.distance_squared_to(look) < 4.0: sc += 2.0
		if sc < bs: bs = sc; best = p
	return best

## the nearest find the player has already had on screen and has not picked up
func _seen_find(me: Vector3) -> Vector3:
	var f4: Node = Game.level.get_node_or_null("Find442") if Game.level else null
	if f4 == null or f4.col == null or not is_instance_valid(f4.col): return Vector3.INF
	var best := Vector3.INF; var bd := 14.0
	for it in f4.col.items:
		if not (it is Dictionary) or not is_instance_valid(it.get("node")) or not f4.spotted.has(it.node.get_instance_id()) or Game.is_collected(it.kind, it.id): continue
		var p: Vector3 = (it.node as Node3D).global_position
		if p.distance_to(me) < bd: bd = p.distance_to(me); best = p
	return best
