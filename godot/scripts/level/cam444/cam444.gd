extends Node
## cam444 (`--no-cam444` = off; PC / web like cam187, the phone build is not touched): the fight camera at the Relay Pylon
## (Crew Chief) and the Crane Yard Gate, from beta pass 62 (mast: a crate filling the lower-left third, one frame of sky
## only; gate: a hazard post, a striped boom bar, a board at the right edge).
## Measured with cam444_log.gd (`--cam444-log=<tsv>`, tools/cam444_sum.py): a 8x5 ray grid through a 16:9 picture
## (the headless window is square: the logger makes it 16:9) against the real triangles of every drawn mesh near the
## lens, sampled after the rig is posed. A frame is blocked when a quarter of it is scenery nearer than 3 m.
##  - LAG        cam187 (the lens-cover director) ran at process priority 135, but pc127 poses the rig every drawn frame at
##               1000 and jitter263 blends it at 1500: cam187 judged the last frame's lens, so a new cover always showed
##               for a frame, more on a fast swing. It now runs after the rig (LATE).
##  - NOT UNITS  pieces no hide system knew: the mast's leg poles (merged into the static batches; now left out of them),
##               the hazards' own pieces built after the level (counterweight crate and rod, the yard magnet's post), gate
##               boards and rails cam220 skipped. In the two fight areas every drawn piece of 0.4-14 m in no unit yet
##               becomes one (cam187's persistent list), relisted every 3 s during a fight so late pieces join.
##  - SKY        looking up at a flyer the lens swung down and back and stopped on the deck's knee-high pieces (rails,
##               generator, junction box, crate tops) or the floor within 0.3-1.2 m, so it sat at Vesk's chest looking past
##               him at the sky, or right against a crate face. During these fights, pitched up: the boom passes solid
##               pieces lower than his chest + LOW_UP, thin rails/guards and leg poles (they're lens-cover units, so
##               they hide while the lens is in or behind them), and the pivot rises for the boom the rig ASKED for
##               (cam220's lift followed the boom it GOT, so a short boom kept itself short), no higher than keeps his
##               chest MARGIN deg inside the bottom of the picture, with the lens kept LENS_UP over his feet (cam220's
##               boom cap and cam285's pivot floor use it meanwhile). Aim, pitch and the crosshair are unchanged.
## Colliders, physics, bots and damage are untouched: no difficulty change. `--cam444-units` prints what it adds.
const Device := preload("res://scripts/device.gd")
const LH := preload("res://scripts/level/cam146/lens_hide.gd")
const AREAS := ["mast_pylon", "yard_gate"]
const LATE := 1600                 # after pc127 (1000) and jitter263's Smooth (1500)
const MARGIN := 6.0                # degrees: Vesk's chest stays this far inside the bottom of the picture
const CHEST := 1.0
const LENS_UP := 0.7               # lens over his feet, looking up in a fight (cam220's LENS_MIN is 0.9)
static var ON: bool = not OS.get_cmdline_user_args().has("--no-cam444") and not Device.phone()
static var inst: Node = null
var _signs: Array = []             # units whose board carries Label3D lettering: it hides and shows with the board
var _lb_hid := {}
var units: Array = []              # handed to cam187 through its persistent list (awnings): { ms, box, name }
var _known := {}                   # mesh instance id -> true (ours or someone's unit)
var _rects: Array = []
var _rt := 0.0
var _fight := false
var _ft := 0.0
var log_on := OS.get_cmdline_user_args().has("--cam444-units")
var _lift := 0.0
var _want := 4.3                    # the boom the rig asked for last (boom_ex), for the lift
var _lift_f := -9
var _low: Array = []               # [rid, AABB] solid pieces in the fight areas (boxes), for boom_ex
var _bx: Array[RID] = []
var _bx_src: Array[RID] = []
var _bx_t := 0
var stats := {"units": 0, "tagged": 0, "lift_caps": 0}

func _ready() -> void:
	inst = self
	process_priority = LATE + 1          # after cam187 has hidden / shown this frame's units
	_setup.call_deferred()

