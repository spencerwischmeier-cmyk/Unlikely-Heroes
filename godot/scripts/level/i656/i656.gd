extends Node
## i656 (level 1, PC tier): the lamps, sacks and wires that stood stiff answer him. `--no-i656` = off (phones: off).
## Report: /mnt/project-files/manager/i656/report.md. Follows react495 (soft things) and react496 (pipes, shutters, vents).
##
##   LAMPS    street lamps, garden lamps, harbour lanterns, flood masts, signal lamps, insulator poles and aerials rock on their
##            foot and settle, with a glassy clink (a low ring for bare steel)
##   LIGHT    parasols, poster boards, queue rails, sawhorses and cones rock and rattle
##   SACKS    sandbags and market sacks give and thump, with a little dust; the dropped cases and bags hop and settle
##   WIRES    the plank bridges' hand ropes and the mast's cables twang: the belly of the line shivers, its ends stay put
## What sets them off: his shots, the wrench, dashes and hard landings beside them. Every piece ends exactly where it was.
## Existing sounds and effects only. No colliders, lights or new props; no cover, route, reward or damage changes.
##   PROPS    (i761) crates, barrels, carts and market goods tip and settle; its list is in scripts/level/i761/i761.gd
## `--no-i656-lamps|light|sacks|wires|props` = off one by one; `--i656-log`; `--i656-test`; `--i656-cost`; `--i656-shots=<prefix>`.
const F887 := preload("res://scripts/level/f887/f887.gd")   # f887: people keep the right time on a slow PC
const REC := preload("res://scripts/level/i656/i656_rec.gd")
const I881 := preload("res://scripts/level/i881/i881.gd")   # chips from what a shot flies through
const L882 := preload("res://scripts/level/l882/l882.gd")   # birds on it take off
const D506 := preload("res://scripts/level/draw506/draw506.gd")   # its put() moves an instance and its shadow
const Fix499 := preload("res://scripts/level/fix499/fix499.gd")
const S435 := preload("res://scripts/level/spike435/spike435.gd")
const AE := preload("res://scripts/systems/ambient_emitters.gd")
const B394 := preload("res://scripts/level/break394/break394.gd")
const I761 := preload("res://scripts/level/i761/i761.gd")         # more props, `--no-i761`
const I798 := preload("res://scripts/level/i798/i798.gd")         # what they are made of, `--no-i798`

