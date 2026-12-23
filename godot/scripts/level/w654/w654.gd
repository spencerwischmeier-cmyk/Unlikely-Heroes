extends Node
## w654 (2026-12-22): the animals near Vesk notice him. Existing creatures only: nothing new is drawn, no new sounds.
## birds377 already sends the perched birds up when he runs at them, dashes, lands hard or shoots. What was missing:
##   wary    a bird he comes near pecked and hopped on as if he weren't there until the moment it flew. Now, inside a band
##           round the distance at which it would go, it stops, lifts its head and watches him; while he comes closer it
##           turns its tail to him and sidles off a few hops where there is floor. If he stands still it calms down again.
##   flinch  a dash, a hard landing, a shot or a blast a bit too far off to send it up makes it start: wings half out, and
##           back to watching.
##   flocks  the birds circling the plaza tower, the terrace and the gardens (never disturbed by anything) flare out and up
##           from shots, blasts and dashes below them; the cableway gulls (inter101: dashes and shot marks) also from the
##           shot itself and from blasts.
##   wind    air496's and air499's gulls and swifts, which only minded Vesk within 6 m, peel off to another spot, or lift if none is free.
##   flutter the garden butterflies scatter from him when he runs or dashes through them, and from shots, then drift back.
## The koi already dart from him (react167). There are no cats in level 1, so there is nothing to change for them.
## The events are birds377's own list (one place that decides what counts as a fright). PC only, as birds377 is.
## `--no-w654` = off; one part off: `--no-w654-wary|flocks|wind|flutter`. Test: w654_test.gd.
const F887 := preload("res://scripts/level/f887/f887.gd")   # f887: people keep the right time on a slow PC
const Device := preload("res://scripts/device.gd")
const B377 := preload("res://scripts/level/birds377/birds377.gd")
const I101 := preload("res://scripts/level/inter101/inter101.gd")
const F339 := preload("res://scripts/level/fly339/fly339.gd")
const AE := preload("res://scripts/systems/ambient_emitters.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-w654") and Device.tier() == "pc"

const BAND := 3.5            # m past the distance at which a bird flies: it watches him from here on
const CALM := 6.0            # s he has to stand still before they go back to pecking
const FLARE := 2.6           # s a flock bird takes out and back
const FLUTTER := 2.4         # the same for a butterfly
const ROAM := 0.8            # m a bird sidles from its spot at most
const REACH := { "shot": 24.0, "hit": 14.0, "boom": 30.0, "dash": 14.0 }      # how far a flock minds each
const BF_REACH := { "shot": 7.0, "hit": 5.0, "boom": 14.0, "dash": 4.5 }

static func part(n: String) -> bool: return not OS.get_cmdline_user_args().has("--no-w654-" + n)

var stats := { wary = 0, hops = 0, flinch = 0, flock = 0, wind = 0, flutter = 0 }
var B: Node                              # birds377
var _wary_on := part("wary")
var _flocks_on := part("flocks")
var _wind_on := part("wind")
var _flutter_on := part("flutter")
var _hot: Array = []                     # flock birds on their way out or back
var _bf: Array = []                      # butterflies the same
var _seen: Array = []                    # perched birds with an ear up
var _still := 99.0
var _cry := 0.0
var _look_t := 0.0
var _dash_was := false
var _garden: Node
var _rng := RandomNumberGenerator.new()
var _q := PhysicsRayQueryParameters3D.new()
var _f := 0

func _ready() -> void:
	process_priority = 10601      # after birds377 (10600) has placed its birds this frame
	_rng.seed = 654
	_q.collision_mask = B377.SOLID

func _process(dt: float) -> void:
	B = B377.inst
	var pl: Node3D = Game.player
	if B == null or not is_instance_valid(B) or not B._built or pl == null or not is_instance_valid(pl) or not pl.is_inside_tree(): return
	dt = F887.cap(dt)
	_f += 1
	_cry -= dt
	var pp := pl.global_position
	var v: Vector3 = pl.velocity
	var hs := Vector2(v.x, v.z).length()
	_still = 0.0 if hs > 0.6 else _still + dt
	var frights := _frights(pp)
	if _wary_on: _wary(pp, v, hs, frights, dt)
	for e in frights: _spread(e, pp)
	if _flutter_on: _brush(pp, hs)
	_step_flocks(dt)
	_step_flutter(dt)

## what has just happened, from birds377's list: [where, kind]
func _frights(pp: Vector3) -> Array:
	var out: Array = []
	for r in B._recent:
		if int(r[3]) == B._frame + 2 and REACH.has(r[2]): out.append([r[0], r[2]])
	var dash: bool = not B._threats.is_empty() and float(B._threats[0][1]) >= 7.0 and B._threats[0][2] == "vesk"      # a dash or a hard landing
	if dash and not _dash_was: out.append([pp, "dash"])
	_dash_was = dash
	return out

