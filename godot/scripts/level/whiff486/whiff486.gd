extends RefCounted
## whiff486 (`--no-whiff486`): the wrench finisher clanging on a whiff (beta pass 66: "the finisher plays impact_metal even
## on a whiff in open air and on far misses; steps 1 and 2 only whoosh").
## Found (wrench455 probe with Snd.play, Snd.at and AE.play3 all logged, call stacks on every impact / prop sound): the
## clang is not the wrench. When a swing's sweep starts (player.gd's melee_hit runs out), props211 makes the reactive
## props in its reach answer the swing, hit or miss. Its finisher rule is combat.melee's old one, 3.2 m ALL ROUND
## (steps 1 and 2: 2.6 m, in front). So every finisher, even into open air, knocked the metal litter, buckets and
## drums up to 3.2 m away beside and behind Vesk: impact_metal / bucket clang / drum ping with sparks (reproduced next
## to the docks scrap and buckets: c3 whiff = impact_metal + debris + bucket clang, c1/c2 at the same spot = nothing
## metal). Whether it played depended on where the litter lay, so the plaza runs only sometimes heard it.
## Fix: a finisher's props answer like steps 1-2 (2.6 m, in front) when its sweep starts; the extra all-round 3.2 m ones
## wait, and answer only if the finisher hits something (when its first hit lands), else they are dropped by the end of
## its window. Hits, damage, sounds of the wrench itself and the wall knock are unchanged.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-whiff486")
const M330 := preload("res://scripts/level/melee330/melee330.gd")
static var _pend: Array = []    # [system node, item dict, dir, power, at] waiting for the finisher's first hit
static var stats := { deferred = 0, played = 0, dropped = 0 }
static var _since := 0           # when the held pokes were made (a held poke never outlives its own swing: 0.5 s)

## props211._swing: true when this finisher-only poke (outside the steps 1-2 rule) is held back
static func defer(fin: bool, R: Node, it: Dictionary, dir: Vector3, power: float, at: Vector3, l: float, front: bool) -> bool:
	if not ON or not fin or not M330.ON or not M330.active: return false
	if l <= 2.6 and (l < 0.8 or front): return false     # steps 1-2 would poke it too: as before
	if _pend.is_empty(): _since = Time.get_ticks_msec()
	_pend.append([R, it, dir, power, at])
	stats.deferred += 1
	return true

## props211._process, every frame: the held pokes play on the finisher's first hit, or go at its window's end
static func tick(p211: Node) -> void:
	if _pend.is_empty(): return
	if Time.get_ticks_msec() - _since > 500:
		stats.dropped += _pend.size(); _pend.clear(); return
	if not M330.hit_list.is_empty():
		for e in _pend:
			if is_instance_valid(e[0]) and p211.call("_poke", e[0], e[1], e[2], e[3], e[4], true): stats.played += 1
		_pend.clear()
	elif not M330.active:
		stats.dropped += _pend.size()
		_pend.clear()
