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
const S498 := preload("res://scripts/level/spike498/spike498.gd")

const Mod := preload("res://scripts/level/anim349/anim349_mod.gd")
const NEAR := 30.0
var rr_i := 0
var rlist: Array = []      # the same records as mods, for the one-a-frame order check
var lay_dt := 0.0
## at most CAP people smoothed at once (the nearest)
const CAP := 16
var near_r := NEAR
var on_n := 0
const FADE := 0.3
var layers := {}             # a pose layer (life107 / crowd123 modifier)'s instance id -> its influence (soak495: ids, a freed node's key can match a new node)
static var off: bool = OS.get_cmdline_user_args().has("--no-anim349")

var mods := {}               # AnimationPlayer's instance id -> { mod, sk, root }
static var _info := {}       # Animation instance id -> fastest bone turn rad/s
var scan_t := 0.0
var stats := { people = 0, snaps = 0 }

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	process_priority = 130          # after life107 (100) and crowd123 (120) have switched their pose layers
	get_tree().node_added.connect(_on_added)   # new people are picked up as they join, no tree-wide search
	_scan.call_deferred()                      # once, for the people built before us

var pending: Array = []        # [AnimationPlayer, tries]
func _on_added(n: Node) -> void:
	if n is AnimationPlayer: pending.append([n, 0])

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
	if preload("res://scripts/level/reload410/reload410.gd").new_level("anim349", Game.level): _binfo.clear(); _info.clear()   # reload410: keyed by the old level's clips (freed with it)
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
## `--anim349-cost`: every 600 frames prints this node's and the smoothers' script time per frame (and the worst scan)
var c_fr := 0
var c_us := 0
var c_scan := 0
var c_scan_n := 0
var c_scan_max := 0
func _process(dt: float) -> void:
	if not Mod.cost: _tick(dt); return
	var t0 := Time.get_ticks_usec()
	_tick(dt)
	c_us += Time.get_ticks_usec() - t0
	c_fr += 1
	if c_fr >= 600:
		var on := 0
		for r in mods.values(): if is_instance_valid(r.mod) and (r.mod as SkeletonModifier3D).active: on += 1
		print("[anim349-cost] frames %d  node %.3f ms/f  smoothers %.3f ms/f  scan avg %.2f ms max %.2f ms  people %d on %d" % [c_fr, c_us / 1000.0 / c_fr, Mod.cost_us / 1000.0 / c_fr, c_scan / 1000.0 / maxi(c_scan_n, 1), c_scan_max / 1000.0, mods.size(), on])
		c_fr = 0; c_us = 0; Mod.cost_us = 0; c_scan = 0; c_scan_n = 0; c_scan_max = 0

func _tick(dt: float) -> void:
	if Mod.debug:
		dbg_t -= dt
		if dbg_t <= 0.0:
			dbg_t = 10.0
			var ks: Array = Mod.by.keys(); ks.sort_custom(func(a, b): return Mod.by[a] > Mod.by[b])
			print("[anim349] top triggers ", ks.slice(0, 12).map(func(k): return "%s=%d" % [k, Mod.by[k]]))
	if not pending.is_empty():
		var s0 := Time.get_ticks_usec()
		var keep: Array = []
		for e in pending:
			if preload("res://scripts/level/press561/press561.gd").ON and preload("res://scripts/level/press561/press561.gd").due(s0): keep.append(e); continue      # press561: the rest next frame
			if not is_instance_valid(e[0]): continue     # (before the typed assign: a freed one stops the scan)
			var ap: AnimationPlayer = e[0]
			if not ap.is_inside_tree() or mods.has(ap.get_instance_id()): continue
			if S498.ON and not _measured(ap, s0): keep.append(e); continue      # spike498: its clips are measured first
			if not _add(ap) and int(e[1]) < 30: e[1] = int(e[1]) + 1; keep.append(e)   # its rig may join a frame later
		pending = keep
		var su := Time.get_ticks_usec() - s0
		c_scan += su; c_scan_n += 1; c_scan_max = maxi(c_scan_max, su)
	# keep ours last: one skeleton a frame (layers that join later are caught at once by _layer_added)
	if not rlist.is_empty():
		rr_i = (rr_i + 1) % rlist.size()
		var r: Dictionary = rlist[rr_i]
		if is_instance_valid(r.mod): _order(r)
		else:
			for id in r.ids: layers.erase(id)
			mods.erase(r.key)
			rlist.remove_at(rr_i)
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var cp := cam.global_position
	var fr := Engine.get_process_frames()
	var nr2 := near_r * near_r
	var i := fr % 3
	var nl := rlist.size()
	while i < nl:                               # each person looked at every third frame
		var r: Dictionary = rlist[i]
		i += 3
		if not is_instance_valid(r.mod) or not is_instance_valid(r.ap): continue   # dropped by the order check above
		var mod: SkeletonModifier3D = r.mod
		var ap: AnimationPlayer = r.ap
		var root: Node3D = r.root
		var on: bool = ap.active and root.visible and root.is_inside_tree() and cp.distance_squared_to(root.global_position) < nr2 and root.is_visible_in_tree()
		if mod.active != on: mod.active = on
		if on: on_n += 1
	# at most CAP people smoothed at once: in a crowd the reach shrinks to the nearest ones, and grows back after
	if fr % 3 == 0:                            # on_n now covers everyone once
		if on_n > CAP: near_r = maxf(12.0, near_r - 0.5)
		elif on_n < CAP - 2: near_r = minf(NEAR, near_r + 0.25)
		on_n = 0
	# pose layers of the people being smoothed: the owner's on / off, faded (every third frame; a layer switched on
	# starts at no influence anyway). Far people's layers are left as they are: they fade in when the person comes near
	lay_dt += dt
	if fr % 3 != 1: return
	var k := lay_dt / FADE
	lay_dt = 0.0
	for r in rlist:
		if not is_instance_valid(r.mod) or not (r.mod as SkeletonModifier3D).active: continue
		for m in r.lay:
			if not is_instance_valid(m): continue
			var mm := m as SkeletonModifier3D
			var want := mm.active          # what the owner left it at this frame (they write it only when it differs)
			# fade in only: an owner writes `active` when it differs, and flipping it back every frame resets the pose the
			# skeleton keeps, so a layer switched off goes at once and the smoother (last on the skeleton) eases that drop
			var id := mm.get_instance_id()
			var was: float = layers.get(id, 1.0)
			var inf: float = move_toward(was, 1.0, k) if want else 0.0
			if inf != was or mm.influence != inf and want: mm.influence = inf
			layers[id] = inf

