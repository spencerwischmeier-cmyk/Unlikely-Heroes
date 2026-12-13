extends Node
## anim349: nobody but Vesk snaps, slides or T-poses (`--no-anim349` = off). Found with anim349_log.gd (`--anim349-log`):
## level 1's only skeletal characters are the citizens (the panic crowd, life43 / 48 / 70 / 102 ambient people, side job
## people, cutscene actors); bots, the Crane Bot, Dodger's drone and the Gizmart actor move by script.
##  - SNAPS  every citizen near the camera gets anim349_mod.gd as the last skeleton modifier: a one-frame bone jump that the
##           clips never make on their own is eased over 0.16 s (loop seams of carry / sneak / cower, phase and de-sync seeks,
##           no-blend plays).
##  - LAYERS life107 and crowd123's pose layers (lean, gaze, posture) are SkeletonModifier3Ds switched on and off by rank and
##           distance (only the nearest few get one): `active` flipping dropped or added a 20-60 degree spine / head turn in one
##           frame. Their owners still decide on / off; a layer switched on fades in over FADE s, one switched off is eased by
##           the smoother.
## Only clips and code already in the game; no model work. Cost: one modifier per person within NEAR of the camera that
## animates every frame (24 bones, a compare per bone); off past NEAR.

const Mod := preload("res://scripts/level/anim349/anim349_mod.gd")
const NEAR := 30.0
const FADE := 0.3
var layers := {}             # a pose layer (life107 / crowd123 modifier) -> its influence
static var off: bool = OS.get_cmdline_user_args().has("--no-anim349")

var mods := {}               # AnimationPlayer -> { mod, sk, root }
static var _info := {}       # Animation instance id -> fastest bone turn rad/s
var scan_t := 0.0
var stats := { people = 0, snaps = 0 }

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	process_priority = 130          # after life107 (100) and crowd123 (120) have switched their pose layers

## fastest any bone turns in a clip (rad/s at speed 1), from its rotation tracks at 60 Hz; the loop seam counts only
## when ... it doesn't: the seam is what we smooth, so it is left out (the last step before the end is not wrapped)
static func vmax(a: Animation) -> float:
	var id := a.get_instance_id()
	if _info.has(id): return _info[id]
	var best := 0.0
	var step := 1.0 / 60.0
	for tr in a.get_track_count():
		if a.track_get_type(tr) != Animation.TYPE_ROTATION_3D: continue
		var prev := a.rotation_track_interpolate(tr, 0.0)
		var tt := step
		while tt <= a.length:
			var q := a.rotation_track_interpolate(tr, tt)
			best = maxf(best, prev.angle_to(q) / step)
			prev = q; tt += step
	_info[id] = best
	return best

## per bone of `sk`: the fastest that bone turns in the clip (rad/s at 1x); bones the clip doesn't move get 0
static var _binfo := {}
static func bone_vmax(a: Animation, sk: Skeleton3D) -> PackedFloat32Array:
	var key := "%d:%d" % [a.get_instance_id(), sk.get_bone_count()]
	if _binfo.has(key): return _binfo[key]
	var out := PackedFloat32Array(); out.resize(sk.get_bone_count())
	var step := 1.0 / 60.0
	for tr in a.get_track_count():
		if a.track_get_type(tr) != Animation.TYPE_ROTATION_3D: continue
		var bi := sk.find_bone(String(a.track_get_path(tr).get_concatenated_subnames()))
		if bi < 0: continue
		var best := 0.0
		var prev := a.rotation_track_interpolate(tr, 0.0)
		var tt := step
		while tt <= a.length:
			var q := a.rotation_track_interpolate(tr, tt)
			best = maxf(best, prev.angle_to(q) / step)
			prev = q; tt += step
		out[bi] = maxf(out[bi], best)
	_binfo[key] = out
	return out

## the snap test both the smoother and the logger use: bone i turned `ang` since the last frame (`dt` s ago) while clips
## `a` / `b` played at `sp`: more than JUMP x the fastest either clip ever turns that bone in that time, plus room for the
## pose layers' own eased turns (SLACK_RATE rad/s) and SLACK rad: a snap is a jump whatever the frame rate, a turn is not
const JUMP := 1.6
const SLACK := 0.05
const SLACK_RATE := 2.5
## a jump is also a spike: SPIKE x faster than that bone turned the frame before (+SPIKE_ADD rad/s), so an eased turn that
## speeds up over a few frames (a pose layer swinging the hips round) is motion, not a snap
const SPIKE := 2.5
const SPIKE_ADD := 0.5
static func is_jump(a: float, lim: float, dt: float, prev_v: float) -> bool:
	return a > lim and a / maxf(dt, 0.004) > SPIKE * prev_v + SPIKE_ADD
