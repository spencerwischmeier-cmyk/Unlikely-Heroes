extends Node
## perf420 (dev, with `--perf193-prof`): per-frame numbers next to perf193's averages. Each process frame in
## perf193's window it reads how much script callback time (process + physics) perf193 has added since the frame
## before, and the whole frame time; at the quit it prints median / p90 / p99 of both and the frames over 16.7 ms.
var P: Node
var _last_cb := 0.0
var _last_t := 0
var cb: Array = []
var whole: Array = []

func _init() -> void:
	set_meta("p193m", true)   # perf193 must not mark this node (its own _process would land in the script total)

func _ready() -> void:
	process_priority = 2100000001
	P = get_parent().get_node_or_null("Perf193Prof")

func _process(_dt: float) -> void:
	if P == null or not is_instance_valid(P): P = get_parent().get_node_or_null("Perf193Prof"); return
	var now := Time.get_ticks_usec()
	var acc: float = float(P.cb_acc) + float(P.ph_acc)
	if bool(P.started) and _last_t > 0:
		cb.append(acc - _last_cb)
		whole.append((now - _last_t) / 1000.0)
	_last_cb = acc; _last_t = now

static func _q(a: Array, q: float) -> float:
	return a[mini(a.size() - 1, int(a.size() * q))]

func _exit_tree() -> void:
	if cb.size() < 10: return
	var c := cb.duplicate(); c.sort()
	var w := whole.duplicate(); w.sort()
	print("[perf420] %d frames: script ms/frame median %.2f p90 %.2f p99 %.2f | whole frame median %.1f p90 %.1f p99 %.1f, over 16.7 ms %d (%.0f%%)" % [
		c.size(), _q(c, 0.5), _q(c, 0.9), _q(c, 0.99), _q(w, 0.5), _q(w, 0.9), _q(w, 0.99), w.filter(func(v): return v > 16.7).size(), 100.0 * w.filter(func(v): return v > 16.7).size() / w.size()])
	# spike427: frames whose script time is over 8 / 16 / 33 ms, and the worst frame
	print("[spike427] script ms/frame over 8: %d  over 16: %d  over 33: %d  worst %.1f | whole frame worst %.1f" % [
		c.filter(func(v): return v > 8.0).size(), c.filter(func(v): return v > 16.0).size(), c.filter(func(v): return v > 33.0).size(), c[-1], w[-1]])
