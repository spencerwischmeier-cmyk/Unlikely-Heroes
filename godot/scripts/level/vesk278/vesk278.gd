extends RefCounted
## vesk278: Vesk's movement transitions (visual only; never touches velocity, timers, jump arcs or hitboxes). Off with
## `--no-vesk278`. Measured with vesk278_log.gd / vesk278_drive.gd (see /mnt/project-files/manager/vesk278/report.md).
##   PRELAND  the touchdown pose used to start only once he was on the ground: the fall / soft-air pose blended into
##            "land" (or "idle") with his boots already on the floor, so the feet swept up to 0.66 m across the ground
##            in the first 0.3 s (peak 12 m/s). Now, falling, when a ray finds the floor less than LEAD s below his
##            feet, the pose he will land in starts there and then (the "land" crouch for a drop that will play it, else
##            "idle" when he has no ground speed), so the feet reach their landing spots in the air.
## (A longer 0.08 s blend into the wrench swings was tried and dropped: peaks moved between swings and the slide
## did not go down; see the report.)
## Hook: vesk_anim.gd pick() (one line).

static var ON: bool = not OS.get_cmdline_user_args().has("--no-vesk278")
const LEAD := 0.1

## true when it chose this frame's clip (the caller then plays nothing else)
static func preland(p, vy: float) -> bool:
	if not ON or vy > -2.0 or p.swing_hook != null or p.riding or p.vault_dur > 0.0 or p.dash_t > 0.0 or p.long_jump: return false
	var hs := Vector2(p.velocity.x, p.velocity.z).length()
	var will_land := vy < -11.0 and hs < 4.0          # player.gd: land_t > 0.55 and speed < 4 -> the land clip
	if not will_land and hs > 0.6: return false        # landing into a run / walk: the normal pick handles the stride
	if p.cur_anim != "land" and p.cur_anim != "idle" and p.cur_anim != "fall" and not String(p.cur_anim).begins_with("a118"): return false
	var reach := -vy * LEAD + 0.05
	var q := PhysicsRayQueryParameters3D.create(p.global_position + Vector3(0, 0.1, 0), p.global_position - Vector3(0, reach, 0))
	q.collision_mask = p.collision_mask
	q.exclude = [p.get_rid()]
	if p.get_world_3d().direct_space_state.intersect_ray(q).is_empty(): return false
	p._play("land" if will_land else "idle", 0.1)
	return true