const READY_F := 440             # the areas, the batcher and the look passes have placed everything by now
const SLICE_US := 350
const NEAR_R := 30.0             # m: things further off are not looked at
## model (the end of the batch's node name) -> [kind, group, size of the move (angle, squash or hop in m), speed (rad/s), damping, sound, dB, pitch]
const WANT := {
	"rt_lamp_twin": ["post", "lamps", 0.028, 9.0, 1.7, "mk_lantern_clink", -11.0, 0.85],
	"rt_garden_lamp": ["post", "lamps", 0.045, 10.0, 1.8, "mk_lantern_clink", -12.0, 1.0],
	"mk_lamp_post": ["post", "lamps", 0.045, 10.0, 1.8, "mk_lantern_clink", -12.0, 0.95],
	"dk_lantern": ["post", "lamps", 0.045, 10.0, 1.8, "mk_lantern_clink", -12.0, 0.9],
	"rt_signal_lamp": ["post", "lamps", 0.04, 13.0, 2.2, "mk_lantern_clink", -12.0, 1.1],
	"rt_flood_mast": ["post", "lamps", 0.016, 8.0, 1.5, "a35_rail_wobble", -13.0, 0.6],
	"ms_insulator_pole": ["post", "lamps", 0.016, 15.0, 2.0, "a35_rail_wobble", -13.0, 0.8],
	"ms_yagi": ["post", "lamps", 0.035, 18.0, 1.8, "a35_rail_wobble", -14.0, 1.25],
	"mk_parasol_teal": ["post", "light", 0.07, 7.0, 2.0, "s496_cloth", -9.0, 1.0],
	"mk_parasol_red": ["post", "light", 0.07, 7.0, 2.0, "s496_cloth", -9.0, 1.0],
	"rt_poster_board": ["flat", "light", 0.03, 16.0, 3.0, "a35_rattle", -14.0, 0.9],
	"rt_queue_rail": ["flat", "light", 0.03, 20.0, 3.5, "a35_rattle", -15.0, 1.3],
	"sawhorse": ["flat", "light", 0.06, 17.0, 3.2, "s50_crate_thud", -16.0, 1.4],
	"cone": ["flat", "light", 0.22, 14.0, 3.0, "s50_crate_thud", -19.0, 1.8],
	"sandbags": ["sack", "sacks", 0.12, 17.0, 7.0, "s50_crate_thud", -12.0, 0.62],
	"mk_sacks": ["sack", "sacks", 0.10, 17.0, 7.0, "s50_crate_thud", -13.0, 0.7],
	"mk_spice_sacks": ["sack", "sacks", 0.10, 17.0, 7.0, "s50_crate_thud", -13.0, 0.75],
	"duffel": ["bag", "sacks", 0.10, 0.0, 0.0, "s50_crate_thud", -15.0, 0.85],
	"suitcase_teal": ["bag", "sacks", 0.13, 0.0, 0.0, "s50_crate_thud", -15.0, 1.15],
	"suitcase_coral": ["bag", "sacks", 0.13, 0.0, 0.0, "s50_crate_thud", -15.0, 1.15],
	"suitcase_mustard": ["bag", "sacks", 0.13, 0.0, 0.0, "s50_crate_thud", -15.0, 1.15],
}
const LINE := {                  # the size is how far the belly moves, as a share of its sag
	"rope": ["line", "wires", 0.4, 24.0, 3.0, "a35_rail_wobble", -13.0, 0.5],
	"cable": ["line", "wires", 0.22, 30.0, 2.4, "a35_rail_wobble", -11.0, 0.7],
}
const PREFIX := ["Route_", "Docks_", "Mast_", "Market_", "Chaos_", "Yard_"]
## what is looked for: WANT, and i761's crates, barrels, carts and goods
static var ALL: Dictionary = WANT.merged(I761.BATCHES) if I761.on() else WANT

static func part(n: String) -> bool: return REC.on() and not OS.get_cmdline_user_args().has("--no-i656-" + n)

var L: Node
var log_on := OS.get_cmdline_user_args().has("--i656-log")
var stats := { ready = false, answers = 0 }
var kicked := {}                  # model -> answers so far
var things: Array = []            # { name, w (its row above), x (at rest), inv, boxes, at, rad, cd, t, z (swing: place, speed), amp, dir, live, mm + i, or node + a + b }
var near: Array = []
var live: Array = []
var us := 0
var _dummy := DisplayServer.get_name() == "headless"      # there a MultiMesh can't be read back
var _frames := 0
var _clock := 0.0
var _near_t := 0.0
var _walk: RefCounted = null
var _todo: Array = []             # batches still to be listed, one a frame
var _was_ground := true
var _vy := 0.0
var _swing_prev := 0.0
var _voice_f := -1

func _ready() -> void:
	REC.inst = self
	process_priority = 242        # after react495 / react496

func _exit_tree() -> void:
	if REC.inst == self: REC.inst = null
	if log_on: print("[i656] totals ", stats, " ", kicked)

# ------------------------------------------------------------------ what is there
func _visit(d: Node) -> void:
	if d is MultiMeshInstance3D:
		var nm := String(d.name)
		for p: String in PREFIX:
			if nm.begins_with(p):
				var k := model_of(nm.substr(p.length()))
				if k != "" and part(ALL[k][1]): _todo.append([d.get_instance_id(), k])
				return
	elif d is MeshInstance3D:
		if d.has_meta(&"i656"):
			if part("wires"): _line(d)
		elif d.has_meta(&"i1067"):      # i1067: the gardening corners
			var m: Array = d.get_meta(&"i1067"); var nm: String = m[0]; var w: Array = preload("res://scripts/level/i1067/i1067.gd").ROW[nm]
			if part(w[1]):
				for c: Node in d.get_children(): if c.name.begins_with("P532_"): Fix499.drawn(c as MeshInstance3D)
				Fix499.drawn(d); _thing(nm, w, d, d.global_transform, _boxes(w[0], m[1]), { mi = d, node = d, loc = d.transform })
		elif I761.on() and part("props"):
			var k := I761.model(d)
			if k != "": _single(d, k)

