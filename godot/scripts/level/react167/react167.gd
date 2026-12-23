extends Node3D
## react167 (2026-12-09, priority 3 "the world answers the player", PC tier first): six small reactions along the main route to things
## Vesk does that the world used to ignore. Existing things only (no new props, no new lights, no instance uniforms, no colliders):
##   RAIL SPARKS   grinding a rail throws a thin trail of orange sparks off his heels (a bigger burst as he catches and leaves the rail)
##   HOOK CLANG    a swing hook rings when he latches: it jolts, sparks and tinks, then leans toward him while he swings and
##                 springs back when he lets go (the hook's brass ring and plate are the existing meshes of `hook()`)
##   PAD POP       a bounce pad he launches from throws a ring, a spray of green sparks and a puff
##   KOI SCATTER   the conservatory koi dart away from him when he wades or lands within a few metres, tails beating, then drift back
##   DASH WAKE     a dash, or a fast rail ride, stirs the shared wind (`wind_gust`, snd148 / life144): awnings, bunting, flags and
##                 plants within view lift and flutter for a second behind him
##   LAMP FLICKER  the standing street lamps stutter (their existing light dips and recovers) when a shot lands near them or he lands
##                 hard beside them, with a spark and a tink
## Everything sleeps unless Vesk is near the thing (hooks / pads / lamps / koi are only looked at within 40 m). Existing FX and
## sounds only. Phones: lighter rail sparks, no wake, no lamp flicker. Nothing is shown during a boss fight except the rail sparks.
## `--no-react167` turns it all off (`--no-react167-rail|hook|pad|koi|wake|lamp` one by one), `--react167-test` runs the headless check
## (react167_test.gd), `--react167-log` prints counts, `--react167-shots=<prefix>` saves before / after stills (react167_shots.gd).

const AE := preload("res://scripts/systems/ambient_emitters.gd")
const Device := preload("res://scripts/device.gd")
const Snd148 := preload("res://scripts/level/snd148/snd148.gd")

const NEAR_R := 40.0
const WIND := "wind_gust"
## flake443: a lamp stutter settles back to the lamp's level when it began (or one another script set meanwhile), not to
## the level at frame 10. `--no-flake443` restores the old full-power restore.
static var FIX443: bool = not OS.get_cmdline_user_args().has("--no-flake443")

static var inst: Node3D = null

static func a(f: String) -> bool: return OS.get_cmdline_user_args().has(f)
static func on() -> bool: return not a("--no-react167")
static func part(n: String) -> bool: return on() and not a("--no-react167-" + n)

var L: Node3D
var stats := { ready = false, sparks = 0, bursts = 0, clangs = 0, leans = 0, pads = 0, koi = 0, wake = 0.0, wake_peak = 0.0, flickers = 0, lamps = 0, koi_n = 0 }
var _phone := false
var _boss := false
var _log := false
var _frames := 0
# rail
var _rail_t := 0.0
var _was_riding := false
# hook
var _hook: Node3D = null            # the hook he is swinging from
var _hk: Dictionary = {}            # hook instance id -> { n, base: Basis, t (jolt), lean (0..1) }
# pads
const S495 := preload("res://scripts/level/soak495/soak495.gd")
var _pad_seen := {}
# koi
var _koi_src: Node = null
var _koi_hot: Array = []
var _koi_clock := 0.0
# wake
var _wake := 0.0
var _wind_ok := false
# lamps
var _lamps: Array = []              # { light, base, pos, t, cd }
var _lamp_hot: Array = []
# landing
var _prev_ground := true
var _vy_min := 0.0

func setup(level: Node3D) -> void:
	L = level
	inst = self
	_phone = Device.phone()
	_log = a("--react167-log")
	Game.boss_started.connect(func(_n): _boss = true)
	Game.boss_defeated.connect(func(_n): _boss = false)

func _exit_tree() -> void:
	if inst == self: inst = null

func _physics_process(_dt: float) -> void:
	_frames += 1
	if _frames == 10:
		_find_lamps()
		_wind_ok = preload("res://scripts/level/snd148/snd148.gd")._reg if preload("res://scripts/level/warn419/warn419.gd").ON else RenderingServer.global_shader_parameter_get_list().has(StringName(WIND))   # warn419: the list call is editor-only
		stats.ready = true
		if _log: print("[react167] ", stats)
	if _frames % 30 == 0 and _koi_src == null and _frames < 2400: _find_koi()

