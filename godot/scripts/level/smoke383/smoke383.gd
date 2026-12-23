extends Node
## smoke383 (H183, level 1): smoke, steam and dust drift with the shared wind and stay under roofs. `--no-smoke383` = off.
## Report: /mnt/project-files/manager/smoke383/report.md. Probe: `--smoke383-probe` (smoke383_probe.gd).
##
## What was wrong: every smoke source had its own hand-typed drift. vfx76's chimneys, vents, pipe leaks and generator
## exhaust, chaos.gd's fire smoke, the pier mist and the yard/terrace/depot puffs all leaned toward +x (east), while
## wind225 blows every flag, awning and tree toward +z (0.35, 0.94): a chimney's wisp went one way while the bunting
## beside it flew the other, and the big FogVolume smoke columns leaned east as well. None of it answered a gust. Some
## plumes rose straight through the deck or roof above them; the vfx76 sweep hid a plume the instant Vesk passed 40 m,
## puffs and all (a hard pop), and zzz_perf's far cut-off (140/260 m) had no fade. Emitters with pulse bursts and a
## fixed lifetime breathed in an exact, visible loop.
##
## What this does (existing emitters and shaders only; nothing new is drawn, no colour or glow change):
##   drift    each buoyant smoke/steam/mist/dust emitter's sideways pull and nozzle tilt point down wind225's direction
##            (magnitude kept, a small floor for ones that rose dead straight); the FogVolume columns are turned so
##            their lean goes downwind too.
##   gusts    10 times a second the sideways pull (and each column's lean) follows wind225's gust band at that spot
##            (strength_at, on the shaders' clock), so a plume bends as the band rolls through, in step with the flags.
##            Reduced flashing (Game.calm()) halves the swing. Phones: wind225 is off there, so no gust tick.
##   roofs    once per emitter, the path of a puff (its speed, pull at the strongest gust, damping, size) is walked
##            with a few short rays; if it would touch a ceiling, deck underside or wall, the emitter's lifetime is
##            cut so the puff has faded out before it gets there (amount scaled with it: same density); one born
##            right under a lid (a fire's smoke under a roof) stops climbing and rolls out sideways under it toward the
##            open side, in smaller puffs on a shorter, denser life (_spread_under).
##   fades    a ramp that does not end transparent gets its last stop faded; the far cut-off gets a fade margin
##            (PC); vfx76's sleep sweep stops emitting and lets the puffs in the air finish before hiding (linger()).
##   phase    lifetime and emission randomness and a small speed jitter, so pulses and neighbours do not repeat
##            in lock-step.
##   fight    FX's pooled smoke/dust bursts (explosions, fx59 booms, kick216 dust) drift downwind with the gust at
##            that spot; a smoke burst under a low ceiling spreads under it instead of rising through it.
## Cost: one sliced scan after the build (plus node_added for late emitters), ~10-25 rays per emitter once, then a
## 10 Hz loop setting one vector per shared process material / one float per column near the camera. No nodes,
## meshes, materials, lights or instance uniforms added.
const Device := preload("res://scripts/device.gd")
const W225 := preload("res://scripts/level/wind225/wind225.gd")
const W365 := preload("res://scripts/level/windsnd365/windsnd365.gd")

static var off: bool = OS.get_cmdline_user_args().has("--no-smoke383")
static var inst = null
static func on() -> bool: return not off

## names that are never smoke (sparks, embers, leaves, drops ...)
const SKIP := ["spark", "ember", "leaf", "petal", "mote", "spray", "bird", "fire", "flame", "drip", "rain", "drop", "shimmer",
	"confetti", "coin", "star", "bubble", "splash", "water", "glint", "firefly", "snow", "flake", "weld", "bolt", "zap", "heal",
	"pickup", "trail", "jet", "fountain"]
