extends RefCounted
## foes495 (`--no-foes495`, PC only): the level 1 bots fight with more variety and more sense. No new bots,
## attacks, damage, tells or numbers at once: only which way they go and who takes the next turn. (A bent rush rolls 15 %
## faster to cover its longer way, the lunge after a feint 25 %.) 8 off/on pairs per fight: damage 3.05 off, 3.06 on.
## Measured with foes495_log.gd (`--foes495-log=<file>`) over every level 1 fight, `--et-weak`:
##   Rollers     at a Vesk who stands still every rush was a straight line (16 of 16, 10 deg off him on average), a
##               third came from the same side as the one before, and the ones waiting crawled round one ring.
##     rush      each takes its turn its own way, never the way the last one did: straight in, weaving, hooking in from
##               the side, or a feint (pulls up short with a hop, then lunges a little faster to make up the beat).
##               Same fuse, same two at once.
##     turn      a roller lets one coming from another side go first (for a second at most).
##     waiting   each has its own mood for a couple of seconds: circles (against its neighbour), edges in, hangs back;
##               Scrap Rollers roll up behind a Plated Roller, its plates between them and Vesk.
##   Work Crew   fired one rivet in five into the cover Vesk stood behind, charged three abreast, and once it had built
##               its barricades (or lost a mate) it drove nose to tail into Vesk's feet and fired from there.
##     shooter   the next rivet goes to a crewmate with a clear line to him; with none for a while they pack up early. When
##               both shot turns are taken the crew asks again in 0.6 s instead of losing the rivet.
##     flank     from behind the barricades one at a time rolls out to the side for a shot and comes back.
##     charge    a pincer: one straight at him, the others wide, a beat apart, closing in at the end.
##     skirmish  out of barricades, one presses him while the others keep their distance with a clear line and move
##               after every rivet; they swap every few seconds.
##   Tin Hornet  already moved between every shot; it now also changes how it flies: low and fast, high, or wide.
const S496 := preload("res://scripts/level/sound496/sound496.gd")   # sound496: sounds for these moments (`--no-sound496`)
const Device := preload("res://scripts/device.gd")
const A212 := preload("res://scripts/level/ai212/ai212.gd")
const F228 := preload("res://scripts/level/foes228/foes228.gd")
static var _args := OS.get_cmdline_user_args()
static var ON: bool = not _args.has("--no-foes495") and not Device.phone()
static var ROLL: bool = ON and not _args.has("--no-foes495-roller")
static var CREW: bool = ON and not _args.has("--no-foes495-crew")
static var HORN: bool = ON and not _args.has("--no-foes495-hornet")
static var rng := RandomNumberGenerator.new()     # its own numbers, so nothing else's dice change

static func usable() -> bool: return ON

static func _d(b: Object) -> Dictionary:
	if not b.has_meta("f495"): b.set_meta("f495", {})
	return b.get_meta("f495")

# ---------------------------------------------------------------- rollers
const STYLES := ["straight", "weave", "hook", "feint"]
static var last_style := ""
static var last_a := INF          # bearing (from Vesk) of the last rush

## enemy_roller._tactics, about to take its turn: true = let another waiting roller, coming from a different side, go first
static func yields(b: Node3D, a: float) -> bool:
	if not ROLL or last_a == INF or absf(angle_difference(last_a, a)) > 0.9: return false
	var d := _d(b)
	var now: float = b.t
	if now - float(d.get("y0", -9.0)) > 4.0: d.y0 = now
	if now - float(d.y0) > 1.0: return false
	var pp: Vector3 = b.player.global_position
	for o in b.get_tree().get_nodes_in_group("bots"):
		if o == b or o.dead or o.get_script() != b.get_script() or o.committed or o.state != "chase" or o.backoff > 0.0 or o.angry: continue
		var v: Vector3 = o.global_position - pp; v.y = 0
		if v.length() < o.RUSH_R + 1.6 and absf(angle_difference(last_a, atan2(v.z, v.x))) > 0.9: return true
	return false

