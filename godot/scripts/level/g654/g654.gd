extends Node
## g654 (`--no-g654` = off, PC only): the rings Vesk, bots and shots make in wet502's puddles are waves in the water itself.
## Before, a ring was a thin white hoop that grew to a metre and more round the foot: on a puddle a metre across it ran out over the
## dry floor. Now the puddle's own shader draws them (puddle502.gdshaderinc, `rings`), so they bend what the water mirrors and end
## where the water ends. The junkyard's oily patches are stains, not wet502 water: there the hoop stays, but not wider than the patch.
##
## And puddles that lay where no water can: inside a shop or a stall, under a crate, under the garden lawn. water351 checks for that with
## collision rays, which can't see drawn things without a collider nor crates that come later. g654_probe.gd checks against the drawn
## meshes and finds the nearest clear floor (`--g654-find`); MOVES is its answer. The level is built the same way every time; a row
## whose puddle isn't there any more does nothing.
const MOVES := [      # from, to, size
	[Vector3(-64.5, 8.82, -40.9), Vector3(-60.01, 8.82, -37.66), 1.0],      # garden lawn
	[Vector3(-61.5, 0.02, 27.3), Vector3(-61.30, 0.02, 28.12), 1.0],      # parasol
	[Vector3(-56.2, 8.82, -3.5), Vector3(-54.18, 8.82, -3.25), 1.0],      # garden lawn
	[Vector3(-37.0, 0.02, 124.7), Vector3(-36.67, 0.02, 124.84), 1.0],      # tire
	[Vector3(-18.5, 0.01, 38.5), Vector3(-19.02, 0.01, 36.16), 1.0],      # plaza shop
	[Vector3(-1.9, 0.02, 147.1), Vector3(-1.53, 0.02, 147.82), 1.0],      # tire stack
	[Vector3(6.7, 0.01, 18.9), Vector3(8.30, 0.01, 18.95), 1.0],      # crate
	[Vector3(61.5, 0.01, 18.1), Vector3(62.25, 0.01, 17.16), 1.0],      # crate
	[Vector3(62.9, 0.01, 41.7), Vector3(63.25, 0.01, 41.82), 1.0],      # dock crane foot
	[Vector3(70.2, 0.02, 41.6), Vector3(71.12, 0.02, 42.39), 1.0],      # fish stall
	[Vector3(92.5, 4.01, -12.2), Vector3(91.43, 4.01, -13.32), 1.0],      # crate
	[Vector3(100.5, 6.01, -36.9), Vector3(99.31, 6.01, -36.77), 1.0],      # dock prop
	[Vector3(116.1, 0.01, 31.5), Vector3(115.92, 0.01, 32.69), 1.0],      # docks barrier
	[Vector3(128.7, 0.01, 42.7), Vector3(128.14, 0.01, 42.13), 1.0],      # docks crates
	[Vector3(137.1, 0.01, 44.1), Vector3(136.16, 0.01, 41.46), 1.0],      # docks crates
	[Vector3(141.4, 0.01, 22.1), Vector3(142.96, 0.01, 21.21), 1.0],      # pallet by the warehouse wall
	[Vector3(165.1, 0.01, 38.3), Vector3(165.15, 0.01, 38.70), 1.0],      # ship ramp
]
## The docks warehouse has a roof: no rain gets in. Its seven puddles are oil from the forklifts instead (wet502's own oil look).
const INDOORS := [Vector3(115.92, 0.01, 32.69), Vector3(118.9, 0.01, 21.7), Vector3(123.1, 0.01, 34.3), Vector3(128.14, 0.01, 42.13),
	Vector3(131.5, 0.01, 32.9), Vector3(132.9, 0.01, 17.5), Vector3(136.16, 0.01, 41.46)]
const OIL := Color(1, 0, 0)              # the mark in a copy's colour that puddle502 reads as oil (they share one MultiMesh with the docks' puddles)
const N := 6                             # as many as react73 keeps
const LIFE := 0.9
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g654")
static var inst: Node = null
var mats: Array[ShaderMaterial] = []     # wet502's materials and g646's twins
var _r: Array[Vector4] = []              # x, z, age in seconds, size (0 = free)
var _next := 0

func _ready() -> void:
	inst = self
	_r.resize(N); _r.fill(Vector4.ZERO); set_process(false)

func _exit_tree() -> void:
	if inst == self: inst = null

## react73 asks before it shows its hoop: true = there is a puddle here and it draws the ring
static func ring(pos: Vector3, size: float) -> bool:
	if not ON or inst == null: return false
	const W := preload("res://scripts/level/water351/water351.gd")
	for s in W.spots:
		if s.src in ["react", "look64", "row52"] and absf(pos.y - (s.c as Vector3).y) < 0.2 and W.inside(s, pos, 0.35): inst._add(pos, size); return true
	return false

static func place(spots: Array) -> void:
	const W := preload("res://scripts/level/water351/water351.gd")
	if not ON or W.inst == null: return
	var n := 0
	for m in MOVES:
		for s in spots:
			if s.kind == "pool" or s.src == "look68" or (s.c as Vector3).distance_to(m[0]) > 0.15: continue
			W.inst._set_spot(s, m[1], m[2], [])
			s.c = m[1]; s.hx *= m[2]; s.hz *= m[2]; n += 1
			break
	var oil := 0
	for s in spots:
		if s.src != "look64" or not INDOORS.any(func(p): return (s.c as Vector3).distance_to(p) < 0.15): continue
		s.kind = "oil"; oil += 1
		((s.mi as MultiMeshInstance3D).multimesh as MultiMesh).set_instance_color(s.idx, OIL)
	if OS.get_cmdline_user_args().has("--g654-log"): print("[g654] moved %d of %d, oil indoors %d of %d" % [n, MOVES.size(), oil, INDOORS.size()])

func _add(pos: Vector3, size: float) -> void:
	_r[_next] = Vector4(pos.x, pos.z, 0.0, size); _next = (_next + 1) % N
	set_process(true); _send()

func _process(dt: float) -> void:
	var live := false
	for i in N:
		if _r[i].w == 0.0: continue
		_r[i].z += dt
		if _r[i].z >= LIFE: _r[i] = Vector4.ZERO
		else: live = true
	_send()
	if not live: set_process(false)

func _send() -> void:
	for m in mats: m.set_shader_parameter("rings", _r)

## the widest hoop that stays on a patch, from where it starts
static func fit(s: Dictionary, pos: Vector3, size: float) -> float:
	if not ON or s.src != "look68": return size
	var d := pos - (s.c as Vector3); var rim := minf(float(s.hx), float(s.hz))
	return clampf((rim - Vector2(d.x, d.z).length()) / 0.9, 0.25, size)
