extends RefCounted
## swing232 (`--no-swing232` = off): swing-shot fixes found by re-measuring every hook (probe: `--swing232-probe`).
## Cause: the two-hook chains are laid out so the first swing lets go almost exactly UNDER the second hook. The old rule wants a
## hook within +-100 deg of camera / facing / run, and a hook overhead and just behind is none of those, so it was on offer for
## ONE physics frame and the press (buffered only 0.18 s while swinging) was usually gone.
##  1. Grace: for 0.3 s after letting go of a swing, a hook that is not the one just left and lies within 7 m horizontally stays on offer
##     (hooks near 3..14 m, 1.5 m up). A press made while still swinging is dropped as before.
##  2. The swing that starts from the grace carries Vesk's release velocity: the pendulum's plane is his travel direction and the arc
##     starts at the phase where its speed equals his speed there (no dead-hang start under the hook). Same arc shape/time as ever.
##  3. The cable-car station side of the promenade's second hook (hook 5) is not offered: from there the arc cannot reach the promenade.
const GRACE := 0.3
const BUF_SWING := 0.42
const SWING_T := 1.05

static var off := OS.get_cmdline_user_args().has("--no-swing232")

static func released(p) -> void:
	if off: return
	p.s232["f"] = Engine.get_physics_frames()

static func _since(p) -> float:
	if not p.s232.has("f"): return 99.0
	return float(Engine.get_physics_frames() - int(p.s232["f"])) / float(Engine.physics_ticks_per_second)

static func swing_buf(old: float) -> float:
	return old   # (a press made DURING a swing is still dropped as before: only a press after the release gets the grace)

## the station side of hook 5 (anywhere east of it)
static func skip(p, level, h: Node3D) -> bool:
	if off or level.hooks.size() < 6 or h != level.hooks[5]: return false
	return p.global_position.x > h.global_position.x + 1.5

static var press_f := -1000   # physics frame of the latest hook press (trav153_hook.gd press)

## true unless the hook on offer is only a grace hook and the press was made before the release (a press during the swing is dropped as before)
static func fire_ok(p) -> bool:
	return off or not p.s232.get("g", false) or press_f >= int(p.s232.get("f", 0))

static func grace(p, level, normal: Node3D) -> Node3D:
	p.s232["g"] = false
	if normal != null or off or _since(p) > GRACE or p.swing_hook != null: return normal
	var hv := Vector2(p.velocity.x, p.velocity.z)
	if hv.length() < 3.0: return null
	var best: Node3D = null; var bd := 1e9
	for h in level.hooks:
		if not is_instance_valid(h) or h == p.s232.get("last"): continue
		var d: Vector3 = (h as Node3D).global_position - p.global_position
		var flat := Vector2(d.x, d.z).length()
		if d.length() < 3.0 or d.length() > 14.0 or d.y < 1.5 or flat > 7.0: continue
		if flat < bd: bd = flat; best = h
	p.s232["g"] = best != null
	return best

## start a swing on `h` right after a release: carry the speed. false = the normal start
static func start(p, h: Node3D) -> bool:
	if off or not p.s232.get("g", false) or _since(p) > GRACE + 0.15 or h == p.s232.get("last"): return false
	var hv := Vector3(p.velocity.x, 0, p.velocity.z)
	var sp := hv.length()
	if sp < 3.0: return false
	var vdir := hv / sp
	var rel: Vector3 = p.global_position - h.global_position
	var s := rel.dot(vdir)
	var lat := Vector3(rel.x, 0, rel.z) - vdir * s
	var down := -rel.y
	if lat.length() > 2.2 or down < 1.5: return false
	var L := Vector2(s, down).length()
	var th := atan2(s, down)
	var spd := clampf(sp, 5.0, 16.0)
	# the arc's speed at the release point (k 0.8, sin = 0.588) equals the speed he came in with: the flight on after it keeps its pace
	var A := minf(maxf(spd * SWING_T / (L * PI * 0.588) * 0.9, absf(th) * 1.3), 1.3)
	if absf(th) >= A * 0.78: return false
	var k0 := acos(clampf(-th / A, -1.0, 1.0)) / PI
	if k0 > 0.7: return false
	p.swing_hook = h; p.swing_L = L; p.swing_A = A; p.swing_dirv = vdir
	p.swing_t = k0 * SWING_T; p.swing_t0 = p.swing_t
	var at: Vector3 = h.global_position + vdir * L * sin(th) + Vector3(0, -L * cos(th), 0)
	p.vis_off = (p.vis_off + p.global_position - at).limit_length(1.6)
	p.s232 = {"last": h}
	return true
