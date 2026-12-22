extends RefCounted
## swing501 audit (probe side; `--swing501-audit` with the swing380 probe): Spencer's "the swing begins far too low and it's
## impossible to swing to a platform", re-checked per attach. One `[s501]` line per attach:
##   under / flat   how far below and beside the hook he is when the swing starts (m)
##   A, k0, L       the arc as it starts (after the carry, swing380's chain start and swing463's raise)
##   kind           last: the route's last hook (its target is the landing deck); first: the hook before it (target: the last hook)
##   any            last: some release he can make (a jump press from 0.25 s into the arc up to the automatic release) comes
##                  down on the landing deck (release flight as player.gd, no air steering, no level); first: some release
##                  flight passes where the last hook can be taken (within its range, 1.5 m+ under it, facing it)
##   auto           the same for the automatic release only (what the probe does)
##   lv_any/lv_auto last: the same against the level (swing495's release flight: walls, lips, floors, hook81's pull), and
##                  lv_k the release phases that land
##   best           last: how far past the deck's near edge the best release comes down (m, < 0 = short of it)
## "impossible" = any is false: no release of that arc can reach the target, whatever he does after the press.
const SWING_T := 1.05
const RELEASE := 0.8
const GRAV := 28.0
const HOOK_RANGE := 15.0
static var S495 = null
static var S463 = null

## [pos, vel] at release phase k (player.gd _step_swing: the arc point and speed, then the release pop)
static func _rel(N: Vector3, dirv: Vector3, L: float, A: float, k: float) -> Array:
	var th := -A * cos(PI * k)
	var pos := N + dirv * L * sin(th) + Vector3(0, -L * cos(th), 0)
	var sp := minf(16.0, L * A * PI / SWING_T * sin(PI * k))
	var v := dirv * cos(th) * sp + Vector3(0, sin(th) * sp, 0)
	v.y += 4.0
	v += Vector3(v.x, 0, v.z).normalized() * 2.0
	return [pos, v]

## where the flight comes down through height y, INF if never
static func _down(pos: Vector3, v: Vector3, y: float) -> Vector3:
	var dt := 1.0 / 60.0
	for i in 240:
		var g := 0.7 if absf(v.y) < 2.5 else (1.25 if v.y < 0.0 else 1.0)
		v.y = maxf(v.y - GRAV * dt * g, -30.0)
		var prev := pos
		pos += v * dt
		if v.y < 0.0 and pos.y <= y and prev.y > y: return prev.lerp(pos, (prev.y - y) / maxf(prev.y - pos.y, 1e-4))
	return Vector3.INF

## true if the flight passes a point where hook h2 can be taken (player.gd _find_hook's range, height and facing rules)
static func _takes(pos: Vector3, v: Vector3, h2: Vector3, floor_y: float) -> bool:
	var dt := 1.0 / 60.0
	for i in 240:
		var g := 0.7 if absf(v.y) < 2.5 else (1.25 if v.y < 0.0 else 1.0)
		v.y = maxf(v.y - GRAV * dt * g, -30.0)
		pos += v * dt
		if pos.y < floor_y: return false
		var d := h2 - pos
		var dist := d.length()
		if dist <= HOOK_RANGE and dist >= 4.0 and d.y >= 1.5:
			var hv := Vector2(v.x, v.z)
			if hv.length() < 0.1 or Vector2(d.x, d.z).normalized().dot(hv.normalized()) >= 0.2: return true
	return false

static func attach(p, chain: String, variant: String, swing_n: int, hooks: Array, start: Vector3, rect: Rect2, y: float, vin: float) -> void:
	if S495 == null: S495 = load("res://scripts/level/swing495/swing495.gd")
	var h: Node3D = p.swing_hook
	var N: Vector3 = load("res://scripts/level/s661/s661.gd").pivot(p, h.global_position)
	# the route's last hook: of the hooks within 30 m of the route start, the one nearest the landing (as swing463)
	var last: Node3D = null; var first: Node3D = null; var bd := 1e9
	var near := []
	for hh in hooks:
		var hp: Vector3 = (hh as Node3D).global_position
		if Vector2(hp.x - start.x, hp.z - start.z).length() > 30.0: continue
		near.append(hh)
		var d := Vector2(hp.x, hp.z).distance_to(rect.get_center())
		if d < bd: bd = d; last = hh
	for hh in near:
		if hh != last: first = hh
	var kind := "last" if h == last else ("first" if h == first else "other")
	var dirv: Vector3 = p.swing_dirv; var L: float = p.swing_L; var A: float = p.swing_A
	var k0: float = p.swing_t0 / SWING_T
	var rk: float = S495.rel_k(p, RELEASE)
	var k_lo := minf(k0 + 0.25 / SWING_T, rk)
	var any := false; var auto := false; var best := -1e9
	var lv_any := false; var lv_auto := false; var ks := PackedStringArray()
	if S463 == null: S463 = load("res://scripts/level/swing463/swing463.gd")
	var kk := k_lo
	while kk <= rk + 1e-4:
		var r := _rel(N, dirv, L, A, kk)
		var ok := false
		if kind == "last":
			var q := _down(r[0], r[1], y)
			if q != Vector3.INF:
				ok = rect.has_point(Vector2(q.x, q.z))
				var sp: Array = _span_load().call(Vector2(N.x, N.z), Vector2(dirv.x, dirv.z), rect)
				if not sp.is_empty(): best = maxf(best, Vector2(q.x - N.x, q.z - N.z).dot(Vector2(dirv.x, dirv.z)) - maxf(float(sp[0]), 0.0))
			var fl: Vector3 = S495._flight(S463, p, N, dirv, L, A, y, kk)
			if S463._on(fl, rect, y):
				lv_any = true; ks.append("%.2f" % kk)
				if absf(kk - rk) < 1e-4: lv_auto = true
		elif kind == "first" and last != null:
			ok = _takes(r[0], r[1], last.global_position, y - 3.0)
		if ok: any = true
		if absf(kk - rk) < 1e-4 and ok: auto = true
		if absf(kk - rk) < 1e-4: break
		kk = minf(kk + 0.02, rk)
	var pos: Vector3 = p.global_position
	print("[s501] ATT chain=%s variant=%s swing=%d hook=%d kind=%s under=%.2f flat=%.2f A=%.0f k0=%.2f L=%.1f relk=%.2f vin=%.1f any=%s auto=%s lv_any=%s lv_auto=%s lv_k=%s best=%s" % [chain, variant, swing_n, hooks.find(h), kind, N.y - pos.y, Vector2(N.x - pos.x, N.z - pos.z).length(), rad_to_deg(A), k0, L, rk, vin, any, auto, lv_any if kind == "last" else any, lv_auto if kind == "last" else auto, (ks[0] + ".." + ks[ks.size() - 1]) if ks.size() > 0 else "-", ("%.1f" % best) if best > -1e8 else "-"])

static func _span_load() -> Callable:
	if S463 == null: S463 = load("res://scripts/level/swing463/swing463.gd")
	return Callable(S463, "_span")
