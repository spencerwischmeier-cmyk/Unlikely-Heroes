extends RefCounted
## left492 (H292): two things crowd488 and small490 left. `--no-left492` turns both off.
##  - The docks loiterers in react71 dressing (health487 issue 8, clip231 "mesh:React71" at (60, 0, 24)): a life43
##    frog stands in the post of a react71 swing lamp. Two things kept crowd488 from it:
##    (1) it watched only the citizens in clip231's list, made once at 8 s, and life43 builds a spot's people only
##        when Vesk comes near, so they were never looked at. crowd488 now also watches every cit_ made later.
##    (2) its prop pass measured a react prop from its item `home`, which for the swinging kinds (lamp, bell,
##        banner) is the pivot 2.2-2.4 m up at the end of the arm, and skipped any prop whose home was more than
##        1.2 m above the feet, so the post was never looked at. Now a swing item is taken as its whole prop (post,
##        arm and lamp: the pivot's parent), and a citizen is tested against each of its drawn meshes over the
##        citizen's own height (knee to head), so a lamp hanging over a head doesn't count but the post does. The
##        prop moves as one (its pivot `home` with it).
##  - Life-pass starts in step (small490 covered only the panic crowd's _play): see hold() below.

static var ON := not OS.get_cmdline_user_args().has("--no-left492")
const BODY_R := 0.2

## the node that is the whole prop of a react44 item: a swing's pivot sits in its post's root
static func prop_root(it: Dictionary) -> Node3D:
	var nd: Node3D = it.node
	if String(it.get("kind", "")) == "swing" and String(nd.name) == "Swing" and nd.get_parent() is Node3D: return nd.get_parent()
	return nd

## the drawn boxes of a prop, one per mesh
static func boxes(root: Node3D) -> Array:
	var out: Array = []
	for m in root.find_children("*", "VisualInstance3D", true, false) + [root]:
		if m is VisualInstance3D and (m as VisualInstance3D).is_visible_in_tree():
			out.append((m as VisualInstance3D).global_transform * (m as VisualInstance3D).get_aabb())
	return out

## a citizen standing at p (height h) is inside one of the boxes: within BODY_R of it across, and it spans his knee
## to head
static func hits(bx: Array, p: Vector3, h: float) -> bool:
	for b in bx:
		var ab: AABB = b
		if ab.end.y < p.y + 0.3 or ab.position.y > p.y + h: continue
		var dx := maxf(maxf(ab.position.x - p.x, 0.0), p.x - ab.end.x)
		var dz := maxf(maxf(ab.position.z - p.z, 0.0), p.z - ab.end.z)
		if dx * dx + dz * dz < BODY_R * BODY_R: return true
	return false

# ---------------------------------------------------------------- life-pass starts in step
## small490's ripple for the panic crowd, twinned for the life passes (life/life.gd _clip, life48 _clip, life77
## _start): the first person to start a canned clip does so at once, anyone starting the same clip within WINDOW s
## after waits DELAY s more. The last-start times are small490's own, so a cheer that runs through the panic crowd
## and the life citizens together ripples as one. The delays come from this file's own generator (seed 492), never
## the global RNG that blob262 pins. A held start is dropped if the pass moved the person on to another clip.
const S490 := preload("res://scripts/level/small490/small490.gd")
static var _rng: RandomNumberGenerator = null
static var _held: Array = []      # [AnimationPlayer instance id, clip, blend, seconds left, the pass's person dict]

## call where a pass would ap.play(c, blend), once it.clip = c: true when the start is held back (tick() starts it)
static func hold(it: Dictionary, ap: AnimationPlayer, c: String, blend: float) -> bool:
	if not ON or ap == null or not (c in S490.STAGGER):
		it.erase("l492"); _log(ap, c, "now"); return false
	var now := S490._now()
	var last := float(S490._last.get(c, -99.0))
	S490._last[c] = now
	if now - last > S490.WINDOW:
		it.erase("l492"); _log(ap, c, "now"); return false
	if _rng == null:
		_rng = RandomNumberGenerator.new(); _rng.seed = 492
	it.l492 = c
	_held.append([ap.get_instance_id(), c, blend, _rng.randf_range(S490.DELAY.x, S490.DELAY.y), it])
	return true

## from the Left492Tick node, every frame
static func tick(dt: float) -> void:
	if _held.is_empty(): return
	var keep: Array = []
	for h in _held:
		h[3] = float(h[3]) - dt
		if float(h[3]) > 0.0: keep.append(h); continue
		var it: Dictionary = h[4]
		var c := String(h[1])
		if String(it.get("l492", "")) != c: continue
		it.erase("l492")
		if String(it.get("clip", "")) != c: continue          # moved on to another clip meanwhile
		var ap = instance_from_id(int(h[0]))
		if ap == null or not is_instance_valid(ap) or not (ap as AnimationPlayer).has_animation(c): continue
		_log(ap, c, "held"); (ap as AnimationPlayer).play(c, float(h[2])); preload("res://scripts/level/repeat271/repeat271.gd").phase(ap, c)
	_held = keep

## (`--left492-log`) one line per life-pass canned clip start, as it plays, for left492_starts.py
static var LOG := OS.get_cmdline_user_args().has("--left492-log")
static func _log(ap, c: String, how: String) -> void:
	if not LOG or ap == null or not (c in S490.STAGGER): return
	var o = (ap as Node).get_parent()
	while o != null and not (o is Node3D): o = o.get_parent()
	var p: Vector3 = (o as Node3D).global_position if o != null else Vector3.ZERO
	print("[left492] start\t%d\t%s\t%.1f\t%.1f\t%s" % [Engine.get_physics_frames(), c, p.x, p.z, how])