const FLOOR := { smoke = 0.45, steam = 0.35, mist = 0.25, dust = 0.3 }   # m/s² sideways pull at least (calm air mean)
const GUST_GAIN := 1.6       # how much more than the cloth a plume answers the band (its pull is small to start with)
const MEAN := 0.915          # strength_at's mean over a band period (0.7 + 0.6 * (0.75 * 5/16 + 0.25 * 0.5))

var L: Node
var _phone := Device.phone()
var _gusts := W225.on()                          # phones / --no-wind225: static direction only
var _log := OS.get_cmdline_user_args().has("--smoke383-log")
var _frames := 0
var _t := 0.0
var _seen := {}                                  # emitter instance id -> true
var _pms := {}                                   # ParticleProcessMaterial -> {m, gy, users: []}
var _cpu: Array = []                             # {p, m, gy}
var _cols: Array = []                            # {fv, mat, lean, pos}
var _queue: Array = []                           # emitters waiting for their roof check (physics frames)
var _late: Array = []                            # [node, frame added]
var _linger: Array = []                          # [emitter, hide at msec]
var stats := { smoke = 0, steam = 0, mist = 0, dust = 0, cols = 0, clamped = 0, spread = 0, faded = 0, ranged = 0, fx = 0, fx_roof = 0 }
var clamps: Array = []                           # [name, pos, old life, new life] (probe/log)

static func wdir3() -> Vector3:
	var d := W225.dir()
	return Vector3(d.x, 0.0, d.y)

func _ready() -> void:
	inst = self
	process_priority = 210
	get_tree().node_added.connect(_on_added)

func _exit_tree() -> void:
	if inst == self: inst = null

func _on_added(n: Node) -> void:
	if (n is GPUParticles3D or n is CPUParticles3D or n is FogVolume) and _frames > 0: _late.append([n, _frames])

# ------------------------------------------------------------------ classification
static func _draw_mat(p: GeometryInstance3D) -> Material:
	if p.material_override: return p.material_override
	var mesh: Mesh = (p as GPUParticles3D).draw_pass_1 if p is GPUParticles3D else (p as CPUParticles3D).mesh
	if mesh == null or mesh.get_surface_count() == 0: return null
	if mesh is PrimitiveMesh and (mesh as PrimitiveMesh).material: return (mesh as PrimitiveMesh).material
	return mesh.surface_get_material(0)

static func _additive(m: Material) -> bool:
	if m is BaseMaterial3D: return (m as BaseMaterial3D).blend_mode == BaseMaterial3D.BLEND_MODE_ADD
	if m is ShaderMaterial and (m as ShaderMaterial).shader: return (m as ShaderMaterial).shader.code.contains("blend_add")
	return false

## "" (not smoke), "smoke", "steam", "mist" or "dust"
static func classify(p: Node) -> String:
	if not (p is GPUParticles3D or p is CPUParticles3D): return ""
	if p.has_meta(&"s383"): return String(p.get_meta(&"s383"))      # adopted (its lifetime may since have been cut)
	var nm := (String(p.name) + " " + String(p.get_parent().name if p.get_parent() else "")).to_lower()
	for s in SKIP: if nm.contains(s): return ""
	var g: Vector3; var d: Vector3; var life: float; var one: bool
	if p is GPUParticles3D:
		var pm := (p as GPUParticles3D).process_material as ParticleProcessMaterial
		if pm == null: return ""
		g = pm.gravity; d = pm.direction; life = p.lifetime; one = p.one_shot
	else:
		var c := p as CPUParticles3D
		g = c.gravity; d = c.direction; life = c.lifetime; one = c.one_shot
	if one or life < 0.9: return ""
	var mo := motion(p)
	if float(mo[2]) > 5.0: return ""                           # fast streaks (updraft columns, gust lines), not a drifting plume
	if p is CPUParticles3D and (p as CPUParticles3D).particle_flag_align_y: return ""
	if p is GPUParticles3D and ((p as GPUParticles3D).process_material as ParticleProcessMaterial).particle_flag_align_y: return ""
	if _additive(_draw_mat(p)): return ""
	if g.y < -0.6: return ""                                    # falls: drops, chunks, leaves
	if d.normalized().y < 0.3 and g.y <= 0.0: return ""         # sprays sideways / downward
	if nm.contains("steam") or nm.contains("vent") or nm.contains("pipe"): return "steam"
	if nm.contains("mist") or nm.contains("fog") or nm.contains("haze") or nm.contains("cloud"): return "mist"
	if nm.contains("dust"): return "dust"
	return "smoke"

