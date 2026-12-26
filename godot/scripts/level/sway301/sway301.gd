extends Node
const F1167 := preload("res://scripts/level/f1167/f1167.gd")      # f1167: a piece that is gone counts as null
## sway301 (H108, 2026-12-12): script-driven movers that passed through still scenery (found by sway300_probe's tour,
## `--sway300-fine=20` for a full cycle per spot). Each fix uses the mover's own motion or start position:
##   - Crane Yard ladle: Look52's steel gear halo (r 14.6, the backdrop behind the boss) was built in the ladle's own
##     plane, so the ring ran through the bowl at rest and the tipping handle swung 2 m through it. The halo steps back
##     behind the ladle (it is backdrop, not a sign); the ladle, its cable, pour and mould stay on their gantry.
##   - Plaza vent stack by the Pigeon Park hint sign: its spinning fan cap sat inside the sign board. The vent stack's
##     start position steps 0.5 m back from the board (the sign is not touched).
##   - Dock Plaza gear emblem on the arch: its little stand post was a child of the spinning gear, so it wheeled round
##     through the deck. The stand stays put; the gear still spins.
##   - A loose sprocket on a docks container top spun its teeth into the crate: it starts 0.8 m higher (still in reach
##     from the crate). The ladle's molten stream falls from under the tipped lip (0.35 m out, 0.35 m lower), clear of
##     the hanger post. The breakable crate on the arch top spawns 0.2 m forward of the emblem's teeth.
##   - Market stall keeper bots: their look-round turn (plaza_life.bob, +0.5 / -0.4 rad) swung them through the counter
##     and the shelf goods. The turn is kept but limited to 30% for the bots behind a counter.
## Positions change during the build, before the batcher merges anything. `--no-sway301` leaves it all out.
const HALO_R := 14.6        # arena_look52's steel halo (mid radius)
const HALO_BACK := 2.4      # m further back than built: clears the ladle bowl (r 2.0) + the ring's tube
const VENT_AT := Vector3(-12.0, 0, 45.4)
const VENT_STEP := Vector3(0, 0, 0.5)
const TURN_KEEP := 0.3
const EMBLEM_UP := 0.1      # m: the arch gear emblem's lowest teeth dipped 6 cm into the deck
const POUR_DOWN := 0.35     # m: the ladle's hanger post met the top of its own molten stream at full tip ...
const POUR_OUT := 0.35      # m: ... and the stream now falls from under the tipped lip (x + 2.35 m), not under the post
const ARCH_CRATE := Vector3(0, 5.0, 45.5)
const ARCH_CRATE_STEP := Vector3(0, 0, -0.2)

var L: Node
var keepers: Array = []     # [holder: Node3D, model: Node3D, base_yaw]
var log_on := OS.get_cmdline_user_args().has("--sway301-log")

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-sway301")

## build-time moves (called from the late area file)
static func build(L: Node3D) -> void:
	var lg := OS.get_cmdline_user_args().has("--sway301-log")
	for c in L.get_children():
		if c is Node3D:
			var p := (c as Node3D).position
			if Vector2(p.x - VENT_AT.x, p.z - VENT_AT.z).length() < 0.3 and c.find_child("fan", true, false):
				(c as Node3D).position += VENT_STEP
				if lg: print("[sway301] vent stack %s moved to %s" % [c.name, (c as Node3D).position])
	# the arch gear emblem's stand post (plaza.gd: bx(0, -1, 0) under the spinning frame) leaves the spinning frame
	for g in L.get_children():
		if g is Node3D and g.has_meta("plaza_anim"):
			for c in g.get_children():
				if c is MeshInstance3D and (c as Node3D).position.distance_to(Vector3(0, -1.0, 0)) < 0.01:
					var gp := (g as Node3D).transform * (c as Node3D).transform
					g.remove_child(c); L.add_child(c); (c as Node3D).transform = gp
					if lg: print("[sway301] gear emblem stand kept still at %s" % gp.origin)
			(g as Node3D).position.y += EMBLEM_UP   # its lowest teeth grazed the arch deck
	# the breakable crate on the arch top sat 0.1 m inside the emblem's turning teeth (crates spawn later, at a random yaw)
	var cs = L.get("crate_spots")
	if cs is Array:
		for i in cs.size():
			if cs[i] is Vector3 and (cs[i] as Vector3).distance_to(ARCH_CRATE) < 0.4:
				cs[i] = (cs[i] as Vector3) + ARCH_CRATE_STEP
				if lg: print("[sway301] arch crate spot -> %s" % cs[i])
	var n := new(); n.name = "Sway301"; L.add_child(n)

