extends RefCounted
## gull587 (`--no-gull587` leaves it out; PC only): the gulls that circle over the Roof Gardens and the Market Terrace were
## a capsule or a ball with flat boxes for wings: now jib535's gull (head, beak, tail, swept wings), dark tips kept. Same
## sizes, colours, paths and counts.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-gull587") and preload("res://scripts/device.gd").tier() == "pc"
const J535 := preload("res://scripts/level/jib535/jib535.gd")
## The wing from shoulder to tip, 1.0 long; the last piece takes the dark colour.
const INNER := [[0.0, -0.16, 0.17, 0.0, 0.032], [0.28, -0.2, 0.15, 0.05, 0.028], [0.5, -0.19, 0.12, 0.07, 0.022], [0.72, -0.12, 0.13, 0.05, 0.015]]
const TIP := [[0.72, -0.12, 0.13, 0.05, 0.015], [0.88, -0.02, 0.14, 0.02, 0.009], [1.03, 0.11, 0.17, -0.01, 0.003]]
static var _kept := {}

static func _vane(line: Array, s: float, mid: float, key: String) -> Mesh:
	key += str(s)
	if not _kept.has(key):
		var own := []
		for p in line: own.append([p[0] - mid, p[1], p[2], p[3], p[4]])
		var st := J535._tool(); J535._wing(st, s, own); _kept[key] = st.commit()
	return _kept[key]

## Gardens: `w` was a box 0.75 long about x = 0.38, `tip` one 0.3 long about x = 0.85, both under the shoulder pivot.
static func wing(w: MeshInstance3D, tip: MeshInstance3D, s: float) -> void:
	if not ON: return
	w.mesh = _vane(INNER, s, 0.38, "in"); tip.mesh = _vane(TIP, s, 0.85, "tip"); tip.position.z = 0.0

static func body(b: MeshInstance3D, beak: MeshInstance3D) -> void:
	if not ON: return
	var spare := [MeshInstance3D.new(), MeshInstance3D.new()]
	J535.gull(b, beak, spare)
	b.rotation = Vector3.ZERO; b.scale = Vector3(1.2, 1.2, 1.0)
	for m in spare: m.free()

## Terrace: a ball 0.22 x 0.2 x 0.6 and boxes 0.75 long; the wings take the grey they had, tip included.
static func terrace(b: MeshInstance3D, wings: Array) -> void:
	if not ON: return
	var beak := MeshInstance3D.new(); var parts: Array = []
	for p in wings: parts.append(p.get_child(0))
	J535.gull(b, beak, parts); beak.free()
	b.scale = Vector3.ONE * 0.8
	for w in parts: (w as MeshInstance3D).scale = Vector3(0.68, 0.8, 0.8)
