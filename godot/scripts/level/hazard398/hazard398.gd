extends RefCounted
## hazard398 (`--no-hazard398` = off): level 1's hazards warn clearly and hurt Vesk consistently.
##
## Measured first (`--hazard398-probe`, report /mnt/project-files/manager/hazard398/report.md): every hazard that can
## hurt Vesk set off with him standing at steps across its drawn danger ring, its blasts checked for walls in between,
## and every trigger path timed; `--hazard398-log` attributes every hit Vesk takes from the world in real play.
##   RINGS   each hazard marks its danger area on the floor, but the hurt radius was picked per piece: a volt barrel's
##           3.4 m ring hurt only inside 2.8 m, a hanging crate's 1.9 m drop ring only inside 1.2 m, the Crane Yard's
##           falling crate (1.6 m ring) right up to the painted edge, the pylon junction's 2.9 m ring inside 2.55 m.
##   TELLS   the shot fuse is 0.9 s, but a barrel set off by a neighbour's blast burned 0.22 s and the pylon junction
##           tripped by a blast or a bulldozing Chief 0.25 s: no time to see the ring, let alone leave it.
##   WALLS   a barrel / junction blast hurt through a wall, a cover barricade or a container in between.
##   SCENES  a fuse already burning when a cutscene starts blasts during it.
## So, for Vesk only (bots keep their own rules, so hazard kills don't change):
##   rings   hurt when his centre is clearly inside the drawn ring (GRACE 0.35 m in from its edge, about his own half-width),
##           but never less far than before (difficulty flat, review: the boss arena's crate slip and magnet crates had hurt out
##           to 1.6 / 1.3 m and the inside rule shrank them to 1.25 / 1.05, so boss hazard hits fell). Never past the ring edge.
##   tells   when Vesk is in or near a ring, a fuse shorter than SHORT (0.4 s: the 0.22 s chain, the 0.25 s junction shock) is
##           raised to MIN_TELL (0.6 s); a 0.5 s bot-burst fuse stays as it was; far away, chains stay quick.
##   walls   a blast is stopped by world collision between its centre and his chest (the hazard's own bodies don't count).
##   scenes  no hazard hurts him while a cutscene runs.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-hazard398")
const GRACE := 0.35
const MIN_TELL := 0.6
const SHORT := 0.4          # only fuses under this are raised (review: keep the 0.5 s bot-burst fuse as it was)
const NEAR := 1.5            # "near a ring": within this of its edge when the fuse starts
static var log_on := OS.get_cmdline_user_args().has("--hazard398-log")
static var stats := { tells_raised = 0, wall_saved = 0, scene_saved = 0, hits = 0 }
static var _scene := false
static var _hooked := false

static func _hook() -> void:
	if _hooked: return
	_hooked = true
	Game.cutscene_started.connect(func(_id): _scene = true)
	Game.cutscene_finished.connect(func(_id): _scene = false)

## the hurt radius for a drawn danger ring (`old`: what the piece used before)
static func r(drawn: float, old: float) -> float:
	return clampf(maxf(drawn - GRACE, old), 0.0, drawn) if ON else old

## a fuse / overload time: at least MIN_TELL when Vesk is in or near the ring (h: the hazard, drawn: its ring radius)
static func tell(h: Node3D, t: float, drawn: float) -> float:
	if log_on or ON:
		h.set_meta("h398_t0", Engine.get_physics_frames())
		h.set_meta("h398_t", t)
	if not ON or t >= SHORT: return t
	var pl: Node3D = Game.player
	if pl == null: return t
	var c := h.global_position
	if Vector2(pl.global_position.x - c.x, pl.global_position.z - c.z).length() > drawn + NEAR or absf(pl.global_position.y - c.y) > 3.0: return t
	stats.tells_raised += 1
	h.set_meta("h398_t", MIN_TELL)
	return MIN_TELL

## does a blast at `c` from hazard `h` (drawn ring `drawn`, old hurt radius `old`) hurt Vesk?
static func hit(h: Node3D, c: Vector3, drawn: float, old: float, dy_max := 2.0, los := true) -> bool:
	_hook()
	var p: Node3D = Game.player
	if p == null: return false
	var chest := p.global_position + Vector3(0, 0.8, 0)
	var dh := Vector2(chest.x - c.x, chest.z - c.z).length()
	var inside := dh < r(drawn, old) and absf(chest.y - c.y) < dy_max
	if not inside: return false
	if ON:
		if _scene:
			stats.scene_saved += 1; return false
		if los and _blocked(h, c, chest):
			stats.wall_saved += 1; return false
	stats.hits += 1
	return true

static func _blocked(h: Node3D, a: Vector3, b: Vector3) -> bool:
	var w := h.get_world_3d()
	if w == null: return false
	var ex: Array[RID] = []
	for bd in (h.get("bodies") if h.get("bodies") is Array else []):
		if is_instance_valid(bd): ex.append((bd as CollisionObject3D).get_rid())
	var q := PhysicsRayQueryParameters3D.create(a, b, 1, ex)
	var hit := w.direct_space_state.intersect_ray(q)
	if hit.is_empty(): return false
	var col: Object = hit.collider
	if col is CharacterBody3D: return false
	var ow = (col as Node).get_meta("owner") if col is Node and (col as Node).has_meta("owner") else null
	if ow is Node3D and (ow as Node3D).is_in_group("hazard") and not ("seen_shots" in ow): return false   # a barrel or a jib post doesn't shield; a barricade does
	return true