func _ready() -> void:
	L = get_parent()
	_halo.call_deferred()
	# stall keepers: a dock_bot model in a holder whose parent is a stall frame straight under the level (plaza.stall)
	for f in L.get_children():
		if not (f is Node3D) or f.get_script() != null: continue
		for h in f.get_children():
			if h is Node3D and h.get_child_count() == 1 and String(h.get_child(0).name).begins_with("dock_bot"):
				keepers.append([h, h.get_child(0), (h as Node3D).rotation.y])
	if log_on: print("[sway301] %d stall keepers" % keepers.size())
	if keepers.is_empty(): set_process(false)

var _frames := 0
func _physics_process(_dt: float) -> void:
	_frames += 1
	if _frames == 30:
		_sprockets()
		var yl: Node = preload("res://scripts/level/o1051/o1051.gd").named(L, "YardLife")
		if yl and "pour" in yl and is_instance_valid(yl.pour):   # the stream's top drops below the tipped hanger post
			(yl.pour as Node3D).position += Vector3(POUR_OUT, -POUR_DOWN, 0)
			if log_on: print("[sway301] ladle pour stream down %.2f m" % POUR_DOWN)
	if _frames >= 30: set_physics_process(false)

## the probe's sprockets whose spin + bob went into a crate top / a girder: [world spot, step]
const SPROCKETS := [
	[Vector3(111.5, 8.2, 35.7), Vector3(0, 0.8, 0)],      # docks container top (Crate24): its teeth sat 0.8 m into the crate at the low bob
]
func _sprockets() -> void:
	var moved := 0
	for host_name in ["DocksAnim", "MastFX"]:
		var A: Node = preload("res://scripts/level/o1051/o1051.gd").named(L, host_name)      # o1051
		if A == null or not ("sprockets" in A): continue
		for sp in A.sprockets:
			var nd: Node3D = F1167.here(sp.get("node"))
			if not is_instance_valid(nd) or not nd.is_inside_tree(): continue
			for e in SPROCKETS:
				if nd.global_position.distance_to(e[0]) < 0.6:
					var par := nd.get_parent() as Node3D
					var step: Vector3 = par.global_transform.basis.inverse() * e[1] if par else e[1]
					sp.pos = (sp.pos as Vector3) + step; nd.position += step
					moved += 1
					if log_on: print("[sway301] %s sprocket at %s stepped %s" % [host_name, e[0], e[1]])
	if log_on: print("[sway301] %d sprockets stepped clear" % moved)

func _process(_dt: float) -> void:
	# plaza_life's tween turns the holder; the model counter-turns so only TURN_KEEP of it shows
	for k in keepers:
		var h: Node3D = k[0]
		if not is_instance_valid(h): continue
		(k[1] as Node3D).rotation.y = -(h.rotation.y - float(k[2])) * (1.0 - TURN_KEEP)

## Look52 builds after the late area files, so the halo steps back once the level is built
func _halo() -> void:
	var lg := log_on
	var host: Node = L.get_node_or_null("Look52")
	if host:
		for c in host.get_children():
			if c is MeshInstance3D and (c as MeshInstance3D).mesh is TorusMesh:
				var tm := (c as MeshInstance3D).mesh as TorusMesh
				if absf((tm.inner_radius + tm.outer_radius) * 0.5 - HALO_R) < 0.05:
					(c as Node3D).position.z -= HALO_BACK
					if lg: print("[sway301] steel halo back %.1f m to z %.1f" % [HALO_BACK, (c as Node3D).position.z])
