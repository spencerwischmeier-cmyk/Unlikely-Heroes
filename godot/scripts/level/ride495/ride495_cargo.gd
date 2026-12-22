extends Node
## ride495 CARGO: the cargo lift (Pier C <-> plaza) waits at its docks and comes when Vesk stands at one.
## The level advances m.t by dt each step and places the deck from it (level_skyharbor._physics_process). This node runs
## just before the level (like x_geo_edges28's Dwell) and shifts m.t, so everything that reads the phase still agrees.
##  - at a dock: at least HOLD s; as long as Vesk stands by it; GO s once he steps aboard; OFF s when he has just ridden in
##  - away from the dock Vesk waits at, with nobody aboard: heading there it runs up to CALL x its pace and slows into the
##    dock; heading away it eases to a stop, turns round and comes back
##  - with Vesk aboard it always runs (or eases back) to its own pace, so the ride itself is unchanged
##  - its lip brightens and a relay clicks TELL s before it leaves (the same tell ridefeel391 gives the other held rides)
## Unpowered (before the turbines) and parked by the Tow Line it does nothing.
const HOLD := 1.5
const GO := 1.2
const OFF := 5.0
const CALL := 2.5
const SLEW := 2.0             # pace change per second
const NEAR := 12.0            # m from the dock's middle: Vesk is waiting there
const TELL := 0.45
const EPS := 0.0001
const R := preload("res://scripts/level/ride495/ride495.gd")
var L: Node
var m: Dictionary = {}
var half := Vector3(2.5, 0.3, 2.5)
var at := -1                  # the dock it is held at: 0 = a (Pier C), 1 = b (plaza), -1 = under way
var held := 0.0               # s at this dock
var left := 0.0               # s until it leaves
var rode_in := false          # Vesk came in on it and has not stepped off
var was_aboard := false
var pace := 1.0
var ran := false              # powered last step
var lip: StandardMaterial3D
var lip0 := 1.0
var glow := 0.0
var told := false
var _pid := 0

func _ready() -> void:
	process_physics_priority = L.process_physics_priority - 1

func _dock(i: int) -> Vector3:
	var par := (m.body as Node3D).get_parent() as Node3D
	return par.to_global(m.a if i == 0 else m.b)

func _aboard() -> bool:
	var d: Vector3 = Game.player.global_position - (m.body as Node3D).global_position
	return absf(d.x) < half.x + 0.2 and absf(d.z) < half.z + 0.2 and d.y > 0.0 and d.y < 5.0      # (a double jump included)

## the dock Vesk waits at, or -1
func _waits() -> int:
	for i in 2:
		var d: Vector3 = Game.player.global_position - _dock(i)
		if absf(d.y - half.y) < 2.5 and Vector2(d.x, d.z).length() < NEAR: return i
	return -1

func _physics_process(dt: float) -> void:
	if Game.player == null or not is_instance_valid(Game.player): return
	if _pid != Game.player.get_instance_id(): _pid = Game.player.get_instance_id(); R.player_layers(Game.player)
	if m.is_empty():       # (the routes, and the cargo lift with them, are built after the late files)
		for q in L.movers: if q.id == "cargo_lift": m = q; half = R.size_of(q) * 0.5
		return
	if not is_instance_valid(m.body): return
	if not m.powered:
		ran = false; at = -1; pace = 1.0; _lamp(0.0, dt)
		return
	var per: float = m.period
	var aboard := _aboard()
	var call := -1 if aboard else _waits()
	if not ran:
		# just switched on (the turbines, or handed back by the Tow Line at the plaza): it starts out held at that dock
		ran = true; pace = 1.0
		var ph := fposmod(m.t, per) / per
		if ph < 0.001 or ph > 0.999: _arrive(0, aboard)
		elif absf(ph - 0.5) < 0.001: _arrive(1, aboard)
	if at >= 0:
		held += dt
		if not aboard: rode_in = false
		# how long still: boarding starts the short countdown, standing by keeps it here
		if aboard and not was_aboard and not rode_in: left = GO
		elif call == at: left = maxf(left, GO)
		elif call >= 0: left = minf(left, TELL)
		left -= dt
		was_aboard = aboard
		_lamp(1.0 - left / TELL if left < TELL else 0.0, dt)
		if left < TELL and not told:
			told = true
			if preload("res://scripts/level/mix491/mix491.gd").heard((m.body as Node3D).global_position): Snd.at("mast_relay_click", (m.body as Node3D).global_position, -10.0, 0.05, 0.2)
		if left > 0.0:
			m.t = (floorf(m.t / per + 0.25) + 0.5 * at) * per - EPS - dt if at == 1 else roundf(m.t / per) * per - EPS - dt
			return
		at = -1; pace = 0.0      # eases away
		m.t += EPS
	was_aboard = aboard
	_lamp(0.0, dt)
	var ph := fposmod(m.t, per) / per
	var to := 1 if ph < 0.5 else 0                       # the dock it is heading for
	var rest: float = (0.5 - ph if to == 1 else 1.0 - ph) * 2.0      # share of this leg still to go
	var want := 1.0
	if call >= 0:
		want = lerpf(1.0, CALL, smoothstep(0.0, 0.35, rest)) if call == to else 0.0
	pace = move_toward(pace, want, SLEW * dt)
	if want == 0.0 and pace <= 0.0:
		m.t = (floorf(m.t / per) + 1.0 - ph) * per       # turned round: same spot, the other way
		ph = 1.0 - ph; to = call
	elif call == to and want > 1.0 and pace > want: pace = want      # never late slowing into the dock
	# the level adds dt itself
	var step := dt * pace
	var end: float = (0.5 if to == 1 else 1.0)
	if ph * per + step >= end * per:
		m.t = (floorf(m.t / per) + end) * per - EPS - dt
		_arrive(to, aboard)
	else: m.t += step - dt

func _arrive(i: int, aboard: bool) -> void:
	at = i; held = 0.0; told = false
	rode_in = aboard; was_aboard = aboard
	left = OFF if aboard else HOLD

## the tell: its own copy of the lip's glow, brighter as `k` goes to 1, eased back once it moves
func _lamp(k: float, dt: float) -> void:
	k = clampf(k, 0.0, 1.0)
	glow = k if k > glow else move_toward(glow, k, dt / 0.3)
	var lm: MeshInstance3D = m.get("lip")
	if lm == null or not is_instance_valid(lm): return
	if lip == null or lm.material_override != lip:
		if glow <= 0.0 or not (lm.material_override is StandardMaterial3D): return
		lip = (lm.material_override as StandardMaterial3D).duplicate(); lip0 = lip.emission_energy_multiplier
		lm.material_override = lip
	lip.emission_energy_multiplier = lip0 * lerpf(1.0, 1.5 if Game.reduce_flash else 2.2, glow)
