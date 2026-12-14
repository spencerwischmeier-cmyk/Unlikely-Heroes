extends RefCounted
## flinch403 (H203, 2026-12-14): bots react to hits in a readable, varied way. `--no-flinch403` = off.
## See /mnt/project-files/manager/flinch403/report.md. Logger: `--flinch403-log[=out.tsv]` (flinch403_log.gd).
## Visual only: the model's lean / flinch / the Crane Bot cab's recoil. Damage, health, knockback, stuns and timings
## are untouched.
##   - The hit lean follows impact267's ladder (light / medium / heavy, from combat.src and the amount) instead of
##     nearly the same 21-28 deg tip for a bolt and a wrench: light 10, medium 22, heavy 32 deg, less for heavier bots.
##   - It springs there over ~2 ticks instead of jumping the whole way in one (a 22 deg one-tick snap on every bolt),
##     and a hit while still leaning adds to what is left (stacked hits build up, capped at 0.6 rad) instead of
##     resetting it (a fast third hit could show nothing, and quick hits shivered back and forth).
##   - Each lean gets a small variant: its axis turned up to +-14 deg and its size +-12%, so repeated hits on one bot
##     don't look identical.
##   - Light hits shove the drawn body back about half as far (hit_react flinch), and the drawn body never strays more
##     than FLINCH_CAP from its collider (it strayed 0.25-0.35 m on a third of roller / crew hits: shots aimed at what
##     you see could miss).
##   - The Crane Bot's cab recoil is 2.5x (a bolt rocked it 0.3 deg: nothing to see on a 4 m cab).
static var ON := not OS.get_cmdline_user_args().has("--no-flinch403")
const LEAN := [0.17, 0.38, 0.55]      # rad by tier (light, medium, heavy)
const CAP := 0.6
const FLINCH_K := [0.55, 1.0, 1.0]
const FLINCH_CAP := 0.2
const BOSS_K := 2.5
const HEAVY_SRC := ["finisher", "slam", "bomb", "airburst", "lance"]
const MEDIUM_SRC := ["wrench", "punch", "stomp", "parry"]

static func tier(amount: float) -> int:
	var src := String(Game.combat.get("src")) if Game.combat and Game.combat.get("src") != null else ""
	if src in HEAVY_SRC: return 2
	if src in MEDIUM_SRC or amount >= 1.8: return 1
	return 0

## enemy.damage, after its own lean and hit_react's flinch: re-aim the lean, scale the flinch (fv0 = flinch_v before)
static func on_hit(bot: Node, amount: float, push: Vector3, fv0: Vector3) -> void:
	if not ON: return
	var tr := tier(amount)
	var mass: float = maxf(1.0, float(bot.react_mass))
	var axis := Vector3(push.z, 0, -push.x).rotated(Vector3.UP, randf_range(-0.25, 0.25))
	var add: Vector3 = axis * LEAN[tr] / sqrt(mass) * randf_range(0.88, 1.12)
	# enemy.damage set lean / lean_v outright; take that back: keep what was left of the last hit and add this one
	var was: Vector3 = bot.get_meta(&"f403_lean", Vector3.ZERO)
	var want: Vector3 = (was * 0.45 + add).limit_length(CAP)
	bot.lean = was
	bot.lean_v = (want - was) * 22.0
	bot.flinch_v = fv0 + (bot.flinch_v - fv0) * FLINCH_K[tr]

## enemy.damage, before it writes the lean: remember the lean the model shows now
static func before(bot: Node) -> void:
	if ON: bot.set_meta(&"f403_lean", bot.lean)

## hit_react.tick: how far the drawn body may be shoved off its collider
static func flinch_cap() -> float:
	return FLINCH_CAP if ON else 0.35

## cranebot._hurt: cab recoil gain
static func boss_k() -> float:
	return BOSS_K * randf_range(0.85, 1.15) if ON else 1.0   # (a little different every hit)
