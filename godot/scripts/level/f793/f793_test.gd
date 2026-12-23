extends Node
## f793: `--f793-test` (headless, with --no-title --no-bots --no-cutscenes --fixed-fps 60): Work Crew bots sent from fixed
## starts to fixed goals in Container Row, each with something solid on the straight line, half of them from behind a
## fresh row of the crew's own barricades. How many arrive (within 1 m) in 12 s, and how fast? Same cases every run, so
## compare with a `--no-f793` run.

const Bot := preload("res://scripts/enemy_crew_roller.gd")
const Barricade := preload("res://scripts/crew_barricade.gd")
const CASES := 48
const AT_ONCE := 8
const LIMIT := 12.0

var rng := RandomNumberGenerator.new()
var zone: Rect2
var y := 0.0
var cases: Array = []
var live: Array = []
var done: Array = []
var t := 0.0
var ready_ := false

func _physics_process(dt: float) -> void:
	t += dt
	if t < 12.0 or Game.player == null: return
	if not ready_: ready_ = true; _make(); return
	for r in live.duplicate():
		var b: CharacterBody3D = r.bot
		r.t += dt
		var d := Vector2(b.global_position.x - r.goal.x, b.global_position.z - r.goal.z).length()
		if d < 1.0 or r.t > LIMIT:
			r.ok = d < 1.0; r.off = d
			print("[f793-test] case %d %s %s -> %s: %s %.1f s, %.1f m off at %s" % [r.i, r.kind, r.start, r.goal, "there" if r.ok else "NOT THERE", r.t, d, b.global_position.snapped(Vector3(0.1, 0.1, 0.1))])
			done.append(r); live.erase(r); b.queue_free()
			for w in r.walls: w.queue_free()
	while live.size() < AT_ONCE and not cases.is_empty(): _go(cases.pop_front())
	if live.is_empty() and cases.is_empty():
		for k in ["prop", "barricade"]:
			var of := done.filter(func(r): return r.kind == k)
			var ok := of.filter(func(r): return r.ok)
			var secs := 0.0
			for r in of: secs += r.t
			print("[f793-test] %s: %d of %d arrived, %.1f s on average (12 s for the ones that didn't)" % [k, ok.size(), of.size(), secs / maxi(of.size(), 1)])
		get_tree().quit()

func _make() -> void:
	if not _any(): zone.position.y -= zone.size.y     # (the island's rect is kept from its near edge)
	print("[f793-test] zone %s y %.1f" % [zone, y])
	rng.seed = 793
	var tries := 0
	while cases.size() < CASES and tries < 20000:
		tries += 1
		var kind := "prop" if cases.size() % 2 == 0 else "barricade"
		var a := _spot()
		var dir := Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU)
		var g := a + dir * rng.randf_range(4.0, 9.0)
		if not zone.grow(-1.0).has_point(Vector2(g.x, g.z)) or not _open(a) or not _open(g): continue
		if kind == "prop" and not _blocked(a, g): continue
		if kind == "barricade" and _blocked(a, a + dir * 3.2): continue
		if cases.any(func(c): return (c.start as Vector3).distance_to(a) < 1.0): continue
		cases.append({ i = cases.size(), kind = kind, start = a.snapped(Vector3(0.1, 0.1, 0.1)), goal = g.snapped(Vector3(0.1, 0.1, 0.1)), dir = dir, walls = [], t = 0.0 })

func _any() -> bool:
	for i in 200: if _open(_spot()): return true
	return false

func _spot() -> Vector3:
	return Vector3(rng.randf_range(zone.position.x + 1.0, zone.end.x - 1.0), y, rng.randf_range(zone.position.y + 1.0, zone.end.y - 1.0))

func _open(p: Vector3) -> bool:
	var s := SphereShape3D.new(); s.radius = 0.75
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = s; q.collision_mask = 1; q.transform = Transform3D(Basis(), p + Vector3(0, 0.85, 0))
	var sp := get_viewport().get_world_3d().direct_space_state
	if not sp.intersect_shape(q, 1).is_empty(): return false
	var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 1, 0), p - Vector3(0, 0.4, 0), 1))
	return not h.is_empty() and absf((h.position as Vector3).y - y) < 0.2

func _blocked(a: Vector3, g: Vector3) -> bool:
	return not get_viewport().get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a + Vector3(0, 0.6, 0), g + Vector3(0, 0.6, 0), 1)).is_empty()

func _go(c: Dictionary) -> void:
	var main: Node = Game.player.get_parent()
	if c.kind == "barricade":
		var side := Vector3(c.dir.z, 0, -c.dir.x)
		for i in 3:
			var w: StaticBody3D = Barricade.new()
			main.add_child(w); w.rise = 1.0
			w.global_position = c.start + c.dir * 1.4 + side * (i - 1.0) * (Barricade.W + 0.15); w.rotation.y = atan2(c.dir.x, c.dir.z)
			c.walls.append(w)
	var b: CharacterBody3D = Bot.new()
	b.combat = Game.player.combat if "combat" in Game.player else get_tree().root.find_child("Combat", true, false); b.player = Game.player; b.zone = zone
	main.add_child(b); b.global_position = c.start + Vector3(0, 0.1, 0)
	b.goal = c.goal; b.has_goal = true; b.face_dir = c.dir
	c.bot = b; live.append(c)