static func jump_lim(va: PackedFloat32Array, vb: PackedFloat32Array, i: int, dt: float, sp: float) -> float:
	var v := 0.0
	if i < va.size(): v = va[i]
	if i < vb.size(): v = maxf(v, vb[i])
	return JUMP * v * dt * maxf(absf(sp), 1.0) + SLACK + SLACK_RATE * dt

var dbg_t := 10.0
func _process(dt: float) -> void:
	if Mod.debug:
		dbg_t -= dt
		if dbg_t <= 0.0:
			dbg_t = 10.0
			var ks: Array = Mod.by.keys(); ks.sort_custom(func(a, b): return Mod.by[a] > Mod.by[b])
			print("[anim349] top triggers ", ks.slice(0, 12).map(func(k): return "%s=%d" % [k, Mod.by[k]]))
	scan_t -= dt
	if scan_t <= 0.0: scan_t = 1.0; _scan()
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var cp := cam.global_position
	for ap in mods.keys():
		var r: Dictionary = mods[ap]
		if not is_instance_valid(ap) or not is_instance_valid(r.mod): mods.erase(ap); continue
		var root: Node3D = r.root
		var on: bool = root.is_inside_tree() and root.is_visible_in_tree() and ap.active and cp.distance_squared_to(root.global_position) < NEAR * NEAR
		if (r.mod as SkeletonModifier3D).active != on: (r.mod as SkeletonModifier3D).active = on
	# pose layers: the owner's on / off, faded
	var k := dt / FADE
	for m in layers.keys():
		if not is_instance_valid(m): layers.erase(m); continue
		var mm := m as SkeletonModifier3D
		var want := mm.active          # what the owner left it at this frame (they write it only when it differs)
		# fade in only: an owner writes `active` when it differs, and flipping it back every frame resets the pose the
		# skeleton keeps, so a layer switched off goes at once and the smoother (last on the skeleton) eases that drop
		var inf: float = move_toward(float(layers[m]), 1.0, k) if want else 0.0
		if inf != float(layers[m]) or mm.influence != inf and want: mm.influence = inf
		layers[m] = inf

func _scan() -> void:
	var vesk: Node = Game.player
	for ap in get_tree().root.find_children("*", "AnimationPlayer", true, false):
		if vesk and vesk.is_ancestor_of(ap): continue
		if mods.has(ap):
			_order(mods[ap])
			continue
		var root: Node = ap.get_node_or_null(ap.root_node)
		if root == null: root = ap.get_parent()
		if not (root is Node3D): continue
		var sk: Skeleton3D = null
		for c in root.find_children("*", "Skeleton3D", true, false): sk = c; break
		if sk == null: continue
		var m := Mod.new(); m.name = "Anim349"; m.ap = ap; m.active = false
		for c in ap.get_animation_list(): m.info[c] = bone_vmax(ap.get_animation(c), sk)
		sk.add_child(m)
		mods[ap] = { mod = m, sk = sk, root = root }
		sk.child_entered_tree.connect(_layer_added)      # a layer added later starts at no influence and fades in
		_order(mods[ap])
		stats.people += 1

func _layer_added(c: Node) -> void:
	if c is SkeletonModifier3D and not (c.get_script() == Mod) and not layers.has(c):
		layers[c] = 0.0; (c as SkeletonModifier3D).influence = 0.0
		var sk := c.get_parent()
		for r in mods.values(): if r.sk == sk: _order.call_deferred(r)

## ours last on the skeleton (it sees the clips and every pose layer); the others are pose layers to fade
func _order(r: Dictionary) -> void:
	var sk: Skeleton3D = r.sk
	if not is_instance_valid(sk) or not is_instance_valid(r.mod): return
	for c in sk.get_children():
		if c is SkeletonModifier3D and c != r.mod and not layers.has(c): layers[c] = 1.0 if (c as SkeletonModifier3D).active else 0.0
	if (r.mod as Node).get_index() != sk.get_child_count() - 1: sk.move_child(r.mod, -1)
