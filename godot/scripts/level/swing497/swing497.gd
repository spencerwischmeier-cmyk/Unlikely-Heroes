extends RefCounted
## swing497: the landing pose after a swing release (visual only: never touches velocity, timers, landing spots or
## hitboxes). Off with `--no-swing497`. Report: /mnt/project-files/manager/swing497/report.md.
##   vesk278's PRELAND starts the landing pose about 0.1 s before touchdown, so the feet reach their spots in the air.
##   It skips long_jump flights, and every swing release is one (the flight shows the "dash" pose). A swing landing that
##   will play the "land" crouch (falling faster than 11 m/s with under 4 m/s of ground speed, as in player.gd) went
##   dash -> land on the floor: the planted foot slid 0.42 m in 0.3 s at peaks of 7.5 m/s (vesk278_log), the same
##   sweep vesk278 fixed for plain falls. This starts that pose the same way, from the dash pose.
##   Landings into a run (the usual swing landing) are left alone: dash -> run measured 0 slide.
## Hook: vesk_anim.gd pick() (one line, before the airborne dash pose).

static var ON: bool = not OS.get_cmdline_user_args().has("--no-swing497")
const LEAD := 0.1   # vesk278.LEAD

## true when it chose this frame's clip (the caller then plays nothing else)
static func preland(p, vy: float) -> bool:
	if not ON or not p.long_jump or vy > -2.0 or p.swing_hook != null or p.riding or p.vault_dur > 0.0 or p.dash_t > 0.0: return false
	if p.cur_anim != "dash" and p.cur_anim != "land" and p.cur_anim != "idle": return false
	var hs := Vector2(p.velocity.x, p.velocity.z).length()
	var will_land := vy < -11.0 and hs < 4.0          # player.gd: land_t > 0.55 and speed < 4 -> the land clip
	if not will_land and hs > 0.6: return false        # landing into a run / walk: the normal pick handles the stride
	var reach := -vy * LEAD + 0.05
	var q := PhysicsRayQueryParameters3D.create(p.global_position + Vector3(0, 0.1, 0), p.global_position - Vector3(0, reach, 0))
	q.collision_mask = p.collision_mask
	q.exclude = [p.get_rid()]
	if p.get_world_3d().direct_space_state.intersect_ray(q).is_empty(): return false
	p._play("land" if will_land else "idle", 0.1)
	return true