## it takes its turn: pick how it comes in
static func rush(b: Node3D, a: float) -> void:
	last_a = a
	if not ROLL: return
	var pool := STYLES.filter(func(s): return s != last_style)
	# a feint only pays off against a Vesk who isn't already backing away, and with a mate about to follow it up
	var pp: Vector3 = b.player.global_position
	var out := Vector3(cos(a), 0, sin(a))
	if b.player.velocity.dot(out) < -1.5 or not b.get_tree().get_nodes_in_group("bots").any(func(o): return o != b and not o.dead and o.get_script() == b.get_script() and o.global_position.distance_to(pp) < 9.0): pool.erase("feint")
	last_style = pool[rng.randi() % pool.size()]
	var d := _d(b)
	d.style = last_style; d.style0 = last_style; d.ph = 0.0; d.side = 1.0 if rng.randf() < 0.5 else -1.0; d.feint = 0.0; d.chk = 0.0

## enemy_roller, after _pack_steer: bends the way it rushes or waits
static func roller(b: CharacterBody3D, want: Vector3, dirn: Vector3, dist: float, dt: float) -> Vector3:
	if not ROLL or b.backoff > 0.0: return want
	var d := _d(b)
	var perp := Vector3(-dirn.z, 0, dirn.x)
	if b.committed:
		var sp := want.length()
		var out := want
		d.ph = float(d.get("ph", 0.0)) + dt
		if float(d.ph) > 2.2 and float(d.get("feint", 0.0)) <= 0.0: d.style = "straight"      # never circles him: after that it just comes
		match String(d.get("style", "straight")):
			"weave":
				if dist > 2.5: out = (dirn + b.sep * 0.4 + perp * float(d.side) * cos(float(d.ph) * 5.0) * 1.7).normalized() * sp * 1.15
			"hook":
				if dist > 2.3: out = (dirn + b.sep * 0.4 + perp * float(d.side) * clampf((dist - 1.8) / 2.0, 0.0, 1.0) * 2.0).normalized() * sp * 1.15
			"lunge": out = (dirn + b.sep * 0.3).normalized() * sp * 1.25      # the real go after the feint makes up the lost beat
			"feint":
				if float(d.get("feint", 0.0)) > 0.0:
					d.feint = float(d.feint) - dt
					b.velocity.x *= exp(-8.0 * dt); b.velocity.z *= exp(-8.0 * dt)      # brakes hard, so it reads
					if float(d.feint) <= 0.0: d.style = "lunge"; S496.cue("lunge", b.global_position)
					return (-dirn + perp * float(d.side)).normalized() * b.SPEED * 0.6
				if dist < 3.2 and b.is_on_floor():
					d.feint = 0.32; b.velocity.y = 2.6; b.pop = maxf(b.pop, 0.5)
					Snd.at("chars_roller_hop", b.global_position, -10, 0.15, 0.1); S496.cue("skid", b.global_position)
		if out != want and not _way_ok(b, d, out, dt): d.style = "straight"; return want
		if out != want:      # it leans into the turns (a ball on its own momentum barely bends in the 3-4 m a rush has)
			b.velocity.x = lerpf(b.velocity.x, out.x, 1.0 - exp(-3.0 * dt)); b.velocity.z = lerpf(b.velocity.z, out.z, 1.0 - exp(-3.0 * dt))
		return out
	if dist < 2.4 or dist > b.RUSH_R + 2.8: return want
	# waiting its turn
	d.mt = float(d.get("mt", 0.0)) - dt
	if float(d.mt) <= 0.0: _mood(b, d)
	var pp: Vector3 = b.player.global_position
	var a := atan2(-dirn.z, -dirn.x)
	var r := float(d.r)
	var sid := int(d.get("shield", 0))
	var sh = instance_from_id(sid) if sid != 0 and is_instance_id_valid(sid) else null
	var goal: Vector3
	if sh != null and not sh.dead and sh.armor > 0.0 and not sh.committed:
		var o: Vector3 = sh.global_position - pp; o.y = 0
		goal = sh.global_position + o.normalized() * 1.5
	else:
		var ga := a + float(d.dir) * float(d.lead)
		var cam := b.get_viewport().get_camera_3d()
		if cam:      # still on the side of the ring the camera sees (foes21): at its end it turns round
			var f := -cam.global_basis.z
			var fa := atan2(f.z, f.x)
			var off := angle_difference(fa, ga)
			if absf(off) > 1.75: d.dir = -signf(off); ga = fa + clampf(off, -1.75, 1.75)
		ga = A212.ring_angle(b, pp, ga, r)
		goal = pp + Vector3(cos(ga), 0, sin(ga)) * r
	var to := goal - b.global_position; to.y = 0
	return ((to.normalized() if to.length() > 0.05 else Vector3.ZERO) + b.sep).normalized() * b.SPEED * b.pace * clampf(to.length() / 1.5, 0.2, 1.0) * float(d.k)

