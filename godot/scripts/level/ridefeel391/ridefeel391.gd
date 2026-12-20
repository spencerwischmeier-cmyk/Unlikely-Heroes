extends RefCounted
## ridefeel391: level 1's rides start and stop smoothly, and tell you before they leave (`--no-ridefeel391`).
## See /mnt/project-files/manager/ridefeel391/report.md.
##
## The movers run on a cosine (level_skyharbor._physics_process). For the three that never stop (causeway slider,
## junkyard lookout, cargo lift) that is a smooth back-and-forth. The yard pallet and the mast lift, though, are held at
## their stops (x_geo_edges28 Dwell), and a cosine is at its hardest push exactly where it is cut off: arriving, the
## deck's acceleration dropped from 4.0 m/s2 (pallet) / 2.4 (mast) to 0 in one tick, and leaving it jumped back. That
## is the jolt you feel.
##  - u(): for movers that hold at their stops, each leg runs on smootherstep (speed and acceleration both zero at the
##    ends) instead of the cosine: all of it for the mast lift, mixed 0.6 into the cosine for the sliding yard pallet
##    (see BLEND). Same end points, same leg time and hold times, so ride times and routes are the same.
##  - park_step(): the Tow Line parks the cargo lift at Pier C (setpieces.gd): it was frozen and then pulled there at a
##    flat 14 m/s, from wherever it was and whichever way it was going, and stopped dead on arrival: two one-tick jolts
##    (up to 22 m/s of speed change). Now it keeps its own speed into the park, turns toward Pier C at PARK_A at most
##    and brakes into the stop. Same parking spot; it arrives within about 0.5 s of the old time.
##  - Tell: TELL s before a held ride leaves, its glowing lip brightens and a quiet relay click plays at the deck.
##    The lip eases back once it moves. Reduce-flash keeps the lip change small.
const TELL := 0.45
const GLOW_UP := 2.2
const PARK_A := 45.0          # m/s2: the Tow Line park turns and stops over about 0.3-0.5 s instead of one tick
static var ON := not OS.get_cmdline_user_args().has("--no-ridefeel391")
static var _held := {}        # mover ids that hold at stops (filled by build)
## how much of the smootherstep is mixed into the cosine for decks that slide sideways (1 = all smootherstep: no jolt
## at all, but a 19% faster middle, and a double jump off the yard pallet at top speed then came down 2.0 m from its
## take-off spot on the 4.4 m deck instead of 1.3 m). 0.6 halves the jolt for a 12% faster middle (1.7 m).
## Lifts (straight up/down) always take the full smootherstep. `--ridefeel391-blend=w`
static var BLEND := _arg_f("--ridefeel391-blend=", 0.6)

static func _arg_f(k: String, d: float) -> float:
	for a in OS.get_cmdline_user_args(): if a.begins_with(k): return float(a.substr(k.length()))
	return d

## the deck's place on its line (0 at a, 1 at b) for phase t: the level's own formula, or smootherstep legs for held rides
static func u(m: Dictionary) -> float:
	if not ON or not _held.has(str(m.id)):
		return 0.5 - 0.5 * cos(float(m.t) / float(m.period) * TAU)
	var c := 0.5 - 0.5 * cos(float(m.t) / float(m.period) * TAU)
	var p := fposmod(float(m.t) / float(m.period), 1.0) * 2.0
	var sm := _smoother(p) if p < 1.0 else 1.0 - _smoother(p - 1.0)
	# a lift (straight up/down) takes the full smootherstep: its faster middle moves nothing sideways
	var d: Vector3 = (m.b as Vector3) - (m.a as Vector3)
	var w := 1.0 if absf(d.y) > 0.8 * d.length() else BLEND
	return lerpf(c, sm, w)

