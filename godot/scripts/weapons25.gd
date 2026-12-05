extends RefCounted
## weapons25 (2026-12-04): a clear job for each blaster, so each is the best pick somewhere and none is best
## everywhere. combat24's probe found the Seeker Hive held all fight beat every other way of fighting (Hive Lock did
## ~85% of the damage: auto-aimed, homing, several drones for one round, and its locked drones cracked plating),
## while the Scatter Bloom was the weakest pick at a normal fighting distance. The jobs now:
##   Arc Lancer     the all-rounder: never runs dry, precise at any range (unchanged)
##   Scatter Bloom  point blank: the closer, the harder, and its blast swats bot shots out of the air
##   Thump Lobber   over cover and through plating (unchanged; it gains from the drones losing the plate crack)
##   Seeker Hive    fliers and spread-out groups at range: drones need room to fly and a full lock costs more
## Measured with `--combat-lab` (ttk per bot type and range, ammo per kill, `--lab-only=crowd`) and the
## `--enemy-test=mix --et-bot --et-style=<weapon>` autoplayer. `--no-weapons25` turns all of it off; each part:
##   --no-hive-pace    Hive Lock is the sure thing, not the fast thing: a volley costs 1 round per 2 drones (rounded
##                     up; it was 1 round however many locks, so a full V1 lock was 3 homing drones for the price of 2
##                     plain ones), a lock paints every 0.26 s (was 0.2) and locked drones hit x1.25 (was x1.35)
##   --no-hive-runup   a drone needs room to get up to speed: one that hits a bot within 6 m of where it left the
##                     muzzle lands softer (x0.5 at 2 m and closer, full from 6 m; a soft one says BONK now and then)
##   --no-light-drones drones are light: against plating or a Patch Drone shield a drone hits for at most 1.4, so
##                     it chips them like a bolt (the wrench, lobber, Vent Lance and Petal Punch crack them)
##   --no-bloom-close  Scatter Bloom pellets that hit within 3 m of the muzzle land x1.5, easing to x1 at 6 m
##   --no-petal-guard  a Scatter Bloom blast swats bot shots in front of it (within 5 m, wider each level) out of
##                     the air, so closing in with the Bloom is safer
## Nothing is built per shot: the swat reuses FX sparks/rings and frees the shot node like a hit does.

static var _args := OS.get_cmdline_user_args()
static var off: bool = _args.has("--no-weapons25")
static var hive_pace: bool = not off and not _args.has("--no-hive-pace")
static var hive_runup: bool = not off and not _args.has("--no-hive-runup")
static var light_drones: bool = not off and not _args.has("--no-light-drones")
static var bloom_close: bool = not off and not _args.has("--no-bloom-close")
static var petal_guard: bool = not off and not _args.has("--no-petal-guard")

static var PAINT := _num("--w25-paint=", 0.26)         # s per lock at V1 (was 0.2); -0.012 a level as before (`--w25-paint=` tunes)
static var LOCK_MULT := _num("--w25-lockmult=", 1.25)  # locked drone damage (was 1.35)
const RUNUP_NEAR := 2.0       # m from the launch point: drones hit x RUNUP_MIN here and closer
const RUNUP_FULL := 6.0       # full damage from here on
const RUNUP_MIN := 0.5
const LIGHT_CAP := 1.4        # under plating's 1.5 crack line (enemy_roller.gd) and the Patch shield's
const CLOSE_NEAR := 3.0
const CLOSE_FAR := 6.0
const CLOSE_MULT := 1.5
const SWAT_REACH := 5.0

## counters the probe / lab print
static var stats := { ration_extra = 0, runup_soft = 0, runup_lost = 0.0, light_capped = 0, close_hits = 0, close_bonus = 0.0, swats = 0 }
static var _swat_text_ms := -10000
static var _bonk_text_ms := -10000
const T27 := preload("res://scripts/systems/teach27.gd")   # teach27's hooks (cards the first time a rule bites)
const A35 := preload("res://scripts/audio35.gd")   # audio35: BONK, SWAT and the drone tink (`--no-audio35`: as before)

static func _num(key: String, def: float) -> float:
	for a in _args: if a.begins_with(key): return float(a.substr(key.length()))
	return def