static func model_of(rest: String) -> String:
	if ALL.has(rest): return rest
	var f := rest.find("_models_") if I761.on() else -1          # "barge_res__models_market_mk_jars_glb"
	if f >= 0: rest = rest.substr(f + 8).trim_suffix("_glb")
	var u := rest.find("_")          # "viaduct_rt_lamp_twin", "terrace_mk_sacks": the zone comes first
	return rest.substr(u + 1) if u > 0 and ALL.has(rest.substr(u + 1)) else ""

func _batch(id: int, k: String) -> void:
	var g := instance_from_id(id) as MultiMeshInstance3D
	if g == null or not g.is_inside_tree() or g.multimesh == null or g.multimesh.mesh == null: return
	var mm := g.multimesh
	var xs: Array = []
	for m in [&"xforms", &"xfs", &"use371_xfs"]: if g.has_meta(m): xs = g.get_meta(m); break
	var box := mm.mesh.get_aabb()
	for i in mm.instance_count:
		var x: Transform3D = Transform3D.IDENTITY
		if not _dummy: x = mm.get_instance_transform(i)
		elif i < xs.size(): x = xs[i]
		else: return
		if _shrunk(x):                 # hidden for now (or for good): it can answer once it is drawn again
			if i >= xs.size(): continue
			x = xs[i]
			if _shrunk(x): continue
		_thing(k, I798.row(k, ALL[k]), g, x, _boxes(ALL[k][0], box), { mm = mm, i = i, node = g })

## where a hit counts: the whole box, or for a post its stem and its head
static func _boxes(kind: String, b: AABB) -> Array:
	if kind != "post": return [b.grow(0.05)]
	var c := b.get_center(); var head := b.size.y * 0.3
	var stem := AABB(Vector3(-0.16, b.position.y, -0.16), Vector3(0.32, b.size.y, 0.32))
	return [stem, AABB(Vector3(b.position.x, b.end.y - head, b.position.z), Vector3(b.size.x, head, b.size.z)) if c.y > 0.0 else b]

## i761: a prop with a mesh node of its own
func _single(mi: MeshInstance3D, k: String) -> void:
	Fix499.drawn(mi)
	_thing(k.get_file().get_basename(), I798.row(k.get_file().get_basename(), I761.MODELS[k]), mi, mi.global_transform, _boxes("rock", mi.mesh.get_aabb()), { mi = mi, node = mi, loc = mi.transform })

func _line(mi: MeshInstance3D) -> void:
	var m: Array = mi.get_meta(&"i656")
	var a: Vector3 = mi.global_transform * (m[0] as Vector3); var b: Vector3 = mi.global_transform * (m[1] as Vector3)
	if Vector2(b.x - a.x, b.z - a.z).length() < 1.0 or float(m[3]) < 0.1: return           # hangs straight down or is taut: no belly to shake
	Fix499.drawn(mi)
	_thing(m[2], LINE[m[2]], mi, mi.global_transform, [], { line = mi, node = mi, a = a, b = b, low = float(m[3]) })

func _thing(nm: String, w: Array, g: Node3D, x: Transform3D, boxes: Array, more: Dictionary) -> void:
	var e := { name = nm, w = w, x = x, boxes = boxes, cd = 0.0, t = 0.0, z = Vector2.ZERO, amp = 0.0, dir = Vector3.FORWARD, live = false, wait = false }
	e.merge(more)
	if e.has("line"):
		e.at = ((e.a as Vector3) + (e.b as Vector3)) * 0.5; e.rad = (e.a as Vector3).distance_to(e.b) * 0.5 + 0.5
	else:
		var wx := x if e.has("mi") else g.global_transform * x
		e.inv = wx.affine_inverse()
		var bb: AABB = wx * ((boxes[0] as AABB).merge(boxes[-1]))
		e.at = bb.get_center(); e.rad = bb.size.length() * 0.5; e.low_y = bb.position.y + 0.05      # (the box was grown by that)
	things.append(e)

static func _shrunk(x: Transform3D) -> bool: return x.basis.x.length_squared() < 0.0001

