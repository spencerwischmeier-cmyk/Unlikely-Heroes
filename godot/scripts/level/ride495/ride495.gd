extends RefCounted
## ride495: lifts, moving platforms and rides in level 1, third pass after ride276 and ridefeel391. `--no-ride495` = off.
## Probe: ride495_probe.gd. Report: /mnt/project-files/manager/ride495/report.md.
##  SLIDER  The causeway slider rides 4 cm proud of the walkway it runs in (ride276), and its square front edge caught Vesk
##          standing in its way and shoved him along at 6 m/s (up to 9 m) without ever picking him up. Both ends of its
##          deck get a 0.6 m ramp down to the walkway, so it slides in under his feet and he rides it. The ramps are
##          collision only, for Vesk only, and do not carry him themselves (or he would be moved along standing on air
##          ahead of the deck): they sit on their own layer, which is taken out of his platform_floor_layers.
##  CARGO   (ride495_cargo.gd) The cargo lift never waited: 0.6 s at a dock, then up to 27 s until the next chance. It now
##          waits at its docks, and comes when Vesk stands at one. Its speed with him aboard is unchanged.
##  TOW     The Tow Line stopped the lift dead from 8.4 m/s in one physics tick when the barge bit, moved it back onto its
##          line at a flat 4 m/s and sent it off again at 8.4 m/s in one tick. The hook is now a short hard brake, the way
##          back and the restart are eased. The tow clock, the clamps and the bots are untouched.
##  PODS    The hover pods under every ride glow and stretch with its speed (PC only; were static).
static var ON := not OS.get_cmdline_user_args().has("--no-ride495")
const RAMP := 0.6             # m: length of the slider's ramps
const RAMP_LAYER := 1 << 27
const PROUD := 0.04           # m: how far ride276 lifts its deck over the walkway
const BRAKE_S := 0.35         # s: the barge's bite stops the lift
const RESTART_S := 1.4        # s: the freed lift gets back to speed
const BACK_V := 4.0           # m/s: top speed back onto its line (as before)
const BACK_A := 14.0          # m/s2

static func build(L) -> void:
	if not ON: return
	_slider(L)
	var c := Node.new(); c.set_script(preload("res://scripts/level/ride495/ride495_cargo.gd")); c.name = "Ride495Cargo"; c.L = L
	L.add_child(c)
	if not preload("res://scripts/device.gd").phone():
		var p := Node.new(); p.set_script(preload("res://scripts/level/ride495/ride495_pods.gd")); p.name = "Ride495Pods"; p.L = L
		L.add_child(p)

static func size_of(m: Dictionary) -> Vector3:
	for c in (m.body as Node).get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D: return ((c as CollisionShape3D).shape as BoxShape3D).size
	return Vector3(4.5, 0.6, 4.5)

## Vesk stands on the ramps but is not carried by them (called each time a player is there: ride495_cargo.gd)
static func player_layers(p: CharacterBody3D) -> void:
	p.collision_mask |= RAMP_LAYER
	p.platform_floor_layers &= ~RAMP_LAYER

# ---------------------------------------------------------------- SLIDER
static func _slider(L) -> void:
	if preload("res://scripts/level/ride276/ride276.gd").off: return      # flush deck: nothing to ramp
	for m in L.movers:
		if str(m.id) != "": continue
		var d: Vector3 = ((m.b as Vector3) - (m.a as Vector3)).normalized()
		var h := size_of(m) * 0.5
		var side := d.cross(Vector3.UP)
		var hl := absf(d.x) * h.x + absf(d.z) * h.z; var hw := absf(side.x) * h.x + absf(side.z) * h.z
		var rb := AnimatableBody3D.new(); rb.name = "Ride495Ramps"; rb.sync_to_physics = false
		rb.collision_layer = RAMP_LAYER; rb.collision_mask = 0
		(m.body as Node).add_child(rb)
		for s in [-1.0, 1.0]:
			var pts := PackedVector3Array()
			for w in [-hw, hw]:
				var o: Vector3 = side * w + d * s * (hl - 0.02)
				# (a little under the deck's top and the walkway, so neither end of the ramp is a step)
				pts.append(o + Vector3(0, h.y, 0))
				pts.append(o + Vector3(0, h.y - 0.3, 0))
				pts.append(o + d * s * RAMP + Vector3(0, h.y - PROUD - 0.005, 0))
				pts.append(o + d * s * RAMP + Vector3(0, h.y - 0.3, 0))
			var cs := CollisionShape3D.new(); cs.name = "Ride495Ramp" + ("A" if s < 0.0 else "B")
			var sh := ConvexPolygonShape3D.new(); sh.points = pts
			cs.shape = sh
			rb.add_child(cs)

# ---------------------------------------------------------------- TOW (hooks in setpieces.gd _lift_tick)
## the lift's speed along its line in the "ride" phase (1 = its normal pace): eased back up after the chain snaps
static func tow_speed(run: Dictionary, dt: float) -> float:
	if not ON or not run.has("re495"): return run.speed
	run.re495 = minf(1.0, float(run.re495) + dt / RESTART_S)
	return run.speed * smoothstep(0.0, 1.0, run.re495)

## "hook" phase: what is left of the lift's way along its line while the bite brakes it
static func tow_brake(run: Dictionary, dt: float, ride_t: float) -> void:
	if not ON: return
	var k: float = run.get("brk495", 0.0)
	if k >= 1.0: return
	k = minf(1.0, k + dt / BRAKE_S)
	run.brk495 = k
	run.u += dt / ride_t * run.speed * (1.0 - k)

## "snap" phase: the lift back onto its line
static func tow_back(run: Dictionary, dt: float) -> float:
	if not ON: return move_toward(run.off, 0.0, 4.0 * dt)
	run.re495 = 0.0       # the ride that follows starts from rest
	var off: float = run.off
	var v := minf(minf(float(run.get("bv495", 0.0)) + BACK_A * dt, BACK_V), sqrt(2.0 * BACK_A * maxf(off, 0.0)))
	run.bv495 = v
	return maxf(0.0, off - v * dt)