# ---------------------------------------------------------------- perched birds
func _wary(pp: Vector3, v: Vector3, hs: float, frights: Array, dt: float) -> void:
	_look_t -= dt
	if _look_t <= 0.0:
		_look_t = 0.1
		var r := 2.4 + hs * 0.45 + BAND
		for b in B._near:
			if b.st != B377.REST or b.has("w654"): continue
			var p: Vector3 = b.pos
			if _still < CALM and absf(p.y - pp.y) < 4.0 and p.distance_to(pp) < r: _notice(b, pp)
	for e in frights:
		var far: float = { "shot": 22.0, "hit": 11.0, "boom": 24.0, "dash": 12.0 }[e[1]]
		for b in B.birds:
			if b.st == B377.REST and (b.pos as Vector3).distance_to(e[0]) < far: _flinch(b, pp)
	var i := _seen.size() - 1
	while i >= 0:
		var b: Dictionary = _seen[i]
		if b.st != B377.REST or not is_instance_valid(b.n): b.erase("w654"); _seen.remove_at(i)      # gone: birds377 has it
		elif not _watch(b, b.w654, pp, v, hs, dt):
			b.erase("w654"); _seen.remove_at(i)
		i -= 1

func _notice(b: Dictionary, pp: Vector3) -> void:
	b.w654 = { al = 0.0, t = _rng.randf_range(0.0, 0.25), from = b.pos, to = b.pos, u = 1.0, next = _rng.randf_range(0.3, 0.9),
		side = 1.0 if _rng.randf() < 0.5 else -1.0, back = 0 }
	_seen.append(b); stats.wary += 1

func _flinch(b: Dictionary, pp: Vector3) -> void:
	if not b.has("w654"): _notice(b, pp)
	if float(b.fold) < 0.95: return
	b.fold = 0.25; b.w = _rng.randf_range(0.45, 0.8)      # wings half out; birds377 folds them again
	b.w654.al = 1.0; b.w654.t = 0.0
	stats.flinch += 1

## one watching bird; false when it is back to itself
func _watch(b: Dictionary, s: Dictionary, pp: Vector3, v: Vector3, hs: float, dt: float) -> bool:
	var n: Node3D = b.n
	var p: Vector3 = b.pos
	var to := pp - p; to.y = 0.0
	var d := to.length()
	s.t -= dt
	if s.t > 0.0: return true                    # each in its own time
	var here: bool = _still < CALM and d < 2.4 + BAND + 1.5 + hs * 0.45
	s.al = move_toward(float(s.al), 1.0 if here else 0.0, dt * (5.0 if here else 1.2))
	var al: float = s.al
	var coming: bool = d > 0.1 and hs > 0.8 and Vector2(v.x, v.z).dot(Vector2(-to.x, -to.z)) > 0.0
	if b.sys == "Life163":                       # the nest gulls have a head of their own to turn
		var hd: Node3D = b.d.head
		var ang := clampf(angle_difference(n.global_rotation.y, atan2(-to.x, -to.z)), -1.25, 1.25)
		hd.rotation.y = lerpf(hd.rotation.y, ang, al); hd.rotation.x = lerpf(hd.rotation.x, 0.0, al)
	else:
		if here and d > 0.1:
			var yaw := atan2(to.x, to.z) if b.fwd > 0.0 else atan2(-to.x, -to.z)
			b.yaw_to = yaw + (2.5 if coming else 0.5) * float(s.side) - float(b.par_yaw)      # an eye on him; tail to him as he comes
			b.idle_t = 1.0
		n.rotation.x = lerpf(n.rotation.x if b.sys == "Pigeons" else 0.0, -0.16 * float(b.fwd), al)
		_sidle(b, s, to, d, coming, here, dt)
	if al > 0.0 or here or s.u < 1.0: return true
	if int(s.back) < 8 and b.sys != "Life163" and (b.pos as Vector3).distance_to(b.at) > 0.12: return true
	if b.sys != "Pigeons": n.rotation.x = 0.0
	return false

