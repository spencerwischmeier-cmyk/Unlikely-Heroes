extends Node
## knock318 (2026-12-12): fair knockback near drops. Every push that moves Vesk (combat.hurt_player's 6 m/s hit shove, a
## Work Crew bump, the Crane Bot's slam ring / sweep / cab bounce / outrigger shockwave) goes through K.push(). Where the
## push heads for a drop (no floor within 3 m below, no guard or wall in the way) the push is cut so the whole push (air
## time of the hop + the ground slide, ~v/7 m) ends 0.45 m short of the edge: a small hit never carries him off a deck.
## Pushes keep at least MIN_KICK so a hit still reads. Enemy damage and the boss's attacks are unchanged. After a push
## (0.6 s) a short ledge catch stops a slide that is about to leave the floor unless the stick is held toward the edge
## (his own choice). Guards (late197 / rails31, ZONE_LAYER) already hold: the sweep stops at them and they count as a wall.
## `--no-knock318` turns the fixes off (the log still works); `--knock318-log` prints each push and each knock-off
## ("[knock318] ..." rows: src, zone, where he stood, push dir, drop distance, whether a guard was on the path, whether
## it was in view, hull, what it cost) and a per-zone "[knock318-sum]" at exit.
const ZONE_LAYER := 1 << 10   # rails31 / late197 guards (only Vesk collides)
const GRAV := 28.0
const MIN_KICK := 1.8
const MARGIN := 0.45
const DROP_BELOW := 3.0
const SLIDE_K := 0.14        # ground slide ~ v/7 s-equivalent after landing
const CATCH_T := 0.6

static var _args := OS.get_cmdline_user_args()
static func on() -> bool: return not _args.has("--no-knock318")
static var inst: Node = null    # the watcher (logger) once the level is up

static func _ray(pl: Node3D, a: Vector3, b: Vector3, mask := 1) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b); q.collision_mask = mask
	if pl is CollisionObject3D: q.exclude = [(pl as CollisionObject3D).get_rid()]
	return pl.get_world_3d().direct_space_state.intersect_ray(q)

## Distance along flat `dir` from `pos` to the first drop edge, or INF (a wall / guard first, or no drop within `reach`).
static func drop_dist(pl: Node3D, pos: Vector3, dir: Vector3, reach: float) -> float:
	var wall := reach
	for h in [0.4, 1.0]:
		var w := _ray(pl, pos + Vector3(0, h, 0), pos + Vector3(0, h, 0) + dir * reach, 1 | ZONE_LAYER)
		if not w.is_empty(): wall = minf(wall, pos.distance_to(Vector3(w.position.x, pos.y, w.position.z)) - 0.1)
	var s := 0.3
	while s <= wall:
		var p := pos + dir * s
		if _ray(pl, p + Vector3(0, 0.6, 0), p - Vector3(0, DROP_BELOW + 0.2, 0), 1).is_empty(): return s
		s += 0.3
	return INF

## k: the push (velocity added). Returns the push to apply. src: "hit", "crew", "slam", "sweep", "cab", "shock".
static func push(pl: CharacterBody3D, k: Vector3, src: String, from = null) -> Vector3:
	if pl == null: return k
	var kh := Vector3(k.x, 0, k.z)
	var vh := kh.length()
	var out := k
	var dist := INF
	var t_air := 0.0
	if vh > 0.01:
		var dir := kh / vh
		var floor_ok: bool = pl.is_on_floor() or pl.grounded
		t_air = maxf(0.0, 2.0 * (k.y + maxf(0.0, pl.velocity.y)) / GRAV) if k.y > 1.0 else 0.0
		t_air = minf(t_air, 1.2)
		var t_all := t_air + SLIDE_K
		var along := maxf(0.0, Vector3(pl.velocity.x, 0, pl.velocity.z).dot(dir))
		var reach := clampf((vh + along) * t_all + 1.0, 2.0, 9.0)
		dist = drop_dist(pl, pl.global_position, dir, reach) if floor_ok else INF
		if on() and dist < INF:
			var room := maxf(0.0, dist - MARGIN)
			var allow := room / t_all - along
			var want := clampf(allow, minf(MIN_KICK, vh), vh)
			if want < vh:
				out = Vector3(dir.x * want, k.y, dir.z * want)
				if t_air > 0.0 and room < 0.3: out.y = minf(k.y, 2.5)     # no big hop from the lip
	if inst and inst.has_method("note"): inst.note(src, k, out, dist, from)
	if on() and inst: inst.catch_t = CATCH_T
	return out

# ---------------- watcher: ledge catch + log ----------------
var catch_t := 0.0
var log_on := _args.has("--knock318-log")
var rec := {}             # the push being watched for a knock-off
var rec_t := 0.0
var pushes := 0
var offs := 0
var zones := {}           # zone id -> {pushes, offs, fell, hull}
var _hull0 := 0
var _fell := false
var _seen_guard := false

