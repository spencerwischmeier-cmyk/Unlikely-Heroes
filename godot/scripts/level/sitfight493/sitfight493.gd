extends RefCounted
## sitfight493 (H299): a citizen on a seat or a wall (sitlean373) gets up properly when a fight comes near.
## Before, sitlean373 only got up on use371's yield (every 0.2 s: danger364 danger, Vesk close, the city
## panicking). The crowd's own fight reactions ran every frame for everyone in state react, sitters included:
##   * a bot within 8 m: straight into "cower" (crowd._step threats)
##   * the fight zone (docks105 fight_clear D105.step): straight into a run out of it (d105_leave)
## Whichever came first won, and when it was one of these, sitlean373 saw someone else take the body over and slid it
## off the seat in 0.25 s under a cower or run clip ("pop", no stand-up), still facing the bench.
## Now, for people on a seat or wall (sitting down, seated, getting up), the same dangers first start sitlean373's
## quick stand-up (sl/sit_up at 2.5x, or the lean's push off the wall), and the crowd's fight reactions wait until
## they are on their feet (about 0.6 s). Then use371 lets the spot go and the normal panic takes them (cower, run
## out of the fight, look then flee), exactly as for anyone standing. Sitting again later is use371's as before
## (spots rest, and nobody walks to a spot with danger near). Nothing changes for anyone not on a seat or wall.
## Cost: one bot loop for people on seats only. `--no-sitfight493` = off.
const SL := preload("res://scripts/level/sitlean373/sitlean373.gd")
const D364 := preload("res://scripts/level/danger364/danger364.gd")
const D105 := preload("res://scripts/level/docks105/fight_clear.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-sitfight493")
const THREAT_R := 8.0           # crowd.gd's bot reaction range
static var stats := { ups = 0, held = 0 }

## crowd._step, for a person with p.sl: true while their fight reactions must wait (they are getting up)
static func hold(c, p: Dictionary) -> bool:
	if not ON or SL.inst == null or not p.has("sl"): return false
	var sl: Dictionary = p.sl
	if sl.ph == "out": stats.held += 1; return true          # on the way up: let it finish
	if sl.ph != "in" and sl.ph != "on": return false         # turning to sit (still standing) or already sliding off
	if not _danger(c, p): return false
	if SL.stand(p, true):
		stats.ups += 1
		return true
	return false

static func _danger(c, p: Dictionary) -> bool:
	if not c.calm:
		for b in c.bots:
			if (b as Vector3).distance_to(p.pos) < THREAT_R: return true
	if not c.d105.is_empty() and D105.blocked(c, p.pos): return true
	return D364.danger_at(c, p.pos) != Vector3.INF and not c.calm

## crowd._play: true while a quick stand-up (ours or use371's yield) must keep its clip: a bark, a look or a wave
## started in those 0.6 s used to count as a take-over and slid the body off the seat instead
static func keep_up(p: Dictionary) -> bool:
	return ON and SL.inst != null and p.has("sl") and p.sl.ph == "out" and float(p.sl.sp) > 1.5