## a few hops off to the side while he comes, back to its own spot once he has gone
func _sidle(b: Dictionary, s: Dictionary, to: Vector3, d: float, coming: bool, here: bool, dt: float) -> void:
	var n: Node3D = b.n
	if s.u < 1.0:
		s.u = minf(1.0, float(s.u) + dt / 0.17)
		var q: Vector3 = (s.from as Vector3).lerp(s.to, s.u)
		b.pos = q
		if b.d.has("pos"): b.d.pos = q
		n.global_position = q + Vector3(0, 0.06 * sin(PI * float(s.u)), 0)
		return
	s.next -= dt
	if s.next > 0.0: return
	var p: Vector3 = b.pos
	var way := Vector3.ZERO
	if here:
		if not coming or d < 0.1: s.next = 0.2; return
		way = (-to / d).rotated(Vector3.UP, _rng.randf_range(0.2, 0.9) * float(s.side)) * _rng.randf_range(0.14, 0.24)
		s.next = _rng.randf_range(0.05, 0.3)
	else:
		way = (b.at as Vector3) - p; way.y = 0.0
		if way.length() < 0.12: s.next = 1.0; return
		s.back = int(s.back) + 1
		way = way.limit_length(0.22); s.next = _rng.randf_range(0.25, 0.9)
		b.yaw_to = (atan2(way.x, way.z) if b.fwd > 0.0 else atan2(-way.x, -way.z)) - float(b.par_yaw)
	var q := p + way
	if here and q.distance_to(b.at) > ROAM: s.side = -float(s.side); return
	if not _floor(p, q): s.side = -float(s.side); return
	for o in B._near: if o.n != b.n and (o.pos as Vector3).distance_to(q) < 0.34: return
	s.from = p; s.to = q; s.u = 0.0
	stats.hops += 1

## the same level floor at q as under it now, and nothing solid between
func _floor(p: Vector3, q: Vector3) -> bool:
	var sp := (B as Node3D).get_world_3d().direct_space_state
	_q.exclude = [Game.player.get_rid()]
	_q.from = p + Vector3(0, 0.12, 0); _q.to = _q.from + (q - p) * 2.0
	if not sp.intersect_ray(_q).is_empty(): return false
	for k in [1.0, 1.5]:
		var a := p + (q - p) * float(k)
		_q.from = a + Vector3(0, 0.2, 0); _q.to = a - Vector3(0, 0.1, 0)
		var h := sp.intersect_ray(_q)
		if h.is_empty() or absf((h.position as Vector3).y - p.y) > 0.03: return false
	return true

# ---------------------------------------------------------------- the birds in the air
func _spread(e: Array, pp: Vector3) -> void:
	var at: Vector3 = e[0]; var kind: String = e[1]
	var i1 = I101.inst
	if _flocks_on:
		for c in B.circ:
			if c.sys == "Life70Sky" or not is_instance_valid(c.n) or not (c.n as Node3D).is_visible_in_tree(): continue
			if c.has("w654") and float(c.w654.s) > 0.45: continue
			var away: Vector3 = (c.n as Node3D).global_position - at
			if away.length() > float(REACH[kind]): continue
			away.y = 0.0
			if not c.has("w654"): _hot.append(c); c.w654 = { off = Vector3.ZERO, last = Vector3.INF, seen = Vector3.INF, k = 1.0 }
			c.w654.s = 1.0; c.w654.away = away.normalized() if away.length() > 0.1 else Vector3.RIGHT
			stats.flock += 1
			if c.sys != "PlazaFlock" and _cry <= 0.0:
				_cry = 2.5; AE.play3("gull_call", (c.n as Node3D).global_position, -12.0, 1.2, 0.1, 0.5)
		if kind in ["shot", "boom"] and i1 != null and is_instance_valid(i1) and i1.stats.ready and not i1._boss: i1._startle(at)
	if _wind_on:
		for nm in ["Air496", "Air499"]:
			var A := get_parent().get_node_or_null(nm)
			if A == null or not A.is_processing(): continue
			var list: Array = A.gulls if nm == "Air496" else A.birds
			for i in list.size():
				var g = list[i]
				if A._t <= g.beat or (g.pos as Vector3).distance_to(at) > float(REACH[kind]): continue
				var was: int = g.to
				if nm == "Air496": A._peel(g, i)
				else: A._peel(g)
				if g.to == was:          # no other spot in a clear line just now: up on the wind (open above every spot) and back
					var d: Vector3 = g.pos - at; d.y = 0.0
					g.vel += (d.normalized() if d.length() > 0.1 else Vector3.RIGHT) * 1.5 + Vector3(0, 5.5, 0)
				stats.wind += 1
	if _flutter_on: _shoo(at, float(BF_REACH[kind]))

