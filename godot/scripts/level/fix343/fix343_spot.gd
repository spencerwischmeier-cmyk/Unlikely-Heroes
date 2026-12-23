extends Node
## fix343 respawn spot (item 3; `--no-fix343` = off; `--fix343-spot-log` prints each pick). Beta pass 47: one knockout put Vesk back
## 3.9 m from a bot with two more near. resp201 / respawn323 already hop bots within 6 m off the checkpoint and give him cover time, but
## the spot itself was always the checkpoint's centre. When a live bot (same floor) is within NEAR m of the checkpoint, Vesk is now put
## on the best nearby spot instead: 16 directions x 3 rings (1.5 / 3 / 4.5 m) round the checkpoint, each needing level floor
## at the checkpoint's height, a clear walk from the checkpoint, headroom, and floor under 4 points 0.8 m round it (so never at an
## edge). The pick has the farthest nearest bot, then the fewest within 6 m, with a small cost for moving (0.2 per m); it must beat the
## checkpoint by 1.5 m. Only the spot moves: no bot is removed, the cover time (resp201 GRACE) and the wave timers are untouched, the
## respawn point itself (the checkpoint) is kept, and resp201 / respawn323 (deferred, they run after this) hop bots and face the fight
## from the new spot. Not in set pieces (they restart from their own start).
const F999 := preload("res://scripts/level/fix343/f999.gd")
const NEAR := 9.0
const GAIN := 1.5
const RINGS := [1.5, 3.0, 4.5]
const DIRS := 16

var _lost := false      # f999: he went down or fell (Continue and the menus put him on the checkpoint itself)

func _ready() -> void:
	Game.player_respawned.connect(_on_respawn)
	Game.player_downed.connect(func(): _lost = true)
	Game.player_fell.connect(_on_fell)

## f999: player.gd says "fell" just after it has put him back, so between two fights the spot is looked for now
func _on_fell() -> void:
	if not F999.on() or Game.player == null or (Game.story != null and Game.story.active): return
	_lost = true
	_on_respawn(Game.player.respawn_pos)

func _live_bots() -> Array:
	var out: Array = []
	for b in get_tree().get_nodes_in_group("bots"):
		if is_instance_valid(b) and b is Node3D and not b.get("dead"): out.append(b)
	return out

## nearest live bot on this floor, and how many within 6 m
static func rate(bots: Array, p: Vector3) -> Vector2:
	var nb := 999.0; var n := 0
	for b in bots:
		var d: Vector3 = (b as Node3D).global_position - p
		if absf(d.y) > 3.0: continue
		d.y = 0
		nb = minf(nb, d.length())
		if d.length() < 6.0: n += 1
	return Vector2(nb, n)

func _on_respawn(at: Vector3) -> void:
	var lost := _lost; _lost = false
	var pl: CharacterBody3D = Game.player
	if pl == null: return
	pl.remove_meta("fix343_spot")     # (tests read where this put him: story152's knockout check)
	var st = Game.story
	if st != null and st.active and st.index >= 0 and st.index < st.zones.size() and st.zones[st.index].get("kind", "") == "setpiece": return
	var bots := _live_bots()
	var roomy: bool = F999.on() and Game.cam != null and ((st != null and st.active) or (lost and F999.at_cp(at)))      # f999: also room for the camera
	if bots.is_empty() and not roomy: return
	var cur := rate(bots, at)
	if cur.x >= NEAR and not roomy: return
	var ss := pl.get_world_3d().direct_space_state
	var fq := PhysicsRayQueryParameters3D.create(at + Vector3(0, 1.2, 0), at + Vector3(0, -1.5, 0)); fq.collision_mask = 1
	var fh := ss.intersect_ray(fq)
	if fh.is_empty(): return
	var fat: Vector3 = fh.position
	var best := at; var best_score := _score(cur, 0.0)
	var best_r := cur
	var spots: Array = []
	for r in RINGS:
		for k in DIRS:
			var a: float = k * TAU / DIRS
			var p: Vector3 = at + Vector3(sin(a) * r, 0, cos(a) * r)
			var q := _stand(ss, fat, p)
			if q == Vector3.INF: continue
			var rr := rate(bots, q)
			var sc := _score(rr, r)
			spots.append([q, rr, sc])
			if sc > best_score: best_score = sc; best = q; best_r = rr
	if best == at or best_r.x < cur.x + GAIN or cur.x >= NEAR:
		if not roomy: return
		best = at; best_r = cur
	if roomy: best = F999.pick(ss, spots, best if best != at else fat, best_r, cur)
	if best == at or best == fat: return
	best_r = rate(bots, best)
	if OS.get_cmdline_user_args().has("--fix343-spot-log"):
		print("[fix343-spot] respawn at %s: nearest bot %.1f m (%d within 6) -> spot %s %.1f m (%d within 6)" % [at.snapped(Vector3(0.1, 0.1, 0.1)), cur.x, int(cur.y), best.snapped(Vector3(0.1, 0.1, 0.1)), best_r.x, int(best_r.y)])
	pl.global_position = best; pl.velocity = Vector3.ZERO
	pl.set_meta("fix343_spot", best)
	if pl.has_method("reset_physics_interpolation"): pl.reset_physics_interpolation()
	var cam = Game.cam
	if cam != null and cam.has_method("snap"): cam.snap(pl)

static func _score(r: Vector2, moved: float) -> float:
	return minf(r.x, 12.0) - 0.4 * r.y - 0.2 * moved

## the floor point to stand on near p (INF if p is no good): level floor at the checkpoint's height, a clear walk, headroom, floor all round
func _stand(ss: PhysicsDirectSpaceState3D, at: Vector3, p: Vector3) -> Vector3:
	var h := _floor(ss, p, at.y)
	if h == Vector3.INF: return Vector3.INF
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.9, 0), h + Vector3(0, 0.9, 0)); q.collision_mask = 1
	if not ss.intersect_ray(q).is_empty(): return Vector3.INF
	var up := PhysicsRayQueryParameters3D.create(h + Vector3(0, 0.1, 0), h + Vector3(0, 2.2, 0)); up.collision_mask = 1
	if not ss.intersect_ray(up).is_empty(): return Vector3.INF
	for o in [Vector3(0.8, 0, 0), Vector3(-0.8, 0, 0), Vector3(0, 0, 0.8), Vector3(0, 0, -0.8)]:
		if _floor(ss, h + o, at.y) == Vector3.INF: return Vector3.INF
	return h + Vector3(0, 0.05, 0)

func _floor(ss: PhysicsDirectSpaceState3D, p: Vector3, y: float) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, y + 1.2, p.z), Vector3(p.x, y - 1.5, p.z)); q.collision_mask = 1
	var h := ss.intersect_ray(q)
	if h.is_empty() or absf(h.position.y - y) > 0.3 or h.normal.y < 0.92: return Vector3.INF
	return h.position