## the drawn half-size of a puff at birth and at death (m)
static func radius(p: GeometryInstance3D) -> Vector2:
	var mesh: Mesh = (p as GPUParticles3D).draw_pass_1 if p is GPUParticles3D else (p as CPUParticles3D).mesh
	var s := 0.5
	if mesh is QuadMesh: s = maxf((mesh as QuadMesh).size.x, (mesh as QuadMesh).size.y) * 0.5
	elif mesh: var a := mesh.get_aabb(); s = maxf(a.size.x, a.size.y) * 0.5
	var smax: float; var c0 := 1.0; var c1 := 1.0
	if p is GPUParticles3D:
		var pm := (p as GPUParticles3D).process_material as ParticleProcessMaterial
		smax = pm.scale_max
		if pm.scale_curve is CurveTexture and (pm.scale_curve as CurveTexture).curve:
			var cv := (pm.scale_curve as CurveTexture).curve; c0 = cv.sample(0.0); c1 = cv.sample(1.0)
	else:
		var c := p as CPUParticles3D
		smax = c.scale_amount_max
		if c.scale_amount_curve: c0 = c.scale_amount_curve.sample(0.0); c1 = c.scale_amount_curve.sample(1.0)
	return Vector2(s * smax * c0, s * smax * c1)

## the emitter's motion numbers: [gravity, direction, mean start speed, mean damping, lifetime]
static func motion(p: Node) -> Array:
	if p is GPUParticles3D:
		var pm := (p as GPUParticles3D).process_material as ParticleProcessMaterial
		return [pm.gravity, pm.direction.normalized(), (pm.initial_velocity_min + pm.initial_velocity_max) * 0.5,
			(pm.damping_min + pm.damping_max) * 0.5, (p as GPUParticles3D).lifetime]
	var c := p as CPUParticles3D
	return [c.gravity, c.direction.normalized(), (c.initial_velocity_min + c.initial_velocity_max) * 0.5,
		(c.damping_min + c.damping_max) * 0.5, c.lifetime]

## a mean puff's path from the nozzle: [[t, offset], ...] every `dt` s (the particle shaders' own integration)
static func path(g: Vector3, d: Vector3, v0: float, damp: float, life: float, dt := 0.25) -> Array:
	var out: Array = []
	var v := d * v0; var o := Vector3.ZERO; var t := 0.0
	var h := 0.05
	while t < life - 0.001:
		var steps := int(round(dt / h))
		for i in steps:
			v += g * h
			var s := v.length() - damp * h
			v = v.normalized() * s if s > 0.0 else Vector3.ZERO
			o += v * h
		t += dt
		out.append([minf(t, life), o])
	return out

