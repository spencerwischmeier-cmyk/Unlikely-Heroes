extends RefCounted
## i856 (level 1, PC tier; `--no-i856` = off, phones: off): bots and the Crane Bot answer the floor they touch.
## Every bot landed with the same thud and a pink or orange puff, and the Crane Bot's and the Crew Chief's dust was the same sand
## colour on steel, cobbles, lawns and slag. kick216 and the footsteps know the floor under Vesk only.
##   dust     FX.dust() takes the colour of the floor right there, unless kick216 has already set Vesk's. The bots' landing puffs too.
##   landing  the floor's own footstep under the thud, quiet; an attack's sounds and rings (what warns the player) are untouched.
## Existing sounds and colours (kick216.LOOK) only. Nothing per frame: one short ray per puff, kept for a second by place.
const Device := preload("res://scripts/device.gd")
const Surf := preload("res://scripts/level/surf221/surf221.gd")
const Step := preload("res://scripts/level/step204/step204.gd")
const Kick := preload("res://scripts/level/kick216/kick216.gd")
const I657 := preload("res://scripts/level/i657/i657.gd")
const I830 := preload("res://scripts/level/i830/i830.gd")
const Water := preload("res://scripts/level/water351/water351.gd")
static var on := not OS.get_cmdline_user_args().has("--no-i856")
static var stats := { asked = 0, unknown = 0, us = 0, worst = 0, lands = 0 }
static var _kept := {}             # Vector3i (half metres) -> [until ms, look]
const KEEP_MS := 1000
const STEP_DB := -11.0
## a footstep set -> a name in kick216.LOOK
const LOOKS := { dirt = "gravel", junk = "gravel", cobble = "stone", brick = "stone", leaf = "grass", plank = "wood", planks = "wood" }

static func usable() -> bool: return on and not Device.lite() and Game.level != null and is_instance_valid(Game.level)

## what the floor just under `p` looks like (a kick216.LOOK name), or "" (no floor within 1.5 m, or nobody knows)
static func look(p: Vector3) -> String:
	if not usable() or not (Game.level as Node3D).is_inside_tree(): return ""
	var key := Vector3i((p * 2.0).floor())
	var now := Time.get_ticks_msec()
	var e: Array = _kept.get(key, [])
	if not e.is_empty() and int(e[0]) > now: return e[1]
	var t0 := Time.get_ticks_usec()
	var s := _look(p)
	t0 = Time.get_ticks_usec() - t0
	stats.asked += 1; stats.us += t0; stats.worst = maxi(stats.worst, t0)
	if s == "": stats.unknown += 1
	if _kept.size() > 64: _kept.clear()
	_kept[key] = [now + KEEP_MS, s]
	return s

static func _look(p: Vector3) -> String:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.4, 0), p - Vector3(0, 1.5, 0), 1)
	var skip: Array[RID] = []
	var hit := {}
	for i in 4:          # bots, Vesk and other moving bodies are on the way
		q.exclude = skip
		hit = (Game.level as Node3D).get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty() or not (hit.collider is CharacterBody3D or hit.collider is RigidBody3D): break
		skip.append(hit.rid)
	if hit.is_empty() or hit.collider is CharacterBody3D or (hit.normal as Vector3).y < 0.6: return ""
	var at: Vector3 = hit.position
	if _wet(at): return ""
	if I830.on_grate(at): return "metal"
	if I657.inst != null and I657.inst.ready_:
		var kind := String(I657.inst.drawn.boxed(at).get("kind", ""))
		if Kick.LOOK.has(kind): return kind
	var set := String(Surf.cover_at(at).get("set", ""))
	if set == "": set = Surf._ground_copy(hit.collider)
	if set == "": set = Surf.slab_at(at)
	set = LOOKS.get(set, set)
	return set if Kick.LOOK.has(set) else ""

## under water351's streams and basins (it answers a bot there with rings itself)
static func _wet(p: Vector3) -> bool:
	if not Water.ON or Water.inst == null or not is_instance_valid(Water.inst): return false
	for t: Dictionary in Water.inst._near:
		var dy := p.y - (t.c as Vector3).y
		if dy < 0.1 and dy > -0.8 and Water.inside(t, p): return true
	return false

## FX.dust(): the colour of the floor at `p`, else `c`
static func tint(p: Vector3, c: Color) -> Color:
	var s := look(p)
	return (Kick.LOOK[s] as Dictionary).dust if s != "" else c

## a bot touched down: the floor's own footstep, quiet, under whatever it plays itself. `k` 0..1 = how hard
static func land(b: Node3D, k := 1.0) -> void:
	if not usable() or _wet(b.global_position): return
	var set := step_of(b)
	if set == "" or not Snd.has_sound("step_" + set): return
	stats.lands += 1
	Snd.at("step_" + set, b.global_position, STEP_DB + 8.0 * (k - 1.0), 0.1, 0.08)

## the footstep set of the floor under a bot, or ""
static func step_of(b: Node3D) -> String:
	var set := Surf.surface_at(b)
	if set == "": set = Step.surface_at(b)
	return set if set != "" else Surf.slab_at(b.global_position)
