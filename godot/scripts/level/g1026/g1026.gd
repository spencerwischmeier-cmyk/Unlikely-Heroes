extends Node
## g1026: the five ugliest spots left on 12-23's main (PC only, `--no-g1026` = as before). Report: manager/g1026.
##  POSTS    sign_mounts.gd gives every sign it finds nothing above or behind two black posts down to the floor. Signs that hang
##           on a gate or on a stall's awning don't need them: four stood in the market gate's way in, four in each cable car
##           station's gate and two before the counter of every market stall. Gone, and so are those of the terrace's, bazaar's and
##           docks' signs that stand on wooden posts of their own, hang from a mast's arm or a beam, or sit in the fish stalls.
##  TOWERS   The six lattice towers of the arena's overhead crane stand 1.5 m off its deck and the lift bridge's two beside theirs, all
##           eight on thin air. Steel now carries them: two sills under each row of feet, tied to the deck's side every few metres
##           and braced from below. Five oil drums that hung in the air beyond the arena's railing are gone. Nothing solid changed.
##  BROKEN SIGNS  Three of the panic's big broken signs (10 to 17 m) hung on nothing: over the freight gangway, the lantern bridge
##           and the balloon barge. Steel posts behind them now, on the gangway's side beam or the deck's edge. The signs are as they were.
##  PILLARS  The two pillars that carry the blocks from the water tower's terrace up to the Roof Gardens were ten-sided logs that ended
##           in the air, sawn off flat. Now round, with a collar, two hoops and the finned keel the level's other floating blocks have.
const Device := preload("res://scripts/device.gd")
const F265 := preload("res://scripts/level/flake265/flake265.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g1026") and Device.tier() == "pc" and not Device.lite()

static var _held: PackedInt64Array = []      # signs that something already holds
## called where such a sign is made
static func held(l: Label3D) -> void:
	if ON: _held.append(l.get_instance_id())

## yard: steel under a row of towers standing off a deck's side.  x: the row's middle; edge: the deck's side (same axis);
## z0..z1: the row; ties: where it is tied to the deck; half: half a tower's width
static func carry(K: GDScript, L: Node, x: float, edge: float, z0: float, z1: float, ties: Array, half := 0.7) -> void:
	if not ON: return
	var sill := []; var tie := []; var out := signf(x - edge); var far := x + out * half
	for s in [-1.0, 1.0]:
		sill.append(K._box_tf(Vector3(x + s * half, -0.2, (z0 + z1) * 0.5), Vector3(0.3, 0.34, z1 - z0)))
		for e in [-0.02, -0.38]: sill.append(K._box_tf(Vector3(x + s * half, e - 0.01, (z0 + z1) * 0.5), Vector3(0.46, 0.05, z1 - z0 + 0.04)))      # flanges
	for z in ties:
		tie.append(K._box_tf(Vector3((edge + far) * 0.5 + out * 0.08, -0.52, z), Vector3(absf(far - edge) + 0.3, 0.24, 0.24)))
		tie.append(K._beam_tf(Vector3(far - out * 0.1, -0.58, z), Vector3(edge + out * 0.03, -1.12, z), 0.18))
		tie.append(K._box_tf(Vector3(edge + out * 0.05, -0.76, z), Vector3(0.1, 0.8, 0.5)))      # plate on the deck's side
	K._mm(L, "yellow", sill); K._mm(L, "dark", tie)

## steel posts behind a big broken sign (Chaos.broken_sign: same pos, yaw, tilt; w: its length).  base: what they stand on;
## at: where along the sign (shares of its length); back: which side of it (1 or -1)
static func prop_up(K: GDScript, L: Node, pos: Vector3, yaw: float, tilt: float, w: float, base: float, at: Array, back: float) -> void:
	if not ON: return
	var turn := Basis(Vector3.UP, yaw); var b := Basis.from_euler(Vector3(0, yaw, tilt)); var steel := []
	for s: float in at:
		var p: Vector3 = pos + b * Vector3(s * w, 0, 0) + turn * Vector3(0, 0, 0.12 * back)
		var top := p.y + 0.3
		steel.append(Transform3D(turn * Basis.from_scale(Vector3(0.12, top - base, 0.11)), Vector3(p.x, (top + base) * 0.5, p.z)))
		steel.append(Transform3D(turn * Basis.from_scale(Vector3(0.3, 0.05, 0.26)), Vector3(p.x, base + 0.025, p.z)))      # foot
		for h in [0.2, -0.2]: steel.append(Transform3D(turn * Basis.from_scale(Vector3(0.34, 0.07, 0.15)), p + Vector3(0, h, 0)))      # clamps
	K._mm(L, "dark", steel)

## a pillar that ends in the air (level_skyharbor.gd's cyl(): no collider).  at: its middle; top, bottom: radii; h: height
static func pillar(L: Node, m: MeshInstance3D, at: Vector3, top: float, bottom: float, h: float) -> void:
	if not ON: return
	(m.mesh as CylinderMesh).radial_segments = 28
	preload("res://scripts/level/ride503/ride503.gd")._put(L, "pillar1026 %.1f" % h, L, func(s) -> void:
		for y: float in [-h * 0.5 + 0.16, -h * 0.16, h * 0.2]:      # hoops
			var r := lerpf(bottom, top, y / h + 0.5)
			s.turn("dark", [[r - 0.03, y - 0.13], [r + 0.045, y - 0.12], [r + 0.045, y + 0.12], [r - 0.03, y + 0.13]], Transform3D.IDENTITY, 28)
		var c := h * 0.5 - 0.42      # collar under the block
		s.turn("steel", [[top - 0.02, c - 0.42], [top + 0.07, c - 0.36], [top + 0.09, c - 0.2], [top + 0.27, c + 0.0], [top + 0.27, c + 0.1]], Transform3D.IDENTITY, 28), at, true)
	var cone := MeshInstance3D.new()      # (keel() hides the plain cone it replaces; there is none here)
	preload("res://scripts/level/ride503/ride503.gd").keel(L, cone, at - Vector3(0, h * 0.5, 0), bottom + 0.05, 2.2)
	cone.free()

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	# the posts come with the second physics tick, later on a slow start
	for i in 40:
		if not await F265.wait(self, 0.25): return
		_sweep()
		if _held.is_empty(): break
	if OS.get_cmdline_user_args().has("--g1026-log"): print("[g1026] signs still waiting for their posts ", _held.size())
	_held.clear()
	queue_free()

func _sweep() -> void:
	var left: PackedInt64Array = []
	for id in _held:
		var l := instance_from_id(id) as Label3D if is_instance_id_valid(id) else null
		if l == null: continue
		var m := l.get_node_or_null("SignDress/Mount") as Node3D
		if m: m.visible = false; m.set_meta("fix185", true)
		else: left.append(id)
	_held = left