## first time (s) a puff of this emitter would touch a lid above it (roof, awning, ceiling, deck or walkway underside),
## or -1. `g` is the pull to test with (the strongest gust).
static func first_touch(space: PhysicsDirectSpaceState3D, at: Vector3, g: Vector3, mo: Array, r: Vector2, exclude: Array = []) -> Array:
	var pts := path(g, mo[1], mo[2], mo[3], mo[4])
	var prev := at + Vector3(mo[1]) * 0.15
	var t_prev := 0.0
	for k in pts.size():
		var t: float = pts[k][0]
		var o: Vector3 = at + pts[k][1]
		var rad: float = lerpf(r.x, r.y, t / maxf(0.01, mo[4])) * 0.8
		var seg := o - prev
		var dirn := seg.normalized() if seg.length() > 0.001 else Vector3.UP
		var to := o + dirn * rad
		# the puff's top edge as well (it is a disc, the centre path alone misses a low ceiling)
		for q in [[prev, to], [o, o + Vector3.UP * rad]]:
			if (q[1] - q[0]).length() < 0.01: continue
			var rq := PhysicsRayQueryParameters3D.create(q[0], q[1])
			rq.exclude = exclude
			var hit := space.intersect_ray(rq)
			if hit.is_empty(): continue
			if (hit.normal as Vector3).y > -0.3: continue         # walls and floors: only a lid (roof, awning, deck underside) counts
			if hit.collider is CharacterBody3D or hit.collider is RigidBody3D: continue
			return [t_prev, hit.position, str(hit.collider.name) if hit.collider else "?"]
		prev = o; t_prev = t
	return [-1.0]

## the ramp's alpha at its end (1 when there is none)
static func end_alpha(p: Node) -> float:
	var gr: Gradient = null
	if p is GPUParticles3D:
		var pm := (p as GPUParticles3D).process_material as ParticleProcessMaterial
		if pm and pm.color_ramp is GradientTexture1D: gr = (pm.color_ramp as GradientTexture1D).gradient
		if pm and pm.scale_curve is CurveTexture and (pm.scale_curve as CurveTexture).curve and (pm.scale_curve as CurveTexture).curve.sample(1.0) < 0.05: return 0.0
	else:
		var c := p as CPUParticles3D
		gr = c.color_ramp
		if c.scale_amount_curve and c.scale_amount_curve.sample(1.0) < 0.05: return 0.0
	if gr == null: return 1.0
	return gr.sample(1.0).a

## the gust factor for a plume at `p` (1 = the band's mean), scaled for smoke and for reduced flashing
func gust_k(p: Vector3) -> float:
	var k := W225.strength_at(p, W365.clk) / (W225.STRENGTH * MEAN)
	var gain := GUST_GAIN * (0.5 if Game.calm() else 1.0)
	return maxf(0.2, 1.0 + (k - 1.0) * gain)

## the calm-air sideways pull smoke383 gave this emitter (m/s²), or -1 when it is not one of its plumes
static func base_pull(p: Node) -> float:
	if inst == null or not is_instance_valid(inst): return -1.0
	if p is GPUParticles3D and inst._pms.has((p as GPUParticles3D).process_material): return float(inst._pms[(p as GPUParticles3D).process_material].m)
	for e in inst._cpu: if e.p == p: return float(e.m)
	return -1.0

static func k_max() -> float:
	var k := (W225.STRENGTH * (0.7 + W225.GUSTY)) / (W225.STRENGTH * MEAN)
	return 1.0 + (k - 1.0) * GUST_GAIN

# ------------------------------------------------------------------ adopt
func _physics_process(_dt: float) -> void:
	_frames += 1
	if L == null or not is_instance_valid(L): return
	if _frames == 4 or _frames == 95 or _frames == 400:
		if _frames == 400: _recheck()      # decks and walkways built late (after the first roof checks)
		await _scan()
	# late emitters (fights, zone builds): adopt a few frames after they were added, once their owner has set them up
	var i := 0
	while i < _late.size():
		var e: Array = _late[i]
		if _frames - int(e[1]) < 4: i += 1; continue
		_late.remove_at(i)
		if is_instance_valid(e[0]) and (e[0] as Node).is_inside_tree() and L.is_ancestor_of(e[0]): _adopt(e[0])
	# roof checks, a few emitters per physics frame
	var n := 0
	while not _queue.is_empty() and n < 6:
		var p = _queue.pop_front()
		if is_instance_valid(p) and (p as Node).is_inside_tree(): _roof(p)
		n += 1

