extends Node
## w653 (2026-12-22, `--no-w653` = off, PC only): the townsfolk take in that the Crane Bot is beaten. Until now free roam had a
## wave or a hop at a passing Vesk (liberation._cheers), the same as in any freed area before the boss; nobody showed relief.
##   PARTY   the first time Vesk comes into each area once the level is done (once per save and area): the people round him let
##           go first (a hand across the brow, a hand on the heart and a long breath out), one after another as he comes in,
##           then cheer (both arms up and hopping, a fist up). life77's own area cheer (its fixed people, confetti, the walla)
##           goes off with the cheering.
##   PASSING afterwards one person near him now and then does one of these, every SINGLE s
## Hands and leans are w652's pose layer (w652/pose_mod.gd, poses.gd) over clips the crowd already plays. Existing voice lines
## only (lib_*_thanks_*, panic_*_cheer_*), through liberation._say and voice176's gate. No new people, models, clips or lines.
## Never with a bot near, in a fight, during a side job or a City Run, in a cutscene, or with nobody at the controls (afk301).
## Rules: own RNG; the crowd's records are only asked for a pose through crowd._react, as liberation and notice195 do.
## `--w653-log` prints; `--w653-test` is the check (w653_test.gd).

const F887 := preload("res://scripts/level/f887/f887.gd")   # f887: people keep the right time on a slow PC
const Device := preload("res://scripts/device.gd")
const Mod := preload("res://scripts/level/w652/pose_mod.gd")
const Poses := preload("res://scripts/level/w652/poses.gd")
const R245 := preload("res://scripts/level/roam245/roam245.gd")
const L495 := preload("res://scripts/level/life495/life495.gd")
const A301 := preload("res://scripts/level/afk301/afk301.gd")
const J496 := preload("res://scripts/level/jobs496/jobs496.gd")
const V176 := preload("res://scripts/level/voice176/voice176.gd")
const R271 := preload("res://scripts/level/repeat271/repeat271.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-w653")
static var inst: Node = null

const KEY := "w653:"                # + area, in Game.data.collected
const R := 24.0                     # m round Vesk that a party reaches
const MAX := 10
const MIN := 2                      # fewer people than this about: not yet
const SETTLE := 1.2                 # s in the area first
const SINGLE := Vector2(14.0, 28.0)
const BOT_R := 26.0
const RELIEF := ["brow", "chest"]

var crowd: Node = null
var lib: Node = null
var l77: Node = null
var acts: Array = []                # {p, m, steps: [[pose, clip, s] ...], i, t, wait, w, yaw, say}
var t := 0.0
var _tick_t := 0.0
var _area := ""
var _area_t := 0.0
var _single := 9.0
var _last := ""
var extra_bots: Array = []          # w653_test.gd: places that count as a bot
var rng := RandomNumberGenerator.new()
var log_on := Array(OS.get_cmdline_user_args()).any(func(a): return String(a).begins_with("--w653-"))
var stats := {parties = 0, people = 0, singles = 0, taken = 0, said = 0}

func _ready() -> void:
	inst = self
	rng.seed = 653
	process_priority = 103

func _exit_tree() -> void:
	if inst == self: inst = null

func _process(dt: float) -> void:
	dt = F887.cap(dt)
	t += dt
	for i in range(acts.size() - 1, -1, -1):
		if not _act(acts[i], dt): acts.remove_at(i)
	_tick_t -= dt
	if _tick_t > 0.0: return
	_tick_t = 0.25
	if not R245.level_done() or not _find(): return
	var pl: Node3D = Game.player
	if pl == null or not is_instance_valid(pl) or not pl.is_inside_tree(): return
	var pp := pl.global_position
	var a: String = lib.area_at(pp)
	if a != _area: _area = a; _area_t = t
	_single -= 0.25
	if a == "" or t - _area_t < SETTLE or not acts.is_empty() or not quiet(pp): return
	if not Game.data.collected.get(KEY + a, false):
		if party(a, pp): return
	if _single <= 0.0:
		_single = 1.0
		if single(pp): _single = rng.randf_range(SINGLE.x, SINGLE.y)

func _find() -> bool:
	if crowd == null or not is_instance_valid(crowd): crowd = L495.inst.crowd if L495.inst != null else null
	if lib == null or not is_instance_valid(lib): lib = Game.main.get_node_or_null("Liberation") if Game.main else null
	if l77 == null or not is_instance_valid(l77): l77 = get_parent().get_node_or_null("Life77")
	return crowd != null and lib != null and bool(crowd.calm)

## nothing going on that a cheer would get in the way of
func quiet(pp: Vector3) -> bool:
	if Game.input_locked or A301.no_cheers() or J496.busy() or V176.fight_on(): return false
	for b in crowd.bots + extra_bots: if (b as Vector3).distance_squared_to(pp) < BOT_R * BOT_R: return false
	return true

func _free(p: Dictionary) -> bool:
	return L495.inst.ok_person(p) and (p.state == "react" or p.state == "walk") and p.path.size() < 40 and is_instance_valid(p.node) and (p.node as Node3D).is_visible_in_tree()

func _near(pp: Vector3, r0: float, r1: float) -> Array:
	var out: Array = crowd.people.filter(func(p):
		var d := (p.pos as Vector3).distance_to(pp)
		return d >= r0 and d < r1 and absf(p.pos.y - pp.y) < 3.0 and _free(p))
	out.sort_custom(func(x, y): return (x.pos as Vector3).distance_squared_to(pp) < (y.pos as Vector3).distance_squared_to(pp))
	return out

