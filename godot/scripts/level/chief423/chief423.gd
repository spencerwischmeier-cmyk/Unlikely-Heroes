extends Node
## chief423: the Crew Chief fight reads like a real mid-boss (`--no-chief423`; PC only).
## Readability and feel only: the Chief's health, damage, speed, attack rates, squad and waves are unchanged.
## From the fight logger (chief423_log.gd, `--chief423-log=<file>`) over bot, weak-bot and pad runs:
##   charge tell   the Bulldoze rev (0.9 s, red floor lane) began with the Chief off screen in 11 of 18 charges and had
##                 no off-screen warning: the rivet fan claims the HUD's amber "!" chevron (combat.claim_aim) but the
##                 rev never did. The chevron now shows for a revving Chief too (hook: one line in hud._winding_up).
##   win moment    the boss march (boss_chief) cut to the ordinary fight theme 0.03-0.11 s after the Chief fell in
##                 every run, then the clear sting and the area theme 1-10 s later: three music changes for one win.
##                 The march now carries on while the deck's last bots (the fleeing squad, a first-wave straggler)
##                 are still about and hands straight to the area theme when the fight ends, with the clear sting
##                 over it; the last-stand lift lets go at the Chief's fall (hooks: two lines in audio_director).
##   deck blocks  (fix-back) the Chief sat behind something from the lens 25-33% of the fight: the pylon's 0.3 m leg poles,
##                the upper deck slab (when the lens rises over it), the counterweight's rod and block, a generator/crate
##                stack. On the Chief's deck, while his fight is on, everything with a collider there except the floor, the
##                edge rails and what Vesk stands on is a camera unit: when it stands on the lens -> Chief or lens -> Vesk
##                line its drawing goes off the render layers (lens_hide, counted with cam187's) and comes back HOLD s
##                after the line is clear. Their meshes are left out of the static batches (the batcher's cam254 note).
##                Colliders and physics are untouched.
##                f669 (`--no-f669`): the generator is a little taller than its collider, so it was never hidden, and a panel of
##                the crate beside it went instead. The upper deck went without its striped edge and rivets (look47 draws
##                those in shared batches), which hung in the air as a ring: they go and come back with it now.
##   prompts      (fix-back) the hook ring's SWING prompt (hud, under the reticle) and the weapon's ready hint ("LET GO: VENT
##                LANCE", weapon_feel, 112 px under the reticle) drew on top of each other on the pylon deck. While a
##                press-to-use prompt shows, the hint drops below the prompt's box: both stay up and both read (the prompt,
##                the thing to press now, keeps its place; one line in weapon_feel). Works on any deck, not only the Chief's.
##   (a first-wave hornet that outlives the Chief kept some fights going 9-24 s after "Look at them run!"; it stays in
##   view and fights on, so unstick's Dodger call-out for hidden last bots never had a case: left as it is, and the
##   march now says the fight isn't over)

static var ON := not OS.get_cmdline_user_args().has("--no-chief423")
static var F669 := not OS.get_cmdline_user_args().has("--no-f669")
## f854 (`--no-f854`): what still hid Vesk or the Chief. A hazard piece that cam92 happened to be hiding as he landed was left off
## the list for the whole fight (the counterweight's jib post), and nothing was cleared in the second he drops in.
static var F854 := not OS.get_cmdline_user_args().has("--no-f854")
static var inst: Node = null
const Device := preload("res://scripts/device.gd")

const LH := preload("res://scripts/level/cam146/lens_hide.gd")
const F760 := preload("res://scripts/level/f760/f760.gd")
const O1016 := preload("res://scripts/level/o1016/o1016.gd")      # o1016: _late_units a few ms a frame
const HOLD_MAX := 40.0
const HOLD := 0.6
const MAX_HID := 8       # the march holds at most this long after the Chief falls

var down_t := -1.0
var t := 0.0
var units := {}              # collider RID -> { ms: Array, box: AABB, name }
var hid := {}                # collider RID -> hold left
var fight := false
var _in_t := 0.0             # f854: how long he has been dropping in
var deck := AABB()
var stats := {"hides": 0, "units": 0}
var log_on := OS.get_cmdline_user_args().has("--chief423-units")

static func usable() -> bool:
	return ON and not Device.phone()

func _ready() -> void:
	inst = self
	Game.boss_defeated.connect(_on_defeated)
	Game.boss_started.connect(func(n): if n == "CREW CHIEF": down_t = -1.0; _begin())
	_tag.call_deferred()

