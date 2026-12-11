extends Node
## `--c256-jam` (dev tool): watches the Dock Plaza spot south of the fountain (-6, 13) for JAM_S seconds with Vesk standing 14 m away and
## prints how many people were "stuck" there (state walk and moved under 0.25 m in 3 s) and what they were doing. Quits.
const C := Vector3(-6, 0, 13)
const R := 6.0
var live := OS.get_cmdline_user_args().has("--c256-live")   # real fight: leave Vesk (the et-bot) alone
var crowd: Node
var t := 0.0
var started := -1.0
var last := {}
var stuck_samples := 0
var samples := 0
var rows: Array = []
func _ready() -> void: process_priority = 300
func _process(dt: float) -> void:
	t += dt
	if crowd == null or not is_instance_valid(crowd):
		crowd = get_parent().get_node_or_null("Panic/Crowd"); return
	if crowd.get("ready_") != true or Game.player == null or t < 6.0: return
	if started < 0.0:
		started = t
		if not live: Game.player.set_physics_process(false); Game.input_locked = false; crowd.calm = false
	if not live: Game.player.global_position = C + Vector3(3, 0.5, 0)
	if fmod(t, 3.0) < dt:
		var n := 0
		for p in crowd.people:
			var d := Vector2(p.pos.x - C.x, p.pos.z - C.z).length()
			if d > R or p.state == "gone": continue
			var id: int = p.node.get_instance_id()
			var was = last.get(id)
			last[id] = p.pos
			if was != null and p.state == "walk" and Vector2(p.pos.x - was.x, p.pos.z - was.z).length() < 0.25:
				stuck_samples += 1
				var ly: Dictionary = crowd.layers[p.layer]
				rows.append("t%.0f stuck at (%.1f %.1f) walk_here=%d want_path=%s path=%d/%d speed=%.1f anim=%s role=%s" % [t - started, p.pos.x, p.pos.z, crowd._walk_at(ly, crowd._cell(ly, p.pos)), p.want_path, p.pi, p.path.size(), p.speed, p.anim, p.role])
			n += 1
		samples += n
	if t - started > 150.0:
		print("[c256-jam] people-samples %d stuck %d" % [samples, stuck_samples])
		for r in rows.slice(0, 25): print("[c256-jam] ", r)
		get_tree().quit()