func _recheck() -> void:
	for pm in _pms:
		for u in _pms[pm].users: if is_instance_valid(u) and not _queue.has(u) and not bool(u.local_coords): _queue.append(u)
	for e in _cpu: if is_instance_valid(e.p) and not _queue.has(e.p) and not bool(e.p.local_coords): _queue.append(e.p)

const S435 := preload("res://scripts/level/spike435/spike435.gd")
## spike435: the level walked a slice a physics frame (pre-order, find_children's order): the particles adopted as they
## are met, then the fog volumes, as the two searches below did
func _scan435() -> void:
	var w := S435.Walk.new(L)
	var fogs: Array = []
	var got: Array = []
	var visit := func(n: Node):
		if n is GPUParticles3D or n is CPUParticles3D:
			if S435.CHECK: got.append(n.get_instance_id())
			_adopt(n)
		elif n is FogVolume: fogs.append(n.get_instance_id())
	while not w.step(Time.get_ticks_usec() + S435.SLICE_US, visit):
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
		if L == null or not is_instance_valid(L): return
	if S435.CHECK:
		var old: Array = []
		for p in L.find_children("*", "GeometryInstance3D", true, false): if p is GPUParticles3D or p is CPUParticles3D: old.append(p.get_instance_id())
		var oldf: Array = L.find_children("*", "FogVolume", true, false).map(func(x): return x.get_instance_id())
		var lost := old.filter(func(id): return not _seen.has(id)).size() + oldf.filter(func(id): return not fogs.has(id) and not _seen.has(id)).size()
		S435.check("smoke383 scan", lost == 0, "%d not adopted (walked %d particles, %d fog; now %d / %d)" % [lost, got.size(), fogs.size(), old.size(), oldf.size()])
	for id in fogs:
		var fv = instance_from_id(int(id))
		if fv != null and is_instance_valid(fv): _adopt(fv)
	if _log: print("[smoke383] frame %d: %s" % [_frames, stats])

func _scan() -> void:
	if S435.ON: await _scan435(); return
	var k := 0
	for p in L.find_children("*", "GeometryInstance3D", true, false):
		if is_instance_valid(p) and (p is GPUParticles3D or p is CPUParticles3D): _adopt(p)
		k += 1
		if k % 400 == 0 and not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	for fv in L.find_children("*", "FogVolume", true, false): if is_instance_valid(fv): _adopt(fv)
	if _log: print("[smoke383] frame %d: %s" % [_frames, stats])

func _adopt(p: Node) -> void:
	var id := p.get_instance_id()
	if _seen.has(id): return
	_seen[id] = true
	if p is FogVolume: _column(p); return
	var kind := classify(p)
	if kind == "": return
	p.set_meta(&"s383", kind)
	stats[kind] += 1
	var wd := wdir3()
	var mo := motion(p)
	var g: Vector3 = mo[0]
	var m := maxf(Vector2(g.x, g.z).length(), FLOOR[kind])
	var d: Vector3 = mo[1]
	var tilt := Vector2(d.x, d.z).length()
	var nd := (wd * tilt + Vector3(0, d.y, 0)).normalized() if tilt > 0.001 else d
	var local := bool(p.get("local_coords"))
	var basis_inv := (p as Node3D).global_transform.basis.orthonormalized().inverse() if local else Basis.IDENTITY
	var ng := Vector3(wd.x * m, g.y, wd.z * m)
	if p is GPUParticles3D:
		var gp := p as GPUParticles3D
		var pm := gp.process_material as ParticleProcessMaterial
		if not _pms.has(pm):
			pm.gravity = basis_inv * ng
			pm.direction = basis_inv * nd if tilt > 0.001 else pm.direction
			if pm.lifetime_randomness < 0.15: pm.lifetime_randomness = 0.2
			_pms[pm] = { m = m, gy = g.y, users = [], inv = basis_inv }
			_fade_ramp(pm.color_ramp.gradient if pm.color_ramp is GradientTexture1D else null)
		_pms[pm].users.append(gp)
		if gp.explosiveness > 0.0 and gp.randomness < 0.3: gp.randomness = 0.35
		if is_equal_approx(gp.speed_scale, 1.0): gp.speed_scale = randf_range(0.9, 1.1)
	else:
		var c := p as CPUParticles3D
		c.gravity = basis_inv * ng
		if tilt > 0.001: c.direction = basis_inv * nd
		if c.lifetime_randomness < 0.15: c.lifetime_randomness = 0.2
		if c.explosiveness > 0.0 and c.randomness < 0.3: c.randomness = 0.35
		if is_equal_approx(c.speed_scale, 1.0): c.speed_scale = randf_range(0.9, 1.1)
		_fade_ramp(c.color_ramp)
		_cpu.append({ p = c, m = m, gy = g.y, inv = basis_inv })
	var gi := p as GeometryInstance3D
	if gi.visibility_range_end > 0.0 and gi.visibility_range_fade_mode == GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED and not _phone:
		gi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		gi.visibility_range_end_margin = maxf(gi.visibility_range_end_margin, 20.0)
		stats.ranged += 1
	if not local: _queue.append(p)

