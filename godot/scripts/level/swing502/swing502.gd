extends RefCounted
## swing502 (`--no-swing502` = off): a first press made nearly under a hook no longer kills his speed.
## Measured (swing501 / swing502 audits, swing380_probe `--swing495-more --swing501-more`): player.gd's _start_swing takes the arc's
## plane from the offset to the hook and its size from the angle of that offset, and its run-in carry only shifts the start phase
## inside that arc (and only when the arc's top speed is over 1 m/s). Pressed within ~1.5 m of the spot under the hook, the arc is
## 1-14 deg in a plane that is any direction the 1 m offset points, so 8-18 m/s of run, jump or air dash became a dead hang:
## mast jdrop (jumped off the pylon top, pressed falling past hook 2: A 1 deg, speed 8.4 -> 0, re-hooked the same hook, fell),
## grove drop2, mast / docks airdash (A 4-14 deg from 8-18 m/s).
## swing380 already treats this as a bug for a CHAINED press (its rule (b): within UNDER m of under the hook the arc's plane is his
## own motion and it starts at the phase whose speed matches his, swing232's speed-matched start). Here the same rule, with the
## same constants and the same arc, for a press that is not a chain. His own horizontal speed only (the fall is along the rope and
## is lost, as it is now); nothing over 16 m/s; a press under MIN_SPD keeps the old arc. A press made at the right place (more
## than UNDER m from under the hook) never takes this path, so the routes and their reach are unchanged.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-swing502")
const S380 := preload("res://scripts/level/swing380/swing380.gd")
const SWING_T := 1.05
const RUN := 8.4   # player.gd RUN

static func start(p, h: Node3D) -> bool:
	if not ON: return false
	var rel: Vector3 = p.global_position - h.global_position
	if Vector2(rel.x, rel.z).length() >= S380.UNDER: return false
	var hv := Vector3(p.velocity.x, 0, p.velocity.z)
	var spd := minf(hv.length(), RUN)   # his run, not an air dash's burst (at 16 m/s a 5 m rope flung him past the mast's hook 3)
	if spd < S380.MIN_SPD: return false
	var vdir := hv / hv.length()
	var s := rel.dot(vdir)
	var lat := Vector3(rel.x, 0, rel.z) - vdir * s
	var down := -rel.y
	if lat.length() > 2.2 or down < 1.5: return false
	var L := Vector2(s, down).length()
	var th := atan2(s, down)
	var A := minf(maxf(spd * SWING_T / (L * PI * 0.588) * 0.9, absf(th) * 1.3), 1.3)
	if absf(th) >= A * 0.78: return false
	var k0 := acos(clampf(-th / A, -1.0, 1.0)) / PI
	if k0 > 0.7: return false
	p.swing_hook = h; p.swing_L = L; p.swing_A = A; p.swing_dirv = vdir
	p.swing_t = k0 * SWING_T; p.swing_t0 = p.swing_t
	var at: Vector3 = h.global_position + vdir * L * sin(th) + Vector3(0, -L * cos(th), 0)
	p.vis_off = (p.vis_off + p.global_position - at).limit_length(1.6)
	p.s232 = {"last": h}
	if OS.get_cmdline_user_args().has("--swing380-trace"): print("   [s502 under] spd=%.1f A=%.0f k0=%.2f L=%.1f" % [spd, rad_to_deg(A), k0, L])
	return true
