extends Node
## cam467 (H267, `--no-cam467` = off; PC / web like cam444, not the phone): in the Crane Bot arena the boom passes the tall
## scaffold stacks and the back-wall poster boards, the way cam444's boom_ex passes low deck pieces at the mast and gate.
## Measured with body414's 55 arena drop cases (`--body414-dropcases --body414-dropcases-short
## --body414-dropcases-rect=-23,-115,23,-79`, boss --et-god): after a deck drop the boom stopped on
##  - TOWER  the 1.6 m square, 8-9 m scaffold stacks by the back corners ((13, -110), its twin (-13, -110), (16.8, -109.6)):
##           one box collider each, drawn as two MultiMeshes (posts + panels). Their panels were cam220 lens-cover units;
##           the four 9 m posts were not (cam220 skips instances over 8 m), so a lens inside one would have kept the posts.
##           Each tower's remaining instances become one more unit (cam187's persistent list, as cam444 does).
##  - PILE   the 1.6 m outbound pallet pile by the back wall (S30Outbound, a cam220 unit): the drop off its west end held
##           the lens 0.5 m behind him for 1.6 s once the boards were passed. Kept after 3 paired headless runs: edge 24
##           (1.6 s) in every run without it, 0.02 s at most with it; 55-case total 3.23 s mean with, 5.52 s without
##           (`--cam467-nopile`, dev).
##  - BOARD  the raised OVERTIME / EMPLOYEE poster boards on the back wall (body414 made them cam293 sign units, lettering
##           included), which left the lens 0.7-1.4 m behind Vesk's back for ~1.5-1.9 s after the two low back-wall steps.
## These colliders are left out of the boom's casts while Vesk is in the arena rect with the boss there; a piece the lens
## then sits in or behind is a lens-cover unit, so cam187 hides it. Floors, walls, the gate arch, containers and the boss
## stay in the cast. Colliders, physics, bots, damage: untouched (no difficulty change).
const Device := preload("res://scripts/device.gd")
const C444 := preload("res://scripts/level/cam444/cam444.gd")
const RECT := Rect2(-23, -115, 46, 36)
## beta pass 66: the fight floor itself (L.islands.arena, z -154 .. -120, grown 2 m). Here a tower is 7.5 m+ (the gate
## arch's 6 m posts stay in the cast) and STACK is a ~2.4 m square, ~1.6 m tall pallet stack on the floor (four of them,
## cam220 units): with a stack between the pivot and the lens, the boom fell to 0.1-0.3 m behind Vesk's head during the
## rivet spray tell (frames 347-355), the picture went to the floor and the stack, and Vesk left the frame.
const FLOOR := Rect2(-24, -156, 48, 38)
static var PILE: bool = not OS.get_cmdline_user_args().has("--cam467-nopile")
static var STACKS: bool = not OS.get_cmdline_user_args().has("--cam467-nostacks")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-cam467") and not Device.phone()
static var BOARDS: bool = not OS.get_cmdline_user_args().has("--cam467-noboards")
static var inst: Node = null
var bodies: Array = []             # [rid, AABB, kind]
var units: Array = []
var _rids: Array[RID] = []
var _t := 0.0
var _tries := 0
var _bx: Array[RID] = []
var _bx_src: Array[RID] = []
var _bx_f := -99
var log_on := OS.get_cmdline_user_args().has("--cam467-units")

func _ready() -> void:
	inst = self

func _exit_tree() -> void:
	if inst == self: inst = null

func _process(dt: float) -> void:
	if not bodies.is_empty() and _tries > 0: set_process(false); return
	_t -= dt
	if _t > 0.0: return
	_t = 2.0
	_tries += 1
	_find()
	if _tries > 30: set_process(false)