## out and up and back, added to wherever its own system has just put it
func _step_flocks(dt: float) -> void:
	var fl = F339.me
	var mapped: bool = fl != null and is_instance_valid(fl) and fl.built
	var i := _hot.size() - 1
	while i >= 0:
		var c: Dictionary = _hot[i]
		var s: Dictionary = c.w654
		if not is_instance_valid(c.n): _hot.remove_at(i); i -= 1; continue
		var n: Node3D = c.n
		var base := n.position
		if base == s.last: base -= s.off                         # its system left it where it was this frame
		s.s = maxf(0.0, float(s.s) - dt / FLARE)
		var e := sin(float(s.s) * PI); e *= e
		var g := n.get_parent() as Node3D
		var want: Vector3 = ((s.away as Vector3) * 5.0 + Vector3(0, 3.0, 0)) * e
		if mapped and want.length() > 0.3 and _f % 4 == 0:
			s.k = 1.0 if not fl.blocked_at(g.to_global(base) + want, 0.5) else 0.4
		s.off = (s.off as Vector3).lerp(g.global_basis.inverse() * (want * float(s.k)), 1.0 - exp(-9.0 * dt))
		if s.s <= 0.0 and (s.off as Vector3).length() < 0.03:
			n.position = base; c.erase("w654"); _hot.remove_at(i); i -= 1; continue
		n.position = base + s.off; s.last = n.position
		var gp := n.global_position
		if s.seen != Vector3.INF and c.sys == "GardenLife":       # it faces along its path; the path is this one now
			var d: Vector3 = gp - s.seen
			if Vector2(d.x, d.z).length() > 0.002: n.global_rotation.y = atan2(-d.x, -d.z)
		s.seen = gp
		var w := 0.85 * e * sin(Time.get_ticks_msec() * 0.03 + float(c.flap))
		if c.wl != null and c.wr != null: (c.wl as Node3D).rotation.z += w; (c.wr as Node3D).rotation.z -= w
		i -= 1

# ---------------------------------------------------------------- butterflies
func _flies() -> Array:
	if _garden == null or not is_instance_valid(_garden): _garden = preload("res://scripts/level/o1051/o1051.gd").named(get_parent(), "GardenLife") if _f % 120 == 1 else null
	return _garden.butterflies if _garden != null else []

func _brush(pp: Vector3, hs: float) -> void:
	if _f % 5 == 1 and hs > 3.0: _shoo(pp + Vector3(0, 0.9, 0), 1.4 + hs * 0.16)

func _shoo(at: Vector3, r: float) -> void:
	for b in _flies():
		var n: Node3D = b.n
		if not is_instance_valid(n): continue
		var d := n.global_position - at
		if d.length() > r or (b.has("w654") and float(b.w654.s) > 0.4): continue
		if not b.has("w654"): _bf.append(b); b.w654 = { off = Vector3.ZERO, last = Vector3.INF, seen = Vector3.INF }
		d.y = 0.0
		b.w654.s = 1.0
		b.w654.away = (d.normalized() if d.length() > 0.05 else Vector3.RIGHT).rotated(Vector3.UP, _rng.randf_range(-0.6, 0.6))
		b.w654.up = _rng.randf_range(0.7, 1.5); b.w654.ph = _rng.randf() * TAU
		stats.flutter += 1

func _step_flutter(dt: float) -> void:
	var i := _bf.size() - 1
	while i >= 0:
		var b: Dictionary = _bf[i]
		var s: Dictionary = b.w654
		if not is_instance_valid(b.n): _bf.remove_at(i); i -= 1; continue
		var n: Node3D = b.n
		var base := n.position
		if base == s.last: base -= s.off
		s.s = maxf(0.0, float(s.s) - dt / FLUTTER)
		var e := sin(float(s.s) * PI)
		var tt := Time.get_ticks_msec() * 0.001
		var want: Vector3 = (s.away as Vector3) * 1.5 * e + Vector3(sin(tt * 11.0 + s.ph) * 0.16, s.up + 0.18 * sin(tt * 15.0 + s.ph), cos(tt * 9.0 + s.ph) * 0.16) * e
		s.off = (s.off as Vector3).lerp((n.get_parent() as Node3D).global_basis.inverse() * want, 1.0 - exp(-8.0 * dt))
		if s.s <= 0.0 and (s.off as Vector3).length() < 0.02:
			n.position = base; b.erase("w654"); _bf.remove_at(i); i -= 1; continue
		n.position = base + s.off; s.last = n.position
		var gp := n.global_position
		if s.seen != Vector3.INF:
			var d: Vector3 = gp - s.seen
			if Vector2(d.x, d.z).length() > 0.002: n.global_rotation.y = atan2(-d.x, -d.z)
		s.seen = gp
		var f := sin(tt * 34.0 + s.ph) * 1.0 * e
		b.wings[0].rotation.z += f; b.wings[1].rotation.z -= f
		i -= 1