func _exit_tree() -> void:
	if inst == self: inst = null
	if log_on:
		print("[chief423] deck units %d, hides %d" % [stats.units, stats.hides])
		for rid in units:      # f760: a unit whose own mesh was merged into a batch can't be hidden
			var gone: int = units[rid].ms.filter(func(m): return not is_instance_valid(m) or m.mesh == null or not m.visible).size()
			if gone > 0: print("[chief423] unit %s: %d of %d meshes merged away or gone" % [units[rid].name, gone, units[rid].ms.size()])

## the Chief's deck: its pieces with colliders become units; their meshes stay out of the static batches
func _tag() -> void:
	var L: Node = get_parent()
	var root: Node = L.find_child("MastPylon", true, false) if L else null
	if log_on: print("[chief423] tag: level %s root %s" % [L.name if L else "-", root])
	if root == null: return
	var floor_body: StaticBody3D = null
	var top_y := -INF
	var boxes: Array = []       # [body, rid, AABB]
	for b in root.find_children("*", "StaticBody3D", true, false):
		for bx in _boxes(b as StaticBody3D):
			if bx.size.x > 9.0 and bx.size.z > 9.0 and bx.size.y < 1.0: deck = bx; floor_body = b
	if log_on: print("[chief423] tag: deck %s" % [str(deck)])
	if floor_body == null: return
	deck = AABB(deck.position - Vector3(0.5, 0.5, 0.5), Vector3(deck.size.x + 1.0, 14.0, deck.size.z + 1.0))
	var meshes := L.find_children("*", "MeshInstance3D", true, false).filter(func(m): return (m as MeshInstance3D).mesh != null and deck.intersects((m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb()))
	for b in L.find_children("*", "StaticBody3D", true, false):
		var sb := b as StaticBody3D
		if sb == floor_body or not (sb.collision_layer & 1): continue
		var pn := String(sb.get_parent().name)
		var rail := pn.begins_with("Spread_") or pn.contains("Guards") or pn.contains("LiftGate")
		for bx in _boxes(sb):
			if not deck.has_point((bx as AABB).get_center()) or (bx as AABB).size.x > 9.0: continue
			if rail and (bx as AABB).get_center().y < deck.position.y + 5.0: continue     # the Chief's deck's edge rails: low, kept (the upper deck's count)
			var ms: Array = []
			var g: AABB = (bx as AABB).grow(0.35)
			for m in meshes:
				var mb: AABB = (m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb()
				var of := _body_of(m) if F669 else null       # f669: a prop's own drawing goes with its own body
				if of != null and of != sb: continue
				if g.encloses(mb) or (of == sb and g.has_point(mb.get_center())): ms.append(m)
			var mm: Array = _struts(L, bx as AABB)
			if not mm.is_empty(): ms.clear()      # a strut pole: only its own instance (a rail piece beside it stays)
			if ms.is_empty() and mm.is_empty() and F760.ON: ms = _beside(L, sb, bx)
			if ms.is_empty() and mm.is_empty(): continue
			for m in ms: if not (m as Object).has_meta("cam254"): (m as Object).set_meta("cam254", true)     # the batcher leaves it out
			units[sb.get_rid()] = units.get(sb.get_rid(), {"ms": [], "mm": [], "box": bx, "name": "%s<%s" % [sb.name, pn]})
			units[sb.get_rid()].ms.append_array(ms)
			units[sb.get_rid()].mm.append_array(mm)
			units[sb.get_rid()].box = (units[sb.get_rid()].box as AABB).merge(bx)
	stats.units = units.size()
	if log_on:
		for rid in units: print("[chief423] unit %s box %s meshes %d struts %d" % [units[rid].name, str((units[rid].box as AABB).size.snapped(Vector3.ONE * 0.1)), units[rid].ms.size(), units[rid].mm.size()])

## f760: the drawing of a prop whose body stands beside its mesh under one small node, and that is a little bigger than its
## body (the generator). _late_units finds it too, but in real play the batcher has merged the mesh away by the time the Chief
## lands, so there was nothing left to hide.
func _beside(L: Node, sb: StaticBody3D, bx: AABB) -> Array:
	var top := sb.get_parent()
	if top == null or top == L or top.get_child_count() > 6: return []
	return top.find_children("*", "MeshInstance3D", true, false).filter(func(m: MeshInstance3D) -> bool:
		if m.mesh == null: return false
		var mb: AABB = m.global_transform * m.get_aabb()
		return bx.grow(0.5).has_point(mb.get_center()) and mb.size.length() < bx.size.length() * 1.6 + 0.6)

## the solid body a mesh hangs under, if any
static func _body_of(m: Node) -> StaticBody3D:
	var p := m.get_parent()
	while p != null and not (p is StaticBody3D): p = p.get_parent()
	return p as StaticBody3D

## f669: a deck's striped edge and its rivets (look47.fascia) and painted rim (bounds395) -> [{n, i, xf}]
func _trim(L: Node, bx: AABB) -> Array:
	var out: Array = []
	var near := AABB(bx.position - Vector3(0.15, 0.05, 0.15), bx.size + Vector3(0.3, 0.1, 0.3))
	for n in L.find_children("L47_*", "MultiMeshInstance3D", true, false) + L.find_children("L52_rim*", "MultiMeshInstance3D", true, false):
		var xs: Array = n.get_meta("xf669", n.get_meta("xforms", []))
		if xs.size() != (n as MultiMeshInstance3D).multimesh.instance_count: continue
		for i in xs.size():
			var g: Transform3D = (n as MultiMeshInstance3D).global_transform * (xs[i] as Transform3D)
			if near.has_point(g.origin) and g.basis.get_scale().length() < 3.5: out.append({"n": n, "i": i, "xf": xs[i]})
	return out

## the mast's struts are one MultiMesh per material (mast_build.flush; "xforms" meta): the instances that make up this
## collider's pole (origin inside its box, as long as it) -> [{n, i, xf}]
func _struts(L: Node, bx: AABB) -> Array:
	var out: Array = []
	if bx.size.y < 3.0: return out
	for n in L.find_children("MastStruts*", "MultiMeshInstance3D", true, false):
		var mmi := n as MultiMeshInstance3D
		var xs: Array = mmi.get_meta("xforms", [])
		for i in xs.size():
			var g: Transform3D = mmi.global_transform * (xs[i] as Transform3D)
			if bx.grow(0.2).has_point(g.origin) and absf(g.basis.y.length() - bx.size.y) < 0.6: out.append({"n": mmi, "i": i, "xf": xs[i]})
	return out

## the Chief's fight is on: what was built after the level (the pylon hazards, their cover pieces) joins as units too;
## their drawing is looked for under the body's own top node (never the whole level)
func _late_units() -> void:
	var L: Node = get_parent()
	if L == null or deck.size == Vector3.ZERO: return
	var found := {}
	if O1016.ON:
		found = await O1016.chief_finds(self, L)
		if found.is_empty(): return       # (the level was left meanwhile)
	else: for rid in units:          # (here, not in _tag: bounds395 paints its rims a few seconds after the build)
		var bx: AABB = units[rid].box
		if not F669 or bx.size.x < 5.0 or bx.size.z < 5.0: continue
		units[rid].trim = _trim(L, bx)
		if log_on: print("[chief423] unit %s edge pieces %d" % [units[rid].name, units[rid].trim.size()])
	var o := O1016.Turn.new(self)
	for b in found.bodies if O1016.ON else get_tree().root.find_children("*", "StaticBody3D", true, false):
		if O1016.ON and o.over() and not await o.next(): return
		if not is_instance_valid(b): continue
		var sb := b as StaticBody3D
		var hc: Node = sb.get_parent()
		# the counterweight's dropped block: its solid body is off (layer 0) until the drop, and its looks ride the
		# hanging crate node, so they're nowhere near the body at the fight's start. Tag them by name.
		if hc != null and "solid_body" in hc and hc.get("solid_body") == sb and hc.get("crate") is Node3D and not units.has(sb.get_rid()):
			var cm: Array = []
			for m in (hc.get("crate") as Node3D).find_children("*", "MeshInstance3D", true, false):
				if (m as MeshInstance3D).mesh != null: cm.append(m)
			if not cm.is_empty() and deck.grow(2.0).has_point(sb.global_position):
				units[sb.get_rid()] = {"ms": cm, "mm": [], "box": AABB(sb.global_position - Vector3(0.7, 0.6, 0.7), Vector3(1.4, 1.2, 1.4)), "name": "%s<%s" % [sb.name, hc.name]}
				if log_on: print("[chief423] late unit %s (dropped block) meshes %d" % [units[sb.get_rid()].name, cm.size()])
			continue
		if units.has(sb.get_rid()) or not (sb.collision_layer & 1) or not sb.is_inside_tree(): continue
		var top: Node = sb.get_parent()
		if top == null or top == L or String(top.name) in ["MastPylon", "Level", "Main"] or String(top.name).begins_with("Spread_") or String(top.name).contains("Guards") or String(top.name).contains("LiftGate"): continue
		for bx in _boxes(sb):
			if not deck.has_point((bx as AABB).get_center()) or (bx as AABB).size.x > 9.0: continue
			var ms: Array = []
			for m in top.find_children("*", "MeshInstance3D", true, false):
				var mi := m as MeshInstance3D
				if mi.mesh == null or (not mi.is_visible_in_tree() and not F854): continue      # f854: cam92 may be hiding it right now (it's by the lens): it still belongs on the list
				var mb: AABB = mi.global_transform * mi.get_aabb()
				# (a hazard's block: its stencil, lifting eye and trim stick out past the collider a little)
				if (bx as AABB).grow(0.35).encloses(mb) or ((bx as AABB).grow(0.5).has_point(mb.get_center()) and mb.size.length() < (bx as AABB).size.length() * 1.6 + 0.6): ms.append(mi)
			if ms.is_empty(): continue
			if units.has(sb.get_rid()): units[sb.get_rid()].ms.append_array(ms); continue
			units[sb.get_rid()] = {"ms": ms, "mm": [], "box": bx, "name": "%s<%s" % [sb.name, top.name]}
			if log_on: print("[chief423] late unit %s box %s meshes %d" % [units[sb.get_rid()].name, str((bx as AABB).size.snapped(Vector3.ONE * 0.1)), ms.size()])
	stats.units = units.size()

func _unit_show(rid: RID, on: bool) -> void:
	for m in units[rid].ms:
		if not is_instance_valid(m): continue
		if on: LH.show(m)
		else: LH.hide(m)
	for e in units[rid].mm + units[rid].get("trim", []):
		if not is_instance_valid(e.n): continue
		var xf: Transform3D = e.xf
		(e.n as MultiMeshInstance3D).multimesh.set_instance_transform(int(e.i), xf if on else Transform3D(Basis().scaled(Vector3(0.0001, 0.0001, 0.0001)), xf.origin))

static func _boxes(sb: StaticBody3D) -> Array:
	var out: Array = []
	for ow in sb.get_shape_owners():
		var so = sb.shape_owner_get_owner(ow)
		if not (so is Node3D): continue
		for i in sb.shape_owner_get_shape_count(ow):
			var sh = sb.shape_owner_get_shape(ow, i)
			if sh is BoxShape3D:
				var sz: Vector3 = (sh as BoxShape3D).size
				var xf: Transform3D = (so as Node3D).global_transform
				out.append(xf * AABB(-sz * 0.5, sz))
	return out

## is this collider one of the deck units, hidden right now (the logger: a hidden unit no longer blocks the view)
static func hidden(rid: RID) -> bool:
	return inst != null and is_instance_valid(inst) and (inst as Node).hid.has(rid)

func _process(dt: float) -> void:
	t += dt

## his fight is on: list what was built after the level, and start clearing the view
func _begin() -> void:
	if F854 and fight: return        # (already on since he began to drop in)
	fight = true
	_late_units()

func _physics_process(dt: float) -> void:
	if units.is_empty(): return
	if F854 and not fight and down_t < 0.0:
		_in_t = _in_t + dt if _chief_alive() else 0.0
		if _in_t > 0.1: _begin()     # (not in the frame that builds him)
	if fight and (down_t >= 0.0 or not _chief_alive()): fight = false
	if true:
		var step := dt
		var hit_now := {}
		if fight: hit_now = _blockers()
		for rid in hit_now:
			if hid.has(rid): hid[rid] = HOLD; continue
			if hid.size() >= MAX_HID: continue
			_unit_show(rid, false)
			hid[rid] = HOLD; stats.hides += 1
		for rid in hid.keys():
			if hit_now.has(rid): continue
			hid[rid] = float(hid[rid]) - step
			if hid[rid] <= 0.0 or not fight:
				_unit_show(rid, true)
				hid.erase(rid)

func _chief_alive() -> bool:
	for b in get_tree().get_nodes_in_group("bots"):
		if b.get("lane") != null and b.get("kit") != null and b.get("dead") != true: return true
	return false

## the deck units on the lens -> Chief and lens -> Vesk lines (never what Vesk stands on)
func _blockers() -> Dictionary:
	var out := {}
	var cam := get_viewport().get_camera_3d()
	var pl = Game.player
	if cam == null or pl == null or not is_instance_valid(pl): return out
	var lens := cam.global_position
	if not deck.grow(12.0).has_point(lens): return out
	var targets: Array = [(pl as Node3D).global_position + Vector3(0, 1.0, 0)]
	var ex: Array[RID] = [(pl as CollisionObject3D).get_rid()]
	for b in get_tree().get_nodes_in_group("bots"):
		if b.get("lane") != null and b.get("kit") != null and b.get("dead") != true:
			targets.append(b.center()); ex.append((b as CollisionObject3D).get_rid())
	var space := get_viewport().world_3d.direct_space_state
	var pp: Vector3 = (pl as Node3D).global_position
	for tg in targets:
		var q := PhysicsRayQueryParameters3D.create(lens, tg); q.collision_mask = 1
		q.exclude = ex.duplicate()
		for k in 8 if F760.ON else 4:
			var h := space.intersect_ray(q)
			if h.is_empty(): break
			var rid: RID = h.rid
			if not units.has(rid) and F760.open_fence(h.collider):     # f760: the lens is out past the edge fence, looking back in through it
				var e2 := q.exclude; e2.append(rid); q.exclude = e2; continue
			if not units.has(rid): break        # something else stands there first: not ours to clear
			var bx: AABB = units[rid].box
			var under := pp.y >= bx.end.y - 0.35 and bx.grow(0.3).has_point(Vector3(pp.x, bx.position.y + 0.1, pp.z))
			if not under: out[rid] = true
			var e := q.exclude; e.append(rid); q.exclude = e
	# beta 61 fix-back: the boom no longer stops at the thin legs (boom_ex), so a leg the lens sits in or right by
	# is hidden too
	for rid in units:
		if not (units[rid].mm as Array).is_empty() and (units[rid].box as AABB).grow(0.7).has_point(lens): out[rid] = true
	return out

## beta 61 fix-back (camera_rig, one line after cam92's exclude list): during the Chief's fight the boom casts pass
## through the deck's thin legs and braces (MastStruts multimesh pieces, which cam92 can't hide, so it treated them as
## walls and pulled the lens in tight beside Vesk: the Chief and his charge lane fell outside the frame). They are
## hidden instead while they are on the lens -> Vesk / Chief lines or at the lens.
var _bx: Array[RID] = []
var _bx_base := -1
var _bx_src: Array[RID] = []
static var BOOM_ON := not OS.get_cmdline_user_args().has("--no-chief423-boom")
static func boom_ex(ex: Array[RID]) -> Array[RID]:
	var me = inst
	if me == null or not me.fight or not BOOM_ON: return ex
	if me._bx_base != ex.size() or me._bx_src != ex:
		me._bx_src = ex; me._bx_base = ex.size()
		me._bx = ex.duplicate()
		for rid in me.units:
			if not (me.units[rid].mm as Array).is_empty(): me._bx.append(rid)
	return me._bx

func _on_defeated(n: String) -> void:
	if n != "CREW CHIEF": return
	if down_t < 0.0: down_t = t
	var d = Snd.director
	if d != null and "boss_last" in d: d.boss_last = false     # the last-stand lift lets go at the fall

static func _since_down() -> float:
	if inst == null or not is_instance_valid(inst) or float(inst.down_t) < 0.0: return INF
	return float(inst.t) - float(inst.down_t)

## weapon_feel: where the weapon's ready hint goes (y under the reticle centre c, viewport px): below the hud's
## press-to-use prompt box while one shows, else where it was
static func hint_y(base: float, c: Vector2) -> float:
	if not usable(): return base
	var hud = Game.hud
	if hud == null or not is_instance_valid(hud) or float(hud.get("prompt_a")) < 0.05: return base
	var pr = hud.get("prompt")
	if pr == null or not is_instance_valid(pr): return base
	var bottom: float = ((pr as Control).get_global_transform_with_canvas() * Vector2(320.0, 56.0)).y - c.y
	return maxf(base, bottom + 24.0)

## hud._winding_up: the Chief revving for a charge (its red lane is down) warns like any other wind-up
static func winding(b: Node) -> bool:
	if b == null or not ON: return false
	if (inst == null or not is_instance_valid(inst)) and b.get("x495") == null: return false     # (chief496: phones have x495 but not this node)
	return b.get("brain") == "rev" and b.get("lane") != null and b.get("dead") != true

## audio_director: keep the Chief's march playing while the fight it led is still going (the deck's last bots)
static func hold_march() -> bool:
	var d = Snd.director
	if d == null or not bool(d.get("combat")) or inst == null or not is_instance_valid(inst): return false
	if float(inst.down_t) < 0.0: inst.down_t = inst.t     # (asked at the fall itself, before _on_defeated ran)
	return _since_down() < HOLD_MAX