func counts() -> Dictionary:
	var o := {}
	for e in things: o[e.name] = int(o.get(e.name, 0)) + 1
	return o

# ------------------------------------------------------------------ what Vesk does
func flight(a: Vector3, b: Vector3, dir: Vector3, over := false) -> void:
	var c := I881.end_of(a, b) if over and I881.on() else b      # i881: up to where it really ended
	for e in near:
		if not _crosses(e, a, b): continue
		if c != Vector3.INF: I881.through(self, e, a, c, over)
		if e.cd > _clock: continue
		_answer(e, dir, 1.0, (e.at as Vector3).clamp(a.min(b), a.max(b)))

func _crosses(e: Dictionary, a: Vector3, b: Vector3) -> bool:
	var r: float = e.rad
	if Geometry3D.get_closest_point_to_segment(e.at, a, b).distance_squared_to(e.at) > r * r: return false
	if e.has("line"): return _gap(e, a, b) < 0.2
	var p: Vector3 = (e.inv as Transform3D) * a; var q: Vector3 = (e.inv as Transform3D) * b
	for bx: AABB in e.boxes: if bx.has_point(p) or bx.has_point(q) or bx.intersects_segment(p, q): return true
	return false

## how near a-b comes to a hanging line
func _gap(e: Dictionary, a: Vector3, b: Vector3) -> float:
	var d := INF; var p: Vector3 = e.a
	for i in range(1, 9):
		var u := i / 8.0
		var q: Vector3 = (e.a as Vector3).lerp(e.b, u) - Vector3(0, float(e.low) * 4.0 * u * (1.0 - u), 0)
		var c := Geometry3D.get_closest_points_between_segments(p, q, a, b)
		d = minf(d, c[0].distance_to(c[1])); p = q
	return d

## how far a thing is from p (0 inside its box)
func _dist(e: Dictionary, p: Vector3) -> float:
	if e.has("line"): return _gap(e, p, p + Vector3(0, 0.01, 0))
	var d := INF; var l: Vector3 = (e.inv as Transform3D) * p
	for bx: AABB in e.boxes: d = minf(d, (l - l.clamp(bx.position, bx.end)).length() * (e.x as Transform3D).basis.x.length())
	return d

func shot(p: Vector3, n: Vector3) -> void:
	if I881.on(): I881.ended(p, made_of(p, n) != "")
	_strike(p, -n, 0.3, 1.0)
func enemy_shot(p: Vector3, dir: Vector3) -> void: _strike(p, dir, 0.3, I798.ENEMY)

## i798: the surface of the thing that was hit at p ("" = none of these, or not known)
func made_of(p: Vector3, n: Vector3) -> String:
	var pl = Game.player
	var far: bool = pl == null or (pl.global_position as Vector3).distance_squared_to(p) > (NEAR_R - 5.0) * (NEAR_R - 5.0)
	var best := ""; var bd := I798.REACH
	for e in (things if far else near):
		var c: Vector3 = e.at; var r: float = float(e.rad) + I798.REACH
		if c.distance_squared_to(p) > r * r or not I798.MADE.has(e.name) or not is_instance_valid(e.node): continue
		if n.y > 0.7 and p.y < e.low_y + 0.06: continue          # the floor under it
		var d := _dist(e, p)
		if d < bd: bd = d; best = I798.MADE[e.name]
	return best

## the thing nearest to a blow answers it (one blow, one thing)
func _strike(p: Vector3, dir: Vector3, r: float, power: float) -> void:
	var best = null; var bd := r
	for e in near:
		if (e.at as Vector3).distance_to(p) > float(e.rad) + r: continue
		var d := _dist(e, p)
		if d < bd: bd = d; best = e
	if best != null: _answer(best, dir, power, p)

func _round(p: Vector3, r: float, power: float, fwd := Vector3.ZERO) -> void:
	for e in near:
		if e.cd > _clock or (e.at as Vector3).distance_to(p) > float(e.rad) + r: continue
		var d := _dist(e, p)
		if d > r: continue
		var out: Vector3 = (e.at as Vector3) - p
		_answer(e, out if fwd == Vector3.ZERO else fwd, power * (1.0 - 0.5 * d / r), p)