static func _mood(b: Node3D, d: Dictionary) -> void:
	d.mt = rng.randf_range(1.4, 3.2)
	d.shield = 0
	d.k = 1.0; d.lead = rng.randf_range(0.35, 0.6)
	# away from the nearest other roller, so they spread round him and never go round in step
	var pp: Vector3 = b.player.global_position
	var me := b.global_position - pp
	d.dir = 1.0 if rng.randf() < 0.5 else -1.0
	var best := 7.0
	var plate: Node3D = null
	for o in b.get_tree().get_nodes_in_group("bots"):
		if o == b or o.dead or o.get_script() != b.get_script() or o.state != "chase": continue
		var l: float = o.global_position.distance_to(b.global_position)
		if o.plated and o.armor > 0.0 and not o.committed and l < 9.0: plate = o
		if l < best:
			best = l
			var v: Vector3 = o.global_position - pp
			var da := angle_difference(atan2(v.z, v.x), atan2(me.z, me.x))
			if absf(da) > 0.02: d.dir = signf(da)
	if plate and not b.plated and rng.randf() < 0.7: d.shield = plate.get_instance_id()
	match rng.randi() % 3:
		0: d.r = b.RUSH_R + 0.8
		1: d.r = b.RUSH_R + 0.1; d.lead = float(d.lead) * 0.6; d.k = 0.8      # edges in
		_: d.r = b.RUSH_R + 1.4                                                 # hangs back (still near enough for its turn)

## open floor a metre ahead (checked 6 times a second): a bent rush never leaves the deck or grinds a wall
static func _way_ok(b: CharacterBody3D, d: Dictionary, v: Vector3, dt: float) -> bool:
	d.chk = float(d.get("chk", 0.0)) - dt
	if float(d.chk) > 0.0: return true
	d.chk = 0.16
	var p := b.global_position + v.normalized() * 1.3
	return F228._floor_ok(b, p) and F228._wall_free(b, p)

# ---------------------------------------------------------------- Work Crew
## a spot r metres from Vesk near bearing a that m can roll straight to, on the floor, in the zone, with a line to him
static func _spot(c: Node3D, m: CharacterBody3D, pp: Vector3, a: float, r: float, offs := [0.0, 0.35, -0.35, 0.7, -0.7, 1.05, -1.05]) -> Vector3:
	for of: float in offs:
		var aa := a + of
		var g := pp + Vector3(cos(aa), 0, sin(aa)) * r; g.y = m.global_position.y
		if c.zone.has_area() and not c.zone.grow(-1.0).has_point(Vector2(g.x, g.z)): continue
		if not A212._ring_ok(m, pp, aa, r) or not F228._floor_ok(m, g): continue
		if F228._floor_ok(m, m.global_position.lerp(g, 0.5)) and F228._wall_free(m, g): return g
	return Vector3.INF

## the line its rivet would take: clear of the level (their own barricades are shot over)
static func clear(c: Node3D, m: CharacterBody3D) -> bool:
	var ex: Array[RID] = [m.get_rid(), c.player.get_rid()]
	for b in c.barricades: if is_instance_valid(b): ex.append(b.get_rid())
	var q := PhysicsRayQueryParameters3D.create(m._rivet_from(), c.player.global_position + Vector3(0, 0.9, 0), 1, ex)
	return m.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

## enemy_crew._fire_turns: whose rivet it is. Keeps `i` when that one has a clear line, else the next that has; -1 = none
static func shooter(c: Node3D, i: int) -> int:
	if not CREW: return i
	var n: int = c.members.size()
	var d := _d(c)
	for k in n:
		var j := (i + k) % n
		if n > 1 and String(_d(c.members[j]).get("job", "")) == "press" and k < n - 1 and c.state == "march" and c.members[j].global_position.distance_to(c.player.global_position) < 4.0: continue
		if clear(c, c.members[j]): d.none = 0; return j
	d.none = int(d.get("none", 0)) + 1
	return -1

