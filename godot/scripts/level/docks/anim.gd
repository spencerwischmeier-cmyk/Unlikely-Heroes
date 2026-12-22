extends Node3D
## Runs everything that moves in the Cargo Docks and the sky around them: conveyors and the crates riding
## them, swinging jib cranes, forklifts and dock bots on loops, blinking signal lights, the loading-bay doors,
## the floor buttons, loose sprockets on container tops, airship traffic lanes and bird flocks.
## Built by depot.gd / sky.gd, which fill the arrays below.

var belts: Array = []      # { body: StaticBody3D, dir: Vector3, speed: float, mat: StandardMaterial3D, scroll: float, id }
var riders: Array = []     # { body: AnimatableBody3D, a: Vector3, b: Vector3, belt: Dictionary, u: float }
var cranes: Array = []     # { node: Node3D, base: float, amp: float, w: float, ph: float, hang: Node3D, last_dir: float }
var loopers: Array = []    # { node: Node3D, pts: PackedVector3Array, len: float, speed: float, d: float, beep: bool }
var blinkers: Array = []   # { mat: StandardMaterial3D, on: float, period: float, ph: float, color: Color }
var doors: Array = []      # { node: Node3D, open_y: float, closed_y: float, trigger: AABB or null, id, open: bool }
var buttons: Array = []    # { pos: Vector3, r: float, y: float, cap: Node3D, fn: Callable, done: bool, once: bool }
var sprockets: Array = []  # { node: Node3D, pos: Vector3, taken: bool }
var lanes: Array = []      # { node: Node3D, a: Vector3, b: Vector3, speed: float, u: float, bob: float }
var flocks: Array = []     # { node: Node3D, c: Vector3, r: Vector2, h: float, w: float, ph: float }
var spinners: Array = []   # { node: Node3D, axis: Vector3, speed: float }
var bobbers: Array = []    # { node: Node3D, base: Vector3, amp: float, w: float, ph: float, roll: float }
var powerlines: Array = [] # { mat: StandardMaterial3D, turbine: int, on: bool } lit once that turbine spins
var triggers: Array = []   # { box: AABB, fn: Callable, done: bool } one-shot (voice lines on entering a spot)
var horns: Array = []      # { player: AudioStreamPlayer3D, every: float, t: float }
var t := 0.0
const P193 := preload("res://scripts/level/perf193/perf193.gd")
const P495 := preload("res://scripts/level/perf495/perf495.gd")
const P498 := preload("res://scripts/level/phys498/phys498.gd")
const P303 := preload("res://scripts/level/phys303/phys303.gd")
var _spr_box := AABB()
var _spr_n := -1

## phys303: true when Vesk (lp, this node's space) is outside the box round every untaken sprocket's pick-up sphere
func _p303_spr(lp: Vector3) -> bool:
	if sprockets.size() != _spr_n:     # (set back to -1 when one is taken)
		_spr_n = sprockets.size()
		var first := true
		for s in sprockets:
			if s.taken: continue
			var c: Vector3 = s.pos + Vector3(0, -0.4, 0)
			if first: _spr_box = AABB(c, Vector3.ZERO); first = false
			else: _spr_box = _spr_box.expand(c)
		_spr_box = AABB(Vector3(1e9, 1e9, 1e9), Vector3.ZERO) if first else _spr_box.grow(1.4)
	return not _spr_box.has_point(lp)
const O621 := preload("res://scripts/level/o621/o621.gd")
var _sdt := 0.0   # perf193: spinner time saved up between drawn frames