# ------------------------------------------------------------------ per frame
func _process(dt: float) -> void:
	if not stats.ready: return
	var pl = Game.player
	if pl == null or not is_instance_valid(pl): return
	dt = minf(dt, 0.1)
	var pp: Vector3 = pl.global_position
	var riding: bool = pl.riding
	if part("rail"): _step_rail(pl, pp, riding, dt)
	# landing impact (for the lamps and koi)
	var impact := 0.0
	if not pl.grounded: _vy_min = minf(_vy_min, pl.velocity.y)
	elif not _prev_ground:
		impact = -_vy_min; _vy_min = 0.0
	_prev_ground = pl.grounded
	if _boss:
		_step_wake(pl, riding, dt, true)
		return
	if part("hook"): _step_hook(pl, dt)
	if part("pad"): _step_pads(pp)
	if part("koi"): _step_koi(pl, pp, impact, dt)
	if part("wake") and not _phone: _step_wake(pl, riding, dt, false)
	if part("lamp") and not _phone:
		if impact > 7.0: _lamps_near(pp, 7.0, clampf(impact / 14.0, 0.5, 1.0))
		_step_lamps(dt)

# ------------------------------------------------------------------ rail sparks
func _step_rail(pl, pp: Vector3, riding: bool, dt: float) -> void:
	if riding:
		var sp: float = absf(pl.rail_speed as float)
		var foot := pp - Vector3(0, 0.12, 0)
		if not _was_riding:
			FX.sparks(foot, Color(1.0, 0.72, 0.3), 5 if _phone else 9, 4.0)
			stats.bursts += 1
		_rail_t -= dt
		if _rail_t <= 0.0:
			_rail_t = (0.22 if _phone else 0.085) * lerpf(1.3, 0.7, clampf((sp - 10.0) / 16.0, 0.0, 1.0))
			var back: Vector3 = -Vector3(pl.velocity.x, 0, pl.velocity.z).normalized() * 0.35
			FX.sparks(foot + back, Color(1.0, 0.7, 0.28), 2, 2.4 + sp * 0.08)
			stats.sparks += 1
	elif _was_riding:
		FX.sparks(pp - Vector3(0, 0.1, 0), Color(1.0, 0.72, 0.3), 4 if _phone else 7, 3.5)
		stats.bursts += 1
	_was_riding = riding

# ------------------------------------------------------------------ hook clang
func _step_hook(pl, dt: float) -> void:
	var h: Node3D = pl.swing_hook
	if h != _hook:
		if _hook != null and is_instance_valid(_hook) and _hk.has(_hook.get_instance_id()):
			_hk[_hook.get_instance_id()].t = 0.5       # let go: it springs back
		_hook = h
		if h != null and is_instance_valid(h): _clang(h)
	if _hk.is_empty(): return
	var dead := []
	for id in _hk:
		var e: Dictionary = _hk[id]
		var n: Node3D = e.n
		if not is_instance_valid(n): dead.append(id); continue
		var held: bool = n == _hook
		e.lean = move_toward(e.lean, 1.0 if held else 0.0, dt * (3.0 if held else 2.2))
		e.t = maxf(0.0, e.t - dt)
		if e.lean <= 0.0 and e.t <= 0.0:
			n.basis = e.base
			dead.append(id); continue
		var b: Basis = e.base
		var k: float = clampf(e.t / 0.9, 0.0, 1.0)
		var wob := Vector3(sin(e.t * 34.0), 0, cos(e.t * 29.0)) * 0.16 * k * k
		var d: Vector3 = pl.global_position - n.global_position
		d.y = 0.0
		var rot := Basis.IDENTITY
		if d.length() > 0.5 and e.lean > 0.0:
			var ax := Vector3.UP.cross(d.normalized())
			if ax.length() > 0.01: rot = Basis(ax.normalized(), minf(d.length() * 0.035, 0.2) * e.lean)
		n.basis = (rot * Basis.from_euler(wob)) * b
	for id in dead: _hk.erase(id)