func _ready() -> void:
	process_physics_priority = -5     # before the player: the catch edits velocity ahead of his move
	inst = self
	Game.player_fell.connect(func(): _fell = true)
	for a in _args:
		if a.begins_with("--knock318-shots="): add_child(preload("res://scripts/level/knock318/knock318_shots.gd").new())
	if _probe(): add_child(preload("res://scripts/level/knock318/knock318_probe.gd").new())
	Game.player_respawned.connect(func(_p): if not rec.is_empty(): _end("respawn" if rec.stage == 1 else "ko"))

func _probe() -> bool:
	for a in _args:
		if a.begins_with("--knock318-probe"): return true
	return false

func _zone() -> String:
	var st = Game.story
	return String(st.current_id()) if st and st.active else "-"

func note(src: String, k: Vector3, out: Vector3, dist: float, from) -> void:
	pushes += 1
	var z := _zone()
	if not zones.has(z): zones[z] = {pushes = 0, offs = 0, lost = 0, cut = 0, hull = 0}
	zones[z].pushes += 1
	if out != k: zones[z].cut += 1
	var pl: CharacterBody3D = Game.player
	if pl == null: return
	var dir := Vector3(k.x, 0, k.z).normalized()
	var guard := not _ray(pl, pl.global_position + Vector3(0, 0.5, 0), pl.global_position + Vector3(0, 0.5, 0) + dir * 3.0, ZONE_LAYER).is_empty()
	var seen := true
	if from is Vector3 and pl.cam and pl.cam.camera: seen = pl.cam.camera.is_position_in_frustum(from)
	rec = {src = src, zone = z, pos = pl.global_position, dir = dir, k = k, out = out, dist = dist, guard = guard, seen = seen,
		hull = Game.combat.hull if Game.combat else 0, t = 0.0, fy = pl.global_position.y, stage = 0}
	rec_t = 0.0
	_fell = false
	if log_on:
		print("[knock318] push src=%s zone=%s at=%s dir=(%.2f,%.2f) k=%.1f -> %.1f up %.1f  drop_in=%s guard=%s seen=%s" % [src, z, _v(pl.global_position), dir.x, dir.z,
			Vector3(k.x, 0, k.z).length(), Vector3(out.x, 0, out.z).length(), out.y, "none" if dist == INF else "%.2f" % dist, guard, seen])

func _v(v: Vector3) -> String: return "(%.1f,%.1f,%.1f)" % [v.x, v.y, v.z]

func _end(how: String) -> void:
	if rec.is_empty(): return
	var r := rec; rec = {}
	if how == "fell" or how == "respawn" or how == "drop":
		var z: String = r.zone
		zones[z].offs += 1; offs += 1
		var h: int = Game.combat.hull if Game.combat else 0
		var cost := "none"
		if how == "respawn" or _fell: zones[z].lost += 1; cost = "VOID: respawn at checkpoint, 1 hull (fall) + hull %d -> %d" % [r.hull, h]
		else: cost = "landed lower (%.1f m down): no damage, route progress lost" % (r.fy - Game.player.global_position.y)
		print("[knock318] KNOCK-OFF src=%s zone=%s from=%s dir=(%.2f,%.2f) push %.1f drop_in=%s guard_on_path=%s seen=%s  cost: %s" % [r.src, z, _v(r.pos), r.dir.x, r.dir.z,
			Vector3(r.out.x, 0, r.out.z).length(), "none" if r.dist == INF else "%.2f" % r.dist, r.guard, r.seen, cost])

func _physics_process(dt: float) -> void:
	var pl: CharacterBody3D = Game.player
	if pl == null: return
	if not rec.is_empty():
		rec_t += dt
		if pl.global_position.y < rec.fy - 3.0 and not pl.is_on_floor() and pl.velocity.y < -5.0 and rec.stage == 0:
			rec.stage = 1
		if rec.stage == 1 and pl.is_on_floor(): _end("drop")
		if rec_t > 6.0: rec = {}
		elif pl.global_position.y < -24.0: _end("fell")
	if catch_t <= 0.0 or not on(): return
	catch_t -= dt
	if pl.riding or pl.swing_hook or not pl.is_on_floor() or pl.velocity.y > 1.0: return
	var hv := Vector3(pl.velocity.x, 0, pl.velocity.z)
	var sp := hv.length()
	if sp < 1.5: return
	var dir := hv / sp
	var wish: Vector3 = pl.wish_dir()
	if wish.length() > 2.0 and wish.normalized().dot(dir) > 0.4: return     # his own run: his choice
	var d := drop_dist(pl, pl.global_position, dir, sp * 0.16 + 0.5)
	if d < INF and d < sp * 0.16 + MARGIN:
		pl.velocity.x *= 0.25; pl.velocity.z *= 0.25
		if log_on: print("[knock318] ledge catch at %s speed %.1f" % [_v(pl.global_position), sp])

func _exit_tree() -> void:
	if zones.is_empty() and not log_on: return
	for z in zones: print("[knock318-sum] zone=%s pushes=%d cut=%d knock-offs=%d void=%d" % [z, zones[z].pushes, zones[z].cut, zones[z].offs, zones[z].lost])
	print("[knock318-sum] total pushes=%d knock-offs=%d on=%s" % [pushes, offs, on()])