func _exit_tree() -> void:
	if inst == self: inst = null
	if log_on: print("[cam444] units %d, batch-exempt %d, lift caps %d" % [stats.units, stats.tagged, stats.lift_caps])

func _setup() -> void:
	var L: Node = get_parent()
	var c187: Node = L.get_node_or_null("Cam187") if L else null
	if c187: c187.process_priority = LATE           # LAG: judge the lens as it is drawn this frame
	var isl = L.get("islands") if L else null
	if isl is Dictionary:
		for k in AREAS:
			if (isl as Dictionary).has(k) and isl[k] is Rect2: _rects.append((isl[k] as Rect2).grow(6.0))
	# the mast's leg poles and back plate stay out of the static batches (the batcher waits >1 s; this runs at once)
	var mast: Node = L.find_child("MastPylon", true, false) if L else null
	if mast:
		for m in mast.find_children("*", "MeshInstance3D", true, false):
			var mi := m as MeshInstance3D
			if mi.mesh == null or mi.skin != null: continue
			var bx: AABB = mi.global_transform * mi.get_aabb()
			if bx.size.y >= 6.0 and minf(bx.size.x, bx.size.z) <= 1.2 and maxf(bx.size.x, bx.size.z) <= 4.5:
				mi.set_meta(&"cam254", true); stats.tagged += 1
	if log_on: print("[cam444] setup: cam187 %s, rects %d, mast pieces kept out of batches %d" % [c187 != null, _rects.size(), stats.tagged])

func _in(p: Vector3) -> bool:
	for r in _rects: if (r as Rect2).has_point(Vector2(p.x, p.z)): return true
	return false

func _process(dt: float) -> void:
	if _rects.is_empty(): return
	for u in _signs:
		var m0 = u.ms[0]
		if not is_instance_valid(m0): continue
		var off: bool = (m0 as VisualInstance3D).layers == 0
		for l in u.c444_lb:
			if not is_instance_valid(l): continue
			var id: int = (l as Object).get_instance_id()
			if off and not _lb_hid.has(id): LH.hide(l); _lb_hid[id] = true
			elif not off and _lb_hid.has(id): LH.show(l); _lb_hid.erase(id)
	_rt -= dt
	if _rt > 0.0: return
	_rt = 1.0
	var pl: Node3D = Game.player
	var was := _fight
	_fight = pl != null and _in(pl.global_position) and _bots_near(pl.global_position)
	if _fight and not was: _ft = 0.0
	if O868.ON and not _pre and pl != null and _in(pl.global_position): _pre = true; if not _fight: _scan()      # o868: with short steps the look takes about a second, so it is done once as Vesk walks in, before the fight
	if _fight:
		_ft += 1.0
		if _ft <= 1.0 or int(_ft) % 3 == 0: _scan()      # the fight's start, then every 3 s (late pieces: hazards, cover)

func _bots_near(p: Vector3) -> bool:
	for b in get_tree().get_nodes_in_group("bots"):
		if is_instance_valid(b) and b.get("dead") != true and (b as Node3D).global_position.distance_to(p) < 40.0: return true
	return false

## every drawn piece in the fight areas that is no unit yet becomes one
## scan588 (`--no-scan588` = the old way): this took 0.09 s in one frame on the cloud box, every 3 s of both fights. Now the
## search and the tests run a few ms a frame (the fight's first look 6 ms, later ones 2 ms) and the result goes in at once at the end.
const S504 := preload("res://scripts/level/spike504/spike504.gd")
const O868 := preload("res://scripts/level/o868/o868.gd")
static var S588: bool = not OS.get_cmdline_user_args().has("--no-scan588")
var _busy := false
var _again := false     # o868: the fight began while the look at walking in was still going
var _pre := false
var _s_t0 := 0
var _s_us := 0
func _due() -> bool:
	return S588 and Time.get_ticks_usec() - _s_t0 > _s_us
func _next() -> bool:
	if not await S504.F.frame(self): return false
	_s_t0 = Time.get_ticks_usec()
	return true