func _clang(h: Node3D) -> void:
	var id := h.get_instance_id()
	if not _hk.has(id): _hk[id] = { n = h, base = h.basis, t = 0.0, lean = 0.0 }
	var e: Dictionary = _hk[id]
	e.t = 0.9
	stats.clangs += 1
	var p := h.global_position
	FX.sparks(p, Color(1.0, 0.82, 0.4), 6 if _phone else 9, 3.5)
	AE.play3("armor_tink", p, -9.0, 0.85, 0.08, 0.2)
	AE.play3("os_creak", p, -15.0, 1.1, 0.1, 0.5)
	if _log: print("[react167] hook clang at ", p.snapped(Vector3.ONE * 0.1))

# ------------------------------------------------------------------ pad pop
func _step_pads(pp: Vector3) -> void:
	for b in L.bouncers:
		var sq: float = b.get("squash", 0.0)
		var key: Variant = (b.node as Object).get_instance_id() if S495.ON and is_instance_valid(b.node) else b     # soak495: a Dictionary key is matched by its contents, and squash changes each frame
		if sq > 0.9 and not _pad_seen.has(key):
			if Vector2(b.pos.x - pp.x, b.pos.z - pp.z).length() > NEAR_R: continue
			_pad_seen[key] = true
			stats.pads += 1
			var at: Vector3 = b.pos + Vector3(0, 0.35, 0)
			var col := Color(0.5, 1.0, 0.65)
			FX.ring(at, col, 1.0)
			FX.sparks(at, col, 5 if _phone else 9, 5.0)
			if not _phone: FX.dust(b.pos + Vector3(0, 0.05, 0), 5, 0.7)
			if _log: print("[react167] pad pop at ", at.snapped(Vector3.ONE * 0.1))
		elif sq < 0.3 and _pad_seen.has(key):
			_pad_seen.erase(key)

# ------------------------------------------------------------------ koi
const O952 := preload("res://scripts/level/o952/o952.gd")
var _looking := false
func _find_koi() -> void:
	var all: Variant
	if O952.ON:      # o952: the walk through the level in slices
		if _looking: return
		_looking = true
		all = await O952.having(self, L, "koi")
		_looking = false
		if all == null: return
	else: all = L.find_children("*", "Node3D", true, false)
	for n in all:
		if is_instance_valid(n) and "koi" in n and n.koi is Array and not (n.koi as Array).is_empty() and typeof(n.koi[0]) == TYPE_DICTIONARY and n.koi[0].has("tail"):
			_koi_src = n
			stats.koi_n = (n.koi as Array).size()
			return

func _step_koi(pl, pp: Vector3, impact: float, dt: float) -> void:
	if _koi_src == null or not is_instance_valid(_koi_src): return
	_koi_clock -= dt
	var kois: Array = _koi_src.koi
	if _koi_clock <= 0.0:
		_koi_clock = 0.12
		var moving: bool = Vector2(pl.velocity.x, pl.velocity.z).length() > 2.0 or pl.dash_t > 0.0 or impact > 3.0
		for k in kois:
			var n: Node3D = k.n
			if not is_instance_valid(n) or not n.is_visible_in_tree(): continue
			var d := Vector2(n.global_position.x - pp.x, n.global_position.z - pp.z)
			if d.length() < (3.6 if impact > 3.0 else 2.6) and absf(n.global_position.y - pp.y) < 3.5 and moving and k.get("s", 0.0) <= 0.2:
				if k.get("s", 0.0) <= 0.0: _koi_hot.append(k)
				k.s = 1.0
				k.away = Vector3(d.x, 0, d.y).normalized()
				stats.koi += 1
	var i := _koi_hot.size() - 1
	while i >= 0:
		var k: Dictionary = _koi_hot[i]
		var n: Node3D = k.n
		k.s = maxf(0.0, k.s - dt / 2.2)
		if is_instance_valid(n):
			var e := sin(k.s * PI)
			n.global_position += k.away * (e * 1.6)
			if n.get_child_count() > 2 and k.has("tail") and is_instance_valid(k.tail): (k.tail as Node3D).rotation.y += sin(Time.get_ticks_msec() * 0.04 + k.ph) * 0.9 * e
		if k.s <= 0.0:
			k.erase("s"); _koi_hot.remove_at(i)
		i -= 1

