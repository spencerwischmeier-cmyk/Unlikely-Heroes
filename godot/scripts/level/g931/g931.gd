extends RefCounted
## g931 (`--no-g931` = as before; PC only): the Crane Bot falling apart, seen up close (cranebot.gd, chars/crane_polish.gd).
## 1. Toppling: he leaned about the middle of his tracks, so the low side went 0.4 m into the floor, his legs 0.65 m, and in phase 2 the
##    spinning jib up to 3 m. He now leans on his low edge, and the jib is held up by the floor.
## 2. The blow: only the cab and the magnet flew; tracks, legs and jib were gone from one frame to the next. They now drop and lie there
##    as long as the rest of the scrap.
## 3. The cab came to rest upside down, balanced on its exhaust pipes, and seemed to float. It rolls on to its side or its foot.
## 4. His thrown panels were blank gray and maroon slabs: the panel has no picture coordinates, so his painted textures gave it one dot
##    of color. They now wear his jib's yellow, red and dark steel, which need none.
## Looks only: same timing, throws and dice for everything that flew before.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g931") and preload("res://scripts/device.gd").tier() == "pc"
const TRACKS := 1.6      # his half width, down at the floor
const LEGS := 2.5        # with the legs out
const JIB_LOW := 0.35    # how far the jib reaches below its tip point, before its stretch
const JIB_FOOT := 0.72   # and its foot below the hinge, stretched as it is in phase 2
const NAMES := ["boom_yellow", "boom_red", "boom_yellow", "boom_dark"]

## his paint for thrown panels, from the coats of his jib; `old` when it can't be had
static var _paint: Array = []
static func paint(boss: Node3D, old: Array) -> Array:
	if not ON: return old
	if _paint.is_empty():
		var by := {}
		for m: MeshInstance3D in boss.boom.find_children("*", "MeshInstance3D", true, false):
			var s := m.mesh.surface_get_material(0) if m.mesh and m.mesh.get_surface_count() > 0 else null
			if s: by[s.resource_name] = s
		for k: String in NAMES:
			if not by.has(k): _paint.clear(); return old
			_paint.append(preload("res://scripts/level/metal507/metal507.gd").bit(by[k]))
	return _paint

## while he topples: before _pose, stand him on his low edge
static func lean(boss: Node3D) -> void:
	if ON: boss.position.y = (LEGS if boss.phase == 2 else TRACKS) * absf(sin(boss.rotation.z))

## after each _pose while he topples: the jib's tip and foot, and the magnet, stay above the floor
static func hold_jib(boss: Node3D) -> void:
	if not ON or boss.state != "dying": return
	var boom: Node3D = boss.boom
	var held := false
	if boss.phase == 2 and boom.global_position.y < JIB_FOOT: boom.global_position.y = JIB_FOOT; held = true
	for i in 2:
		var at := boom.global_position; var tip: Vector3 = boss.tip.global_position
		var need := JIB_LOW * boom.scale.y
		if tip.y >= need: break
		var far := maxf(1.0, at.distance_to(tip)); held = true
		boom.rotation.x -= asin(clampf((need - at.y) / far, -1.0, 1.0)) - asin(clampf((tip.y - at.y) / far, -1.0, 1.0))
	if boss.mag.y < 0.3: boss.mag.y = 0.3; boss.magnet.global_position = boss.mag; held = true
	if not held: return
	var top: Vector3 = boss.tip.global_position; var bot: Vector3 = boss.magnet.global_position + Vector3(0, 1.5 if boss.mag_model else 0.6, 0)
	boss.cable.global_position = (top + bot) * 0.5
	boss.cable.scale = Vector3(1, maxf(0.05, top.distance_to(bot)), 1)

## the blow: his tracks, legs and jib join the scrap `b`. Each rides in a node of its own, at scale 1, so the scrap's shrinking works.
static func wreck(boss: Node3D, b: Node3D) -> void:
	if not ON or b == null: return
	var list := [[boss.base_model, 3.0, 0.5]]
	for o: Node3D in boss.outriggers: if o.visible: list.append([o, 6.0, 5.0])
	list.append([boss.boom.get_node_or_null(^"crane_boom"), 5.0, 1.2])
	boss.base_model = null
	for e in list:
		var n := e[0] as Node3D
		if n == null or not is_instance_valid(n): continue
		var gt := n.global_transform
		var h := Node3D.new(); b.add_child(h)
		h.global_transform = Transform3D(gt.basis.orthonormalized(), gt.origin)
		n.get_parent().remove_child(n); h.add_child(n)
		n.global_transform = gt
		var out := gt.origin - boss.global_position; out.y = 0.0
		b.pieces.append({ node = h, vel = Vector3(0, e[1], 0) + out.normalized() * minf(out.length(), 1.0) * 3.0,
			spin = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * float(e[2]), life = b.LIFE * 1.1 * b.G908.longer(3.0), s0 = 1.0, part = true })

## g908's _tip: the cab must not come to rest on its roof. `up` is the way its roof points
static func roof_down(n: Node3D, i: int, up: Vector3) -> bool:
	return ON and i == 1 and up.y < 0.0 and n.has_meta(&"g931")