func _fade_ramp(gr: Gradient) -> void:
	if gr == null or gr.get_point_count() == 0: return
	if gr.sample(1.0).a <= 0.04: return
	var last := gr.get_point_count() - 1
	var off_last := gr.get_offset(last)
	var c := gr.get_color(last)
	if off_last >= 0.999:
		if last > 0 and gr.get_offset(last - 1) > 0.8: gr.set_offset(last - 1, 0.7)
		gr.set_color(last, Color(c.r, c.g, c.b, 0.0))
	else:
		gr.add_point(1.0, Color(c.r, c.g, c.b, 0.0))
	stats.faded += 1

## shorten the emitter's life so its puffs fade out before they reach a lid
func _roof(p: GeometryInstance3D) -> void:
	var mo := motion(p)
	var g: Vector3 = mo[0]
	var km := k_max()
	var gt := Vector3(g.x * km, g.y, g.z * km)
	var r := radius(p)
	var hit := first_touch(p.get_world_3d().direct_space_state, p.global_position, gt, mo, r)
	var t: float = hit[0]
	if t < 0.0: return
	var life: float = mo[4]
	var nl := maxf(0.5, t * 0.95)
	if nl >= life * 0.97: return
	var gp := p as GPUParticles3D
	var cp := p as CPUParticles3D
	var amt: int = gp.amount if gp else cp.amount
	var na := maxi(2, int(ceil(amt * nl / life)))
	var low := t < 0.3 or nl < minf(1.5, life * 0.5)        # the lid is right over the nozzle: a cut plume would be a mere flicker
	if low and p.has_meta(&"s383_spread"): return            # already rolled out under it (a late recheck): leave it
	if low:
		_spread_under(p, float((hit[1] as Vector3).y - p.global_position.y), life, hit[2])
		return
	if gp:
		gp.lifetime = nl; gp.amount = na; gp.preprocess = minf(gp.preprocess, nl)
	else:
		cp.lifetime = nl; cp.amount = na
	if not p.has_meta(&"s383_l0"):
		p.set_meta(&"s383_l0", life)
		stats.clamped += 1
	clamps.append([String(p.name), p.global_position, float(p.get_meta(&"s383_l0")), nl, hit[2]])
	if _log: print("[smoke383] lid over %s at %s: life %.1f -> %.1f s (%s)" % [p.name, p.global_position.snapped(Vector3.ONE * 0.1), life, nl, hit[2]])