## the shooter asked for its shot turn (combat.claim_aim): refused, the crew asks again in a moment instead of losing the rivet
static func asked(m: CharacterBody3D, fire_t: float) -> float:
	return minf(fire_t, 0.6) if CREW and m.shoot_t < 0.0 else fire_t

static func _job(m: Node, j: String) -> void:
	_d(m).job = j; m.set_meta("job495", j)

## enemy_crew, every tick after its own orders: may re-aim its members' goals
static func crew(c: Node3D, dt: float) -> void:
	if not CREW: return
	var d := _d(c)
	if String(d.get("st", "")) != c.state:
		d.st = c.state; d.t = 0.0; d.flank = 0; d.next = rng.randf_range(0.8, 1.6); d.none = 0
		d.lead = rng.randi() % 3
		for m in c.members: _job(m, "")
		if c.state == "charge" and c.members.size() > 1: S496.cue("crew_rev", c.members.back().global_position)
	d.t = float(d.t) + dt
	match c.state:
		"hold": _hold(c, d, dt)
		"charge": _charge(c, d)
		"march": _skirmish(c, d, dt)

static func _hold(c: Node3D, d: Dictionary, dt: float) -> void:
	var pp: Vector3 = c.player.global_position
	if int(d.none) >= 2: d.none = 0; c.st_t = minf(c.st_t, 0.0); return     # he's out of their sight: pack up and move
	var fl: CharacterBody3D = null
	for x in c.members: if x.get_instance_id() == int(d.flank): fl = x
	if fl == null: d.flank = 0
	if fl == null:
		d.next = float(d.next) - dt
		if float(d.next) > 0.0 or c.members.size() < 2: return
		d.next = rng.randf_range(0.8, 1.8)
		var i: int = 0 if rng.randf() < 0.5 else c.members.size() - 1
		var m: CharacterBody3D = c.members[i]
		if m.shoot_t >= 0.0 or m.stun > 0.0: return
		var o: Vector3 = m.global_position - pp
		var side: float = signf((m.global_position - c.line_c).dot(Vector3(c.line_n.z, 0, -c.line_n.x)))
		var a := atan2(o.z, o.x)
		var a2 := atan2((o + Vector3(c.line_n.z, 0, -c.line_n.x) * side).z, (o + Vector3(c.line_n.z, 0, -c.line_n.x) * side).x)
		# round the end of the row on its own side, about as far from him as it is now (so it stays behind the barricades
		# till it is past them): 3-6 m out
		var w := signf(angle_difference(a, a2)) * 4.2 / maxf(Vector2(o.x, o.z).length(), 4.0)
		var g := _spot(c, m, pp, a, clampf(Vector2(o.x, o.z).length() + 0.3, 5.0, 14.0), [w, w * 1.3, w * 0.75])
		if g == Vector3.INF: return
		d.flank = m.get_instance_id(); d.goal = g; d.ft = 0.0; d.shot = false; _job(m, "flank"); S496.cue("crew_rev", m.global_position, -4.0)
		return
	d.ft = float(d.ft) + dt
	fl.goal = d.goal; fl.speed_mul = 1.3; fl.face_dir = (pp - fl.global_position) * Vector3(1, 0, 1)
	var there: Vector3 = (fl.goal - fl.global_position) * Vector3(1, 0, 1)
	if there.length() < 0.7 and not d.shot and fl.shoot_t < 0.0 and clear(c, fl):
		fl.fire()                                    # (asks for a shot turn like any other rivet)
		if fl.shoot_t >= 0.0: d.shot = true; c.fire_t = maxf(c.fire_t, 1.5)     # it is the crew's next rivet, not an extra one
	if (d.shot and fl.shoot_t < 0.0) or float(d.ft) > 4.0: _job(fl, ""); d.flank = 0; d.next = rng.randf_range(0.8, 1.8)