func _scan() -> void:
	if _busy: _again = true; return
	_busy = true
	_s_us = 6000 if _ft <= 1.0 else 2000
	if O868.ON: _s_us = O868.FIRST_US if _ft <= 1.0 else O868.SLICE_US
	var f0 := Engine.get_process_frames()
	await _look()
	if O868.LOG: print("[o868] cam444 look: %d frames, %d units, frame %d" % [Engine.get_process_frames() - f0, units.size(), f0])
	_busy = false
	if _again and O868.ON and is_inside_tree(): _again = false; _scan()

func _look() -> void:
	var L: Node = get_parent()
	var c187: Node = L.get_node_or_null("Cam187")
	if c187 == null: return
	for u in c187.get("_units"):
		for m in u.ms: if is_instance_valid(m): _known[(m as Object).get_instance_id()] = true
	var groups := {}
	var roots: Array = [L]
	for h in get_tree().get_nodes_in_group(&"hazard"): if h is Node3D and _in((h as Node3D).global_position): roots.append(h)
	for h in get_tree().get_nodes_in_group(&"barricade"): if h is Node3D and _in((h as Node3D).global_position): roots.append(h)     # the Work Crew's barricades: the boom already passes them (targets), so the lens sat inside them
	var got: Variant = null
	if S588:
		got = await S504.search(self, L, ["MeshInstance3D", "StaticBody3D"], false, _s_us)
		if got == null: return
		_s_t0 = Time.get_ticks_usec()
	for root in roots:
		if not is_instance_valid(root): continue
		for m in (got[0] if S588 and root == L else (root as Node).find_children("*", "MeshInstance3D", true, false)):
			if _due() and not await _next(): return
			if not is_instance_valid(m) or not m.is_inside_tree(): continue
			var mi := m as MeshInstance3D
			if _known.has(mi.get_instance_id()) or mi.mesh == null or mi.skin != null or not (mi.layers & 1) or not mi.is_visible_in_tree(): continue
			if mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY or mi.has_meta(&"cam187"): continue
			var bx: AABB = mi.global_transform * mi.get_aabb()
			var big := maxf(bx.size.x, maxf(bx.size.y, bx.size.z))
			if big < 0.4 or big > 14.0 or not _in(bx.get_center()) or _skip(L, mi): continue
			if bx.size.y < 0.25 and maxf(bx.size.x, bx.size.z) > 3.0: continue          # floor plates
			var par := mi.get_parent()
			var key: int = par.get_instance_id()
			if String(par.name).begins_with("Spread_") or par == L or par.get_child_count() > 40: key = mi.get_instance_id()
			if not groups.has(key): groups[key] = {"ms": [], "box": bx, "name": "c444:%s" % (par.name if key == par.get_instance_id() else mi.name)}
			if not groups[key].has("c444_lb"):
				groups[key]["c444_lb"] = []
				for c in par.get_children(): if c is Label3D: groups[key]["c444_lb"].append(c)        # a board's lettering goes with it
			groups[key].ms.append(mi)
			groups[key].box = (groups[key].box as AABB).merge(bx)
	var low: Array = []
	for root in roots:
		if not is_instance_valid(root): continue
		for b in (got[1] if S588 and root == L else (root as Node).find_children("*", "StaticBody3D", true, false)):
			if _due() and not await _next(): return
			if not is_instance_valid(b): continue
			var sb := b as StaticBody3D
			if not (sb.collision_layer & 1) or not sb.is_inside_tree(): continue
			for ab in _shape_boxes(sb):
				if not _in(ab.get_center()) or (ab.size.y < 0.3 and maxf(ab.size.x, ab.size.z) > 3.0): continue     # (floors stay)
				low.append([sb.get_rid(), ab])
	if S588:
		if not await _next() or not is_instance_valid(c187): return
	# from here on in one frame
	units = units.filter(func(u): return (u.ms as Array).any(func(m): return is_instance_valid(m)))      # (broken barricades are freed)
	_signs = _signs.filter(func(u): return units.has(u))
	var aw0: Array = c187.get("awnings")
	for i in range(aw0.size() - 1, -1, -1):
		if String(aw0[i].get("name", "")).begins_with("c444:") and not units.has(aw0[i]): aw0.remove_at(i)
	var added := 0
	for k in groups:
		var g: Dictionary = groups[k]
		if S588:
			g.ms = (g.ms as Array).filter(func(m): return is_instance_valid(m) and m.is_inside_tree())
			g.c444_lb = (g.c444_lb as Array).filter(func(l): return is_instance_valid(l))
			if g.ms.is_empty(): continue
		var gb: AABB = g.box
		var parts: Array = [g]
		if maxf(gb.size.x, gb.size.z) > 6.0:                                           # a group that spans the gate: one unit per piece
			parts = []
			for m in g.ms: parts.append({"ms": [m], "box": (m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb(), "name": "c444:" + String((m as Node).name), "c444_lb": []})
		for u in parts:
			var b: AABB = u.box
			if maxf(b.size.x, b.size.z) <= 0.5 and b.size.y >= 2.0: u.thin = true
			units.append(u)
			if not (u.c444_lb as Array).is_empty(): _signs.append(u)
			for m in u.ms: _known[(m as Object).get_instance_id()] = true
			added += 1
	if added > 0:
		var aw: Array = c187.get("awnings")
		for u in units: if not aw.has(u): aw.append(u)              # cam187 hands its persistent list to the director every 2 s
	# the boom may pass only pieces whose drawing can hide (a unit's box holds them): a railing merged into the static
	# batches can't, so the lens still stops in front of it
	var ub: Array = []
	for u in c187.get("_units"): ub.append(preload("res://scripts/level/perf193/perf193.gd").unit_box(u))
	for u in units: ub.append(preload("res://scripts/level/perf193/perf193.gd").unit_box(u))
	var keep: Array = []
	if S588: ub = ub.filter(_near)      # (every piece's centre is inside an area)
	for e in low:
		var c: Vector3 = (e[1] as AABB).get_center()
		for b in ub:
			if (b as AABB).size != Vector3.ZERO and (b as AABB).grow(0.3).has_point(c): keep.append(e); break
	_low = keep
	stats.units = units.size()
	if log_on and added > 0: print("[cam444] +%d units (total %d)" % [added, units.size()])

## does this unit box (0.3 m grown) reach into a fight area?
func _near(b: AABB) -> bool:
	if b.size == Vector3.ZERO: return false
	var g := b.grow(0.3)
	var q := Rect2(g.position.x, g.position.z, g.size.x, g.size.z)
	for r in _rects: if (r as Rect2).intersects(q, true): return true
	return false

## world boxes of a body's shapes (any shape type)
static func _shape_boxes(sb: StaticBody3D) -> Array:
	var out: Array = []
	for ow in sb.get_shape_owners():
		if sb.is_shape_owner_disabled(ow): continue
		var so = sb.shape_owner_get_owner(ow)
		if not (so is Node3D): continue
		for i in sb.shape_owner_get_shape_count(ow):
			var sh: Shape3D = sb.shape_owner_get_shape(ow, i)
			if sh == null: continue
			var dm := sh.get_debug_mesh()
			if dm == null: continue
			out.append((so as Node3D).global_transform * dm.get_aabb())
	return out

static func _skip(L: Node, n: Node) -> bool:
	var p: Node = n
	for i in 10:
		if p == null or p == L: return false
		if p.is_in_group(&"barricade"): return false
		if p is Skeleton3D or p is CharacterBody3D or p is Label3D or p is Decal: return true
		for g in [&"targets", &"bots", &"boss", &"npc", &"crowd", &"player", &"pickups"]: if p.is_in_group(g): return true
		var lw := String(p.name).to_lower()
		if lw.begins_with("staticbatches") or lw.begins_with("worldbeyond") or lw.begins_with("skyworld") or lw.contains("vesk") or lw.contains("dodger") or lw.begins_with("fx") or lw == "combat" or lw == "rails31": return true
		p = p.get_parent()
	return false

## SKY, the boom (camera_rig._boom_polish, one line after cam92's exclude list): looking up, the boom runs down and back
## from the pivot, and on these small decks it met the knee-high railing bars, the generator, the junction box and crate
## tops within 0.3-1.2 m, which put the lens at his chest looking past him at the sky (and, half the time, right against
## a crate face: the "crate filling the lower-left third"). While pitched up in these fights, solid pieces lower than
## his chest + LOW_UP are left out of the boom casts, as cam92 does for small scenery: the lens goes where the boom
## wants, and a piece it ends up in or behind is a lens-cover unit (cam187/cam220/cam444), so it's hidden while it's
## there. Floors, walls and anything taller stay in the cast.
const LOW_UP := 0.7
static func boom_ex(rig, ex: Array[RID], want: float) -> Array[RID]:
	if inst != null: inst._want = want
	if not _up() or rig.pitch_node.rotation.x < 0.15: return ex
	var me = inst
	var pl: Node3D = Game.player
	if pl == null or me._low.is_empty(): return ex
	var f := Engine.get_process_frames()
	if f - me._bx_t < 6 and me._bx_src == ex: return me._bx
	me._bx_t = f; me._bx_src = ex
	var feet := pl.global_position
	var top := feet.y + CHEST + LOW_UP
	me._bx = ex.duplicate()
	for e in me._low:
		var ab: AABB = e[1]
		var pole := maxf(ab.size.x, ab.size.z) <= 0.6 and ab.size.y >= 2.0          # a leg / post: thin, any height (it hides)
		var rail := minf(ab.size.x, ab.size.z) <= 0.3 and ab.end.y <= feet.y + 2.6                # a deck-edge rail / guard: thin, up to 2.6 m
		if (ab.end.y > top and not pole and not rail) or ab.end.y < feet.y + 0.2: continue
		if feet.y >= ab.end.y - 0.35 and ab.grow(0.3).has_point(Vector3(feet.x, ab.position.y + 0.1, feet.z)): continue     # what he stands on
		me._bx.append(e[0])
	return me._bx

## SKY (camera_rig, one line after the cam187/cam220 pivot lift is eased): looking up in one of these fights. The lift
## follows the boom it GETS (cam220.lift_to: sin(pitch) x boom), and the boom cast down-and-back from a low pivot meets
## the deck, so the boom shrank, the lift with it, and the lens ended 0.4-1.2 m from Vesk at his chest, looking past
## him at the sky. Here the lift aims at the boom the rig WANTS (4.3 - 2.4 x pitch): the pivot rises just enough for that
## lens to clear the deck by LENS_UP, and no higher than keeps his chest MARGIN deg inside the bottom of the picture.
## cam220's boom cap and cam285's pivot floor use LENS_UP instead of 0.9 m meanwhile (lens_min), so the two agree.
static func _up() -> bool:
	return ON and inst != null and (inst._fight or preload("res://scripts/level/cam495/cam495_stalls.gd").up())       # cam495: the Market Terrace fight too (the lift; not the pieces, those are cam495's own)

static func lens_min(d: float) -> float:
	return LENS_UP if _up() else d

static func lift(rig, lift: float, dt: float) -> float:
	if not _up(): return lift
	var pitch: float = rig.pitch_node.rotation.x
	if pitch < 0.15: return lift
	var s := sin(pitch)
	var c := cos(pitch)
	var want: float = maxf(inst._want, 2.6)
	var need := clampf(LENS_UP + want * s - 1.55, 0.0, 1.6)
	var k := tan(deg_to_rad(float(rig.camera.fov) * 0.5 - MARGIN))
	var cap := maxf(k * want / (c + k * s) - (1.55 - CHEST), 0.0)       # chest h under the pivot: down h c, ahead want - h s
	var tgt := minf(need, cap)
	if absf(tgt - lift) > 0.05: inst.stats.lift_caps += 1
	var now := Time.get_ticks_msec()
	inst._lift = lerpf(inst._lift if now - inst._lift_f < 150 else lift, tgt, 1.0 - exp(-8.0 * dt))     # its own ease (cam220's follows the short boom it got)
	inst._lift_f = now
	return inst._lift