## Seconds between Hive Lock paints at level `lv`.
static func paint_time(lv: int) -> float:
	return (PAINT if hive_pace else 0.2) - 0.012 * (lv - 1)

## Locked drone damage multiplier.
static func lock_mult() -> float:
	return LOCK_MULT if hive_pace else 1.35

## Rounds a Hive Lock volley of `n` drones costs (never more than what is left).
static func locked_cost(n: int, left: int) -> int:
	if not hive_pace: return 1
	var c := int(ceil(n / 2.0))
	c = clampi(c, 1, maxi(1, left))
	stats.ration_extra += c - 1
	return c

## Damage for a player projectile `b` (combat.bolts entry) hitting target `t` at `pos`.
static func hit_damage(b: Dictionary, t: Node, pos: Vector3) -> float:
	var dmg: float = b.dmg
	if off or not b.has("o"): return dmg
	var d: float = (b.o as Vector3).distance_to(pos)
	match b.kind:
		"seeker":
			if hive_runup and d < RUNUP_FULL:
				var k := clampf((d - RUNUP_NEAR) / (RUNUP_FULL - RUNUP_NEAR), 0.0, 1.0)
				var out := snappedf(dmg * lerpf(RUNUP_MIN, 1.0, k), 0.1)
				stats.runup_soft += 1; stats.runup_lost += dmg - out
				dmg = out
				var now := Time.get_ticks_msec()
				if k < 0.35 and now - _bonk_text_ms > 3000 and Game.combat:
					_bonk_text_ms = now
					Game.combat.float_text(pos + Vector3(0, 0.6, 0), "BONK!", Game.combat.weapon_color("seeker_hive"), 30)
				if k < 0.35: T27.hit("bonk"); A35.bonk(pos)
			if light_drones and dmg > LIGHT_CAP and _shelled(t):
				dmg = LIGHT_CAP; stats.light_capped += 1
				A35.drone_tink(t, pos)
				T27.hit("hive_plate")
		"pellet":
			if bloom_close and d >= 8.0: T27.hit("bloom_far")
			if bloom_close and d < CLOSE_FAR:
				var k := clampf((d - CLOSE_NEAR) / (CLOSE_FAR - CLOSE_NEAR), 0.0, 1.0)
				var out := snappedf(dmg * lerpf(CLOSE_MULT, 1.0, k), 0.05)
				stats.close_hits += 1; stats.close_bonus += out - dmg
				dmg = out
	return dmg

## Plating still on, or a Patch Drone shield over it.
static func _shelled(t: Node) -> bool:
	var a = t.get("armor")
	if a != null and float(a) > 0.0: return true
	var p = t.get("patch_by")
	return p != null and is_instance_valid(p) and p.has_method("shielding") and p.call("shielding", t)

## Petal Guard: a Scatter Bloom blast from `muzzle` along `dir` swats the bot shots in front of it.
static func swat(combat: Node, muzzle: Vector3, dir: Vector3, lv: int) -> void:
	if not petal_guard: return
	var reach := SWAT_REACH + 0.25 * (lv - 1)
	var cone := 0.55 - 0.03 * (lv - 1)
	var n := 0
	var shots: Array = combat.shots
	for i in range(shots.size() - 1, -1, -1):
		var s: Dictionary = shots[i]
		if s.get("reflected", false) or not is_instance_valid(s.node): continue
		var p: Vector3 = s.node.global_position
		var d := p - muzzle
		var l := d.length()
		if l > reach or (l > 0.6 and d.normalized().dot(dir) < cone): continue
		FX.sparks(p, combat.weapon_color("scatter_bloom").lightened(0.3), 8, 5.0)
		s.node.queue_free(); shots.remove_at(i)
		n += 1
	if n == 0: return
	stats.swats += n
	T27.hit("swat")
	if A35.has("a35_swat"): Snd.play("a35_swat", -2, 0.08, 0.12)
	else: Snd.play("melee_hit", -6, 0.08, 0.0, 1.5)
	var now := Time.get_ticks_msec()
	if now - _swat_text_ms > 2000:
		_swat_text_ms = now
		combat.float_text(muzzle + dir * 2.0 + Vector3(0, 0.5, 0), "SWAT!", combat.weapon_color("scatter_bloom").lightened(0.3), 34)
