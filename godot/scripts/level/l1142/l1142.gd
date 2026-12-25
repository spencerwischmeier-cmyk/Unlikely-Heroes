extends RefCounted
## l1142 (2026-12-25, `--no-l1142` = off, PC only): townsfolk of a freed area calm down. Found on 10-minute walks through the docks,
## terrace and gardens before and after each is freed. Same people, places, clips and dice as before.
##   STAY    at the end of a walk they stood 1.2-3.5 s and were off again, so most of a freed square was always on the move. They
##           stay about three times as long: a look or a rest, or their wave and then a rest.
##   CHEERS  the joy never wore off: hops at every sixth stop, and somebody within 9 m greeted Vesk every 1.6-4.2 s for the
##           rest of the level. PARTY_S after the area was freed (at once after a Continue) nobody hops at a stop any more and
##           the greetings come GAP times as far apart.
##   TURNS   whoever set off the other way spun round on the spot in a third of a second, already under way. They turn at
##           TURN at most, and don't walk before they mostly face the way they go.
## People who run from something, evacuees, stallkeepers and the citizen with the tip keep their own ways.
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-l1142") and Device.tier() == "pc"
const LONGER := 3.0
const PARTY_S := 75.0
const RESTORED_S := 40.0      # freed this soon after the load: a Continue
const GAP := 3.0
const HOP_S := 1.5
const TURN := deg_to_rad(260.0)      # a second
const GEST := ["hop", "wave", "shout"]
static var stats := {stays = 0, settled = 0, turns = 0, gaps = 0}

static func calm(c, p: Dictionary) -> bool:
	return ON and (c.calm or p.get("lib", false)) and p.flee_from == Vector3.ZERO and p.role != "evac" and not p.get("tipper", false)

static func _over(since: float, now: float) -> bool: return since < RESTORED_S or now - since > PARTY_S

## crowd._follow: what they may do at the end of a walk. As many entries as before: the dice fall the same
static func acts(c, p: Dictionary, was: Array) -> Array:
	if c.calm or not calm(c, p): return was      # (after the Crane Bot: l763's own party)
	var k := StringName("l1142_" + String(p.get("area", "")))
	if not c.has_meta(k): c.set_meta(k, c.t)
	return was.map(func(a): return "look" if a == "hop" else a) if _over(c.get_meta(k), c.t) else was

## ... and for how long. p.l1142: [the clip, the time left at which they settle down from it, the time left]
static func stay(c, p: Dictionary, act: String, secs: float) -> float:
	if not calm(c, p) or p.get("keeper", false): return secs
	var all := secs * LONGER
	p.l1142 = [act, all - secs if act in GEST else all * 0.4, all]
	stats.stays += 1
	return all

## crowd._step, standing
static func settle(c, p: Dictionary, dt: float) -> void:
	var l: Array = p.l1142
	if absf(p.t - (float(l[2]) - dt)) > 0.01: p.erase("l1142"); return      # a greeting, a scare: something else came up
	l[2] = p.t
	if p.anim != l[0]:      # Vesk bumped into them and they hopped: not for the rest of a long stay
		l[0] = p.anim; l[1] = p.t - HOP_S if p.anim in GEST else -1.0
	if p.t > float(l[1]): return
	l[0] = "look" if l[0] == "idle" else "idle"; l[1] = -1.0; stats.settled += 1
	c._play(p, l[0], 0.4)

## crowd._follow: this frame's step of somebody who still faces another way (dir: where they are going)
static func set_off(c, p: Dictionary, dir: Vector3, step: Vector3) -> Vector3:
	if p.has("l1142"): p.erase("l1142")
	if not calm(c, p): return step
	var off := absf(angle_difference(p.yaw, atan2(dir.x, dir.z)))
	return step * clampf(1.6 - off, 0.05, 1.0)

## crowd._face: the yaw after this frame, `to` without a limit
static func turn(c, p: Dictionary, to: float, dt: float) -> float:
	if not calm(c, p): return to
	var by := angle_difference(p.yaw, to)
	if absf(by) <= TURN * dt: return to
	stats.turns += 1
	return p.yaw + signf(by) * TURN * dt

## liberation._cheers: s to the next greeting
static func gap(since: float, now: float, secs: float) -> float:
	if not ON or not _over(since, now): return secs
	stats.gaps += 1
	return secs * GAP