## born right under a lid (a fire under a roof, mist under a deck lip): the smoke stops climbing and rolls out sideways
## under it, downwind toward the open side, in smaller puffs that fit below the lid, on a shorter, denser life (the same
## number of puffs). Its process material is made its own first if it was shared. Checked again until no puff touches.
func _spread_under(p: GeometryInstance3D, h: float, life0: float, lid: String) -> void:
	p.set_meta(&"s383_spread", true)
	var gp := p as GPUParticles3D
	var cp := p as CPUParticles3D
	var wd := wdir3()
	var r := radius(p)
	var f := clampf(maxf(0.25, h * 0.55) / maxf(0.05, r.y), 0.15, 1.0)
	var nl := minf(life0, 3.0)
	var nd := (wd * 0.95 + Vector3.UP * 0.3).normalized()
	if gp:
		var old := gp.process_material as ParticleProcessMaterial
		var pm := old
		if _pms.has(old) and (_pms[old].users as Array).size() > 1:
			pm = old.duplicate() as ParticleProcessMaterial
			(_pms[old].users as Array).erase(gp)
			gp.process_material = pm
			_pms[pm] = { m = _pms[old].m, gy = 0.0, users = [gp], inv = _pms[old].inv }
		elif _pms.has(pm): _pms[pm].gy = 0.0
		pm.gravity = Vector3(pm.gravity.x, 0.0, pm.gravity.z)
		pm.direction = nd; pm.spread = maxf(pm.spread, 25.0)
		pm.initial_velocity_min *= 0.45; pm.initial_velocity_max *= 0.45
		pm.scale_min *= f; pm.scale_max *= f
	else:
		for e in _cpu: if e.p == cp: e.gy = 0.0
		cp.gravity = Vector3(cp.gravity.x, 0.0, cp.gravity.z)
		cp.direction = nd; cp.spread = maxf(cp.spread, 25.0)
		cp.initial_velocity_min *= 0.45; cp.initial_velocity_max *= 0.45
		cp.scale_amount_min *= f; cp.scale_amount_max *= f
	p.set(&"lifetime", nl)
	if gp: gp.preprocess = minf(gp.preprocess, nl)
	# walk it again: shrink the life (and the puffs) until no puff reaches the lid
	var space := p.get_world_3d().direct_space_state
	for i in 4:
		var mo := motion(p)
		var g: Vector3 = mo[0]
		var km := k_max()
		var hit := first_touch(space, p.global_position, Vector3(g.x * km, g.y, g.z * km), mo, radius(p))
		if float(hit[0]) < 0.0: break
		nl = maxf(0.8, float(hit[0]) * 0.95)
		p.set(&"lifetime", nl)
		if gp: (gp.process_material as ParticleProcessMaterial).scale_max *= 0.75; (gp.process_material as ParticleProcessMaterial).scale_min *= 0.75
		else: cp.scale_amount_max *= 0.75; cp.scale_amount_min *= 0.75
	if not p.has_meta(&"s383_l0"):
		p.set_meta(&"s383_l0", life0)
		stats.clamped += 1; stats.spread += 1
	clamps.append([String(p.name) + " (spreads under)", p.global_position, life0, nl, lid])
	if _log: print("[smoke383] %s at %s spreads under %s (%.1f m up): life %.1f -> %.1f s, puffs x%.2f" % [p.name, p.global_position.snapped(Vector3.ONE * 0.1), lid, h, life0, nl, f])

## FogVolume smoke columns (chaos.gd column()): turn the box so its lean (along its own +x) points downwind
func _column(fv: FogVolume) -> void:
	var sm := fv.material as ShaderMaterial
	if sm == null or sm.shader == null or not String(sm.shader.resource_path).contains("smoke_column"): return
	var lean: float = sm.get_shader_parameter("lean") if sm.get_shader_parameter("lean") != null else 0.18
	var w := fv.size.x
	var shift := w * lean * 0.35
	var gt := fv.global_transform
	var bx := gt.basis.x.normalized()
	var foot := gt.origin - bx * shift
	var wd := wdir3()
	var b := Basis(Vector3.UP, atan2(-wd.z, wd.x))
	fv.global_transform = Transform3D(b, foot + wd * shift)
	_cols.append({ fv = fv, mat = sm, lean = lean, pos = foot })
	stats.cols += 1