# ------------------------------------------------------------------ what happens
func party(a: String, pp: Vector3) -> bool:
	var who := _near(pp, 1.5, R)
	if who.size() < MIN: return false
	who.resize(mini(who.size(), MAX))
	Game.data.collected[KEY + a] = true
	Game.save()
	_single = rng.randf_range(SINGLE.x, SINGLE.y)
	stats.parties += 1; stats.people += who.size()
	for i in who.size():
		var p: Dictionary = who[i]
		var rel: String = RELIEF[(i + rng.randi() % 2) % 2]
		var ch: Array = [["up", "hop", rng.randf_range(3.0, 4.6)], ["fist", "idle", rng.randf_range(2.6, 4.0)], ["up", "idle", rng.randf_range(2.8, 4.0)]][(i + rng.randi() % 2) % 3]
		_begin(p, [[rel, "idle", rng.randf_range(2.7, 3.5)], ch], 0.05 * (p.pos as Vector3).distance_to(pp) + rng.randf_range(0.0, 0.9), i == 0)
	if l77 != null: l77.celebrate(a, 3.2)
	if log_on: print("[w653] t %.1f party in %s: %d people" % [t, a, who.size()])
	return true

func single(pp: Vector3) -> bool:
	var cam := get_viewport().get_camera_3d()
	var who := _near(pp, 2.5, 11.0).filter(func(p): return float(p.get("cheer_at", -1e9)) < t and (cam == null or cam.is_position_in_frustum((p.pos as Vector3) + Vector3(0, 1, 0))))
	if who.is_empty(): return false
	var p: Dictionary = who[rng.randi() % mini(3, who.size())]
	var k: String = ["brow", "chest", "fist"].filter(func(x): return x != _last)[rng.randi() % 2]
	_last = k
	_begin(p, [[k, "idle", rng.randf_range(2.2, 3.0)]], 0.0, k != "brow" and rng.randf() < 0.5)
	stats.singles += 1
	if log_on: print("[w653] t %.1f %s from a %s" % [t, k, p.species])
	return true

func _begin(p: Dictionary, steps: Array, wait: float, say: bool) -> void:
	acts.append({p = p, m = null, steps = steps, i = -1, t = 0.0, wait = wait, w = 0.0, say = say, over = false})

func _mod(p: Dictionary):
	var m = p.get("w653")
	if m != null and is_instance_valid(m): return m if m.ok else null
	var sks: Array = (p.node as Node).find_children("*", "Skeleton3D", true, false)
	if sks.is_empty(): return null
	m = Mod.new(); m.name = "W653"
	(sks[0] as Node).add_child(m)
	m.fat = Poses.FAT.get(String(p.species).trim_prefix("cit_"), 0.0)
	p.w653 = m
	return m if m.setup() else null

## one person's part; false = done
func _act(a: Dictionary, dt: float) -> bool:
	var p: Dictionary = a.p
	if not is_instance_valid(p.node): return false
	if a.wait > 0.0:
		a.wait -= dt
		return true
	if a.i < 0:
		if not _free(p): stats.taken += 1; return false       # (something else came first)
		a.m = _mod(p)
		if a.m == null: return false
		_next(a)
	a.t += dt
	var st: Array = a.steps[a.i]
	if not a.over and (p.state != "react" or p.react != st[1] or p.flee_from != Vector3.ZERO or not p.active): a.over = true; stats.taken += 1
	if not a.over and a.t >= float(st[2]):
		if a.i + 1 < a.steps.size(): _next(a); st = a.steps[a.i]
		else: a.over = true
	a.w = move_toward(float(a.w), 0.0 if a.over else 1.0, dt * (3.0 if a.over else 2.5))
	if not is_instance_valid(a.m): return false
	if not a.over and Game.player != null:
		var d: Vector3 = Game.player.global_position - p.pos
		if Vector2(d.x, d.z).length() > 0.5: p.yaw = lerp_angle(p.yaw, atan2(d.x, d.z), 1.0 - exp(-3.0 * dt))
	Poses.apply(a.m, st[0], a.t)
	# from one pose to the next through a short drop of the hands
	var k: float = a.w
	if a.i > 0: k *= smoothstep(0.0, 0.35, a.t)
	if a.i + 1 < a.steps.size(): k *= 1.0 - smoothstep(float(st[2]) - 0.3, float(st[2]), a.t)
	a.m.w = smoothstep(0.0, 1.0, k); a.m.active = a.m.w > 0.001
	if a.over and a.w <= 0.0: a.m.active = false; return false
	return true

func _next(a: Dictionary) -> void:
	a.i += 1; a.t = 0.0
	var st: Array = a.steps[a.i]
	crowd._react(a.p, st[1], float(st[2]) + 0.6)
	a.p.cheer_at = t + 40.0
	if a.say and a.i == a.steps.size() - 1: _say(a.p)

func _say(p: Dictionary) -> void:
	if lib.voice.playing or lib.voice_cd > 0.0 or (Snd.voice_player and Snd.voice_player.playing) or not V176.world_ok("citizen", 3.0): return
	var who := String(p.species).trim_prefix("cit_")
	var ids: Array = []
	for i in range(1, 4):
		for pre in ["lib_%s_thanks_%d", "panic_%s_cheer_%d"]:
			if ResourceLoader.exists(Snd.vpath(pre % [who, i])): ids.append(pre % [who, i])
	ids = preload("res://scripts/level/l858/l858.gd").fresh(ids)     # l858
	if ids.is_empty(): return
	if lib._say(p, R271.pick_line(ids, ids[rng.randi() % ids.size()]), -2.0) > 0.0:
		lib.voice_cd = rng.randf_range(8.0, 13.0); stats.said += 1
