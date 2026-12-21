extends Node
## life495: the nods of a greeting in passing and of a served customer, added to life107's pose layer after life107 wrote it
## (life107 nods only chatters standing still; a walker's greeting nod and the customer's thank-you nod are these).
const NOD_LEN := 0.9

func _ready() -> void:
	process_priority = 105          # after life107 (100) and talk399 (102)

func _process(dt: float) -> void:
	var l: Node = get_parent()
	if l == null: return
	for gr in l.greets:
		gr.nod_a = _nod(gr.a, float(gr.nod_a), dt)
		gr.nod_b = _nod(gr.b, float(gr.nod_b), dt)
	for s in l.serves:
		if s.has("nod"): s.nod = _nod(s.p, float(s.nod), dt)
	for i in range(l.extra.size() - 1, -1, -1):
		var e: Dictionary = l.extra[i]
		e.nod = _nod(e.p, float(e.nod), dt)
		if float(e.nod) <= 0.0: l.extra.remove_at(i)

func _nod(p: Dictionary, k: float, dt: float) -> float:
	if k <= 0.0: return 0.0
	k = maxf(k - dt / NOD_LEN, 0.0)
	var r = p.get("r107")
	if not (r is Dictionary): return k
	var m = r.get("mod")
	if m == null or not is_instance_valid(m) or not m.active: return k
	var x := 1.0 - k
	m.gaze_pitch = clampf(float(m.gaze_pitch) + sin(x * TAU * 1.5) * 0.14 * sin(x * PI), -0.25, 0.3)
	return k