func _physics_process(dt: float) -> void:
	t += dt
	var p: Node3D = Game.player if Game.player else null
	var pp: Vector3 = p.global_position if p else Vector3(1e6, 1e6, 1e6)
	# triggers, doors, buttons and sprockets are stored in this node's own space (the docks' original
	# coordinates; the Spread pass moved the whole area)
	var lp: Vector3 = to_local(pp) if p else pp
	for b in belts:
		b.scroll = fmod(b.scroll + b.speed * dt * 0.5, 1.0)
		if b.mat: b.mat.uv1_offset.x = -b.scroll
	for r in riders:
		var bl: Dictionary = r.belt
		var len: float = (r.b - r.a).length()
		r.u += bl.speed * dt / maxf(len, 0.1)
		if r.u > 1.0 or r.u < 0.0:
			r.u = fposmod(r.u, 1.0)
			r.body.sync_to_physics = false
			r.body.position = r.a.lerp(r.b, r.u)
			r.body.sync_to_physics = true
		else:
			r.body.position = r.a.lerp(r.b, r.u)
	var vis := P193.first_step(get_instance_id())   # perf193: visual-only parts once per drawn frame
	for c in cranes:
		if O621.ON and not vis and c.node.global_position.distance_squared_to(pp) > O621.FAR2: continue     # o621
		var s := sin(t * c.w + c.ph)
		c.node.rotation.y = c.base + c.amp * s
		if c.hang:
			c.hang.rotation.z = cos(t * c.w + c.ph) * 0.08
			c.hang.rotation.x = sin(t * 1.3 + c.ph) * 0.03
		var dirn := signf(cos(t * c.w + c.ph))
		if dirn != c.last_dir:
			c.last_dir = dirn
			if c.node.global_position.distance_to(pp) < 45.0: Snd3.at(self, "docks_crane_whir", c.node.global_position + Vector3(0, 10, 0), -6.0)
	for l in loopers:
		var ldt := dt
		if O621.ON:     # o621: far from Vesk once a drawn frame, by the time of both ticks
			ldt += float(l.get("o621", 0.0))
			var skip: bool = not vis and l.node.global_position.distance_squared_to(pp) > O621.FAR2
			l.o621 = ldt if skip else 0.0
			if skip: continue
		l.d = fposmod(l.d + l.speed * ldt, l.len)
		var q := P495.along(l, l.d) if P495.ON else _along(l.pts, l.d)     # perf495: with the leg lengths kept
		var q2 := P495.along(l, fposmod(l.d + 0.6, l.len)) if P495.ON else _along(l.pts, fposmod(l.d + 0.6, l.len))
		if P495.CHECK: P495.count("loop", q == _along(l.pts, l.d) and q2 == _along(l.pts, fposmod(l.d + 0.6, l.len)))
		var n: Node3D = l.node
		n.position = q
		var fw := q2 - q
		if fw.length_squared() > 1e-4:
			n.rotation.y = lerp_angle(n.rotation.y, atan2(fw.x, fw.z) + l.get("yaw_off", 0.0), 1.0 - exp(-6.0 * ldt))
	for bk in blinkers:
		if not vis: break
		if P495.ON and t < float(bk.get("p495_t", 0.0)):     # perf495: not before its next flip
			if P495.CHECK: P495.count("blink", is_equal_approx(bk.mat.emission_energy_multiplier, bk.peak if fposmod(t / bk.period + bk.ph, 1.0) < bk.on else bk.low))
			continue
		var ph: float = fposmod(t / bk.period + bk.ph, 1.0)
		var e: float = bk.peak if ph < bk.on else bk.low
		if P495.ON: bk.p495_t = P495.blink_until(t, bk, ph)
		if not P193.ON or bk.mat.emission_energy_multiplier != e: bk.mat.emission_energy_multiplier = e   # perf193: write only on a change
	if not powerlines.is_empty() and Game.level:
		var tbs: Array = Game.level.get("turbines")
		for pl in powerlines:
			if not pl.on and pl.turbine < tbs.size() and tbs[pl.turbine].spin > 1.0:
				pl.on = true; pl.mat.emission = Color(0.3, 0.95, 1.0)
			pl.mat.emission_energy_multiplier = (3.0 + 2.0 * sin(t * 4.0 + pl.turbine)) if pl.on else 0.6
	for tg in triggers:
		if not tg.done and (tg.box as AABB).has_point(lp) and not preload("res://scripts/level/voice498/voice498.gd").hush():   # voice498: a City Run is on: next time
			tg.done = true; tg.fn.call()
	for d in doors:
		if d.trigger != null and not d.open and (d.trigger as AABB).has_point(lp): open_door(d)
	for bt in buttons:
		if bt.done and bt.once: continue
		var hit: bool = absf(lp.y - bt.y) < 0.6 and Vector2(lp.x - bt.pos.x, lp.z - bt.pos.z).length() < bt.r
		if hit and not bt.down:
			bt.down = true
			if not bt.done or not bt.once:
				bt.done = true
				bt.fn.call()
			var tw := create_tween(); tw.tween_property(bt.cap, "position:y", -0.12, 0.12)
		elif not hit and bt.down:
			bt.down = false
			if not bt.once:
				var tw2 := create_tween(); tw2.tween_property(bt.cap, "position:y", 0.0, 0.2)
	var p303 := P303.ON and _p303_spr(lp)     # phys303: Vesk nowhere near any sprocket, none can be taken this tick
	var cl := Vector3.INF
	var fr: Array = []      # phys498: the picture's edges
	if P303.ON and vis and get_viewport().get_camera_3d():
		var cam := get_viewport().get_camera_3d()
		cl = to_local(cam.global_position)
		if P498.ON: fr = P498.edges(self, cam)
	for s in ([] if p303 and (not vis or P495.idle(self, sprockets, "node")) else P498.nuts(self, sprockets, lp, cl)):     # perf495: none in reach or on screen
		if s.taken: continue
		var n: Node3D = s.node
		# (phys303: the spin is a function of time, so one past its draw distance needs no writes)
		if vis and (cl == Vector3.INF or (cl.distance_squared_to(s.pos) < P303.draw_r2(n, s) and P498.seen(fr, s.pos))): n.rotation.y = t * 2.4 + s.pos.x; n.position.y = s.pos.y + sin(t * 2.0 + s.pos.z) * 0.12
		if p303:
			if P303.CHECK:
				P303.checks += 1
				if lp.distance_to(s.pos + Vector3(0, -0.4, 0)) < 1.3: P303.misses += 1
			continue
		if lp.distance_to(s.pos + Vector3(0, -0.4, 0)) < 1.3:
			s.taken = true
			_spr_n = -1
			Game.add_nuts(s.value)
			Snd.play("nut_pickup", -6, 0.15, 0.03)
			var tw := create_tween().set_parallel()
			tw.tween_property(n, "position:y", n.position.y + 1.2, 0.25)
			tw.tween_property(n, "scale", Vector3.ONE * 0.05, 0.25)
			tw.chain().tween_callback(n.queue_free)
	for ln in lanes:
		if not vis: ln.u = fposmod(ln.u + ln.speed * dt / ln.len, 1.0); continue
		ln.u = fposmod(ln.u + ln.speed * dt / ln.len, 1.0)
		var pos: Vector3 = ln.a.lerp(ln.b, ln.u)
		pos.y += sin(t * 0.4 + ln.bob) * 1.5
		ln.node.position = pos
	for f in (flocks if vis else []):
		var a: float = t * f.w + f.ph
		var c: Vector3 = f.c + Vector3(cos(a) * f.r.x, sin(a * 2.0) * f.h, sin(a) * f.r.y)
		var a2: float = a + 0.05
		var c2: Vector3 = f.c + Vector3(cos(a2) * f.r.x, sin(a2 * 2.0) * f.h, sin(a2) * f.r.y)
		f.node.position = c
		var fw := c2 - c
		f.node.rotation.y = atan2(fw.x, fw.z)
	_sdt += dt
	for sp in (spinners if vis else []):
		sp.node.rotate_object_local(sp.axis, sp.speed * _sdt)
	if vis: _sdt = 0.0
	for bb in bobbers:
		bb.node.position = bb.base + Vector3(0, sin(t * bb.w + bb.ph) * bb.amp, 0)
		bb.node.rotation.z = sin(t * bb.w * 0.7 + bb.ph) * bb.roll
	for h in horns:
		h.t -= dt
		if h.t <= 0.0:
			h.t = h.every + randf() * h.every * 0.5
			if h.node.global_position.distance_to(pp) < h.get("near", 140.0): Snd3.at(self, h.sound, h.node.global_position, h.db, 200.0)