func _scan() -> void:
	for ap in get_tree().root.find_children("*", "AnimationPlayer", true, false):
		if not mods.has(ap.get_instance_id()): _add(ap)

## gives a person's skeleton its smoother; false when it has no rig (yet)
## spike498: true once every clip of this person is measured (kept in _binfo, so _add reads them); stops when this frame's
## slice is spent
func _measured(ap: AnimationPlayer, t0: int) -> bool:
	if Game.player and Game.player.is_ancestor_of(ap): return true
	var root: Node = ap.get_node_or_null(ap.root_node)
	if root == null: root = ap.get_parent()
	if not (root is Node3D): return true
	var sk: Skeleton3D = null
	for c in root.find_children("*", "Skeleton3D", true, false): sk = c; break
	if sk == null: return true
	for c in ap.get_animation_list():
		if Time.get_ticks_usec() - t0 > S498.SLICE_US: return false
		bone_vmax(ap.get_animation(c), sk)
	return true

func _add(ap: AnimationPlayer) -> bool:
		var vesk: Node = Game.player
		if vesk and vesk.is_ancestor_of(ap): return true
		var root: Node = ap.get_node_or_null(ap.root_node)
		if root == null: root = ap.get_parent()
		if not (root is Node3D): return false
		var sk: Skeleton3D = null
		for c in root.find_children("*", "Skeleton3D", true, false): sk = c; break
		if sk == null: return false
		var m := Mod.new(); m.name = "Anim349"; m.ap = ap; m.active = false;
		for c in ap.get_animation_list(): m.info[c] = bone_vmax(ap.get_animation(c), sk)
		sk.add_child(m)
		var rec := { mod = m, sk = sk, root = root, lay = [], ids = [], ap = ap, key = ap.get_instance_id() }
		mods[rec.key] = rec
		sk.child_entered_tree.connect(_layer_added)      # a layer added later starts at no influence and fades in
		_order(rec)
		rlist.append(rec)
		stats.people += 1
		return true

func _layer_added(c: Node) -> void:
	if c is SkeletonModifier3D and not (c.get_script() == Mod) and not c.has_meta("own_fade") and not layers.has(c.get_instance_id()):
		layers[c.get_instance_id()] = 0.0; (c as SkeletonModifier3D).influence = 0.0
		var sk := c.get_parent()
		for r in mods.values(): if r.sk == sk: _order.call_deferred(r)

## ours last on the skeleton (it sees the clips and every pose layer); the others are pose layers to fade
func _order(r: Dictionary) -> void:
	if not is_instance_valid(r.sk) or not is_instance_valid(r.mod): return     # (called deferred: the person may be gone)
	var sk: Skeleton3D = r.sk
	var lay: Array = []; var ids: Array = []
	for c in sk.get_children():
		if c is SkeletonModifier3D and c != r.mod and not c.has_meta("own_fade"):
			var id := c.get_instance_id()
			lay.append(c); ids.append(id)
			if not layers.has(id): layers[id] = 1.0 if (c as SkeletonModifier3D).active else 0.0
	for id in r.ids: if not is_instance_id_valid(id): layers.erase(id)     # soak495: a layer freed while its person stays
	r.lay = lay; r.ids = ids
	if (r.mod as Node).get_index() != sk.get_child_count() - 1: sk.move_child(r.mod, -1)