static func _charge(c: Node3D, d: Dictionary) -> void:
	var pp: Vector3 = c.player.global_position
	var n: int = c.members.size()
	for i in n:
		var m: CharacterBody3D = c.members[i]
		var k := (i + int(d.lead)) % maxi(n, 1)       # 0 = straight at him, then a wing each
		var o: Vector3 = (m.global_position - pp) * Vector3(1, 0, 1)
		_job(m, "mid" if k == 0 else "wing")
		if float(d.t) < 0.3 * k: m.goal = m.global_position; continue
		if k == 0: m.goal = pp; continue
		var side := 1.0 if k == 1 else -1.0
		if o.length() > 3.0:      # wide first, closing in at the end
			var g := pp + Vector3(o.z, 0, -o.x).normalized() * side * clampf(o.length() * 0.6, 1.2, 4.0)
			if F228._floor_ok(m, m.global_position + (g - m.global_position).normalized() * 1.3): m.goal = g; m.speed_mul = 1.5
			else: m.goal = pp

## marching with no more barricades to build, or a crewmate down: press and cover, instead of a queue into Vesk's feet
static func _skirmish(c: Node3D, d: Dictionary, dt: float) -> void:
	var n: int = c.members.size()
	var pp: Vector3 = c.player.global_position
	if n == 0 or (c.builds < c.MAX_BUILDS and n == 3): return
	d.swap = float(d.get("swap", 0.0)) - dt
	if float(d.swap) <= 0.0:
		d.press = (int(d.get("press", 0)) + 1) % (n if n > 1 else 2)      # a lone one takes turns with itself
		d.swap = rng.randf_range(3.2, 5.0) if n > 1 else (rng.randf_range(4.0, 6.0) if int(d.press) == 0 else rng.randf_range(2.0, 3.0))     # (mostly pressing: a last bot that keeps away drags the fight out)
	for i in n:
		var m: CharacterBody3D = c.members[i]
		var o: Vector3 = (m.global_position - pp) * Vector3(1, 0, 1)
		if o.length() > 13.0: continue                     # still on its way: nose to tail as ever
		m.has_goal = true; m.face_dir = Vector3.ZERO
		if i == int(d.press):
			_job(m, "press"); m.goal = pp; m.speed_mul = 1.15; continue
		var md := _d(m)
		var was: bool = String(md.get("job", "")) == "cover"
		_job(m, "cover")
		var fired: bool = bool(md.get("wind", false)) and m.shoot_t < 0.0
		md.wind = m.shoot_t >= 0.0
		md.ct = float(md.get("ct", 0.0)) - dt
		if not was or fired or float(md.ct) <= 0.0:         # a new spot after every rivet, or every few seconds
			md.ct = rng.randf_range(2.2, 3.4)
			var side := 1.0 if rng.randf() < 0.5 else -1.0
			var g := _spot(c, m, pp, atan2(o.z, o.x) + side * rng.randf_range(0.5, 0.9), rng.randf_range(4.8, 6.8))
			md.goal = g if g != Vector3.INF else pp
		m.goal = md.goal; m.speed_mul = 1.2
		if (m.goal - m.global_position).length() < 0.6: m.face_dir = -o.normalized()

# ---------------------------------------------------------------- hornets
## after a bolt: how it flies till the next one. x = speed of its circle, y = height over Vesk to add, z = range to add
static func hornet_next(h: Node3D) -> void:
	if not HORN: return
	var d := _d(h)
	var m: Array = ["normal", "low", "high", "wide"].filter(func(s): return s != d.get("m", ""))
	d.m = m[rng.randi() % m.size()]; h.set_meta("move495", d.m)
	d.to = {"normal": Vector3(1, 0, 0), "low": Vector3(2.2, -1.6, -1.0), "high": Vector3(0.8, 0.7, -1.5), "wide": Vector3(1.5, 0, 2.0)}[d.m]

static func hornet(h: Node3D, dt: float) -> Vector3:
	if not HORN or not h.has_meta("f495"): return Vector3(1, 0, 0)
	var d := _d(h)
	d.v = (d.get("v", Vector3(1, 0, 0)) as Vector3).lerp(d.get("to", Vector3(1, 0, 0)), 1.0 - exp(-2.0 * dt))
	return d.v
