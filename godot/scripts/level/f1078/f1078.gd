extends RefCounted
## f1078 (2026-12-23): pulled up onto a narrow top (a vent stack, a kiosk roof, a crate), Vesk comes down on it. `--no-f1078` = off, PC only.
## The ledge pull lifts him 0.3 m over the lip, and with the stick still held he was doing 6 m/s by then: 1.5 m of top went by under
## him and he fell down the far side. The climb he had caught was dropped, and a jump pressed meanwhile (f853 keeps it for the
## landing) came to nothing, as there was no landing. Now his way forward is held back until he stands, only where the top ends in a drop
## close behind the lip. The catch and the height of the pull are as they were, so nothing new comes into reach.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-f1078") and preload("res://scripts/device.gd").tier() == "pc"
const F853 := preload("res://scripts/level/f853/f853.gd")
const WIDE := 2.6          # m of top behind the lip where he comes down by himself
const DROP := 1.2          # m below the top: with a floor less far down behind it (a parapet, a step) he may go over
const FOOT := 0.3          # m his middle stays from the far rim

static var _on := false
static var _dir := Vector3.ZERO
static var _stop := 0.0    # how far along _dir he may go

## player.gd _ledge_assist: he has caught a lip; `at` = a point on its top, 0.2 m or so in
static func caught(p: CharacterBody3D, into: Vector3, at: Vector3, on: Object) -> void:
	_on = false
	if not ON or on is AnimatableBody3D: return
	var space := p.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.5, 0), at + Vector3(0, 0.5, 0) + into * (WIDE + 0.5)); q.collision_mask = 1; q.exclude = [p.get_rid()]
	if not space.intersect_ray(q).is_empty(): return      # something stands on it and stops him
	var d := 0.15
	while d < WIDE:
		var a := at + into * d
		q.from = a + Vector3(0, 0.5, 0); q.to = a - Vector3(0, 0.25, 0)
		if space.intersect_ray(q).is_empty(): break
		d += 0.15
	if d >= WIDE: return
	var b := at + into * (d + 0.45)
	q.from = b + Vector3(0, 0.5, 0); q.to = b - Vector3(0, DROP, 0)
	if not space.intersect_ray(q).is_empty(): return
	_on = true; _dir = into; _stop = at.dot(into) + maxf(d - 0.15 - FOOT, 0.0)

## player.gd, just before he moves: not past the top he is being pulled onto
static func hold(p: CharacterBody3D) -> void:
	if not _on: return
	if p.grounded or p.riding or p.swing_hook or p.dash_t > 0.0 or not F853.climbing(p): _on = false; return      # (a dash goes over it, as he asked)
	var most := maxf(_stop - p.global_position.dot(_dir), 0.0) * 10.0
	var v := p.velocity.dot(_dir)
	if v > most: p.velocity -= _dir * (v - most)
