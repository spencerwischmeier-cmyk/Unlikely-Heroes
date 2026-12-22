extends Node
## arena498 (`--no-arena498` = off), two fixes. First: nothing on a fight floor jumps to a new place while Vesk plays.
## clip231 looks for crates and small props that a standing citizen stands in and slides them clear, but only once the
## citizens have been watched for 11 s of play. It found the same four every launch, and Vesk could be looking at them:
## a breakable crate in the Dock Plaza and one in the Market Terrace jumped 1.1 and 1.4 m, and two tins in the terrace
## 1 m. Now those four stand where clip231 puts them (its own spots) as soon as the small props have been fitted, a moment
## after the level is built, so they are never seen to move. They go in after the props are placed, so that no prop's
## spot test sees a difference. clip231 stays as it is for anything new.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-arena498")
const CRATES := [      # [from, to]
	[Vector3(-8.0, 0.0, 44.0), Vector3(-8.998, 0.0, 43.481)],        # Dock Plaza
	[Vector3(-77.0, 0.0, 47.0), Vector3(-76.138, 0.0, 48.161)],      # Market Terrace
]
const TINS := [
	[Vector3(-65.437, 0.1, 32.536), Vector3(-64.629, 0.1, 32.991)],
	[Vector3(-63.742, 0.17, 29.659), Vector3(-62.776, 0.17, 30.189)],
]
const NEAR := 0.05
var moved := 0

## vis190 hides about a third of the small rock cones under the islands, by dice. The Signal Mast's dish stands on a round
## foot made with the same rock, so it was in the draw, and arena496 (which moved the spikes that are drawn before it)
## turned its throw: the dish hung over the fight's deck with nothing under it. A piece that stands on that deck stays.
static func stands(L: Node3D, box: AABB) -> bool:
	if not ON or not L.islands.has("dish_deck"): return false
	var c := box.get_center()
	return box.position.y > 19.5 and (L.islands.dish_deck as Rect2).has_point(Vector2(c.x, c.z))

func _physics_process(_dt: float) -> void:
	for s in ["React44", "React71", "React73"]:
		var r := get_parent().get_node_or_null(s)
		if r != null and not r.stats.get("ready", false): return
	set_physics_process(false)
	for c in get_tree().get_nodes_in_group("crate"):
		if not (c is Node3D): continue
		for m in CRATES:
			if (c as Node3D).global_position.distance_to(m[0]) < NEAR: (c as Node3D).global_position = m[1]; moved += 1; break
	var tins := get_parent().get_node_or_null("React44")
	if tins != null:
		for it in tins.items:
			if not it.has("home") or not is_instance_valid(it.get("node")): continue
			for m in TINS:
				if (it.home as Vector3).distance_to(m[0]) < NEAR:
					(it.node as Node3D).global_position += m[1] - it.home
					it.home = m[1]; moved += 1; break
	if OS.get_cmdline_user_args().has("--arena498-log"): print("[arena498] %d of %d moved at %d ms" % [moved, CRATES.size() + TINS.size(), Time.get_ticks_msec()])
