extends Node
## debris236: fight leftovers land, settle and leave tidily. Off with `--no-debris236`.
## What a fight leaves: scrap-burst bits (chars/scrap_burst.gd, ~2 s), sprocket / repair cell / ammo drops (combat.pickups), and
## pooled scorch marks (fx59, weapon_feel; these already fade). The probe (`--debris236-probe`) found, over a story-auto run:
##   - scrap bits floating in the air or sunk into crates and kerbs (22 + 11 a run): every bit of a burst bounced on ONE floor
##     height, taken under the bot when it died, so bits thrown off a crate, a ledge or a step hung at that height or passed through.
##   - a repair cell or ammo canister nobody picked up vanished in one frame at 25 s.
## Now:
##   FLOOR   each bit finds the floor under itself (a ray down from just above it, again after 0.08 s or 8 cm of travel), so it lands on the
##           crate, the step or the lower deck it is actually over (scrap_burst.gd asks ground() below; 2 lines there).
##   FADE    a cell or ammo canister left lying shrinks away over its last 1.5 s instead of popping out.
##   MARKS   the scorch-mark pools (weapon_feel's 20 shot marks, fx59's 10 blast marks) reuse the oldest mark for each new hit; in a
##           busy fight that blinked a dark mark away and re-placed it at once (~70-100 times in a plaza fight). The next 4 / 2 in
##           line now start their own fade early, so the one that gets reused has already shrunk or faded out.
##   CAP     at most MAX_LOOSE cells / canisters lie about at once; the oldest beyond that starts its fade (a long brawl's pile).
##   TIDY    when a zone is finished, any cell or canister still lying within 40 m starts its fade TIDY_AFTER s later at the
##           latest, so the crowd that comes back (return234) walks onto a tidy square. Sprockets are untouched (they already stream
##           to Vesk) and nothing is removed while he is within 3 m of it.
## Cost: per moving scrap bit one ray every 0.08 s for ~2 s; per lying pickup a few float ops 8 times a second.

const X59 := preload("res://scripts/systems/fx59.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-debris236")
## f1080 (`--no-f1080` = off): a bit thrown past the edge of an island falls on; it used to lie in mid-air at the height the bot stood at
static var F1080: bool = not OS.get_cmdline_user_args().has("--no-f1080")
const RAY_EVERY := 0.08
const LIFE := 25.0            # combat.gd frees a pickup at this age
const FADE := 1.5
const MAX_LOOSE := 8
const TIDY_AFTER := 15.0
const TIDY_R := 40.0

var stats := { grounds = 0, faded = 0, capped = 0, tidied = 0, prefaded = 0 }
var _t := 0.0
var _tick := 0.0
var _tidy: Array = []         # { pos, at }

## scrap_burst.gd: the floor height under this bit (cached per bit, refreshed while it moves)
static func ground(b: Node3D, p: Dictionary, gp: Vector3) -> float:
	var now := Time.get_ticks_msec() * 0.001
	if p.has("g236") and now - float(p.g236t) < RAY_EVERY and Vector2(gp.x - float(p.g236x), gp.z - float(p.g236z)).length() < 0.08: return float(p.g236)
	var q := PhysicsRayQueryParameters3D.create(gp + Vector3(0, 0.35, 0), gp + Vector3(0, -8.0, 0))
	q.collision_mask = 1
	var h := b.get_world_3d().direct_space_state.intersect_ray(q)
	var g: float = (h.position as Vector3).y if h else (-INF if F1080 else float(b.get("ground")))
	if g == -INF: g = gp.y - 50.0
	p.g236 = g; p.g236t = now; p.g236x = gp.x; p.g236z = gp.z
	var me := Game.level.get_node_or_null("Debris236") if Game.level else null
	if me: me.stats.grounds += 1
	return g

func _ready() -> void:
	process_priority = 120
	Game.objective_done.connect(func(_id: String):
		if Game.player: _tidy.append({ pos = Game.player.global_position, at = _t }))

func _process(dt: float) -> void:
	_t += dt
	var cb = Game.combat
	if cb == null: return
	_tick -= dt
	var pp: Vector3 = Game.player.global_position if Game.player else Vector3.INF
	if _tick <= 0.0:
		_tick = 0.125
		_rules(cb, pp)
	# scorch marks: the next few in each pool's line already fade, so reusing one never blinks a dark mark away
	var f = cb.get("feel")
	if f != null and is_instance_valid(f): _prefade(f.marks, int(f.mark_i), 0.6, 4)
	if X59.I != null and is_instance_valid(X59.I): _prefade(X59.I.decals, int(X59.I.decal_i), 1.5, 2)
	# the fade itself, every frame (combat.gd does not touch a cell's or canister's scale)
	for p in cb.pickups:
		if p.kind == "nut" or not is_instance_valid(p.node): continue
		var left: float = LIFE - float(p.t)
		if left < FADE:
			var k := clampf(left / FADE, 0.02, 1.0)
			(p.node as Node3D).scale = Vector3.ONE * k * k
			if not p.has("f236"): p.f236 = true; stats.faded += 1

func _prefade(pool: Array, next_i: int, fade: float, k: int) -> void:
	if pool.is_empty(): return
	for j in mini(k, pool.size()):
		var m: Dictionary = pool[(next_i + j) % pool.size()]
		if not (m.node as Node3D).visible: continue
		if float(m.t) < float(m.life) - fade:
			m.t = float(m.life) - fade
			stats.prefaded += 1

func _rules(cb: Node, pp: Vector3) -> void:
	var loose: Array = []
	for p in cb.pickups:
		if p.kind == "nut" or not is_instance_valid(p.node) or float(p.t) < 1.5: continue
		if float(p.t) < LIFE - FADE: loose.append(p)
		# a finished zone close by: start the fade by TIDY_AFTER at the latest
		for z in _tidy:
			if (p.node as Node3D).global_position.distance_to(z.pos) < TIDY_R:
				var fade_at: float = float(z.at) + TIDY_AFTER
				if _t >= fade_at and float(p.t) < LIFE - FADE and (p.node as Node3D).global_position.distance_to(pp) > 3.0:
					p.t = LIFE - FADE; stats.tidied += 1
	if loose.size() > MAX_LOOSE:
		loose.sort_custom(func(a, b): return float(a.t) > float(b.t))
		for i in loose.size() - MAX_LOOSE:
			var p: Dictionary = loose[i]
			if (p.node as Node3D).global_position.distance_to(pp) > 3.0: p.t = LIFE - FADE; stats.capped += 1
	_tidy = _tidy.filter(func(z): return _t - float(z.at) < TIDY_AFTER + 30.0)