## vfx76's sleep sweep: keep a plume drawn until the puffs already in the air have faded. True when it will hide it later.
static func linger(p: GeometryInstance3D) -> bool:
	if off or inst == null or not is_instance_valid(inst) or not (p is GPUParticles3D or p is CPUParticles3D): return false
	if not inst._seen.has(p.get_instance_id()) or classify(p) == "": return false
	inst._linger.append([p, preload("res://scripts/level/f939/f939.gd").ms() + int(p.lifetime * 1000.0 * 1.15 + 200.0)])
	return true

# ------------------------------------------------------------------ gusts (10 Hz)
func _process(dt: float) -> void:
	var i := 0
	while i < _linger.size():
		var e: Array = _linger[i]
		var p = e[0]
		if not is_instance_valid(p) or p.emitting: _linger.remove_at(i); continue
		if preload("res://scripts/level/f939/f939.gd").ms() >= int(e[1]): p.visible = false; _linger.remove_at(i); continue
		i += 1
	_t += dt
	if _t < 0.1 or not _gusts: return
	_t = 0.0
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var cp := cam.global_position
	var wd := wdir3()
	for pm in _pms:
		var e: Dictionary = _pms[pm]
		var best := 1e9; var at := Vector3.ZERO
		for u in e.users:
			if not is_instance_valid(u) or not (u as GPUParticles3D).visible: continue
			var d2 := cp.distance_squared_to((u as Node3D).global_position)
			if d2 < best: best = d2; at = (u as Node3D).global_position
		if best > 120.0 * 120.0: continue
		var k := gust_k(at)
		(pm as ParticleProcessMaterial).gravity = e.inv * Vector3(wd.x * e.m * k, e.gy, wd.z * e.m * k)
	for e in _cpu:
		var c = e.p
		if not is_instance_valid(c) or not c.visible: continue
		if cp.distance_squared_to(c.global_position) > 120.0 * 120.0: continue
		var k := gust_k(c.global_position)
		c.gravity = e.inv * Vector3(wd.x * e.m * k, e.gy, wd.z * e.m * k)
	for e in _cols:
		if not is_instance_valid(e.fv): continue
		if cp.distance_squared_to(e.pos) > 400.0 * 400.0: continue
		e.mat.set_shader_parameter("lean", e.lean * gust_k(e.pos + Vector3(0, 10, 0)))

# ------------------------------------------------------------------ FX bursts (fx.gd _emit calls this last)
static var _fx_ray := PhysicsRayQueryParameters3D.new()
## a pooled one-shot burst: smoke and dust (matte, rising or floating) drift downwind with the gust at that spot; a smoke
## burst under a low ceiling spreads under it rather than rising through it
static func fx(p: CPUParticles3D, mat: Material, life: float) -> void:
	if off or inst == null or not is_instance_valid(inst) or p == null: return
	if not (mat is BaseMaterial3D) or _additive(mat) or p.gravity.y < 0.0 or life < 0.4: return
	var at := p.global_position
	var k: float = inst.gust_k(at) if inst._gusts else 1.0
	var wd := wdir3()
	var smoke := life >= 1.0
	var m := (1.4 if smoke else 0.6) * k
	var gy := p.gravity.y
	if smoke:
		p.damping_max = minf(p.damping_max, 1.6)
		_fx_ray.from = at; _fx_ray.to = at + Vector3.UP * 6.0
		var hit := p.get_world_3d().direct_space_state.intersect_ray(_fx_ray)
		if not hit.is_empty() and (hit.normal as Vector3).y < -0.3 and not (hit.collider is CharacterBody3D):
			gy = minf(gy, 0.25); m *= 1.3
			inst.stats.fx_roof += 1
	p.gravity = Vector3(p.gravity.x + wd.x * m, gy, p.gravity.z + wd.z * m)
	inst.stats.fx += 1