static func _smoother(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * x * (x * (x * 6.0 - 15.0) + 10.0)

## one step of the cargo lift moving itself to its park spot `target` at up to `vmax` (replaces move_toward in setpieces)
static func park_step(m: Dictionary, pos: Vector3, target: Vector3, vmax: float, dt: float) -> Vector3:
	if not ON: return pos.move_toward(target, vmax * dt)
	if not m.get("_pk391", false):
		m["_pk391"] = true; m["_pv391"] = m.get("_v391", Vector3.ZERO)
	var v: Vector3 = m.get("_pv391", Vector3.ZERO)
	var to := target - pos
	var d := to.length()
	if d < 0.002 and v.length() < 0.05:
		m["_pv391"] = Vector3.ZERO
		return target
	var want := to / maxf(d, 0.0001) * minf(vmax, sqrt(2.0 * 0.8 * PARK_A * d))
	v = v.move_toward(want, PARK_A * dt)
	# never faster than it can still stop in (so it settles onto the spot instead of arriving at speed)
	var cap := sqrt(2.0 * PARK_A * d)
	if v.length() > cap and v.dot(to) > 0.0: v = v.normalized() * cap
	var step := v * dt
	if step.length() >= d and v.dot(to) > 0.0:
		m["_pv391"] = Vector3.ZERO
		return target
	m["_pv391"] = v
	return pos + step

## late-file build: add the tell node; on its first ticks it finds the stop holds (x_geo_edges28 adds them after the
## late files) and lists the held rides (only those whose holds are on)
static func build(L) -> void:
	if not ON: return
	var tell := Tell.new(); tell.name = "Ridefeel391Tell"; tell.L = L
	L.add_child(tell)

static func _bind(tell, L) -> bool:
	var dw: Node = null
	for c in L.get_children():
		if str(c.name).begins_with("Edges28Dwell") and "list" in c: dw = c; break
	if dw == null: return false
	_held.clear()
	for e in dw.list:
		var m: Dictionary = e.m
		_held[str(m.id)] = true
		var lip: MeshInstance3D = m.get("lip")
		if lip == null or not (lip.material_override is StandardMaterial3D): continue
		var mat: StandardMaterial3D = (lip.material_override as StandardMaterial3D).duplicate()
		lip.material_override = mat
		tell.list.append({"e": e, "m": m, "mat": mat, "e0": mat.emission_energy_multiplier, "k": 0.0, "told": false})
	tell.process_physics_priority = dw.process_physics_priority + 1
	if OS.get_cmdline_user_args().has("--ridefeel391-trace"): print("[ridefeel391] held rides ", _held.keys(), " tells ", tell.list.size())
	return true

class Tell extends Node:
	var list: Array = []
	var L: Node
	var bound := false
	var tries := 0
	var _last := {}
	func _physics_process(dt: float) -> void:
		# every mover's own speed (park_step starts from it) and the park state reset once it runs again
		for m in L.movers:
			var b: Node3D = m.body
			var p: Vector3 = b.position
			if _last.has(b): m["_v391"] = (p - (_last[b] as Vector3)) / dt
			_last[b] = p
			if m.powered: m["_pk391"] = false
		if not bound:
			tries += 1
			bound = _bind_me()
			if not bound and tries > 600: set_physics_process(false)
			return
		var up: float = 1.5 if Game.reduce_flash else GLOW_UP
		for r in list:
			var e: Dictionary = r.e
			var m: Dictionary = r.m
			var holding: bool = m.powered and float(e.hold) > 0.0
			var want := 0.0
			if holding and float(e.hold) <= TELL:
				want = 1.0 - float(e.hold) / TELL
				if not r.told:
					r.told = true
					if preload("res://scripts/level/mix491/mix491.gd").heard((m.body as Node3D).global_position): Snd.at("mast_relay_click", (m.body as Node3D).global_position, -10.0, 0.05, 0.2)   # mix491: only a ride within earshot
			if not holding: r.told = false
			# rises with the countdown, eases off over ~0.3 s once the deck moves
			r.k = want if want > r.k else move_toward(r.k, want, dt / 0.3)
			(r.mat as StandardMaterial3D).emission_energy_multiplier = float(r.e0) * lerpf(1.0, up, float(r.k))
	func _bind_me() -> bool:
		return preload("res://scripts/level/ridefeel391/ridefeel391.gd")._bind(self, L)