func _find() -> void:
	var L: Node = get_parent()
	var c187: Node = L.get_node_or_null("Cam187")
	if c187 == null: return
	bodies.clear(); _rids.clear()
	var towers := {}
	for b in L.find_children("*", "StaticBody3D", true, false):
		var sb := b as StaticBody3D
		if not (sb.collision_layer & 1) or not sb.is_inside_tree(): continue
		for ab in C444._shape_boxes(sb):
			var a: AABB = ab
			var c := a.get_center()
			var gate := RECT.has_point(Vector2(c.x, c.z))
			if not gate and not FLOOR.has_point(Vector2(c.x, c.z)): continue
			var foot := maxf(a.size.x, a.size.z)
			var kind := ""
			if foot <= 2.0 and a.size.y >= (6.0 if gate else 7.5): kind = "tower"
			elif not gate and STACKS and minf(a.size.x, a.size.z) >= 1.8 and foot <= 3.0 and a.position.y <= 0.2 and a.size.y >= 1.2 and a.size.y <= 2.0: kind = "stack"
			elif PILE and String(sb.name) == "S30Outbound": kind = "pile"          # the outbound pallet pile by the back wall (a cam220 unit)
			elif BOARDS and minf(a.size.x, a.size.z) <= 0.3 and foot <= 4.0 and a.position.y >= 0.5 and a.size.y <= 3.0: kind = "board"
			if kind == "": continue
			bodies.append([sb.get_rid(), a, kind])
			_rids.append(sb.get_rid())
			if kind == "tower": towers[sb.get_parent()] = a
	if bodies.is_empty(): return
	# the towers' instances no unit lists yet (the 9 m posts): one unit per tower
	var listed := {}
	for u in c187.get("_units"):
		for e in u.get("mm", []): listed["%d:%d" % [(e.n as Object).get_instance_id(), e.i]] = true
	var aw: Array = c187.get("awnings")
	for host in towers:
		var u := { ms = [], mm = [], lb = [], box = towers[host], c = (towers[host] as AABB).get_center(), name = "c467:tower", key = hash("c467:%d" % (host as Object).get_instance_id()) }
		for m in (host as Node).get_children():
			if not (m is MultiMeshInstance3D): continue
			var mmi := m as MultiMeshInstance3D
			var mm := mmi.multimesh
			if mm == null or mm.mesh == null: continue
			for i in mm.instance_count:
				if listed.has("%d:%d" % [mmi.get_instance_id(), i]): continue
				var xf: Transform3D = mm.get_instance_transform(i)
				u.mm.append({ n = mmi, i = i, xf = xf, g = mmi.global_transform * xf })
		if not (u.mm as Array).is_empty():
			units.append(u); aw.append(u)
	if log_on: print("[cam467] boom passes %d bodies (%s), tower units %d" % [bodies.size(), ", ".join(bodies.map(func(e): return "%s %s" % [e[2], (e[1] as AABB).get_center().snapped(Vector3.ONE * 0.1)])), units.size()])

## camera_rig._boom_polish, one line after cam444's: in the arena with the boss there, these colliders are left out of
## the boom casts (what Vesk stands on stays in)
static func boom_ex(ex: Array[RID]) -> Array[RID]:
	if not ON or inst == null or inst._rids.is_empty(): return ex
	var pl: Node3D = Game.player
	if pl == null: return ex
	var p := pl.global_position
	var q := Vector2(p.x, p.z)
	if not (RECT.has_point(q) or FLOOR.has_point(q)) or inst.get_tree().get_first_node_in_group(&"boss") == null: return ex
	var f := Engine.get_process_frames()
	if f - inst._bx_f < 6 and inst._bx_src == ex: return inst._bx
	inst._bx_f = f; inst._bx_src = ex
	inst._bx = ex.duplicate()
	for e in inst.bodies:
		var a: AABB = e[1]
		if p.y >= a.end.y - 0.35 and a.grow(0.3).has_point(Vector3(p.x, a.position.y + 0.1, p.z)): continue     # what he stands on
		inst._bx.append(e[0])
	return inst._bx