# ------------------------------------------------------------------ dash wake
func _step_wake(pl, riding: bool, dt: float, boss: bool) -> void:
	if not _wind_ok: return
	var want := 0.0
	if not boss:
		if pl.dash_t > 0.0 or pl.since_dash < 0.35: want = 0.85
		elif riding and absf(pl.rail_speed as float) > 14.0: want = 0.5
	_wake = move_toward(_wake, want, dt * (6.0 if want > _wake else 0.9))
	stats.wake = _wake; stats.wake_peak = maxf(stats.wake_peak, _wake)
	if _wake > 0.01 or want > 0.0:
		RenderingServer.global_shader_parameter_set(WIND, maxf(Snd148.g, _wake))   # runs after snd148's own set each frame

# ------------------------------------------------------------------ lamps
## the standing street lamps of `lamp()`: an OmniLight3D (energy ~1.4-2.5, range 7-9, low) that is a direct child of the level
func _find_lamps() -> void:
	for c in L.get_children():
		if c is OmniLight3D and c.visible and c.light_energy > 1.3 and c.light_energy < 2.6 and c.omni_range > 6.9 and c.omni_range < 9.1 and c.global_position.y > 0.5 and c.global_position.y < 8.0:
			_lamps.append({ light = c, base = c.light_energy, pos = c.global_position, t = 0.0, cd = 0.0, rest = c.light_energy, last = -1.0 })
	stats.lamps = _lamps.size()

## a shot landed at `at` (weapon_feel.impact), or he landed hard: lamps within r stutter
func _lamps_near(at: Vector3, r: float, power: float) -> void:
	for l in _lamps:
		if l.cd > 0.0 or not is_instance_valid(l.light): continue
		if l.pos.distance_to(at) > r: continue
		l.cd = 2.0; l.t = 0.7
		if not _lamp_hot.has(l):
			_lamp_hot.append(l)
			if FIX443: l.rest = (l.light as OmniLight3D).light_energy; l.last = -1.0
		stats.flickers += 1
		FX.sparks(l.pos - Vector3(0, 0.1, 0), Color(1.0, 0.85, 0.5), 4, 3.0)
		AE.play3("armor_tink", l.pos, -13.0 + 3.0 * power, 1.3, 0.1, 0.3)

static func shot_at(pos: Vector3) -> void:
	if inst != null and is_instance_valid(inst) and inst.stats.ready and not inst._boss and not inst._phone and part("lamp"):
		inst._lamps_near(pos, 5.0, 0.6)

func _step_lamps(dt: float) -> void:
	for l in _lamps: l.cd -= dt
	var i := _lamp_hot.size() - 1
	while i >= 0:
		var l: Dictionary = _lamp_hot[i]
		l.t -= dt
		var rest: float = l.base
		if FIX443 and is_instance_valid(l.light):
			# flake443: liberation.gd dims and sputters the lamps of areas the bots hold (base * 0.45), and it may write
			# again mid-stutter. The stutter is around whatever level the lamp was at, and a level someone else set
			# while it runs becomes the one it settles back to: it used to snap a browned-out lamp back to full power
			# (the base read at frame 10, before liberation's first dim) until liberation's next sputter, 3-11 s later.
			var e := (l.light as OmniLight3D).light_energy
			if l.last >= 0.0 and absf(e - float(l.last)) > 0.0005: l.rest = e
			rest = l.rest
		if is_instance_valid(l.light):
			var k := clampf(l.t / 0.7, 0.0, 1.0)
			# a stutter: on / off / on, then back to its resting level
			var f := 1.0 - k * preload("res://scripts/level/a11y495/a11y495.gd").stutter(fmod(l.t * 14.0, 1.0) < 0.55)
			(l.light as OmniLight3D).light_energy = rest * f; l.last = rest * f
		if l.t <= 0.0:
			if is_instance_valid(l.light): (l.light as OmniLight3D).light_energy = rest
			_lamp_hot.remove_at(i)
		i -= 1