func _answer(e: Dictionary, dir: Vector3, power: float, at: Vector3) -> void:
	if e.cd > _clock or not is_instance_valid(e.node): return
	if not e.live and e.has("mm") and not _dummy:
		var now: Transform3D = (e.mm as MultiMesh).get_instance_transform(e.i)
		if _shrunk(now): return                     # the camera or the clean-up has taken it away
		e.x = now
	var soft := 0.0
	e.cd = _clock + (0.65 if e.w[0] == "bag" else 0.3)
	if e.w[1] == "props" and B394.in_fight(): e.cd = _clock + 0.6; soft = 4.0      # i761: cover under fire doesn't drum over the fight
	var d := Vector3(dir.x, 0, dir.z)
	d = d.normalized() if d.length() > 0.05 else Vector3.FORWARD
	e.amp = clampf(power, 0.2, 1.0) * (0.6 if Game.calm() else 1.0); e.t = 0.0
	var back: bool = e.live and d.dot(e.dir) < 0.0       # hit again from the other side while it still swings
	e.z = ((e.z as Vector2) + Vector2(0, -e.amp if back else e.amp)).limit_length(1.0)
	if not e.live:
		e.dir = d; e.live = true; e.wait = false; live.append(e)
		if e.has("mm"): Fix499.drawn_mm(e.mm)
	stats.answers += 1
	L882.tipped(e, at)
	if power > 0.45: preload("res://scripts/level/l917/l917.gd").ping(at, 0)     # l917: people beside it jump or look
	kicked[e.name] = int(kicked.get(e.name, 0)) + 1
	var w: Array = e.w
	if w[0] == "sack" and power > 0.5 and not B394.in_fight(): FX.dust(at, 3, 0.45)
	if w.size() > 8 and power > 0.5: FX.sparks(at, Color(1.0, 0.85, 0.5), 4, 3.0)      # i761: the electrics
	if _voice_f != _frames and AE.play3(w[5], at, float(w[6]) - 6.0 * (1.0 - power) - soft, w[7], 0.07, 0.12): _voice_f = _frames     # one new voice a frame

# ------------------------------------------------------------------ per frame
func _process(dt: float) -> void:
	var t0 := Time.get_ticks_usec()
	_tick(F887.cap(dt))
	us = Time.get_ticks_usec() - t0

func _tick(dt: float) -> void:
	_frames += 1
	if _frames == READY_F: _walk = S435.Walk.new(L)
	if _walk != null:
		if _walk.step(Time.get_ticks_usec() + SLICE_US, _visit): _walk = null
		return
	if _frames < READY_F: return
	if not _todo.is_empty():
		var q: Array = _todo.pop_back(); _batch(q[0], q[1]); return
	if not stats.ready:
		stats.ready = true
		I881.list(things)
		load("res://scripts/level/l828/l828.gd")._try()
		if log_on: print("[i656] ready at frame ", _frames, ": ", counts())
	I881.read(_frames)
	_clock += dt
	var pl = Game.player
	if pl != null and is_instance_valid(pl):
		var pp: Vector3 = pl.global_position
		_near_t -= dt
		if _near_t <= 0.0:
			_near_t = 0.25; near.clear()
			for e in things: if (e.at as Vector3).distance_squared_to(pp) < NEAR_R * NEAR_R: near.append(e)
		_moves(pl, pp)
	for i in range(live.size() - 1, -1, -1): if not _pose(live[i], dt): live[i].live = false; live.remove_at(i)

func _moves(pl, pp: Vector3) -> void:
	if not pl.grounded: _vy = minf(_vy, pl.velocity.y)
	elif not _was_ground:
		var hit := -_vy; _vy = 0.0
		if hit > 8.0:
			var k := clampf(hit / 20.0, 0.35, 0.9)
			_round(pp + Vector3(0, 0.2, 0), 1.0 + 1.6 * k, k)
	_was_ground = pl.grounded
	if pl.dash_t > 0.0: _round(pp + Vector3(0, 0.7, 0), 0.9, 0.7, Vector3(pl.velocity.x, 0, pl.velocity.z))
	preload("res://scripts/level/i948/i948.gd").run(self, pl, pp, get_process_delta_time(), B394.in_fight())     # i948: what he runs into
	var mh: float = pl.melee_hit                    # the moment the wrench lands, as props211
	if _swing_prev > 0.0 and mh <= 0.0:
		var f := Vector3(sin(pl.face_yaw), 0, cos(pl.face_yaw))
		_strike(pp + f * 1.2 + Vector3(0, 0.8, 0), f, 1.0, 1.0)
	_swing_prev = mh