func say(ids: Array) -> void:
	for id in ids: Game.say(id)

func _along(pts: PackedVector3Array, d: float) -> Vector3:
	var acc := 0.0
	var n := pts.size()
	for i in n:
		var a := pts[i]; var b := pts[(i + 1) % n]
		var l := a.distance_to(b)
		if acc + l >= d: return a.lerp(b, (d - acc) / maxf(l, 0.001))
		acc += l
	return pts[0]

static func loop_len(pts: PackedVector3Array) -> float:
	var s := 0.0
	for i in pts.size(): s += pts[i].distance_to(pts[(i + 1) % pts.size()])
	return s

func open_door(d: Dictionary) -> void:
	if d.open: return
	d.open = true
	var n: Node3D = d.node
	Snd3.at(self, "docks_door_roll", n.global_position + Vector3(0, 2, 0), 0.0)
	var tw := create_tween()
	tw.tween_property(n, "position:y", d.open_y, 2.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func open_door_id(id: String) -> void:
	for d in doors:
		if d.id == id: open_door(d)

func set_belt(id: String, speed: float) -> void:
	for b in belts:
		if b.id == id:
			b.speed = speed
			(b.body as StaticBody3D).constant_linear_velocity = b.dir * speed

## Tiny positional one-shot player for the docks' own sounds (mp3s in audio/sfx/docks_*; Snd only loads oggs).
class Snd3:
	static var _cache := {}
	static func at(host: Node, name: String, pos: Vector3, db := 0.0, max_d := 90.0) -> void:
		var path := "res://audio/sfx/%s.mp3" % name
		if not _cache.has(name):
			_cache[name] = load(path) if ResourceLoader.exists(path) else null
		var s: AudioStream = _cache[name]
		if s == null: return
		var p := AudioStreamPlayer3D.new()
		p.stream = s; p.volume_db = db; p.unit_size = 10.0; p.max_distance = max_d
		p.pitch_scale = randf_range(0.95, 1.05)
		host.add_child(p); p.global_position = pos
		p.finished.connect(p.queue_free)
		p.play()

	## A looping ambient emitter (the conveyors, the harbor bed).
	static func loop(host: Node, name: String, pos: Vector3, db := 0.0, unit := 10.0, max_d := 60.0) -> AudioStreamPlayer3D:
		var path := "res://audio/sfx/%s.mp3" % name
		if not ResourceLoader.exists(path): return null
		var s: AudioStream = load(path).duplicate()
		if s is AudioStreamMP3: (s as AudioStreamMP3).loop = true
		var p := AudioStreamPlayer3D.new()
		p.stream = s; p.volume_db = db; p.unit_size = unit; p.max_distance = max_d; p.autoplay = true
		host.add_child(p); p.global_position = pos
		return p