# ------------------------------------------------------------------ the moves; false once it is over (the piece is back exactly where it was)
func _pose(e: Dictionary, dt: float) -> bool:
	if not is_instance_valid(e.node): return false
	e.t = float(e.t) + dt
	e.z = (e.z as Vector2).rotated(-float(e.w[3]) * dt) * exp(-float(e.w[4]) * dt)     # a damped swing, right at any frame rate
	var over: bool = (e.z as Vector2).length() < 0.03 if e.w[0] != "bag" else float(e.t) > 0.62
	if over: e.z = Vector2.ZERO
	if e.has("line"):
		(e.line as MeshInstance3D).global_transform = e.x if over else _belly(e) * (e.x as Transform3D)
		return not over
	if e.has("mi"):
		if over: (e.mi as MeshInstance3D).transform = e.loc
		else: (e.mi as MeshInstance3D).global_transform = _move(e, e.x) * (e.x as Transform3D)
		return not over
	var mm: MultiMesh = e.mm
	if not _dummy:
		if _shrunk(mm.get_instance_transform(e.i)): e.wait = true; return true      # taken away in mid-swing: whoever did puts back what it saw then,
		if e.wait: _put(e, e.x); e.wait = false; return false                      # so it is set straight when it returns
	var y: Transform3D = e.x
	if over: _put(e, y); return false
	var g: Transform3D = (e.node as Node3D).global_transform
	_put(e, g.affine_inverse() * _move(e, g * y) * g * y)
	return true

func _put(e: Dictionary, x: Transform3D) -> void: D506.put(e.mm, e.i, x)

static func _about(b: Basis, p: Vector3) -> Transform3D: return Transform3D(b, p - b * p)

## the turn, squash or hop at this moment, in world space
func _move(e: Dictionary, wx: Transform3D) -> Transform3D:
	var w: Array = e.w; var k := float(w[2]) * (e.z as Vector2).x
	match String(w[0]):
		"rock": return I761.rock(e.boxes[0], wx, e.dir, k)
		"post", "flat": return _about(Basis(Vector3.UP.cross(e.dir).normalized(), k), wx * Vector3(0, (e.boxes[0] as AABB).position.y, 0))
		"sack": return _about(Basis.from_scale(Vector3(1.0 + k * 0.5, 1.0 - k, 1.0 + k * 0.5)), wx.origin)
	var u := float(e.t) / 0.36; var v := (float(e.t) - 0.36) / 0.26        # a bag: up, down and one small bounce
	var h := float(w[2]) * float(e.amp) * (4.0 * u * (1.0 - u) if u < 1.0 else 0.8 * v * (1.0 - v))
	var tip := float(e.amp) * (0.22 * sin(u * PI) if u < 1.0 else -0.05 * sin(v * PI))
	var m := _about(Basis(Vector3.UP.cross(e.dir).normalized(), tip), wx.origin)
	m.origin.y += h + absf(tip) * 0.25         # tipped, not through the floor
	return m

## a hanging line shaken at its belly. How far a point hangs under the chord a-b is linear in the point, so one matrix moves the
## belly most and the ends not at all
static func _belly(e: Dictionary) -> Transform3D:
	var k := float(e.w[2]) * (e.z as Vector2).x
	var a: Vector3 = e.a; var run := (e.b as Vector3) - a
	var flat := Vector3(run.x, 0, run.z); var ln := flat.length()
	var grad := flat / ln * (run.y / ln) - Vector3.UP            # d(hang) / d(point)
	var side := Vector3.UP.cross(flat / ln)
	if side.dot(e.dir) < 0.0: side = -side
	var mv := (side + Vector3.UP * 0.5) * k
	return _about(Basis(Vector3.RIGHT + mv * grad.x, Vector3.UP + mv * grad.y, Vector3.BACK + mv * grad.z), a)
